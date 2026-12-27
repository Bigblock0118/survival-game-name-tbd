extends RefCounted
## Smoke checks for the river floodplain (Block's biome list, number 6;
## started by Kyle, 2026-12-23; first draft): none of it in the first map
## (question 2502), a region beside a basin river with a flat plain of deep
## silt, oxbow ponds that hold their water, alder carr and meadowsweet on it,
## the alder's shape and wood, meadowsweet's remedy, and the silt's soil
## traits. Kept in its own file; run from smoke_test.gd with `t` = the smoke
## test. Sets up what it needs itself, so it passes run alone (--only).

## A region of the test seed with a basin river and a wide floodplain beside it.
const REGION := Vector2i(2, 0)


static func run(t) -> void:
	print("-- river floodplain")
	_first_map(t)
	_alder(t)
	_data(t)
	_generated(t)


static func _first_map(t) -> void:
	var w: VoxelWorld = t.world
	var none := true
	for x in range(0, 1024, 3):
		for z in range(0, 1024, 3):
			if WorldGenerator.on_floodplain(w, x, z):
				none = false
	t.check(none, "no floodplain in the first map (question 2502)")
	t.check(Surroundings.BIOME_NAMES.has("floodplain"), "the floodplain has a name in the Surroundings panel")


static func _alder(t) -> void:
	t.check(TreeLogic.SPECIES.has("alder") and not bool(TreeLogic.SPECIES["alder"]["conifer"]), "alder is a broadleaf species")
	t.check(not GameData.material("alder").is_empty(), "alder has a wood material")
	for key in ["bark.", "foliage.", "card.", "endgrain."]:
		t.check(BlockTextures.entity_layer(key + "alder") >= 0, "%salder has its texture" % key)
	var tallest := 0.0
	var most := 0
	var stems_seen := {}
	for id in range(1, 40):
		var e := TreeLogic.make_tree("alder", Vector3.ZERO, 16.0, 0.3)
		e["id"] = id
		var parts: Dictionary = TreeModels.build(e)
		var clusters := (parts["clusters"] as Array).size()
		if id == 7:
			t.check((parts["trunks"] as Array).size() > 4 and clusters > 25,
				"alder builds a trunk and a full crown (%d trunk parts, %d leaf masses)" % [(parts["trunks"] as Array).size(), clusters])
			t.check(TreeModels.build(e).hash() == parts.hash(), "alder grows the same from the same id")
		most = maxi(most, clusters)
		var top := 0.0
		for c in parts["clusters"]:
			top = maxf(top, ((c as Array)[0] as Transform3D).origin.y)
		tallest = maxf(tallest, top)
		stems_seen[clusters > 70] = true
	t.check(most < 160, "an alder's crown stays within a built tree's cost (at most %d leaf masses)" % most)
	t.check(tallest > 13.0 and tallest < 19.0, "alder's crown reaches about its height (%.1f m of 16)" % tallest)
	t.check(stems_seen.size() == 2, "some alders grow as several stems from one stool")
	t.check(not SeasonLook.leaf_params("alder").is_empty(), "alder turns and drops its leaves")
	var ad: Dictionary = GameData.material("alder")["traits"]
	var oak: Dictionary = GameData.material("oak")["traits"]
	t.check(float(ad["workability"]) > float(oak["workability"]) and float(ad["hardness"]) < float(oak["hardness"]), "alder is softer and easier to work than oak")


static func _data(t) -> void:
	var ms: Dictionary = GameData.plant("meadowsweet")
	t.check(str(ms.get("where", "")) == "floodplain" and str(ms["gives"][0]["item"]) == "meadowsweet_tops", "meadowsweet grows on the floodplain and gives its tops")
	var tops := GameData.item("meadowsweet_tops")
	var tea := GameData.item("meadowsweet_tea")
	t.check(tops.has("remedy") and str(tops.get("boils_into", "")) == "meadowsweet_tea", "meadowsweet tops ease aches and boil into a tea")
	t.check(float(tea["remedy"]["eases_h"]) > float(tops["remedy"]["eases_h"]), "the tea eases aches longer than the chewed tops")
	t.check(float(tea["remedy"]["eases_h"]) < float(GameData.item("willow_tea")["remedy"]["eases_h"]), "meadowsweet is milder than willow bark")
	var c := GameData.soil_cfg()
	t.check(float(c.get("silt_nutrients", 0.0)) > 0.0, "deep silt is richer ground")


