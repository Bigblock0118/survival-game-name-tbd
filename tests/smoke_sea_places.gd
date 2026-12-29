extends RefCounted
## Smoke checks for the fishing banks, boulder reefs and lagoons (asked for by
## Kyle, 2026-12-28; SeaPlaces, SeaBiomes, SeaPlaceLife, BankLife): where they
## lie, the shape of each, what grows and swims there, the still warm water of
## a lagoon and the birds over a bank. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test. Makes
## its own small worlds, one at each place.


static func run(t) -> void:
	print("-- sea places: fishing banks, boulder reefs, lagoons")
	var seed: int = t.world.world_seed
	_where(t, seed)
	_data(t)
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	var was_pos: Vector3 = a.players[1]["pos"]
	var lag := SeaPlaces.nearest(seed, Vector2(512, 512), SeaPlaces.LAGOON_W)
	var w := _world(seed, Vector2(lag.x, lag.y), 60.0)
	a.world = w
	_lagoon(t, a, w, lag)
	var reef := SeaPlaces.nearest_named(w, "boulders", Vector2(lag.x, lag.y))
	t.check(reef != Vector2.INF, "there is a boulder reef off that shore")
	w.ensure_regions_near([Vector3(reef.x, 0, reef.y)], 40.0)
	_boulders(t, a, w, reef)
	a.world = was
	w.free()
	var bank := SeaPlaces.nearest(seed, Vector2(512, 512), SeaPlaces.BANK_W)
	w = _world(seed, Vector2(bank.x, bank.y), 60.0)
	a.world = w
	_bank(t, a, w, bank)
	a.world = was
	a.players[1]["pos"] = was_pos
	a.remove_meta(SeaPlaceLife.META)
	w.free()


static func _world(seed: int, at: Vector2, r: float) -> VoxelWorld:
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(at.x, 0, at.y)])
	w.ensure_regions_near([Vector3(at.x, 0, at.y)], r)
	return w


static func _where(t, seed: int) -> void:
	var seas := 0
	var coasts := 0   # those with land beside them: the open sea's have no shore for a lagoon
	var banks := 0
	var lagoons := 0
	var near_land := 0
	for bz in range(-3, 4):
		for bx in range(-3, 4):
			var b := Vector2i(bx, bz)
			if not Basins.is_sea(b, seed):
				continue
			seas += 1
			coasts += 1 if not Basins._land_sides(b, seed).is_empty() else 0
			for c in SeaPlaces.places_of(b, seed):
				if c.w == SeaPlaces.BANK_W:
					banks += 1
					if Basins.sea_dist_at(c.x, c.y, seed) > -SeaPlaces.BANK_OUT + 25.0:
						near_land += 1
				else:
					lagoons += 1
	t.check(banks * 3 >= seas and lagoons * 3 >= coasts * 2, "banks and lagoons are common enough to find (%d and %d in %d seas, %d of them beside land)" % [banks, lagoons, seas, coasts])
	t.check(near_land == 0, "every fishing bank lies far out from the mainland and the islands")


static func _data(t) -> void:
	var known := true
	var crowd: Dictionary = SeaPlaceLife.cfg()["crowd"]
	for pl in crowd:
		for sp in crowd[pl]:
			known = known and Animals.cfg("species").has(sp) and float(crowd[pl][sp]) > 1.0
	t.check(known, "every species that crowds a sea place is a known animal, and more of it than usual")
	t.check(SeaPlaceLife.crowd("cod", "bank") > 1.0 and SeaPlaceLife.crowd("cod", "") == 1.0 and SeaPlaceLife.crowd("lobster", "boulders") > 1.0
		and SeaPlaceLife.crowd("conger_eel", "boulders") > 1.0, "cod crowd the banks, lobsters and congers the boulder reefs")
	var raw := GameData.item("anemones_raw")
	t.check(raw.has("raw_risk") and str(raw["cooks_into"]) == "anemones_cooked" and GameData.item("anemones_cooked").has("food"),
		"anemones sting raw and roast into food")
	t.check(Farming.is_fertilizer("sea_sponge") and not GameData.item("sea_sponge").has("food"), "a sea sponge feeds a plot and isn't food")
	t.check(bool(GameData.plant("sea_fans").get("look_only", false)), "a sea fan gives nothing")
	t.check(AnimalModels.SPECIES.has("mute_swan") and AnimalModels.SPECIES.has("young_mullet"), "the swan and the young mullet have their own models")
	for sp in ["mute_swan", "young_mullet"]:
		for type in ["animal", "carcass"]:
			var n := AnimalModels.build({"type": type, "species": sp, "id": 3})
			t.check(n != null and n.find_children("*", "MeshInstance3D", true, false).size() > 5, "the %s's %s model is built" % [sp, type])
			n.free()


