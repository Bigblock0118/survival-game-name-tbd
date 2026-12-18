extends RefCounted
## Smoke checks for building pieces drawn from Block's models (question 500,
## PieceModels): the mesher leaves wall panels, doors and the chimney out
## and lists them, a two-block door is one model, and a piece's model is
## turned to its facing and pushed flush or swung open like its shape. Run
## from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- building pieces from Block's models")
	var w: VoxelWorld = t.world
	var base := Vector3i(4, 110, 4)   # high in the air over the map
	var wall := BlockRegistry.state_of("wattle_wall", {"facing": "east"})
	var lower := BlockRegistry.state_of("plank_door", {"half": "lower"})
	var upper := BlockRegistry.state_of("plank_door", {"half": "upper"})
	var chim := BlockRegistry.state_of("chimney")
	var post := BlockRegistry.state_of("post")
	var spots := [[base, wall], [base + Vector3i(2, 0, 0), lower], [base + Vector3i(2, 1, 0), upper],
		[base + Vector3i(4, 0, 0), chim], [base + Vector3i(6, 0, 0), post]]
	for s in spots:
		w.set_block(s[0].x, s[0].y, s[0].z, s[1])
	var cc := Vector3i(base.x >> 4, base.y >> 4, base.z >> 4)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc))
	var pieces: PackedInt32Array = res.get("pieces", PackedInt32Array())
	var found := []
	for i in range(0, pieces.size(), PieceModels.STRIDE):
		found.append(pieces[i + 3])
	t.check(found.size() == 3 and wall in found and lower in found and chim in found and not (upper in found) and not (post in found),
		"the mesher lists the wall, the door (once) and the chimney as models, and leaves the post a shape (%s)" % str(found))
	var node := PieceModels.build(pieces)
	var shown := 0
	if node != null:
		for c in node.get_children():
			shown += (c as MultiMeshInstance3D).multimesh.instance_count
		node.free()
	t.check(shown == 3, "each listed piece is drawn from its model (%d)" % shown)
	var mesh := ModelMeshes.mesh(PieceModels.path_of(wall))
	var east := PieceModels.xform(wall, mesh.get_aabb()) * mesh.get_aabb()
	t.check(east.size.z > 0.9 and east.size.x < 0.15 and absf(east.get_center().x - 0.5) < 0.05,
		"a panel facing east stands across the block's middle, thin in x")
	var flush := BlockRegistry.state_of("wattle_wall", {"inset": "flush"})
	var fb := PieceModels.xform(flush, mesh.get_aabb()) * mesh.get_aabb()
	t.check(absf(fb.position.z) < 0.01, "a flush panel sits against the block's far face")
	var dm := ModelMeshes.mesh(PieceModels.path_of(lower))
	var opened := BlockRegistry.state_of("plank_door", {"half": "lower", "open": "true"})
	var ob := PieceModels.xform(opened, dm.get_aabb()) * dm.get_aabb()
	t.check(ob.size.x < 0.2 and ob.position.x > -0.01 and ob.size.z > 0.9, "an open door swings round on its hinge")
	for s in spots:
		w.set_block(s[0].x, s[0].y, s[0].z, VoxelDefs.AIR)
