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
	var far := 1.0
	for x in range(-600, 1700, 100):
		far = minf(far, WorldGenerator.wildwood(x, 2600.0, forest))
	t.check(far == 1.0, "far to the south it is all wildwood where the ground allows")
	# The edge blends: somewhere between, a column is partly wildwood.
	var edge := false
	for z in range(WorldGenerator.TILT_SOUTH, 1700, 4):
		var v := WorldGenerator.wildwood(300.0, z, forest)
		if v > 0.1 and v < 0.9:
			edge = true
	t.check(edge, "its edge blends over a band (question 2508)")
	t.check(w.gen.biome_at(512.0, 512.0) != "wildwood" and Surroundings.BIOME_NAMES.has("wildwood"), "the start is not wildwood, and the wildwood has a name")
	# Wind's cached copy of the biome agrees with the generator's.
	var agree := true
	for z in range(900, 2400, 130):
		if Wind.biome_at(w, 310.0, float(z)) != w.gen.biome_at(310.0, float(z)):
			agree = false
	t.check(agree, "Wind.biome_at matches WorldGenerator.biome_at through the wildwood's edge")


static func _trees(t) -> void:
	for sp in ["beech", "linden"]:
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
	t.check(not GameData.item("linden_bast").is_empty() and float(GameData.material("linden_bast")["traits"]["tensile"]) > float(GameData.material("elm_bast")["traits"]["tensile"]),
		"linden inner bark is a stronger fibre than elm's")
	for rid in ["linden_bast_cord", "linden_bast_rope"]:
		t.check(not GameData.recipe(rid).is_empty() and Twisting.is_twist(GameData.recipe(rid)), "%s is twisted by hand" % rid)


## A region far enough south to be wildwood, made on a world of its own.
static func _generated(t) -> void:
	var w := VoxelWorld.new()
	w.set_span(16, 16, 16, 16)
	w.generate((t.world as VoxelWorld).world_seed, true, [Vector3(100, 0, 100)])
	var before := 0
	for e in w.generated_entities:
		if e["type"] == "tree" and (e["species"] == "beech" or e["species"] == "linden"):
			before += 1
	t.check(before == 0, "the start regions grow no beech or linden")
	w.ensure_regions_near([Vector3(200, 0, 2200)], 10.0)
	var region := Vector2i(0, 4)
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
