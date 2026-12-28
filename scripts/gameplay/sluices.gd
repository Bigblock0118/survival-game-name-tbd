class_name Sluices
extends RefCounted
## The plank sluice (M8 copper bridge, asked for by Block, 2026-12-18; held
## until mining and crushing, question 280): a trough of planks with stick
## riffles, set in running water. Gravel, sand or crushed ore right-clicked
## into it washes over game hours, faster in a stronger current (WaterPower,
## so seasons and rain change it), and the heavy copper settles behind the
## riffles. Gravel and sand work the bed where it stands, like a pan
## (Panning.pay_left); crushed ore gives what a crushed panful would (Block,
## question 601). Numbers in data/metal.json "sluice" and "crushed".
##
## An entity {"type": "sluice", "pos", "stack" (the sluice item), "facing"
## (downstream, x/z), "bed" (column x, z), "loads" (gravel or sand waiting to
## wash), "ore_loads" (crushed ore waiting, washed first), "washed" (part of
## a load), "grains", "nuggets", "washed_h"}. Stepped in the curing pass
## (Gathering.cure_entity) through the active area.

const TYPE := "sluice"
const ITEM := "plank_sluice"


static func cfg() -> Dictionary:
	return GameData.metal_cfg("sluice")


## The settings entity e washes by: the tinners' trough has its own over these.
static func cfg_of(e: Dictionary) -> Dictionary:
	return TinTroughs.cfg() if str(e.get("type", "")) == TinTroughs.TYPE else cfg()


static func is_sluice_item(item_id: String) -> bool:
	return item_id == ITEM


static func feeds(item_id: String) -> bool:
	return (cfg().get("feed", []) as Array).has(item_id)


