class_name Gathering
extends RefCounted
## Gathering (Milestone 2), called through GameAuthority:
##   - nettle patches: E gathers the stalks by hand (fresh fibre);
##   - birch bark: hold LMB on a birch tree or log with a sharp flake;
##   - raw timber (item ID "billet"): hold LMB on a felled log with an axe to
##     cut a 0.5 m length;
##   - a felled tree drops green sticks from its crown;
##   - curing: green wood seasons (only in a woodpile) and fresh fibre rets
##     (only on the ground) over game time.
## Fallen sticks, stones and chert nodules lying in the world are ordinary
## item entities (picked up with E).

const BARK_ON_TREE := 4
const BARK_ON_LOG := 6
const BILLET_LENGTH := 0.5
const NETTLE_STALKS := 4
const CURE_INTERVAL := 5.0     # real seconds between curing updates


static func stack_of(item: String, material: String, condition: String, count := 1) -> Dictionary:
	return Quality.make_stack(item, count, [{"material": material, "condition": condition}])


# --- plants ------------------------------------------------------------------

static func make_nettle(pos: Vector3) -> Dictionary:
	return make_plant("nettle", pos)


## A wild plant patch (data/plants.json). "picked_h" (game hours) marks a
## picked patch; it regrows regrow_days later (Gathering.regrow).
static func make_plant(species: String, pos: Vector3) -> Dictionary:
	return {"type": "plant", "species": species, "pos": pos}


static func plant_picked(e: Dictionary) -> bool:
	return e.has("picked_h")


## Game hours until a picked patch is back (0 if it isn't picked).
static func regrow_left(a: GameAuthority, e: Dictionary) -> float:
	if not plant_picked(e):
		return 0.0
	var d := GameData.plant(e["species"])
	return maxf(0.0, float(e["picked_h"]) + float(d.get("regrow_days", 3.0)) * 24.0 * float(e.get("regrow_mult", 1.0)) - a.clock.hours)


## What E on the patch gives now: [{item, count, material, condition}],
## minus anything left behind last time ("left" when the pack was full).
## In winter a stand in its "dormant" stage gives its dormant_gives instead
## (dead stalks: fibre, nothing to eat; Block, question 411), when the hours
## are given.
static func plant_gives(e: Dictionary, hours := -1.0) -> Array:
	if e.has("left"):
		return e["left"]
	var out := []
	var d := GameData.plant(e["species"])
	var key := "gives"
	if hours >= 0.0 and d.has("dormant_gives") and PlantGrowth.stage(e, hours) == "dormant":
		key = "dormant_gives"
	for g in d.get(key, []):
		out.append((g as Dictionary).duplicate())
	if e.has("stalks"):   # saves from before M4 foraging
		out[0]["count"] = int(e["stalks"])
	return out


static func _give_stack(g: Dictionary) -> Dictionary:
	if g.has("material"):
		return stack_of(g["item"], g["material"], g["condition"], int(g["count"]))
	return Quality.make_stack(g["item"], int(g["count"]))


## Plants that are dug up (cattail roots) rather than picked with E.
static func plant_dug(e: Dictionary) -> bool:
	return GameData.plant(e.get("species", "")).has("dig")


## How a plant comes off: "loosen" (roots dug out with a digging tool) or
## "cut" (coppice shoots cut with an axe or a sharp edge; M4.1 poles and withies).
static func dig_action(e: Dictionary) -> String:
	return str(GameData.plant(e.get("species", "")).get("dig", {}).get("with", "loosen"))


static func can_dig_plant(tool_id: String, e: Dictionary = {}) -> bool:
	if not e.is_empty() and dig_action(e) == "cut":
		return ToolDefs.can_chop(tool_id) or can_strip(tool_id)
	return ToolDefs.tool_data(tool_id).has("loosen")


static func dig_plant_seconds(tool_id: String, q: float, e: Dictionary = {}) -> float:
	if not e.is_empty() and dig_action(e) == "cut":
		return (ToolDefs.chop_time(tool_id, q) if ToolDefs.can_chop(tool_id) else strip_seconds(tool_id, q))
	return float(ToolDefs.tool_data(tool_id)["loosen"]["swing"]) / Quality.tool_speed(q)


