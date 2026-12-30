class_name TargetHints
extends RefCounted
## The target box under the crosshair: [title, detail, actions] for whatever
## the local player is looking at. Each action is [key, text, possible]; an
## impossible one says what's missing.
##
## This used to be one 370-line function in main.gd that every new system
## added to, so parallel branches collided there (Block's bug-check ranking,
## 2026-12-21). Now each system keeps its own lines in a small helper in this
## folder and this file only picks the helper by what is aimed at:
## - A new kind of entity: give its system a "hint" hook (Systems,
##   docs/design/system-registry.md), or add a `match` line below, and a
##   `fill(c, e, b)` in its own helper (fill the HintBox `b`: title, info, acts; set `b.early`
##   when the whole answer is ready at once).
## - A new right-click line: add an `rmb...` function to the system's helper
##   and one call to it in RmbHints.action, in the place it should be tried.
## - Numbers with units go through Units, as ever.
## Everything here only reads (HintCtx); actions still go through
## GameAuthority.request_*.


## The box for `c.target` (set with HintCtx.look first).
static func info(c: HintCtx) -> Array:
	var t := c.target
	if t.is_empty():
		return _open_air(c, t)
	if t["kind"] == "water":
		return _water(c, t)
	var ht := c.authority.held_tool(c.pid)
	c.tool = ht[0]
	c.tool_q = ht[1]
	var b := HintBox.new()
	if t["kind"] == "entity":
		var e := c.entities.get_entity(t["id"])
		if e.is_empty():
			return ["", "", []]
		_entity(c, e, b)
		if not b.early.is_empty():
			return b.early
		if TakeUp.holds(e):
			b.acts.append(["Hold E", TakeUp.label(e), true])   # pick it up whole (Block, 2026-12-19)
		var rmb := RmbHints.action(c, t)
		if not rmb.is_empty():
			if rmb[0] == "RMB" and RightClick.picks_up(c.authority, t, false, c.pid, c.held()):
				rmb[0] = "Shift+RMB"   # a plain right click picks it up
			b.acts.append(rmb)
		_add_again(c, b)
		_add_eating(c, b)
		return b.result()
	VoxelHints.fill(c, b)
	_add_again(c, b)
	_add_eating(c, b)
	return b.result()


## Nothing aimed at: the fishing line, or mending what you wear.
static func _open_air(c: HintCtx, t: Dictionary) -> Array:
	var st = c.held()
	if st != null and Lifting.held(c.authority, c.pid).is_empty() and not Guard.wants(c.authority, c.pid, t, false):
		var said := RowHints.rmb(c, t, st)
		if not said.is_empty():
			return [ItemDefs.item_name(str(st["item"])), "", [said]]
	return FishingHints.far(c)


## R where a piece was just finished: the same again (CraftAgain).
static func _add_again(c: HintCtx, b: HintBox) -> void:
	var rid := CraftAgain.offer(c.authority, c.pid, c.target)
	if rid != "":
		b.acts.push_front(CraftKeys.row("R", CraftAgain.words(rid), true))


## Holding right click eats the food in hand wherever it is aimed (EatHold),
## so the box says so beside what a tap does here.
static func _add_eating(c: HintCtx, b: HintBox) -> void:
	var st = c.held()
	if st == null or not Lifting.held(c.authority, c.pid).is_empty():
		return
	for act in b.acts:
		if act[0] == "Hold RMB":
			return
	var row := ItemHints.eat_row(c, st)
	if not row.is_empty():
		b.acts.append(row)


## The one-line form of the box ("title  -  detail  -  [key] action ...").
static func text(info_box: Array) -> String:
	var parts := PackedStringArray([info_box[0]])
	if info_box[1] != "":
		parts.append(info_box[1])
	for act in info_box[2]:
		parts.append("[%s] %s%s" % [act[0], act[1], "" if act[2] else " (not possible)"])
	return "  -  ".join(parts)


