extends RefCounted
## Smoke checks for the voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md):
## every species has them, on the voxel grid, standing on the ground, lighter
## further off, with far views; they take a tree's height and radius, follow
## the season, are cut and fall from the standing mesh, and hand over by the
## Tree detail option. The card trees (Block, 2026-12-28;
## docs/design/card-trees.md) are drawn in their place and held to the same.


static func run(t) -> void:
	print("-- voxel trees")
	_models(t)
	_cards(t)
	_branches(t)
	_views(t)
	_sooner(t)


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


## Every species has card shapes, drawn instead of the voxel ones: the same
## surfaces, on the ground, a lighter copy, far views, and far fewer triangles.
static func _cards(t) -> void:
	var bad: Array[String] = []
	var most := 0
	for sp: String in TreeLogic.SPECIES:
		if not CardTrees.is_card_key(VoxelTrees.model_key(sp, 1)) or CardTrees.look(sp).is_empty():
			bad.append(sp + ": no card tree or bark colours")
			continue
		var n := 0
		while not BlockTextures.model("tree.%s~c%d" % [sp, n]).is_empty():
			var key := "tree.%s~c%d" % [sp, n]
			var m := BlockTextures.model(key)
			n += 1
			var tris := []
			for lod in ["near", "far"]:
				var path := str((m[lod] as Array)[0])
				var mesh := ModelMeshes.merged(path) as ArrayMesh
				if mesh == null or mesh.get_surface_count() != 3 or mesh.surface_get_name(0) != "trunk" or mesh.surface_get_name(2) != "leaf":
					bad.append(path)
					continue
				var c := 0
				for s in 3:
					c += mesh.surface_get_array_index_len(s) / 3
					var mat := mesh.surface_get_material(s) as ShaderMaterial
					if mat == null or mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES == 0 \
							or (mat.get_shader_parameter("leaf_tex" if s == 2 else "bark_tex") == null):
						bad.append(path + ": material, picture or packing")
				tris.append(c)
				var ab := mesh.get_aabb()
				if ab.position.y > 0.05 or ab.end.y < 5.0:
					bad.append("%s stands %s" % [path, ab])
			if tris.size() < 2 or tris[1] > tris[0] * 0.5:
				bad.append("%s: the lighter copy isn't lighter %s" % [key, tris])
			else:
				most = maxi(most, tris[0])
			var imp: Dictionary = m.get("impostor", {})
			for k in ["albedo", "normal", "bare"]:
				if k == "bare" and SeasonLook.leaf_params(sp).is_empty():
					continue
				var img: Image = (load(String(imp[k])) as Texture2D).get_image() if imp.has(k) else null
				if img == null or not img.is_compressed() or not img.has_mipmaps():
					bad.append("%s far view %s" % [key, k])
		if n != 2:
			bad.append("%s: %d shapes" % [sp, n])
	t.check(bad.is_empty(), "every tree species is drawn as card trees, two shapes, a full and a lighter one, with far views (%s)" % ", ".join(bad.slice(0, 5)))
	t.check(most > 0 and most < 8000, "no card tree is over 8,000 triangles (%d)" % most)


## Real branches between the trunk and the leaves, and a trunk that narrows
## evenly however thick the tree (both asked for by Kyle, 2026-12-28).
static func _branches(t) -> void:
	var bare: Array[String] = []
	var bulge: Array[String] = []
	for key in BlockTextures.model_keys():
		if not (String(key).begins_with("tree.") and String(key).contains("~")):
			continue
		var m := BlockTextures.model(String(key))
		var path := str((m["near"] as Array)[0])
		var mesh := ModelMeshes.merged(path) as ArrayMesh
		var tr := TreeGirth.trunk_of(path)
		var c: Vector2 = tr["c"]
		var top := mesh.get_aabb().end.y
		var out := {}   # tenths of the height with wood well clear of the trunk
		for s in mesh.get_surface_count():
			if mesh.surface_get_name(s) == "branch":
				for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if Vector2(v.x, v.z).distance_to(c) > 1.0:
						out[int(v.y / top * 10.0)] = true
		if out.size() < 4:
			bare.append("%s %s" % [key, out.keys()])
		# The widest trunk adds less and less going up, never dropping off.
		var girth: Array = m["girth"]
		var r := float(tr["r"])
		var last := -1.0
		for i in 13:
			var y := top * 0.05 * i
			var add := TreeGirth.push(Vector3(c.x + r, y, c.y), c, r, 1.75, girth[0], girth[1]).x - c.x - r
			if last >= 0.0 and last - add > r * 0.12:
				bulge.append("%s at %.1f m" % [key, y])
			last = add
	t.check(bare.is_empty(), "every voxel tree has branches out from its trunk at several heights (%s)" % ", ".join(bare))
	t.check(bulge.is_empty(), "a thick trunk narrows evenly, with no shoulder (%s)" % ", ".join(bulge.slice(0, 4)))


