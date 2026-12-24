extends RefCounted
## Smoke checks for the northern mixed forest and the taiga (Block's biome
## list, number 4; asked for by Kyle, 2026-12-24; first draft): where they
## lie (none of it in the first map, question 2502), their edges blending
## (question 2508), the larch (shape, season look, wood), the taiga's ground
## plants and what they give, and the trees and plants a far-north region
## generates. Kept in its own file; run from smoke_test.gd with `t` = the
## smoke test. Sets up what it needs itself, so it passes run alone (--only).


static func run(t) -> void:
	print("-- northern mixed forest and taiga")
	_where(t)
	_larch(t)
	_data(t)
	_generated(t)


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
	for x in range(-600, 1700, 100):
		mixed = minf(mixed, WorldGenerator.mixed_north(x, -1500.0, forest))
		none = maxf(none, WorldGenerator.taiga(x, -1500.0, forest))
		taiga = minf(taiga, WorldGenerator.taiga(x, -3500.0, forest))
	t.check(mixed == 1.0 and none == 0.0, "about 2 km north it is all mixed forest and none of it taiga")
	t.check(taiga == 1.0, "about 4 km north it is all taiga")
	var edge := false
	for z in range(-3200, -2000, 4):
		var v := WorldGenerator.taiga(300.0, float(z), forest)
		if v > 0.1 and v < 0.9:
			edge = true
	t.check(edge, "the taiga's edge blends over a band (question 2508)")
	t.check(w.gen.biome_at(512.0, 512.0) == "lowland_forest" or w.gen.biome_at(512.0, 512.0) != "taiga", "the start is not taiga")
	t.check(Surroundings.BIOME_NAMES.has("taiga") and Surroundings.BIOME_NAMES.has("mixed_forest"), "both have a name in the Surroundings panel")
	var seen := {}
	var agree := true
	for z in range(-4000, -400, 97):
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
	w.set_span(16, 16, 16, 16)
	w.generate((t.world as VoxelWorld).world_seed, true, [Vector3(100, 0, 100)])
	var start_larch := 0
	for e in w.generated_entities:
		if e["type"] == "tree" and e["species"] == "larch":
			start_larch += 1
	t.check(start_larch == 0, "the start regions grow no larch")
	var mixed := _region_counts(w, Vector3(200, 0, -1700))
	var taiga := _region_counts(w, Vector3(200, 0, -3300))
	var mt: Dictionary = mixed["trees"]
	var tt: Dictionary = taiga["trees"]
	var tp: Dictionary = taiga["plants"]
	print("   mixed forest trees ", mt, "; taiga trees ", tt)
	t.check(int(mt.get("oak", 0)) > 20 and int(mt.get("oak", 0)) * 3 < int(mt.get("pine", 0)) + int(mt.get("spruce", 0)), "the mixed forest still has oaks, among more pines and spruces")
	t.check(int(mt.get("larch", 0)) == 0, "no larch in the mixed forest")
	for sp in ["oak", "elm", "yew", "beech", "linden"]:
		t.check(int(tt.get(sp, 0)) == 0, "no %s in the taiga" % sp)
	t.check(int(tt.get("spruce", 0)) > int(tt.get("pine", 0)) and int(tt.get("pine", 0)) > int(tt.get("larch", 0)), "the taiga is spruce, then pine, then larch (%s)" % str(tt))
	t.check(int(tt.get("larch", 0)) > 50 and int(tt.get("birch", 0)) > 50, "larch and birch grow among them")
	for sp in ["lingonberry", "bilberry", "reindeer_lichen", "cloudberry"]:
		t.check(int(tp.get(sp, 0)) > 20, "%s grows in the taiga (%d)" % [sp, int(tp.get(sp, 0))])
	for sp in ["wild_einkorn", "wild_barley", "blackberry"]:
		t.check(int(tp.get(sp, 0)) == 0, "no %s in the taiga" % sp)
	var mp: Dictionary = mixed["plants"]
	t.check(int(mp.get("lingonberry", 0)) == 0 and int(mp.get("cloudberry", 0)) == 0, "the taiga's own plants keep to the taiga")
	w.free()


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
