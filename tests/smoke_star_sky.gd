extends RefCounted
## Smoke checks for the turning sky and reading it for the way (SkyLight
## star_*, SkyReading; Kyle, 2026-12-24: finding your way at sea by the
## stars): the still star stands over north at the sky's latitude and climbs
## going north, stars turn round it from east to west, the Plough's pointers
## point at it, and I at the sky names what you look at. Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- the turning sky (Kyle, 2026-12-24)")
	var c := SkyLight.star_cfg()
	t.check(not c.is_empty() and c.has("pole") and (c["groups"] as Array).size() >= 2, "lighting.json has the turning sky: the still star and its groups")
	var mid_z := WorldGenerator.TILT_SOUTH * 0.5   # the start band's middle (latitude 0)
	var lat0 := SkyLight.star_lat_deg(mid_z)
	t.check(is_equal_approx(lat0, float(SkyLight.cfg()["sun"]["latitude_deg"])), "at the start band the stars' latitude is the sky's (%.1f)" % lat0)
	var far_n := SkyLight.star_lat_deg(-20000.0)
	t.check(far_n > lat0 + 5.0 and far_n <= float(c.get("pole_max_deg", 80.0)), "far north the still star stands higher (%.1f over %.1f)" % [far_n, lat0])
	var pole := SkyLight.pole_dir(lat0)
	t.check(absf(pole.x) < 0.001 and pole.z < 0.0, "the still star is due north (-Z)")
	t.check(absf(SkyLight.elevation_deg(pole) - lat0) < 0.01, "the still star stands as high as the latitude")
	# Turning: the still star stays put, a star on the equator moves east to west.
	var t0 := SkyLight.star_turn(24.0 * 3.0 + 22.0)
	var t1 := SkyLight.star_turn(24.0 * 3.0 + 23.0)
	var s0 := SkyLight.named_stars(t0, lat0)
	var s1 := SkyLight.named_stars(t1, lat0)
	t.check(((s0[0][0] as Vector3) - (s1[0][0] as Vector3)).length() < 0.03, "the still star barely moves in an hour")
	var e0 := SkyLight.star_dir(0.0, 0.0, 0.0, lat0)   # on the meridian, due south
	var e1 := SkyLight.star_dir(0.0, 0.0, TAU / 24.0, lat0)
	t.check(e0.z > 0.5 and e1.x < e0.x - 0.1, "a star in the south moves toward the west as the sky turns")
	var rise := SkyLight.star_dir(0.0, 0.0, -TAU / 4.0, lat0)
	t.check(rise.x > 0.9, "stars on the equator rise in the east")
	t.check(absf(t1 - t0 - TAU / 24.0) < 0.01, "the sky turns about a twenty-fourth of a turn an hour")
	# The Plough's two pointers (its first two stars) line up with the still star.
	var dubhe: Vector3 = s0[1][0]
	var merak: Vector3 = s0[2][0]
	var along := (dubhe - merak).normalized()
	var to_pole := ((s0[0][0] as Vector3) - dubhe).normalized()
	t.check(along.dot(to_pole) > 0.9, "the Plough's pointers point at the still star (%.2f)" % along.dot(to_pole))
	# Reading the sky with I.
	var night_h := 24.0 * 3.0 + 1.0
	var tn := SkyLight.star_turn(night_h)
	var pd: Vector3 = SkyLight.named_stars(tn, lat0)[0][0]
	var said := SkyReading.line(pd, night_h, mid_z, 1.0, 0.0)
	t.check(said.contains("north") and said.contains("fists"), "I at the still star says north lies under it and how high: %s" % said)
	var plough: Vector3 = SkyLight.named_stars(tn, lat0)[5][0]
	if plough.y > 0.3:
		t.check(SkyReading.line(plough, night_h, mid_z, 1.0, 0.0).contains("Plough"), "I at the Plough names it")
	t.check(SkyReading.line(pd, night_h, 0.0, 1.0, 0.9).contains("Cloud"), "under cloud the stars can't be read")
	t.check(SkyReading.line(Vector3(0, -0.5, -1), night_h, 0.0, 1.0, 0.0) == "", "looking down at the ground reads nothing from the sky")
	var morning := 24.0 * 3.0 + 8.0
	var sun := SkyLight.sun_dir(8.0)
	t.check(SkyReading.line(sun, morning, 0.0, 0.0, 0.0).contains("east"), "I at the morning sun says it climbs out of the east")
	var evening := 24.0 * 3.0 + 17.0
	t.check(SkyReading.line(SkyLight.sun_dir(17.0), evening, 0.0, 0.0, 0.0).contains("west"), "I at the afternoon sun says it sinks toward the west")


## From a boat a live map marks far coasts and islands (SeaSighting; Kyle,
## 2026-12-24): squares out past the tier's sight, coarser far off, and only
## while sitting in a boat.
static func sea_sighting(t) -> void:
	print("-- far coasts on the map from a boat (Kyle, 2026-12-24)")
	var a: GameAuthority = t.authority
	var me: Vector3 = a.players[1]["pos"]
	var mp := Quality.make_stack("map_bark")
	Maps.record(a, 1, mp, me, 0.0)
	var pg := Maps.current_page(mp)
	var cell := float(pg["side"]) / int(pg["n"])
	var sight := float(Maps.tier_cfg("map_bark")["sight_m"])
	var far := float(Maps.tier_cfg("map_bark")["sea_sight_m"])
	t.check(far > sight * 4.0, "a bark map sees far further from a boat (%s) than on land (%s)" % [Units.length(far), Units.length(sight)])
	var probe := Maps.cell_of(pg, me.x + sight * 3.0, me.z)
	var g: PackedByteArray = pg["grid"]
	var n := int(pg["n"])
	var before := g[probe.y * n + probe.x] if probe.x >= 0 else 255
	t.check(before == Maps.UNKNOWN, "on land the map doesn't reach %s off" % Units.length(sight * 3.0))
	t.check(SeaSighting.step(a, 1, mp, me) == 0, "without a boat nothing far is marked")
	var mp2 := mp.duplicate(true)
	var k: int = SeaSighting.mark(a, mp, me)[0]
	g = pg["grid"]
	t.check(k > 50 and g[probe.y * n + probe.x] != Maps.UNKNOWN, "from a boat it marks %d squares out to %s" % [k, Units.length(far)])
	var again: int = SeaSighting.mark(a, mp, me)[0]
	t.check(again == 0, "squares just marked are left alone")
	# Spread over frames: a little at a time gives the same page as all at once.
	var row := 0
	var calls := 0
	var worst := 0
	while row >= 0 and calls < 500:
		var t0 := Time.get_ticks_usec()
		row = int(SeaSighting.mark(a, mp2, me, row, SeaSighting.BUDGET_US)[1])
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		calls += 1
	t.check(row < 0 and (Maps.current_page(mp2)["grid"] as PackedByteArray) == (pg["grid"] as PackedByteArray),
		"marked a little at a time (%d calls, worst %d us) it gives the same page as all at once" % [calls, worst])