## Trees come in at once (Kyle, 2026-12-28: "trees are slow"): every close
## one in one pass, and the far ones ahead of the rest of their tiles.
static func _sooner(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	var at := Node3D.new()
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	t.get_root().add_child(at)
	at.position = Vector3(0, 1.7, 0)
	views.focus_node = at
	var n := 0
	for sp: String in TreeLogic.SPECIES:
		for r in [0.2, 0.45]:
			ents.add(TreeLogic.make_tree(sp, Vector3(-14 + n % 6 * 5, 0, -12 + n / 6 * 5), 13.0, r), false)
			n += 1
	views._focus = at.position
	views._rebuild_models()
	var drawn := 0
	var seen := {}
	for e in ents.within_xz(at.position, 20.0, ["tree"]):
		var m := TreeBark.pack(e)
		seen[views._girth_path(e, m, str((m["far"] as Array)[0]), TreeBark.model_xf(e))] = true
	for mp in seen:
		drawn += 1 if views._model_nodes.count(String(mp)) > 0 else 0
	t.check(seen.size() > 15 and drawn == seen.size(), "every tree close by is drawn in one pass (%d of %d kinds and thicknesses)" % [drawn, seen.size()])
	# Tiles out at 200 m, full of plants: their trees are there first.
	for i in 6:
		ents.add(TreeLogic.make_tree("beech", Vector3(200, 0, i * 64 - 150), 15.0, 0.3), false)
	views._dirty_tiles.clear()
	var want := []
	for i in 6:
		want.append(EntityViews.tile_of(Vector3(200, 0, i * 64 - 150)))
	var first := views._trees_first(want, 1000000)
	var ok := first
	for k in want:
		ok = ok and views.tile_parts(k).size() == 1 and not views._tiles.has(k)
	t.check(ok and not views._trees_first(want, 1000000), "far trees are drawn before the rest of their tiles, once")
	views._free_tile(want[0])
	t.check(views.tile_parts(want[0]).is_empty(), "and go when the tile does")
	at.queue_free()
	views.queue_free()
	ents.queue_free()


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
		# Each next look is whole before the one before starts to go, or the
		# sky shows through the crown where their shapes differ.
		var far_in: Vector2 = imp_mat.get_shader_parameter("fade_in")
		var light_in: Vector2 = far_mat.get_shader_parameter("fade_in")
		ok = ok and is_equal_approx(f_out.y, want[1]) and is_equal_approx(far_in.y, f_out.x) \
			and is_equal_approx(light_in.y, (near_mat.get_shader_parameter("fade_out") as Vector2).x) and light_in.x < light_in.y and far_in.x < far_in.y
	t.check(ok, "full, lighter and far trees overlap as they hand over, out to 25 m and 12.5 m on Low")
	t.check(float(imp_mat.get_shader_parameter("sway")) == 1.0 and is_equal_approx(float(imp_mat.get_shader_parameter("specular_v")), 0.1)
		and is_equal_approx(float(imp_mat.get_shader_parameter("shade")), float(VoxelTrees.far_shade(key.trim_prefix("tree.")))),
		"the far view sways with the model and takes its matt light and brightness")
	var bending := true
	for code_of in [VoxelTrees.SHADER, VoxelTrees.OPEN_SHADER, CardTrees.SHADER, CardTrees.OPEN_SHADER, CardTrees.LEAF_SHADER, "res://scripts/entities/tree_impostor.gdshader"]:
		var names: Array = (load(code_of) as Shader).get_shader_uniform_list().map(func(u): return String(u["name"]))
		var src := FileAccess.get_file_as_string(code_of)
		if code_of != "res://scripts/entities/tree_impostor.gdshader":
			src = FileAccess.get_file_as_string("res://scripts/entities/voxel_tree.gdshaderinc")
		bending = bending and src.contains("tree_wind.gdshaderinc") and src.contains("tree_sway(") and not names.is_empty()
	t.check(bending, "the voxel and card tree shaders and the far view bend in the wind, and compile")
	views.set_tree_distance(60.0)
	# Right by the camera the lighter copy is there too, only for its shadow.
	views.shadows = true
	views._focus = Vector3(3, 1.7, 4)
	views._rebuild_models()
	var throws := {}
	for mp in views._model_mmis:
		var mmi := views._model_mmis[mp] as MultiMeshInstance3D
		if mmi != null and views._model_nodes.count(String(mp)) > 0:
			throws[TreeGirth.base_of(String(mp))] = mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	t.check(throws.get(near) == false and throws.get(far) == true and far_mat.get_shader_parameter("light_copy") == true
		and near_mat.get_shader_parameter("light_copy") != true, "a tree close by throws its shadow from the lighter copy (%s)" % str(throws))
	views.set_shadows(true)
	t.check((views._model_mmis[views._girth_path(e, m, near, xf)] as MultiMeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"and still does after the Shadows option is set")
	var leaf := mesh.surface_get_material(mesh.get_surface_count() - 1) as ShaderMaterial
	var spruce := ModelMeshes.merged(str((BlockTextures.model(VoxelTrees.model_key("spruce", 0))["near"] as Array)[0]))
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
