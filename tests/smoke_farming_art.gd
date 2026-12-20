extends RefCounted
## Smoke checks for Block's farming art pack (farming_assets_v01): the crop,
## item and hoe models named in data/textures.json "models" load as meshes,
## and the 64 px tilled soil and icons are in place. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- farming art pack: crop, item and hoe models")
	var bad: Array[String] = []
	var n := 0
	for sp in ["wild_einkorn", "wild_barley"]:
		for st in ["young", "mature", "ripe"]:
			var m := BlockTextures.model("plant.%s_%s" % [sp, st])
			if m.is_empty() or (m["near"] as Array).size() != 2 or (m["far"] as Array).size() != 2:
				bad.append("%s_%s" % [sp, st])
				continue
			for lod in ["near", "far"]:
				for p in m[lod]:
					n += 1
					if not str(p).begins_with(VoxelItems.PATH) or ModelMeshes.mesh(str(p)) == null:
						bad.append(str(p))
	t.check(bad.is_empty() and n == 24, "both wild cereals have two voxel models per stage (question 701), all loading (%s)" % ", ".join(bad))
	var items := ["barley_ears", "barley_grain", "dandelion_seed", "einkorn_ears", "einkorn_grain", "grain_flatbread", "grain_flour", "grain_gruel", "nettle_seed"]
	bad.clear()
	for it in items:
		# Voxel models since question 700 (the pack files are deleted).
		if not BlockTextures.model("item." + it).is_empty() or VoxelItems.mesh(it) == null:
			bad.append(it)
	t.check(bad.is_empty(), "the farming items have voxel ground models that load (%s)" % ", ".join(bad))
	var hoe := HeldModels.build("wooden_hoe", func(_k): return StandardMaterial3D.new())
	var mi := ModelMeshes.first_mesh_instance(hoe) if hoe != null else null
	t.check(mi != null and mi.mesh.get_aabb().size.y > 1.0, "the held wooden hoe is the pack's model")
	if hoe != null:
		hoe.free()
	t.check(BlockTextures.model("plant.oak_acorns_mature").is_empty() and BlockTextures.model("item.limestone_rubble").is_empty(),
		"plants and items without a model keep their sprites and shapes")
	var img: Image = load("res://assets/textures/blocks/tilled_soil_1.png")
	t.check(img != null and img.get_width() == 64 and BlockTextures.icon("einkorn_ears") != null, "tilled soil stays 64 px and the pack's icons load")
