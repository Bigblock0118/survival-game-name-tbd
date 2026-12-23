extends RefCounted
## Smoke checks for wind and the better weather effects (asked for by Block,
## 2026-12-18: "better quality weather effects, visual, physical, and audible"
## and "a wind system to go along with future windmills"). Kept in their own
## file; run from smoke_test.gd with `t` = the smoke test. Turns seasons and
## weather on and puts the fixed climate back at the end.


static func _find_hour(from_h: float, pred: Callable, step := 0.5, limit := 112.0 * 24.0 * 2.0) -> float:
	var h := from_h
	while h < from_h + limit:
		if pred.call(h):
			return h
		h += step
	return -1.0


static func run(t, site: Vector3i) -> void:
	print("-- wind and weather effects")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	var saved_h: float = a.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]

	# --- a fixed climate (the rest of the smoke test) is calm ------------------
	Climate.set_fixed(true)
	t.check(float(Wind.at(100.0)["speed_ms"]) == 0.0 and Wind.dry_mult(100.0) == 1.0 and Wind.fire_mult(100.0) == 1.0
		and Weather.lightning(100.0).is_empty() and Weather.ground_wet(100.0) == 0.0,
		"in a fixed climate there is no wind, lightning or wet ground")

	Climate.set_fixed(false)
	# --- the wind itself -----------------------------------------------------------
	var c := Wind.cfg()
	var calm_h := _find_hour(30.0, func(h: float) -> bool: return float(Wind.at(h)["mean_ms"]) < 3.0)
	var windy_h := _find_hour(30.0, func(h: float) -> bool: return float(Wind.at(h)["mean_ms"]) > 9.0)
	t.check(calm_h > 0.0 and windy_h > 0.0, "the wind has calm spells and windy ones (%.0f h, %.0f h)" % [calm_h, windy_h])
	var w1 := Wind.at(windy_h)
	t.check(Wind.at(windy_h) == w1, "the wind is the same every time it is asked for the same moment (co-op agrees)")
	var dir: Vector2 = w1["dir"]
	t.check(absf(dir.length() - 1.0) < 0.001 and float(w1["speed_ms"]) >= float(w1["mean_ms"]),
		"the wind has a direction and gusts on top of its mean speed")
	t.check(Wind._to_dir(0.0).distance_to(Vector2(0, 1)) < 0.001 and Wind._to_dir(270.0).distance_to(Vector2(1, 0)) < 0.001,
		"a north wind blows south (+z), a west wind blows east (+x)")
	# Mostly from the prevailing quarter over a long run.
	var near_prev := 0
	var gusty := 0
	for i in 400:
		var s := Wind.at(30.0 + float(i) * 3.7)
		if absf(angle_difference(deg_to_rad(float(s["from_deg"])), deg_to_rad(float(c["prevailing_from_deg"])))) <= deg_to_rad(float(c["veer_deg"]) + 1.0):
			near_prev += 1
		if float(s["gust"]) > 0.05:
			gusty += 1
	t.check(near_prev == 400 and gusty > 20 and gusty < 380, "the wind veers about the prevailing west-southwest and gusts come and go (%d of 400)" % gusty)
	t.check(Wind.height_mult(30.0) > 1.0 and Wind.height_mult(2.0) < 1.0 and Wind.height_mult(10.0, "forest") < 1.01
		and Wind.height_mult(2.0, "forest") < Wind.height_mult(2.0, "open") and Wind.height_mult(2.0, "water") > Wind.height_mult(2.0, "open"),
		"wind is stronger high up and over water, weaker near the ground and in forest")

	# --- windmills (the future hook) -------------------------------------------------
	var m: Dictionary = c["windmill"]
	t.check(Wind.power_w(float(m["cut_in_ms"]) - 0.5, 20.0) == 0.0 and Wind.power_w(float(m["furl_ms"]) + 1.0, 20.0) == 0.0
		and Wind.power_w(8.0, 20.0) > Wind.power_w(5.0, 20.0) and is_equal_approx(Wind.power_w(float(m["rated_ms"]) + 3.0, 20.0), Wind.power_w(float(m["rated_ms"]), 20.0)),
		"sails turn above cut-in, give more in stronger wind, hold at the rated speed and furl in a gale")
	var p8 := Wind.power_w(8.0, 20.0)
	t.check(p8 > 500.0 and p8 < 2500.0, "20 m2 of sails in 8 m/s wind give about %d W (a small mill)" % int(p8))
	var here := Vector3(site) + Vector3(0.5, 6.0, 0.5)
	var smp := Wind.sample(w, here, windy_h)
	t.check(smp.has("kind") and smp.has("speed_ms") and smp.has("dir") and float(smp["height_m"]) > 3.0
		and is_equal_approx(Wind.sail_power_w(w, here, 20.0, windy_h), Wind.power_w(float(smp["speed_ms"]), 20.0)),
		"Wind.sample gives the wind at a place and sail_power_w its power (the WaterPower shape)")

	# --- what it does -------------------------------------------------------------------
	var aim := Vector3(dir.y, 0.0, -dir.x)   # across the wind
	var bent := Wind.deflect(windy_h, aim, "throw")
	var bent_arrow := Wind.deflect(windy_h, aim, "shoot")
	t.check(Vector2(bent.x, bent.z).dot(dir) > 0.01 and Vector2(bent_arrow.x, bent_arrow.z).dot(dir) > 0.0
		and Vector2(bent.x, bent.z).dot(dir) > Vector2(bent_arrow.x, bent_arrow.z).dot(dir),
		"a cross wind carries a throw downwind, an arrow less")
	t.check(Wind.deflect(calm_h, aim, "throw").distance_to(aim.normalized()) < 0.02, "in still air a throw flies true")
	t.check(Wind.dry_mult(windy_h) > Wind.dry_mult(calm_h) and Wind.dry_mult(windy_h) <= 1.0 + float(c["dry_max_add"]) + 0.001,
		"wind dries things faster (x%.2f)" % Wind.dry_mult(windy_h))
	t.check(Wind.fire_mult(windy_h) > Wind.fire_mult(calm_h), "wind fans an open fire, so it burns its wood faster")
	var gale_h := _find_hour(30.0, func(h: float) -> bool: return float(Wind.at(h)["speed_ms"]) > float(c["walk"]["from_ms"]) + 3.0)
	if gale_h > 0.0:
		var gd: Vector2 = Wind.at(gale_h)["dir"]
		t.check(Wind.walk_mult(gale_h, Vector3(-gd.x, 0, -gd.y)) < 1.0 and Wind.walk_mult(gale_h, Vector3(gd.x, 0, gd.y)) > 1.0
			and Wind.walk_mult(calm_h, Vector3(-gd.x, 0, -gd.y)) == 1.0,
			"walking into a strong wind is slower, with it a little faster, and a calm changes nothing")
	else:
		t.check(false, "found a strong wind to walk into")

	# --- fire: a fanned fire burns its wood faster ------------------------------------
	var fire := Fires.make_fire(here)
	fire["stage"] = "fuel"
	fire["burn_h"] = 4.0
	var still := fire.duplicate()
	Fires.step(fire, 1.0, Wind.fire_mult(windy_h))
	Fires.step(still, 1.0, 1.0)
	t.check(float(fire["burn_h"]) < float(still["burn_h"]), "a fire in the wind has less burn time left after an hour")

	# --- storms and lightning -----------------------------------------------------------
	var storm_h := _find_hour(30.0, func(h: float) -> bool: return Weather.storminess(Weather.report(h)) > 0.2)
	if storm_h > 0.0:
		var rep := Weather.report(storm_h)
		t.check(bool(rep["storm"]) and str(rep["name"]).begins_with("Thunderstorm"), "warm heavy rain makes a thunderstorm")
		var strikes := 0
		var first := {}
		for i in 120:
			var s := Weather.lightning(storm_h + float(i) / 60.0)
			if not s.is_empty():
				strikes += 1
				if first.is_empty():
					first = s
		t.check(strikes > 0 and float(first["dist_m"]) >= 250.0 and Weather.lightning(float(first["t"])) == first,
			"lightning strikes in a storm (%d in two game hours), the same for everyone" % strikes)
		var th := Ambience.thunder_for(first, "none", false)
		t.check(is_equal_approx(float(th["delay_s"]), float(first["dist_m"]) / 343.0) and float(th["gain"]) > 0.0
			and float(Ambience.thunder_for(first, "solid_shelter", false)["gain"]) < float(th["gain"]),
			"thunder comes distance / the speed of sound after the flash, quieter indoors")
		var close := Ambience.thunder_for({"dist_m": 400.0, "power": 1.0}, "none", false)
		var far := Ambience.thunder_for({"dist_m": 5000.0, "power": 1.0}, "none", false)
		var tc: Dictionary = GameData.sound()["thunder"]
		t.check((tc["near_files"] as Array).has(close["file"]) and (tc["far_files"] as Array).has(far["file"]) and float(close["gain"]) > float(far["gain"]),
			"a near strike cracks, a far one rumbles, and it is louder close by")
		# Thunder you can hear (Block, 2026-12-23): the sounds load, every one
		# of them is picked by some strike, the same strike always gets the same
		# one, and a strike at the far edge of a storm is still heard.
		var picked := {}
		var all_load := true
		for i in 40:
			var st := {"t": storm_h + float(i) * 0.0137, "dist_m": 300.0 if i % 2 == 0 else 4000.0, "power": 0.5}
			var tf := Ambience.thunder_for(st, "none", false)
			picked[tf["file"]] = true
			all_load = all_load and Ambience.load_sound(str(tf["file"]), false) != null and tf == Ambience.thunder_for(st, "none", false)
		var edge := Ambience.thunder_for({"t": storm_h, "dist_m": float(Weather.cfg("storms")["far_m"]), "power": 0.5}, "none", false)
		t.check(all_load and picked.size() == (tc["near_files"] as Array).size() + (tc["far_files"] as Array).size()
			and float(edge["gain"]) >= float(tc["min_gain"]) - 0.001 and float(tc["min_gain"]) >= 0.25,
			"thunder sounds load, each is used, the same strike always sounds the same, and the farthest strike is still heard (%d of them picked)" % picked.size())
	else:
		t.check(false, "found a thunderstorm in two years")
	var clear_h := _find_hour(30.0, func(h: float) -> bool: return float(Weather.at(h)["precip"]) == 0.0 and Weather.ground_wet(h) == 0.0, 1.0)
	var after_rain := _find_hour(30.0, func(h: float) -> bool: return float(Weather.at(h)["precip"]) > 0.6 and Climate.air_c(h) > 3.0, 1.0)
	t.check(clear_h > 0.0 and after_rain > 0.0 and Weather.ground_wet(after_rain + 1.0) > 0.3,
		"the ground is wet after rain (%.2f) and dries off again" % (Weather.ground_wet(after_rain + 1.0) if after_rain > 0.0 else 0.0))

	# --- sound -------------------------------------------------------------------------
	var ctx := {"pos": Vector3(0, 20, 0), "hour": 12.0, "day": 1.0, "structure": "none", "under": false,
		"trees": 12, "tree_pos": [], "stream_m": INF, "pond_m": INF, "fires": [], "season": "summer",
		"weather": {"precip": 0.95, "kind": "rain", "wind": 0.6}, "wind": {"mean_ms": 10.0, "gust": 0.5}}
	var lv := Ambience.levels(ctx)
	var light := ctx.duplicate(true)
	light["weather"] = {"precip": 0.2, "kind": "rain", "wind": 0.2}
	var llv := Ambience.levels(light)
	t.check(float(lv["rain_heavy"]) > float(lv["rain"]) and float(llv["rain"]) > float(llv["rain_heavy"]),
		"a downpour plays the heavy rain loop, a shower the light one")
	var roofed := ctx.duplicate(true)
	roofed["structure"] = "covered"
	t.check(float(lv["rain_roof"]) == 0.0 and float(Ambience.levels(roofed)["rain_roof"]) > 0.5,
		"under a roof the rain patters on it")
	t.check(float(lv["leaves"]) > 0.5, "leaves rustle among trees in the wind")
	var bare := ctx.duplicate(true)
	bare["trees"] = 0
	var calm := ctx.duplicate(true)
	calm["wind"] = {"mean_ms": 0.5, "gust": 0.0}
	t.check(float(Ambience.levels(bare)["leaves"]) == 0.0 and float(Ambience.levels(calm)["leaves"]) < 0.1, "no rustling without trees or wind")
	var gusting := ctx.duplicate(true)
	gusting["wind"] = {"mean_ms": 10.0, "gust": 1.0}
	t.check(float(Ambience.levels(gusting)["wind"]) >= float(lv["wind"]), "the wind sound swells in a gust")
	var cap := Ambience.captions(lv, ["thunder"])
	t.check(cap.has("Heavy rain") and cap.has("Leaves rustling") and cap.has("Thunder"), "captions name heavy rain, leaves and thunder")
	for f in ["rain_heavy", "rain_roof", "thunder_near", "thunder_far", "leaves"]:
		t.check(Ambience.load_sound(f, false) != null, "sound %s.wav loads" % f)

	# --- what the player sees --------------------------------------------------------
	t.check(Units.speed(10.0) != "" and (Units.speed(10.0).contains("m/s") or Units.speed(10.0).contains("mph")), "wind speed goes through Units")
	a.clock.hours = windy_h
	var txt := Surroundings.text(Surroundings.report(a, 1))
	t.check(txt.contains("Wind: ") and txt.contains(Wind.compass(float(Wind.at(windy_h)["from_deg"]))),
		"the Surroundings panel names the wind and where it comes from")
	var globals := RenderingServer.global_shader_parameter_get_list()
	t.check(globals.has(&"wind_dir") and globals.has(&"wind_strength") and globals.has(&"wind_gust") and globals.has(&"rain_wet") and globals.has(&"rain_rate"),
		"the wind and wetness shader globals are declared in project.godot")
	# A wet player looks wet (Block, 2026-12-18): film over every mesh, drips.
	var body := PlayerModel.build({}, Callable(), "male")
	(t.root as Window).add_child(body)
	WetLook.apply(body, WetLook.share({"wet": 80.0}))
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	var filmed := 0
	for mi in meshes:
		if (mi as MeshInstance3D).material_overlay != null:
			filmed += 1
	var drips := body.get_node_or_null("wet_drips") as CPUParticles3D
	t.check(meshes.size() > 5 and filmed == meshes.size() and drips != null and drips.emitting,
		"a soaked player's body and clothes look wet and drip (%d meshes)" % meshes.size())
	WetLook.apply(body, WetLook.share({"wet": 0.0}))
	t.check((meshes[0] as MeshInstance3D).material_overlay == null and not drips.emitting and is_equal_approx(WetLook.share({"wet": 50.0}), 0.5),
		"dry again, the wet look and the drips go")
	body.queue_free()
	var wv := WeatherView.new()
	(t.root as Window).add_child(wv)
	wv.update(windy_h, here, 0.5, 180.0)
	t.check(wv.strength > 0.0 and is_equal_approx(wv.strength, clampf(float(Wind.at(windy_h, Weather.place(wv.world, here))["mean_ms"]) / WeatherView.STRENGTH_FULL_MS, 0.0, 1.0)),
		"WeatherView passes the local wind (question 203) to the shaders")
	# The far plane cuts away whatever of the cloud deck reaches past it,
	# which leaves a hole in the clouds overhead (Kyle, 2026-12-21).
	var deck_far := 0.0
	for v in (wv.clouds.mesh as SphereMesh).get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		deck_far = maxf(deck_far, (wv.clouds.global_transform * v).distance_to(wv.clouds.global_position))
	t.check(wv.clouds.visible and deck_far > 90.0 and deck_far < 180.0,
		"the whole cloud deck is inside the camera's far plane (%.0f of 180 m)" % deck_far)
	# The drops' ground map (the scene drawn again from above) is drawn only
	# while drops or flakes fall (snow and low sun GPU pass, 2026-12-23).
	var held := Climate.weather_override()
	Climate.set_weather_override("clear")
	wv.update(windy_h, here, 0.5, 180.0)
	t.check(not wv.collider.visible and wv.collider.update_mode == GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
		and not wv.collider.follow_camera_enabled, "in dry weather the drops' ground map is not drawn again each frame")
	Climate.set_weather_override("snow")
	wv.update(windy_h, here + Vector3(3, 0, 0), 0.5, 180.0)
	t.check(wv.snow.emitting and wv.collider.visible and wv.collider.update_mode == GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
		and wv.collider.global_position.is_equal_approx(here + Vector3(3, 0, 0)), "while snow falls the ground map follows the camera and is drawn every frame")
	Climate.set_weather_override("clear")
	wv.update(windy_h, here, 0.5, 180.0)
	t.check(not wv.snow.emitting and wv.collider.visible, "the last flakes still land on roofs after the snow stops")
	wv.update(windy_h, here, wv.snow.lifetime + 1.0, 180.0)
	t.check(not wv.collider.visible, "once they have all landed the ground map stops")
	Climate.set_weather_override(held)
	wv.queue_free()

	# --- F6 weather and season controls (Block, 2026-12-18) --------------------
	var fine_h := _find_hour(30.0, func(hh: float) -> bool: return float(Weather.at(hh)["precip"]) == 0.0)
	var natural: Dictionary = Weather.at(fine_h)
	a.debug_set_weather(1, "storm")
	var sr := Weather.report(fine_h)
	t.check(Climate.weather_override() == "storm" and str(sr["kind"]) == "rain" and bool(sr["storm"]) and float(Wind.at(fine_h)["mean_ms"]) > 9.0,
		"the debug menu can hold a thunderstorm, with its rain and wind (%s)" % sr["name"])
	var struck := false
	for mn in 240:
		if not Weather.lightning(fine_h + float(mn) / 60.0).is_empty():
			struck = true
			break
	t.check(struck, "a held thunderstorm brings lightning")
	a.debug_set_weather(1, "snow")
	var nr := Weather.report(fine_h)
	t.check(str(nr["kind"]) == "snow" and Climate.day_mean_c(fine_h) < 0.0, "held snow is cold enough to fall as snow")
	a.debug_set_weather(1, "clear")
	t.check(float(Weather.at(fine_h)["cloud"]) == 0.0 and float(Weather.at(fine_h)["precip"]) == 0.0, "held clear weather has no cloud or rain")
	a.debug_set_weather(1, "no such weather")
	t.check(Climate.weather_override() == "", "an unknown preset falls back to the natural weather")
	a.debug_set_weather(1, "rain")
	var ns := NetSync.new(w, t.entities, a, a.clock)
	var shared: Dictionary = ns.shared_state()
	Climate.set_weather_override("")
	NetSync.apply({"state": {"climate": shared["climate"]}}, w, t.entities, a, 1)
	t.check(str(shared["climate"]["weather"]) == "rain" and Climate.weather_override() == "rain",
		"held weather reaches co-op players through the shared state")
	Climate.set_fixed(true)
	t.check(float(Weather.at(fine_h)["precip"]) == 0.0, "a fixed climate (tests) ignores held weather")
	Climate.set_fixed(false)
	a.debug_set_weather(1, "")
	t.check(Weather.at(fine_h) == natural and float(Weather.at(fine_h)["precip"]) == 0.0, "Natural gives the clock's own weather back")
	var ok_seasons := true
	for start in [0.0, 13.5, 30.0 * 24.0 + 7.0, 100.0 * 24.0]:
		for i in 4:
			var dh: float = DebugMenu.hours_to_season(float(start), i)
			var to: float = float(start) + dh
			if Calendar.season_index(to) != i or Calendar.day_of_season(to) != 1 or dh < 24.0 - 0.001 \
					or not is_equal_approx(fposmod(to, 24.0), fposmod(start, 24.0)):
				ok_seasons = false
	t.check(ok_seasons, "the season jumps land on the first day of each season at the same time of day, always ahead")

	Climate.set_fixed(true)
	RenderingServer.global_shader_parameter_set("wind_strength", 0.0)
	a.clock.hours = saved_h
	a.survived_until = saved_h
	t._stand(saved_pos)
