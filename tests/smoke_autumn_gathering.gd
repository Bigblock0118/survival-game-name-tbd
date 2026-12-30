extends RefCounted
## Smoke checks for the autumn gathering (Block, 2026-12-29; AutumnGathering,
## GatheringSite). Found and run by itself (smoke_NAME.gd).
##
## The gathering meets further out than the test world's one map reaches, so
## this step makes a world of its own with the game's span and leaves the
## shared one alone.

const SEED := 20261215


static func run(t) -> void:
	print("-- Autumn gathering: the place, the days, the people, goods and news")
	var w := VoxelWorld.new()
	var span := WorldGenerator.SPAN_REGIONS
	w.set_span(span, span, span, span)
	w.keep_m = 1.0
	w.generate(SEED, true, [Vector3(118, 100, 118)])
	var at := GatheringSite.of(w)
	_site(t, w, at)
	if at.is_empty():
		w.free()
		return
	var ents := EntityManager.new()
	GeneratedEntities.spawn_all(w, ents)
	w.region_built.connect(func(_r: Vector2i, list: Array) -> void: GeneratedEntities.add_region(w, ents, list, false))
	var clock := GameClock.new()
	var a := GameAuthority.new()
	a.setup(w, ents, clock)
	var said: Array[String] = []
	a.feedback.connect(func(_pid, text): said.append(str(text)))
	var pos: Vector3 = at["pos"]
	a.add_player(1, pos + Vector3(20, 0, 0))
	w.ensure_regions_near([pos], 64.0)
	for cz in range((floori(pos.z) - 16) >> 4, ((floori(pos.z) + 16) >> 4) + 1):
		for cx in range((floori(pos.x) - 16) >> 4, ((floori(pos.x) + 16) >> 4) + 1):
			for cy in w.levels(cx, cz):
				w.get_block(cx * 16, cy * 16, cz * 16)
	_days(t)
	_built(t, a, at, said)
	_people(t, a, at, said)
	_trade(t, a, at, said)
	_news(t, a, at, said)
	_theft_and_save(t, a, at)
	w.prefill_poll(true)
	a.free()
	clock.free()
	ents.free()
	w.free()


## The game hour at noon on day `d` of year `year`'s season `season`.
static func _hour(season: int, d: int, year := 1) -> float:
	var days := float(year - 1) * Calendar.year_days() + season * Calendar.season_days() + d - 1
	return (days - float(Calendar.cfg()["start_day"])) * 24.0 + 12.0


static func _go(a: GameAuthority, p: Vector3) -> void:
	a.players[1]["pos"] = p


static func _site(t, w: VoxelWorld, at: Dictionary) -> void:
	t.check(not at.is_empty(), "a world of the game's size has a place for the gathering")
	if at.is_empty():
		return
	var pos: Vector3 = at["pos"]
	var near: Array = SettlementSites.cfg()["first_near"]
	var d := Vector2(pos.x - float(near[0]), pos.z - float(near[1])).length()
	var band: Array = AutumnGathering.cfg()["from_m"]
	t.check(d >= float(band[0]) - 1.0 and d <= float(band[1]) + 1.0, "it is %.0f m from where a new game starts" % d)
	t.check(GatheringSite.find(w.gen) == at, "the same seed gives the same place")


static func _days(t) -> void:
	var got := PackedStringArray()
	for d in [9, 10, 11, 12, 14, 15]:
		got.append(AutumnGathering.phase(_hour(2, d)))
	t.check(got == PackedStringArray(["", "smoke", "smoke", "open", "open", ""]),
		"autumn days 10 and 11 the smoke is up, 12 to 14 it is open (%s)" % ",".join(got))
	t.check(AutumnGathering.phase(_hour(1, 12)) == "" and AutumnGathering.phase(_hour(3, 12)) == "", "never outside autumn")
	t.check(AutumnGathering.phase(_hour(2, 12, 2)) == "open", "and it comes back the next year")


