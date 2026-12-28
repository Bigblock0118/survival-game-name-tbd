extends RefCounted
## Smoke checks for snow stores (ColdStores; Block, question 4303 (a)):
## snow lying outside is packed into a lined pit, or round a box in a
## cellar, by hand or spade; it holds the store near freezing and damp, melts
## with the warmth, waits out a frost and is gone at last. Own file; run from
## the smoke test with `t` = the smoke test. Turns seasons on and puts the
## fixed climate back at the end.


static func _box(pos: Vector3) -> Dictionary:
	var e := {"type": "storage", "pos": pos, "item": Quality.make_stack("bark_box")}
	var slots := []
	slots.resize(int(Storage.cdef("bark_box").get("slots", 1)))
	e["item"]["contents"] = slots
	return e


static func _pit(pos: Vector3) -> Dictionary:
	var slots := []
	slots.resize(12)
	return {"type": "storage", "pos": pos, "pit": "birch_bark", "contents": slots}


## The first hour from `from_h` where enough snow lies to pack, or -1.
static func _snowy_hour(a: GameAuthority, pos: Vector3, from_h: float) -> float:
	var h := from_h
	while h < from_h + 112.0 * 24.0 * 3.0:
		a.clock.hours = h
		if ColdStores.snow_lies(a, pos):
			return h
		h += 12.0
	return -1.0


static func _right_click(a: GameAuthority, id: int, pos: Vector3) -> Dictionary:
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	return a.request_place(1, "", {"kind": "entity", "id": id, "position": pos})


