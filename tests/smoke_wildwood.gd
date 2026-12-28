extends RefCounted
## Smoke checks for the beech and linden wildwood (Block's biome list, number
## 5; started by Kyle, 2026-12-23; first draft): where it lies (none of it in
## the first map, question 2502), its two trees (shapes, season codes, wood),
## its leaf litter floor, the trees and floor a far-south region generates,
## beech nuts and linden inner bark. Kept in its own file; run from
## smoke_test.gd with `t` = the smoke test. Sets up what it needs itself, so
## it passes run alone (--only).


static func run(t, site: Vector3i) -> void:
	print("-- beech and linden wildwood")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	_where(t)
	_trees(t)
	_data(t)
	_generated(t)
	_aurochs(t, a)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the wildwood tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var saved_back = a.inventory(1)["back"][0]
	a.inventory(1)["back"][0] = null
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.5))
	_bast(t, a, ents, site)
	t._clear_inv()
	a.inventory(1)["back"][0] = saved_back
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _where(t) -> void:
	var w: VoxelWorld = t.world
	var n: Dictionary = w.gen._noises()
	var forest: FastNoiseLite = n["forest"]
	var inside := 0.0
	for x in range(-600, 1700, 50):
		for z in range(-600, WorldGenerator.TILT_SOUTH + 1, 50):
			inside = maxf(inside, WorldGenerator.wildwood(x, z, forest))
	t.check(inside == 0.0, "no wildwood in or north of the first map (question 2502)")
	# Nor anywhere in the temperate band, 10,000 blocks south of the start
	# (Block, questions 91000 and 91005): it begins in the middle band.
	var edge_from := int(_edge_z())
	var band := 0.0
	for x in range(-600, 1700, 100):
		for z in range(WorldGenerator.TILT_SOUTH, int(WorldGenerator.TILT_SOUTH * 0.5 + WorldGenerator.BAND_TEMPERATE_M) + 1, 250):
			band = maxf(band, WorldGenerator.wildwood(x, z, forest))
	t.check(band == 0.0 and edge_from > WorldGenerator.TILT_SOUTH * 0.5 + WorldGenerator.BAND_TEMPERATE_M,
		"no wildwood in the temperate band: it begins %d blocks south of the start" % (edge_from - WorldGenerator.TILT_SOUTH / 2))
	var far := 1.0
	for x in range(-600, 1700, 100):
		far = minf(far, WorldGenerator.wildwood(x, edge_from + WorldGenerator.CLIMATE_BAY_M + 300.0, forest))
	t.check(far == 1.0, "far to the south it is all wildwood where the ground allows")
	# The edge blends: somewhere between, a column is partly wildwood.
	var edge := false
	for z in range(edge_from - 300, edge_from + int(WorldGenerator.CLIMATE_BAY_M) + 400, 4):
		var v := WorldGenerator.wildwood(300.0, z, forest)
		if v > 0.1 and v < 0.9:
			edge = true
	t.check(edge, "its edge blends over a band (question 2508)")
	t.check(w.gen.biome_at(512.0, 512.0) != "wildwood" and Surroundings.BIOME_NAMES.has("wildwood"), "the start is not wildwood, and the wildwood has a name")
	# Wind's cached copy of the biome agrees with the generator's.
	var agree := true
	for z in range(edge_from - 400, edge_from + 1100, 130):
		if Wind.biome_at(w, 310.0, float(z)) != w.gen.biome_at(310.0, float(z)):
			agree = false
	t.check(agree, "Wind.biome_at matches WorldGenerator.biome_at through the wildwood's edge")


## Where the wildwood begins: the z of its latitude, south of the start.
static func _edge_z() -> float:
	return WorldGenerator.z_of_latitude(-WorldGenerator.WILDWOOD_FROM_DEG)


