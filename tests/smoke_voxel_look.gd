extends RefCounted
## Smoke checks for Block's 2026-12-18 art fixes: items whose voxel icon has
## no model lie in the world as the same box model (VoxelItems), and young
## animals have their own look instead of a shrunk adult's (no tusks on a
## piglet, no horns on a lamb, no drake plumage on a duckling). Own file; run
## from smoke_test.gd with `t` = the smoke test.


static func _has_named(n: Node, part: String) -> bool:
	return n.find_child(part, true, false) != null


static func _count_mats(n: Node, colour: Color) -> int:
	# Parts drawn in surface.pix tinted to this colour (AnimalModels._part).
	var want := colour * (AnimalModels.SEEN / AnimalModels.PIX_MEAN)
	var k := 0
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).material_override as ShaderMaterial
		if m == null:
			continue
		var tint: Color = m.get_shader_parameter("tint")
		if tint.is_equal_approx(Color(want.r, want.g, want.b, 1.0)):
			k += 1
	return k


static func run(t) -> void:
	print("-- voxel ground items and young animals")
	var bad: Array[String] = []
	var ids := VoxelItems.ids()
	var boxed := 0
	for id in ids:
		var cells := VoxelItems.is_voxelized(id)
		if not cells and not GameData.items().has(id):
			bad.append(id + " (no such item)")
			continue
		var m := VoxelItems.mesh(id)
		if m == null or m.get_surface_count() == 0:
			bad.append(id)
			continue
		if cells:
			continue  # voxelized pack models keep the pack model's own frame (and its "lie")
		boxed += 1
		var b := m.get_aabb()
		if b.position.y < -0.001 or b.size.y <= 0.0 or absf(b.get_center().x) > 0.02 or absf(b.get_center().z) > 0.02:
			bad.append(id + " (not standing centred on the ground)")
	t.check(boxed >= 53 and bad.is_empty(), "%d voxel-icon items have their box model, centred on the ground (%s)" % [boxed, ", ".join(bad)])
	var want := ["clay_lamp", "pot_lid", "water_jar", "spindle_whorl", "loom_weight", "clay_tube_hive", "kid", "lamb",
		"goat_hide", "sheepskin", "raw_wool", "manure", "compost", "compost_bin", "green_paint", "red_water_paint",
		"malachite_powder", "shale_slab", "grass_rain_cape", "tool_rack", "log_pail", "dugout_trough",
		"clay_pot", "clay_bowl", "storage_jar", "unfired_jar", "potsherd", "grog", "bark_box", "bark_container",
		"map_stone", "map_bark", "map_slab", "map_bound", "cattail_root", "cattail_root_roasted", "cattail_root_boiled"]
	var missing: Array[String] = []
	for id in want:
		if not VoxelItems.has_model(id):
			missing.append(id)
	t.check(missing.is_empty(), "pottery, hides, husbandry, paints, capes, racks and woodwork lie as their voxel models (%s)" % ", ".join(missing))
	# A ground item near the camera draws through the voxel model.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var iid := ents.add({"type": "item", "item": "clay_lamp", "count": 1, "pos": Vector3(0.5, 0, 0.5), "q": 50.0}, false)
	views._focus = Vector3(0.5, 0, 0.5)
	t.check(views._model_path(ents.get_entity(iid), Vector3(0.5, 0, 0.5)) == VoxelItems.PATH + "clay_lamp",
		"a clay lamp on the ground near the camera is drawn as its voxel model")
	views.queue_free()
	ents.queue_free()
	# Young animals.
	var adult_boar := AnimalModels.build({"type": "animal", "species": "boar"})
	var piglet := AnimalModels.build({"type": "animal", "species": "boar", "young": true})
	var tusks_a := _count_mats(adult_boar, AnimalModels.TUSK)
	var tusks_p := _count_mats(piglet, AnimalModels.TUSK)
	t.check(tusks_a == 2 and tusks_p == 0 and _count_mats(piglet, Color(0.78, 0.64, 0.44)) >= 6,
		"a piglet has stripes and no tusks (adult tusks %d, piglet %d)" % [tusks_a, tusks_p])
	var ram := AnimalModels.build({"type": "animal", "species": "sheep"})
	var lamb := AnimalModels.build({"type": "animal", "species": "sheep", "young": true})
	var kid := AnimalModels.build({"type": "animal", "species": "goat", "young": true})
	t.check(_has_named(ram, "Horn") and not _has_named(lamb, "Horn") and not _has_named(kid, "Horn"),
		"lambs and kids have no horns (a kid shows only buds)")
	var drake := AnimalModels.build({"type": "animal", "species": "duck"})
	var duckling := AnimalModels.build({"type": "animal", "species": "duck", "young": true})
	var green: Color = AnimalModels.LOOK["duck"]["head"]
	t.check(_count_mats(drake, green) >= 2 and _count_mats(duckling, green) == 0 and duckling.find_child("Head", true, false) != null,
		"a duckling is down-covered with no drake's green head")
	var gosling := AnimalModels.build({"type": "animal", "species": "goose", "young": true})
	var pup := AnimalModels.build({"type": "animal", "species": "wolf", "young": true})
	var pup_head := pup.find_child("Head", true, false) as Node3D
	t.check(gosling != null and gosling.find_child("Leg", true, false) != null and pup_head != null and pup_head.scale.x > 1.2,
		"goslings and wolf pups have their young look (big head)")
	var dead_young := AnimalModels.build({"type": "carcass", "species": "boar", "young": true})
	t.check(_count_mats(dead_young, AnimalModels.TUSK) == 2, "a carcass keeps the adult look")
	for n in [adult_boar, piglet, ram, lamb, kid, drake, duckling, gosling, pup, dead_young]:
		(n as Node).free()
