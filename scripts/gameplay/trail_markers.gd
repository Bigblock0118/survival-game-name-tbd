class_name TrailMarkers
extends RefCounted
## Trail markers (Block, 2026-12-22: "simple, easy to do ways to mark trails
## for ease of returning home and traveling"). Three first-day markers, each
## costing next to nothing:
##
## - A cairn: with a stone in hand (rubble of any rock, or a knapping stone)
##   and C set to "stack a cairn", right-click the ground to set the first
##   stone; right-click any stone onto the cairn to add one, up to
##   max_stones, and one more lays a long pointer stone on top that points
##   the way you face. E (or hold E) takes the top stone back.
##   Entity {"type": "cairn", "pos", "yaw" (the way it points; model +Z),
##   "stones": [stacks], "pointer": stack or absent, "by"}.
## - A marker stick: with a stick in hand and C set to "push it in as a
##   marker", right-click the ground; it leans the way you face. Right-click
##   cut grass, birch bark or cloth onto it to tie it on. E pulls it up.
##   Entity {"type": "marker_stick", "pos", "yaw", "stack", "tie": stack or
##   absent, "by"}.
## - A blaze: right-click a standing tree with a blade (tool data carve or
##   chop): a patch of bark cut away to the pale wood, facing you, kept on the
##   tree as `blazes` ([[angle, made_hour], ...], angle round from south as
##   sap taps). It weathers grey and grows over with time (BlazeViews).
## - A torch for night (Block chose all five markers, question 2110): right-click
##   a torch, lit or not, onto a cairn or a marker stick to wedge it between
##   the top stones or tie it to the stick. It becomes an ordinary light set
##   down (Lights, entity "light" with "in": the marker's id; the marker keeps
##   "torch": its id), so it burns its normal time, rain puts it out, it lights
##   from yours and E takes it back. E on the marker takes the torch first.
##
## Everything goes through request_place / request_interact, so co-op
## clients use them as they are (the C choice rides in the target as
## "marker"). Settings: data/survival.json "trail_markers".

const CAIRN := "cairn"
const STICK := "marker_stick"


static func cfg(part: String) -> Dictionary:
	return (GameData.survival_cfg("trail_markers").get(part, {}) as Dictionary)


# --- what marks ---------------------------------------------------------------

## A stone that can go on a cairn: rubble (anything fitted as dry stone
## without mortar; bricks aren't stones) or an item listed in cairn
## "stones" (the knapping stone).
static func is_stone(item_id: String) -> bool:
	if DryStone.fits(item_id):
		return DryStone.mortar_of(item_id) == ""
	return (cfg("cairn").get("stones", []) as Array).has(item_id)


static func is_stick(item_id: String) -> bool:
	return item_id == str(cfg("stick").get("item", "stick"))


## Items C can set to mark a trail with (a stone or a stick).
static func marks_with(item_id: String) -> bool:
	return is_stone(item_id) or is_stick(item_id)


## The look a tie item gives a marker stick ("" when it isn't one).
static func tie_look(item_id: String) -> String:
	return str((cfg("stick").get("ties", {}) as Dictionary).get(item_id, ""))


## Can this item cut a blaze? (a blade: carve or chop in its tool data)
static func cuts_blaze(item_id: String) -> bool:
	var td := ToolDefs.tool_data(item_id)
	for k in cfg("blaze").get("tools", []):
		if td.has(str(k)):
			return true
	return false


## The rock a stone stack is ("granite", "chert"...), for its colour.
static func rock_of(st: Dictionary) -> String:
	var m := str(GameData.item(str(st.get("item", ""))).get("material", ""))
	return m if m != "" else ItemDefs.stone_of(st)


## The unit direction the player looks across the ground.
static func look_of(a: GameAuthority, pid: int) -> Vector3:
	var yaw := float(a.players[pid].get("yaw", 0.0))
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


static func yaw_of(look: Vector3) -> float:
	return atan2(look.x, look.z)


# --- placing on the ground ----------------------------------------------------

