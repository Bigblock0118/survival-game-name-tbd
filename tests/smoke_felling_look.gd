extends RefCounted
## Smoke checks for the felling look (FellingViews, EntityViews): cut marks
## and chips grow on a tree as it is chopped, it goes over on its hinge and
## lands, the log shows once it is down, and a model tree falls without what
## lies below the cut. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- felling look")
	var tree := TreeLogic.make_tree("pine", Vector3(3, 0, 3), 14.0, 0.3)
	t.check(FellingViews.cut_mesh(tree, PackedFloat32Array()) == null, "an uncut tree has no cut marks")
	var need := TreeLogic.notch_needed(tree)
	TreeLogic.chop(tree, Vector3(6, 0, 3))
	var one := FellingViews.cut_mesh(tree, PackedFloat32Array())
	for i in need:
		TreeLogic.chop(tree, Vector3(6, 0, 3))
	var notched := FellingViews.cut_mesh(tree, PackedFloat32Array())
	t.check(one != null and notched != null and int(tree["notch"]) == 0, "a first chop already marks the bark, and the notch is made")
	var a0 := notched.get_aabb()
	t.check(a0.size.y > one.get_aabb().size.y, "the notch mouth grows taller as cuts add up (%.2f > %.2f)" % [a0.size.y, one.get_aabb().size.y])
	TreeLogic.chop(tree, Vector3(0, 0, 3.2))
	var backed := FellingViews.cut_mesh(tree, PackedFloat32Array())
	t.check(backed.get_aabb().position.x < a0.position.x - 0.1, "a back cut opens a kerf on the far side")
	# The trunk profile hugs the built trunk at the cut.
	var verts := PackedVector3Array()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.9
	tm.bottom_radius = 1.0
	tm.height = 1.0
	tm.radial_segments = 7
	tm.rings = 0
	verts = tm.get_mesh_arrays()[Mesh.ARRAY_VERTEX]
	var corners := PackedVector3Array()
	for v in verts:
		if v.y < -0.49 and Vector2(v.x, v.z).length() > 0.5:
			corners.append(Vector3(v.x, 0, v.z).normalized())
	var local_tree := tree.duplicate(true)
	local_tree["pos"] = Vector3.ZERO
	local_tree["id"] = 5
	var prof := FellingViews.trunk_profile(TreeModels.build(local_tree)["trunks"], FellingViews.CUT_Y, 360, corners)
	var lo := INF
	var hi := 0.0
	for v in prof:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	t.check(prof.size() == 360 and lo > 0.2 and hi < 0.6 and hi > lo, "the trunk's profile at the cut follows its polygon (%.3f to %.3f)" % [lo, hi])
	# The fall: slow at first, faster, then down and settled.
	var early := FellingViews.fall_angle(0.5, 14.0, PI * 0.5)
	var later := FellingViews.fall_angle(1.5, 14.0, PI * 0.5)
	var land := FellingViews.fall_time(14.0, PI * 0.5)
	t.check(early.x < later.x and later.x - early.x > early.x - FellingViews.FALL_START, "a falling tree gathers speed")
	t.check(land > 1.5 and land < 4.0 and absf(FellingViews.fall_angle(land + 1.0, 14.0, PI * 0.5).x - PI * 0.5) < 0.01, "it is down in %.1f s and comes to rest lying flat" % land)
	# A model without what lies below the cut.
	var vs := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0.1, 1), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 2, 1)])
	var kept := FellingViews.keep_above(vs, PackedInt32Array([0, 1, 2, 3, 4, 5]), 0.4)
	t.check(kept.size() == 3 and kept[0] == 3, "a model tree falls without its roots and the stump's part")
	# In the views: cut marks on the standing tree, then the fall and the log.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var fresh := TreeLogic.make_tree("pine", Vector3(3, 0, 3), 14.0, 0.3)
	var tid := ents.add(fresh, false)
	var e := ents.get_entity(tid)
	for i in need + 2:
		TreeLogic.chop(e, Vector3(6, 0, 3))
	ents.changed(tid)
	t.check(views._cut_nodes.has(tid), "a tree being chopped shows its cuts and chips")
	var fall := TreeLogic.fall_direction(e)
	var parts := TreeLogic.fell(e, fall[0])
	parts[0]["fall"] = fall[0]
	parts[0]["cut"] = fall[1]
	ents.remove(tid)
	ents.add(parts[0], false)
	var log_id := ents.add(parts[1], true)
	t.check(not views._cut_nodes.has(tid) and views._falls.size() == 1, "felling it starts the tree going over")
	var log_node: Node3D = views._nodes[log_id]
	t.check(not log_node.visible, "the log waits until the tree is down")
	for i in 400:
		views._step_falls(1.0 / 60.0)
	t.check(log_node.visible and views._falls.is_empty(), "once down the log shows and the falling tree is gone")
	# Logs and stumps share their materials, each log's radii set on its own
	# node (Kyle, 2026-12-20: a material per generated log filled the graphics
	# card's descriptor heap, and then trees and water stopped being drawn).
	var other: Dictionary = (parts[1] as Dictionary).duplicate(true)
	other["pos"] = Vector3(20, 0.4, 3)
	other["radius"] = 0.12
	other["length"] = 3.0
	var other_node: Node3D = views._nodes[ents.add(other, false)]
	var a_mi: MeshInstance3D = null
	var b_mi: MeshInstance3D = null
	var a_marks := []
	var b_marks := []
	for c in log_node.get_children():
		if c is MeshInstance3D and c.name == "Marks":
			a_marks.append((c as MeshInstance3D).material_override)
		elif c is MeshInstance3D:
			a_mi = c
	for c in other_node.get_children():
		if c is MeshInstance3D and c.name == "Marks":
			b_marks.append((c as MeshInstance3D).material_override)
		elif c is MeshInstance3D:
			b_mi = c
	t.check(a_mi != null and b_mi != null and a_mi.material_override != null and a_mi.material_override == b_mi.material_override,
		"two logs of a species share one bark material")
	t.check(b_mi != null and is_equal_approx((b_mi.mesh as CylinderMesh).bottom_radius, 0.12) and a_mi != null and not is_equal_approx((a_mi.mesh as CylinderMesh).bottom_radius, 0.12),
		"each log keeps its own radius for its end grain, in its own mesh")
	# The bark shader reads each log's size from its mesh, never from instance
	# uniforms: their global buffer holds about 4,096 instances, a world has
	# more logs than that, and the ones past it drew their bark at a new scale
	# every time a hit rebuilt them (Kyle, 2026-12-20).
	var log_shader: Shader = load(EntityViews.LOG_SHADER)
	t.check(not log_shader.code.contains("\ninstance uniform") and a_mi.get_instance_shader_parameter("bottom_radius") == null,
		"log bark uses no instance uniforms, so it can't run out of instance slots")
	t.check(_mid_radius(a_mi.mesh as CylinderMesh) and _mid_radius(b_mi.mesh as CylinderMesh),
		"every side vertex of a log gives the shader the same mid-height radius")
	t.check(not a_marks.is_empty() and not b_marks.is_empty() and a_marks[0] == b_marks[0], "their marks share one material too")
	views.queue_free()
	ents.queue_free()


## The bark shader's mid-height radius (log_textured.gdshader, vertex()),
## worked out from every side vertex of `m`: all must give the cylinder's own.
static func _mid_radius(m: CylinderMesh) -> bool:
	var want := (m.top_radius + m.bottom_radius) * 0.5
	var arr := m.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var sides := 0
	for i in verts.size():
		var n := norms[i]
		if absf(n.y) > 0.7:
			continue
		sides += 1
		var slope := n.y / maxf(Vector2(n.x, n.z).length(), 1e-4)
		var r := Vector2(verts[i].x, verts[i].z).length() + slope * verts[i].y
		if absf(r - want) > 0.001:
			return false
	return sides > 0
