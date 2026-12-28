extends RefCounted
## Smoke checks for the northern mixed forest and the taiga (Block's biome
## list, number 4; asked for by Kyle, 2026-12-24; first draft): where they
## lie (none of it in the first map, question 2502), their edges blending
## (question 2508), the larch (shape, season look, wood), the taiga's ground
## plants and what they give, the trees and plants a far-north region
## generates, and its animals (elk, lynx, capercaillie). Kept in its own file; run from smoke_test.gd with `t` = the
## smoke test. Sets up what it needs itself, so it passes run alone (--only).


static func run(t) -> void:
	print("-- northern mixed forest and taiga")
	_where(t)
	_larch(t)
	_data(t)
	_generated(t)
	_animals(t, t.authority)


static func _where(t) -> void:
	var w: VoxelWorld = t.world
	var n: Dictionary = w.gen._noises()
	var forest: FastNoiseLite = n["forest"]
	var inside := 0.0
	for x in range(-600, 1700, 50):
		for z in range(0, WorldGenerator.TILT_SOUTH + 600, 50):
			inside = maxf(inside, maxf(WorldGenerator.mixed_north(x, z, forest), WorldGenerator.taiga(x, z, forest)))
	t.check(inside == 0.0, "no northern forest in or south of the first map (question 2502)")
	var mixed := 1.0
	var taiga := 1.0
	var none := 0.0
	# The mixed forest is a belt across the blend past the temperate band and
	# the taiga begins with the middle band, 13,000 blocks north (Block,
	# question 4400): none of either inside the temperate band's 10,000 blocks.
	var mixed_z := WorldGenerator.z_of_latitude(WorldGenerator.MIXED_FROM_DEG)
	var taiga_z := WorldGenerator.z_of_latitude(WorldGenerator.TAIGA_FROM_DEG)
	var band_n := WorldGenerator.TILT_SOUTH * 0.5 - WorldGenerator.BAND_TEMPERATE_M
	var in_band := 0.0
	var past := WorldGenerator.CLIMATE_BAY_M + 500.0   # beyond the edge's bays (Woodlands)
	for x in range(-600, 1700, 100):
		mixed = minf(mixed, WorldGenerator.mixed_north(x, mixed_z - past, forest))
		none = maxf(none, WorldGenerator.taiga(x, mixed_z - past, forest))
		taiga = minf(taiga, WorldGenerator.taiga(x, taiga_z - past, forest))
		taiga = minf(taiga, WorldGenerator.taiga(x, -60000.0, forest))
		# Closely along the band's edge, where the forest's own edge wanders.
		for z in range(int(band_n), int(band_n) + 600, 10):
			in_band = maxf(in_band, WorldGenerator.mixed_north(x, z, forest))
		for z in range(int(band_n) + 600, 0, 500):
			in_band = maxf(in_band, WorldGenerator.mixed_north(x, z, forest))
	t.check(in_band == 0.0 and mixed_z < band_n, "no northern forest inside the temperate band (it begins %d blocks north of the start)" % int(WorldGenerator.TILT_SOUTH * 0.5 - mixed_z))
	t.check(mixed == 1.0 and none == 0.0, "past its edge's bays it is all mixed forest and none of it taiga")
	t.check(taiga == 1.0 and is_equal_approx(WorldGenerator.TILT_SOUTH * 0.5 - taiga_z, WorldGenerator.BAND_TEMPERATE_M + WorldGenerator.BAND_BLEND_M),
		"the taiga begins 13,000 blocks north of the start and runs to the border")
	t.check(WorldGenerator.north_frac(mixed_z) == 0.0 and WorldGenerator.north_frac(taiga_z) == 1.0
		and absf(WorldGenerator.north_frac((mixed_z + taiga_z) * 0.5) - 0.5) < 0.001,
		"the mixed forest holds more conifers the further north, evenly across the middle band")
	var edge := false
	for z in range(int(taiga_z) - int(WorldGenerator.CLIMATE_BAY_M) - 300, int(taiga_z) + 300, 4):
		var v := WorldGenerator.taiga(300.0, float(z), forest)
		if v > 0.1 and v < 0.9:
			edge = true
	t.check(edge, "the taiga's edge blends over a band (question 2508)")
	t.check(w.gen.biome_at(512.0, 512.0) == "lowland_forest" or w.gen.biome_at(512.0, 512.0) != "taiga", "the start is not taiga")
	t.check(Surroundings.BIOME_NAMES.has("taiga") and Surroundings.BIOME_NAMES.has("mixed_forest"), "both have a name in the Surroundings panel")
	var seen := {}
	var agree := true
	for z in range(int(taiga_z) - int(WorldGenerator.CLIMATE_BAY_M) - 600, int(mixed_z) + 600, 97):
		for x in [310.0, 700.0, -200.0]:
			var b := w.gen.biome_at(x, float(z))
			seen[b] = true
			if Wind.biome_at(w, x, float(z)) != b:
				agree = false
	t.check(agree, "Wind.biome_at matches WorldGenerator.biome_at through the northern forests")
	t.check(seen.has("taiga") and seen.has("mixed_forest"), "walking north passes through the mixed forest into the taiga (%s)" % str(seen.keys()))


