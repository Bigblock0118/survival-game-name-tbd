extends RefCounted
## Smoke checks for the island seabirds (Kyle, questions 3510, 2026-12-23):
## the common eider, the herring gull and the puffin live only on islands
## out at sea, lay eggs only in their nesting season (an eider leaving down
## beside each egg), and the puffin is away from the islands out of it. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test. Makes its own world at the island nearest the
## start.

const BIRDS := ["eider", "gull", "puffin"]


static func run(t) -> void:
	print("-- seabirds: eider, gull and puffin on the islands")
	var sp: Dictionary = Animals.cfg("species")
	var ok := true
	for s in BIRDS:
		var d: Dictionary = sp.get(s, {})
		ok = ok and str(d.get("habitat", "")) == "island" and (d.get("lays", {}) as Dictionary).has("months") and AnimalModels.SPECIES.has(s)
	t.check(ok, "the eider, gull and puffin are island birds with a nesting season and a model of their own")
	t.check((Animals.cfg("stocks")["groups"]["seabirds"]["species"] as Array).size() == 3, "seabirds have a game stock of their own")
	t.check(Animals.in_months([1, 3], 2) and not Animals.in_months([1, 3], 6) and Animals.in_months([10, 1], 0)
		and not Animals.in_months([10, 1], 5) and Animals.in_months(null, 7), "months run over the year's end and none means all year")
	# The island nearest the start, and a world made round it.
	var seed: int = t.world.world_seed
	var isle := Vector4.ZERO
	var bd := INF
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			for c in Basins.islands_of(Vector2i(bx, bz), seed):
				if c.z > 60.0 and Vector2(c.x, c.y).length() < bd:
					bd = Vector2(c.x, c.y).length()
					isle = c
	t.check(bd < INF, "the test seed has an island for the seabirds")
	if bd == INF:
		return
	var mid := Vector3(isle.x, 0.0, isle.y)
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [mid])
	w.ensure_regions_near([mid], isle.z * 1.4 + 60.0)
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	var was_h: float = a.clock.hours
	a.world = w
	# Where they live: on the island, never out at sea or on the mainland.
	var on := 0
	for i in 12:
		var ang := i * 0.52
		var p = Animals.habitat_spot(a, "gull", isle.x + cos(ang) * isle.z * 0.4, isle.y + sin(ang) * isle.z * 0.4)
		if p != null:
			on += 1
	var off_sea = Animals.habitat_spot(a, "gull", isle.x + isle.z * 1.4 + 40.0, isle.y)
	var shore := Sea.nearest_shore(w, Vector2(isle.x, isle.y))
	var off_main = Animals.habitat_spot(a, "eider", shore.x, shore.y) if shore.x != INF else null
	t.check(on >= 6 and off_sea == null and off_main == null,
		"seabirds find room on the island (%d of 12 spots), none out at sea or on the mainland shore" % on)
	# Deer and boar only on the larger islands (Kyle, 2026-12-23).
	var big_r := float(Animals.cfg("spawn")["big_island_r"])
	var deer := 0
	for i in 12:
		var ang := i * 0.52
		if Animals.habitat_spot(a, "red_deer", isle.x + cos(ang) * isle.z * 0.4, isle.y + sin(ang) * isle.z * 0.4) != null:
			deer += 1
	t.check((deer == 0) == (isle.z < big_r) or (isle.z >= big_r and deer >= 0),
		"deer keep to the larger islands (this one %.0f m round, %d spots)" % [isle.z, deer])
	var mainlanders := 0
	for msp in ["goat", "sheep", "beaver"]:
		for i in 12:
			var ang := i * 0.52
			if Animals.habitat_spot(a, msp, isle.x + cos(ang) * isle.z * 0.4, isle.y + sin(ang) * isle.z * 0.4) != null:
				mainlanders += 1
	t.check(mainlanders == 0, "goats, sheep and beavers never spawn on an island (%d spots)" % mainlanders)
	t.check(Basins.island_at(Basins.seas_for(Rect2(isle.x, isle.y, 0.0, 0.0), seed), isle.x, isle.y).z == isle.z,
		"the island under a place is known")
	# Nesting: eggs and the eider's down only in season.
	var nest := Vector3(isle.x, w.ground_height_at(isle.x, isle.y, float(w.size_blocks.y) - 1.0), isle.y)
	var lays: Dictionary = sp["eider"]["lays"]
	var spring := _hour_in_month(int((lays["months"] as Array)[0]))
	var autumn := _hour_in_month(7)
	a.clock.hours = autumn
	var e := Animals.make("eider", nest)
	e["lay_h"] = autumn - 1.0
	var out_of_season := Animals.lay(a, e, lays)
	a.clock.hours = spring
	e["lay_h"] = spring - 1.0
	var in_season := Animals.lay(a, e, lays)
	var down := 0
	for it in a.entities.near(nest, 1.0, "item"):
		if str(it.get("item", "")) == "down":
			down += 1
	t.check(out_of_season < 0 and in_season >= 0 and down >= 1,
		"an eider lays only in its nesting season, and leaves down beside the egg (%d)" % down)
	var egg := ""
	for it in a.entities.near(nest, 1.0, "item"):
		if str(it.get("item", "")).ends_with("_egg"):
			egg = str(it["item"])
	t.check(egg == "eider_egg", "an eider lays an eider egg of its own (%s)" % egg)
	for it in a.entities.near(nest, 1.0, "item"):
		a.entities.remove(int(it["id"]))
	# Their nests (Kyle, 2026-12-24: the nest and egg art of pull request 679):
	# on the island's dry land, holding their own eggs.
	var nests := {}
	var wet := 0
	for ge in w.generated_entities:
		var gd: Dictionary = ge
		var nsp := str(gd.get("species", ""))
		if nsp in ["eider_nest", "gull_nest", "puffin_nest"]:
			var np: Vector3 = gd["pos"]
			var cx := floorf(np.x) + 0.5
			var cz := floorf(np.z) + 0.5
			if nsp == "gull_nest" and TidePools.ledge(cx, cz, seed, Basins.sea_dist_at(cx, cz, seed), TidePools.cliff_h(cx, cz, seed)):
				continue   # a sea cliff's nest ledge (bird cliffs, question 4956)
			nests[nsp] = int(nests.get(nsp, 0)) + 1
			if w.water_surface(floori(np.x), floori(np.z)) >= 0 or Basins.sea_dist_at(np.x, np.z, seed) <= 0.0 \
				or Basins.sea_dist_at(np.x, np.z, seed, false) >= 0.0:
				wet += 1
	t.check(nests.size() >= 2 and wet == 0, "seabird nests lie on the islands' dry land or a cliff ledge, never the open mainland or the water (%s, %d wrong)" % [nests, wet])
	t.check(str((GameData.plant("eider_nest")["gives"] as Array)[0]["item"]) == "eider_egg" and GameData.item("puffin_egg").has("cooks_into"),
		"a seabird nest holds its own eggs, which cook like any egg")
	_nest_season(t, a)
	t.check(Animals.in_months(sp["puffin"].get("months"), int((lays["months"] as Array)[0])) and not Animals.in_months(sp["puffin"].get("months"), 8),
		"puffins come to the islands in spring and are away by autumn")
	a.clock.hours = was_h
	a.world = was
	# Old camps: most bigger islands keep one, whole (Kyle, question 3510).
	var c := Camps.cfg()
	var with_camp := 0
	var big := 0
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			for i2 in Basins.islands_of(Vector2i(bx, bz), seed):
				if i2.z >= float(c["island_min_r"]):
					big += 1
	var here := 0
	for s in Camps.sites_of(w):
		if bool((s as Dictionary).get("island", false)):
			var p: Vector3 = s["pos"]
			if Basins.sea_dist_at(p.x, p.z, seed) > 0.0 and Basins.sea_dist_at(p.x, p.z, seed, false) < 0.0 and (s["parts"] as Array).size() == 4:
				here += 1
	with_camp = here
	t.check(big > 0 and (isle.z < float(c["island_min_r"]) or with_camp <= 1),
		"an island keeps at most one old camp, whole, on its dry land (%d here)" % with_camp)
	t.check(float(c["island_chance"]) > 0.5 and float(Animals.cfg("spawn")["island_mult"]) > 1.0,
		"most bigger islands keep an old camp, and their game is more plentiful")
	# A shoal's islets, a wade from the beach, are no seabird islands, and
	# keep no deer or boar either (Kyle).
	var islet := Vector4.ZERO
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			for c2 in Basins.shoals_of(Vector2i(bx, bz), a.world.world_seed):
				if c2.w > 0.0 and islet.z == 0.0:
					islet = c2
	t.check(islet.z > 0.0 and not Animals.on_island(a, islet.x, islet.y) and Animals.on_any_island(a, islet.x, islet.y),
		"a shoal's small islet keeps no seabirds, nor deer or boar")
	# Seabirds nest on skerries and sea stacks too (Kyle, 2026-12-23); deer don't.
	var rock := Vector4.ZERO
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			for c3 in Basins.skerries_of(Vector2i(bx, bz), a.world.world_seed):
				if c3.w >= Basins.SKERRY_W and rock.z == 0.0:
					rock = c3
	t.check(rock.z > 0.0 and Animals.on_island(a, rock.x, rock.y) and Basins.island_at(Basins.seas_for(Rect2(rock.x, rock.y, 0.0, 0.0), a.world.world_seed), rock.x, rock.y).z < float(Animals.cfg("spawn")["big_island_r"]),
		"seabirds may nest on skerries and sea stacks, and deer and boar keep off them")
	w.free()
	_camps_on_islands(t, seed)