static func run(t) -> void:
	print("-- snow stores (question 4303)")
	var site: Vector3i = t._find_flat_site(160, 160)
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the snow store tests")
	var cfg := ColdStores.cfg()
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_h: float = a.clock.hours
	a.survival_frozen = true
	t._clear_inv()
	var pos := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(pos + Vector3(1.2, 0.0, 0.0))
	var pit_id := a.entities.add(_pit(pos), true)
	var pit := a.entities.get_entity(pit_id)
	t.check(not ColdStores.snow_lies(a, pos) and not _right_click(a, pit_id, pos).get("ok", false),
		"with no snow lying nothing is packed")

	Climate.set_fixed(false)
	Snow.reset()
	var winter0 := (28.0 - Calendar.day_of_year(0.0) + 56.0) * 24.0
	var snowy := _snowy_hour(a, pos, winter0)
	t.check(snowy > 0.0, "snow lies some winter day (%s)" % Calendar.date_text(maxf(snowy, 0.0)))
	a.clock.hours = maxf(snowy, 0.0)

	# --- packing -------------------------------------------------------------
	t.check(ColdStores.line(a, pit) == "", "an unpacked pit says nothing of snow")
	var r := _right_click(a, pit_id, pos)
	t.check(r.get("ok", false) and str(r.get("action", "")) == "pack_snow" and is_equal_approx(ColdStores.snow_kg(pit), float(cfg["hand_kg"])),
		"bare hands pack a load into the pit (%s)" % str(r))
	t._hold("wooden_spade")
	var dur: int = a.inventory(1)["hotbar"][0]["dur"]
	var held := ColdStores.snow_kg(pit)
	r = _right_click(a, pit_id, pos)
	t.check(r.get("ok", false) and is_equal_approx(ColdStores.snow_kg(pit) - held, float(cfg["spade_kg"])),
		"a spade packs a bigger load")
	t.check(int(a.inventory(1)["hotbar"][0]["dur"]) < dur and a.inventory(1)["hotbar"][0]["item"] == "wooden_spade",
		"the spade wears and stays in hand, not put in the pit")
	t.check(not ColdStores.wants(a, 1, a.inventory(1)["hotbar"][0], {"kind": "entity", "id": pit_id, "lay": true}),
		"Shift+right click still puts the spade in")
	for i in 8:
		_right_click(a, pit_id, pos)
	t.check(is_equal_approx(ColdStores.snow_kg(pit), float(cfg["max_kg"])), "a pit takes %s and no more" % Units.mass(float(cfg["max_kg"]), 0))
	t.check(not ColdStores.wants(a, 1, a.inventory(1)["hotbar"][0], {"kind": "entity", "id": pit_id}),
		"a full pit leaves the right click to storing")
	t._clear_inv()
	t.check(ColdStores.line(a, pit).begins_with("Packed with"), "the target box says so (%s)" % ColdStores.line(a, pit))

	# --- cold, damp and melting ------------------------------------------------
	var place := Storage.keep_place(a, pit)
	var summer := (28.0 - Calendar.day_of_year(0.0) + 14.0) * 24.0 + Calendar.year_days() * 24.0 * ceilf(snowy / (Calendar.year_days() * 24.0))
	t.check(Storage.open_air_c(place, summer + 12.0) > float(cfg["snow_c"]) + 3.0 and Storage.keep_air_c(place, summer + 12.0) <= float(cfg["snow_c"]),
		"at midsummer the snow holds the pit near freezing")
	var apples := Quality.make_stack("crab_apples")
	var snowy_pit := pit.duplicate(true)
	snowy_pit["contents"][0] = apples.duplicate(true)
	var plain := _pit(pos)
	plain["contents"][0] = apples.duplicate(true)
	a.clock.hours = summer
	Storage.step(a, snowy_pit, 120.0, summer)
	Storage.step(a, plain, 120.0, summer)
	t.check(Spoilage.frac(snowy_pit["contents"][0]) < Spoilage.frac(plain["contents"][0]) * 0.8,
		"food keeps longer in the packed pit (%.2f against %.2f)" % [Spoilage.frac(snowy_pit["contents"][0]), Spoilage.frac(plain["contents"][0])])
	t.check(ColdStores.snow_kg(snowy_pit) < float(cfg["max_kg"]) and ColdStores.snow_kg(snowy_pit) > 0.0,
		"five summer days melt some of it (%s left)" % Units.mass(ColdStores.snow_kg(snowy_pit), 0))
	var fish := snowy_pit.duplicate(true)
	fish["contents"][0] = Quality.make_stack("fish_dried")
	t.check(Storage.damp_line(a, fish).begins_with("Damp"), "meltwater makes even a bark-lined pit damp")
	var empty := pit.duplicate(true)
	empty[ColdStores.KEY] = float(cfg["max_kg"]) * 0.5
	for i in 6:
		Storage.step(a, empty, 240.0, summer + 240.0 * (i + 1))
	t.check(not empty.has(ColdStores.KEY), "sixty warm days melt half a load away, in an empty pit too")
	var spring_pit := pit.duplicate(true)
	var thaw := (28.0 - Calendar.day_of_year(0.0)) * 24.0 + Calendar.year_days() * 24.0 * ceilf(snowy / (Calendar.year_days() * 24.0))
	Storage.step(a, spring_pit, 28.0 * 24.0, thaw + 28.0 * 24.0)
	t.check(ColdStores.snow_kg(spring_pit) > float(cfg["max_kg"]) * 0.2,
		"a full pit packed at the thaw outlasts the spring (%s left)" % Units.mass(ColdStores.snow_kg(spring_pit), 0))
	t.check(ColdStores.melt_kg(-4.0, 24.0) == 0.0 and ColdStores.melt_kg(10.0, 24.0) > 0.0, "it doesn't melt in a frost")
	a.clock.hours = snowy

	# --- cellars ---------------------------------------------------------------
	var changed: Array = []
	var put := func(x: int, y: int, z: int, m: int) -> void:
		changed.append([Vector3i(x, y, z), w.get_block_raw(x, y, z)])
		w.set_block(x, y, z, m)
	var f := site.y - 6
	for x in 4:
		for z in 4:
			for y in [f, f + 1]:
				put.call(site.x + 3 + x, y, site.z + 3 + z, VoxelDefs.AIR)
	var pa := Vector3(site.x + 3.5, f, site.z + 3.5)
	var pb := Vector3(site.x + 5.5, f, site.z + 4.5)
	var a_id := a.entities.add(_box(pa), true)
	var b_id := a.entities.add(_box(pb), true)
	t.check(str(StoreRooms.at(a, pa)["kind"]) == "cellar", "a room dug deep is a cellar (%s)" % str(StoreRooms.at(a, pa)["why"]))
	t._stand(pa + Vector3(1.0, 0.0, 0.0))
	r = _right_click(a, a_id, pa)
	var box_a := a.entities.get_entity(a_id)
	var box_b := a.entities.get_entity(b_id)
	t.check(r.get("ok", false) and ColdStores.snow_kg(box_a) > 0.0, "snow is packed round a box in a cellar (%s)" % str(r))
	t.check(is_equal_approx(float(Storage.keep_place(a, box_b)["snow_kg"]), ColdStores.snow_kg(box_a))
		and Storage.keep_air_c(Storage.keep_place(a, box_b), summer) <= float(cfg["snow_c"]),
		"and cools every store in the cellar")
	t.check(ColdStores.line(a, box_b).begins_with("The snow in this cellar"), "the other box says why it is cold")
	_right_click(a, b_id, pb)
	t.check(is_equal_approx(float(Storage.keep_place(a, box_a)["snow_kg"]), ColdStores.snow_kg(box_a) + ColdStores.snow_kg(box_b)), "loads round two boxes add up")
	t.check(Lifting.PLACE_KEYS.has(ColdStores.KEY), "lifting a box leaves its snow behind")
	var outside := a.entities.add(_box(pos + Vector3(2.0, 0.0, 0.0)), true)
	t.check(ColdStores.place_refusal(a, a.entities.get_entity(outside)) != "", "a box out on the ground takes no snow")
	var cache := _box(pa)
	cache["item"] = Quality.make_stack("raised_cache")
	t.check(not ColdStores.holds_snow(cache), "nor does the raised cache")
	t.check(GuideBook.exists("entry:snow_stores") and GuideBook.chapter_of("entry:snow_stores") == GuideBook.chapter_of("entry:store_rooms"),
		"the field guide has a snow stores page beside store rooms")

	# --- clean up ----------------------------------------------------------------
	for id in [pit_id, a_id, b_id, outside]:
		a.entities.remove(id)
	changed.reverse()
	for c in changed:
		var p: Vector3i = c[0]
		w.set_block(p.x, p.y, p.z, int(c[1]))
	Climate.set_fixed(true)
	Snow.reset()
	a.clock.hours = saved_h
	a.players[1]["pos"] = saved_pos
	t._clear_inv()
	a.survival_frozen = false
