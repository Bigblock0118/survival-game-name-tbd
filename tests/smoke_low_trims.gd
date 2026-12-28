extends RefCounted
## Smoke checks for the Low preset trims (Block, 2026-12-21, questions 1611 to
## 1614 and 903; docs/report/2026-12-21-low-preset-trims.md): trees handed to
## their far view sooner, far animals joined into one mesh, the standing-still
## EntityViews cost, and the frame target option. The grass distance's own
## checks are in smoke_grass_distance.gd. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.

const OlderTrees := preload("res://tests/older_trees.gd")


static func run(t) -> void:
	print("-- Low preset trims")
	GameSettings.reset(false)
	_trees(t)
	_animals(t)
	_frame_target(t)
	_warm_trees(t)
	GameSettings.reset(false)


## Q1612: Low hands built trees to their far view at 30 m, not 60 m.
static func _trees(t) -> void:
	OlderTrees.use(true)   # the trees the voxel ones replaced
	var o := GameSettings.option("graphics", "tree_m")
	t.check(not o.is_empty() and (o[4] as Array) == [30, 45, 60] and int(GameSettings.get_value("graphics", "tree_m")) == 60,
		"Graphics has a Tree detail distance option: 30, 45 or 60 m, 60 unless changed")
	var got: Array[int] = []
	for p in 3:
		GameSettings.use_preset(p, false)
		got.append(int(GameSettings.get_value("graphics", "tree_m")))
	t.check(got == [30, 60, 60], "Low hands trees over at 30 m, Medium and High keep 60 m (%s)" % str(got))
	# 6 m since 2026-12-26 (question 88500): wide enough at Low's 30 m too,
	# so only a hand-over nearer than 20 m narrows it.
	t.check(EntityViews.built_fade(60.0) == EntityViews.BUILT_FADE_M and EntityViews.built_fade(30.0) == EntityViews.BUILT_FADE_M \
			and EntityViews.built_fade(10.0) < EntityViews.BUILT_FADE_M and EntityViews.built_fade(10.0) > 0.0,
		"the hand-over band keeps its width at 60 and 30 m and narrows nearer in")
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	views._built_far = true
	var near_rows := func() -> int:
		var n := 0
		for key in views._near_trees:
			n += (views._near_trees[key] as MultiMeshInstance3D).multimesh.instance_count
		return n
	# A pine 45 m from the camera is drawn from its parts at 60 m, not at 30 m.
	ents.add({"type": "tree", "species": "pine", "height": 14.0, "radius": 0.3, "pos": Vector3(45.5, 0, 0.5)}, false)
	views._focus = Vector3(0.5, 1.7, 0.5)
	views._rebuild_near_trees()
	var at60: int = near_rows.call()
	views.set_tree_distance(30.0)
	views._rebuild_near_trees()
	var at30: int = near_rows.call()
	t.check(at60 > 0 and at30 == 0, "a pine 45 m away is drawn from its parts at 60 m (%d rows) and only as a far view at 30 m (%d)" % [at60, at30])
	var look := views._impostor_look("pine#0")
	var fade_in: Vector2 = (look["material"] as ShaderMaterial).get_shader_parameter("fade_in")
	t.check(is_equal_approx(fade_in.y, 30.0) and fade_in.x < 30.0 and (views._tree_near_mat.get_shader_parameter("fade_out") as Vector2).is_equal_approx(fade_in),
		"the far view fades in over the same span the parts fade out (%s)" % str(fade_in))
	views.set_tree_distance(60.0)
	t.check(is_equal_approx(((views._impostor_look("pine#0")["material"] as ShaderMaterial).get_shader_parameter("fade_in") as Vector2).y, 60.0),
		"putting the distance back to 60 m moves the far views' fade back")
	views.queue_free()
	ents.queue_free()
	OlderTrees.use(false)


