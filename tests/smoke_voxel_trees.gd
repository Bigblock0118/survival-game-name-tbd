extends RefCounted
## Smoke checks for the voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md):
## every species has them, on the voxel grid, standing on the ground, lighter
## further off, with far views; they take a tree's height and radius, follow
## the season, are cut and fall from the standing mesh, and hand over by the
## Tree detail option.


static func run(t) -> void:
	print("-- voxel trees")
	_models(t)
	_views(t)


static func _models(t) -> void:
	var bad: Array[String] = []
	var off_grid := 0
	var total := 0
	for sp: String in TreeLogic.SPECIES:
		if VoxelTrees.model_key(sp, 1) == "" or VoxelTrees.look(sp).is_empty():
			bad.append(sp + ": no voxel tree or colours")
			continue
		var n := 0
		while not BlockTextures.model("tree.%s~%d" % [sp, n]).is_empty():
			var m := BlockTextures.model("tree.%s~%d" % [sp, n])
			n += 1
			var tris := []
			for lod in ["near", "far"]:
				var path := str((m[lod] as Array)[0])
				var mesh := ModelMeshes.merged(path) as ArrayMesh
				if mesh == null or mesh.surface_get_name(0) != "trunk" or mesh.surface_get_name(mesh.get_surface_count() - 1) != "leaf":
					bad.append(path)
					continue
				var c := 0
				for s in mesh.get_surface_count():
					c += mesh.surface_get_array_index_len(s) / 3
					if not mesh.surface_get_material(s) is ShaderMaterial or mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES == 0:
						bad.append(path + ": material or packing")
				tris.append(c)
				var ab := mesh.get_aabb()
				if ab.position.y > 0.05 or ab.end.y < 5.0:
					bad.append("%s stands %s" % [path, ab])
				# The low trunk's corners lie on the 10 cm grid.
				for v in VoxelTrees.trunk_points(path).slice(0, 200):
					var g := v / VoxelTrees.CELL_M
					if (g - g.round()).length() > 0.03:
						off_grid += 1
			total += int(tris[0]) + int(tris[1]) if tris.size() == 2 else 0
			if tris.size() < 2 or tris[1] > tris[0] * 0.5:
				bad.append("%s %d: the lighter copy isn't lighter %s" % [sp, n, tris])
			var imp: Dictionary = m.get("impostor", {})
			for k in ["albedo", "normal", "bare"]:
				if k == "bare" and SeasonLook.leaf_params(sp).is_empty():
					continue
				var img: Image = (load(String(imp[k])) as Texture2D).get_image() if imp.has(k) else null
				if img == null or not img.is_compressed() or not img.has_mipmaps():
					bad.append("%s far view %s" % [sp, k])
	t.check(bad.is_empty(), "every tree species has voxel trees, a full and a lighter one, on the ground, with compressed far views (%s)" % ", ".join(bad.slice(0, 5)))
	t.check(off_grid == 0, "their trunks are made of 10 cm cells (%d corners off the grid)" % off_grid)
	t.check(total < 6000000, "all of them together stay under 6 million triangles (%d)" % total)
	var used := {}
	for id in 20:
		used[VoxelTrees.model_key("beech", id)] = true
	t.check(used.size() == 2 and VoxelTrees.model_key("beech", 7) == VoxelTrees.model_key("beech", 7) and VoxelTrees.model_key("no_such", 1) == "",
		"a tree's shape is picked by its id, always the same one")


