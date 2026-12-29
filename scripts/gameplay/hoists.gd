class_name Hoists
extends RefCounted
## Hoists: a pulley block hung under a beam or ledge with a rope down to a
## hook (Block, question 1740, 2026-12-21: a hoist with a hook; a second
## pulley doubles the lift, slower; ladders take light loads only).
##
## Right-click a pulley block onto the underside of a beam, rafter or ledge
## while carrying a rope: the pulley is hung there and the rope let down to
## the ground, the hook at its foot. Right-click held goods onto the hoist
## to hang them on the hook (up to hook_stacks stacks), or E with empty
## hands at the hook to hook a log lying beside it. Hold the left mouse
## button on the rope to haul the hook up (sneaking lets it down), at
## haul_mps; one pulley lifts lift_kg. Right-click a second pulley block
## onto the hoist for a block and tackle: twice the weight, half the speed.
## E at the hook takes the goods off one stack at a time, or unhooks the
## log; with nothing on it, E unhooks the pulley and coils the rope.
##
## A pole tripod (Block, question 1746): right-click the pulley block onto
## the top of the ground while carrying three poles and a lashing, and the
## poles are stood up over the spot, lashed at the top, with the pulley
## hung from the lashing. Aimed at the edge of a pit or a well, the tripod
## stands over the hole, its legs on the ground round it. Taking the hoist
## down gives the poles and lashing back too.
##
## The hoist is an entity {"type": "hoist", "pos": where the pulley hangs
## (the underside it was hung from), "bottom": the ground under the hook,
## "hook": the height the hook's load sits at (bottom to top_of), "blocks":
## the pulley block stacks (1 or 2), "rope": the rope stack, "goods": the
## stacks on the hook, "log": a hooked log (its entity without id, pos,
## dir and type, as a hauler keeps one), "tripod": on a pole tripod,
## {"feet": where its three legs stand, "parts": the pole and lashing
## stacks}, "by": who hung it}. Settings: data/survival.json "rope_works"
## "hoist" (and its "tripod").

const TYPE := "hoist"
const ITEM := "pulley_block"
const ROPE := "rope"
const HOOK_DROP := 1.0   # the load hangs at least this far under the pulley at the top (hook, sling and load)
const POLE := "pole"
const LASHING := "cordage"


static func cfg() -> Dictionary:
	return (GameData.survival_cfg("rope_works").get("hoist", {}) as Dictionary)


static func pulleys(e: Dictionary) -> int:
	return clampi((e.get("blocks", []) as Array).size(), 1, 2)


## The highest the load can be hauled: just under the pulley.
static func top_of(e: Dictionary) -> float:
	return (e["pos"] as Vector3).y - HOOK_DROP


## Where the hook is (the load's foot), for reach and the hint.
static func hook_point(e: Dictionary) -> Vector3:
	var p: Vector3 = e["pos"]
	return Vector3(p.x, float(e.get("hook", e.get("bottom", p.y))), p.z)


static func at_top(e: Dictionary) -> bool:
	return float(e.get("hook", 0.0)) >= top_of(e) - 0.01


static func at_bottom(e: Dictionary) -> bool:
	return float(e.get("hook", 0.0)) <= float(e.get("bottom", 0.0)) + 0.01


## Most it lifts: lift_kg, times tackle_mult with a second pulley.
static func lift_kg(e: Dictionary) -> float:
	var c := cfg()
	return float(c.get("lift_kg", 50.0)) * (float(c.get("tackle_mult", 2.0)) if pulleys(e) >= 2 else 1.0)


## What hangs on the hook.
static func load_kg(e: Dictionary) -> float:
	var kg := 0.0
	for st in e.get("goods", []):
		kg += Inventory.stack_weight(st)
	if e.has("log"):
		kg += Haulers.log_kg(e["log"])
	return kg


## The reach and aiming box: the rope from the pulley to the ground.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var lo := Vector3(p.x - 0.3, float(e.get("bottom", p.y - 1.0)), p.z - 0.3)
	var hi := Vector3(p.x + 0.3, p.y, p.z + 0.3)
	return AABB(lo, hi - lo)


# ---------------------------------------------------------------------------
# Hanging it
# ---------------------------------------------------------------------------