## Q1613: an animal past 30 m is one joined mesh, the same picture.
static func _animals(t) -> void:
	for sp in ["wolf", "red_deer", "hare", "trout", "goose", "bear"]:
		var m := AnimalModels.build({"type": "animal", "species": sp, "id": 5})
		var far := AnimalFar.bake(m)
		var parts := _count_parts(m)
		var tris := _part_tris(m)
		var far_tris := 0
		for i in far.get_surface_count():
			far_tris += (far.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var textured := 0
		for i in far.get_surface_count():
			if far.surface_get_material(i) is ShaderMaterial:
				textured += 1
		t.check(parts > 8 and far.get_surface_count() < parts * 0.6 and far_tris == tris and textured > 0,
			"a %s's %d parts join into %d surfaces with every triangle kept (%d)" % [sp, parts, far.get_surface_count(), far_tris])
		# The joined mesh spans what the parts did.
		var box := _parts_box(m)
		var fb := far.get_aabb()
		t.check(fb.position.distance_to(box.position) < 0.01 and fb.size.distance_to(box.size) < 0.01, "a %s's joined mesh is as big as its parts (%s, %s)" % [sp, str(fb.size), str(box.size)])
		m.free()
	# Same species and age share one mesh; a young one has its own.
	var a := {"type": "animal", "species": "wolf", "id": 1}
	var b := {"type": "animal", "species": "wolf", "id": 2}
	t.check(AnimalFar.mesh_for(a) == AnimalFar.mesh_for(b) and AnimalFar.mesh_for(a) != null, "two wolves share one joined mesh")
	t.check(AnimalFar.mesh_for({"type": "animal", "species": "wolf", "id": 3, "young": true}) != AnimalFar.mesh_for(a), "a young wolf has its own")
	# The baked shader's material for a textured part carries its texture
	# parameters; parts that differ only by tint, and every flat colour,
	# share one (question 1712), their colours on the vertices.
	var wm := AnimalModels.build(a)
	var src: ShaderMaterial = null
	for mi in wm.find_children("*", "MeshInstance3D", true, false):
		var mo := (mi as MeshInstance3D).material_override
		if mo is ShaderMaterial and float((mo as ShaderMaterial).get_shader_parameter("layer")) >= 0.0:
			src = mo
			break
	var twin := AnimalFar.far_material(src) as ShaderMaterial
	var other := src.duplicate() as ShaderMaterial
	other.set_shader_parameter("tint", Color(0.2, 0.4, 0.6))
	t.check(src != null and twin != src and twin.shader.resource_path == AnimalFar.BAKED_SHADER and twin.get_shader_parameter("layer") == src.get_shader_parameter("layer")
		and twin.get_shader_parameter("tiles") == src.get_shader_parameter("tiles") and AnimalFar.far_material(src) == twin and AnimalFar.far_material(other) == twin,
		"a textured part's joined material carries its texture, made once, and is shared by parts of another tint")
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.1, 0.08, 0.05)
	eye.roughness = 0.3
	var vc := AnimalFar.vertex_colour(eye)
	var tc := AnimalFar.vertex_colour(other)
	var flat_mat := AnimalFar.far_material(eye) as ShaderMaterial
	t.check(flat_mat != twin and float(flat_mat.get_shader_parameter("layer")) < 0.0 and AnimalFar.far_material(StandardMaterial3D.new()) == flat_mat
		and vc.is_equal_approx(Color(Color(0.1, 0.08, 0.05).srgb_to_linear(), 0.3)) and tc.is_equal_approx(Color(Color(0.2, 0.4, 0.6).srgb_to_linear(), 1.0)),
		"every flat colour shares one joined material; colours ride on the vertices in linear light, with the roughness")
	var goose := AnimalModels.build({"type": "animal", "species": "goose", "id": 7})
	var mats := {}
	for mi in goose.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override != null:
			mats[(mi as MeshInstance3D).material_override] = true
	var gfar := AnimalFar.bake(goose)
	t.check(gfar.get_surface_count() < mats.size() and gfar.get_surface_count() <= 6,
		"a far goose is %d surfaces, not one per part material (%d)" % [gfar.get_surface_count(), mats.size()])
	goose.free()
	wm.free()
	# In the views: far animals swap their parts for the joined mesh, with a margin.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	views.focus_node = focus
	var id := ents.add(Animals.make("wolf", Vector3(20, 0, 0)), false)
	views._process_step(0.016)
	var node: Node3D = views._nodes[id]
	var rig: AnimalRig = null
	for ch in node.get_children():
		if ch is AnimalRig:
			rig = ch
	t.check(rig != null and (rig.get_node("Body") as Node3D).visible and not node.has_meta("far_mi") and not rig.far, "a wolf 20 m away keeps its parts")
	ents.get_entity(id)["pos"] = Vector3(34, 0, 0)
	views._process_step(0.016)
	var fmi: MeshInstance3D = node.get_meta("far_mi") if node.has_meta("far_mi") else null
	t.check(fmi != null and fmi.visible and not (rig.get_node("Body") as Node3D).visible and rig.far and fmi.mesh == AnimalFar.mesh_for(ents.get_entity(id)),
		"at 34 m it is drawn as the joined mesh and its parts are hidden")
	ents.get_entity(id)["pos"] = Vector3(29, 0, 0)
	views._process_step(0.016)
	t.check(fmi.visible and rig.far, "at 29 m it is still joined (the margin back)")
	node.position = Vector3(29, 0, 0)
	ents.get_entity(id)["pos"] = Vector3(26, 0, 0)
	views._process_step(0.016)
	t.check(not fmi.visible and (rig.get_node("Body") as Node3D).visible and not rig.far, "at 26 m it has its parts back")
	views.focus_node = null
	ents.get_entity(id)["pos"] = Vector3(300, 0, 0)
	views._process_step(0.016)
	t.check(not fmi.visible, "with no camera known no animal is joined")
	views.queue_free()
	ents.queue_free()
	focus.queue_free()


