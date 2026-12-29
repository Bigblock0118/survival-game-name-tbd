class_name StoneStriking
extends RefCounted
## Striking a cobble held in the hand against rock until it is a hammerstone
## (Block, 2026-12-28: "Just hit it"). Left click on rock or a boulder with a
## hard cobble in hand: no workpiece and no list. Each blow cracks and chips the
## cobble and changes its shape, and the last one leaves a hammerstone in hand.
## A soft cobble crumbles and says so; a brittle stone is not spent. The
## recipe "strike_hammerstone" holds the stones, the blows and the messages.
## It comes in through request_swing, so co-op forwards it already.

const RECIPE := "strike_hammerstone"
const ITEM := "chert_nodule"
const STATE := "striking"   # players[pid][STATE] = {"key", "hits"}: blows on the cobble in hand
const ACTION := "strike_stone"


## True for a recipe made only by striking in the hand, so it is offered on no
## workpiece and in no pick list.
static func is_struck(rid: String) -> bool:
	return bool(GameData.recipe(rid).get("struck", false))


## "hard", "soft" or "brittle" for a knapping stone; "" for anything else.
static func kind(st: Variant) -> String:
	if st == null or str(st.get("item", "")) != ITEM:
		return ""
	var r := GameData.recipe(RECIPE)
	var stone := ItemDefs.stone_of(st)
	if (r.get("stones", []) as Array).has(stone):
		return "hard"
	return "soft" if (r.get("soft", []) as Array).has(stone) else "brittle"


## Solid rock or a boulder: stone the bare hand can't work (loose rubble is
## scooped as before), and no built piece (left click takes those down).
static func is_rock(world: VoxelWorld, mc: Vector3i) -> bool:
	var m := world.get_micro(mc.x, mc.y, mc.z)
	return VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE and not world.is_shape_state(m) \
		and ToolDefs.hits_per_cell(ToolDefs.HAND, m) == 0


## Would a left click at `target` strike the stone in hand?
static func wants(a: GameAuthority, pid: int, target: Dictionary) -> bool:
	if str(target.get("kind", "")) != "voxel" or not a.players.has(pid):
		return false
	return kind(Inventory.held(a.inventory(pid))) != "" and is_rock(a.world, target["micro"])


static func seconds() -> float:
	return float(Crafting.stages(GameData.recipe(RECIPE))[0]["seconds"])


static func blows_needed() -> int:
	return int(Crafting.stages(GameData.recipe(RECIPE))[0]["hits"])


## Blows already landed on this stone: kept while the same kind of cobble is
## struck, and read by the hands and the crosshair.
static func blows(a: GameAuthority, pid: int, st: Variant) -> int:
	if st == null or not a.players.has(pid):
		return 0
	var p: Dictionary = a.players[pid].get(STATE, {})
	return int(p.get("hits", 0)) if str(p.get("key", "")) == _key(st) else 0


static func _key(st: Dictionary) -> String:
	var parts: Array = st.get("state", {}).get("parts", [])
	var cond := "" if parts.is_empty() else str(parts[0].get("condition", ""))
	return "%s|%s" % [ItemDefs.stone_of(st), cond]


## The look the stone in hand is drawn in: its own cobble, more broken into
## shape with each blow (tools/items/hammerstone_stage_art.py). "" when the
## hand holds no knapping stone.
static func held_look(a: GameAuthority, pid: int) -> String:
	var st = Inventory.held(a.inventory(pid))
	if st == null or str(st.get("item", "")) != ITEM:
		return ""
	var look := ItemDefs.look_id(st)
	var n := blows(a, pid, st)
	var worked := "%s_strike%d" % [look, n]
	return worked if n > 0 and VoxelItems.has_model(worked) else look


## 0-1 through shaping the stone in hand on the rock aimed at (the HUD's work bar).
static func progress(a: GameAuthority, pid: int) -> float:
	return float(blows(a, pid, Inventory.held(a.inventory(pid)))) / maxf(1.0, float(blows_needed()))


## One blow of the held stone on the rock at `target`.
static func strike(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var mc: Vector3i = target["micro"]
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	var inv := a.inventory(pid)
	var st: Dictionary = Inventory.held(inv)
	var r := GameData.recipe(RECIPE)
	var k := kind(st)
	if k == "brittle":
		return a._fail_stop(pid, str(r["brittle_text"]))
	if not a._rate_ok(pid, seconds()):
		return {"ok": false, "reason": "rate"}
	var addr := Inventory.selected_addr(inv)
	var out := {"ok": true, "action": ACTION, "material": a.world.get_micro(mc.x, mc.y, mc.z)}
	if k == "soft":
		# It crumbles: the wrong stone teaches.
		Inventory.remove(inv, addr, 1)
		a.players[pid].erase(STATE)
		a.inventory_changed.emit(pid)
		a.feedback.emit(pid, str(r["soft_text"]))
		out.merge({"crumbled": true, "completed": true, "stop": true, "release": true})
		return out
	var n := blows(a, pid, st) + 1
	Workpieces._practice(a, pid, Skills.kind_of(r), float(Skills.cfg()["xp_per_action"]))
	if n < blows_needed():
		a.players[pid][STATE] = {"key": _key(st), "hits": n}
		out["progress"] = float(n) / float(blows_needed())
		return out
	a.players[pid].erase(STATE)
	out.merge({"completed": true, "progress": 1.0, "output": _finish(a, pid, st, addr), "stop": true, "release": true})
	return out


## The last blow: one cobble becomes a hammerstone in the hand it was struck
## from, and the rest of the stack moves aside.
static func _finish(a: GameAuthority, pid: int, st: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var wp := Crafting.make_workpiece(st, a.players[pid]["pos"], "stone")
	wp["recipe"] = RECIPE
	var skill_kind := Skills.kind_of(GameData.recipe(RECIPE))
	var made := Crafting.output_stack(wp, {}, ToolDefs.HAND, -1.0, a.craft_mods(pid), a.skill_level(pid, skill_kind))
	var rest := Inventory.remove(inv, addr, int(st["count"]))
	inv["hotbar"][Inventory.selected(inv)] = made
	rest["count"] = int(rest["count"]) - 1
	if int(rest["count"]) > 0:
		Workpieces._give_or_drop(a, pid, rest, a.players[pid]["pos"])
	Workpieces._practice(a, pid, skill_kind, float(Skills.cfg()["xp_per_finish"]))
	a.inventory_changed.emit(pid)
	TechTree.learn(a, pid, str(made["item"]), made)
	Journal.made(a, pid, str(made["item"]))
	a.feedback.emit(pid, "Made: %s." % Inventory.label(made))
	return made
