extends RefCounted
## Smoke check: a pack-model tree that is felled drops its trunk when its log
## shows. The model's bark surface used to stay in the crown, which sank away
## after the landing as a second log falling through the real one (Block,
## 2026-12-27). Own file so it is found as a step; `t` = the smoke test.


static func run(t) -> void:
	print("-- felling model trunk")
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var fresh := TreeLogic.make_tree("birch", Vector3(3, 0, 3), 11.0, 0.2)
	var tid := ents.add(fresh, false)
	var e := ents.get_entity(tid)
	var mp := views._tree_model_path(e)
	t.check(mp != "", "a birch is drawn with a pack model (%s)" % mp)
	if mp == "":
		ents.queue_free()
		views.queue_free()
		return
	for i in TreeLogic.notch_needed(e) + 2:
		TreeLogic.chop(e, Vector3(6, 0, 3))
	ents.changed(tid)
	var fall := TreeLogic.fall_direction(e)
	var parts := TreeLogic.fell(e, fall[0])
	parts[0]["fall"] = fall[0]
	parts[0]["cut"] = fall[1]
	ents.remove(tid)
	ents.add(parts[0], false)
	var log_id := ents.add(parts[1], true)
	t.check(views._falls.size() == 1, "felling the birch starts it going over")
	var f: Dictionary = views._falls[0]
	var node: Node3D = f["node"]
	t.check((f["trunk"] as Array).size() == 1 and (f["crown"] as Array).size() == 1,
		"the model's trunk and crown are drawn apart while it goes over")
	var log_node: Node3D = views._nodes[log_id]
	for i in 600:
		views._step_falls(1.0 / 60.0)
		if log_node.visible:
			break
	t.check(log_node.visible, "the log shows once the birch is down")
	# Past the landing, only the crown is left: nothing reaching down to the
	# ground, which would sink through the log as a second one.
	views._step_falls(1.0 / 60.0)
	var low := INF
	var meshes := 0
	for c in node.get_children():
		if c is MeshInstance3D and not (c as Node).is_queued_for_deletion() and (c as MeshInstance3D).mesh != null:
			meshes += 1
			var m := (c as MeshInstance3D).mesh
			for s in m.get_surface_count():
				# A voxel tree's two pieces share its whole mesh, and the shader
				# leaves out the surfaces that aren't the piece's and all below the
				# cut (VoxelTrees.fall_piece; the birch has a root tip there).
				var mat := (c as MeshInstance3D).get_active_material(s) as ShaderMaterial
				if mat != null and mat.get_shader_parameter("hidden") == true:
					continue
				var cut: Variant = mat.get_shader_parameter("cut_y") if mat != null else null
				for v in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					if cut != null and v.y < float(cut):
						continue
					low = minf(low, v.y)
	t.check(meshes == 1 and low > 0.5, "after the landing only the crown is left, not a second trunk (%d mesh, lowest %.2f)" % [meshes, low])
	ents.queue_free()
	views.queue_free()