static func _built(t, a: GameAuthority, at: Dictionary, said: Array[String]) -> void:
	var pos: Vector3 = at["pos"]
	a.clock.hours = _hour(1, 3)   # summer: nobody there
	_go(a, pos + Vector3(20, 0, 0))
	AutumnGathering.step(a)
	var rec: Dictionary = a.settlements.get(AutumnGathering.ID, {})
	t.check(bool(rec.get("built", false)), "the place is put up the first time a player comes near")
	if rec.is_empty():
		return
	var stone := GatheringSite.stone_cells(at).filter(func(b): return a.world.get_block(b.x, b.y, b.z) == VoxelDefs.GRANITE)
	t.check(stone.size() == GatheringSite.STONE_UP, "with a standing stone %d blocks tall" % stone.size())
	t.check(GatheringSite.shelters(rec).size() == 4, "four shelters")
	t.check(not GatheringSite.fire(a, pos).is_empty(), "and one fire pit")
	t.check(a.entities.within_xz(pos, GatheringSite.CLEAR, ["tree", "boulder", "stump"]).is_empty(), "the trees cleared from the ground")
	var bed := Camps.bed_block(GatheringSite.shelters(rec)[0])
	t.check(a.world.get_block(bed.x, bed.y, bed.z) != VoxelDefs.AIR, "a bed in a shelter")
	t.check(a.entities.typed(AutumnGathering.TYPE).is_empty(), "nobody there in summer")
	t.check(GatheringSite.put_back(a, rec, at) == 0, "nothing is missing from what was put up")
	var b := GatheringSite.stone_cells(at)[1]
	var words := GatheringSite.stone_words(a.world, {"kind": "block", "micro": b * 2})
	t.check(words.contains("autumn"), "I at the standing stone says when people meet there (%s)" % words)
	t.check(GatheringSite.stone_words(a.world, {"kind": "block", "micro": (b + Vector3i(20, 0, 0)) * 2}) == "" and said.is_empty(), "and nothing at other stone")


static func _people(t, a: GameAuthority, at: Dictionary, said: Array[String]) -> void:
	var pos: Vector3 = at["pos"]
	a.clock.hours = _hour(2, 10)
	AutumnGathering.step(a)
	var out: Array = a.entities.typed(AutumnGathering.TYPE)
	t.check(out.size() == 1 and str(out[0]["role"]) == "elder", "while the smoke goes up before it opens only the elder is there (%d)" % out.size())
	if out.is_empty():
		return
	var early: Dictionary = AutumnGathering.interact(a, 1, int(out[0]["id"]), out[0])
	t.check(not early.get("ok", false), "and there is no trade yet")
	t.check(str(GatheringSite.fire(a, pos).get("stage", "")) == "fuel", "the fire is lit")
	a.clock.hours = _hour(2, 12)
	said.clear()
	AutumnGathering.step(a)
	out = a.entities.typed(AutumnGathering.TYPE)
	var want: int = (AutumnGathering.cfg()["roles"] as Array).size()
	t.check(out.size() == want, "once it opens %d people are round the fire (%d)" % [want, out.size()])
	t.check(out.all(func(e): return Vector2((e["pos"] as Vector3).x - pos.x, (e["pos"] as Vector3).z - pos.z).length() < 6.0), "all within a few steps of it")
	t.check(said.any(func(s): return s.contains("autumn gathering")), "and the player is told what they have come to")
	said.clear()
	AutumnGathering.step(a)
	t.check(a.entities.typed(AutumnGathering.TYPE).size() == want and said.is_empty(), "no more come, and it is told once")
	a.clock.hours += 1.0
	AutumnGathering.step(a)
	t.check(a.entities.typed(AutumnGathering.TYPE).any(func(e): return Settlements.walking(e, a.clock.hours)), "they move about their places")
	_go(a, pos + Vector3(400, 0, 0))
	AutumnGathering.step(a)
	t.check(a.entities.typed(AutumnGathering.TYPE).is_empty() and str(GatheringSite.fire(a, pos).get("stage", "")) == "out", "left far behind, they are not drawn and the fire is let out")
	_go(a, pos + Vector3(6, 0, 0))
	AutumnGathering.step(a)
	_fire_kept(t, a, pos, said)