## What the count of a species near a player comes to after many passes.
static func _gather(t, a: GameAuthority, at: Vector3, species: Array, passes := 40) -> Dictionary:
	for e in a.entities.typed("animal"):
		a.entities.remove(int(e["id"]))
	a.players[1]["pos"] = at
	var was_h := a.clock.hours
	for i in passes:
		a.clock.hours = was_h + i * 0.05
		for sp in species:
			Animals._spawn_species(a, 1, sp)
		SeaPlaceLife.spawn_seals(a, 1, at)
	a.clock.hours = was_h
	var out := {}
	for e in a.entities.typed("animal"):
		out[e["species"]] = (out.get(e["species"], []) as Array) + [e]
	return out


static func _clear(a: GameAuthority) -> void:
	for e in a.entities.typed("animal"):
		a.entities.remove(int(e["id"]))


static func _lagoon(t, a: GameAuthority, w: VoxelWorld, lag: Vector4) -> void:
	var seed := w.world_seed
	var water := 0
	var bad := []
	var bar := 0
	var bar_low := 0
	var mid := Vector2.INF
	var deepest := 0.0
	var r := int(lag.z)
	for dz in range(-r, r + 1, 2):
		for dx in range(-r, r + 1, 2):
			var x := floori(lag.x) + dx
			var z := floori(lag.y) + dz
			var sd := Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
			if SeaPlaces.in_lagoon(w, x + 0.5, z + 0.5):
				water += 1
				var d := float(w.water_surface(x, z) - w.gen_height(x, z))
				if d > deepest:
					deepest = d
					mid = Vector2(x + 0.5, z + 0.5)
				if d > 3.0 or w.water_surface(x, z) != Basins.SEA_LEVEL or Sea.at(w, x, z):
					bad.append([x, z, d])
			elif sd > 2.0 and sd < 7.0 and SeaPlaces.on_bar(SeaPlaces.near_lagoons(seed, x + 0.5, z + 0.5), x + 0.5, z + 0.5, sd, seed):
				bar += 1
				if w.gen.gen_ground(x, w.gen_height(x, z), z) != VoxelDefs.GRAVEL:
					bar_low += 1
	t.check(water > 150 and bad.is_empty(), "a lagoon holds shallow water at the sea's level, apart from the sea (%d columns, odd: %s)" % [water, bad.slice(0, 3)])
	t.check(bar > 40 and bar_low * 10 <= bar, "a bar of pebbles lies between it and the sea (%d columns, %d not gravel)" % [bar, bar_low])
	t.check(mid != Vector2.INF and deepest >= 1.5, "it is deep enough to swim in (%.1f m)" % deepest)
	if mid == Vector2.INF:
		return
	# The water: salt, still, no tide, warm in summer.
	w.tide_m = -2.0
	t.check(Sea.surface_shift(w, mid.x, mid.y) == 0.0, "the tide doesn't move a lagoon's water")
	w.tide_m = 0.0
	t.check(Salt.is_brine_water(w, floori(mid.x), floori(mid.y)) and is_equal_approx(Salt.strength_at(w, floori(mid.x), floori(mid.y)), Salt.sea_g_per_l()),
		"a lagoon's water is as salt as the sea")
	var hi := {"lagoon": -INF, "sea": -INF}
	var yh := Calendar.year_days() * 24.0
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	for i in 48:
		for k in hi:
			hi[k] = maxf(hi[k], ColdWater.season_in(k, yh * 10.0 + yh * i / 48.0, 0.0))
	Climate.set_fixed(was_fixed)
	t.check(hi["lagoon"] > hi["sea"] + 3.0, "a lagoon is warmer than the sea in summer (%.0f and %.0f degrees)" % [hi["lagoon"], hi["sea"]])
	# What lives there.
	t.check(Animals.in_waters(a, "mute_swan", mid.x, mid.y) and Animals.in_waters(a, "young_mullet", mid.x, mid.y) and Animals.in_waters(a, "eel", mid.x, mid.y)
		and Animals.in_waters(a, "flounder", mid.x, mid.y), "swans, young mullet, eels and flounder live in a lagoon")
	t.check(not Animals.in_waters(a, "trout", mid.x, mid.y) and not Animals.in_waters(a, "cod", mid.x, mid.y) and not Animals.in_waters(a, "harbour_porpoise", mid.x, mid.y),
		"trout, cod and porpoises don't")
	# The start map's lakes and river: fresh water, no lagoon (dry spots count
	# as fresh for `in_waters`, which only tells one water from another).
	var fresh := 0
	var strays := 0
	for fz in range(0, 512, 8):
		for fx in range(0, 512, 8):
			if not SeaPlaces.in_lagoon(w, fx, fz):
				fresh += 1
				strays += int(Animals.in_waters(a, "mute_swan", fx, fz)) + int(Animals.in_waters(a, "young_mullet", fx, fz))
	t.check(fresh > 20 and strays == 0, "swans and young mullet keep to the lagoons, off lakes and rivers (%d spots, %d strays)" % [fresh, strays])
	var out := SeaPlaces.nearest_named(w, "lagoon", Vector2(lag.x, lag.y))
	t.check(SeaPlaces.on_bar(PackedVector4Array([lag]), out.x, out.y, Basins.sea_dist_at(out.x, out.y, seed), seed), "the F6 jump lands on the pebble bar")
	var got := _gather(t, a, Vector3(out.x, w.ground_height_at(out.x, out.y, 200.0), out.y), ["mute_swan", "young_mullet"], 60)
	var swans: Array = got.get("mute_swan", [])
	t.check(swans.size() == 2 and (got.get("young_mullet", []) as Array).size() >= 10, "a pair of swans and a school of young mullet gather (%d, %d)" % [swans.size(), (got.get("young_mullet", []) as Array).size()])
	if not swans.is_empty():
		var e: Dictionary = swans[0]
		var from: Vector3 = e["pos"]
		a.players[1]["pos"] = from + Vector3(200, 0, 0)
		for i in 400:
			a.clock.hours += 0.1 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
			Animals.step(a, e, 0.1)
		var now: Vector3 = e["pos"]
		t.check(absf(now.y - (Basins.SEA_LEVEL + 1.0)) < 0.15 and SeaPlaces.in_lagoon(w, now.x, now.z) and from.distance_to(now) > 0.5,
			"a swan swims about at the surface of its lagoon (%s to %s)" % [from, now])
	_clear(a)
	var beds := {}
	for g in w.generated_entities:
		var d: Dictionary = g
		if str(d.get("type", "")) == "plant" and SeaPlaces.in_lagoon(w, (d["pos"] as Vector3).x, (d["pos"] as Vector3).z):
			beds[d["species"]] = int(beds.get(d["species"], 0)) + 1
	t.check(not beds.has("cattail") and not beds.has("crayfish"), "no fresh-water plants stand in the salt water")
	t.check(int(beds.get("eelgrass", 0)) > 10 and int(beds.get("cockle_bed", 0)) > 0, "eelgrass and cockles cover a lagoon's bed (%s)" % beds)


