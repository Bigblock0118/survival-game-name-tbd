## "Camera motion" (Options → Accessibility; Block, 2026-12-28): it scales how
## far the view moves by itself. Here the view angle at a sprint (MoveFeel).


static func run(t) -> void:
	var was := roundi(GameSettings.camera_motion() * 100.0)
	for case: Array in [[100, MoveFeel.FOV_SPRINT], [50, MoveFeel.FOV_SPRINT * 0.5], [0, 0.0]]:
		GameSettings.set_value("accessibility", "camera_motion", case[0], false)
		var f := MoveFeel.new()
		var fov := 75.0
		for i in 200:
			fov = f.fov(fov, true, 1.0, 0.5, 0.02)
		t.check(is_equal_approx(fov, 75.0 + float(case[1])), "camera motion %d%% opens the view %s degrees at a sprint" % [case[0], case[1]])
	GameSettings.set_value("accessibility", "camera_motion", was, false)