static func _water(c: HintCtx, t: Dictionary) -> Array:
	var w := roundi(float(c.authority.vitals(c.pid)["water"]))
	var wacts: Array = [["Hold E", "Drink: a sip about every second", true]]
	var held = Inventory.held(c.authority.inventory(c.pid))
	var wrmb: Array = RmbHints.action(c, t) if held != null and (WaterContainers.holds_water(held["item"]) or Hunting.can_throw(str(held["item"]))) else []
	if held != null and (ItemDefs.places_cell(str(held["item"])) >= 0 or ItemDefs.places_block(str(held["item"])) >= 0):
		wrmb = ["RMB", "Drop it in: it sinks to the bottom", true]   # sand, dirt, rubble, blocks (Kyle, 2026-12-24)
	var mc: Vector3i = t.get("micro", Vector3i.ZERO)
	if HotSprings.hot_water_at(c.world, mc.x >> 1, mc.z >> 1):
		# A hot spring's pool (question 98303 (a)): for soaking, not drinking.
		return ["Hot spring", "Warm water to soak in (%s): not fit to drink" % Units.temp(HotSprings.water_c_at(c.world, mc.x >> 1, mc.z >> 1)), [["Hold E", "Too hot and mineral to drink", false]]]
	if Salt.is_brine_water(c.world, mc.x >> 1, mc.z >> 1):
		# A salt spring (question 2010): brine, no drinking it.
		wacts = [["Hold E", "Too salty to drink", false]]
		if not wrmb.is_empty():
			wacts.append(wrmb)
		wacts.append_array(FishingHints.rows(c))
		if not SaltSprings.brine_at(c.world, mc.x >> 1, mc.z >> 1):
			return ["Sea", "Salt water: boil it down in a clay pot for salt", wacts]   # (question 2452)
		return ["Salt spring", "Brine: boil it down in a clay pot for salt", wacts]
	if not wrmb.is_empty():
		wacts.append(wrmb)
	wacts.append_array(FishingHints.rows(c))
	var ice := Ice.thick_cm(c.world, mc.x >> 1, mc.z >> 1, c.world.ice_hours, mc.y * 0.5) if c.world.get_micro(mc.x, mc.y + 1, mc.z) != VoxelDefs.WATER else 0.0
	if ice >= float(ThinIce.cfg()["hold_cm"]):
		return ["Ice", "%s thick: %s" % [Units.small(ice), ThinIce.words(ice)], wacts]   # (Kyle, 2026-12-28)
	var channel := ChannelHints.line(c.world, mc.x >> 1, mc.y >> 1, mc.z >> 1)
	if channel != "":
		return ["Channel", "%s You're at %d%% water" % [channel, w], wacts]
	return ["Water", "You're at %d%% water" % w, wacts]


## Hand the entity to its system's helper.
static func _entity(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	match e["type"]:
		"animal":
			AnimalHints.animal(c, e, b)
		"beehive":
			BeeHints.fill(c, e, b)
		"carcass":
			AnimalHints.carcass(c, e, b)
		"fire":
			FireHints.fill(c, e, b)
		"item":
			ItemHints.fill(c, e, b)
		"light":
			LightHints.fill(c, e, b)
		"log":
			TreeHints.fallen_log(c, e, b)
		"mortar":
			MortarHints.fill(c, e, b)
		"plant":
			PlantHints.plant(c, e, b)
		"rack":
			RackHints.fill(c, e, b)
		"storage":
			StorageHints.fill(c, e, b)
		"stump":
			TreeHints.stump(c, e, b)
		"trap":
			AnimalHints.trap(c, e, b)
		"tree":
			TreeHints.tree(c, e, b)
		"vessel":
			VesselHints.fill(c, e, b)
		"woodpile":
			WoodpileHints.fill(c, e, b)
		"workpiece":
			WorkpieceHints.fill(c, e, b)
		_:
			Systems.fill_hint(c, e, b)   # a registered system's own helper (mills, shafts, machines, the press)
