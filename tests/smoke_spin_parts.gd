extends RefCounted
## Smoke checks for SpinParts (the efficiency audit, item 9, 2026-12-21):
## turning parts keep an angle, a speed and the shader clock they go by; a
## new speed or a new clock goes on from the angle reached, never jumps.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.


static func run(t) -> void:
	print("-- turning parts turned by the graphics card (SpinParts)")
	var s := SpinParts.part("shaft", DriveViews.part_mesh("shaft"), Vector3.RIGHT)
	var mi: MeshInstance3D = s["node"]
	t.check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mi.mesh == SpinParts.mesh("shaft", DriveViews.part_mesh("shaft")),
		"a turning part shares one turning mesh per part and casts no shadow")
	var box := mi.custom_aabb
	t.check(box.has_point(Vector3.ZERO) and box.size.y >= box.size.x * 0.9 and box.size.z >= box.size.x * 0.9,
		"its bounds cover it at every angle")
	SpinParts.set_rate(s, 2.0)
	var now := SpinParts.now()
	var a1 := SpinParts.angle(s, now + 1.0)
	t.check(is_equal_approx(a1 - SpinParts.angle(s, now), 2.0), "it turns at its speed, radians a second")
	var before := SpinParts.angle(s)
	SpinParts.set_rate(s, 0.5)
	t.check(absf(angle_difference(SpinParts.angle(s), before)) < 0.01, "a new speed goes on from the angle reached")
	var at := SpinParts.angle(s)
	SpinParts.rebase(s)
	t.check(absf(angle_difference(SpinParts.angle(s), at)) < 0.01, "anchoring to a new clock keeps the angle")
	var sp: Vector4 = mi.get_instance_shader_parameter("spin")
	var sa: Vector2 = mi.get_instance_shader_parameter("spin_at")
	t.check(is_equal_approx(sp.w, 0.5) and sp.x > 0.99 and is_equal_approx(sa.x, float(s["a0"])),
		"the speed and angle go to the graphics card")
	var stamp := SpinParts.part("stamp.stem", DriveViews.part_mesh("stamp.stem"), Vector3.RIGHT, 0.2, 0.0)
	t.check(is_zero_approx(SpinParts.stamp_lift(stamp, 0.0)) and is_equal_approx(SpinParts.stamp_lift(stamp, TAU * 0.2), 0.1)
		and is_zero_approx(SpinParts.stamp_lift(stamp, TAU * 0.45)), "a stamp rises through most of a half turn, then drops")
	SpinParts.tick()
	t.check(SpinParts.epoch() <= SpinParts.now(), "the shader clock runs from its epoch")
	mi.free()
	(stamp["node"] as Node).free()
