extends RefCounted
## Smoke checks for the birch and oak pack trees, rebuilt as voxel trees
## (question 702, from birch_oak_tree_fix_v04): both species name one voxel
## model, near and far, that loads as one merged mesh with every part (trunk,
## branches, leaves), standing on the ground at about the height the pack gave. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- birch and oak pack trees")
	var bad: Array[String] = []
	for sp in ["birch", "oak"]:
		var m := BlockTextures.model("tree." + sp)
		if m.is_empty():
			bad.append(sp + ": no model")
			continue
		for lod in ["near", "far"]:
			var path := str((m[lod] as Array)[0])
			var mesh := ModelMeshes.merged(path)
			if path != VoxelItems.PATH + "tree." + sp or mesh == null or mesh.get_surface_count() < 3:
				bad.append("%s %s: %s surfaces" % [sp, lod, mesh.get_surface_count() if mesh != null else 0])
				continue
			var ab := mesh.get_aabb()
			if ab.position.y > 0.05 or ab.position.y + ab.size.y < 8.0:
				bad.append("%s %s: stands %s" % [sp, lod, ab])
	t.check(bad.is_empty(), "the birch and oak voxel trees load near and far, every part merged, standing on the ground (%s)" % ", ".join(bad))
	# Block: trees shouldn't change as you get closer. Each pack species has a
	# baked far view sized like its full model, and EntityViews draws a pack
	# tree the same tree at every distance: its far view in the tiles always,
	# the model files only near, handing over by distance in the shaders.
	var bad_imp: Array[String] = []
	for sp in ["birch", "oak"]:
		var m := BlockTextures.model("tree." + sp)
		if not m.has("impostor"):
			bad_imp.append(sp + ": no far view")
			continue
		var imp: Dictionary = m["impostor"]
		var tex: Texture2D = load(String(imp["albedo"]))
		var ntex: Texture2D = load(String(imp["normal"]))
		var cols := int(imp["cols"])
		var rows := int(ceil(float(imp["frames"]) / cols))
		if tex == null or ntex == null or tex.get_size() != ntex.get_size():
			bad_imp.append(sp + ": atlases")
			continue
		var fw := tex.get_width() / cols
		var fh := tex.get_height() / rows
		var want := 2.0 * float(imp["half_w"]) / (float(imp["y1"]) - float(imp["y0"]))
		if absf(float(fw) / fh - want) > 0.02:
			bad_imp.append("%s: frame %dx%d vs quad %.3f" % [sp, fw, fh, want])
		var ab := ModelMeshes.merged(str((m["far"] as Array)[0])).get_aabb()   # the view it was baked from
		if float(imp["y0"]) > ab.position.y or float(imp["y1"]) < ab.position.y + ab.size.y:
			bad_imp.append(sp + ": far view shorter than the model")
	t.check(bad_imp.is_empty(), "birch and oak have baked far views matching their models (%s)" % ", ".join(bad_imp))
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var birch := TreeLogic.make_tree("birch", Vector3(2, 0, 2), 12.0, 0.25)
	var bid := ents.add(birch, false)
	var pine := TreeLogic.make_tree("pine", Vector3(6, 0, 2), 14.0, 0.3)
	ents.add(pine, false)
	views.build_near_now()
	var tile: Dictionary = views._tiles.get(EntityViews.tile_of(Vector3(2, 0, 2)), {})
	var mmis: Dictionary = tile.get("mmi", {})
	var imp_mi: MultiMeshInstance3D = mmis.get(EntityViews.IMPOSTOR_PREFIX + "birch")
	t.check(imp_mi != null and imp_mi.multimesh.instance_count == 1 and mmis.has("trunks"),
		"a birch is drawn from its far view in the tiles and a pine stays built (%s)" % ", ".join(PackedStringArray(mmis.keys())))
	var be := ents.get_entity(bid)
	var xf := views._tree_model_xf(be)
	var paths_near := EntityViews._tree_paths_at(views._tree_pack(be), 3.0, 0.0)
	var paths_mid := EntityViews._tree_paths_at(views._tree_pack(be), 11.0, 0.0)
	var paths_far := EntityViews._tree_paths_at(views._tree_pack(be), 30.0, 0.0)
	# The voxel tree is light enough to be its own far model: one model from
	# up close to where the far view takes over.
	t.check(paths_near.size() == 1 and paths_mid == paths_near and paths_far.is_empty() and absf(xf.basis.get_scale().y * (ModelMeshes.merged(paths_near[0]).get_aabb().end.y) - 12.0) < 0.05,
		"near and mid-way it is the one voxel model, sized to the tree")
	var faded := views._faded_tree_mesh(paths_mid[0])
	var fm := faded.surface_get_material(0) as ShaderMaterial if faded != null else null
	var vcol_all := faded != null
	var leafy := 0
	if faded != null:
		for si in faded.get_surface_count():
			var sm := faded.surface_get_material(si) as ShaderMaterial
			vcol_all = vcol_all and sm.get_shader_parameter("use_vcol") == true
			leafy += int(sm.get_shader_parameter("leafy") == true)
	t.check(fm != null and fm.get_shader_parameter("fade_out") == Vector2(EntityViews.TREE_MODEL_M - EntityViews.TREE_FADE_M, EntityViews.TREE_MODEL_M)
		and fm.get_shader_parameter("fade_in") == Vector2(-2.0, -1.0) and vcol_all and leafy == 1,
		"the voxel tree fades out into the far view, drawn in its cell colours with its leaves following the season (leafy surfaces %d)" % leafy)
	# Thick and thin trunks (Kyle, 2026-12-18): a pack tree is drawn with
	# its model's copy widened or slimmed toward its own radius (TreeGirth),
	# the lighter model on the same step, and only the trunk moves.
	var girths := []
	var thin_e := TreeLogic.make_tree("birch", Vector3(30, 0, 2), 12.0, 0.2)
	var thick_e := TreeLogic.make_tree("birch", Vector3(34, 0, 2), 12.0, 0.45)
	thin_e["id"] = 900001
	thick_e["id"] = 900002
	for ge in [thin_e, thick_e]:
		var gxf := views._tree_model_xf(ge)
		var near_p := views._girth_path(ge, views._tree_pack(ge), paths_near[0], gxf)
		var far_p := views._girth_path(ge, views._tree_pack(ge), paths_mid[0], gxf)
		var sc := gxf.basis.get_scale().y
		var tr := TreeGirth.trunk_of(near_p)
		girths.append([near_p, far_p, float(tr["r"]) * sc, ModelMeshes.merged(near_p)])
	var thin_r: float = girths[0][2]
	var thick_r: float = girths[1][2]
	var crown_same: bool = girths[1][3] != null and absf((girths[1][3] as Mesh).get_aabb().size.y - ModelMeshes.merged(paths_near[0]).get_aabb().size.y) < 0.01
	t.check(String(girths[1][0]).contains("#girth=") and String(girths[1][1]).contains("#girth=")
		and String(girths[1][0]).get_slice("#girth=", 1) == String(girths[1][1]).get_slice("#girth=", 1)
		and thick_r > thin_r * 1.6 and absf(thick_r - 0.45) < 0.12 and crown_same,
		"oak and birch trunks follow the tree's radius (birch 0.2 m drawn %.2f m, 0.45 m drawn %.2f m), near and far models alike" % [thin_r, thick_r])
	views.queue_free()
	ents.queue_free()
