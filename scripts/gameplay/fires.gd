class_name Fires
extends RefCounted
## Fire (Milestone 4), the rules side. GameAuthority's request_* functions
## forward here; these helpers change state only through the authority they
## are given (and the fire entity dictionaries it owns), so the one-gateway
## rule holds. Numbers live in data/fire.json.
##
## A fire is an entity {"type": "fire"} with:
##   stage     "laid" | "tinder" | "kindling" | "fuel" | "embers" | "out"
##   tinder    {"material", "condition"} of the unlit tinder, or {}
##   lay       unlit pieces put on it: [{"item", "material", "condition"}]
##   burn_h    game hours of wood left burning (kindling and fuel that caught)
##   burn_kg   kg of that wood left (shown in the target box; question 2302)
##   banked    embers raked over with ash (question 2301): they last bank.hours
##   low_told  the "burning low" warning has been given for this load
##   heat_v    mean heat value of that burning wood (heat_value trait)
##   stage_h   game hours spent in the current stage
##   drill     drill strokes done toward an ember
##   ash       kg of ash in the pit; at ash_max_kg nothing new catches
##   kindle_eff, kindle_n  mean efficiency and count of the kindling that
##             caught since the tinder (sticks count less than split kindling)
##   cook      raw food on it: [{"item", "done_h"}], cooked ones have "cooked" and
##             "over_h" (time cooked), charred ones "charred" (question 1292)
## It is stepped in the same fixed game-minute steps as the survival meters
## (GameAuthority.survive_now), so it is deterministic and saves exactly.

const BURNING := ["tinder", "kindling", "fuel"]
# Which stages count as "a fire nearby", by what the caller needs from it
# (docs/design/near-checks.md). Pass one to fire_near / fires_near.
const LIT := ["tinder", "kindling", "fuel", "embers"]   # anything glowing: animals keep off, hints
const WORKING := ["kindling", "fuel", "embers"]         # a fire to work beside: resin, glue, smoking
const FLAMING := ["kindling", "fuel"]                   # open flames: drying greenware fast


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func make_fire(pos: Vector3) -> Dictionary:
	return {"type": "fire", "pos": pos, "stage": "out", "tinder": {}, "lay": [], "burn_h": 0.0, "heat_v": 0.0,
		"stage_h": 0.0, "drill": 0, "cook": []}


# --- materials ---------------------------------------------------------------

static func _part(st: Dictionary) -> Dictionary:
	var parts: Array = st.get("state", {}).get("parts", [])
	return {} if parts.is_empty() else parts[0]


## The item a fire's laid tinder `t` came from. Tinder laid before the
## item was kept (2026-12-23) reads as a tinder bundle.
static func tinder_item(t: Dictionary) -> String:
	var item := str(t.get("item", "tinder_bundle"))
	return item if GameData.has_item(item) else "tinder_bundle"


static func is_tinder(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("tinder", false))


## "kindling", "fuel" or "".
static func piece_kind(item_id: String) -> String:
	return str(cfg().get("pieces", {}).get(item_id, ""))


static func moisture(category: String, condition: String) -> float:
	return float(GameData.condition(category, condition).get("moisture", 0.0))


## Wood dry enough to catch from a small flame or make a fire drill.
static func wood_dry(condition: String) -> bool:
	return moisture("wood", condition) <= float(cfg()["max_moisture"])


## Every wooden part of this stack is dry (non-wood parts don't count).
static func stack_dry(st: Dictionary) -> bool:
	for p in st.get("state", {}).get("parts", []):
		if GameData.material(p["material"]).get("category", "") == "wood" and not wood_dry(p["condition"]):
			return false
	return true


## Peat (its own material category, wet or dry) counts by its own moisture.
static func piece_dry(pc: Dictionary) -> bool:
	var cat := str(GameData.material(str(pc.get("material", ""))).get("category", "wood"))
	if cat == "wood" or GameData.conditions_of(cat).is_empty():
		return wood_dry(pc["condition"])
	return moisture(cat, pc["condition"]) <= float(cfg()["max_moisture"])


## Tinder dryness 0-100 from fire.json. Sawdust is a little weaker than a tinder bundle.
static func tinder_dryness(material: String, condition: String, item_id := "") -> float:
	var base := float(cfg().get("tinder", {}).get(material, {}).get(condition, 0.0))
	if item_id == "sawdust":
		return base * float(cfg().get("sawdust_dryness_mult", 0.8))
	return base


## Game hours one piece burns: weight x hours_per_kg x ref / burn_rate.
static func piece_hours(pc: Dictionary) -> float:
	var c := cfg()
	var rate := maxf(1.0, Quality.trait_value(pc["material"], pc["condition"], "burn_rate"))
	return float(GameData.item(pc["item"]).get("weight", 0.0)) * float(c["hours_per_kg"]) * float(c["ref_burn_rate"]) / rate


## How well a kindling piece gets fuel going (fire.json kindling_efficiency):
## split kindling and scraps 1, a whole stick less (decided by Block).
static func kindling_eff(item_id: String) -> float:
	return float(cfg().get("kindling_efficiency", {}).get(item_id, 1.0))


## Minutes the kindling must burn before fuel catches on this fire.
static func catch_minutes(e: Dictionary) -> float:
	return float(cfg()["catch_minutes"]) / clampf(float(e.get("kindle_eff", 1.0)), 0.05, 1.0)


## A kindling piece that burns as fuel once the fire is going (fire.json
## fuel_once_going: thick dry sticks; Block, question 761).
static func stick_fuel(item_id: String) -> bool:
	return item_id in (cfg().get("fuel_once_going", []) as Array)


## The fire is going: on fuel, or its kindling has burned long enough for
## fuel to catch.
static func going(e: Dictionary) -> bool:
	return str(e["stage"]) == "fuel" or (str(e["stage"]) == "kindling" and float(e["stage_h"]) * 60.0 >= catch_minutes(e))


## Green or punky wood lies on the fire waiting to catch.
static func has_damp(e: Dictionary) -> bool:
	for pc in e.get("lay", []):
		if not piece_dry(pc):
			return true
	return false


## Minutes the kindling must burn before green or punky wood catches on it.
static func damp_catch_minutes(e: Dictionary) -> float:
	return catch_minutes(e) * float(cfg().get("damp_catch_mult", 2.0))


## Game hours of wood a fire has: what is burning and what lies on it unlit
## (ProgressHints' first-night lines; 0 for a fire that isn't lit).
static func hours_left(e: Dictionary) -> float:
	if not str(e.get("stage", "")) in LIT:
		return 0.0
	var h := float(e.get("burn_h", 0.0)) if str(e["stage"]) in BURNING else 0.0
	for pc in e.get("lay", []):
		if fuel_part(str(pc["item"])).is_empty():
			h += piece_hours(pc)
	return h


static func piece_heat(pc: Dictionary) -> float:
	return Quality.trait_value(pc["material"], pc["condition"], "heat_value")