static func _fire_kept(t, a: GameAuthority, pos: Vector3, said: Array[String]) -> void:
	var start := a.clock.hours
	var fire := GatheringSite.fire(a, pos)
	fire["stage"] = "out"
	fire.erase("band_lit_h")
	a.survived_until = start - 5.0
	AutumnGathering.step(a)
	t.check(str(fire["stage"]) == "out", "while a time skip is still being caught up the fire is not lit")
	a.survived_until = start
	AutumnGathering.step(a)
	t.check(str(fire["stage"]) == "fuel", "and is lit once it has")
	Climate.set_weather_override("clear")
	said.clear()
	for i in 360:   # six game hours, a minute at a time
		a.clock.hours += 1.0 / 60.0
		Fires.step_all(a, 1.0 / 60.0)
		a.survived_until = a.clock.hours
		AutumnGathering.step(a)
	t.check(str(fire["stage"]) == "fuel" and not said.any(func(s): return s.contains("burning low")),
		"and they keep it burning for six hours (%s, %.1f h of wood)" % [fire["stage"], float(fire["burn_h"])])
	Climate.set_weather_override("")
	a.survived_until = -1.0
	a.clock.hours = start


static func _trade(t, a: GameAuthority, at: Dictionary, said: Array[String]) -> void:
	var rec := AutumnGathering.record(a)
	var held := {}
	for st in rec["stores"]:
		held[str(st["item"])] = int(held.get(str(st["item"]), 0)) + int(st["count"])
	t.check(int(held.get("emmer_grain", 0)) >= 20 and int(held.get("leather", 0)) >= 4 and int(held.get("meat_dried", 0)) >= 12,
		"they bring seed grain, leather and dried meat in plenty (%s)" % str(held))
	t.check(not held.has("copper_cake") and not (rec["people"] as Array).any(func(p): return str(p["role"]) == "trader"), "no copper trader before copper is known")
	var salt := [Quality.make_stack("salt", 1)]
	var ask := float(Settlements.prices(rec, [], salt, a.clock.hours)["ask"])
	var band := rec.duplicate(true)
	band.erase("their_mult")
	t.check(ask < float(Settlements.prices(band, [], salt, a.clock.hours)["ask"]) - 0.0001, "they ask less than a band would for the same thing")
	var e := _person(a, "elder")
	t.check(Settlements.trades(e) and Settlements.record_of_person(a, e) == rec, "their trade is the gathering's own record")
	_go(a, e["pos"])
	var res: Dictionary = AutumnGathering.interact(a, 1, int(e["id"]), e)
	t.check(res.get("action", "") == "open_trade", "E opens the trade window")
	# A fair trade: enough dried meat for one salt.
	Inventory.add(a.inventory(1), Quality.make_stack("meat_dried", 20))
	var addr := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "meat_dried":
			addr = str(pair[0])
	var si := -1
	for i in (rec["stores"] as Array).size():
		if str(rec["stores"][i]["item"]) == "salt":
			si = i
	if addr == "" or si < 0:
		t.check(false, "meat to give and salt to take")
		return
	var mine: Dictionary = Inventory.get_slot(a.inventory(1), addr)
	var done := Settlements.trade(a, 1, int(e["id"]), [[addr, int(mine["count"]), Storage.selection_key(mine)]],
		[[si, 1, Storage.selection_key(rec["stores"][si])]])
	t.check(done.get("ok", false), "dried meat buys salt there (%s)" % str(said.back()))
	# Copper known: the trader joins, with copper.
	a.settlements["copper"] = true
	AutumnGathering.catch_up(a, rec)
	AutumnGathering.step(a)
	t.check((rec["stores"] as Array).any(func(st): return str(st["item"]) == "copper_cake"), "once copper is known there is copper to be had")
	AutumnGathering.catch_up(a, rec)
	var traders := (rec["people"] as Array).filter(func(p): return str(p["role"]) == "trader").size()
	t.check(traders == 1 and not _person(a, "trader").is_empty(), "and the copper trader is there, one of them")
	a.settlements["copper"] = false