static func _boulders(t, a: GameAuthority, w: VoxelWorld, reef: Vector2) -> void:
	var seed := w.world_seed
	var rock := 0
	var cols := 0
	var least := INF
	var tall := 0.0
	for dz in range(-24, 25):
		for dx in range(-24, 25):
			var x := floori(reef.x) + dx
			var z := floori(reef.y) + dz
			var out_m := -Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
			if not SeaBiomes.in_boulders(x + 0.5, z + 0.5, out_m, seed):
				continue
			cols += 1
			var h := w.gen_height(x, z)
			least = minf(least, w.water_surface(x, z) - h)
			tall = maxf(tall, h - w.gen_height(x + 3, z))
			if VoxelDefs.harvest_class(w.gen.gen_ground(x, h, z)) == VoxelDefs.CLASS_STONE:
				rock += 1
	t.check(cols > 200 and rock * 20 >= cols * 19, "a boulder reef is bare rock (%d of %d)" % [rock, cols])
	t.check(tall >= 2.0 and least >= 3.0, "its boulders stand tall but under the lowest tide (%.0f m, %.0f m of water over the top)" % [tall, least])
	var low_tide := 0.0
	for i in 2000:
		low_tide = minf(low_tide, Sea.tide_m(i * 0.37))
	var grows := {}
	var kelp := 0
	var walls := 0
	var loose := 0
	var shallow := INF   # the least water over the foot of a stand, at the lowest tide
	for g in w.generated_entities:
		var d: Dictionary = g
		if str(d.get("type", "")) != "plant":
			continue
		var p: Vector3 = d["pos"]
		if Vector2(p.x, p.z).distance_to(reef) < 60.0 and SeaBiomes.in_boulders(p.x, p.z, -Basins.sea_dist_at(p.x, p.z, seed), seed):
			grows[d["species"]] = int(grows.get(d["species"], 0)) + 1
			kelp += int(d["species"] == "kelp")
			if str(d["species"]) in ["anemones", "sea_sponges", "sea_fans"]:
				shallow = minf(shallow, Basins.SEA_LEVEL + 1.0 + low_tide - p.y)
			if d.has("wall"):
				walls += 1
				var on := p - PlantPlacement.WALL_OUT[int(d["wall"])] * 0.5
				loose += int(w.gen_height(floori(on.x), floori(on.z)) < floori(p.y))
	t.check(int(grows.get("anemones", 0)) > 10 and int(grows.get("sea_sponges", 0)) > 5 and int(grows.get("sea_fans", 0)) > 5,
		"anemones, sponges and sea fans cover it (%s)" % grows)
	t.check(walls > 10 and loose == 0, "on the boulders' sides as well as their tops (%d, %d with no rock behind)" % [walls, loose])
	t.check(low_tide < -1.5 and shallow >= 0.95, "and at the lowest tide none of it stands out of the water (%.1f m over the highest foot, a sea fan is 0.7 m)" % shallow)
	var up := PlantPlacement.wall_basis({"wall": 1}) * Vector3.UP
	t.check(up.is_equal_approx(Vector3.LEFT) and PlantPlacement.wall_basis({}) == Basis.IDENTITY, "a stand on a side grows straight out from it")
	t.check(kelp <= 2, "and kelp leaves it to them (%d)" % kelp)
	t.check(SeaPlaces.name_at(w, reef.x, reef.y) == "boulders", "the reef is known as one")
	var hour := a.clock.hours
	a.clock.hours = floorf(hour / 24.0) * 24.0 + 23.0   # they forage by night
	var got := _gather(t, a, Vector3(reef.x, Basins.SEA_LEVEL, reef.y), ["lobster", "conger_eel"], 80)
	a.clock.hours = hour
	t.check((got.get("lobster", []) as Array).size() >= 2 and (got.get("conger_eel", []) as Array).size() >= 2,
		"lobsters and congers gather on it (%d, %d)" % [(got.get("lobster", []) as Array).size(), (got.get("conger_eel", []) as Array).size()])
	var off := 0
	for sp in got:
		for e in got[sp]:
			off += int(sp in ["lobster", "conger_eel"] and SeaPlaces.name_at(w, (e["pos"] as Vector3).x, (e["pos"] as Vector3).z) != "boulders")
	t.check(off == 0, "every one of them on the reef itself (%d off it)" % off)
	_clear(a)


