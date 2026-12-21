extends RefCounted
## Smoke checks for clay firing and pottery (asked for by Block, 2026-12-17):
## coil building (Coiling), temper and burnishing, drying greenware, pit
## firing in a fire pit (Pottery), fired pots boiling over flame (Boiling),
## burnished pots seeping less (Sealing), sherds into grog, the clay jar as
## placed storage. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Pottery: coil building, drying, pit firing, fired pots")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the pottery tests")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	# Data: every coil recipe checks out, and greenware fires into real items.
	for rid in ["unfired_pot", "unfired_bowl", "unfired_jar"]:
		var r := GameData.recipe(rid)
		t.check(Coiling.is_coil(r) and Coiling.validate(rid, r).is_empty() and Skills.kind_of(r) == "pottery",
			"%s is a coil recipe in the pottery skill" % rid)
		var g := Pottery.gdef(str(r["output"]))
		t.check(not GameData.item(str(g.get("fires_into", ""))).is_empty() and int(g.get("sherds", 0)) > 0,
			"%s fires into %s or cracks into sherds" % [r["output"], g.get("fires_into", "")])
	t.check(not Coiling.validate("x", {"coil": ["..###...", "..####.."], "seconds": 1.0}).is_empty(), "an odd, off-centre coil row is refused")
	t.check(GameData.item("potsherd").get("grinds_into", "") == "grog", "potsherds grind into grog")

	# Coil a pot: clay laid with Shift+RMB, temper (sand) and a hammerstone carried.
	a.give(1, "clay", 3)
	a.give(1, "sand", 1)
	a.give(1, "hammerstone", 1)
	t._select("clay")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var w := a.request_place(1, "", tgt)
	var wid: int = w.get("id", -1)
	t.check(wid >= 0 and a.entities.get_entity(wid).get("type", "") == "workpiece", "Shift+right-click lays clay to craft (%s)" % w.get("reason", ""))
	var ch := a.request_craft_choose(1, wid, "unfired_pot")
	var e: Dictionary = a.entities.get_entity(wid)
	var r := GameData.recipe("unfired_pot")
	t.check(ch.get("ok", false) and int(e["h"]) == 6 and int(e["w"]) == 10 and Coiling.laid_count(e) == 0, "choosing the pot opens a 6-row coil grid")
	# Out of order: an upper row, and smoothing before anything is laid.
	var res := a.request_craft_weave(1, wid, 0, true)
	t.check(not res.get("ok", true), "coils are laid from the base up: the top row is refused first")
	res = a.request_craft_weave(1, wid, _cell(e, 0, 0), false)
	t.check(not res.get("ok", true), "nothing to smooth before the base is laid")
	# The base exactly on the outline: the sand is kneaded in.
	t.tick(5000)
	res = a.request_craft_weave(1, wid, _cell(e, 0, Coiling.target_half(r, 0)), true)
	t.check(res.get("ok", false) and not res.get("mistake", true) and a.count_item(1, "sand") == 0 and Coiling.laid_count(e) == 1,
		"the base coil laid on the outline, sand kneaded in as filler")
	# Coil 2 one cell too narrow: one mistake; left unsmoothed, then a weak seam.
	t.tick(5000)
	res = a.request_craft_weave(1, wid, _cell(e, 1, Coiling.target_half(r, 1) - 1), true)
	t.check(res.get("ok", false) and int(e["mistakes"]) == 1, "a coil a cell off the outline is one mistake (%d)" % int(e["mistakes"]))
	# Coil 3 jumping 2 cells out over coil 2 sags (plus the cells off).
	var before := int(e["mistakes"])
	t.tick(5000)
	res = a.request_craft_weave(1, wid, _cell(e, 2, int(e["laid"][1]) + 2), true)
	t.check(int(e["mistakes"]) >= before + 1 and Coiling.seams(e) >= 1, "a coil set too far out sags, and the unsmoothed coil below is a weak seam")
	# Abandon: the clay and the sand come back.
	t._clear_inv()
	a.request_craft_take_back(1, wid)
	t.check(a.count_item(1, "clay") == 1 and a.count_item(1, "sand") == 1, "abandoning a coiled pot gives back the clay and its filler")
	# Too many mistakes: the wall slumps, the clay comes back as a lump.
	t._clear_inv()
	a.give(1, "clay", 3)
	t._select("clay")
	wid = int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "unfired_pot")
	e = a.entities.get_entity(wid)
	res = {}
	for k in 6:
		t.tick(5000)
		res = a.request_craft_weave(1, wid, _cell(e, k, 5), true)   # every coil as wide as the grid
		if res.get("ruined", false):
			break
	t.check(res.get("ruined", false) and a.entities.get_entity(wid).is_empty() and a.count_item(1, "clay") >= 1,
		"too many uneven coils: the wall slumps and the clay comes back")
	# A clean pot: every coil on the outline and smoothed in, sand temper, burnished.
	t._clear_inv()
	a.give(1, "clay", 3)
	a.give(1, "sand", 1)
	a.give(1, "hammerstone", 1)
	var pot := _coil_clean(t, a, tgt, "unfired_pot")
	t.check(pot.get("item", "") == "unfired_pot" and bool(pot.get("temper_sand", false)) and bool(pot.get("burnished", false))
		and int(pot.get("seams", 0)) == 0 and a.count_item(1, "clay") == 0 and float(pot.get("q", 0.0)) > 0.0,
		"a clean coil pot: sand-filled, burnished, no weak seams, all 3 clay used (q %.0f)" % float(pot.get("q", 0.0)))
	t.check(Pottery.dryness(pot) == 0.0 and Pottery.describe_line(pot).begins_with("Drying 0%"), "fresh unfired clay is wet")

	# Drying: carried over game time; beside a burning fire faster, with stress.
	var dry_h := float(Pottery.gdef("unfired_pot")["dry_h"])
	var slow := pot.duplicate(true)
	Pottery.dry_stack(slow, dry_h * 0.5)
	var fast := pot.duplicate(true)
	Pottery.dry_stack(fast, dry_h * 0.5, true)
	t.check(is_equal_approx(Pottery.dryness(slow), 0.5) and Pottery.dryness(fast) >= 1.0 and float(fast.get("stress", 0.0)) > 0.0
		and float(slow.get("stress", 0.0)) == 0.0, "unfired clay dries over its hours, faster beside a fire but strained")
	var inv_pot = null
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == "unfired_pot":
			inv_pot = pair[1]
	Pottery.dry_carried(a, dry_h + 1.0)
	t.check(inv_pot != null and Pottery.dryness(inv_pot) >= 1.0 and Pottery.describe_line(inv_pot).begins_with("Bone dry"), "carried unfired clay dries in its hours")

	# Pit firing: set it in a bare pit, pack it with grass, burn a fire over it.
	var at := Vector3(site.x + 2.5, site.y + 1, site.z + 0.5)
	var f := Fires.make_fire(at)
	f["stage"] = "out"
	var fid := a.entities.add(f, true)
	t._select("unfired_pot")
	res = a.request_place(1, "", {"kind": "entity", "id": fid})
	f = a.entities.get_entity(fid)
	t.check(res.get("action", "") == "set_firing" and Pottery.pieces(f).size() == 1 and a.count_item(1, "unfired_pot") == 0, "dry unfired clay is set in a bare fire pit")
	a.give(1, "cut_grass", 2)
	t._select("cut_grass")
	res = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(res.get("action", "") == "pack_firing" and bool(Pottery.pieces(f)[0]["packed"]) and a.count_item(1, "cut_grass") == 0, "cut grass packs the pots round")
	var p0: Dictionary = Pottery.pieces(f)[0]
	var packed_ch := Pottery.crack_chance(p0)
	var damp := p0.duplicate(true)
	damp["stack"]["dry"] = 0.3
	damp["packed"] = false
	var untempered := p0.duplicate(true)
	untempered["stack"].erase("temper_sand")
	t.check(Pottery.crack_chance(damp) > packed_ch + 0.5 and Pottery.crack_chance(untempered) > packed_ch,
		"damp or untempered pots crack far more often (%.2f, %.2f vs %.2f)" % [Pottery.crack_chance(damp), Pottery.crack_chance(untempered), packed_ch])
	t.check(Fires.describe(f).has(Pottery.describe(f)) and Pottery.describe(f).contains("packed"), "the fire's description lists the pots in the pit")
	# Unheated: E takes it back out unchanged.
	f["stage"] = "fuel"
	f["lay"] = []
	var need := float(Pottery.cfg()["fire_hours"])
	for i in int(need * 4.0) + 1:
		Pottery.step(f, 0.25)
	t.check(str(Pottery.pieces(f)[0]["fired"]) != "", "after %s of fire the pot has had its firing" % Fires.game_time(need))
	f["stage"] = "out"
	res = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(not res.get("ok", true) and Pottery.pieces(f).size() == 1, "a hot pit can't be emptied")
	Pottery.step(f, float(Pottery.cfg()["cool_hours"]) + 0.1)
	var fired_as := str(Pottery.pieces(f)[0]["fired"])
	res = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(res.get("action", "") == "take_firing" and Pottery.pieces(f).is_empty(), "once cool, E lifts the pot out (%s)" % fired_as)
	if fired_as == "fired":
		t.check(a.count_item(1, "clay_pot") == 1, "it came out a fired clay pot")
	else:
		t.check(a.count_item(1, "potsherd") == 3, "it cracked into 3 potsherds")
	# Both outcomes, straight from the rules.
	var good: Array = Pottery.fired_stacks(pot, false)
	var bad: Array = Pottery.fired_stacks(pot, true)
	t.check(good[0]["item"] == "clay_pot" and bool(good[0].get("burnished", false)) and bool(good[0].get("temper_sand", false))
		and bad[0]["item"] == "potsherd" and int(bad[0]["count"]) == 3, "fired: a clay pot keeping its finish; cracked: 3 sherds")
	# Never heated: taken back out as it went in.
	t._clear_inv()
	var green := Quality.make_stack("unfired_bowl")
	a.give_stack(1, green)
	t._select("unfired_bowl")
	a.request_place(1, "", {"kind": "entity", "id": fid})
	res = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(res.get("fired", "x") == "" and a.count_item(1, "unfired_bowl") == 1, "an unheated pot is taken back out unfired")
	# A fire laid over pots isn't a bare pit: greenware isn't set into a burning fire.
	f["stage"] = "fuel"
	t._select("unfired_bowl")
	res = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(res.get("action", "") != "set_firing", "unfired clay isn't pushed into a burning fire")
	f["stage"] = "out"

	# Fired pot: boils over open flame, never burns; boiling dry keeps the pot.
	t._clear_inv()
	var cp: Dictionary = good[0].duplicate(true)
	cp["water_l"] = 2.0
	a.give_stack(1, cp)
	f["stage"] = "fuel"
	t._select("clay_pot")
	res = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(res.get("action", "") == "pot" and Boiling.has_pot(f), "a fired clay pot goes on a burning fire")
	for i in 40:
		Boiling.step(f, 0.1)
		if Boiling.boiling(f):
			break
	t.check(Boiling.boiling(f) and Boiling.has_pot(f), "it heats to a boil over the flames and doesn't burn")
	Boiling.step(f, 10.0)
	t.check(Boiling.has_pot(f) and WaterContainers.water_l(f["pot"]["stack"]) <= 0.0001, "boiled dry, the clay pot is still there")
	res = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(a.count_item(1, "clay_pot") == 1, "and E takes it back")
	# A bark pot on the same flames still burns.
	var bark := Quality.make_stack("bark_container")
	bark["water_l"] = 1.0
	t.check(not Boiling.fireproof(bark) and Boiling.fireproof(cp), "only fired clay is fireproof")
	# Burnished clay seeps less than plain.
	var plain := Quality.make_stack("clay_pot")
	plain["water_l"] = 2.0
	var shiny := plain.duplicate(true)
	shiny["burnished"] = true
	Sealing.leak(plain, 10.0)
	Sealing.leak(shiny, 10.0)
	t.check(WaterContainers.water_l(shiny) > WaterContainers.water_l(plain) and WaterContainers.water_l(plain) < 2.0,
		"low-fired clay seeps; burnished, it seeps less")
	# The clay jar is placed storage, and its sherds and bowls do their jobs.
	t.check(Storage.is_placeable("storage_jar") and float(Storage.cdef("storage_jar")["spoil_mult"]) < float(Storage.cdef("bark_box")["spoil_mult"]),
		"the clay storage jar is placeable storage that keeps food better than a bark box")
	t.check(bool(GameData.item("clay_bowl").get("bowl", false)), "a fired clay bowl is a bowl")
	t.check(PotModels.mesh("pot").get_surface_count() == 1 and EntityViews.SCATTER_SHAPES.has("jar"), "pots, bowls and jars have turned meshes")
	a.entities.remove(fid)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## Grid index of coil k (0 = base), half-width `half` on the right side.
static func _cell(e: Dictionary, k: int, half: int) -> int:
	var w := int(e["w"])
	return Coiling.row_of(e, k) * w + w / 2 + half - 1


## Lay clay and coil `rid` cleanly: each coil on the outline, smoothed in.
static func _coil_clean(t, a: GameAuthority, tgt: Dictionary, rid: String) -> Dictionary:
	t._select("clay")
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, rid)
	var e: Dictionary = a.entities.get_entity(wid)
	var r := GameData.recipe(rid)
	var res := {}
	for k in Coiling.total(r):
		t.tick(5000)
		res = a.request_craft_weave(1, wid, _cell(e, k, Coiling.target_half(r, k)), true)
		if k > 0 and not res.get("completed", false):
			t.tick(5000)
			res = a.request_craft_weave(1, wid, _cell(e, k, 1), false)
	return res.get("output", {})
