extends RefCounted
## Smoke checks for the smoke columns over the bands' camps (BandSmoke): a
## stopped column leaves nothing hanging over the camp's fire (Kyle,
## 2026-12-28) and the smoke is dark at night. A found step (own file).


static func run(t) -> void:
	print("-- the smoke over a band's camp clears when it stops, and is dark at night")
	var mesh := BandSmoke.puff_mesh()
	var m: StandardMaterial3D = mesh.material
	# A dead particle is drawn at zero scale, which only this flag honours.
	t.check(m.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES and m.billboard_keep_scale,
		"dead puffs shrink to nothing instead of hanging over the fire")
	var p := BandSmoke.column(7, mesh)
	t.check(p.scale_amount_curve == null and p.scale_amount_min == 1.0 and p.scale_amount_max == 1.0,
		"a live puff is drawn at its mesh's full size")
	p.free()
	var noon := FallMist.daylight({"light_is_moon": false, "light_energy": 1.2, "ambient_energy": 0.6})
	var night := FallMist.daylight({"light_is_moon": true, "light_energy": 0.3, "ambient_energy": 0.1})
	t.check(BandSmoke.tint(noon).is_equal_approx(Color.WHITE), "by day the smoke keeps its own grey")
	t.check(BandSmoke.tint(night).get_luminance() < 0.2 and BandSmoke.tint(night).a == 1.0,
		"at night it is dark, not glowing (%.2f)" % BandSmoke.tint(night).get_luminance())