static func _views(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var id := ents.add(TreeLogic.make_tree("beech", Vector3(3, 0, 2), 15.0, 0.45), false)
	var e := ents.get_entity(id)
	views.build_near_now()
	var parts := views.tile_parts(EntityViews.tile_of(Vector3(3, 0, 2)))
	var key := TreeBark.pack_key(e)
	t.check(int(parts.get(EntityViews.IMPOSTOR_PREFIX + key.trim_prefix("tree."), 0)) == 1 and not parts.has("trunks"),
		"a beech is drawn by its own shape's far view in the tiles (%s)" % ", ".join(PackedStringArray(parts.keys())))
	var m := TreeBark.pack(e)
	var near := str((m["near"] as Array)[0])
	var far := str((m["far"] as Array)[0])
	var xf := TreeBark.model_xf(e)
	t.check(absf(xf.basis.get_scale().y * ModelMeshes.merged(near).get_aabb().end.y - 15.0) < 0.05, "it stands as tall as the tree")
	var s := TreeBark.surface_at(e, 1.0)
	t.check(not s.is_empty() and absf(float(s["r"]) - 0.45) < 0.12, "its trunk is as thick as the tree's (%.2f m for 0.45)" % float(s.get("r", 0.0)))
	# Drawn from the mesh itself, not a copy, faded by the distance option.
	var mesh := views._faded_tree_mesh(near)
	t.check(mesh == ModelMeshes.merged(near), "the drawn tree is the model's own mesh, not a second copy in video memory")
	var far_mat := views._faded_tree_mesh(far).surface_get_material(0) as ShaderMaterial
	var near_mat := mesh.surface_get_material(0) as ShaderMaterial
	var imp_mat: ShaderMaterial = views._impostor_look(key.trim_prefix("tree."))["material"]
	var ok := true
	for want in [[60.0, 25.0], [30.0, 12.5]]:
		views.set_tree_distance(want[0])
		var f_out: Vector2 = far_mat.get_shader_parameter("fade_out")
		ok = ok and is_equal_approx(f_out.y, want[1]) and f_out.is_equal_approx(imp_mat.get_shader_parameter("fade_in")) \
			and (near_mat.get_shader_parameter("fade_out") as Vector2).is_equal_approx(far_mat.get_shader_parameter("fade_in"))
	t.check(ok, "full, lighter and far trees hand over at the same distances, 25 m and 12.5 m on Low")
	views.set_tree_distance(60.0)
	var leaf := mesh.surface_get_material(mesh.get_surface_count() - 1) as ShaderMaterial
	var spruce := ModelMeshes.merged(str((BlockTextures.model("tree.spruce~0")["near"] as Array)[0]))
	var needles := spruce.surface_get_material(spruce.get_surface_count() - 1) as ShaderMaterial
	t.check(leaf.get_shader_parameter("deciduous") == true and leaf.get_shader_parameter("autumn_col") == SeasonLook.leaf_params("beech")["autumn_col"]
		and needles.get_shader_parameter("deciduous") != true and needles.get_shader_parameter("shoots") == true,
		"a beech's leaves turn and fall, a spruce keeps its needles and shows spring shoots")
	# The cut and the fall.
	var prof := views._trunk_profile(id, e)
	var widest := 0.0
	for r in prof:
		widest = maxf(widest, r)
	t.check(prof.size() == 64 and widest > 0.35 and widest < 0.9, "a cut is shaped to the drawn trunk (%.2f m)" % widest)
	var path := views._tree_model_path(e)
	var trunk := VoxelTrees.fall_piece(path, true, 0.4, e["pos"])
	var crown := VoxelTrees.fall_piece(path, false, 0.4, e["pos"])
	var shown := []
	for piece in [trunk, crown]:
		var names := []
		for i in (piece.mesh as ArrayMesh).get_surface_count():
			if (piece.get_surface_override_material(i) as ShaderMaterial).get_shader_parameter("hidden") != true:
				names.append((piece.mesh as ArrayMesh).surface_get_name(i))
		shown.append(names)
	t.check(trunk.mesh == ModelMeshes.merged(near) or trunk.mesh == ModelMeshes.merged(far), "a felled tree falls as the standing mesh, not a copy cut from it")
	t.check(shown[0] == ["trunk"] and not (shown[1] as Array).has("trunk") and (shown[1] as Array).has("leaf"), "its trunk and its crown are separate pieces, so the trunk can go when the log shows (%s)" % str(shown))
	trunk.free()
	crown.free()
	views.queue_free()
	ents.queue_free()