static func _bank(t, a: GameAuthority, w: VoxelWorld, bank: Vector4) -> void:
	var top := w.water_surface(floori(bank.x), floori(bank.y)) - w.gen_height(floori(bank.x), floori(bank.y))
	var shoulder := []
	for k in 12:
		var p := Vector2(bank.x, bank.y) + Vector2.from_angle(k * TAU / 12.0) * bank.z * 0.5
		shoulder.append(w.water_surface(floori(p.x), floori(p.y)) - w.gen_height(floori(p.x), floori(p.y)))
	shoulder.sort()
	t.check(top >= 7 and top <= 12, "a bank's knoll rises to a dive's depth (%d m)" % top)
	t.check(shoulder[6] >= 20 and shoulder[6] <= 26, "its shoulder is a cod's depth (%s)" % [shoulder])
	t.check(SeaPlaces.name_at(w, bank.x, bank.y) == "bank" and SeaPlaces.name_at(w, bank.x + bank.z + 5.0, bank.y) != "bank", "the bank is known as one, and ends")
	var at := Vector3(bank.x, Basins.SEA_LEVEL + 1.0, bank.y)
	var got := _gather(t, a, at, ["cod", "herring", "harbour_porpoise"])
	var counts := {}
	for sp in got:
		counts[sp] = (got[sp] as Array).size()
	t.check(int(counts.get("cod", 0)) > int(Animals.spec("cod")["max_near"]) and int(counts.get("herring", 0)) > int(Animals.spec("herring")["max_near"])
		and int(counts.get("harbour_porpoise", 0)) >= 2 and int(counts.get("grey_seal", 0)) in [1, 2, 3], "fish, porpoises and seals crowd over it (%s)" % counts)
	if got.has("grey_seal"):
		var e: Dictionary = got["grey_seal"][0]
		var from: Vector3 = e["pos"]
		var most := 0.0
		for i in 600:
			a.clock.hours += 0.1 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
			Animals.step(a, e, 0.1)
			most = maxf(most, from.distance_to(e["pos"]))
		var now: Vector3 = e["pos"]
		t.check(str(e["haul"]) == "sea" and most > 4.0 and SeaPlaces.bank_at(w, now.x, now.z).z > 0.0 and absf(now.y - Basins.SEA_LEVEL - 1.0) < 1.2,
			"a seal swims about over the bank, its head up, and never makes for land (%.0f m)" % most)
	_clear(a)
	# A hand line bites best here.
	var wh := FishHabits.water_here(a, bank.x + bank.z * 0.5, bank.y)
	var spot := Vector3(bank.x + bank.z * 0.5, wh.y + wh.x, bank.y)
	var odds := HandLines.odds_at(a, "bone_hook_line", spot, 23.0, wh.y, 23.0)
	t.check(is_equal_approx(float(odds.get("cod", 0.0)), float(Traps.kind_cfg("bone_hook_line")["catch"]["cod"]) * SeaPlaceLife.crowd("cod", "bank") * WildStocks.level_for(a, "cod", spot)),
		"cod take a hand line there as much oftener (%s)" % odds)
	# The birds and the shoal: a view, out of sight from far off.
	t.check(BankLife.in_sight(w.world_seed, at) == bank and BankLife.in_sight(w.world_seed, at + Vector3(5000, 0, 0)) != bank, "the gannets show from the bank, not from 5 km off")
	var focus := Node3D.new()
	t.root.add_child(focus)
	WorldOrigin.place(focus, at)
	var v := BankLife.new()
	v.setup(a, focus, null)
	t.root.add_child(v)
	var hour := a.clock.hours
	a.clock.hours = floorf(hour / 24.0) * 24.0 + 12.0
	var low := INF
	var dived := false
	var worst := 0
	for i in 900:
		var t0 := Time.get_ticks_usec()
		v._process(1.0 / 20.0)
		if i > 0:
			worst += Time.get_ticks_usec() - t0
		dived = dived or v._diving.multimesh.visible_instance_count > 0
		for b in v._birds:
			if float(b["dive"]) < 0.0:
				low = minf(low, v._circle_at(b).y - v._surface_y())
	t.check(v._birds.size() == int(BankLife.cfg("gannets")["count"]) and v._rings.size() == BankLife.SHOAL_RINGS and v._gliding.multimesh.visible_instance_count > 4,
		"gannets circle over a shoal")
	t.check(dived and low > 8.0, "and dive on it, one after another")
	t.check(worst / 899 < 400, "the birds cost little a frame (%d us)" % (worst / 899))
	a.clock.hours = floorf(hour / 24.0) * 24.0 + 23.5
	v._process(0.05)
	t.check(not v._gliding.visible, "by night they are gone to roost")
	WorldOrigin.place(focus, at + Vector3(5000, 0, 0))
	v._process(2.0)
	t.check(v._birds.is_empty(), "sailing away leaves nothing behind")
	a.clock.hours = hour
	v.free()
	focus.free()