## Set the sluice in the stream at the water aimed at.
static func set_in_stream(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_sluice_item(st["item"]):
		return a._fail(pid, "")
	if target.get("kind", "") != "water":
		return a._fail(pid, "Set the sluice in running water, on the stream bed.")
	var mc: Vector3i = target.get("micro", Vector3i.ZERO)
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	var c := cfg()
	var bd := Panning.bed_under(a.world, mc)
	var bed: Vector3i = bd[0]
	if bed.y < 0 or float(bd[1]) > float(c.get("max_depth_m", 1.5)) + 0.001:
		return a._fail(pid, "Too deep here. Set the sluice in the shallows.")
	var x := bed.x >> 1
	var z := bed.z >> 1
	var f: Vector2 = WaterPower.sample(a.world, x, z, a.clock.hours)["velocity"]
	if f.length() < float(c.get("min_flow", 0.1)):
		return a._fail(pid, "The water barely moves here. A sluice needs a current to carry the light sand away.")
	var pos := Vector3((bed.x + 0.5) * VoxelDefs.MICRO_SIZE, (bed.y + 1) * VoxelDefs.MICRO_SIZE, (bed.z + 0.5) * VoxelDefs.MICRO_SIZE)
	if not PlacedThings.is_free(a, pos, 1.2):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var one := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var d := f.normalized()
	var id := a.entities.add({"type": TYPE, "pos": pos, "stack": one, "facing": [d.x, d.y], "bed": [x, z],
		"loads": 0, "ore_loads": 0, "washed": 0.0, "grains": 0, "nuggets": 0, "washed_h": a.clock.hours}, true)
	a.feedback.emit(pid, "You weigh the sluice down on the bed with its head into the current. Right-click gravel, sand or crushed ore into it.")
	return {"ok": true, "action": "set_sluice", "id": id, "position": pos}


## Right-click gravel or sand into the sluice: one load goes in.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if str(e["type"]) == TYPE and not a._in_reach(pid, e["pos"]):   # the long trough checks its own reach
		return a._fail(pid, "Too far away.")
	if not feeds(st["item"]):
		return a._fail(pid, "Only gravel, sand or crushed ore goes in a %s." % ("sluice" if str(e["type"]) == TYPE else "trough"))
	var what := "sluice" if str(e["type"]) == TYPE else "trough"
	var cap := int(cfg_of(e).get("max_loads", 16))
	if waiting(e) >= cap:
		return a._fail(pid, "The %s is full. Let the current wash what's in it." % what)
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	if waiting(e) == 0:
		e["washed_h"] = a.clock.hours
	var key := "ore_loads" if is_ore(st["item"]) else "loads"
	e[key] = int(e.get(key, 0)) + 1
	a.entities.changed(id)
	a.feedback.emit(pid, "You shovel the %s into the head of the %s (%d loads waiting)." % [ItemDefs.item_name(st["item"]).to_lower(), what, waiting(e)])
	return {"ok": true, "action": "feed_sluice", "id": id, "loads": waiting(e)}


## Loads waiting to wash, of either kind.
static func waiting(e: Dictionary) -> int:
	return int(e.get("loads", 0)) + int(e.get("ore_loads", 0))


static func is_ore(item_id: String) -> bool:
	return item_id == str(GameData.metal_cfg("crushed").get("item", "crushed_ore"))


## Loads an hour at this sluice's current.
static func rate(a: GameAuthority, e: Dictionary) -> float:
	var c := cfg_of(e)
	var b: Array = e.get("bed", [0, 0])
	var f: float = WaterPower.sample(a.world, int(b[0]), int(b[1]), a.clock.hours)["speed"]
	var m := clampf(f / maxf(0.01, float(c.get("ref_flow", 0.4))), float(c.get("flow_min_mult", 0.5)), float(c.get("flow_max_mult", 1.5)))
	return float(c.get("loads_per_hour", 4.0)) * m


## Wash loads for the hours since it was last stepped. True if anything changed.
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	if waiting(e) <= 0 or hours <= 0.0:
		return false
	var c := cfg_of(e)
	var b: Array = e["bed"]
	var x := int(b[0])
	var z := int(b[1])
	var done := float(e.get("washed", 0.0)) + rate(a, e) * hours
	var changed := false
	while done >= 1.0 and waiting(e) > 0:
		done -= 1.0
		if int(e.get("ore_loads", 0)) > 0:
			var oc := GameData.metal_cfg("crushed")
			var share := float(c.get("catch_share", 0.8))
			var og := Panning.roll(share, float(oc.get("grains", 3.0)), float(oc.get("nugget", 0.03)) / maxf(0.01, share), Panning.rng_for(a, x, z, id * 31 + int(e["ore_loads"])))
			e["grains"] = int(e["grains"]) + og.x
			e["nuggets"] = int(e["nuggets"]) + og.y
			e["ore_loads"] = int(e["ore_loads"]) - 1
			changed = true
			continue
		var r := Panning.pay_left(a, x, z)
		var got := Panning.roll(r * float(c.get("catch_share", 0.8)), float(c.get("grains", 2.5)), float(c.get("nugget", 0.05)) / maxf(0.01, float(c.get("catch_share", 0.8))),
			Panning.rng_for(a, x, z, id))
		var tin := Panning.tin_roll(Panning.tin_left(a, x, z) * float(c.get("catch_share", 0.8)), Panning.rng_for(a, x, z, id * 7 + 3))
		if tin > 0:
			e["tin"] = int(e.get("tin", 0)) + tin   # black tin sand, below a granite dome
		Panning.work_bed(a, x, z, float(c.get("bed_wear", 1.0)))
		e["grains"] = int(e["grains"]) + got.x
		e["nuggets"] = int(e["nuggets"]) + got.y
		e["loads"] = int(e["loads"]) - 1
		changed = true
	e["washed"] = done if waiting(e) > 0 else 0.0
	e["washed_h"] = a.clock.hours
	return changed


## E: take the catch out from behind the riffles; an empty sluice comes up.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var g := int(e.get("grains", 0))
	var n := int(e.get("nuggets", 0))
	var tin := int(e.get("tin", 0))
	if g > 0 or n > 0 or tin > 0:
		Panning.give_or_drop(a, pid, "malachite_grains", g, e["pos"])
		Panning.give_or_drop(a, pid, "native_copper", n, e["pos"])
		Panning.give_or_drop(a, pid, str(Panning.tcfg().get("item", "tin_sand")), tin, e["pos"])
		e["grains"] = 0
		e["nuggets"] = 0
		e.erase("tin")
		a.entities.changed(id)
		var what := "%d malachite grain%s" % [g, "" if g == 1 else "s"]
		if n > 0:
			what += " and %d native copper nugget%s" % [n, "" if n == 1 else "s"]
		if tin > 0:
			what += " and %d handful%s of black tin sand" % [tin, "" if tin == 1 else "s"]
		a.feedback.emit(pid, "You scrape the riffles out: %s." % what)
		return {"ok": true, "action": "take_catch", "grains": g, "nuggets": n}
	if waiting(e) > 0:
		return a._fail(pid, "Nothing behind the riffles yet: %d loads still washing." % waiting(e))
	if not e.has("stack"):
		return a._fail(pid, "Nothing in the trough. Right-click gravel, sand or crushed ore into it.")   # its posts stay where they stand
	if a.give_stack(pid, (e["stack"] as Dictionary).duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ITEM))
	a.entities.remove(id)
	return {"ok": true, "action": "take", "item": ITEM}


## Player-facing lines about a sluice.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("Plank sluice")
	if waiting(e) > 0:
		out.append("%d loads washing" % waiting(e))
	else:
		out.append("empty: right-click gravel, sand or crushed ore into it")
	if int(e.get("grains", 0)) > 0 or int(e.get("nuggets", 0)) > 0:
		out.append("%d grains%s behind the riffles" % [int(e["grains"]), (" and %d nuggets" % int(e["nuggets"])) if int(e["nuggets"]) > 0 else ""])
	if int(e.get("tin", 0)) > 0:
		out.append("%d handfuls of black tin sand behind the riffles" % int(e["tin"]))
	return out


# --- the system registry (Systems; Block, questions 1603 and 1650) --------------

## How the sluice plugs into the shared dispatchers (docs/design/system-registry.md).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": _aabb,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"use_on": _use_on,
			"step": step,
			"hint": SluiceHints.fill,
			"mesh": _mesh,
			"redraw": true,
		}},
		"place_item": [is_sluice_item, set_in_stream],
		"rmb_hint": SluiceHints.rmb,   # panning too: it sat here before the registry
	}


static func _aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	return AABB(p - Vector3(0.5, 0, 0.5), Vector3(1.0, 0.35, 1.0))


static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, _st: Dictionary, _target: Dictionary) -> Dictionary:
	return add(a, pid, id, e, addr)   # a load shovelled in


static func _mesh(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	PieceMeshes.sluice_mesh(ev, e, root, mat)
	return null