## Over many islands of the test seed, about island_chance of the bigger
## ones keep an old camp (worked out from the generator, no world built).
static func _camps_on_islands(t, seed: int) -> void:
	var found := 0
	var tried := 0
	for bz in range(-6, 7):
		for bx in range(-6, 7):
			for i2 in Basins.islands_of(Vector2i(bx, bz), seed):
				if i2.z < float(Camps.cfg()["island_min_r"]) or tried >= 4:
					continue
				tried += 1
				var w := VoxelWorld.new()
				w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
				w.generate(seed, true, [Vector3(i2.x, 0, i2.y)])
				w.ensure_regions_near([Vector3(i2.x, 0, i2.y)], 40.0)
				for s in Camps.sites_of(w):
					if bool((s as Dictionary).get("island", false)) and Vector2(s["pos"].x, s["pos"].z).distance_to(Vector2(i2.x, i2.y)) < i2.z * 1.4:
						found += 1
						break
				w.free()
	t.check(tried > 0 and found >= 1, "old camps stand on the test seed's bigger islands (%d of %d)" % [found, tried])


## A game hour in month m (0 early spring to 11 late winter) of the first year.
static func _hour_in_month(m: int) -> float:
	for d in 400:
		var h := float(d) * 24.0 + 12.0
		if Calendar.month(h) == m:
			return h + Calendar.month_days() * 6.0
	return 0.0


