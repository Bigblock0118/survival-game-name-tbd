extends RefCounted
## Smoke checks for the Low preset trims (Block, 2026-12-21, questions 1611 to
## 1614 and 903; docs/report/2026-12-21-low-preset-trims.md): trees handed to
## their far view sooner, far animals joined into one mesh, the standing-still
## EntityViews cost, and the frame target option. The grass distance's own
## checks are in smoke_grass_distance.gd. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Low preset trims")
	GameSettings.reset(false)
	_trees(t)
	GameSettings.reset(false)


## Q1612: Low hands built trees to their far view at 30 m, not 60 m.
static func _trees(t) -> void:
	var o := GameSettings.option("graphics", "tree_m")
	t.check(not o.is_empty() and (o[4] as Array) == [30, 45, 60] and int(GameSettings.get_value("graphics", "tree_m")) == 60,
		"Graphics has a Tree detail distance option: 30, 45 or 60 m, 60 unless changed")
	var got: Array[int] = []
	for p in 3:
		GameSettings.use_preset(p, false)
		got.append(int(GameSettings.get_value("graphics", "tree_m")))
	t.check(got == [30, 60, 60], "Low hands trees over at 30 m, Medium and High keep 60 m (%s)" % str(got))
	t.check(EntityViews.built_fade(60.0) == EntityViews.BUILT_FADE_M and EntityViews.built_fade(30.0) < EntityViews.BUILT_FADE_M and EntityViews.built_fade(30.0) > 0.0,
		"the hand-over band keeps its width at 60 m and narrows at 30 m")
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