## The region beside a basin river, made on a world of its own.
static func _generated(t) -> void:
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(4, 2, 4, 2)
	w.keep_m = 10.0
	var at := Vector3((REGION.x + 0.5) * WorldGenerator.REGION, 0.0, (REGION.y + 0.5) * WorldGenerator.REGION)
	w.generate((t.world as VoxelWorld).world_seed, true, [at])
	t.check(w.gen.is_built(REGION), "the floodplain region is made")
	var x0 := REGION.x * WorldGenerator.REGION
	var z0 := REGION.y * WorldGenerator.REGION
	var plain := 0
	var flat := 0
	var still := 0
	var leaks := 0
	var silt_sum := 0.0
	var silt_n := 0
	var sides: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for z in range(z0 + 1, z0 + WorldGenerator.REGION - 1):
		for x in range(x0 + 1, x0 + WorldGenerator.REGION - 1):
			var on := WorldGenerator.on_floodplain(w, x, z)
			var ws := w.water_surface(x, z)
			if on:
				plain += 1
				var h := w.gen_height(x, z)
				var steep := false
				for d in sides:
					if absi(w.gen_height(x + d.x, z + d.y) - h) > 1 and w.water_surface(x + d.x, z + d.y) < 0:
						steep = true
				if not steep:
					flat += 1
				if (x + z) % 17 == 0:
					var tr := Soil.traits(w, x, z)
					if str(tr.get("ground", "")) == "grass":
						silt_sum += float(tr["nutrients"])
						silt_n += 1
			elif ws >= 0:
				# Water beside the plain: still water (an oxbow) that the
				# plain round it holds in.
				var by_plain := false
				for d in sides:
					if WorldGenerator.on_floodplain(w, x + d.x, z + d.y):
						by_plain = true
				if not by_plain:
					continue
				if w.flow_at(x, z) == Vector2.ZERO:
					still += 1
				for d in sides:
					var nws := w.water_surface(x + d.x, z + d.y)
					var nh := w.gen_height(x + d.x, z + d.y)
					if nws < 0 and nh >= 0 and nh < ws:
						leaks += 1
	t.check(plain > 8000, "a wide floodplain lies beside the river (%d columns)" % plain)
	t.check(flat >= plain * 0.97, "the floodplain is flat: %d of %d columns step at most a block to dry neighbours" % [flat, plain])
	t.check(still > 100, "oxbow ponds lie on the plain (%d columns of still water)" % still)
	t.check(leaks == 0, "the plain holds the oxbows' water in (%d spills)" % leaks)
	var grass := float((GameData.soil_cfg()["grounds"] as Dictionary)["grass"]["nutrients"])
	t.check(silt_n > 20 and silt_sum / silt_n > grass + 0.1, "the floodplain's silt is richer than plain grass (%.2f against %.2f)" % [silt_sum / maxf(1.0, silt_n), grass])
	var alders := 0
	var alders_off := 0
	var trees_on := 0
	var marsh := {}
	var sweet := 0
	var sweet_off := 0
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		var on := WorldGenerator.on_floodplain(w, floori(p.x), floori(p.z))
		if e["type"] == "tree":
			if on:
				trees_on += 1
			if e["species"] == "alder":
				alders += 1
				if not on:
					alders_off += 1
		elif on and e["type"] == "plant" and e["species"] in ["rushes", "reeds"]:
			for d in sides:
				var x := floori(p.x) + d.x
				var z := floori(p.z) + d.y
				if w.water_surface(x, z) >= 0 and w.flow_at(x, z) == Vector2.ZERO:
					marsh[e["species"]] = true
		elif e["type"] == "plant" and e["species"] == "meadowsweet":
			sweet += 1
			if not on:
				sweet_off += 1
	t.check(marsh.size() == 2, "reeds and rushes grow beside still oxbow water on the floodplain")
	t.check(alders > 40 and alders_off == 0, "alder carr grows on the floodplain and nowhere else (%d alders, %d off it)" % [alders, alders_off])
	t.check(alders * 2 > trees_on, "most of the floodplain's trees are alders (%d of %d)" % [alders, trees_on])
	t.check(sweet > 40 and sweet_off == 0, "meadowsweet grows on the flood meadows and nowhere else (%d, %d off it)" % [sweet, sweet_off])
	# The F6 panel's "To the nearest floodplain" finds this one from its middle.
	var found := Floodplains.nearest(w, Vector2(at.x, at.z))
	t.check(found.x != INF and WorldGenerator.on_floodplain(w, floori(found.x), floori(found.y)),
		"the F6 jump finds a floodplain from the region's middle (%s)" % found)
	w.queue_free()
