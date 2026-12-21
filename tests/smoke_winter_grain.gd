extends RefCounted
## Smoke checks for crops and the seasons (Block, question 205: "winter
## grains wait"): einkorn and barley sown in autumn sit through winter and
## ripen early the next summer; other crops die in frost. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test. Turns seasons on and puts the fixed climate back.


static func _crop(a: GameAuthority, species: String, b: Vector3i, h: float) -> int:
	var e := Gathering.make_plant(species, Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5))
	e["crop"] = true
	e["sown_h"] = h
	e["g"] = 0.0
	e["g_h"] = h
	e["fit_sum"] = 0.0
	return a.entities.add(e)


## Steps a crop an hour at a time from its sowing to `to_h` (or until it
## is gone). Returns the hour it ripened (-1 if not), and leaves the clock.
static func _grow(a: GameAuthority, id: int, from_h: float, to_h: float) -> float:
	var h := from_h
	var ripe := -1.0
	while h < to_h:
		h += 6.0
		a.clock.hours = h
		var e := a.entities.get_entity(id)
		if e.is_empty():
			return -2.0
		Farming.step(a, id, e)
		e = a.entities.get_entity(id)
		if not e.is_empty() and ripe < 0.0 and float(e.get("g", 0.0)) >= 1.0:
			ripe = h
	return ripe


static func run(t, site: Vector3i) -> void:
	print("-- winter grains: autumn-sown einkorn wheat and barley overwinter, frost kills other crops")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the winter grain tests")
	if site.x < 0:
		return
	var saved_h: float = a.clock.hours
	var old := {}
	var plots := [site, site + Vector3i(2, 0, 0), site + Vector3i(4, 0, 0)]
	for p in plots:
		var pb: Vector3i = p
		old[pb] = w.get_block_raw(pb.x, pb.y, pb.z)
		w.set_block(pb.x, pb.y, pb.z, Farming.tilled_id())
	t.check(not Farming.frost_kills(a, {"species": "nettle", "pos": Vector3(site)}, 0.0, 500.0),
		"in a fixed climate (tests) frost never kills a crop")
	Climate.set_fixed(false)
	var day := 24.0
	var sd := Calendar.season_days()
	var summer0 := (sd - Calendar.day_of_year(0.0)) * day   # first hour of the first summer
	var autumn0 := summer0 + sd * day
	var summer2 := summer0 + sd * day * 4.0
	var sow_h := autumn0 + 3.0 * day
	# Einkorn sown in early autumn: a green tuft that waits, then ripens early next summer.
	var ein := _crop(a, "wild_einkorn", plots[0], sow_h)
	var ripe := _grow(a, ein, sow_h, summer2 + sd * day)
	var e := a.entities.get_entity(ein)
	t.check(ripe > 0.0, "autumn-sown einkorn wheat lives through the winter and ripens")
	if ripe > 0.0:
		t.check(Calendar.season(ripe) == "summer" and Calendar.day_of_season(ripe) <= 14,
			"it ripens early the next summer (%s)" % Calendar.date_text(ripe))
	# Halfway through winter it is still a capped tuft, marked wintering.
	var bar := _crop(a, "wild_barley", plots[1], sow_h)
	var mid_winter := autumn0 + sd * day * 1.5
	_grow(a, bar, sow_h, mid_winter)
	e = a.entities.get_entity(bar)
	var cap := float(Farming.crop_cfg("wild_barley")["overwinter"]["cap"])
	t.check(not e.is_empty() and bool(e.get("wintering", false)) and float(e["g"]) <= cap + 0.001,
		"barley sown in autumn stops at a green tuft in winter (%d%% grown)" % roundi(float(e.get("g", 0.0)) * 100.0))
	t.check(Farming.crop_info(a, e).contains("waits out the winter"), "the crop's reading says it waits for spring")
	# Nettles (not hardy) sown in autumn die in the first hard frost.
	var net := _crop(a, "nettle", plots[2], sow_h)
	var res := _grow(a, net, sow_h, mid_winter)
	t.check(res == -2.0 and a.entities.get_entity(net).is_empty(), "nettles sown in autumn die in the frost")
	for id in [ein, bar]:
		if not a.entities.get_entity(id).is_empty():
			a.entities.remove(id)
	for p in old:
		var pb: Vector3i = p
		w.set_block(pb.x, pb.y, pb.z, int(old[p]))
	Climate.set_fixed(true)
	a.clock.hours = saved_h