## The part a fuel with no parts of its own burns as (items.json
## fuel_material, e.g. charcoal; question 287), or {}.
static func fuel_part(item_id: String) -> Dictionary:
	var m := str(GameData.item(item_id).get("fuel_material", ""))
	return {} if m == "" else {"material": m, "condition": "seasoned"}


## How thick the fire's smoke is, 0-1: charcoal burns with little smoke
## (question 287), so a fire mostly on charcoal hardly smokes.
static func smoke_thickness(e: Dictionary) -> float:
	return clampf(1.0 - float(cfg().get("coal_smoke_cut", 0.8)) * CoalFuel.clean_share(e), 0.0, 1.0)   # (raw coal keeps its smoke)


## Fire laid on shale paving: a hearth (question 163).
static func on_hearth(a: GameAuthority, pos: Vector3) -> bool:
	var b := Vector3i(floori(pos.x), floori(pos.y - 0.02), floori(pos.z))
	return BrickHearths.is_paving(a.world.get_block(b.x, b.y, b.z))   # shale or fireclay bricks (question 633)


# --- ash -----------------------------------------------------------------------

static func ash_kg(e: Dictionary) -> float:
	return float(e.get("ash", 0.0))


## Too much ash: nothing new catches, and it can't be lit (decided by Block).
static func choked(e: Dictionary) -> bool:
	return ash_kg(e) >= float(cfg()["ash_max_kg"]) - 0.0001


static func can_clear(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("ash")


static func clear_seconds(tool_id: String, q: float) -> float:
	return float(ToolDefs.tool_data(tool_id).get("ash", {}).get("swing", 0.0)) / Quality.tool_speed(q)


## Why a cold pit can't be dug out now, or "".
static func clear_refusal(e: Dictionary) -> String:
	if e["stage"] in BURNING:
		return "Not while it's burning."
	if e["stage"] == "embers":
		return "Let the embers go out first."
	if not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty() and (e["cook"] as Array).is_empty()):
		return "Take what's on it off first (E)."
	return FireStations.fill_refusal(e) if ash_kg(e) <= 0.0001 else ""