## Right-click with C set to mark: a stone or stick aimed at the top of the ground.
static func wants_place(_a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	return bool(target.get("marker", false)) and marks_with(item_id) and target.get("kind", "") == "voxel"


## Where a marker set on `target` stands, or {"why"} when it can't.
static func spot(a: GameAuthority, target: Dictionary, radius: float) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return {"why": "Set a trail marker on top of the ground."}
	var mc: Vector3i = target["micro"]
	if not a.world.is_solid_micro(mc.x, mc.y, mc.z) or a.world.is_solid_micro(mc.x, mc.y + 1, mc.z):
		return {"why": "Set a trail marker on top of the ground."}
	var c := GameAuthority.micro_center(mc)
	var hit: Vector3 = target.get("position", c)
	var pos := Vector3(hit.x, float(mc.y + 1) * VoxelDefs.MICRO_SIZE, hit.z)
	if not PlacedThings.is_free(a, pos, radius):
		return {"why": "Something stands there already."}
	return {"pos": pos}


static func place(a: GameAuthority, pid: int, addr: String, item_id: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	var stick := is_stick(item_id)
	var s := spot(a, target, float(cfg("stick" if stick else "cairn").get("radius_m", 0.3)))
	if s.has("why"):
		return a._fail(pid, str(s["why"]))
	var pos: Vector3 = s["pos"]
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var yaw := yaw_of(look_of(a, pid))
	var id: int
	if stick:
		id = a.entities.add({"type": STICK, "pos": pos, "yaw": yaw, "stack": piece, "by": pid}, true)
		a.feedback.emit(pid, "You push the stick into the ground, leaning the way you face. Tie cut grass, birch bark or cloth to its top to make it stand out.")
		return {"ok": true, "action": "marker_stick", "id": id, "position": pos}
	id = a.entities.add({"type": CAIRN, "pos": pos, "yaw": yaw, "stones": [piece], "by": pid}, true)
	a.feedback.emit(pid, "You set a stone down to start a cairn. Right-click more stones onto it to build it up.")
	return {"ok": true, "action": "cairn", "id": id, "position": pos}


# --- building up, tying, taking down -------------------------------------------

## A held item right-clicked onto a cairn or a marker stick.
static func use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary, _target: Dictionary) -> Dictionary:
	var item := str(st["item"])
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if Lights.is_torch(item):
		return _set_torch(a, pid, id, e, addr)
	if e["type"] == CAIRN:
		return _add_stone(a, pid, id, e, addr, item)
	return _tie(a, pid, id, e, addr, item)


static func _add_stone(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, item: String) -> Dictionary:
	if not is_stone(item):
		return a._fail(pid, "Only stones go on a cairn.")
	if e.has("pointer"):
		return a._fail(pid, "The cairn is finished: its pointer stone is on top. E takes stones off.")
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var stones: Array = e["stones"]
	if stones.size() < int(cfg("cairn").get("max_stones", 5)):
		stones.append(piece)
		a.entities.changed(id)
		_move_torch(a, e)
		a.feedback.emit(pid, "The cairn stands %d stones high." % stones.size())
		return {"ok": true, "action": "cairn_stone", "id": id, "position": e["pos"]}
	e["pointer"] = piece
	e["yaw"] = yaw_of(look_of(a, pid))
	a.entities.changed(id)
	_move_torch(a, e)
	a.feedback.emit(pid, "You lay a long stone across the top, pointing the way you face.")
	return {"ok": true, "action": "cairn_pointer", "id": id, "position": e["pos"]}


static func _tie(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, item: String) -> Dictionary:
	if tie_look(item) == "":
		return a._fail(pid, "Tie cut grass, birch bark or cloth to the marker stick.")
	if e.has("tie"):
		return a._fail(pid, "Something is tied to it already.")
	e["tie"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You tie the %s round the top of the stick." % ItemDefs.item_name(item).to_lower())
	return {"ok": true, "action": "marker_tie", "id": id, "position": e["pos"]}


## The id of the torch set in marker `e`, or -1 (it may have burned away or
## been taken back on its own since).
static func torch_of(a: GameAuthority, e: Dictionary) -> int:
	var tid := int(e.get("torch", -1))
	if tid < 0:
		return -1
	var t := a.entities.get_entity(tid)
	if t.get("type", "") != Lights.PLACED or int(t.get("in", -1)) != int(e["id"]):
		return -1
	return tid


## Where a torch set in marker `e` stands (a light's pos is the foot of its
## model, which sinks 8 cm below it): between a cairn's top stones, beside
## its pointer; tied along the top of a marker stick, its head above the tip.
static func torch_pos(e: Dictionary) -> Vector3:
	var p: Vector3 = e["pos"]
	var yaw := float(e.get("yaw", 0.0))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	if e["type"] == CAIRN:
		var h := MarkerVoxels.cairn_height((e["stones"] as Array).size(), false)
		return p + Vector3(0.0, h - 0.04, 0.0) + side * (0.06 if e.has("pointer") else 0.0)
	var top := MarkerVoxels.stick_top().rotated(Vector3.UP, yaw)
	var y := top.y - 0.45
	return p + Vector3(top.x, 0.0, top.z) * (y / top.y) + Vector3(0.0, y, 0.0) + side * 0.035


## Keep a torch set in a cairn on top as stones go on.
static func _move_torch(a: GameAuthority, e: Dictionary) -> void:
	var tid := torch_of(a, e)
	if tid >= 0:
		a.entities.get_entity(tid)["pos"] = torch_pos(e)
		a.entities.changed(tid)


static func _set_torch(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if torch_of(a, e) >= 0:
		return a._fail(pid, "A torch is set in it already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var lid := a.entities.add({"type": Lights.PLACED, "pos": torch_pos(e), "stack": st, "in": id}, true)
	e["torch"] = lid
	a.entities.changed(id)
	var how := "wedge the torch between the cairn's top stones" if e["type"] == CAIRN else "tie the torch to the top of the stick"
	var lit := Lights.is_lit(a, st)
	a.feedback.emit(pid, "You %s%s. E takes it back." % [how, ": it burns there and shows the way at night" if lit else ". Light it from a lit torch to show the way at night"])
	return {"ok": true, "action": "marker_torch", "id": id, "light": lid, "position": e["pos"]}


## E: the top stone back off a cairn (the last one takes it away), or pull
## a marker stick up with its tie.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var tid := torch_of(a, e)
	if tid >= 0:
		var took := Lights.take(a, pid, tid, a.entities.get_entity(tid))
		if bool(took.get("ok", false)):
			e.erase("torch")
			a.entities.changed(id)
			a.feedback.emit(pid, "You take the torch back out.")
		return took
	if e["type"] == STICK:
		var back: Array = [e["stack"]]
		if e.has("tie"):
			back.append(e["tie"])
		# Reserve space for both parts before giving either one. A failed
		# second add would leave the first part on the marker and in hand.
		var trial := a.inventory(pid).duplicate(true)
		for s in back:
			if Inventory.add(trial, s) != int(s["count"]):
				return a._fail(pid, "No room to carry it.")
		for s in back:
			Inventory.add(a.inventory(pid), s)
		a.entities.remove(id)
		a.inventory_changed.emit(pid)
		Ownership.tell_owner(a, e, pid, "pulled up your marker stick.")
		a.feedback.emit(pid, "You pull the marker stick up.")
		return {"ok": true, "action": "take_marker", "id": id}
	var top: Dictionary
	if e.has("pointer"):
		top = e["pointer"]
	else:
		top = (e["stones"] as Array).back()
	if a.give_stack(pid, top) <= 0:
		return a._fail(pid, "No room to carry the stone.")
	if e.has("pointer"):
		e.erase("pointer")
	else:
		(e["stones"] as Array).pop_back()
	a.inventory_changed.emit(pid)
	if (e["stones"] as Array).is_empty():
		a.entities.remove(id)
		Ownership.tell_owner(a, e, pid, "took down your cairn.")
		a.feedback.emit(pid, "You take the last stone: the cairn is gone.")
		return {"ok": true, "action": "take_marker", "id": id}
	a.entities.changed(id)
	a.feedback.emit(pid, "You lift a stone off the cairn.")
	return {"ok": true, "action": "take_cairn_stone", "id": id}


# --- blazes ---------------------------------------------------------------------

## Right-click a standing tree with a blade.
static func wants_blaze(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity" or not cuts_blaze(item_id):
		return false
	return a.entities.get_entity(int(target["id"])).get("type", "") == "tree"


## The blazes on a tree: [[angle, made_hour], ...].
static func blazes(e: Dictionary) -> Array:
	return e.get("blazes", [])


## How weathered a blaze cut at made_h is now: 0 fresh, 1 grey, above 1
## grown over (gone).
static func blaze_age(made_h: float, now: float) -> float:
	var c := cfg("blaze")
	var days := (now - made_h) / 24.0
	if days >= float(c.get("heal_days", 224.0)):
		return 2.0
	var f := float(c.get("fresh_days", 28.0))
	var g := float(c.get("grey_days", 56.0))
	return clampf((days - f) / maxf(0.001, g - f), 0.0, 1.0)


static func cut_blaze(a: GameAuthority, pid: int, _addr: String, item_id: String, target: Dictionary) -> Dictionary:
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	var tp: Vector3 = e["pos"]
	if not a._in_reach(pid, tp + Vector3(0, float(cfg("blaze").get("height_m", 1.5)), 0)) and not a._in_reach(pid, target.get("position", tp)):
		return a._fail(pid, "Too far away: stand by the trunk.")
	var to: Vector3 = (a.players[pid]["pos"] as Vector3) - tp
	if Vector2(to.x, to.z).length() < 0.01:
		to = -look_of(a, pid)
	var ang := atan2(to.x, to.z)
	var now := a.clock.hours
	var same := deg_to_rad(float(cfg("blaze").get("same_deg", 50.0)))
	var list: Array = []
	var fresh := false
	for b in blazes(e):
		if blaze_age(float(b[1]), now) > 1.0:
			continue   # grown over: gone
		if absf(angle_difference(float(b[0]), ang)) < same:
			list.append([float(b[0]), now])   # cut fresh again
			fresh = true
		else:
			list.append(b)
	if not fresh:
		if list.size() >= int(cfg("blaze").get("max", 2)):
			list.pop_front()
		list.append([ang, now])
	e["blazes"] = list
	a.entities.changed(id)
	a.feedback.emit(pid, "You freshen the blaze: pale wood shows again." if fresh else
		"You cut a blaze through the bark with the %s: pale wood that shows a long way. It greys with time." % ItemDefs.item_name(item_id).to_lower())
	return {"ok": true, "action": "blaze", "id": id, "position": target.get("position", tp)}


# --- views, boxes, checks -------------------------------------------------------

static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	if e["type"] == STICK:
		var top := MarkerVoxels.stick_top().rotated(Vector3.UP, float(e.get("yaw", 0.0)))
		var lo := Vector3(minf(0.0, top.x), 0.0, minf(0.0, top.z)) - Vector3(0.08, 0.0, 0.08)
		var hi := Vector3(maxf(0.0, top.x), top.y, maxf(0.0, top.z)) + Vector3(0.08, 0.05, 0.08)
		return AABB(p + lo, hi - lo)
	var h := MarkerVoxels.cairn_height((e["stones"] as Array).size(), e.has("pointer"))
	return AABB(p - Vector3(0.26, 0.0, 0.26), Vector3(0.52, maxf(0.15, h), 0.52))


## The rock a cairn is drawn as: its first stone's.
static func cairn_rock(e: Dictionary) -> String:
	var stones: Array = e.get("stones", [])
	return "granite" if stones.is_empty() else rock_of(stones[0])


static func mesh_hook(_ev: EntityViews, e: Dictionary, _root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	if e["type"] == STICK:
		var tie := ""
		var dye := Color(0, 0, 0, 0)
		if e.has("tie"):
			var ts: Dictionary = e["tie"]
			tie = tie_look(str(ts["item"]))
			if Dyes.of(ts) != "":
				dye = Dyes.recolour(MarkerVoxels.TIE["cloth"][0], "%s%s:%s" % [Dyes.SPEC, Dyes.of(ts), str(ts.get("dye_how", "dyed"))])
		mi.mesh = MarkerVoxels.stick(tie, dye)
	else:
		mi.mesh = MarkerVoxels.cairn((e["stones"] as Array).size(), cairn_rock(e), e.has("pointer"))
	mi.rotation.y = float(e.get("yaw", 0.0))
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


## A line for the target box.
static func describe(e: Dictionary) -> String:
	if e["type"] == STICK:
		if e.has("tie"):
			return "A stick pushed into the ground with %s tied at the top, leaning the way the trail goes." % ItemDefs.item_name(str(e["tie"]["item"])).to_lower()
		return "A stick pushed into the ground, leaning the way the trail goes."
	var n := (e["stones"] as Array).size()
	if e.has("pointer"):
		return "A cairn of %d stones with a long stone on top pointing the way." % n
	return "A cairn of %d stone%s." % [n, "" if n == 1 else "s"]


## Startup check of data/survival.json "trail_markers" (GameData).
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db["survival"] as Dictionary).get("trail_markers", {})
	var items: Dictionary = db["items"]
	var cairn: Dictionary = c.get("cairn", {})
	for k in ["max_stones", "radius_m"]:
		if float(cairn.get(k, 0.0)) <= 0.0:
			errors.append("survival trail_markers cairn: '%s' must be above 0" % k)
	for s in cairn.get("stones", []):
		if not items.has(str(s)):
			errors.append("survival trail_markers cairn stones: unknown item '%s'" % s)
	var stick: Dictionary = c.get("stick", {})
	if not items.has(str(stick.get("item", ""))):
		errors.append("survival trail_markers stick: unknown item '%s'" % stick.get("item", ""))
	for t in (stick.get("ties", {}) as Dictionary):
		if not items.has(str(t)):
			errors.append("survival trail_markers stick ties: unknown item '%s'" % t)
		elif not MarkerVoxels.TIE.has(str(stick["ties"][t])):
			errors.append("survival trail_markers stick ties: '%s' has no look '%s'" % [t, stick["ties"][t]])
	var blaze: Dictionary = c.get("blaze", {})
	for k in ["height_m", "max", "same_deg", "fresh_days", "grey_days", "heal_days", "view_m"]:
		if float(blaze.get(k, 0.0)) <= 0.0:
			errors.append("survival trail_markers blaze: '%s' must be above 0" % k)
	if float(blaze.get("grey_days", 0.0)) <= float(blaze.get("fresh_days", 0.0)) or float(blaze.get("heal_days", 0.0)) <= float(blaze.get("grey_days", 0.0)):
		errors.append("survival trail_markers blaze: fresh_days < grey_days < heal_days")


## Systems registry hooks (question 1603; docs/design/system-registry.md).
static func _place_wants(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	return wants_place(a, item_id, target) or wants_blaze(a, item_id, target)


static func _place_use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	var item := str(st["item"])
	if wants_blaze(a, item, target):
		return cut_blaze(a, pid, addr, item, target)
	return place(a, pid, addr, item, target)


static func system_hooks() -> Dictionary:
	var hooks := {
		"aabb": aabb,
		"interact": interact,
		"take_up": true,
		"takes": true,
		"use_on": use_on,
		"hint": MarkerHints.fill,
		"mesh": mesh_hook,
		"redraw": true,
	}
	return {
		"types": {CAIRN: hooks, STICK: hooks.duplicate()},
		"place_on": [_place_wants, _place_use],
		"rmb_hint": MarkerHints.rmb,
	}