static func is_pulley(item: String) -> bool:
	return item == ITEM


static func tripod_cfg() -> Dictionary:
	return (cfg().get("tripod", {}) as Dictionary)


## Which way the player faces the spot they aim at (flat), for a tripod
## stood at an edge.
static func look_of(a: GameAuthority, pid: int, target: Dictionary) -> Vector3:
	if not a.players.has(pid):
		return Vector3(0, 0, -1)
	var yaw := float(a.players[pid].get("yaw", 0.0))
	var look := Vector3(-sin(yaw), 0.0, -cos(yaw))
	if target.has("position"):
		var to := (target["position"] as Vector3) - (a.players[pid]["pos"] as Vector3)
		if Vector2(to.x, to.z).length() > 0.05:
			look = Vector3(to.x, 0.0, to.z)
	return look


## Where a pulley right-clicked at `target` would hang: {ok, pos, bottom}
## (and "tripod": {feet} on a tripod) or {ok: false, why}. The underside of
## something solid and firm (a beam, a rafter, a ledge), with open air down
## to the ground; or the top of the ground, on a pole tripod (plan_tripod).
static func plan(world: VoxelWorld, target: Dictionary, entities: EntityManager = null, look := Vector3(0, 0, -1)) -> Dictionary:
	if target.get("kind", "") == "voxel" and target.get("normal", Vector3i.ZERO) == Vector3i(0, 1, 0) and target.has("micro"):
		return plan_tripod(world, target, entities, look)
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, -1, 0) or not target.has("position"):
		return {"ok": false, "why": "Hang the pulley under something (a beam, a rafter or a ledge), or stand it on a pole tripod: aim at the ground carrying three poles and a lashing."}
	var mc: Vector3i = target["micro"]
	if VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
		return {"ok": false, "why": "Loose ground won't hold a pulley."}
	var hit: Vector3 = target["position"]
	var pos := Vector3((float(mc.x) + 0.5) * VoxelDefs.MICRO_SIZE, hit.y, (float(mc.z) + 0.5) * VoxelDefs.MICRO_SIZE)
	# Down the cell column under it to the first solid cell: the ground.
	var c := cfg()
	var y := floori(hit.y * 2.0 - 0.001)
	var lowest := floori((hit.y - float(c.get("rope_m", 12.0))) * 2.0)
	while y >= lowest and not world.is_solid_micro(mc.x, y, mc.z):
		y -= 1
	if y < lowest:
		return {"ok": false, "why": "The rope won't reach the ground from here: at most %s." % Units.length(float(c.get("rope_m", 12.0)), 0)}
	var bottom := float(y + 1) * VoxelDefs.MICRO_SIZE
	if pos.y - bottom < float(c.get("min_drop_m", 1.5)):
		return {"ok": false, "why": "Too low to hoist anything: hang it higher."}
	if _hoist_near(entities, pos):
		return {"ok": false, "why": "A hoist hangs here already."}
	return {"ok": true, "pos": pos, "bottom": bottom}


static func _hoist_near(entities: EntityManager, pos: Vector3) -> bool:
	if entities == null:
		return false
	for o in entities.near(pos, 3.0, TYPE):
		if Vector2(o["pos"].x - pos.x, o["pos"].z - pos.z).length() < (1.0 if o.has("tripod") else 0.4):
			return true
	return false


