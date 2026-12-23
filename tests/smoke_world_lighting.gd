extends RefCounted
## Smoke checks for the world lighting (sun and moon paths, moon phases, the
## look by sun height, the light swapping from sun to moon at night). Kept in
## its own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test. Look only: no gameplay state is touched.


static func run(t) -> void:
	print("-- world lighting")
	var c := SkyLight.cfg()
	# The sun keeps the clock's day: up at the hours GameClock.daylight_at says.
	var rise := SkyLight.elevation_deg(SkyLight.sun_dir(6.6))
	var before := SkyLight.elevation_deg(SkyLight.sun_dir(6.0))
	var set_e := SkyLight.elevation_deg(SkyLight.sun_dir(18.4))
	var after := SkyLight.elevation_deg(SkyLight.sun_dir(19.0))
	t.check(before < 0.0 and rise > 0.0 and set_e > 0.0 and after < 0.0,
		"the sun rises between 06:00 and 06:36 and sets between 18:24 and 19:00, like the clock's daylight")
	var noon := SkyLight.sun_dir(12.5)
	t.check(noon.z > 0.0 and absf(noon.x) < 0.01 and SkyLight.elevation_deg(noon) > 40.0, "at noon the sun stands high in the south")
	t.check(SkyLight.sun_dir(8.0).x > 0.0 and SkyLight.sun_dir(17.0).x < 0.0, "the sun rises in the east and sets in the west")
	# Moon phases: once a month, a third of a 28-day season (Block).
	t.check(t._approx(float(c["moon"]["cycle_days"]) * 3.0, 28.0, 0.01), "the moon goes through its phases three times a season (once a month)")
	var cyc := float(c["moon"]["cycle_days"]) * 24.0
	var p0 := SkyLight.moon_phase(100.0)
	t.check(t._approx(SkyLight.moon_phase(100.0 + cyc), p0, 0.001), "a month later the moon is in the same phase")
	var t_new := fposmod(-float(c["moon"]["start_phase"]), 1.0) * cyc
	var t_full := fposmod(0.5 - float(c["moon"]["start_phase"]), 1.0) * cyc
	t.check(SkyLight.moon_lit(SkyLight.moon_phase(t_new)) < 0.01 and SkyLight.moon_lit(SkyLight.moon_phase(t_full)) > 0.99,
		"the moon is dark at new moon and fully lit at full moon")
	t.check(SkyLight.phase_name(0.5) == "Full moon" and SkyLight.phase_name(0.0) == "New moon" and SkyLight.phase_name(0.25) == "First quarter",
		"phases have names")
	# A full moon rises as the sun sets: high around midnight.
	var full_midnight := floorf(t_full / 24.0) * 24.0 + 24.5
	var fm := SkyLight.moon_dir(full_midnight)
	t.check(SkyLight.elevation_deg(fm) > 30.0, "a full moon stands high at midnight (%.0f deg)" % SkyLight.elevation_deg(fm))
	# The light: the sun by day, the moon by a full-moon night, brighter than a new-moon night.
	var day := SkyLight.state(floorf(t_full / 24.0) * 24.0 + 12.0)
	t.check(not bool(day["light_is_moon"]) and float(day["light_energy"]) > 1.0, "by day the light is the sun")
	var night_full := SkyLight.state(full_midnight)
	var new_midnight := floorf(t_new / 24.0) * 24.0 + 24.5
	var night_new := SkyLight.state(new_midnight)
	t.check(bool(night_full["light_is_moon"]) and float(night_full["light_energy"]) > 0.05,
		"on a full-moon night the moon lights the world and casts the shadows")
	t.check(float(night_new["light_energy"]) < 0.01 and float(night_new["ambient_energy"]) < float(night_full["ambient_energy"]),
		"a new-moon night is darker than a full-moon night")
	t.check(float(night_new["ambient_energy"]) > 0.0, "even a new-moon night keeps some starlight")
	t.check(float(night_new["stars"]) > 0.9 and float(day["stars"]) == 0.0, "stars show at night, not by day")
	t.check(SkyLight.state(full_midnight, 1.8)["ambient_energy"] > SkyLight.state(full_midnight, 0.4)["ambient_energy"],
		"the Night brightness option brightens the night")
	# Dusk: the horizon warms as the sun goes down.
	var dusk: Color = SkyLight.look_at_elevation(0.0)["sky_horizon"]
	var mid: Color = SkyLight.look_at_elevation(40.0)["sky_horizon"]
	t.check(dusk.r - dusk.b > mid.r - mid.b + 0.2, "the horizon glows warm at sunset")
	t.check(SkyLight.mist(6.5) > 0.9 and SkyLight.mist(13.0) == 0.0, "mist lies in the early morning and is gone by midday")
	var oc := SkyLight.state(floorf(t_full / 24.0) * 24.0 + 12.0, 1.0, 1.0)
	t.check(float(oc["light_energy"]) < float(day["light_energy"]) * 0.5, "the overcast hook (weather) dims the sun")
	t.check(GameSettings.option("graphics", "night_brightness").size() > 0 and GameSettings.option("graphics", "bloom").size() > 0
		and GameSettings.option("graphics", "light_shadows").size() > 0, "night brightness, bloom and firelight shadows are Graphics options")
	t.check(not bool(GameSettings.PRESETS[0]["light_shadows"]) and bool(GameSettings.PRESETS[2]["light_shadows"]),
		"firelight shadows are off on Low and on with High")
	# The node builds its sky, light and fog without a scene around it.
	var wl := WorldLighting.new()
	t.get_root().add_child(wl)
	wl.apply_graphics(160.0, true, 60.0, true, 50.0)
	wl.update(full_midnight, Vector3(0, 40, 0), 0.016)
	t.check(wl.env.sky != null and wl.sun.light_energy > 0.0 and wl.sun.basis.z.y > 0.0,
		"WorldLighting points its light down from the moon at night")
	wl.update(floorf(t_full / 24.0) * 24.0 + 9.0, Vector3(0, 40, 0), 0.016)
	t.check(wl.sun.light_energy > 1.0 and wl.sun.basis.z.x > 0.0, "and from the eastern sun in the morning")
	# A light that gives no light draws no shadow pass (snow and low sun GPU
	# pass, 2026-12-23): same picture, half the graphics card's time on lavapipe.
	var lit_shadows := 0
	var dark_unshadowed := 0
	var mismatch := 0
	for q in 24 * 8:
		wl.update(new_midnight - 12.0 + q / 8.0, Vector3(0, 40, 0), 0.016)
		if wl.sun.shadow_enabled != (wl.sun.light_energy > 0.0):
			mismatch += 1
		lit_shadows += int(wl.sun.shadow_enabled)
		dark_unshadowed += int(not wl.sun.shadow_enabled)
	t.check(mismatch == 0 and lit_shadows > 0 and dark_unshadowed > 0,
		"the sun or moon casts shadows exactly while it gives light (%d lit, %d dark samples)" % [lit_shadows, dark_unshadowed])
	# One shadow split while the light is low (Block, question 3300).
	var below := float(c["sun"]["one_split_below_deg"])
	var low_n := 0
	var high_n := 0
	var wrong := 0
	for q in 24 * 8:
		var hh := floorf(t_full / 24.0) * 24.0 + q / 8.0
		wl.update(hh, Vector3(0, 40, 0), 0.016)
		var ly: float = (wl.last["light_dir"] as Vector3).y
		var want := DirectionalLight3D.SHADOW_ORTHOGONAL if ly < sin(deg_to_rad(below)) else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if wl.sun.directional_shadow_mode != want:
			wrong += 1
		if wl.sun.shadow_enabled and want == DirectionalLight3D.SHADOW_ORTHOGONAL:
			low_n += 1
		elif wl.sun.shadow_enabled:
			high_n += 1
	t.check(wrong == 0 and low_n > 0 and high_n > 0,
		"a light below %.0f degrees casts its shadows in one split, higher in two (%d low, %d high lit samples)" % [below, low_n, high_n])
	wl.apply_graphics(160.0, false, 60.0, true, 50.0)
	wl.update(floorf(t_full / 24.0) * 24.0 + 12.0, Vector3(0, 40, 0), 0.016)
	t.check(not wl.sun.shadow_enabled and wl.sun.light_energy > 1.0, "with the Shadows option off the noon sun casts none")
	wl.apply_graphics(160.0, true, 60.0, true, 50.0)
	t.check(wl.sun.shadow_enabled, "and turning it back on brings them back at once")
	# Eye adaptation (Block, question 152): eyes adjust, but a dark night still needs a light.
	var mx := float(c["eyes"]["max_boost"])
	t.check(t._approx(SkyLight.eye_target(day), 1.0), "by day the eye doesn't open up (the tuned look)")
	t.check(t._approx(SkyLight.eye_target(night_new), mx), "on a moonless night it opens as far as it can (x%.1f)" % mx)
	t.check(SkyLight.eye_light(night_new) * mx < SkyLight.eye_light(day) * 0.15,
		"even adjusted, a moonless night is far darker than day: complete darkness still needs a light")
	t.check(SkyLight.eye_target(day, "solid_shelter") > 1.0, "inside a closed shelter by day the eye opens up a little")
	t.check(SkyLight.eye_target(night_new, "none", true) < mx, "beside a fire or a lit torch it opens less")
	wl.update(new_midnight, Vector3(0, 40, 0), 0.0)
	t.check(t._approx(wl.env.tonemap_exposure, mx * float(c.get("exposure", 1.0))), "WorldLighting sets the exposure from the eye")
	wl.apply_graphics(160.0, true, 60.0, true, 50.0, false)
	wl.update(new_midnight, Vector3(0, 40, 0), 0.0)
	t.check(t._approx(wl.env.tonemap_exposure, float(c.get("exposure", 1.0))), "the Eye adaptation option turns it off")
	wl.queue_free()