static func _trees(t) -> void:
	for sp in ["beech", "linden", "ash", "maple", "hornbeam", "crab_apple", "wild_cherry"]:
		t.check(TreeLogic.SPECIES.has(sp) and not bool(TreeLogic.SPECIES[sp]["conifer"]), "%s is a broadleaf species" % sp)
		t.check(not GameData.material(sp).is_empty(), "%s has a wood material" % sp)
		for key in ["bark.", "foliage.", "card.", "endgrain."]:
			t.check(BlockTextures.entity_layer(key + sp) >= 0, "%s%s has its texture" % [key, sp])
		var e := TreeLogic.make_tree(sp, Vector3.ZERO, 18.0, 0.4)
		e["id"] = 7
		var parts: Dictionary = TreeModels.build(e)
		t.check((parts["trunks"] as Array).size() > 8 and (parts["clusters"] as Array).size() > 30,
			"%s builds a trunk and a full crown (%d trunk parts, %d leaf masses)" % [sp, (parts["trunks"] as Array).size(), (parts["clusters"] as Array).size()])
		t.check((parts["clusters"] as Array).size() < 140, "%s's crown stays within a built tree's cost" % sp)
		var top := 0.0
		for c in parts["clusters"]:
			top = maxf(top, ((c as Array)[0] as Transform3D).origin.y)
		t.check(top > 14.0 and top < 21.0, "%s's crown reaches about its height (%.1f m of 18)" % [sp, top])
		t.check(TreeModels.build(e).hash() == parts.hash(), "%s grows the same from the same id" % sp)
		t.check(SeasonLook.crown_code(sp) > 6 and not SeasonLook.leaf_params(sp).is_empty(), "%s turns and drops its leaves" % sp)
	# Beech holds its leaves latest, linden drops early.
	var b: Vector4 = SeasonLook.leaf_params("beech")["turn"]
	var l: Vector4 = SeasonLook.leaf_params("linden")["turn"]
	t.check(b.z > l.z and b.w > l.w, "beech holds its leaves later than linden")
	t.check(float(GameData.material("beech")["traits"]["heat_value"]) > float(GameData.material("linden")["traits"]["heat_value"]),
		"beech is the better fuel; linden the softer wood")


static func _data(t) -> void:
	var ff := BlockRegistry.id("forest_floor")
	var fh := BlockRegistry.id("forest_floor_half")
	t.check(ff > 0 and fh > 0 and ff < BlockRegistry.IDENTITY_MAX and fh < BlockRegistry.IDENTITY_MAX,
		"the leaf litter block and its half are states the generator can write (%d, %d)" % [ff, fh])
	t.check((GameData.soil_cfg()["grounds"] as Dictionary).has("forest_floor"), "leaf litter has soil traits")
	t.check(not GameData.item("beech_nuts").is_empty() and GameData.item("beech_nuts").has("food"), "beech nuts are a food")
	var mast: Dictionary = GameData.plant("beech_mast")
	t.check(str(mast.get("where", "")) == "under_beech" and str(mast["gives"][0]["item"]) == "beech_nuts", "beech mast lies under beeches and gives beech nuts")
	for fr in [["crab_apple_fall", "crab_apples", "under_crab_apple"], ["cherry_fall", "wild_cherries", "under_wild_cherry"]]:
		var fp: Dictionary = GameData.plant(fr[0])
		t.check(str(fp.get("where", "")) == fr[2] and str(fp["gives"][0]["item"]) == fr[1] and GameData.item(fr[1]).has("food"), "%s lie under their tree and are a food" % fr[1])
		t.check(str(fp.get("hidden_stage", "")) == "hidden" and str(fp.get("gives_stage", "")) == "fruiting", "%s show only in their season" % fr[1])
	t.check(float(GameData.item("crab_apples")["spoil"]["keeps_h"]) > 10.0 * float(GameData.item("wild_cherries")["spoil"]["keeps_h"]), "crab apples keep, cherries don't")
	t.check(float(GameData.material("hornbeam")["traits"]["hardness"]) > float(GameData.material("oak")["traits"]["hardness"]), "hornbeam is the hardest wood")
	t.check(not GameData.item("linden_bast").is_empty() and float(GameData.material("linden_bast")["traits"]["tensile"]) > float(GameData.material("elm_bast")["traits"]["tensile"]),
		"linden inner bark is a stronger fibre than elm's")
	for rid in ["linden_bast_cord", "linden_bast_rope"]:
		t.check(not GameData.recipe(rid).is_empty() and Twisting.is_twist(GameData.recipe(rid)), "%s is twisted by hand" % rid)


