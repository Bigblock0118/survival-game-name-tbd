extends RefCounted
## Smoke checks for farming villages (Block, 2026-12-29 and 30; Villages,
## VillageSites, VillageLayout). Found and run by itself (smoke_NAME.gd).
##
## It makes a world of its own with the game's span, so the village place and
## its building don't touch the shared world.

const SEED := 20261215


static func run(t) -> void:
	print("-- Farming villages: the place, the building, its people, trade and theft")
	var w := VoxelWorld.new()
	var span := WorldGenerator.SPAN_REGIONS
	w.set_span(span, span, span, span)
	w.keep_m = 1.0
	w.generate(SEED, true, [Vector3(118, 100, 118)])
	var s := VillageSites.site(w, "v:0,0")
	t.check(not s.is_empty(), "the start region has a place for a village")
	if s.is_empty():
		w.free()
		return
	var pos: Vector3 = s["pos"]
	t.check(VillageSites.find_region(w.gen, Vector2i.ZERO) == s, "the same seed gives the same place")
	var near: Array = SettlementSites.cfg()["first_near"]
	var from: Array = VillageSites.cfg()["first_m"]
	var d := Vector2(pos.x - float(near[0]), pos.z - float(near[1])).length()
	t.check(d >= float(from[0]) - 2.0 and d <= float(from[1]) + 2.0, "it is a find, %.0f m from where a new game starts" % d)
	var ents := EntityManager.new()
	GeneratedEntities.spawn_all(w, ents)
	var clock := GameClock.new()
	var a := GameAuthority.new()
	a.setup(w, ents, clock)
	var said: Array[String] = []
	a.feedback.connect(func(_pid, text): said.append(str(text)))
	a.add_player(1, pos + Vector3(60, 0, 0))
	w.ensure_regions_near([pos], 64.0)
	for cz in range((floori(pos.z) - 24) >> 4, ((floori(pos.z) + 24) >> 4) + 1):
		for cx in range((floori(pos.x) - 24) >> 4, ((floori(pos.x) + 24) >> 4) + 1):
			for cy in w.levels(cx, cz):
				w.get_block(cx * 16, cy * 16, cz * 16)
	clock.hours = 24.0 * 3 + 10.0
	_waits(t, a, s)
	_builds(t, a, s)
	_people(t, a, s, said)
	_trade(t, a, s, said)
	_theft(t, a, s, said)
	_save(t, a, s)
	w.prefill_poll(true)
	a.free()
	clock.free()
	ents.free()
	w.free()


static func _waits(t, a: GameAuthority, s: Dictionary) -> void:
	Villages.step(a)
	Villages.build_some(a, -1)
	t.check(not a.settlements.has("villages") or a.settlements["villages"].is_empty(), "nothing is built before anyone has sown a field")
	t.check(Villages.smoke_sites(a.world, a.settlements).is_empty(), "and it sends up no smoke")


static func _builds(t, a: GameAuthority, s: Dictionary) -> void:
	Villages.sown(a)
	t.check(not Villages.smoke_sites(a.world, a.settlements).is_empty(), "once a field is sown its smoke can be seen")
	Villages.step(a)
	t.check(a.has_meta(Villages.BUILDING), "with a player near, building starts")
	var frames := 0
	while a.has_meta(Villages.BUILDING) and frames < 100000:
		Villages.build_some(a, 1500)
		frames += 1
	var rec: Dictionary = a.settlements["villages"].get(str(s["id"]), {})
	t.check(bool(rec.get("built", false)), "and finishes over %d frames" % frames)
	var missing := 0
	var total := 0
	for p: Array in VillageLayout.pieces(s):
		total += 1
		var b: Vector3i = p[0]
		if a.world.get_block(b.x, b.y, b.z) != int(p[1]):
			missing += 1
	t.check(missing == 0, "every one of its %d pieces stands (%d missing)" % [total, missing])
	var bumpy := 0
	for q: Vector2i in VillageLayout.ground():
		var b := VillageLayout.cell(s, q.x, q.y, -1)
		if a.world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR:
			bumpy += 1
	t.check(bumpy == 0, "on level ground (%d holes)" % bumpy)
	var well := VillageLayout.well(s)
	t.check(a.world.get_block(well.x, well.y, well.z) == VoxelDefs.WATER, "with water in its well")
	t.check(not Villages.fire(a, s).is_empty(), "a fire on the green")
	var goats := a.entities.typed("animal").filter(func(e): return e.has("village"))
	t.check(goats.size() == int(Villages.cfg()["goats"]) + int(Villages.cfg()["sheep"]), "goats and sheep in the pen (%d)" % goats.size())
	var crops := a.entities.typed("plant").filter(func(e): return e.has("village"))
	t.check(crops.size() == VillageLayout.plots(s).size(), "crops in every plot (%d)" % crops.size())
	for e in goats:
		Husbandry.step(a, int(e["id"]), e)
	t.check(goats.all(func(e): return float(e["health"]) >= 99.0), "the villagers keep their animals fed")