static func _person(a: GameAuthority, role: String) -> Dictionary:
	for e in a.entities.typed(AutumnGathering.TYPE):
		if str(e["role"]) == role:
			return e
	return {}


static func _news(t, a: GameAuthority, at: Dictionary, said: Array[String]) -> void:
	var rec := AutumnGathering.record(a)
	var pos: Vector3 = at["pos"]
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "the world has band camps")
	if not sites.is_empty():
		var sid := str(sites[0]["id"])
		var news := AutumnGathering.news(a, sid)
		t.check(news.contains("gathering fire is lit"), "a band says the gathering fire is lit and which way (%s)" % news)
		var h := a.clock.hours
		a.clock.hours = _hour(1, 12)
		t.check(AutumnGathering.news(a, sid) == "", "and says nothing of it in summer")
		a.clock.hours = h
	# The elder marks camps on a bark map that shows the ground.
	rec["marked"] = {}
	var e := _person(a, "elder")
	if e.is_empty():
		return
	said.clear()
	AutumnGathering.interact(a, 1, int(e["id"]), e)
	t.check(said.any(func(s): return s.contains("bark map")), "with no map the elder asks for one")
	var map := Quality.make_stack("map_bark")
	Maps.settle(a, map)
	Maps.record(a, 1, map, pos, 0.0)
	a.inventory(1)["hotbar"][7] = map
	AutumnGathering.interact(a, 1, int(e["id"]), e)
	var signs: Array = Maps.current_page(map).get("signs", [])
	t.check(signs.any(func(sg): return str(sg["name"]) == "Gathering"), "the elder marks the gathering on the map (%d signs)" % signs.size())
	var n := signs.size()
	rec["marked"] = {}
	AutumnGathering.mark_camps(a, 1, rec)
	t.check((Maps.current_page(map).get("signs", []) as Array).size() == n, "marking again adds nothing twice")


static func _theft_and_save(t, a: GameAuthority, at: Dictionary) -> void:
	var rec := AutumnGathering.record(a)
	var lean: Dictionary = GatheringSite.shelters(rec)[0]
	var piece: Vector3i = Camps.whole_blocks(lean)[0][0]
	var before := Settlements.goodwill(rec, 1)
	var got := Settlements.took_piece(a, 1, piece, {"item": "post", "count": 1})
	t.check(got == rec and Settlements.goodwill(rec, 1) < before, "taking their shelter apart while they are there is held against you")
	var pos: Vector3 = at["pos"]
	t.check(AutumnGathering.took_piece(a, 1, Vector3i(pos) + Vector3i(30, 0, 30), {"item": "post"}).is_empty(), "a piece somewhere else is not theirs")
	var saved: Dictionary = bytes_to_var(var_to_bytes(Settlements.to_save(a)))
	t.check(saved.get(AutumnGathering.ID, {}) == rec, "the gathering's record is saved")
	var c := BandSmoke.gathering_column(a.world, pos + Vector3(1500, 0, 0), _hour(2, 10))
	t.check(not c.is_empty() and not bool(c["near"]), "its dark smoke shows 1.5 km off before it opens")
	t.check(BandSmoke.gathering_column(a.world, pos + Vector3(2500, 0, 0), _hour(2, 12)).is_empty()
		and BandSmoke.gathering_column(a.world, pos + Vector3(500, 0, 0), _hour(1, 12)).is_empty(), "not from 2.5 km, nor in summer")
	var col := BandSmoke.tall_column(BandSmoke.puff_mesh(BandSmoke.TALL_PUFF_M))
	t.check(col.visibility_aabb.size.y > 90.0 and col.lifetime > BandSmoke.LIFE_S, "a column taller than a camp's")
	t.check(col.local_coords, "its puffs stay with it when the drawn world is shifted back to the camera")
	col.free()
	a.clock.hours = _hour(2, 16)
	AutumnGathering.step(a)
	t.check(a.entities.typed(AutumnGathering.TYPE).is_empty(), "when it ends they are gone")
	a.clock.hours = _hour(2, 12, 2)
	AutumnGathering.catch_up(a, rec)
	t.check(int(rec["season"]) == 2, "the next autumn they bring new goods")