static func _larch(t) -> void:
	t.check(TreeLogic.SPECIES.has("larch") and str(TreeLogic.SPECIES["larch"]["wood"]) == "softwood", "larch is a softwood species")
	t.check(not GameData.material("larch").is_empty(), "larch has a wood material")
	for key in ["bark.", "foliage.", "card.", "endgrain."]:
		t.check(BlockTextures.entity_layer(key + "larch") >= 0, "%slarch has its texture" % key)
	var e := TreeLogic.make_tree("larch", Vector3.ZERO, 17.0, 0.35)
	e["id"] = 11
	var parts: Dictionary = TreeModels.build(e)
	var n := (parts["clusters"] as Array).size()
	t.check((parts["trunks"] as Array).size() > 6 and n > 40 and n < 220, "the larch builds a trunk and an open crown (%d trunk parts, %d tufts)" % [(parts["trunks"] as Array).size(), n])
	var top := 0.0
	var wide := 0.0
	for c in parts["clusters"]:
		var o: Vector3 = ((c as Array)[0] as Transform3D).origin
		top = maxf(top, o.y)
		wide = maxf(wide, Vector2(o.x, o.z).length())
	t.check(top > 15.0 and top < 18.5, "its crown reaches about its height (%.1f m of 17)" % top)
	t.check(wide < 17.0 * 0.3, "its crown is a narrow cone (%.1f m out)" % wide)
	t.check(TreeModels.build(e).hash() == parts.hash(), "a larch grows the same from the same id")
	t.check(SeasonLook.crown_code("larch") > 0 and not SeasonLook.leaf_params("larch").is_empty(), "the larch turns gold and drops its needles")
	var lt: Dictionary = GameData.material("larch")["traits"]
	var pt: Dictionary = GameData.material("pine")["traits"]
	t.check(float(lt["decay_resistance"]) > float(pt["decay_resistance"]) and float(lt["hardness"]) > float(pt["hardness"]),
		"larch is harder than pine and lasts longer outdoors")


static func _data(t) -> void:
	for p in [["lingonberry", "lingonberries", "taiga"], ["cloudberry", "cloudberries", "taiga_wet"], ["reindeer_lichen", "reindeer_lichen", "taiga"]]:
		var pd: Dictionary = GameData.plant(p[0])
		t.check(str(pd.get("where", "")) == p[2] and str(pd["gives"][0]["item"]) == p[1] and not GameData.item(p[1]).is_empty(), "%s grows in the taiga and gives %s" % [p[0], p[1]])
	t.check(str(GameData.plant("bilberry")["where"]) == "moor_taiga", "bilberry grows on the moor and in the taiga")
	t.check(GameData.item("lingonberries").has("food") and GameData.item("cloudberries").has("food"), "lingonberries and cloudberries are food")
	t.check(float(GameData.item("lingonberries")["spoil"]["keeps_h"]) > 5.0 * float(GameData.item("bilberries")["spoil"]["keeps_h"]), "lingonberries keep far longer than bilberries")
	var r: Dictionary = GameData.recipe("tinder_from_reindeer_lichen")
	t.check(not r.is_empty() and str(r["output"]) == "tinder_bundle", "reindeer lichen rubs into tinder")
	for sp in ["wild_einkorn", "wild_barley", "blackberry", "elderberry", "ramps"]:
		t.check(bool(GameData.plant(sp).get("not_taiga", false)), "%s keeps out of the taiga" % sp)


