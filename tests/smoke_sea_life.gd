extends RefCounted
## Smoke checks for the sea life (asked for by Kyle, 2026-12-23): cod,
## herring in schools and flounder at sea and only there, crabs and the
## lobster on the sea bed and in basket traps set in the sea, and the sea
## plants (kelp, dulse, sea lettuce, eelgrass, bladderwrack) and shore crabs
## growing on the right ground under the sea. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.
## Makes its own world at the shore of the sea nearest the start.

const SEA_FISH := ["cod", "herring", "flounder", "edible_crab", "lobster"]
const SEA_PLANTS := ["beach_shells", "bladderwrack", "cockle_bed", "dulse", "eelgrass", "kelp", "oyster_bed", "periwinkles", "razor_bed", "scallops",
	"sea_lettuce", "sea_mussel_bed", "shore_crabs", "soft_clams", "starfish", "whelks"]


static func run(t) -> void:
	print("-- sea life: sea fish, schools, crabs and lobster, seaweed, starfish and clams")
	_data(t)
	_shellfish(t)
	var seed: int = t.world.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	# The mainland's shore, not an island's (islands, pull request 627): the
	# first land out from the sea's middle can be an island, with open sea
	# again behind it.
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(shore.x, shore.y, seed, false) >= 0.0:
			break
	# Along a sandy stretch: a rocky one is a shelf or a cliff (TidePools),
	# with flats and depths of its own.
	var toward0 := toward
	for turn in range(1, 40):
		if TidePools.rocky(shore.x, shore.y, seed) <= TidePools.ROCKY_FROM - 0.03:
			break
		toward = toward0.rotated(0.03 * (turn / 2 + 1) * (1.0 if turn % 2 == 0 else -1.0))
		for i in 400:
			shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
			if mainland_dist(shore.x, shore.y, seed) >= 0.0:
				break
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 200.0)
	_plants(t, w)
	_animals(t, w, shore, toward)
	_low_tide(t, w, shore, toward)
	_habits(t, w, shore, toward)
	_biomes(t, w, shore)
	_farms(t, w, shore, toward)
	w.free()