## A pole tripod over the spot aimed at (Block, question 1746): its middle
## over the aimed block, or over the next block the way the player faces
## when that is a hole (a pit or a well), its three legs spread_m out on
## the ground round it (each within rise_m of the aimed ground), lashed
## apex_m above them; the pulley hangs from the lashing and the rope goes
## down the middle to the ground or the hole's floor (at most rope_m).
static func plan_tripod(world: VoxelWorld, target: Dictionary, entities: EntityManager, look: Vector3) -> Dictionary:
	var mc: Vector3i = target["micro"]
	if VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
		return {"ok": false, "why": "The tripod's legs won't stand firm on loose ground."}
	var tc := tripod_cfg()
	var c := cfg()
	var ground := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var block := Vector3i(floori(mc.x / 2.0), 0, floori(mc.z / 2.0))
	var dir := Vector3i(0, 0, -1)
	if absf(look.x) > absf(look.z):
		dir = Vector3i(1 if look.x > 0.0 else -1, 0, 0)
	elif look.z != 0.0:
		dir = Vector3i(0, 0, 1 if look.z > 0.0 else -1)
	var over := block + dir
	if not world.is_solid_micro(over.x * 2, mc.y, over.z * 2) and not world.is_solid_micro(over.x * 2 + 1, mc.y, over.z * 2 + 1) \
			and not world.is_solid_micro(over.x * 2, mc.y - 1, over.z * 2):
		block = over   # the edge of a hole: stand the tripod over it
	var mid := Vector3(float(block.x) + 0.5, ground, float(block.z) + 0.5)
	var spread := float(tc.get("spread_m", 1.1))
	var rise := float(tc.get("rise_m", 1.5))
	var feet: Array = []
	var yaw0 := atan2(float(dir.x), float(dir.z))
	var sum := 0.0
	for k in 3:
		var ang := yaw0 + PI + TAU * float(k) / 3.0
		var fx := mid.x + sin(ang) * spread
		var fz := mid.z + cos(ang) * spread
		var cx := floori(fx * 2.0)
		var cz := floori(fz * 2.0)
		var y := floori((ground + rise) * 2.0)
		var lowest := floori((ground - rise) * 2.0)
		while y >= lowest and not world.is_solid_micro(cx, y, cz):
			y -= 1
		if y < lowest or world.is_solid_micro(cx, y + 1, cz):
			return {"ok": false, "why": "The tripod needs firm ground round the spot for its three legs."}
		if VoxelDefs.is_loose(world.get_micro(cx, y, cz)):
			return {"ok": false, "why": "The tripod's legs won't stand firm on loose ground."}
		var fy := float(y + 1) * VoxelDefs.MICRO_SIZE
		feet.append(Vector3(fx, fy, fz))
		sum += fy
	var pos := Vector3(mid.x, sum / 3.0 + float(tc.get("apex_m", 2.6)), mid.z)
	# Down the middle to the ground, or the floor of the hole.
	var cx := floori(pos.x * 2.0)
	var cz := floori(pos.z * 2.0)
	var y := floori(pos.y * 2.0)
	if world.is_solid_micro(cx, y, cz):
		return {"ok": false, "why": "No room overhead for the tripod."}
	var lowest := floori((pos.y - float(c.get("rope_m", 12.0))) * 2.0)
	while y >= lowest and not world.is_solid_micro(cx, y, cz):
		y -= 1
	if y < lowest:
		return {"ok": false, "why": "The rope won't reach the bottom from here: at most %s." % Units.length(float(c.get("rope_m", 12.0)), 0)}
	var bottom := float(y + 1) * VoxelDefs.MICRO_SIZE
	if pos.y - bottom < float(c.get("min_drop_m", 1.5)):
		return {"ok": false, "why": "No room under the tripod to hoist anything."}
	if _hoist_near(entities, pos):
		return {"ok": false, "why": "A hoist stands here already."}
	return {"ok": true, "pos": pos, "bottom": bottom, "tripod": {"feet": feet}}


## What a tripod still needs from what the player carries ("" when they
## have it all): tripod.poles poles and a lashing.
static func tripod_missing(inv: Dictionary) -> String:
	var need := int(tripod_cfg().get("poles", 3))
	var have := Inventory.count_item(inv, POLE)
	if have < need:
		return "carry %d poles and a lashing to stand a tripod (%d more poles)" % [need, need - have]
	if Inventory.count_item(inv, LASHING) < 1:
		return "carry a cordage lashing to tie the tripod's poles"
	return ""