## A region far enough south to be wildwood, made on a world of its own.
static func _generated(t) -> void:
	var w := VoxelWorld.new()
	w.set_span(16, 16, 16, 32)
	w.generate((t.world as VoxelWorld).world_seed, true, [Vector3(100, 0, 100)])
	var before := 0
	for e in w.generated_entities:
		if e["type"] == "tree" and (e["species"] == "beech" or e["species"] == "linden"):
			before += 1
	t.check(before == 0, "the start regions grow no beech or linden")
	var deep_z := _edge_z() + WorldGenerator.CLIMATE_BAY_M + 1900.0   # well inside it, past the edge's bays, wander and blend, on low ground
	w.ensure_regions_near([Vector3(200, 0, deep_z)], 10.0)
	var region := Vector2i(0, floori(deep_z / WorldGenerator.REGION))
	t.check(w.gen.is_built(region), "a region far to the south is made")
	var count := {}
	var on_floor := 0
	var wild := 0
	var ff := BlockRegistry.id("forest_floor")
	var widest := 0.0
	var mast := 0
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if floori(p.z / WorldGenerator.REGION) != region.y or floori(p.x / WorldGenerator.REGION) != region.x:
			continue
		if e["type"] == "plant" and str(e.get("species", "")) == "beech_mast":
			mast += 1
		if e["type"] != "tree":
			continue
		var sp := str(e["species"])
		if sp == "birch" and w.gen.biome_at(p.x, p.z) == "conifer_hills":
			continue   # the hills keep woods of their own (question 3306, Woodlands)
		count[sp] = int(count.get(sp, 0)) + 1
		if sp == "beech" or sp == "linden":
			wild += 1
			widest = maxf(widest, float(e["radius"]))
			if w.gen.gen_ground(floori(p.x), w.gen._surface(floori(p.x), floori(p.z)), floori(p.z)) == ff:
				on_floor += 1
	t.check(int(count.get("beech", 0)) > 200 and int(count.get("linden", 0)) > 100, "it grows beech and linden (%s)" % str(count))
	t.check(int(count.get("beech", 0)) > int(count.get("linden", 0)), "more beech than linden")
	t.check(int(count.get("birch", 0)) * 20 < wild, "they take the lowland wood's place (birch %d against %d)" % [int(count.get("birch", 0)), wild])
	t.check(on_floor * 10 > wild * 7, "most stand on leaf litter (%d of %d)" % [on_floor, wild])
	t.check(widest <= 0.45 + 0.001, "their trunks stay within question 91's 0.45 m (%.2f)" % widest)
	t.check(mast > 0, "beech nuts lie under some of the beeches (%d)" % mast)
	# The rest of the wildwood's trees (asked for by Kyle, 2026-12-23).
	for sp in ["hornbeam", "ash", "maple"]:
		t.check(int(count.get(sp, 0)) > 20 and int(count.get(sp, 0)) < int(count.get("linden", 0)), "%s grows among them, fewer than the lindens (%d)" % [sp, int(count.get(sp, 0))])
	# The fruit trees stand where the wildwood thins out at its edge, their fruit under them.
	var edge_z := 0.0
	for z in range(int(_edge_z()) - 400, int(_edge_z() + WorldGenerator.CLIMATE_BAY_M) + 1100, 16):
		if w.gen.biome_at(200.0, float(z)) == "wildwood":
			edge_z = float(z)
			break
	t.check(edge_z > WorldGenerator.TILT_SOUTH * 0.5 + WorldGenerator.BAND_TEMPERATE_M, "the wildwood's edge lies south of the temperate band (z %d)" % int(edge_z))
	w.ensure_regions_near([Vector3(200, 0, edge_z)], 10.0)
	var fruit := {}
	var slight := true
	for e in w.generated_entities:
		if e["type"] == "tree" and (e["species"] == "crab_apple" or e["species"] == "wild_cherry"):
			fruit[e["species"]] = int(fruit.get(e["species"], 0)) + 1
			if float(e["radius"]) > 0.28 + 0.001:
				slight = false
		elif e["type"] == "plant" and str(e.get("species", "")) in ["crab_apple_fall", "cherry_fall"]:
			fruit[e["species"]] = int(fruit.get(e["species"], 0)) + 1
	t.check(slight, "the fruit trees are slight")
	for sp in ["crab_apple", "wild_cherry", "crab_apple_fall", "cherry_fall"]:
		t.check(int(fruit.get(sp, 0)) > 3, "%s is found at the wildwood's edge (%d)" % [sp, int(fruit.get(sp, 0))])
	w.free()