## Swing a wooden spade at a cold fire pit: scoop out ash as wood ash, or,
## with no ash left, fill the pit in.
static func clear_ash(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var why := clear_refusal(e)
	if why != "":
		return a._fail(pid, why)
	var scoop := float(cfg()["ash_per_scoop"])
	var gives := ash_kg(e) >= scoop * 0.5
	if gives:
		var room := a._room_for(pid, "wood_ash")
		if room != "":
			return a._fail(pid, room)
	if not a._rate_ok(pid, clear_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var res := {"ok": true, "action": "clear_ash", "completed": true}
	if ash_kg(e) <= 0.0001:
		a.entities.remove(id)
		res["action"] = "fill_pit"
		a.feedback.emit(pid, "You fill in the fire pit.")
	else:
		e["ash"] = maxf(0.0, ash_kg(e) - scoop)
		if gives:
			a.give_stack(pid, Quality.make_stack("wood_ash"))
		a.entities.changed(id)
		a.feedback.emit(pid, ("You scoop out a spadeful of wood ash (%s left)." % Units.mass(ash_kg(e))) if gives
			else "You scrape out the last of the ash.")
	a._wear_held(pid, tool_id, -1, res)
	return res


# --- drilling ----------------------------------------------------------------

## Drill strokes needed to bring this fire's tinder to flame with a drill of
## quality q (Kyle's decision: it never fails by chance; damp tinder, a
## poor drill and cold or tired hands only take more strokes).
static func strokes_needed(e: Dictionary, tool_id: String, q: float, body_mult := 1.0) -> int:
	var ig: Dictionary = ToolDefs.tool_data(tool_id).get("ignite", {})
	if ig.is_empty() or (e.get("tinder", {}) as Dictionary).is_empty():
		return 0
	var c := cfg()
	var dry := tinder_dryness(e["tinder"]["material"], e["tinder"]["condition"], tinder_item(e["tinder"])) / 100.0
	var factor := minf(float(c["max_drill_factor"]), 1.0 / maxf(0.01, dry * clampf(body_mult, 0.5, 1.0)))
	return maxi(1, ceili(float(ig["strokes"]) * factor - 0.0001))


static func stroke_seconds(tool_id: String, q: float) -> float:
	return float(ToolDefs.tool_data(tool_id).get("ignite", {}).get("swing", 0.0)) / Quality.tool_speed(q)


static func can_ignite(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("ignite")


## Hold LMB on a laid fire with a drill: one stroke.
static func drill(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if can_clear(tool_id):
		if str(e["stage"]) == "embers":
			return bank(a, pid, id, e, tool_id, q)   # question 2301
		return clear_ash(a, pid, id, e, tool_id, q)
	if HotStones.can_tong(tool_id):
		return HotStones.tongs_fire(a, pid, id, e, tool_id, q)
	if not can_ignite(tool_id):
		return a._fail_stop(pid, "Light a fire with a fire drill, bow drill or pyrite nodule on the hotbar.")
	match str(e["stage"]):
		"tinder", "kindling", "fuel":
			return a._fail_stop(pid, "It's already burning.")
		"embers":
			return a._fail_stop(pid, "It's still glowing: put dry kindling or fuel on it to bring it back.")
	if (e.get("tinder", {}) as Dictionary).is_empty():
		return a._fail_stop(pid, "Put a tinder bundle on it first (right-click with tinder).")
	if choked(e):
		return a._fail_stop(pid, "The pit is choked with ash: clear it with a wooden spade first.")
	var short := firing_refusal(e)
	if short != "":
		return a._fail_stop(pid, short)
	var spark := Sparks.is_spark(tool_id)
	if spark:
		var why := Sparks.refusal(a, pid, e, tool_id)
		if why != "":
			return a._fail(pid, why)
	if not a._rate_ok(pid, stroke_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var need := strokes_needed(e, tool_id, q, Survival.craft_mult(a.vitals(pid)))
	if spark:
		need = Sparks.strokes(a, pid, tool_id, need)
	need = maxi(1, roundi(float(need) * Classes.mult(a, pid, "drill")))   # a firekeeper's knack (Classes)
	e["drill"] = int(e.get("drill", 0)) + 1
	var res := {"ok": true, "action": "drill", "progress": float(e["drill"]) / need, "position": e["pos"],
		"damp": has_damp(e)}   # its smoke, and green wood's hiss (MaterialCues)
	a._wear_held(pid, tool_id, -1, res)
	if int(e["drill"]) < need:
		if int(e["drill"]) == 1:
			if spark:
				a.feedback.emit(pid, "Striking sparks%s: about %d strikes." % [" onto fungus tinder" if Sparks.has_amadou(a, pid) else " into the tinder", need])
			else:
				a.feedback.emit(pid, "Drilling: about %d strokes to an ember with this tinder." % need)
		a.entities.changed(id)
		return res
	e["drill"] = 0
	e["tinder"] = {}
	_set_stage(e, "tinder")
	var ev := _catch(e)
	res["completed"] = true
	res["lit"] = true
	Journal.note(a, pid, "fire")
	a.entities.changed(id)
	var how := "An ember! You tip it into the tinder and blow it into flame."
	if spark:
		how = "A spark takes in the fungus tinder; you fold it into the tinder and blow it into flame." if Sparks.on_lit(a, pid) else "A spark catches in the dry tinder and you blow it into flame."
	a.feedback.emit(pid, "%s%s" % [how,
		"  The kindling catches." if ev.has("kindling") else "  Put dry kindling (sticks) on it quickly, before the tinder burns out."])
	return res


# --- laying and feeding --------------------------------------------------------

## Right-click a tinder bundle on the ground: start a new fire there.
static func lay_new(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Lay tinder on top of the ground or a rock.")
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	var pb := GameAuthority.block_of(mc)
	if BrickHearths.is_paving(a.world.get_block(pb.x, pb.y, pb.z)):
		# Laid on shale paving: a hearth (question 163), on the flags' top face.
		if VoxelDefs.solid(a.world.get_block(pb.x, pb.y + 1, pb.z)):
			return a._fail(pid, "No room on top.")
		pos = Vector3(c.x, pb.y + 1.0 / 16.0, c.z)
	else:
		var above := mc + Vector3i(0, 1, 0)
		if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
			return a._fail(pid, "No room on top.")
		if a.world.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER:
			return a._fail(pid, "Not in the water.")
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for f in a.entities.near(pos, 1.2, "fire"):
		if not FireSpread.is_wild(f):
			return add(a, pid, int(f["id"]), f, addr)
	if not Storage.at(a, pos).is_empty():
		return a._fail(pid, "Not on top of the storage.")
	if not PlacedThings.is_free(a, pos, 0.6):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var fire := make_fire(pos)
	if on_hearth(a, pos):
		fire["hearth"] = true
		var hb := Vector3i(floori(pos.x), floori(pos.y - 0.02), floori(pos.z))
		if BrickHearths.is_brick(a.world.get_block(hb.x, hb.y, hb.z)):
			fire["brick_hearth"] = true
	var id := a.entities.add(fire, true)
	var res := add(a, pid, id, a.entities.get_entity(id), addr)
	if not res.get("ok", false):
		a.entities.remove(id)   # e.g. green scraps: no empty fire left behind
	else:
		FireSpread.clear_under(a, pos)   # laying it flattens the grass under it
	return res


## Why greenware can't be set in this fire pit: pots go in a bare pit, and
## the playtest of 2026-12-24 found only "won't help the fire" said here.
static func pot_pit_refusal(e: Dictionary) -> String:
	if str(e.get("stage", "")) in ["laid", "out"]:
		return "Take the tinder and wood back first (hold E): pots go in a bare pit."
	return "Pots go in a bare pit: let this fire burn out first."


## Whether this fire has the kindling a log needs (fire.json min_kindling):
## pieces that caught, and pieces lying on it. A fire that is on fuel already,
## or on its embers, has had it (Block, 2026-12-26).
static func kindling_enough(e: Dictionary) -> bool:
	if str(e.get("stage", "")) in ["fuel", "embers"]:
		return true
	var n := int(e.get("kindle_n", 0))
	for pc in e.get("lay", []):
		if piece_kind(str(pc["item"])) == "kindling":
			n += 1
	return n >= int(cfg().get("min_kindling", 0))


## Game hours of fire a pot pit or kiln load needs, 0 for an ordinary fire
## (fire.json: the firing's length, in a kiln times how fast its draught burns).
static func firing_hours(e: Dictionary) -> float:
	var h := 0.0
	if Kiln.complete(e):
		var kc := Kiln.cfg()
		for p in Kiln.chamber(e):
			h = maxf(h, Kiln.piece_hours(p))
		return h * float(kc["burn_mult"])
	if not Pottery.pieces(e).is_empty():
		return float(Pottery.cfg()["fire_hours"])
	return 0.0


## Why a pit or kiln with a load in it can't be lit yet, or "": the wood laid
## on it must burn for the whole firing (Block, 2026-12-26).
static func firing_refusal(e: Dictionary) -> String:
	var need := firing_hours(e)
	if need <= 0.0:
		return ""
	var have := 0.0
	for pc in e.get("lay", []):
		have += piece_hours(pc)
	if have + 0.0001 >= need:
		return ""
	return "Lay more wood first: this firing needs about %s of fire and the wood on it burns about %s." % [game_time(need), game_time(have)]


## Right-click the held item onto a fire: tinder, kindling, fuel or food.
## `whole` (Shift held): wood goes on as the whole stack in hand instead of
## one piece (Block, question 2303).
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, whole := false) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var part := _part(st)
	var c := cfg()
	if Pottery.would_set(e, item):
		return Pottery.set_in(a, pid, id, e, addr)
	if Pottery.would_pack(e, item):
		return Pottery.pack(a, pid, id, e, addr)
	if Pottery.wants_lid(e, item):
		return Pottery.put_lid(a, pid, id, e, addr)
	if Smudge.wants(e, st):
		return Smudge.add(a, pid, id, e, addr)
	if HeatTreating.would_bury(e, item):
		return HeatTreating.bury(a, pid, id, e, addr)
	if HotStones.is_stone(item):
		return HotStones.put_in_fire(a, pid, id, e, addr)
	if FireHardening.hardenable(item):
		return FireHardening.put(a, pid, id, e, addr)
	if WaterContainers.holds_water(item):
		return Boiling.set_pot(a, pid, id, e, addr)
	if Boiling.has_pot(e) and Boiling.boils(item):
		return Boiling.add_food(a, pid, id, e, addr)
	if GameData.item(item).has("cooks_into"):
		var no_bowl := Bowls.dough_refusal(a, pid, item)
		if no_bowl != "":
			return a._fail(pid, no_bowl)
		if (e["cook"] as Array).size() >= int(c["max_cooking"]):
			return a._fail(pid, "There's no more room on the fire (%d portions)." % int(c["max_cooking"]))
		(e["cook"] as Array).append(Spoilage.cook_entry(item, st))
		Inventory.remove(inv, addr, 1)
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		var warm := "" if e["stage"] in ["kindling", "fuel", "embers"] else "  It won't cook until the fire is going."
		a.feedback.emit(pid, "You set the %s by the fire to cook (about %d game minutes).%s" % [
			ItemDefs.item_name(item).to_lower(), roundi(float(c["cook_minutes"])), warm])
		return {"ok": true, "action": "cook", "id": id, "position": e["pos"]}
	# From a bundle, the fire takes the worst stick for carving first (Kyle,
	# question 822), keeping the good ones for crafting.
	if (is_tinder(item) or piece_kind(item) != "") and Bundles.worst_to_front(st):
		part = _part(st)
		a.inventory_changed.emit(pid)
	var as_tinder := is_tinder(item)
	if as_tinder and piece_kind(item) != "" and (not (e["tinder"] as Dictionary).is_empty() or e["stage"] in BURNING or e["stage"] == "embers"):
		as_tinder = false   # wood scraps: tinder on a bare lay, kindling otherwise
	if as_tinder:
		if not (e["tinder"] as Dictionary).is_empty():
			return a._fail(pid, "It already has tinder.")
		if e["stage"] in BURNING:
			return a._fail(pid, "It's already burning.")
		var dry := tinder_dryness(part["material"], part["condition"], item)
		if dry <= 0.0:
			return a._fail(pid, "The %s is too green to take a spark: season it in a woodpile first." % ItemDefs.item_name(item).to_lower())
		Inventory.remove(inv, addr, 1)
		a.inventory_changed.emit(pid)
		if e["stage"] == "embers":
			_set_stage(e, "tinder")
			_catch(e)
			a.entities.changed(id)
			a.feedback.emit(pid, "The embers light the tinder.")
			return {"ok": true, "action": "tinder", "id": id, "position": e["pos"], "lit": true}
		# The item is kept so taking it back gives back what was laid: wood
		# scraps came back as a tinder bundle before (Kyle, 2026-12-23).
		e["tinder"] = {"item": item, "material": part["material"], "condition": part["condition"]}
		e["drill"] = 0
		_set_stage(e, "laid")
		a.entities.changed(id)
		a.feedback.emit(pid, "Tinder laid (%d%% dry). Add dry kindling (sticks), then hold left mouse with a fire drill to light it." % roundi(dry))
		return {"ok": true, "action": "tinder", "id": id, "position": e["pos"]}
	var kind := piece_kind(item)
	if kind == "" and Pottery.fires(item) and not Kiln.built(e):
		return a._fail(pid, pot_pit_refusal(e))   # 2026-12-24 playtest
	if kind == "":
		if Survival.is_food(item):   # playtest finding 19: say how to eat it instead
			return a._fail(pid, "The %s won't help the fire. Hold right click to eat it." % ItemDefs.item_name(item).to_lower())
		return a._fail(pid, "The %s won't help the fire." % ItemDefs.item_name(item).to_lower())
	if part.is_empty():
		part = fuel_part(item)
	if part.is_empty():
		return a._fail(pid, "")
	if (e["lay"] as Array).size() >= int(c["max_pieces"]):
		return a._fail(pid, "That's as much as the fire will hold for now.")
	var pc := {"item": item, "material": part["material"], "condition": part["condition"]}
	if kind == "fuel" and e["stage"] == "tinder":
		return a._fail(pid, "%s would smother the tinder: get kindling going first." % ItemDefs.item_name(item))
	if kind == "fuel" and not kindling_enough(e):
		return a._fail(pid, "Lay at least %d dry sticks first: a log needs a bed of kindling to catch." % int(c["min_kindling"]))
	var was: String = e["stage"]
	var ev := {}
	var n := 0              # pieces put on
	var caught_h := 0.0     # burning time the pieces that caught added
	var waiting := false    # the last piece is lying on it, not yet caught
	# One piece (charcoal by the handful, question 287) per right-click; with
	# Shift, the whole stack in hand (Block, question 2303), up to what the
	# fire holds unlit.
	while true:
		var take := 1
		if not fuel_part(item).is_empty():
			take = clampi(mini(CoalFuel.handful(item), int(st["count"])), 1, int(c["max_pieces"]) - (e["lay"] as Array).size())
		Inventory.remove(inv, addr, take)
		for i in take:
			(e["lay"] as Array).append(pc.duplicate())
		var h0 := float(e["burn_h"])
		ev.merge(_catch(e), true)
		caught_h += float(e["burn_h"]) - h0
		n += take
		waiting = pc in (e["lay"] as Array)
		if not whole:
			break
		st = Inventory.get_slot(inv, addr)
		if st == null or str(st["item"]) != item or (e["lay"] as Array).size() >= int(c["max_pieces"]) or choked(e):
			break
		Bundles.worst_to_front(st)
		part = _part(st)
		if part.is_empty():
			part = fuel_part(item)
		pc = {"item": item, "material": part["material"], "condition": part["condition"]}
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var nm := ItemDefs.item_name(item).to_lower()
	if n > 1:
		nm = "%s (x%d)" % [nm, n]
	var text := ""
	if choked(e) and (was in BURNING or was == "embers"):
		text = "The %s won't catch: the fire is choked with ash. Let it go out and clear the ash with a wooden spade." % nm
	elif ev.has("relit"):
		text = "The %s catches on the embers: the fire comes back." % nm
	elif was in BURNING or was == "embers":
		if waiting:
			if not piece_dry(pc):
				text = "The %s is %s: it will hiss and smoke, and catch once the kindling has burned about %d minutes." % [nm, GameData.condition("wood", pc["condition"]).get("name", "damp").to_lower(), roundi(damp_catch_minutes(e))]
			else:
				text = "The %s will catch once the kindling has burned a few minutes." % nm
		else:
			text = "The %s catches (%s more burning time)." % [nm, game_time(caught_h)]
	else:
		text = "Laid the %s on the fire%s." % [nm, "" if piece_dry(pc) or kind == "fuel" else " (it's green: it won't catch from tinder)"]
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "feed", "id": id, "position": e["pos"], "pieces": n, "dry": piece_dry(pc)}


## E on a fire: take cooked food off it, otherwise take back the last unlit
## piece (or the tinder) from a fire that isn't burning.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var pot := Boiling.take(a, pid, id, e)
	if not pot.is_empty():
		return pot
	var stone := HotStones.take_cold(a, pid, id, e)
	if not stone.is_empty():
		return stone
	var hard := FireHardening.take(a, pid, id, e)
	if not hard.is_empty():
		return hard
	var cook: Array = e["cook"]
	var got := 0
	var left_item := ""   # a cooked portion that didn't fit
	for i in range(cook.size() - 1, -1, -1):
		var c: Dictionary = cook[i]
		var item: String = c["item"]
		if not bool(c.get("cooked", false)):
			continue
		if a.give_stack(pid, Spoilage.entry_stack(c)) > 0:
			cook.remove_at(i)
			got += 1
		else:
			left_item = item
	if got > 0:
		a.entities.changed(id)
		a.feedback.emit(pid, "You take %d cooked portion%s off the fire.%s" % [got, "" if got == 1 else "s",
			"  No room for the rest: it stays on the fire." if left_item != "" else ""])
		return {"ok": true, "action": "take_cooked", "count": got}
	if left_item != "":
		return a._fail(pid, a._room_for(pid, left_item) + "  It stays on the fire.")
	if e["stage"] in ["laid", "out"]:
		var lay: Array = e["lay"]
		var st := {}
		if not lay.is_empty():
			var pc: Dictionary = lay[lay.size() - 1]
			st = Gathering.stack_of(pc["item"], pc["material"], pc["condition"])
		elif not (e["tinder"] as Dictionary).is_empty():
			st = Gathering.stack_of(tinder_item(e["tinder"]), e["tinder"]["material"], e["tinder"]["condition"])
		elif not cook.is_empty():
			st = Spoilage.entry_stack(cook[cook.size() - 1])
		if not st.is_empty():
			if a.give_stack(pid, st) == 0:
				return a._fail(pid, a._room_for(pid, st["item"]))
			if not lay.is_empty():
				lay.remove_at(lay.size() - 1)
			elif not (e["tinder"] as Dictionary).is_empty():
				e["tinder"] = {}
				e["drill"] = 0
				_set_stage(e, "out")
			else:
				cook.remove_at(cook.size() - 1)
			a.entities.changed(id)
			return {"ok": true, "action": "take_back", "item": st["item"]}
		var pots := Pottery.take_out(a, pid, id, e)
		if not pots.is_empty():
			return pots
		var ch := Paint.take_charcoal(a, pid, id, e)
		if not ch.is_empty():
			return ch
		if not HeatTreating.buried(e).is_empty():
			return HeatTreating.dig_out(a, pid, id, e)
	a.feedback.emit(pid, " ".join(describe(e)))
	return {"ok": true, "action": "inspect"}


# --- burning -----------------------------------------------------------------

static func _set_stage(e: Dictionary, s: String) -> void:
	e["stage"] = s
	e["stage_h"] = 0.0
	e.erase("banked")   # any change of stage uncovers banked embers (question 2301)
	e.erase("low_told")
	if not s in BURNING:
		e.erase("burn_kg")
	if s in ["tinder", "embers", "out"]:
		e.erase("kindle_eff")   # the kindling that gets fuel going is counted afresh
		e.erase("kindle_n")


static func _burn(e: Dictionary, pc: Dictionary) -> void:
	e["ash"] = float(e.get("ash", 0.0)) + float(GameData.item(pc["item"]).get("weight", 0.0)) * float(cfg()["ash_per_kg"])
	e["char"] = float(e.get("char", 0.0)) + Paint.char_from(str(pc["item"]))   # charcoal for pigments (Paint)
	var h := piece_hours(pc)
	var total := float(e["burn_h"]) + h
	e["heat_v"] = (float(e["heat_v"]) * float(e["burn_h"]) + piece_heat(pc) * h) / maxf(total, 0.0001)
	var coal := 1.0 if not fuel_part(str(pc["item"])).is_empty() else 0.0
	e["coal"] = (float(e.get("coal", 0.0)) * float(e["burn_h"]) + coal * h) / maxf(total, 0.0001)
	CoalFuel.note_burn(e, str(pc["item"]), h, float(e["burn_h"]))   # raw coal and coke shares (question 100603)
	e["burn_h"] = total
	e["burn_kg"] = float(e.get("burn_kg", 0.0)) + float(GameData.item(pc["item"]).get("weight", 0.0))
	if total >= low_h():
		e.erase("low_told")   # loaded again: warn again when this load runs low
	if str(pc.get("material", "")) != "" and coal <= 0.0:
		e["wood"] = pc["material"]   # what the fire smokes with (Smoking); charcoal hardly smokes


## Move the unlit pieces that can catch now into the fire. Returns the events
## ({"kindling": true} when kindling caught, "fuel", "relit").
static func _catch(e: Dictionary) -> Dictionary:
	var ev := {}
	var lay: Array = e["lay"]
	var stage: String = e["stage"]
	if not stage in ["tinder", "kindling", "fuel", "embers"] or choked(e):
		return ev
	var keep := []
	var caught_fuel := false
	var caught_any := false
	var k_sum := float(e.get("kindle_eff", 1.0)) * int(e.get("kindle_n", 0))
	var k_n := int(e.get("kindle_n", 0))
	for pc in lay:
		var kind := piece_kind(pc["item"])
		var dry := piece_dry(pc)
		if kind == "kindling" and dry and going(e) and stick_fuel(str(pc["item"])):
			kind = "fuel"   # thick dry sticks feed a fire that is going (Block, question 761)
		var ok := false
		match stage:
			"tinder":
				ok = kind == "kindling" and dry
			"kindling":
				# Damp wood catches too once the kindling has burned a while
				# (damp_catch_mult; Block, 2026-12-19).
				ok = (dry and (kind == "kindling" or float(e["stage_h"]) * 60.0 >= catch_minutes(e))) \
						or (not dry and float(e["stage_h"]) * 60.0 >= damp_catch_minutes(e))
			"fuel":
				ok = true
			"embers":
				ok = dry
		if ok:
			_burn(e, pc)
			caught_any = true
			if kind == "kindling" and stage in ["tinder", "kindling", "embers"]:
				k_sum += kindling_eff(pc["item"])
				k_n += 1
			if kind == "fuel":
				caught_fuel = true
		else:
			keep.append(pc)
	e["lay"] = keep
	if k_n > 0:
		e["kindle_eff"] = k_sum / k_n
		e["kindle_n"] = k_n
	if not caught_any:
		return ev
	match stage:
		"tinder":
			_set_stage(e, "kindling")
			ev["kindling"] = true
		"kindling":
			if caught_fuel:
				_set_stage(e, "fuel")
				ev["fuel"] = true
		"embers":
			_set_stage(e, "fuel" if caught_fuel else "kindling")
			ev["relit"] = true
	return ev


## Advance one fire by dt game hours. Returns player-facing event texts.
## `fan`: how much faster the wind makes it burn (fan_mult; 1 indoors or calm).
static func step(e: Dictionary, dt: float, fan := 1.0) -> Array:
	var out := []
	var c := cfg()
	var stage: String = e["stage"]
	if stage in ["laid", "out"]:
		return out
	e["stage_h"] = float(e["stage_h"]) + dt
	var ev := _catch(e)
	if ev.has("kindling"):
		out.append("The kindling catches.")
	if ev.has("fuel"):
		out.append("The fuel catches: the fire is going well.")
	stage = e["stage"]
	match stage:
		"tinder":
			if float(e["stage_h"]) * 60.0 >= float(c["tinder_minutes"]):
				_set_stage(e, "out")
				out.append("The tinder burned out before anything caught. Lay dry kindling (sticks) on the tinder before you light it.")
		"kindling", "fuel":
			var h0 := float(e["burn_h"])
			e["burn_h"] = h0 - dt * fan
			if h0 > 0.0:
				e["burn_kg"] = maxf(0.0, float(e.get("burn_kg", 0.0)) * maxf(0.0, float(e["burn_h"])) / h0)
			if float(e["burn_h"]) <= 0.0:
				e["burn_h"] = 0.0
				_set_stage(e, "embers")
				out.append("The fire has burned down to embers. Put dry wood on it within %s to keep it, or bank it under its ash with a wooden spade." % game_time(embers_hours(e)))
			elif float(e["burn_h"]) < low_h() and not bool(e.get("low_told", false)):
				e["low_told"] = true   # Block, question 2302: a warning before it falls to embers
				out.append("The fire is burning low (%s of wood left): put more wood on it." % game_time(float(e["burn_h"])))
		"embers":
			var eh := embers_hours(e)
			if float(e["stage_h"]) >= eh:
				_set_stage(e, "out")
				e["heat_v"] = 0.0
				e.erase("coal")
				CoalFuel.clear(e)
				out.append("The fire has gone out.")
	out.append_array(Boiling.step(e, dt))
	if e["stage"] in ["kindling", "fuel", "embers"] and not banked(e):
		for ck in e["cook"]:
			if bool(ck.get("cooked", false)):
				out.append_array(_char_step(ck, dt))
				continue
			ck["done_h"] = float(ck["done_h"]) + dt
			if float(ck["done_h"]) * 60.0 >= float(c["cook_minutes"]):
				ck["cooked"] = true
				ck["item"] = GameData.item(ck["item"])["cooks_into"]
				Spoilage.on_cooked(ck, false)
				out.append("The %s is cooked: press E on the fire to take it." % ItemDefs.item_name(ck["item"]).to_lower())
	return out


## Cooked food left on a burning fire chars (Block, 2026-12-21, question
## 1292): after char_food_minutes game minutes cooked it turns black, and its
## quality is cut to char_food_q_mult of what it was (food value scales with
## quality), like a digging stick left in the embers. Rotten portions don't
## char. Returns the message when one chars.
static func _char_step(ck: Dictionary, dt: float) -> Array[String]:
	var out: Array[String] = []
	if bool(ck.get("charred", false)) or bool(ck.get("boiled", false)):
		return out
	var c := cfg()
	ck["over_h"] = float(ck.get("over_h", 0.0)) + dt
	if float(ck["over_h"]) * 60.0 >= float(c["char_food_minutes"]):
		ck["charred"] = true
		ck.erase("over_h")
		ck["q"] = maxf(1.0, float(ck.get("q", 100.0)) * float(c["char_food_q_mult"]))
		out.append("The %s has charred on the fire." % ItemDefs.item_name(ck["item"]).to_lower())
	return out


# --- heat ----------------------------------------------------------------------

## Degrees C this fire adds to the air at `pos`. A hot clay oven's walls
## count too (Block, question 2256): whichever is warmer, the flames'
## warmth or the walls' while they cool, is what the air feels.
static func warmth_at(e: Dictionary, pos: Vector3) -> float:
	var oven_w := Oven.warmth_at(e, pos)
	var c := cfg()
	var sh: Dictionary = c["stage_heat"]
	if not sh.has(e["stage"]):
		return oven_w
	var p: Vector3 = e["pos"]
	var d := Vector2(pos.x - p.x, pos.z - p.z).length()
	if absf(pos.y - p.y) > 3.0:
		return oven_w
	var full := float(c["full_radius_m"])
	var r := float(c["radius_m"])
	if d >= r:
		return oven_w
	var fall := 1.0 if d <= full else 1.0 - (d - full) / (r - full)
	var hv := float(e["heat_v"]) if e["stage"] != "tinder" else float(c["ref_heat_value"])
	var hm := clampf(hv / float(c["ref_heat_value"]), float(c["heat_min"]), float(c["heat_max"]))
	var stage_k := float(c["bank"]["heat"]) if banked(e) else float(sh[e["stage"]])
	return maxf(float(c["peak_c"]) * stage_k * hm * fall, oven_w)


## Light radius in metres: by stage, lower while the wood is nearly gone
## (question 2302) and a glimmer from banked embers (question 2301).
static func light_m(e: Dictionary) -> float:
	var c := cfg()
	if banked(e):
		return float(c["bank"]["light_m"])
	var m := float(c["light_m"].get(e["stage"], 0.0))
	if fuel_band(e) == 0:
		m *= float(c["fuel_look"]["low_light"])
	return m


# --- fuel left and banking (Block, questions 2301 and 2302) ----------------------

## Game hours of wood left below which a fire burns low (fuel_look.low_h).
static func low_h() -> float:
	return float(cfg()["fuel_look"]["low_h"])


## How loaded a burning fire is: 2 well loaded (at least full_h of wood
## burning), 1 half burned, 0 nearly gone (under low_h); -1 when it isn't
## burning kindling or fuel. The fire's look follows it (FireMeshes).
static func fuel_band(e: Dictionary) -> int:
	if not str(e.get("stage", "")) in ["kindling", "fuel"] or FireSpread.is_wild(e):
		return -1
	var h := float(e.get("burn_h", 0.0))
	if h < low_h():
		return 0
	return 2 if h >= float(cfg()["fuel_look"]["full_h"]) else 1


## Embers raked over with ash: they keep longer and give little heat or light.
static func banked(e: Dictionary) -> bool:
	return str(e.get("stage", "")) == "embers" and bool(e.get("banked", false))


## Game hours these embers last in all (a hearth holds them longer; banked
## ones bank.hours from when they were banked).
static func embers_hours(e: Dictionary) -> float:
	if banked(e):
		return float(cfg()["bank"]["hours"])
	return float(cfg()["embers_hours"]) * BrickHearths.embers_mult(e)


## Why these embers can't be banked now, or "".
static func bank_refusal(e: Dictionary) -> String:
	if str(e.get("stage", "")) != "embers":
		return "Only embers can be banked."
	if banked(e):
		return "It's already banked under its ash."
	if ash_kg(e) < float(cfg()["bank"]["min_ash_kg"]):
		return "There's not enough ash in the pit to cover the embers."
	if not (e["cook"] as Array).is_empty() or Boiling.has_pot(e) or not FireHardening.list(e).is_empty():
		return "Take what's on it off first (E)."
	return ""


## Hold LMB with a wooden spade on embers: rake the ash over them so they keep
## for bank.hours with a little warmth (Block, question 2301). Dry wood put on
## brings the fire back, as on any embers.
static func bank(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var why := bank_refusal(e)
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, clear_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	e["banked"] = true
	e["stage_h"] = 0.0
	a.entities.changed(id)
	var res := {"ok": true, "action": "bank", "completed": true, "id": id, "position": e["pos"]}
	a.feedback.emit(pid, "You rake the ash over the embers. Banked, they keep for about %s: put dry wood on to bring the fire back." % game_time(embers_hours(e)))
	a._wear_held(pid, tool_id, -1, res)
	return res


# --- fires near a spot (the one place every system asks) ---------------------------

## Fires within `r` metres of `pos` (a sphere, as EntityManager.near) whose
## stage is in `stages` (LIT, WORKING, FLAMING or BURNING), in id order.
static func fires_near(em: EntityManager, pos: Vector3, r: float, stages: Array = LIT) -> Array:
	var out := []
	for f in em.near(pos, r, "fire"):
		if stages.has(str(f.get("stage", ""))):
			out.append(f)
	return out


## The first fire (lowest id) within `r` of `pos` whose stage is in
## `stages`, or {}.
static func fire_near(em: EntityManager, pos: Vector3, r: float, stages: Array = LIT) -> Dictionary:
	for f in em.near(pos, r, "fire"):
		if stages.has(str(f.get("stage", ""))):
			return f
	return {}


## Degrees C the warmest fire adds to the air at `pos` (0 when none reaches
## it). Looks across the ground like warmth_at, so the two always agree.
static func warmth_near(em: EntityManager, pos: Vector3) -> float:
	var best := 0.0
	for f in em.within_xz(pos, float(cfg()["radius_m"]), ["fire"]):
		best = maxf(best, warmth_at(f, pos))
	return best


## Whether any fire within `r` of `pos` gives light (light_m above 0): what
## raiders and predators fear.
static func light_within(em: EntityManager, pos: Vector3, r: float) -> bool:
	for f in em.near(pos, r, "fire"):
		if light_m(f) > 0.0:
			return true
	return false


## Whether a fire's light reaches `pos` (look only: world lighting's eye
## adaptation).
static func burning_light_near(em: EntityManager, pos: Vector3) -> bool:
	for e in em.near(pos, EntityManager.BUCKET, "fire"):
		var r := light_m(e)
		if r > 0.0 and (e["pos"] as Vector3).distance_to(pos) <= r * 0.7:
			return true
	return false


# --- reading ---------------------------------------------------------------------

## "1 h 20 min" / "12 min" of game time.
static func game_time(h: float) -> String:
	var m := roundi(maxf(0.0, h) * 60.0)
	if m < 60:
		return "%d min" % m
	return "%d h %02d min" % [m / 60, m % 60]


static func stage_name(e: Dictionary) -> String:
	match str(e["stage"]):
		"laid":
			return "Laid, not lit"
		"tinder":
			return "Tinder burning"
		"kindling":
			return "Kindling burning"
		"fuel":
			return "Burning well"
		"embers":
			return "Embers"
	return "Fire pit" if (e["lay"] as Array).is_empty() else "Fire lay, no tinder"


## Player-facing lines: stage, time left, heat, what is on it, tinder dryness.
## `fan`: how much faster the wind burns it now (fan_mult), for the time left.
static func describe(e: Dictionary, fan := 1.0) -> PackedStringArray:
	var out := PackedStringArray()
	var c := cfg()
	if FireSpread.is_wild(e):
		out.append(FireSpread.describe(e))
		return out
	var line := stage_name(e)
	match str(e["stage"]):
		"tinder":
			line += " (%s left: add kindling)" % game_time(maxf(0.0, float(c["tinder_minutes"]) / 60.0 - float(e["stage_h"])))
		"kindling", "fuel":
			# Block, question 2302: how much is left at a glance, the time at
			# this wind, the weight burning and the wood still waiting.
			var h := float(e["burn_h"]) / maxf(1.0, fan)
			var band: String = ["nearly burned out", "half burned", "well loaded"][maxi(0, fuel_band(e))]
			line += " (%s: %s of wood left%s)" % [band, game_time(h), ", the wind fans it" if fan > 1.05 else ""]
		"embers":
			line = "Banked embers" if banked(e) else line
			line += " (dying in %s)" % game_time(maxf(0.0, embers_hours(e) - float(e["stage_h"])))
	out.append(line + ".")
	if str(e["stage"]) in ["kindling", "fuel"] and float(e.get("burn_kg", 0.0)) > 0.0001:
		out.append("Burning: %s of wood." % Units.mass(float(e["burn_kg"])))
	var fh := FireHeat.describe(e)   # the fire's own heat, number and colour (question 3535)
	if fh != "":
		out.append(fh)
	var w := warmth_at(e, e["pos"])
	if w > 0.05:
		out.append("Warmth: %s beside it, none past %s." % [Units.temp_diff(w, 0), Units.length(float(c["radius_m"]), 0)])
	if ash_kg(e) > 0.0001:
		out.append("Ash: %s%s." % [Units.mass(ash_kg(e)), ", choked: clear it with a wooden spade" if choked(e) else
			" (chokes the fire at %s)" % Units.mass(float(c["ash_max_kg"]))])
	if not (e["tinder"] as Dictionary).is_empty():
		out.append("Tinder: %d%% dry." % roundi(tinder_dryness(e["tinder"]["material"], e["tinder"]["condition"], tinder_item(e["tinder"]))))
	var counts := {}
	for pc in e["lay"]:
		var k := "%s %s" % [GameData.condition("wood", pc["condition"]).get("name", pc["condition"]).to_lower(), ItemDefs.item_name(pc["item"]).to_lower()]
		counts[k] = int(counts.get(k, 0)) + 1
	if not counts.is_empty():
		var parts := PackedStringArray()
		for k in counts:
			parts.append("%d %s" % [counts[k], k])
		var wait_kg := 0.0
		var wait_h := 0.0
		for pc in e["lay"]:
			wait_kg += float(GameData.item(str(pc["item"])).get("weight", 0.0))
			wait_h += piece_hours(pc)
		out.append("Not yet burning: %s (%s, about %s more)." % [", ".join(parts), Units.mass(wait_kg), game_time(wait_h)])
	var pl := Boiling.describe(e)
	if pl != "":
		out.append(pl)
	var hd := FireHardening.describe(e)
	if hd != "":
		out.append(hd)
	var bt := HeatTreating.describe(e)
	if bt != "":
		out.append(bt)
	var pf := Pottery.describe(e)
	if pf != "":
		out.append(pf)
	var kd := Kiln.describe(e)
	if kd != "":
		out.append(kd)
	var bld := Bloomery.describe(e)
	if bld != "":
		out.append(bld)
	var fgd := Forge.describe(e)
	if fgd != "":
		out.append(fgd)
	var rod := OreRoasting.describe(e)
	if rod != "":
		out.append(rod)
	var ov := Oven.describe(e)
	if ov != "":
		out.append(ov)
	var fu := Furnace.describe(e)
	if fu != "":
		out.append(fu)
	var shd := ShaftFurnace.describe(e)
	if shd != "":
		out.append(shd)
	var sm := Smelting.describe(e)
	if sm != "":
		out.append(sm)
	var ns := (e.get("stones", []) as Array).size()
	if ns > 0:
		out.append("Stones in it: %d (%d hot)." % [ns, HotStones.hot_count(e)])
	var ck := PackedStringArray()
	for x in e["cook"]:
		var nm := ItemDefs.item_name(x["item"]).to_lower()
		ck.append(nm + (" (charred)" if bool(x.get("charred", false)) else " (ready)" if bool(x.get("cooked", false)) else " (%d%%)" % roundi(100.0 * float(x["done_h"]) * 60.0 / float(c["cook_minutes"]))))
	if not ck.is_empty():
		out.append("Cooking: %s." % ", ".join(ck))
	return out


## The warmest fire near a player: degrees C it adds to the air they feel.
static func warmth_for(a: GameAuthority, pid: int) -> float:
	return felt_warmth(warmth_near(a.entities, a.players[pid]["pos"]))


## Degrees C a person feels from a fire whose air warmth is `air_warmth`:
## radiant heat on the side facing it warms a body far more than the air
## (fire.json felt_mult; Block, 2026-12-20). Players only: food, racks and
## rooms use the air warmth.
static func felt_warmth(air_warmth: float) -> float:
	return air_warmth * float(cfg()["felt_mult"])


## Keys a fire pit can hold and still have nothing to step (Fires.make_fire
## plus the ashes and charcoal left in it).
const IDLE_KEYS := ["type", "pos", "stage", "tinder", "lay", "burn_h", "heat_v", "stage_h", "drill", "cook", "id", "ash", "char", "band", "band_lit_h", "gather"]   # band: a band camp's pit (Settlements); gather: the autumn gathering's


## A cold, empty fire pit (the generated camps' pits, burned-out fires with
## nothing left in them): stepping it changes nothing, so step_all skips it.
## Every generated camp in every built region has one.
static func idle(e: Dictionary) -> bool:
	if String(e.get("stage", "")) != "out" or not (e.get("cook", []) as Array).is_empty() \
			or not (e.get("lay", []) as Array).is_empty() or not (e.get("tinder", {}) as Dictionary).is_empty():
		return false
	for k in e:
		if not IDLE_KEYS.has(k):
			return false
	return true


## Step every fire by dt; event texts go to players within 12 m.
## Wind fans a fire in the open: it burns its wood faster (Wind.fire_mult).
static func fan_mult(a: GameAuthority, e: Dictionary) -> float:
	if a == null or a.clock == null or Climate.is_fixed():
		return 1.0
	if not Weather.exposed(a.world, (e["pos"] as Vector3) + Vector3(0, 1.0, 0)):
		return 1.0
	return Wind.fire_mult(a.clock.hours, Weather.place(a.world, e["pos"]))


static func step_all(a: GameAuthority, dt: float) -> void:
	for e in a.entities.typed("fire"):
		if idle(e):
			continue
		var before: String = e["stage"]
		var cooked := cook_looks(e) + Boiling.boiled_count(e)
		var lay_n := (e["lay"] as Array).size()
		var had_pot := Boiling.has_pot(e)
		var band := fuel_band(e)   # the look follows how much wood is left (question 2302)
		var stones := [(e.get("stones", []) as Array).size(), HotStones.hot_count(e), FireHardening.count_states(e)]
		var fan := fan_mult(a, e) if str(e["stage"]) in ["kindling", "fuel"] else 1.0
		fan *= Smelting.burn_mult(a, e)   # bellows burn the fuel faster (M9)
		fan *= Kiln.burn_mult(e)   # a kiln's draught draws the fire hard
		fan *= Bloomery.burn_mult(e)   # a bloomery's air: more air, hotter and faster (Block, 2026-12-27)
		fan *= Oven.burn_mult(e)   # a clay oven's small door draws less air
		var texts := step(e, dt, fan)
		var drowned := Weather.rain_on_fire(a, e, dt)   # rain puts fires out (Block)
		if drowned != "":
			texts.append(drowned)
		texts.append_array(HotStones.step_fire(e, dt))
		texts.append_array(FireHardening.step(e, dt))
		texts.append_array(HeatTreating.step(e, dt))
		var fired_n := _fired_count(e)
		texts.append_array(Pottery.step(e, dt))
		texts.append_array(Kiln.step(e, dt))   # pots and limestone in an updraft kiln's chamber
		texts.append_array(Oven.step(e, dt, Oven.dry_heat(a, e)))   # a clay oven's heat, drying (faster in summer heat, question 3533) and bread (question 2213)
		texts.append_array(Charcoal.fire_beside(a, e, dt))   # a fire against a clamp's mound lights it (Q285)
		texts.append_array(Mining.fire_set(a, e, dt))
		texts.append_array(ShaftFurnace.step(a, e, dt))   # ore smelting straight down in a shaft furnace (M9)
		var bloom_look := Bloomery.look_key(e) + Forge.look_key(e)
		Forge.step(e)   # a finished forge burned once is sooty from then on (question 99801)
		texts.append_array(Bloomery.step(a, e, dt))   # iron ore into a bloom (Block, 2026-12-27)
		texts.append_array(OreRoasting.step(e, dt))   # iron ore roasting in the fire (question 98703)
		texts.append_array(Smelting.step(a, e, dt))   # a crucible in the fire heats, smelts and melts (M9)   # fire-setting cracks the rock beside it (Q602)
		if FireSpread.is_wild(e):
			texts.clear()   # a patch of burning grass doesn't report like a campfire
		var heat_moved := FireHeat.note(a, e)   # its heat as colour and number (question 3535)
		heat_moved = heat_moved or bloom_look != Bloomery.look_key(e) + Forge.look_key(e)
		if heat_moved or before != e["stage"] or band != fuel_band(e) or cooked != cook_looks(e) + Boiling.boiled_count(e) or lay_n != (e["lay"] as Array).size() \
				or had_pot != Boiling.has_pot(e) or fired_n != _fired_count(e) or stones != [(e.get("stones", []) as Array).size(), HotStones.hot_count(e), FireHardening.count_states(e)]:
			a.entities.changed(int(e["id"]))
		for t in texts:
			for pid in a.players:
				if (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) <= 12.0:
					a.feedback.emit(pid, t)
	Lightning.step_all(a)   # strikes on anything tall near players can set it alight (Block)
	FireSpread.step_all(a, dt)   # fires set what is near them alight (Kyle)
	FireBurns.hurt_players(a, dt)   # standing in any lit fire burns you (Kyle)
	HotSprings.hurt_players(a, dt)   # and so does standing on a hot spring's steam vent (Block)


## Pots in the pit that have had their firing (so a view redraws them).
static func _fired_count(e: Dictionary) -> int:
	var n := 0
	for p in Pottery.pieces(e) + Kiln.chamber(e) + Oven.loaves(e):
		if str(p.get("fired", "")) != "":
			n += 1
	return n


## How far along a portion on a fire looks (CookViews draws it so): 0 raw,
## 1 browning (from sear_at of its cooking time), 2 cooked, 3 charred.
static func sear_at() -> float:
	return float(cfg().get("sear_at", 0.5))


static func cook_look(ck: Dictionary) -> int:
	if bool(ck.get("charred", false)):
		return 3
	if bool(ck.get("cooked", false)):
		return 2
	return 1 if float(ck.get("done_h", 0.0)) * 60.0 >= float(cfg()["cook_minutes"]) * sear_at() else 0


## The looks of every portion on a fire added up: it changes whenever one
## starts browning or is cooked, so the fire is redrawn (and sent to co-op
## clients) only then.
static func cook_looks(e: Dictionary) -> int:
	var n := 0
	for x in e["cook"]:
		n += cook_look(x)
	return n


static func cooked_count(e: Dictionary) -> int:
	var n := 0
	for x in e["cook"]:
		if bool(x.get("cooked", false)):
			n += 1
	return n


# --- right click (RmbTable) ----------------------------------------------


static func rmb_add() -> RmbRow:
	# Anything else goes on the fire; Shift: the whole stack (question 2303).
	return RmbRow.make("fire.add",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return Fires.add(c.a, c.pid, c.id, c.e, c.addr, c.lay())).at("fire")


static func rmb_tinder() -> RmbRow:
	return RmbRow.make("fire.lay",
		func(c: RmbClick) -> bool: return Fires.is_tinder(c.item),
		func(c: RmbClick) -> Dictionary: return Fires.lay_new(c.a, c.pid, c.addr, c.target)).sent()
