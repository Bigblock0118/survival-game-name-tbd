extends RefCounted
## Smoke checks for the video memory pass (2026-12-21): voxel meshes are
## stored indexed and packed with the same triangles, and every trunk step
## of a pack tree is drawn from one shared mesh, the shader pushing the
## trunk out by the drawing's step, while the cut and the fall read the
## moved points kept on the CPU. Own file so parallel branches don't collide
## in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- video memory: packed voxel meshes, shared tree meshes")
	# A voxel model: indexed and packed, the same triangles as six points a face.
	var cells := {}
	for x in 3:
		for y in 2:
			cells[Vector3i(x, y, 0)] = Color(0.5, 0.3, 0.1) if x < 2 else Color(0.2, 0.4, 0.1)
	var packed := VoxelItems.grid_mesh(cells, 0.05, Vector3.ZERO)
	var plain := VoxelItems.grid_mesh(cells, 0.05, Vector3.ZERO, false, "", false)
	var pf: int = (packed as ArrayMesh).surface_get_format(0)
	var packed_tris := (packed as ArrayMesh).surface_get_array_index_len(0) / 3
	var plain_tris := (plain as ArrayMesh).surface_get_array_len(0) / 3
	var packed_pts := (packed as ArrayMesh).surface_get_array_len(0)
	t.check(pf & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES != 0 and pf & Mesh.ARRAY_FORMAT_INDEX != 0
		and packed_tris == plain_tris and packed_pts * 2 < plain_tris * 3,
		"a voxel model is stored indexed and packed: %d triangles from %d points (unpacked %d)" % [packed_tris, packed_pts, plain_tris * 3])
	var bad: Array[String] = []
	for id in ["stick", "tamping_rammer", "wall_log"]:
		var m := VoxelItems.mesh(id)
		if m == null:
			continue
		for s in m.get_surface_count():
			if m.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES == 0 or m.surface_get_format(s) & Mesh.ARRAY_FORMAT_INDEX == 0:
				bad.append(id)
				break
	t.check(bad.is_empty(), "voxel ground items are built packed (%s)" % ", ".join(bad))
	# Pack trees: every trunk step shares the model's one drawn mesh.
	var m := BlockTextures.model("tree.oak")
	if m.is_empty() or (m.get("girth", []) as Array).size() < 2:
		t.check(true, "no pack oak with trunk thicknesses to check")
		return
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var base := str((m["near"] as Array)[0])
	var thick := TreeGirth.path_for(base, base, m["girth"], 0.9, 1.0)
	var thin := TreeGirth.path_for(base, base, m["girth"], 0.02, 1.0)
	var shared := views._faded_tree_mesh(thick)
	var mat := shared.surface_get_material(0) as ShaderMaterial if shared != null else null
	var axis: Vector3 = mat.get_shader_parameter("girth_axis") if mat != null else Vector3.ZERO
	t.check(thick != base and thin != base and shared != null and shared == views._faded_tree_mesh(thin) and shared == views._faded_tree_mesh(base)
		and axis.z > 0.0 and is_equal_approx(axis.z, float(TreeGirth.trunk_of(base)["r"])),
		"every trunk step of the oak is drawn from one mesh, its material knowing the trunk's axis (radius %.2f)" % axis.z)
	var mi := views._model_mmi(thick)
	var k: float = TreeGirth.parts_of(thick)[0]
	t.check(mi != null and mi.multimesh.mesh == shared and is_equal_approx(float(mi.get_instance_shader_parameter("girth_k")), k),
		"a thick oak's drawing carries its step (%.2f) for the shader" % k)
	# The cut reads the moved points: a thick trunk's are the base's pushed out.
	var pts := TreeGirth.positions(thick)
	var src_pts := TreeGirth.positions(base)
	var tr := TreeGirth.trunk_of(base)
	var g := TreeGirth.parts_of(thick)
	var same := pts.size() == src_pts.size() and pts.size() > 0
	var moved := 0
	if same:
		for s in pts.size():
			if pts[s].size() != src_pts[s].size():
				same = false
				break
			for i in range(0, pts[s].size(), 97):
				var want := TreeGirth.push(src_pts[s][i], tr["c"], tr["r"], g[0], g[1], g[2])
				if not pts[s][i].is_equal_approx(want):
					same = false
				elif not want.is_equal_approx(src_pts[s][i]):
					moved += 1
	var xf := Transform3D.IDENTITY
	var r_thick := FellingViews.model_profile(pts, xf, 1.0, 32, 3.0)
	var r_base := FellingViews.model_profile(src_pts, xf, 1.0, 32, 3.0)
	var wider := r_thick.size() == 32 and r_base.size() == 32 and r_thick[0] + r_thick[16] > (r_base[0] + r_base[16]) * 1.2
	t.check(same and moved > 0 and wider,
		"a thick oak's cut is read from its pushed points (%d of the sampled points moved)" % moved)
	views.queue_free()
	ents.queue_free()