## Right-click a pulley block onto an underside: hang a hoist (taking a
## rope from what you carry).
static func hang(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") == "entity":
		var he := a.entities.get_entity(int(target["id"]))
		if str(he.get("type", "")) == TYPE:
			return add_pulley(a, pid, int(target["id"]), he, addr)
	var p := plan(a.world, target, a.entities, look_of(a, pid, target))
	if not p["ok"]:
		return a._fail(pid, str(p["why"]))
	var on_tripod := p.has("tripod")
	if not a._in_reach(pid, (target["position"] as Vector3) if on_tripod and target.has("position") else (p["pos"] as Vector3)):
		return a._fail(pid, "Too far away.")
	var inv := a.inventory(pid)
	if Inventory.count_item(inv, ROPE) < 1:
		return a._fail(pid, "Carry a rope to run through it: the pulley hangs on its strop, the rope goes down to the hook.")
	if on_tripod:
		var miss := tripod_missing(inv)
		if miss != "":
			return a._fail(pid, "To stand the pulley on a tripod, %s." % miss)
	var block := Inventory.remove(inv, addr, 1)
	var rope: Dictionary = Inventory.take_item(inv, ROPE, 1)[0]
	var bottom := float(p["bottom"])
	var e := {"type": TYPE, "pos": p["pos"], "bottom": bottom, "hook": bottom, "blocks": [block], "rope": rope,
		"goods": [], "by": pid}
	if on_tripod:
		var parts: Array = Inventory.take_item(inv, POLE, int(tripod_cfg().get("poles", 3)))
		parts.append_array(Inventory.take_item(inv, LASHING, 1))
		e["tripod"] = {"feet": (p["tripod"] as Dictionary)["feet"], "parts": parts}
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	if on_tripod:
		a.feedback.emit(pid, "You stand the three poles up, lash them at the top and hang the pulley from the lashing, the rope down to the hook %s below. Hang goods on the hook or hook a log, then hold the left mouse button on the rope to haul it up." % Units.length(p["pos"].y - bottom, 1))
	else:
		a.feedback.emit(pid, "You hang the pulley and run the rope through it down to the hook, %s below. Hang goods on the hook or hook a log, then hold the left mouse button on the rope to haul it up." % Units.length(p["pos"].y - bottom, 1))
	return {"ok": true, "action": "hang_hoist", "id": id, "position": p["pos"]}


## Right-click a second pulley block onto a hoist: a block and tackle.
static func add_pulley(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if pulleys(e) >= 2:
		return a._fail(pid, "It has two pulleys already.")
	if not (a._in_reach(pid, hook_point(e)) or a._in_reach(pid, e["pos"])):
		return a._fail(pid, "Too far away: reach the hook or the pulley.")
	(e["blocks"] as Array).append(Inventory.remove(a.inventory(pid), addr, 1))
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You hang the second pulley on the hook and reeve the rope through both: a block and tackle. It lifts %s now, at half the speed." % Units.mass(lift_kg(e)))
	return {"ok": true, "action": "add_pulley", "id": id}


# ---------------------------------------------------------------------------
# Loading and hauling
# ---------------------------------------------------------------------------

## A held item right-clicked onto the hoist: a pulley block makes a tackle;
## anything else hangs on the hook.
static func use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	if str(st.get("item", "")) == ITEM and pulleys(e) < 2:
		return add_pulley(a, pid, id, e, addr)
	if not a._in_reach(pid, hook_point(e)):
		return a._fail(pid, "Reach the hook to hang that on it.")
	if e.has("log"):
		return a._fail(pid, "A log hangs on the hook.")
	if (e["goods"] as Array).size() >= int(cfg().get("hook_stacks", 4)):
		return a._fail(pid, "The hook holds no more.")
	if load_kg(e) + Inventory.stack_weight(st) > lift_kg(e) + 0.001:
		return a._fail(pid, "Too heavy for the hoist: it lifts %s%s." % [Units.mass(lift_kg(e)), "" if pulleys(e) >= 2 else " (a second pulley doubles that)"])
	var piece := Inventory.remove(a.inventory(pid), addr, int(st["count"]))
	(e["goods"] as Array).append(piece)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You hang the %s on the hook (%s)." % [Inventory.label(piece).to_lower(), Units.mass(load_kg(e))])
	return {"ok": true, "action": "hook_goods", "id": id}


## E at the hook: take goods off, unhook the log, hook a log lying by it,
## or, with nothing on it, take the hoist down.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var hp := hook_point(e)
	if not a._in_reach(pid, hp) and not a._in_reach(pid, hp + Vector3(0, 0.5, 0)):
		return a._fail(pid, "Reach the hook first: hold the left mouse button on the rope to haul it up, or sneak to let it down.")
	if not (e["goods"] as Array).is_empty():
		var st: Dictionary = (e["goods"] as Array).pop_back()
		var got := a.give_stack(pid, st)
		if got < int(st["count"]):
			var rest := st.duplicate(true)
			Inventory.drop_front(rest, got)
			a._spawn_item(rest, a.players[pid]["pos"] + Vector3(0, 0.1, 0))
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		a.feedback.emit(pid, "You take the %s off the hook." % Inventory.label(st).to_lower())
		return {"ok": true, "action": "unhook_goods", "id": id}
	if e.has("log"):
		return _unhook_log(a, pid, id, e)
	var lg := _log_by_hook(a, e)
	if not lg.is_empty():
		return _hook_log(a, pid, id, e, lg)
	return _take_down(a, pid, id, e)


static func _log_by_hook(a: GameAuthority, e: Dictionary) -> Dictionary:
	if not at_bottom(e):
		return {}
	var hp := hook_point(e)
	var reach := float(cfg().get("log_reach_m", 2.0))
	var best := {}
	var best_d := reach
	for lg in a.entities.near(hp, reach + 6.0, "log"):
		var mid: Vector3 = (lg["pos"] as Vector3) + (lg["dir"] as Vector3) * float(lg.get("length", 1.0)) * 0.5
		var d := Vector2(mid.x - hp.x, mid.z - hp.z).length()
		if d <= best_d:
			best_d = d
			best = lg
	return best


static func _hook_log(a: GameAuthority, pid: int, id: int, e: Dictionary, lg: Dictionary) -> Dictionary:
	var keep := lg.duplicate(true)
	for k in ["id", "pos", "dir", "type"]:
		keep.erase(k)
	var kg := Haulers.log_kg(keep)
	if kg > lift_kg(e) + 0.001:
		return a._fail(pid, "The log is too heavy for the hoist (%s; it lifts %s%s). Cut it shorter, or let it season." % [
			Units.mass(kg), Units.mass(lift_kg(e)), "" if pulleys(e) >= 2 else ", a second pulley doubles that"])
	a.entities.remove(int(lg["id"]))
	e["log"] = keep
	a.entities.changed(id)
	a.feedback.emit(pid, "You sling the log on the hook (%s). Hold the left mouse button on the rope to haul it up." % Units.mass(kg))
	return {"ok": true, "action": "hook_log", "id": id}


static func _unhook_log(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var lg: Dictionary = (e["log"] as Dictionary).duplicate(true)
	var r := float(lg.get("radius", 0.2))
	var length := float(lg.get("length", 1.0))
	var hp := hook_point(e)
	var feet: Vector3 = a.players[pid]["pos"]
	var mid := Vector3(hp.x, hp.y, hp.z)
	var dir := Vector3(1, 0, 0)
	if not at_bottom(e):
		# Swung in off the hook and laid down where you stand, along the edge.
		var to := Vector3(feet.x - hp.x, 0.0, feet.z - hp.z)
		if to.length() > 0.05:
			to = to.normalized()
			dir = Vector3(-to.z, 0.0, to.x)
		mid = feet + to * 0.3
	mid.y = a.world.ground_height_at(mid.x, mid.z, maxf(mid.y, feet.y) + 1.0) + r
	lg["type"] = "log"
	lg["dir"] = dir
	lg["pos"] = mid - dir * length * 0.5
	e.erase("log")
	var nid := a.entities.add(lg, true)
	a.entities.changed(id)
	a.feedback.emit(pid, "You unhook the log and let it down.")
	return {"ok": true, "action": "unhook_log", "id": id, "log": nid}


static func _take_down(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var at: Vector3 = a.players[pid]["pos"]
	for st in (e.get("blocks", []) as Array) + [e.get("rope", {})] + ((e.get("tripod", {}) as Dictionary).get("parts", []) as Array):
		if (st as Dictionary).is_empty():
			continue
		var got := a.give_stack(pid, st)
		if got < int(st["count"]):
			var rest: Dictionary = (st as Dictionary).duplicate(true)
			Inventory.drop_front(rest, got)
			a._spawn_item(rest, at + Vector3(0, 0.1, 0))
	a.entities.remove(id)
	a.inventory_changed.emit(pid)
	Ownership.tell_owner(a, e, pid, "took down your hoist.")
	a.feedback.emit(pid, "You unhook the pulley, coil the rope and take the tripod down." if e.has("tripod") else "You unhook the pulley and coil the rope.")
	return {"ok": true, "action": "take_hoist", "id": id}


## Seconds between pulls while the left mouse button is held on it.
static func pull_seconds(_a: GameAuthority, _pid: int, _e: Dictionary) -> float:
	return float(cfg().get("pull_s", 0.4))


## One pull on the rope: the hook goes up (or, sneaking, down) by
## haul_mps over a pull, divided by tackle_mult with two pulleys.
static func pull(a: GameAuthority, pid: int, id: int, e: Dictionary, _tool_id: String, _q: float) -> Dictionary:
	var c := cfg()
	# Paced like any swing, and each pull counts as work for the meters
	# (GameAuthority._rate_ok): hauling tires you (Block, question 1747).
	if not a._rate_ok(pid, pull_seconds(a, pid, e)):
		return a._fail(pid, "")
	var wr := Winches.cord(a, pid, e)   # a powered winch at the top: the pull tugs its cord
	if not wr.is_empty():
		return wr
	var down := bool((a.players.get(pid, {}) as Dictionary).get("sneak", false))
	if not down and load_kg(e) > lift_kg(e) + 0.001:
		return a._fail(pid, "Too heavy to haul up.")
	var step := float(c.get("haul_mps", 0.5)) * float(c.get("pull_s", 0.4)) / (float(c.get("tackle_mult", 2.0)) if pulleys(e) >= 2 else 1.0)
	var was := float(e.get("hook", 0.0))
	var now := clampf(was - step if down else was + step, float(e.get("bottom", was)), top_of(e))
	if absf(now - was) < 0.001:
		return a._fail(pid, "The hook is down." if down else "The hook is up at the pulley.")
	e["hook"] = now
	a.entities.changed(id)
	return {"ok": true, "action": "haul", "id": id, "hook": now}


## A line for the target box.
static func describe(e: Dictionary) -> String:
	var what := "nothing"
	if e.has("log"):
		what = "a log, %s" % Units.mass(Haulers.log_kg(e["log"]))
	elif not (e.get("goods", []) as Array).is_empty():
		var names := []
		for st in e["goods"]:
			names.append(Inventory.label(st).to_lower())
		what = "%s, %s" % [", ".join(names), Units.mass(load_kg(e))]
	return "On the hook: %s. Lifts %s." % [what, Units.mass(lift_kg(e))]


## Startup check of data/survival.json "rope_works" "hoist" (GameData).
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db["survival"] as Dictionary).get("rope_works", {}).get("hoist", {})
	for k in ["rope_m", "min_drop_m", "lift_kg", "tackle_mult", "haul_mps", "pull_s", "hook_stacks", "log_reach_m"]:
		if not c.has(k):
			errors.append("survival rope_works hoist: missing '%s'" % k)
		elif float(c[k]) <= 0.0:
			errors.append("survival rope_works hoist: '%s' must be above 0" % k)
	var tc: Dictionary = c.get("tripod", {})
	for k in ["poles", "spread_m", "apex_m", "rise_m"]:
		if not tc.has(k):
			errors.append("survival rope_works hoist tripod: missing '%s'" % k)
		elif float(tc[k]) <= 0.0:
			errors.append("survival rope_works hoist tripod: '%s' must be above 0" % k)
	for it in [POLE, LASHING]:
		if not (db["items"] as Dictionary).has(it):
			errors.append("rope works: the tripod's item '%s' is missing" % it)
	if not (db["items"] as Dictionary).has(ITEM):
		errors.append("rope works: the item '%s' is missing" % ITEM)


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"spot": false,   # hangs from an edge, posts or a beam: takes no spot on the ground (PlacedThings, question 1651)
			"aabb": aabb,
			"interact": interact,
			"takes": true,
			"use_on": use_on,
			"work_seconds": pull_seconds,
			"work": pull,
			"hint": HoistHints.fill,
			"mesh": HoistVoxels.mesh_hook,
			"restyle": HoistVoxels.restyle,
			"redraw": true,
		}},
		"place_item": [is_pulley, hang],
		"rmb_hint": HoistHints.rmb,
	}
