extends RefCounted
## Smoke checks for rain watering tilled plots (RainWater; asked for by
## Block, 2026-12-28): rain tops a plot up and never past "top", a roof and
## snow keep it dry, it dries again once the rain stops, and a crop catching
## up several days counts the rain of those days. Found by
## tests/step_finder.gd; it finds its own site and puts everything back.


static func run(t) -> void:
	print("-- rain waters open plots")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	# Ground dry enough for rain to add to.
	var b := Vector3i(-1, -1, -1)
	for x0 in [560, 250, 700, 130, 850]:
		var s: Vector3i = t._find_flat_site(x0, 330)
		if s.x >= 0 and float(Soil.traits(w, s.x, s.z).get("moisture", 1.0)) < 0.5:
			b = s
			break
	t.check(b.x >= 0, "found flat ground that rain can wet")
	if b.x < 0:
		return
	var was_block := w.get_block(b.x, b.y, b.z)
	var was_fixed := Climate.is_fixed()
	var was_weather := Climate.weather_override()
	var was_hours := a.clock.hours
	var was_frozen := a.survival_frozen
	a.survival_frozen = true
	Climate.set_fixed(false)
	a.clock.hours = maxf(was_hours, 24.0 * 20.0)
	var now := a.clock.hours
	w.set_block(b.x, b.y, b.z, Farming.tilled_id())
	var top := float(RainWater.cfg()["top"])

	Climate.set_weather_override("cloudy")
	var dry := Farming.moisture(a, b)
	t.check(RainWater.water(a, b, now) == 0.0 and not Farming.reading(a, b).contains("Rain has"), "a dry sky adds nothing to a plot (%.2f)" % dry)
	Climate.set_weather_override("rain")
	var wet := Farming.moisture(a, b)
	t.check(wet > dry and absf(wet - top) < 0.001, "steady rain waters an open plot up to %.2f and no further (%.2f -> %.2f)" % [top, dry, wet])
	Climate.set_weather_override("storm")
	t.check(absf(Farming.moisture(a, b) - top) < 0.001, "a thunderstorm doesn't drown it either")
	t.check(Farming.reading(a, b).contains("Rain has watered it."), "the plot's reading says rain watered it")

	# Poured water still goes on top.
	Climate.set_weather_override("rain")
	var p := Farming.plot(a, b)
	p["wet"] = 0.25
	p["wet_h"] = now
	w.set_block_data(b, Farming.KEY, p, now)
	t.check(Farming.moisture(a, b) > top + 0.05, "water poured on a rained-on plot still makes it wetter (%.2f)" % Farming.moisture(a, b))
	p["wet"] = 0.0
	w.set_block_data(b, Farming.KEY, p, now)

	# Anything overhead that covers keeps the rain off.
	for up in [1, 3]:
		var roof: Vector3i = b + Vector3i(0, up, 0)
		var was_roof := w.get_block(roof.x, roof.y, roof.z)
		w.set_block(roof.x, roof.y, roof.z, VoxelDefs.GRANITE)
		t.check(is_equal_approx(Farming.moisture(a, b), dry) and Farming.reading(a, b).contains("A roof keeps the rain off it."),
			"a block %d above the plot keeps the rain off (%.2f)" % [up, Farming.moisture(a, b)])
		w.set_block(roof.x, roof.y, roof.z, was_roof)

	Climate.set_weather_override("snow")
	t.check(is_equal_approx(Farming.moisture(a, b), dry), "snow doesn't water a plot")

	# The seed's own weather: rain that fell stays a while, then dries.
	Climate.set_weather_override("")
	var rained := -1.0
	var later := -1.0
	for i in range(48, 24 * 120):
		var h := float(i)
		if RainWater.water(a, b, h) < 0.15:
			continue
		rained = h
		# The first moment after it when no rain has fallen for a day.
		for j in range(1, 24 * 30):
			var none := true
			for k in 24:
				if RainWater.rain(w, Vector2i(b.x >> 4, b.z >> 4), i + j + k) > 0.0:
					none = false
					break
			if none:
				later = float(i + j)
				break
		if later > 0.0:
			break
	t.check(rained > 0.0 and later > rained, "the test world has a rain spell and a dry day after it (hours %d and %d)" % [int(rained), int(later)])
	if later > 0.0:
		var w0 := RainWater.water(a, b, later)
		var w1 := RainWater.water(a, b, later + 24.0)
		t.check(w1 < w0 * 0.6 or w0 == 0.0, "a dry day halves the rain left in a plot (%.3f -> %.3f)" % [w0, w1])
		# Worked out, not stored: a co-op client or a fresh load gets the same.
		var kept := RainWater.water(a, b, rained)
		Engine.remove_meta(RainWater.META)
		t.check(is_equal_approx(RainWater.water(a, b, rained), kept) and w.get_block_data(b, Farming.KEY)[0].get("wet", 0.0) == 0.0,
			"rain water is worked out from the weather, nothing is written to the plot")
		# A crop catching up reads the rain of the days it missed.
		var dried := later
		while dried < later + 24.0 * 60.0 and RainWater.water(a, b, dried) > 0.005:
			dried += 1.0
		a.clock.hours = dried
		var missed := Farming.suits_over(a, b, "nettle", rained, a.clock.hours)
		var just_now := Farming.suits(a, b, "nettle")
		t.check(missed > just_now, "a crop catching up after rain fares better than the dry ground of today (%.2f vs %.2f)" % [missed, just_now])

	Climate.set_fixed(true)
	t.check(RainWater.water(a, b, now) == 0.0, "a fixed climate never rains on a plot")
	w.set_block_data(b, Farming.KEY, {}, now)
	w.set_block(b.x, b.y, b.z, was_block)
	Climate.set_weather_override(was_weather)
	Climate.set_fixed(was_fixed)
	a.clock.hours = was_hours
	a.survival_frozen = was_frozen