static func dig_plant_swings(e: Dictionary, tool_id: String) -> int:
	var work := float(GameData.plant(e["species"])["dig"]["work"])
	if dig_action(e) == "cut":
		# An axe cuts through a shoot faster than sawing at it with a flake.
		return maxi(1, ceili(work / (1.5 if ToolDefs.can_chop(tool_id) else 1.0) - 0.0001))
	var dmg := maxf(0.05, float(ToolDefs.tool_data(tool_id).get("loosen", {}).get("damage", 0.5)))
	return maxi(1, ceili(work / dmg - 0.0001))


## What a plant that needs a tool asks for, for refusals and hints.
static func dig_hint(e: Dictionary) -> String:
	if dig_action(e) == "cut":
		return "Cut the shoots with an axe or a sharp flake."
	var dg: Dictionary = GameData.plant(e.get("species", "")).get("dig", {})
	if dg.has("text"):
		var tx := str(dg["text"])
		return tx.left(1).to_upper() + tx.substr(1)
	return "Dig the roots out with a digging stick."


## Hold LMB with a digging tool on a plant that is dug up: loosen the bed
## around it, then the roots come up (they go in the pack like picking).
static func dig_plant(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if plant_picked(e) and not e.has("left"):
		return a._fail(pid, "Dug out already. It grows back in about %s." % Fires.game_time(regrow_left(a, e)))
	if not plant_picked(e) and not PlantGrowth.ready(e, a.clock.hours):
		return a._fail(pid, PlantGrowth.too_young_text(e, a.clock.hours))
	if not a._rate_ok(pid, dig_plant_seconds(tool_id, q, e)):
		return {"ok": false, "reason": "rate"}
	e["dig_work"] = int(e.get("dig_work", 0)) + 1
	var need := dig_plant_swings(e, tool_id)
	var res := {"ok": true, "action": "dig_plant", "progress": float(e["dig_work"]) / need}
	a._wear_held(pid, tool_id, -1, res)
	if int(e["dig_work"]) < need:
		a.entities.changed(id)
		return res
	e["dig_work"] = 0
	var got := _gather(a, pid, id, e)
	if got.get("ok", false):
		res["completed"] = true
		res["count"] = got["count"]
	return res


## E on a wild plant patch: gather everything on it. The patch stays, picked,
## and regrows over game days; what didn't fit stays on it.
## quiet: no message on success (a sickle's sweep, Reaping, sums up the stroke).
static func gather_plant(a: GameAuthority, pid: int, id: int, e: Dictionary, quiet := false) -> Dictionary:
	if bool(e.get("crop", false)):
		return Farming.harvest(a, pid, id, e, quiet)
	var d := GameData.plant(e["species"])
	var name := str(d.get("name", e["species"]))
	if bool(d.get("look_only", false)):
		return a._fail(pid, "%s: nothing on it to gather." % name)   # a plant that gives nothing yet (bogbean; Kyle, question 3104)
	if e.has("spring_only") and Mushrooms.hidden(e, a.clock.hours):
		return a._fail(pid, "%s: died back for the season." % name)
	if plant_picked(e) and not e.has("left"):
		var h := regrow_left(a, e)
		return a._fail(pid, "%s: picked clean. It grows back in about %s." % [name, Fires.game_time(h)])
	if not plant_picked(e) and not PlantGrowth.ready(e, a.clock.hours):
		if d.has("young_gives") and not plant_dug(e):
			return _gather_young(a, pid, id, e)
		return a._fail(pid, PlantGrowth.too_young_text(e, a.clock.hours))
	if not e.has("left") and not PlantGrowth.fruit_ready(e, a.clock.hours):
		return a._fail(pid, PlantGrowth.unripe_text(e))
	if plant_dug(e) and not e.has("left"):
		if dig_action(e) == "cut":
			return a._fail(pid, "%s: cut the shoots: hold the left mouse button with an axe or a sharp flake." % name)
		if d["dig"].has("text"):   # a bed of shellfish, not roots (razor clams)
			return a._fail(pid, "%s: %s" % [name, str(d["dig"]["text"])])
		return a._fail(pid, "%s: the roots are deep in the mud. Dig them out: hold the left mouse button with a digging stick." % name)
	return _gather(a, pid, id, e, quiet)


## A young patch of greens (nettle tops, dandelion leaves, ramps) gives a
## little tender food and no fibre or roots (Block, Q67), then grows back
## from the start like a picked patch.
static func _gather_young(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var d := GameData.plant(e["species"])
	var got := PackedStringArray()
	var total := 0
	for g in d["young_gives"]:
		var st := _give_stack(g)
		var n := a.give_stack(pid, st)
		total += n
		if n > 0:
			got.append("%d %s" % [n, ItemDefs.item_name(g["item"]).to_lower()])
	if total <= 0:
		return a._fail(pid, a._room_for(pid, str((d["young_gives"] as Array)[0]["item"])))
	e["picked_h"] = a.clock.hours
	e.erase("regrow_mult")
	a.entities.changed(id)
	a.feedback.emit(pid, "Picked %s from the young plants: tender to eat, but too young for anything else." % ", ".join(got))
	return {"ok": true, "action": "gather", "count": total, "young": true}


static func _gather(a: GameAuthority, pid: int, id: int, e: Dictionary, quiet := false) -> Dictionary:
	var left := []
	var got := PackedStringArray()
	var total := 0
	var gives := plant_gives(e, a.clock.hours)
	# Ripe wild cereal ears shatter by hand or flake; a sickle saves them
	# (Block, question 2041). Not for what was left on the plant before.
	var lost := 0 if e.has("left") else Reaping.shatter(str(e["species"]), str(a.held_tool(pid)[0]), gives)
	var fm := Classes.mult(a, pid, "forage")
	if fm != 1.0 and not e.has("left"):
		# A forager finds more on the plant (Classes); what was left there before stays as it was.
		for gi in gives.size():
			var roll := WorldGenerator.hash3(int(e.get("id", 0)), int(a.clock.hours * 60.0), pid, 7717 + gi)
			gives[gi]["count"] = Classes.scaled_count(int(gives[gi]["count"]), fm, roll)
	for g in gives:
		var st := _give_stack(g)
		SeaBlooms.on_gather(e, st, a.clock.hours)   # shellfish from a coast in a bloom carry its poison
		var n := a.give_stack(pid, st)
		total += n
		if n > 0:
			got.append("%d %s" % [n, ItemDefs.item_name(g["item"]).to_lower()])
		if n < int(g["count"]):
			var rest := (g as Dictionary).duplicate()
			rest["count"] = int(g["count"]) - n
			left.append(rest)
	if total <= 0:
		return a._fail(pid, a._room_for(pid, str(gives[0]["item"])))
	var seeds := Farming.wild_seeds(e, a.clock.hours)
	if not seeds.is_empty():
		var sn := a.give_stack(pid, _give_stack(seeds))
		if sn > 0:
			got.append("%d %s" % [sn, ItemDefs.item_name(seeds["item"]).to_lower()])
	e.erase("stalks")
	if left.is_empty():
		e.erase("left")
	else:
		e["left"] = left
	if not plant_picked(e):
		e["picked_h"] = a.clock.hours
		if Bees.pollinated(a, e):
			e["regrow_mult"] = float(Bees.forage_cfg()["pollinated_regrow"])
		else:
			e.erase("regrow_mult")
	a.entities.changed(id)
	var tip := ""
	if str(GameData.plant(e["species"]).get("tip", "")) != "":
		tip = "  " + str(GameData.plant(e["species"])["tip"])
	if e["species"] == "nettle" and gives[0].get("condition", "") == "retted":
		tip = "  Dead winter stalks: the weather has retted them already, so they're ready to twist into cordage."
	elif e["species"] == "nettle":
		tip = "  Spread the stalks on the ground for a day to ret before twisting cordage; boil the tops to eat them."
	if not quiet:
		a.feedback.emit(pid, "Gathered %s.%s%s%s" % [", ".join(got), "  No room for the rest: it's still on the plant." if not left.is_empty() else "", Reaping.lost_note(lost), tip])
	return {"ok": true, "action": "gather", "count": total, "lost": lost}


## Picked patches whose regrow_days have passed come back. Called with curing.
## The patch keeps growing from when it was picked (PlantGrowth stages).
static func regrow(a: GameAuthority, id: int, e: Dictionary) -> void:
	if plant_picked(e) and regrow_left(a, e) <= 0.0:
		e["sown_h"] = e["picked_h"]
		e.erase("picked_h")
		e.erase("left")
		a.entities.changed(id)


# --- bark --------------------------------------------------------------------

static func can_strip(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("strip")


static func strip_seconds(tool_id: String, q: float) -> float:
	return float(ToolDefs.tool_data(tool_id)["strip"]["swing"]) / Quality.tool_speed(q)


static func bark_left(e: Dictionary) -> int:
	return int(e.get("bark", BARK_ON_TREE if e["type"] == "tree" else BARK_ON_LOG))


## The trees whose bark strip gives an inner bark (bast) for cord, and the
## item it gives: elm (Block, question 1492) and linden, the lime tree, whose
## bast is the best (Block, question 1561). Birch gives its bark in sheets.
const BAST := {"elm": "elm_bast", "linden": "linden_bast"}
## Oak gives slabs of bark broken into water in a soaking jar for tan liquor
## (SoakingJars, Block, question 3534 (b)).
const TAN_BARK := {"oak": "oak_bark"}


## True when this tree's or log's bark is worth peeling.
static func strips(e: Dictionary) -> bool:
	return e["species"] == "birch" or BAST.has(e["species"]) or TAN_BARK.has(e["species"])


static func strip(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if not strips(e):
		return a._fail(pid, "Only birch bark peels off in usable sheets, only elm and linden give a good inner bark for cord, and oak bark is for tanning.")
	if bark_left(e) <= 0:
		return a._fail(pid, "No good bark left on it.")
	var bark_item: String = BAST.get(e["species"], TAN_BARK.get(e["species"], "birch_bark"))   # an inner bark is a rope fibre (Block, questions 1492 and 1561)
	var why := a._room_for(pid, bark_item)
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, strip_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var need := int(ToolDefs.tool_data(tool_id)["strip"].get("swings", 3))
	if bark_item == "oak_bark":
		need = SoakingJars.bark_swings(need, a.clock.hours)   # slow out of season (Block, question 3903 (b))
	e["bark_work"] = int(e.get("bark_work", 0)) + 1
	var res := {"ok": true, "action": "strip", "progress": float(e["bark_work"]) / need}
	if int(e["bark_work"]) >= need:
		e["bark_work"] = 0
		e["bark"] = bark_left(e) - 1
		a.give_stack(pid, Quality.make_stack(bark_item, 1, []) if bark_item == "oak_bark" else stack_of(bark_item, bark_item, "fresh"))
		res["completed"] = true
		if bark_item == "oak_bark":
			a.feedback.emit(pid, "Peeled a slab of oak bark (%d left on it). Broken into water in a soaking jar it steeps into tan liquor." % int(e["bark"]))
		elif bark_item != "birch_bark":
			a.feedback.emit(pid, "Peeled a strip of %s bark and pulled out its inner bark (%d left on it). Ret it on the ground for a day before twisting it." % [str(e["species"]), int(e["bark"])])
		else:
			a.feedback.emit(pid, "Peeled a sheet of birch bark (%d left on it)." % int(e["bark"]))
	a.entities.changed(id)
	a._wear_held(pid, tool_id, -1, res)
	return res


# --- roots -------------------------------------------------------------------

## Loosening soil near a standing tree whose species an item digs up (the
## item's "dig" entry, e.g. spruce root near spruce) turns up one, up to
## per_tree from each tree. Returns the item given, or "".
static func dig_root(a: GameAuthority, pid: int, mc: Vector3i, m: int) -> String:
	if m != VoxelDefs.DIRT and m != VoxelDefs.GRASS and m != Trails.trodden() and m != Trails.trail_earth():
		return ""
	var at := GameAuthority.micro_center(mc)
	for iid in GameData.items():
		var dg: Dictionary = GameData.item(iid).get("dig", {})
		if dg.is_empty():
			continue
		var r: float = float(dg["radius_m"])
		for t in a.entities.near(at, r + 1.0, "tree"):
			if t["species"] != dg["near"] or Vector2(at.x - t["pos"].x, at.z - t["pos"].z).length() > r:
				continue
			if absf(at.y - float(t["pos"].y)) > 2.5:
				continue
			var key: String = "roots_" + str(iid)
			var left := int(t.get(key, int(dg["per_tree"])))
			if left <= 0:
				continue
			var part: Dictionary = GameData.item(iid)["parts"][0]
			var st := stack_of(iid, part["default"], part["default_condition"])
			if a.give_stack(pid, st) == 0:
				a._spawn_item(st, at + Vector3(0, 0.3, 0))
			t[key] = left - 1
			a.entities.changed(int(t["id"]))
			a.feedback.emit(pid, "You turn up a %s (%d more near this tree)." % [ItemDefs.item_name(iid).to_lower(), left - 1])
			return iid
	return ""


# --- logs --------------------------------------------------------------------

static func buck_needed(e: Dictionary) -> int:
	return int(ceil(4.0 + float(e["radius"]) * 40.0))


## Lengths of raw timber one cut through a log gives: a thick log splits
## into several (Block, Q91: thicker trunks give more raw timber). 1 up to
## about 0.3 m radius, 2 at 0.3, 3 at 0.37, 4 at 0.43.
static func buck_pieces(e: Dictionary) -> int:
	var r := float(e["radius"])
	return clampi(roundi(r * r / 0.045), 1, 5)


## One axe swing on a felled log. Every buck_needed swings cut off a length of
## raw timber (item ID "billet").
static func buck(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var why := a._room_for(pid, "billet")
	if not a._rate_ok(pid, ToolDefs.chop_time(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	e["buck"] = int(e.get("buck", 0)) + 1
	var need := buck_needed(e)
	var res := {"ok": true, "action": "buck", "progress": float(e["buck"]) / need}
	if int(e["buck"]) >= need:
		e["buck"] = 0
		var st := stack_of("billet", e["species"], e.get("condition", "green"), buck_pieces(e))
		if e.has("cure"):
			st["cure"] = e["cure"]
		var length := float(e["length"]) - BILLET_LENGTH
		var end: Vector3 = (e["pos"] as Vector3) + (e["dir"] as Vector3) * length
		var pieces := int(st["count"])
		var got := 0 if why != "" else a.give_stack(pid, st)
		if got < pieces:
			var rest := st.duplicate(true)
			rest["count"] = pieces - got
			end.y = a.world.ground_height_at(end.x, end.z, end.y + 1.0)
			res["item_entity"] = a._spawn_item(rest, end)
		res["completed"] = true
		res["pieces"] = pieces
		if length < BILLET_LENGTH * 0.5:
			a.entities.remove(id)
			res["log_used_up"] = true
			a.feedback.emit(pid, "Cut the last length of raw timber from the log.")
		else:
			e["length"] = length
			var how := "a length" if pieces == 1 else "a length that splits into %d pieces" % pieces
			a.feedback.emit(pid, "Cut off %s of %s raw timber (%s of log left)." % [how, TreeLogic.SPECIES[e["species"]]["name"].to_lower(), Units.length(length)])
	if not res.get("log_used_up", false):
		a.entities.changed(id)
	a._wear_held(pid, tool_id, -1, res)
	return res


## Green sticks from the crown of a tree that has just fallen along `dir`.
static func crown_sticks(tree: Dictionary, dir: Vector3, length: float) -> Array:
	var out := []
	var n := 2 + int(float(tree["radius"]) * 10.0)
	var base: Vector3 = tree["pos"]
	var side := Vector3(-dir.z, 0, dir.x)
	for k in n:
		var t := 0.6 + 0.35 * float(k) / maxf(1.0, n - 1.0)
		var off := side * (0.6 if k % 2 == 0 else -0.6)
		var st := stack_of("stick", tree["species"], "green", 2)
		st["pos"] = base + dir * length * t + off
		out.append(st)
	return out


# --- curing ------------------------------------------------------------------

## Advance curing on every inventory and on items, workpiece stock and logs
## in the world by `hours` of game time.
static func cure_all(a: GameAuthority, hours: float, spread := false) -> void:
	if hours <= 0.0:
		return
	for pid in a.players:
		var inv := a.inventory(pid)
		var changed := false
		for st in CarriedStacks.all(inv):
			if Curing.advance(st, hours, Curing.CARRIED):
				changed = true
		if changed:
			a.inventory_changed.emit(pid)
	Pottery.dry_carried(a, hours)
	Spoilage.step_players(a, hours, a.clock.hours)
	Lifting.soak_held(a, hours)
	# Only entities in the active area near players are stepped (chunk
	# streaming, world generation phase 2): each 64 m cell catches up on
	# every hour it missed when a player comes near it again (ActiveArea).
	a.cure_total += hours
	var cells := ActiveArea.cells(a)
	_prune_steppers(a, cells)
	for cell in cells:
		# A cell never stepped before owes just this pass.
		if not a.cell_cured.has(cell):
			a.cell_cured[cell] = a.cure_total - hours
	if spread:
		return   # cure_some steps them over the next frames
	for cell in cells:
		cure_cell(a, cell)


## Step every entity in active-area cell `cell` by the hours it is owed
## (`cure_total` since it was last stepped), then mark it stepped.
static func cure_cell(a: GameAuthority, cell: Vector2i) -> void:
	var h := a.cure_total - float(a.cell_cured.get(cell, a.cure_total))
	ActiveArea.mark(a, cell)
	if h <= 0.0:
		return
	Husbandry.pen_pass_begin(a)   # each pen worked out once for the cell's kept animals
	for id in steppers(a, cell):
		var e: Dictionary = a.entities.get_entity(id)
		if not e.is_empty():
			cure_entity(a, id, e, h)
	# Kept animals walk between cells without changing the cell's list
	# (EntityManager.moved), so they are found where they stand now.
	var corner := Vector2(cell) * ActiveArea.CELL
	for e in a.entities.typed_shared("animal"):
		if not Husbandry.is_kept(e):
			continue
		var p: Vector3 = e["pos"]
		var id := int(e["id"])
		if p.x >= corner.x and p.x < corner.x + ActiveArea.CELL and p.z >= corner.y and p.z < corner.y + ActiveArea.CELL \
				and a.entities.entities.has(id):
			cure_entity(a, id, e, h)
	Husbandry.pen_pass_end(a)


## Per-cell lists for `steppers` (authority meta: {"em": manager instance id,
## "cells": {cell: [EntityManager.square_version, ids]}}).
const STEPPERS_META := "cure_cell_steppers"


## Ids in active-area cell `cell` that the curing pass can change, in id
## order, kept until anything in the cell is added, removed or changed
## (EntityManager.square_version). Most of what lies near a player can't
## change by itself: standing trees, wild plants that haven't been picked and
## sticks and stones (`may_step`); finding and skipping them cost about
## 20 ms of the 22 ms pass (the efficiency audit, Block, 2026-12-21). Animals
## are left out: wild ones aren't stepped, kept ones are found where they
## stand (`cure_cell`).
static func steppers(a: GameAuthority, cell: Vector2i) -> Array:
	if not a.has_meta(STEPPERS_META) or int(a.get_meta(STEPPERS_META)["em"]) != a.entities.get_instance_id():
		a.set_meta(STEPPERS_META, {"em": a.entities.get_instance_id(), "cells": {}})
	var cache: Dictionary = a.get_meta(STEPPERS_META)["cells"]
	var corner := Vector2(cell) * ActiveArea.CELL
	var ver := a.entities.square_version(corner, ActiveArea.CELL)
	var c = cache.get(cell)
	if c != null and int(c[0]) == ver:
		return c[1]
	var ids: Array = []
	for id in a.entities.ids_in_square(corner, ActiveArea.CELL):
		if may_step(a, a.entities.get_entity(id)):
			ids.append(id)
	cache[cell] = [ver, ids]
	return ids


## Can the curing pass change this entity as it is now? Anything whose answer
## can turn goes through EntityManager.changed when it does (a plant picked,
## a container filled), which makes its cell's list again.
static func may_step(a: GameAuthority, e: Dictionary) -> bool:
	if e.is_empty():
		return false
	match e["type"]:
		"tree", "animal":
			return false   # a standing tree has nothing to step; animals: see cure_cell
		"plant":
			return bool(e.get("crop", false)) or plant_picked(e)   # a wild plant only regrows
		"item":
			return item_may_change(a, e)
		"stump":
			return StumpShoots.may_step(a, e)   # only until its shoots stand on it
	return true


## Forget the lists of cells no longer near a player (from `cure_all`).
static func _prune_steppers(a: GameAuthority, cells: Array[Vector2i]) -> void:
	if not a.has_meta(STEPPERS_META):
		return
	var cache: Dictionary = a.get_meta(STEPPERS_META)["cells"]
	if cache.size() <= cells.size() * 2:
		return
	var keep := {}
	for k in cells:
		keep[k] = true
	for k in cache.keys():
		if not keep.has(k):
			cache.erase(k)


## Step up to `n` active-area cells that are owed hours (the spread curing
## pass, from GameAuthority.tick). Returns how many were stepped.
static func cure_some(a: GameAuthority, n: int) -> int:
	var done := 0
	for cell in ActiveArea.cells(a):
		if done >= n:
			break
		if a.cure_total - float(a.cell_cured.get(cell, a.cure_total)) > 0.0:
			cure_cell(a, cell)
			done += 1
	return done


## Item kinds the curing pass can change, by item id (authority meta: the
## answer depends only on the item's data).
const ITEM_STEP_META := "cure_item_may_change"


## Can the curing pass change this item lying in the world? Only things with
## a curing rule for their material and condition, embers, greenware, food
## (it spoils, raiders take it), live animals, containers that leak and
## anything holding contents; a deadwood stick or a stone does nothing, and
## the checks for one cost about 16 us (the efficiency audit, Block, question
## 1600: about 1,000 generated items near a player, 16 ms a pass, none of
## them changed).
static func item_may_change(a: GameAuthority, e: Dictionary) -> bool:
	if e.has("water_l"):
		if Dairy.ages(e):
			return true
		if Liquids.kind(e) == FoodLiquids.FAT and float(e.get("fat_cool_h", 0.0)) < float(FoodLiquids.fat_cfg()["set_h"]):
			return true
	var inside = e.get("contents")
	if inside is Array and not (inside as Array).is_empty():
		return true
	if not a.has_meta(ITEM_STEP_META):
		a.set_meta(ITEM_STEP_META, {})
	var memo: Dictionary = a.get_meta(ITEM_STEP_META)
	var item_id := str(e.get("item", ""))
	# Curing depends on the first part's material and condition too (a green
	# stick seasons, a deadwood one doesn't), so they are in the key.
	var key := item_id
	var state = e.get("state")
	if state is Dictionary:
		var parts = (state as Dictionary).get("parts")
		if parts is Array and not (parts as Array).is_empty() and parts[0] is Dictionary:
			var p0: Dictionary = parts[0]
			key = item_id + "|" + str(p0.get("material", "")) + "|" + str(p0.get("condition", ""))
	var sealed := bool(e.get("sealed", false))
	if sealed:
		key += "|sealed"
	if memo.has(key):
		return bool(memo[key])
	var may := not Curing.rule_for(e).is_empty() or not Sheaves.rule(item_id).is_empty() or Embers.is_ember(item_id) \
		or Pottery.is_greenware(item_id) or Survival.is_food(item_id) or Spoilage.perishable(item_id) \
		or Husbandry.is_live_item(item_id) or (not sealed and Sealing.leak_rate(item_id) > 0.0)
	memo[key] = may
	return may


## Advance one entity in the world by `hours` (cure_all, for the active area).
static func cure_entity(a: GameAuthority, id: int, e: Dictionary, hours: float) -> void:
	match e["type"]:
		"item":
			if not item_may_change(a, e):
				return
			if Embers.burned_out(a, e):
				a.entities.remove(id)
				return
			if Pottery.slumps(a, id, e):
				return   # greenware in water or soaked by rain is clay again (Q241)
			if Raiders.step_ground(a, id, e, hours) and a.entities.get_entity(id).is_empty():
				return   # raiders took the last of the food left on the ground (Q971)
			if Husbandry.step_dropped(a, id, e):
				return
			# Cut grass dries lying out, but not while rain falls on it (Q24).
			var gh := hours * Weather.dry_share(a.world, e["pos"], a.clock.hours - hours, a.clock.hours) \
				if bool(GameData.item(str(e.get("item", ""))).get("rain_delays", false)) else hours
			var cured := Curing.advance(e, gh, Curing.GROUND) or Pottery.dry_item(a, e, hours) or Liming.step_paste(e, hours) \
				or Sheaves.step(a, e, hours)
			var spoiled := Spoilage.step_item(a, e, hours, a.clock.hours)
			var liquid_spoiled := FoodLiquids.cool(a, e, e["pos"], hours) or Dairy.ages(e) and Dairy.step_at(a, [e], e["pos"], hours, a.clock.hours)
			if Sealing.leak(e, hours) or cured or spoiled or liquid_spoiled:
				a.entities.changed(id)
		"vessel":
			Spoilage.step_entries(a, e["food"], e["pos"], hours, a.clock.hours)
			if Sealing.leak(e["stack"], hours):
				a.entities.changed(id)
		"fire":
			Spoilage.step_entries(a, e["cook"], e["pos"], hours, a.clock.hours, e)
			if Boiling.has_pot(e):
				Spoilage.step_entries(a, e["pot"]["food"], e["pos"], hours, a.clock.hours, e)
			if Boiling.has_pot(e) and Sealing.leak(e["pot"]["stack"], hours):
				a.entities.changed(id)
		"log":
			if Curing.advance_log(e, hours):
				a.entities.changed(id)
		"workpiece":
			if Curing.advance(e["src"], hours, Curing.GROUND):
				a.entities.changed(id)
		"plant":
			if bool(e.get("crop", false)):
				Farming.step(a, id, e)
				if not a.entities.get_entity(id).is_empty():
					CropRaiders.step(a, e)   # deer and boar come to the field at night
			else:
				regrow(a, id, e)
		"stump":
			if StumpShoots.step(a, id, e):   # a felled stump sends up its shoots (question 3532)
				a.entities.changed(id)
		"carcass":
			var shed := Packs.shed(a, e)   # its gear and packs don't rot away with it
			if Butchery.spoil(a, e, hours) or shed:
				a.entities.changed(id)
		"trap":
			if Traps.step(a, id, e):
				a.entities.changed(id)
		"animal":
			if Husbandry.is_kept(e):
				Packs.step(a, e, hours)
				Husbandry.step(a, id, e)
		"woodpile":
			# Wood seasons only out of the rain (Block): rain on an open pile pauses it.
			var charred := Charcoal.step(a, e)
			if Woodpiles.cure(e, hours * Weather.dry_share(a.world, e["pos"], a.clock.hours - hours, a.clock.hours)) or charred:
				a.entities.changed(id)
		"mortar":
			Mortars.step_food(a, e, hours, a.clock.hours)
		"beehive":
			Bees.check_swarm(a, id, e)
			if HiveRaiders.step(a, id, e):   # a badger or bear came for the honey
				a.entities.changed(id)
		"storage":
			var raided := Raiders.step(a, id, e)
			raided = Husbandry.step_stored(a, e) or raided
			if Storage.step(a, e, hours, a.clock.hours) or raided:
				a.entities.changed(id)
		"rack":
			if Smokehouses.settle_cord(a, id, e):
				return
			var dried := DryingRacks.dry_food(a, e, hours, a.clock.hours)
			if DryingRacks.cure(e, hours * Weather.dry_share(a.world, e["pos"], a.clock.hours - hours, a.clock.hours)) or dried:
				a.entities.changed(id)

		_:
			if Systems.step(a, id, e, hours):
				a.entities.changed(id)   # a registered system's step (a sluice, a compost bin, mills, machines)