## Regions far enough north to be mixed forest and taiga, made on a world of its own.
static func _generated(t) -> void:
	var w := VoxelWorld.new()
	w.set_span(16, 32, 16, 16)
	w.generate((t.world as VoxelWorld).world_seed, true, [Vector3(100, 0, 100)])
	var start_larch := 0
	for e in w.generated_entities:
		if e["type"] == "tree" and e["species"] == "larch":
			start_larch += 1
	t.check(start_larch == 0, "the start regions grow no larch")
	# Well into the mixed forest (about six tenths of the way to the taiga,
	# where conifers outnumber the oaks), and past the taiga's edge.
	var mixed_z := WorldGenerator.z_of_latitude(WorldGenerator.MIXED_FROM_DEG)
	var taiga_z := WorldGenerator.z_of_latitude(WorldGenerator.TAIGA_FROM_DEG)
	var mixed := _region_counts(w, Vector3(200, 0, lerpf(mixed_z, taiga_z, 0.6)))
	var taiga := _region_counts(w, _forest_spot(w, taiga_z - 1400.0, "taiga"))
	var mt: Dictionary = mixed["trees"]
	var tt: Dictionary = taiga["trees"]
	var tp: Dictionary = taiga["plants"]
	print("   mixed forest trees ", mt, "; taiga trees ", tt)
	t.check(int(mt.get("oak", 0)) > 20 and int(mt.get("oak", 0)) * 3 < int(mt.get("pine", 0)) + int(mt.get("spruce", 0)), "the mixed forest still has oaks, among more pines and spruces")
	t.check(int(mt.get("larch", 0)) == 0, "no larch in the mixed forest")
	for sp in ["oak", "elm", "yew", "beech", "linden"]:
		t.check(int(tt.get(sp, 0)) == 0, "no %s in the taiga" % sp)
	# Spruce, pine, birch and larch each make woods of their own (Woodlands,
	# Kyle, 2026-12-28), so the shares are counted over many places, not one region.
	var all := _taiga_shares(w)
	print("   taiga trees over 2,000 places ", all)
	t.check(int(all["spruce"]) > int(all["pine"]) and int(all["pine"]) > int(all["birch"]) and int(all["birch"]) > int(all["larch"]), "the taiga is spruce, then pine, then birch, then larch (%s)" % str(all))
	t.check(int(tt.get("larch", 0)) > 50 and int(tt.get("birch", 0)) > 50, "larch and birch grow among them")
	for sp in ["lingonberry", "bilberry", "reindeer_lichen", "cloudberry"]:
		t.check(int(tp.get(sp, 0)) > 20, "%s grows in the taiga (%d)" % [sp, int(tp.get(sp, 0))])
	for sp in ["wild_einkorn", "wild_barley", "blackberry"]:
		t.check(int(tp.get(sp, 0)) == 0, "no %s in the taiga" % sp)
	var mp: Dictionary = mixed["plants"]
	t.check(int(mp.get("lingonberry", 0)) == 0 and int(mp.get("cloudberry", 0)) == 0, "the taiga's own plants keep to the taiga")
	w.free()


## The species the taiga's ground picks (Woodlands), five trees at each of 2,000 places.
static func _taiga_shares(w: VoxelWorld) -> Dictionary:
	var gen := w.gen
	var n := gen._noises()
	var geo := Geology.noises(gen.seed)
	var out := {}
	for i in 2000:
		var x := (i % 50) * 400.0 - 10000.0
		var z := -16000.0 - int(i / 50.0) * 400.0
		var y := WorldGenerator.natural_height(x, z, n["large"], n["detail"], n["hills"], n["ridge"], Basins.tilt_at(x, z, gen.seed), n["mount"])
		var kw := Woodlands.weights(x, z, y, gen.seed, n, geo, 1.0)
		for j in 5:
			var sp := Woodlands.species(kw, (j + 0.5) / 5.0, WorldGenerator.hash3(i, j, 3, 1), true)
			out[sp] = int(out.get(sp, 0)) + 1
	return out


## The middle of the region near (200, z) with the most of `biome`: so far
## north open plains and hills lie among the forest, and a region of those
## has none of its trees to count.
static func _forest_spot(w: VoxelWorld, z: float, biome: String) -> Vector3:
	var R := float(WorldGenerator.REGION)
	var rz := floorf(z / R)
	var best := Vector3(200, 0, z)
	var most := -1
	for rx in [0, 1, -1, 2, -2, 3]:
		var n := 0
		for i in 25:
			if w.gen.biome_at((rx + (i % 5 + 0.5) / 5.0) * R, (rz + (i / 5 + 0.5) / 5.0) * R) == biome:
				n += 1
		if n > most:
			most = n
			best = Vector3((rx + 0.5) * R, 0, (rz + 0.5) * R)
	return best


static func _region_counts(w: VoxelWorld, at: Vector3) -> Dictionary:
	w.ensure_regions_near([at], 10.0)
	var region := Vector2i(floori(at.x / WorldGenerator.REGION), floori(at.z / WorldGenerator.REGION))
	var trees := {}
	var plants := {}
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if floori(p.z / WorldGenerator.REGION) != region.y or floori(p.x / WorldGenerator.REGION) != region.x:
			continue
		if e["type"] == "tree":
			trees[e["species"]] = int(trees.get(e["species"], 0)) + 1
		elif e["type"] == "plant":
			plants[e["species"]] = int(plants.get(e["species"], 0)) + 1
	return {"trees": trees, "plants": plants}


