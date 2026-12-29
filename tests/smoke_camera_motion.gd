## "Camera motion" (Options → Accessibility; Block, 2026-12-28): it scales how
## far the view moves by itself: the view angle at a sprint (MoveFeel), the
## dip a blow gives the view, and the hands' walking bob (HandCarry).


static func run(t) -> void:
	var was := roundi(GameSettings.camera_motion() * 100.0)
	for case: Array in [[100, MoveFeel.FOV_SPRINT], [50, MoveFeel.FOV_SPRINT * 0.5], [0, 0.0]]:
		GameSettings.set_value("accessibility", "camera_motion", case[0], false)
		var f := MoveFeel.new()
		var fov := 75.0
		for i in 200:
			fov = f.fov(fov, true, 1.0, 0.5, 0.02)
		t.check(is_equal_approx(fov, 75.0 + float(case[1])), "camera motion %d%% opens the view %s degrees at a sprint" % [case[0], case[1]])
		var share := float(case[0]) / 100.0
		var p := Player.new()
		p.camera = Camera3D.new()
		p._set_kick(Vector2(-0.1, 0.05))
		t.check(is_equal_approx(p.camera.rotation.x, -0.1 * share) and is_equal_approx(p.camera.rotation.z, 0.05 * share),
			"and dips the view %d%% as far when a blow lands" % case[0])
		p.camera.free()
		p.free()
		var carry := HandCarry.new()
		var bob := 0.0
		for i in 120:
			carry.moving(0.0, 0.0, HandCarry.WALK_SPEED, false)
			carry.step(1.0 / 60.0)
			bob = maxf(bob, absf(carry.position.x))
		t.check(bob < 0.0001 if share == 0.0 else absf(bob - share * float(GameData.motions()["fp_carry"]["bob_side_m"])) < 0.001,
			"and bobs the hands %d%% as far on a walk" % case[0])
		carry.raise.free()
		carry.free()
	GameSettings.set_value("accessibility", "camera_motion", was, false)