static func _people(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var pos: Vector3 = s["pos"]
	a.players[1]["pos"] = pos + Vector3(20, 0, 0)
	said.clear()
	var out := Villages.step(a)
	var mine: Array = out.get(str(s["id"]), [])
	t.check(mine.size() >= 8, "its people come out (%d)" % mine.size())
	t.check(mine.all(func(e): return str(e["type"]) == Settlements.TYPE and e.has("village")), "as people of the village")
	t.check(said.any(func(x): return x.contains("fields and goat voices")), "and the first sight is told")
	t.check(Journal.has(a, 1, "village"), "and noted in the journal")
	Settlements.step(a, 2.0)
	t.check(a.entities.typed(Settlements.TYPE).filter(func(e): return e.has("village")).size() == mine.size(),
		"the band camps' step leaves them standing")
	a.clock.hours += 0.5
	Villages.step(a)
	t.check(mine.any(func(e): return Settlements.walking(e, a.clock.hours)), "they move about the green")
	a.players[1]["pos"] = pos + Vector3(400, 0, 0)
	out = Villages.step(a)
	t.check(not out.has(str(s["id"])), "left far behind, they are not drawn")
	a.players[1]["pos"] = pos + Vector3(8, 0, 0)
	Villages.step(a)


static func _trade(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var e: Dictionary = a.entities.typed(Settlements.TYPE).filter(func(x): return x.has("village"))[0]
	var rec: Dictionary = a.settlements["villages"][str(s["id"])]
	t.check(Settlements.record_of_person(a, e) == rec, "their trade is the village's own record")
	a.players[1]["pos"] = e["pos"]
	var res: Dictionary = Settlements.interact(a, 1, int(e["id"]), e)
	t.check(res.get("action", "") == "open_trade", "E opens the trade window")
	var held := {}
	for st in rec["stores"]:
		held[str(st["item"])] = int(held.get(str(st["item"]), 0)) + int(st["count"])
	t.check(int(held.get("emmer_grain", 0)) >= 30 and int(held.get("raw_wool", 0)) >= 6 and int(held.get("hard_cheese", 0)) >= 3,
		"they hold grain, wool and cheese (%s)" % str(held))
	Inventory.add(a.inventory(1), Quality.make_stack("meat_dried", 20))
	var addr := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "meat_dried":
			addr = str(pair[0])
	var gi := -1
	for i in (rec["stores"] as Array).size():
		if str(rec["stores"][i]["item"]) == "emmer_grain":
			gi = i
	var mine: Dictionary = Inventory.get_slot(a.inventory(1), addr)
	var done := Settlements.trade(a, 1, int(e["id"]), [[addr, int(mine["count"]), Storage.selection_key(mine)]],
		[[gi, 3, Storage.selection_key(rec["stores"][gi])]])
	t.check(done.get("ok", false), "dried meat buys their grain (%s)" % str(said.back()))


static func _theft(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	var rec: Dictionary = a.settlements["villages"][str(s["id"])]
	var wall: Array = []
	for p: Array in VillageLayout.pieces(s):
		if p[2] != null and str((p[2] as Dictionary)["item"]) == "framed_wall":
			wall = p
			break
	var b: Vector3i = wall[0]
	var before := Settlements.goodwill(rec, 1)
	said.clear()
	var r := Settlements.took_piece(a, 1, b, {"item": "framed_wall", "count": 1})
	t.check(r == rec and Settlements.goodwill(rec, 1) < before and said.any(func(x): return x.contains("building")),
		"taking a piece of a house is theft")
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	Villages.mend(a, s, rec)
	t.check(a.world.get_block(b.x, b.y, b.z) == int(wall[1]), "and they put it back")
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	Villages.mend(a, s, rec)
	t.check(a.world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "only once a season")
	before = Settlements.goodwill(rec, 1)
	var goat: Dictionary = a.entities.typed("animal").filter(func(e): return e.has("village"))[0]
	var refused: Dictionary = Husbandry.interact(a, 1, int(goat["id"]), goat)
	t.check(not refused.get("ok", false), "their animals can't be handled")
	Villages.took(a, 1, goat, "animal")
	t.check(Settlements.goodwill(rec, 1) < before, "and hurting one is theft")
	before = Settlements.goodwill(rec, 1)
	var crop: Dictionary = a.entities.typed("plant").filter(func(e): return e.has("village"))[0]
	crop["g"] = 1.0
	Farming.harvest(a, 1, int(crop["id"]), crop)
	t.check(Settlements.goodwill(rec, 1) < before, "so is reaping their field")


static func _save(t, a: GameAuthority, s: Dictionary) -> void:
	var saved: Variant = bytes_to_var(var_to_bytes(Settlements.to_save(a)))
	var kept: Dictionary = a.settlements.duplicate(true)
	a.settlements = {}
	Settlements.from_save(a, saved)
	t.check(a.settlements == kept and bool(a.settlements["villages"][str(s["id"])]["built"]), "a save keeps the village")
	a.remove_meta(Villages.CHECKED) if a.has_meta(Villages.CHECKED) else null
	a.settlements.erase(Villages.FARMING)
	Villages.step(a)
	t.check(not Villages.farming_known(a.settlements), "a village's own fields don't count as a player's")