static func _count_parts(n: Node) -> int:
	var c := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh != null and (mi as MeshInstance3D).material_override != null:
			c += 1
	return c


static func _part_tris(n: Node) -> int:
	var c := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m != null and (mi as MeshInstance3D).material_override != null:
			c += (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return c


## The box round every part, in the model's own space.
static func _parts_box(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.material_override == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != root and n != null:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var bb := xf * m.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


## Q903: the frame rate background work fills up to is a Graphics option.
static func _frame_target(t) -> void:
	var o := GameSettings.option("graphics", "frame_target")
	t.check(not o.is_empty() and int(GameSettings.get_value("graphics", "frame_target")) == FrameBudget.TARGET_FPS and (o[4] as Array).has(60),
		"Graphics has a frame target for loading, 60 fps unless changed")
	var old := Engine.max_fps
	Engine.max_fps = 0
	t.check(FrameBudget.target_us() == 16666, "with no frame limit the pool aims at the option (60 fps: %d us)" % FrameBudget.target_us())
	GameSettings.set_value("graphics", "frame_target", 30, false)
	t.check(FrameBudget.target_us() == 33333, "30 fps asks for a longer frame, so a longer pool")
	var slow := FrameBudget.pool_for(FrameBudget.target_us(), 8000.0, false)
	GameSettings.set_value("graphics", "frame_target", 144, false)
	var fast := FrameBudget.pool_for(FrameBudget.target_us(), 3000.0, false)
	t.check(slow > FrameBudget.MIN_US and fast == FrameBudget.MIN_US, "a high target leaves the pool its floor (%d, %d)" % [slow, fast])
	Engine.max_fps = 120
	t.check(FrameBudget.target_us() == 8333, "a frame limit still wins over the option")
	Engine.max_fps = old
	t.check(GameSettings.value_text("graphics", "frame_target") == "144 fps" and OptionsPanel._choice_text(o, 90) == "90 fps", "the frame target reads as fps")


## Q1614: built trees ahead of the camera are built over several frames
## without finding every model around the camera again each frame.
static func _warm_trees(t) -> void:
	OlderTrees.use(true)   # the trees the voxel ones replaced
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var focus := Node3D.new()
	t.get_root().add_child(focus)
	views.focus_node = focus
	views._built_far = true
	var ids: Array[int] = []
	for i in 300:
		var a := float(i) * 0.97
		var r := 72.0 + float(i % 20)   # past the drawn trees, inside the built-ahead ring
		ids.append(ents.add({"type": "tree", "species": "pine", "height": 12.0, "radius": 0.25, "pos": Vector3(cos(a) * r, 0, sin(a) * r)}, false))
	views._focus = Vector3(0, 1.7, 0)
	views._models_dirty = false
	views._rebuild_near_trees()
	var left := views._warm_left.size()
	t.check(left > 0 and left < ids.size() and not views._models_dirty,
		"trees ahead of the camera are built a few a frame, %d of %d left, without asking for every model to be found again" % [left, ids.size()])
	var frames := 0
	while not views._warm_left.is_empty() and frames < 5000:
		views._step_warm_trees()
		frames += 1
	var built := 0
	for id in ids:
		if views._tree_cache.has(id):
			built += 1
	t.check(views._warm_left.is_empty() and built == ids.size() and frames > 1 and not views._models_dirty,
		"and the rest follow on the next frames (%d frames, %d of %d built)" % [frames, built, ids.size()])
	views.queue_free()
	ents.queue_free()
	focus.queue_free()
	OlderTrees.use(false)