## The taiga's animals (asked for by Kyle, 2026-12-24; Block, question 2507:
## each biome brings only its own): elk, lynx and capercaillie, kept to the
## northern mixed forest and the taiga.
static func _animals(t, a: GameAuthority) -> void:
	var tp := WorldGenerator.nearest_taiga(a.world, Vector2(100, 100))
	t.check(tp.x != INF and Wind.biome_at(a.world, tp.x, tp.y) == "taiga" and tp.y < WorldGenerator.z_of_latitude(WorldGenerator.TAIGA_FROM_DEG) + 400.0, "the F6 jump finds taiga north of the start, in the far band (%s)" % tp)
	var north: Array = ["mixed_forest", "taiga"]
	t.check(Animals.in_biome(north, "taiga") and Animals.in_biome(north, "mixed_forest") and not Animals.in_biome(north, "forest")
		and Animals.in_biome("wildwood", "wildwood") and not Animals.in_biome("wildwood", "taiga"), "a species' biome can be one name or a list")
	var site: Vector3 = a.players[1]["pos"]
	for sp in ["elk", "lynx", "capercaillie"]:
		var s: Dictionary = Animals.spec(sp)
		t.check(not s.is_empty() and s.get("biome", "") is Array and (s["biome"] as Array) == north and str(s["habitat"]) == "forest", "the %s lives in the northern forests" % sp)
		var none := true
		for i in 30:
			var ang := float(i) * 0.7
			if Animals.habitat_spot(a, sp, site.x + cos(ang) * (10.0 + i), site.z + sin(ang) * (10.0 + i)) != null:
				none = false
		t.check(none, "no ground on the first map suits a %s" % sp)
		var alive := AnimalModels.build({"type": "animal", "species": sp, "id": 3})
		t.check(alive is AnimalRig and alive.find_children("*", "MeshInstance3D", true, false).size() > 10, "the %s has its model" % sp)
		alive.free()
		var dead := AnimalModels.build({"type": "carcass", "species": sp, "id": 4, "step": 0})
		t.check(dead != null, "the %s leaves a carcass to draw" % sp)
		dead.free()
		t.check(not WildStocks.group_of(sp).is_empty(), "the %s has a stock that hunting thins" % sp)
		t.check(Animals.cfg("footprints")["walkers"].has(sp), "the %s leaves tracks" % sp)
	var elk: Dictionary = Animals.spec("elk")
	var deer: Dictionary = Animals.spec("red_deer")
	t.check(float(elk["hp"]) > 2.0 * float(deer["hp"]) and bool(elk.get("charge", false)) and float(elk["charge_m"]) == 0.0,
		"the elk is far tougher than a red deer, and turns only on a hunter who wounds it")
	var steps: Array = Animals.cfg("carcass")["elk"]["steps"]
	var deer_steps: Array = Animals.cfg("carcass")["red_deer"]["steps"]
	t.check(str(steps[0]["gives"][0][0]) == "elk_hide" and int(steps[2]["gives"][0][1]) >= 2 * int(deer_steps[2]["gives"][0][1]), "an elk gives its hide and twice a red deer's meat")
	for id in ["elk_hide", "elk_hide_scraped", "elk_hide_bare", "elk_rawhide", "lynx_pelt", "lynx_pelt_scraped", "lynx_pelt_brained", "lynx_fur", "lynx_rawhide"]:
		t.check(not GameData.item(id).is_empty(), "%s is an item" % id)
	for rid in ["scrape_elk", "dehair_elk", "brain_tan_bare_elk", "thong_elk", "scrape_lynx", "brain_tan_lynx", "thong_lynx", "fur_cloak_lynx", "fur_hat_lynx"]:
		t.check(not GameData.recipe(rid).is_empty(), "%s is a recipe" % rid)
	t.check(str(Animals.cfg("carcass")["lynx"]["steps"][0]["gives"][0][0]) == "lynx_pelt" and GameData.item("lynx_pelt_brained")["smokes_into"] == "lynx_fur", "a lynx gives a pelt that tans into fur")
	t.check(float(GameData.material("lynx_hide")["traits"]["warmth"]) > float(GameData.material("fox_hide")["traits"]["warmth"]), "lynx fur is warmer than fox")
	var cap: Array = Animals.cfg("carcass")["capercaillie"]["steps"]
	var grouse: Array = Animals.cfg("carcass")["grouse"]["steps"]
	t.check(int(cap[2]["gives"][0][1]) == 2 * int(grouse[2]["gives"][0][1]) and Animals.spec("capercaillie").has("lays"), "a capercaillie gives twice a grouse's meat, and lays eggs")