## Seabird nests hold eggs only in the nesting months and stand empty the rest
## of the year (Kyle, question 3813, 2026-12-24).
static func _nest_season(t, a: GameAuthority) -> void:
	var was_fixed := Climate.is_fixed()
	var was_h := a.clock.hours
	Climate.set_fixed(false)
	t._clear_inv()
	var id := a.entities.add(Gathering.make_plant("gull_nest", Vector3(0.5, 30.0, 0.5)))
	var e: Dictionary = a.entities.get_entity(id)
	a.clock.hours = _month_h(8)
	var r := Gathering.gather_plant(a, 1, id, e)
	t.check(PlantGrowth.stage(e, a.clock.hours) == "empty" and not r.get("ok", false) and t._have("gull_egg") == 0
		and str(r.get("reason", "")).contains("lay in"), "a gull nest stands empty in late autumn and says when the birds lay (%s)" % str(r.get("reason", "")))
	a.clock.hours = _month_h(2)
	r = Gathering.gather_plant(a, 1, id, e)
	t.check(r.get("ok", false) and t._have("gull_egg") == 3 and PlantGrowth.stage(e, a.clock.hours) == "empty",
		"in late spring it gives its 3 eggs and then shows the empty nest (%s)" % str(r))
	t.check(not BlockTextures.model("plant.gull_nest_empty").is_empty() and not BlockTextures.model("plant.gull_nest_eggs").is_empty(),
		"the nest has a look with eggs and an empty one")
	a.entities.remove(id)
	t._clear_inv()
	a.clock.hours = was_h
	Climate.set_fixed(was_fixed)


static func _month_h(m: int) -> float:
	var day := (float(m) + 0.5) * Calendar.month_days()
	return (day - float(Calendar.cfg()["start_day"]) + Calendar.year_days() * 3.0) * 24.0