## Starfish, cockles, razor clams and the shells on the beach (Kyle,
## 2026-12-24): cockles picked by hand, razor clams dug, a razor shell that
## carves, a starfish that feeds a plot.
static func _shellfish(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	var spot := Vector3(0.5, 30.0, 0.5)
	var cid := a.entities.add(Gathering.make_plant("cockle_bed", spot))
	var r := Gathering.gather_plant(a, 1, cid, a.entities.get_entity(cid))
	t.check(r.get("ok", false) and t._have("cockles_raw") == 4 and t._have("cockle_shell") == 1,
		"a cockle bed gives 4 cockles and a shell by hand (%s)" % str(r))
	a.entities.remove(cid)
	var rid := a.entities.add(Gathering.make_plant("razor_bed", spot))
	var re: Dictionary = a.entities.get_entity(rid)
	r = Gathering.gather_plant(a, 1, rid, re)
	t.check(not r.get("ok", false) and t._have("razor_clams_raw") == 0 and str(r.get("reason", "")).contains("sand"),
		"razor clams can't be picked by hand: the refusal says to dig (%s)" % str(r.get("reason", "")))
	t.check(Gathering.plant_dug(re) and Gathering.can_dig_plant("digging_stick_improvised", re) and not Gathering.can_dig_plant("razor_shell", re),
		"a digging stick digs a razor clam bed, a shell doesn't")
	t.check(Gathering.dig_hint(re).begins_with("They draw down"), "the dig hint is the clams' own (%s)" % Gathering.dig_hint(re))
	a.entities.remove(rid)
	t.check(ToolDefs.tool_data("razor_shell").has("carve") and ToolDefs.form_of("razor_shell") == "flake"
		and float(ToolDefs.tool_data("razor_shell")["carve"]["speed"]) < float(ToolDefs.tool_data("chert_flake")["carve"]["speed"]),
		"a razor shell carves, slower than a stone flake")
	t.check(int(GameData.item("razor_shell")["durability"]) < int(GameData.item("chert_flake")["durability"]), "a razor shell wears out sooner than a flake")
	t.check(not ToolDefs.tool_data("cockle_shell").has("carve") and ToolDefs.tool_data("cockle_shell").has("ash"), "a cockle shell scoops ash but doesn't carve")
	t.check(Farming.is_fertilizer("starfish") and not GameData.item("starfish").has("food"), "a starfish feeds a plot and isn't food")
	for it in ["cockles_raw", "razor_clams_raw"]:
		t.check(GameData.item(it).has("raw_risk") and GameData.item(it).has("cooks_into") and GameData.item(it).has("boils_into"),
			"%s can make you ill raw, and roasts and boils" % it)
	for it in ["cockle_shell", "razor_shell"]:
		t.check(str(GameData.item(it).get("crushes_into", {}).get("item", "")) == "shell_grit", "%s crushes into shell grit" % it)
	t._clear_inv()


static func _data(t) -> void:
	var sp: Dictionary = Animals.cfg("species")
	var ok := true
	for s in SEA_FISH:
		var d: Dictionary = sp.get(s, {})
		if d.is_empty() or str(d.get("waters", "")) != "sea" or str(d.get("habitat", "")) != "water":
			ok = false
	t.check(ok, "the cod, herring, flounder, edible crab and lobster are sea animals")
	t.check(str(sp["eel"].get("waters", "")) == "both" and str(sp["trout"].get("waters", "fresh")) == "fresh",
		"the eel lives in both waters, the trout only in fresh water")
	var fish: Array = Animals.cfg("stocks")["groups"]["fish"]["species"]
	var in_stock := true
	for s in SEA_FISH:
		in_stock = in_stock and fish.has(s)
	t.check(in_stock, "sea fish and shellfish are thinned and grow back with the fish stock")
	t.check(AnimalGroups.herd_num("herring", "herd_m", 7.0) < 3.0 and AnimalGroups.herd_num("red_deer", "herd_m", 7.0) >= 7.0
		and int(AnimalGroups.group_range("herring")[0]) >= 10, "herring come in tight schools of ten or more; deer keep their looser herds")
	var traps: Dictionary = Animals.cfg("traps")
	t.check(traps["fish_trap"]["catch"].has("lobster") and traps["fish_trap"]["catch"].has("edible_crab")
		and traps["fishing_net"]["catch"].has("herring") and traps["bone_hook_line"]["catch"].has("cod"),
		"a basket trap catches crabs and lobster, a net herring, a hook and line cod")
	for it in ["crab_raw", "lobster_raw"]:
		t.check(GameData.item(it).has("raw_risk") and GameData.item(it).has("cooks_into"), "%s makes you ill raw and roasts" % it)
	t.check(GameData.item("dulse").has("dries_into") and GameData.item("kelp").has("dries_into") and GameData.item("sea_lettuce").has("food"),
		"dulse and kelp dry on the rack; sea lettuce is eaten as it is")
	t.check(Farming.is_fertilizer("kelp") and Farming.is_fertilizer("bladderwrack") and not GameData.item("bladderwrack").has("food"),
		"kelp and bladderwrack feed a tilled plot; bladderwrack is no food")
	t.check(GameData.recipe("eelgrass_bedding").get("output", "") == "straw_bedding" and GameData.recipe("thatch_bundle_eelgrass").get("output", "") == "thatch_bundle"
		and not GameData.item("eelgrass").has("food"), "eelgrass is no food but makes bedding and thatch")
	var models := true
	for s in SEA_FISH:
		models = models and AnimalModels.SPECIES.has(s)
	t.check(models, "each sea animal has its own model")


static func _plants(t, w: VoxelWorld) -> void:
	var seed := w.world_seed
	var counts := {}
	var wrong := []
	for e in w.generated_entities:
		var d: Dictionary = e
		if str(d.get("type", "")) != "plant" or not SEA_PLANTS.has(str(d.get("species", ""))):
			continue
		var sp: String = d["species"]
		counts[sp] = int(counts.get(sp, 0)) + 1
		var p: Vector3 = d["pos"]
		var x := floori(p.x)
		var z := floori(p.z)
		var out_m := -Basins.sea_dist_at(p.x, p.z, seed)
		var under := w.water_surface(x, z) >= floori(p.y)
		var bed := w.gen.gen_ground(x, w.gen_height(x, z), z)
		var where := str(GameData.plant(sp)["where"])
		var pool := out_m < 0.0 and TidePools.pool_depth(x, z, seed, -out_m) > 0.0   # in a tide pool on a rock shelf (question 4957)
		if SeaPlaces.in_lagoon(w, p.x, p.z):
			continue   # a lagoon's own beds: tests/smoke_sea_places.gd
		var good := under and (out_m >= 0.0 or pool)
		if where == "sea_beach" and not pool:
			good = not under and out_m < 0.0 and out_m > -8.5 and bed == VoxelDefs.SAND   # dry sand on the tide line
		if where == "sea_flats" and not pool and (bed != VoxelDefs.SAND or w.water_surface(x, z) - floori(p.y) > 1):
			good = false   # sand no deeper than the tide bares
		if where == "sea_sand" and bed != VoxelDefs.SAND and not pool:
			good = false
		if where == "sea_gravel" and bed != VoxelDefs.GRAVEL:
			good = false
		if where == "sea_edge" and out_m > 5.5:
			good = false
		# Sea biomes (Kyle, 2026-12-24): kelp forests on bare rock reefs,
		# seagrass meadows on sand in their patches, mussels on rock or gravel.
		var rock := VoxelDefs.harvest_class(bed) == VoxelDefs.CLASS_STONE and bed != VoxelDefs.GRAVEL
		if where == "sea_reef" and (not rock or out_m < 11.5):
			good = false
		if where == "sea_meadow" and (bed != VoxelDefs.SAND or not SeaBiomes.in_meadow(x + 0.5, z + 0.5, out_m, seed)):
			good = false
		if (where == "sea_rocks" or where == "sea_oyster") and not rock and bed != VoxelDefs.GRAVEL:
			good = false
		if not good and wrong.size() < 4:
			wrong.append("%s at %s (%.0f m out)" % [sp, p, out_m])
	for sp in SEA_PLANTS:
		t.check(int(counts.get(sp, 0)) > 0, "%s grows along the coast (%d stands)" % [sp, int(counts.get(sp, 0))])
	t.check(wrong.is_empty(), "every sea plant and shore patch stands on its own ground (%s)" % [wrong])


static func _animals(t, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	a.world = w
	# A column out at sea, 3 m deep or more, and a dry one inland.
	var sea_at := Vector2.INF
	for i in range(4, 60):
		var p := shore - toward * (i * 2.0)
		var x := floori(p.x)
		var z := floori(p.y)
		if Sea.at(w, x, z) and w.water_surface(x, z) - w.gen_height(x, z) >= 3:
			sea_at = Vector2(x + 0.5, z + 0.5)
			break
	var land := shore + toward * 60.0
	t.check(sea_at != Vector2.INF, "found sea 3 m deep near the shore")
	if sea_at != Vector2.INF:
		t.check(Animals.in_waters(a, "cod", sea_at.x, sea_at.y) and not Animals.in_waters(a, "trout", sea_at.x, sea_at.y)
			and Animals.in_waters(a, "eel", sea_at.x, sea_at.y), "cod and eels live out at sea, trout don't")
		t.check(not Animals.in_waters(a, "cod", land.x, land.y) and Animals.in_waters(a, "trout", land.x, land.y),
			"inland water is the trout's, not the cod's")
		t.check(Animals.habitat_spot(a, "trout", sea_at.x, sea_at.y) == null, "no trout spawns in the sea")
		var fl = Animals.habitat_spot(a, "flounder", sea_at.x, sea_at.y)
		var bed := w.ground_height_at(sea_at.x, sea_at.y, float(w.size_blocks.y) - 1.0)
		t.check(fl != null and absf((fl as Vector3).y - bed) < 0.2, "a flounder rests on the sea bed, a hand above it")
		var co = Animals.habitat_spot(a, "herring", sea_at.x, sea_at.y)
		t.check(co == null or (co as Vector3).y > bed + 0.2, "a herring swims in mid-water")
		var pos := Vector3(sea_at.x, bed + 0.5, sea_at.y)
		t.check(Traps.lives_here(a, "lobster", pos) and not Traps.lives_here(a, "trout", pos)
			and not Traps.lives_here(a, "lobster", Vector3(land.x, 20.0, land.y)), "a trap at sea catches lobster, not trout; one inland no lobster")
		if fl != null:
			# Walking along the bed it follows the bed.
			var e := Animals.make("flounder", fl)
			var nxt = Animals._step_spot(a, e, fl, Vector3(0.5, 0, 0))
			t.check(nxt == null or absf((nxt as Vector3).y - w.ground_height_at((nxt as Vector3).x, (nxt as Vector3).z, (nxt as Vector3).y + 1.0) - 0.04) < 0.1,
				"a bottom fish's step keeps it on the bed")
	a.world = was


## Where each fish lives, like its real-life counterpart (Kyle, 2026-12-24:
## "move the cod deeper", "the fish is swimming where there is barely any
## water"): its depth with the tide, its bed and its height in the water.
static func _habits(t, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	a.world = w
	w.tide_m = 0.0
	var wrong := []
	var found := {}
	# Out to 800 m: the deep sea's cod water starts 220 m or more from any
	# land. Islands can stand across the first line out (the test coast faces
	# one about 700 m off since the island sizes of pull request 732, and the
	# strait to it stays shelf deep), so lines fanning out from it are tried
	# until both fish are found.
	for turn in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]:
		if int(found.get("cod", 0)) > 0 and int(found.get("herring", 0)) > 0:
			break
		var dir := toward.rotated(turn)
		for i in range(2, 400):
			var p := shore - dir * (i * 2.0)
			for sp in ["cod", "herring", "flounder", "edible_crab", "lobster"]:
				var s = Animals.habitat_spot(a, sp, p.x, p.y)
				if s == null:
					continue
				found[sp] = int(found.get(sp, 0)) + 1
				var wh := FishHabits.water_here(a, p.x, p.y)
				var r := FishHabits.depth_range(sp)
				if wh.x < r.x or wh.x > r.y:
					wrong.append("%s in %.1f m" % [sp, wh.x])
				if Animals.spec(sp).has("beds") and not (Animals.spec(sp)["beds"] as Array).has(FishHabits.bed_kind(a, p.x, p.y, wh.y)):
					wrong.append("%s on %s" % [sp, FishHabits.bed_kind(a, p.x, p.y, wh.y)])
	t.check(int(found.get("cod", 0)) > 0 and int(found.get("herring", 0)) > 0, "cod and herring find water deep enough off this coast (%s)" % [found])
	t.check(wrong.is_empty(), "every sea animal spawns only in its own depth and on its own bed (%s)" % [wrong.slice(0, 4)])
	t.check(FishHabits.depth_range("cod").x >= 5.0 and FishHabits.depth_range("herring").x >= 3.0, "adult cod keep to deep water, herring to open water")
	var cod_lo := FishHabits.depth_range("cod").x
	t.check(cod_lo == (20.0 if FishHabits.sea_deepest_m() >= 30.0 else 5.0),
		"adult cod keep to 20 m where the sea is deep enough, 5 m in a shallower sea (%.0f m, sea to %.0f m)" % [cod_lo, FishHabits.sea_deepest_m()])
	t.check(FishHabits.swim_share("herring", 1.0) > FishHabits.swim_share("herring", 12.0) and FishHabits.swim_share("cod", 12.0) < 0.3,
		"herring come up at night, cod keep near the bed")
	t.check(not Animals.active("lobster", 12.0) and Animals.active("lobster", 23.0) and not Animals.active("edible_crab", 12.0),
		"crabs and lobsters forage at night")
	# A cod won't swim from deep water into the shallows, but may swim out of them.
	var deep := Vector3.INF
	var shallow := Vector3.INF
	for i in range(2, 200):
		var p := shore - toward * (i * 2.0)
		if not Sea.at(w, floori(p.x), floori(p.y)):
			continue
		var d := FishHabits.water_here(a, p.x, p.y).x
		if shallow == Vector3.INF and d >= 1.0 and d < 2.5:
			shallow = Vector3(p.x, FishHabits.water_here(a, p.x, p.y).y + 0.4, p.y)
		if deep == Vector3.INF and d >= 6.0:
			deep = Vector3(p.x, FishHabits.water_here(a, p.x, p.y).y + 1.0, p.y)
	if deep != Vector3.INF and shallow != Vector3.INF:
		t.check(not FishHabits.step_ok(a, "cod", deep, shallow) and FishHabits.step_ok(a, "cod", shallow, deep),
			"a cod won't swim into the shallows, but may swim out of them")
		t.check(FishHabits.step_ok(a, "trout", deep, shallow), "a fish with no depth of its own swims where it did before")
		# The tide falls under a herring in water just deep enough: it goes out.
		var her := Animals.make("herring", shallow)
		w.tide_m = -1.0
		var moved := TideStrand.step(a, her, 0.1)
		var now := FishHabits.water_here(a, (her["pos"] as Vector3).x, (her["pos"] as Vector3).z).x
		var deeper := now > FishHabits.water_here(a, shallow.x, shallow.z).x
		t.check(moved and not TideStrand.stranded(a, her["pos"]) and (deeper or now >= FishHabits.depth_range("herring").x),
			"a herring the tide leaves in the shallows goes out to deeper water (%.1f m)" % now)
		t.check(FishHabits.too_shallow(a, "herring", shallow) and not FishHabits.too_shallow(a, "crab_no_such", shallow), "water the tide makes too shallow is seen as such")
		w.tide_m = 0.0
	else:
		t.check(false, "found deep and shallow sea off the coast (%s, %s)" % [deep, shallow])
	a.world = was


## The sea at low water (Kyle, 2026-12-23): the top metre the tide has left
## is no water to aim at or live in, crabs walk back to the water, fish go
## with it, and seaweed lies over on the bed.
static func _low_tide(t, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	a.world = w
	var flat := Vector3.INF   # sea a metre deep or less, a few metres out
	for i in range(2, 80):
		var p := shore - toward * (i * 1.0)
		if Basins.sea_dist_at(p.x + 0.5, p.y + 0.5, w.world_seed) > -2.0:
			continue
		var bed := w.ground_height_at(p.x, p.y, float(w.size_blocks.y) - 1.0)
		var d := Sea.depth_over(w, Vector3(p.x, bed, p.y))
		if d.x > 0.2 and d.x <= 1.0:
			flat = Vector3(p.x, bed, p.y)
			break
	t.check(flat != Vector3.INF, "found sea flats a metre deep or less")
	if flat == Vector3.INF:
		a.world = was
		return
	var mc := Vector3i(floori(flat.x * 2.0), floori(flat.y * 2.0 + 0.1), floori(flat.z * 2.0))
	w.tide_m = 0.0
	var high_ok := Sea.water_left(w, mc.x, mc.y, mc.z)
	var hit_hi := VoxelRaycast.cast(w, flat + Vector3(0, 3.0, 0), Vector3.DOWN, 6.0, true, true)
	w.tide_m = -1.0
	var low_ok := Sea.water_left(w, mc.x, mc.y, mc.z)
	var hit_lo := VoxelRaycast.cast(w, flat + Vector3(0, 3.0, 0), Vector3.DOWN, 6.0, true, true)
	t.check(high_ok and not low_ok, "at low water the flats' sea cells are left dry, at high water they are sea")
	t.check(hit_hi.get("material", -1) == VoxelDefs.WATER and hit_lo.get("hit", false) and hit_lo["material"] != VoxelDefs.WATER,
		"aiming down at the flats finds the sea at high water and the bed at low water")
	t.check(not Animals._water_at(a, flat + Vector3(0, 0.05, 0)) and Animals.habitat_spot(a, "edible_crab", flat.x, flat.z) == null,
		"no crab lives on the dry flats at low water")
	# Land animals keep off the flats the tide leaves, so the tide can't catch
	# them there under the water (Kyle, 2026-12-23: "runing under water").
	t.check(Animals.land_spot(a, flat.x, flat.z, flat.y) == null and Animals.habitat_spot(a, "hare", flat.x, flat.z) == null,
		"no land animal walks or spawns on the flats at low water")
	# Nor do they spawn on the beach (Kyle: "normal animals are spawning on the beaches").
	# Along the shore either way too: the sandy stretch found above can meet
	# the sea at a spot with no dry beach (TidePools' rocky shores beside it).
	var sand := Vector2.INF
	var side := Vector2(-toward.y, toward.x)
	for j in [0, 4, -4, 8, -8, 12, -12, 16, -16, 20, -20, 24, -24, 28, -28, 32, -32]:
		for i in range(0, 40):
			var q := shore + side * float(j) + toward * (i * 0.5)
			if w.soil_at(floori(q.x), floori(q.y)).x == VoxelDefs.SAND and w.water_surface(floori(q.x), floori(q.y)) < 0:
				sand = q
				break
		if sand != Vector2.INF:
			break
	t.check(sand != Vector2.INF and Animals.on_beach(a, sand.x, sand.y) and Animals.habitat_spot(a, "hare", sand.x, sand.y) == null
		and Animals.habitat_spot(a, "wolf", sand.x, sand.y) == null,
		"land animals don't spawn on the sand beach")
	# A crab left on the flats walks back to the water; a cod is taken there.
	var crab := Animals.make("edible_crab", flat + Vector3(0, 0.05, 0))
	var steps := 0
	while TideStrand.stranded(a, crab["pos"]) and steps < 4000:
		if not TideStrand.step(a, crab, 0.25):
			break
		steps += 1
	var walked := (crab["pos"] as Vector3).distance_to(flat)
	t.check(not TideStrand.stranded(a, crab["pos"]) and steps > 1 and walked < TideStrand.SEARCH_M + 1.0,
		"a crab the tide leaves walks back into the water (%d steps, %.1f m)" % [steps, walked])
	var cod := Animals.make("cod", flat + Vector3(0, 0.3, 0))
	var cod_moved := TideStrand.step(a, cod, 0.1)
	t.check(cod_moved and not TideStrand.stranded(a, cod["pos"]), "a cod the tide leaves goes out with the water (%s, %s)" % [cod_moved, cod["pos"]])
	var trout := Animals.make("trout", flat + Vector3(0, 0.3, 0))
	t.check(not TideStrand.step(a, trout, 0.1), "fresh water fish are left to their own water")
	# Seaweed stands no higher than the water (Kyle, 2026-12-23 and 24): out
	# of it at low water it lies on the bed, at high water a plant taller
	# than the water lies along the surface and a short one stands.
	var kelp := {"type": "plant", "species": "kelp", "pos": flat, "id": 1}
	var reach_lo := Sea.plant_reach(w, kelp)
	w.tide_m = 0.0
	var reach_hi := Sea.plant_reach(w, kelp)
	var crabs := {"type": "plant", "species": "shore_crabs", "pos": flat, "id": 2}
	w.tide_m = -1.0
	# The reach is drawn from the generator's column data, with no block read
	# (land not filled yet; the coast stutter, Kyle, 2026-12-23): it gives
	# the same depths as the blocks do.
	var by_blocks := Sea.depth_over(w, flat)
	var by_data := Sea.depth_generated(w, flat)
	t.check(by_blocks.x > 0.0 and by_data.is_equal_approx(by_blocks), "the water over seaweed read from column data matches the blocks (%s, %s)" % [by_data, by_blocks])
	var out := shore - toward * 160.0   # out at sea, where no test has been
	var far := Vector3(out.x, Basins.SEA_LEVEL + 0.5, out.y)
	var fills := w.chunks.size()
	var far_reach := Sea.plant_reach(w, {"type": "plant", "species": "kelp", "pos": far, "id": 3})
	t.check(w.chunks.size() == fills and far_reach < 1.0, "the water over seaweed out at sea is worked out without filling chunks (%.2f m)" % far_reach)
	t.check(Sea.reach_in(0.0) == 0.0 and Sea.reach_in(Sea.PLANT_DRY_M) == 0.0
		and Sea.reach_in(0.3) > 0.0 and Sea.reach_in(0.3) < Sea.reach_in(0.4)
		and absf(Sea.reach_in(Sea.PLANT_FLOAT_M - 0.0001) - (Sea.PLANT_FLOAT_M - Sea.PLANT_UNDER_M)) < 0.001
		and absf(Sea.reach_in(1.0) - (1.0 - Sea.PLANT_UNDER_M)) < 0.001
		and Sea.reach_in(2.0) <= 2.0 - 0.2,
		"seaweed lies flat in a film of water, rises smoothly with the tide and keeps its top a hand and more under the surface (%.2f at 0.3 m)" % Sea.reach_in(0.3))
	t.check(reach_lo == 0.0 and absf(reach_hi - (by_data.x - Sea.PLANT_UNDER_M)) < 0.001 and Sea.plant_reach(w, crabs) == INF,
		"seaweed the tide leaves stands no higher than the bed, at high water no higher than just under the surface (%.2f m); shore crabs aren't held (%.2f, %.2f)" % [reach_hi, reach_lo, Sea.plant_reach(w, crabs)])
	t.check(Sea.plant_lean(reach_hi, reach_hi + 1.5) > 0.3 and Sea.plant_lean(reach_hi, reach_hi * 0.5) == 0.0 and Sea.plant_lean(0.0, 1.0) > 0.99,
		"a far kelp taller than the water tips over, a short weed stands, one out of the water lies flat")
	var lb := Sea.lean_basis(Basis(), 0.0, Sea.plant_lean(0.5, 2.0))
	t.check(absf((lb * Vector3(0, 2.0, 0)).y - 0.5) < 0.01 and absf((lb * Vector3.RIGHT).y) < 0.001,
		"a far seaweed sprite tipped over just meets the surface, its breadth flat")
	# Near, its model is bent: below the surface it stands, above it lies
	# along the surface outward from the holdfast, each frond its own way.
	var tip := SeaweedDroop.bend(Vector3(0.1, 0.5, 0.0), 0.2)
	var low := SeaweedDroop.bend(Vector3(0.1, 0.15, 0.0), 0.2)
	var other := SeaweedDroop.bend(Vector3(-0.1, 0.5, 0.0), 0.2)
	t.check(tip.y <= 0.2 and tip.y > 0.18 and tip.x > 0.35 and other.x < -0.35 and low == Vector3(0.1, 0.15, 0.0),
		"seaweed above the water lies along its surface outward, never above it, below it stands (tip %s)" % [tip])
	var dry := SeaweedDroop.bend(Vector3(0.1, 0.8, 0.0), 0.0)
	t.check(dry.y >= SeaweedDroop.ON_BED - 0.0001 and dry.y < 0.1 and dry.x > 0.6,
		"out of the water a frond lies on top of the sand, not under it (%s)" % [dry])
	var am := ArrayMesh.new()
	var bx := BoxMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bx.get_mesh_arrays())
	var dm := SeaweedDroop.droop(am, 0.5)
	t.check(dm != null and dm.get_surface_count() == 1 and dm.get_aabb().end.y < 0.3 and dm.get_aabb().end.y > 0.2
		and SeaweedDroop.split(SeaweedDroop.path("voxel:plant.kelp_mature_1", 0.6)) == ["voxel:plant.kelp_mature_1", 4]
		and SeaweedDroop.path("voxel:plant.kelp_mature_1", 1.2) == "voxel:plant.kelp_mature_1"
		and SeaweedDroop.share_of(4) <= 0.6,
		"a bent model is built from the plant's own mesh, reaching no higher than the water, one for each step")
	w.tide_m = 0.0
	a.world = was


## Sea biomes (asked for by Kyle, 2026-12-24): rocky reefs with kelp
## forests, seagrass meadows, sea mussel beds.
static func _biomes(t, w: VoxelWorld, shore: Vector2) -> void:
	var seed := w.world_seed
	var reef_rock := 0
	var reef_cols := 0
	var stray_rock := 0
	for dz in range(-180, 181, 3):
		for dx in range(-180, 181, 3):
			var x := floori(shore.x) + dx
			var z := floori(shore.y) + dz
			if w.column(Vector2i(x >> 4, z >> 4)) == null:
				continue
			var out_m := -Basins.sea_dist_at(x + 0.5, z + 0.5, seed)
			if out_m < 13.0 or not Sea.at(w, x, z):
				continue
			var h := w.gen_height(x, z)
			var depth := float(w.water_surface(x, z) - h)
			var bed := w.gen.gen_ground(x, h, z)
			var rock := VoxelDefs.harvest_class(bed) == VoxelDefs.CLASS_STONE and bed != VoxelDefs.GRAVEL
			var v := SeaBiomes.zone(x + 0.5, z + 0.5, SeaBiomes.REEF_CELL, 9301, seed)
			if v > SeaBiomes.REEF_FROM + 0.08 and depth >= SeaBiomes.REEF_DEEP + 1.0:
				reef_cols += 1
				if rock:
					reef_rock += 1
			elif v < SeaBiomes.REEF_FROM - 0.08 and rock and not SeaBiomes.in_boulders(x + 0.5, z + 0.5, out_m, seed) and SeaPlaces.bank_at(w, x, z).z <= 0.0:
				# (boulder reefs and a fishing bank's knoll are rock too: Kyle, 2026-12-28)
				stray_rock += 1
	t.check(reef_cols > 20 and reef_rock * 10 >= reef_cols * 9, "the sea bed is bare rock in its reef patches (%d of %d)" % [reef_rock, reef_cols])
	t.check(stray_rock == 0, "outside the reefs the open sea bed stays sand and gravel (%d rocky)" % stray_rock)
	var kelp := 0
	var kelp_reef := 0
	for e in w.generated_entities:
		var d: Dictionary = e
		if str(d.get("species", "")) == "kelp":
			kelp += 1
			var p: Vector3 = d["pos"]
			if SeaBiomes.zone(p.x, p.z, SeaBiomes.REEF_CELL, 9301, seed) > SeaBiomes.REEF_FROM - 0.1:
				kelp_reef += 1
	t.check(kelp > 40 and kelp_reef == kelp, "kelp grows thick in kelp forests on the reefs (%d stands)" % kelp)
	# More shellfish to eat, in clusters (Kyle, 2026-12-24): each is risky raw
	# and cooks and boils; the shells are scrapers; the clams are dug.
	var eat := true
	for sh in ["oysters", "winkles", "whelks", "scallops", "soft_clams"]:
		var r := GameData.item(sh + "_raw")
		eat = eat and r.has("raw_risk") and str(r.get("cooks_into", "")) == sh + "_cooked" and str(r.get("boils_into", "")) == sh + "_boiled" \
			and GameData.item(sh + "_cooked").has("food") and GameData.item(sh + "_boiled").has("food")
	t.check(eat, "oysters, periwinkles, whelks, scallops and soft-shell clams are risky raw and roast or boil")
	t.check(GameData.item("oyster_shell").get("tool", {}).has("strip") and GameData.item("scallop_shell").get("tool", {}).has("ash")
		and GameData.plant("soft_clams").has("dig") and not GameData.plant("oyster_bed").has("dig"),
		"oyster and scallop shells scrape and scoop ash; soft-shell clams are dug, oysters picked")
	t.check(SeaBiomes.name_at(0.0, 0.0, 0.0, 0.0, seed) == "" and GameData.item("sea_mussels_raw").get("cooks_into", "") == "mussels_cooked"
		and GameData.item("sea_mussels_raw").has("raw_risk"), "sea mussels cook like freshwater ones and are risky raw")


## Shellfish farming (Kyle, 2026-12-24; question 93716: mussel poles and
## oyster beds): a stake driven into the shallow sea bed grows mussels, four
## oyster shells laid on it grow oysters; picked, they grow back; pulled up,
## the stake or the shells come back, and never more than went in.
static func _farms(t, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	var was_h := a.clock.hours
	var was_pos: Vector3 = a.players[1]["pos"]
	a.world = w
	# A sandy or gravel bed in the shallows, and one too deep for a pole (the
	# top cells of the bed, in micro cells).
	var shallow := Vector3i(-1, -1, -1)
	var deep := Vector3i(-1, -1, -1)
	for i in range(1, 120):
		for side in [0.0, 6.0, -6.0, 12.0, -12.0]:
			var p: Vector2 = shore - toward * (i * 0.5) + Vector2(-toward.y, toward.x) * float(side)
			var x := floori(p.x)
			var z := floori(p.y)
			if not Sea.at(w, x, z):
				continue
			var m := Vector3i(x * 2, (w.gen_height(x, z) + 3) * 2, z * 2)
			while m.y > 0 and (w.get_micro(m.x, m.y, m.z) == VoxelDefs.AIR or w.get_micro(m.x, m.y, m.z) == VoxelDefs.WATER):
				m.y -= 1
			var g := w.get_micro(m.x, m.y, m.z)
			if g != VoxelDefs.SAND and g != VoxelDefs.GRAVEL:
				continue
			var d := ShellfishFarms.water_over(w, m)
			if shallow.y < 0 and d >= 0.5 and d <= 1.5:
				shallow = m
			if deep.y < 0 and d >= 2.5 and -Basins.sea_dist_at(x + 0.5, z + 0.5, w.world_seed) < ShellfishFarms.MAX_OUT_M:
				deep = m
	t.check(shallow.y >= 0, "found a sandy bed in the sea shallows to farm")
	if shallow.y < 0:
		a.world = was
		return
	var top := ShellfishFarms._top(shallow)
	a.players[1]["pos"] = top + Vector3(0.8, 0.0, 0.0)
	var tgt := {"kind": "voxel", "micro": shallow, "normal": Vector3i(0, 1, 0)}
	var wtgt := {"kind": "water", "micro": shallow + Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)}
	t._clear_inv()
	a.debug_give_stack(1, Quality.make_stack("stake"))
	t.check(ShellfishFarms.wants(a, "stake", tgt) and ShellfishFarms.wants(a, "stake", wtgt) and RightClick.sends(a, 1, "stake", wtgt),
		"a stake right-clicked at the shallow sea bed, or down through the water over it, is a mussel pole")
	t.check(not ShellfishFarms.wants(a, "stake", {"kind": "voxel", "micro": Vector3i(0, 60, 0), "normal": Vector3i(0, 1, 0)}),
		"a stake on dry land is not a mussel pole")
	var c := HintCtx.new()
	c.authority = a
	var hint = ShellfishFarms.rmb_hint(c, tgt, {}, "stake", "Stake")
	t.check(hint is Array and bool(hint[2]) and str(hint[1]).contains("mussel pole"), "the right-click line says it drives in a mussel pole (%s)" % str(hint))
	if deep.y >= 0:
		var r0 := a.request_place(1, t._addr_of("stake"), {"kind": "voxel", "micro": deep, "normal": Vector3i(0, 1, 0)})
		t.check(not r0.get("ok", false) and t._have("stake") == 1, "a stake is refused where the sea is too deep (%s)" % str(r0.get("reason", "")))
	var r := a.request_place(1, t._addr_of("stake"), wtgt)
	t.check(r.get("ok", false) and t._have("stake") == 0 and str(r.get("species", "")) == "mussel_pole", "the stake goes into the bed as a mussel pole (%s)" % str(r))
	var id := int(r.get("id", -1))
	var e: Dictionary = a.entities.get_entity(id)
	t.check(not e.is_empty() and PlantGrowth.stage(e, a.clock.hours) == "young", "a new pole is bare but for a little spat")
	var r2 := a.request_place(1, "", tgt)
	t.check(not r2.get("ok", false), "nothing more is set out on the same spot")
	var g0 := Gathering.gather_plant(a, 1, id, e)
	t.check(not g0.get("ok", false) and t._have("sea_mussels_raw") == 0, "a young pole has no mussels to pick yet")
	a.clock.hours += float(GameData.plant("mussel_pole")["regrow_days"]) * 24.0 + 1.0
	t.check(PlantGrowth.stage(e, a.clock.hours) == "mature", "a couple of weeks of growing later the pole is clothed in mussels")
	var g1 := Gathering.gather_plant(a, 1, id, e)
	t.check(g1.get("ok", false) and t._have("sea_mussels_raw") == 8, "picking the pole gives 8 sea mussels (%d)" % t._have("sea_mussels_raw"))
	t.check(not a.entities.get_entity(id).is_empty() and PlantGrowth.stage(e, a.clock.hours) == "young", "the picked pole stays and grows its mussels again")
	t._clear_inv()
	for k in Uprooting.pulls_needed(e):
		t.tick(5000)
		Uprooting.pull(a, 1, id, e, ToolDefs.HAND, 50.0)
	t.check(a.entities.get_entity(id).is_empty() and t._have("stake") == 1 and t._have("sea_mussels_raw") == 0,
		"pulling up a picked pole gives back just its stake")
	# The oyster bed: four shells, and they come back.
	t._clear_inv()
	var sh := Quality.make_stack("oyster_shell")
	sh["count"] = 3
	a.debug_give_stack(1, sh)
	var r3 := a.request_place(1, t._addr_of("oyster_shell"), tgt)
	t.check(not r3.get("ok", false) and t._have("oyster_shell") == 3, "three shells are too few for an oyster bed (%s)" % str(r3.get("reason", "")))
	a.debug_give_stack(1, Quality.make_stack("oyster_shell"))
	var r4 := a.request_place(1, t._addr_of("oyster_shell"), tgt)
	t.check(r4.get("ok", false) and t._have("oyster_shell") == 0 and str(r4.get("species", "")) == "oyster_cultch", "four shells laid on the bed start an oyster bed (%s)" % str(r4))
	var oid := int(r4.get("id", -1))
	var oe: Dictionary = a.entities.get_entity(oid)
	t.check(GameData.plant("oyster_cultch")["regrow_days"] > GameData.plant("mussel_pole")["regrow_days"], "oysters grow slower than mussels")
	for k in Uprooting.pulls_needed(oe):
		t.tick(5000)
		Uprooting.pull(a, 1, oid, oe, ToolDefs.HAND, 50.0)
	t.check(a.entities.get_entity(oid).is_empty() and t._have("oyster_shell") == 4 and t._have("oysters_raw") == 0,
		"pulling up a young oyster bed gives back its four shells, no more")
	t.check(GameData.plant("mussel_pole")["where"] == "farmed" and not w.generated_entities.any(func(x): return str(x.get("species", "")) in ["mussel_pole", "oyster_cultch"]),
		"mussel poles and oyster beds are never generated")
	t._clear_inv()
	a.players[1]["pos"] = was_pos
	a.clock.hours = was_h
	a.world = was


## The distance from the mainland's shore, islands left out. With islands
## (pull request 627) the first land out from a sea's middle can be an
## island, and sea_dist_at takes a flag to leave them out; main's has none
## yet, so this asks for the flag only where the function takes it.
static func mainland_dist(x: float, z: float, s: int) -> float:
	var sc: Script = Basins
	for m in sc.get_script_method_list():
		if str(m["name"]) == "sea_dist_at" and (m["args"] as Array).size() >= 4:
			return float(sc.callv("sea_dist_at", [x, z, s, false]))
	return Basins.sea_dist_at(x, z, s)
