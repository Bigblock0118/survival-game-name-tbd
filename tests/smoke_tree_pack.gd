extends RefCounted
## Smoke checks for Block's birch and oak pack trees (birch_oak_tree_fix_v04):
## both species name near and far models that load as one merged mesh with
## every part (trunk, branches, leaves), standing on the ground at about the
## height the pack gives. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const OlderTrees := preload("res://tests/older_trees.gd")


static func run(t) -> void:
	OlderTrees.use(true)   # the trees the voxel ones replaced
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
			if mesh == null or mesh.get_surface_count() < 5:
				bad.append("%s %s: %s surfaces" % [sp, lod, mesh.get_surface_count() if mesh != null else 0])
				continue
			var ab := mesh.get_aabb()
			if ab.position.y > 0.05 or ab.position.y + ab.size.y < 8.0:
				bad.append("%s %s: stands %s" % [sp, lod, ab])
	t.check(bad.is_empty(), "the birch and oak pack trees load near and far, every part merged, standing on the ground (%s)" % ", ".join(bad))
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
		var btex: Texture2D = load(String(imp["bare"])) if imp.has("bare") else null
		if btex == null or btex.get_size() != tex.get_size():
			bad_imp.append(sp + ": bare atlas")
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
	var parts := views.tile_parts(EntityViews.tile_of(Vector3(2, 0, 2)))
	t.check(int(parts.get(EntityViews.IMPOSTOR_PREFIX + "birch", 0)) == 1 and parts.has("trunks"),
		"a birch is drawn from its far view in the tiles and a pine stays built (%s)" % ", ".join(PackedStringArray(parts.keys())))
	var be := ents.get_entity(bid)
	var xf := views._tree_model_xf(be)
	var paths_near := EntityViews._tree_paths_at(views._tree_pack(be), 3.0, 0.0)
	var paths_mid := EntityViews._tree_paths_at(views._tree_pack(be), 11.0, 0.0)
	var paths_far := EntityViews._tree_paths_at(views._tree_pack(be), 30.0, 0.0)
	t.check(paths_near.size() == 1 and paths_mid.size() == 2 and paths_far.is_empty() and absf(xf.basis.get_scale().y * (ModelMeshes.merged(paths_near[0]).get_aabb().end.y) - 12.0) < 0.05,
		"near it is the full model, handing over to the lighter one round %d m, both sized to the tree" % int(EntityViews.TREE_NEAR_M))
	var faded := views._faded_tree_mesh(paths_mid[1])
	var fm := faded.surface_get_material(0) as ShaderMaterial if faded != null else null
	t.check(fm != null and fm.get_shader_parameter("fade_out") == Vector2(EntityViews.TREE_MODEL_M - EntityViews.TREE_FADE_M, EntityViews.TREE_MODEL_M)
		and fm.get_shader_parameter("fade_in") == Vector2(EntityViews.TREE_NEAR_M - 2.0 * EntityViews.TREE_NEAR_FADE_M, EntityViews.TREE_NEAR_M - EntityViews.TREE_NEAR_FADE_M),
		"the lighter model fades in from the full one and out into the far view")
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
		var far_p := views._girth_path(ge, views._tree_pack(ge), paths_mid[1], gxf)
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
	# Close-up pack trees are drawn one node each, so the camera and each
	# shadow split leave out each tree on its own (Block, question 3500): the
	# model's MultiMesh keeps no instances, its node sits where the tree
	# stands with the model's mesh and trunk step, and they follow the
	# Shadows option, and go when the camera moves away.
	ents.add(thick_e, false)   # 32 m out: past the close-up models
	views._focus = Vector3(2, 0, 2)
	views._rebuild_models()
	var near_path := views._girth_path(be, views._tree_pack(be), paths_near[0], xf)
	var holder: MultiMeshInstance3D = views._model_mmis.get(near_path)
	var nodes: Array = views._model_nodes._pools.get(near_path, [])
	var node: MeshInstance3D = nodes[0] if nodes.size() == 1 else null
	t.check(holder != null and holder.multimesh.instance_count == 0 and node != null and node.mesh == holder.multimesh.mesh
		and node.transform.is_equal_approx(xf) and node.get_instance_shader_parameter("girth_k") == holder.get_instance_shader_parameter("girth_k")
		and node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and views._model_nodes.total() == 1,
		"a close-up pack tree is its own node: the model's mesh and trunk step where the tree stands, the model's MultiMesh empty, a tree out of reach not drawn (%d trees drawn)" % views._model_nodes.total())
	views.set_shadows(false)
	var shadow_off := node != null and node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	views.set_shadows(true)
	views._focus = Vector3(500, 0, 500)
	views._rebuild_models()
	t.check(shadow_off and views._model_nodes.total() == 0, "the trees' nodes follow the Shadows option, and go when the camera is far away")
	# Plants and ground items keep a MultiMesh (it carries their fade bands),
	# one per 16 m square, reused while the camera moves.
	var cells := ModelNodes.new(views)
	var hmm := MultiMesh.new()
	hmm.transform_format = MultiMesh.TRANSFORM_3D
	hmm.use_custom_data = true
	hmm.use_colors = true
	hmm.mesh = BoxMesh.new()
	var hold := MultiMeshInstance3D.new()
	hold.multimesh = hmm
	var band := ModelFade.band(ModelFade.NO_FADE_IN, Vector2(30, 32))
	var at := func(x: float) -> Array: return [Transform3D(Basis(), Vector3(x, 0, 3)), Color.WHITE, band]
	cells.place_cells("p", hold, [at.call(1.0), at.call(5.0), at.call(21.0)])
	var first: Array = cells.nodes_of("p")
	var kept := first.size() == 2 and cells.count("p") == 3
	cells.place_cells("p", hold, [at.call(2.0), at.call(22.0), at.call(23.0)])
	var again: Array = cells.nodes_of("p")
	var mm0 := (again[0] as MultiMeshInstance3D).multimesh if again.size() == 2 else null
	kept = kept and again.size() == 2 and first.has(again[0]) and first.has(again[1]) and mm0 != null and mm0.use_custom_data \
		and mm0.use_colors and cells.count("p") == 3   # (the bands can't be read back without a renderer)
	cells.place_cells("p", hold, [])
	t.check(kept and cells.total() == 0, "plants and ground items are drawn in a MultiMesh per 16 m square, set up for their bands, the squares reused and dropped when empty")
	hold.free()
	views.queue_free()
	ents.queue_free()
	OlderTrees.use(false)