static func _bast(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	t._clear_inv()
	var at := Vector3(site.x + 1.5, site.y + 1.2, site.z + 0.5)
	var lid := ents.add({"type": "log", "species": "linden", "pos": at, "dir": Vector3(1, 0, 0), "length": 2.0, "radius": 0.2, "condition": "green"}, true)
	t._hold_last("chert_flake")
	var got := false
	for i in 12:
		t.tick(5000)
		var r := a.request_swing(1, {"kind": "entity", "id": lid})
		if r.get("completed", false):
			got = true
			break
	t.check(got and a.count_item(1, "linden_bast") == 1 and a.count_item(1, "elm_bast") == 0, "peeling a linden log with a flake gives linden inner bark")
	var lb = Inventory.get_slot(a.inventory(1), t._addr_of("linden_bast"))
	t.check(lb != null and Cords.fibre(lb) == "linden_bast" and str(lb["state"]["parts"][0]["condition"]) == "fresh", "the inner bark comes fresh, to ret")
	ents.remove(lid)
	# A beech gives no bark worth peeling.
	var bid := ents.add({"type": "log", "species": "beech", "pos": at, "dir": Vector3(1, 0, 0), "length": 2.0, "radius": 0.2, "condition": "green"}, true)
	t.check(not Gathering.strips(ents.get_entity(bid)), "a beech's bark is not peeled")
	ents.remove(bid)


## The aurochs (asked for by Kyle, 2026-12-23): only in the wildwood.
static func _aurochs(t, a: GameAuthority) -> void:
	var s: Dictionary = Animals.spec("aurochs")
	t.check(not s.is_empty() and str(s.get("biome", "")) == "wildwood" and str(s["habitat"]) == "forest", "the aurochs is a wildwood animal")
	t.check(float(s["hp"]) > 3.0 * float(Animals.spec("red_deer")["hp"]) and bool(s.get("charge", false)), "it is far tougher than a red deer and turns on a hunter")
	var site: Vector3 = a.players[1]["pos"]
	var none := true
	for i in 40:
		var ang := float(i) * 0.7
		if Animals.habitat_spot(a, "aurochs", site.x + cos(ang) * (10.0 + i), site.z + sin(ang) * (10.0 + i)) != null:
			none = false
	t.check(none, "no ground on the first map suits an aurochs")
	var wild := 0
	for x in range(-400, 1400, 100):
		if Wind.biome_at(a.world, float(x), _edge_z() + WorldGenerator.CLIMATE_BAY_M + 300.0) == "wildwood":
			wild += 1
	t.check(wild > 4, "far south is wildwood, where it may live (%d of 18 places)" % wild)
	var alive := AnimalModels.build({"type": "animal", "species": "aurochs", "id": 3})
	t.check(alive is AnimalRig and alive.get_node("Body").get_child_count() > 10, "it has its model")
	alive.free()
	var steps: Array = Animals.cfg("carcass")["aurochs"]["steps"]
	var deer_steps: Array = Animals.cfg("carcass")["red_deer"]["steps"]
	t.check(str(steps[0]["gives"][0][0]) == "aurochs_hide" and int(steps[2]["gives"][0][1]) >= 2 * int(deer_steps[2]["gives"][0][1]), "its carcass gives an aurochs hide and far more meat than a deer")
	for id in ["aurochs_hide", "aurochs_hide_scraped", "aurochs_hide_bare", "aurochs_rawhide"]:
		t.check(not GameData.item(id).is_empty(), "%s is an item" % id)
	for rid in ["scrape_aurochs", "dehair_aurochs", "brain_tan_bare_aurochs", "thong_aurochs"]:
		t.check(not GameData.recipe(rid).is_empty(), "%s is a recipe" % rid)
	t.check(int(GameData.recipe("thong_aurochs")["count"]) > int(GameData.recipe("thong_red_deer")["count"]), "its rawhide cuts into more cord than a deer's")
	t.check(WildStocks.group_of("aurochs") == "wild_cattle", "the aurochs has a stock that hunting thins")
