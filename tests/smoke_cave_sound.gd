extends RefCounted
## Smoke checks for cave sounds (asked for by Block, 2026-12-18): the sky's
## sounds fading underground, the still-air loop, water dripping from the
## roof (into a pool when one is near) and the echo. Kept in their own file
## so parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- cave sounds: drips, still air, echo, the sky's sounds fading")
	_files(t)
	_rules(t)
	_world(t)
	_echo_bus(t)


static func _files(t) -> void:
	var air := Ambience.load_sound(String(Ambience.cfg("cave")["air_file"]), true) as AudioStreamWAV
	t.check(air != null and air.loop_mode == AudioStreamWAV.LOOP_FORWARD and air.get_length() >= 10.0, "the cave air sound loads as a long loop")
	var dc: Dictionary = Ambience.cfg("cave")["drips"]
	var drips := 0
	var short := true
	for f in (dc["files"] as Array) + [dc["pool_file"]]:
		var s := Ambience.load_sound(String(f), false)
		if s != null:
			drips += 1
			short = short and s.get_length() < 1.0
	t.check(drips == 4 and short, "three drips on rock and one into a pool load, each under a second")


static func _rules(t) -> void:
	var base := {"pos": Vector3(100, 30, 100), "hour": 12.0, "day": 1.0, "structure": "none", "under": false,
		"trees": 12, "tree_pos": [], "stream_m": INF, "pond_m": INF, "fires": [],
		"weather": {"precip": 0.6, "wind": 0.5, "kind": "rain"}, "wind": {"mean_ms": 8.0, "gust": 0.5}}
	var lv := Ambience.levels(base)
	t.check(float(lv["cave"]) == 0.0 and float(lv["outside"]) == 1.0 and int(lv["drip_spots"]) == 0
		and float((lv["echo"] as Dictionary)["wet"]) == 0.0 and float(lv["cave_air"]) == 0.0,
		"in the open (no sky share given) there are no cave sounds and no echo")
	var deep := base.duplicate()
	deep["sky"] = 0.0
	deep["room_m"] = 5.0
	var dv := Ambience.levels(deep)
	var keep := float(Ambience.cfg("cave")["outside_keep"])
	t.check(float(dv["cave"]) == 1.0 and float(dv["wind"]) <= float(lv["wind"]) * keep + 0.001
		and float(dv["rain"]) + float(dv["rain_heavy"]) < (float(lv["rain"]) + float(lv["rain_heavy"])) * 0.2
		and float(dv["birds"]) < float(lv["birds"]) * 0.2 and float(dv["leaves"]) < float(lv["leaves"]) * 0.2,
		"deep in a cave the wind, rain, leaves and birds fade to a whisper (wind %.2f from %.2f)" % [float(dv["wind"]), float(lv["wind"])])
	t.check(float(dv["cave_air"]) > 0.5 and int(dv["drip_spots"]) == int(Ambience.cfg("cave")["drips"]["max_spots"]),
		"deep in a cave the still air hums and water drips from %d places" % int(dv["drip_spots"]))
	var mouth := deep.duplicate()
	mouth["sky"] = 0.75
	var mv := Ambience.levels(mouth)
	t.check(float(mv["cave"]) > 0.0 and float(mv["cave"]) < 1.0 and float(mv["wind"]) > float(dv["wind"]) and int(mv["drip_spots"]) < int(dv["drip_spots"]),
		"just inside the mouth the outside is still heard and fewer drips (cave %.2f)" % float(mv["cave"]))
	var tight := Ambience.echo_for(1.0, 1.5)
	var hall := Ambience.echo_for(1.0, 14.0)
	t.check(float(tight["wet"]) > 0.05 and float(hall["wet"]) > float(tight["wet"]) and float(hall["room"]) > float(tight["room"])
		and float(hall["predelay_ms"]) > float(tight["predelay_ms"]),
		"a big chamber echoes longer and louder than a tight passage (wet %.2f vs %.2f)" % [float(hall["wet"]), float(tight["wet"])])
	t.check(float(Ambience.echo_for(0.0, 14.0)["wet"]) == 0.0, "no echo out under the sky")
	var caps := Ambience.captions(dv, ["drips"])
	t.check(caps.has("Water dripping") and caps.has("Still cave air"), "sound captions name the drips and the cave air (%s)" % [caps])


static func _world(t) -> void:
	var w: VoxelWorld = t.world
	# The deepest roomy spot in the built caves.
	var deep := Vector3i(0, -1, 0)
	var deepest := 0
	var pool := Vector3i(0, -1, 0)
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() < 7:
			continue
		var hs: PackedInt32Array = col[0]
		var carves: Dictionary = col[6]
		for ci in carves:
			var sp: PackedInt32Array = carves[ci]
			var x: int = cc.x * 16 + (int(ci) & 15)
			var z: int = cc.y * 16 + (int(ci) >> 4)
			for s in range(0, sp.size(), 2):
				if sp[s + 1] - sp[s] >= 3 and hs[int(ci)] - sp[s + 1] > deepest:
					deepest = hs[int(ci)] - sp[s + 1]
					deep = Vector3i(x, sp[s], z)
		if pool.y < 0 and col.size() > 7 and not (col[7] as Dictionary).is_empty():
			var pk: int = (col[7] as Dictionary).keys()[0]
			pool = Vector3i(cc.x * 16 + (pk & 15), int(col[7][pk]), cc.y * 16 + (pk >> 4))
	t.check(deep.y > 0, "a deep cave passage is found for the sound checks (roof %d blocks)" % deepest)
	if deep.y <= 0:
		return
	var ear := Vector3(deep) + Vector3(0.5, 1.5, 0.5)
	w.prefill(w.columns_near(ear, 24.0))
	var room := Ambience.room_m(w, ear, int(Ambience.cfg("cave")["echo"]["probe_m"]))
	var open_room := Ambience.room_m(w, Vector3(ear.x, w.gen_height(deep.x, deep.z) + 2.5, ear.z), int(Ambience.cfg("cave")["echo"]["probe_m"]))
	t.check(room > 0.4 and room < open_room, "a cave passage is closer around the ear than the hill top above it (%.1f m vs %.1f m)" % [room, open_room])
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var found := 0
	var roofed := 0
	var near := 0
	var dm: Array = Ambience.cfg("cave")["drips"]["distance_m"]
	for i in 12:
		var sp := Ambience.drip_spot(w, Vector3(deep) + Vector3(0.5, 0.0, 0.5), null, rng)
		if sp.is_empty():
			continue
		found += 1
		var p: Vector3 = sp["pos"]
		if Vector2(p.x - deep.x - 0.5, p.z - deep.z - 0.5).length() <= float(dm[1]) + 1.5:
			near += 1
		for yy in range(floori(p.y) + 1, floori(p.y) + int(Ambience.cfg("cave")["drips"]["roof_up_m"]) + 2):
			if Ambience._stops(w, floori(p.x), yy, floori(p.z)):
				roofed += 1
				break
	t.check(found > 0 and roofed == found and near == found, "drips fall near the ear from rock overhead (%d of 12 tries found a spot)" % found)
	if pool.y >= 0:
		var pc := Ambience.cave_context(w, Vector3(pool) + Vector3(0.5, 1.5, 0.5), 10.0)
		t.check(pc.get("pool_pos") != null and absf((pc["pool_pos"] as Vector3).y - (pool.y + 1.0)) < 0.01,
			"beside a cave pool some drips fall into the water")
		rng.seed = 3
		var into := 0
		for i in 20:
			if bool(Ambience.drip_spot(w, Vector3(pool), pc["pool_pos"], rng).get("pool", false)):
				into += 1
		t.check(into > 3 and into < 17, "about half the drips by a pool fall into it (%d of 20)" % into)
	if t.authority != null and t.authority.players.has(1):
		var a: GameAuthority = t.authority
		var keep: Vector3 = a.players[1]["pos"]
		a.players[1]["pos"] = Vector3(deep) + Vector3(0.5, 0.0, 0.5)
		var t0 := Time.get_ticks_usec()
		var ctx := Ambience.context(a, 1)
		var lv := Ambience.levels(ctx)
		var us := Time.get_ticks_usec() - t0
		t.check(float(ctx["sky"]) < 0.1 and float(lv["cave"]) > 0.9 and float((lv["echo"] as Dictionary)["wet"]) > 0.1,
			"standing deep in a real cave the player hears it as a cave, with an echo (sky %.2f, room %.1f m, read in %d us)" % [float(ctx["sky"]), float(ctx["room_m"]), us])
		a.players[1]["pos"] = Vector3(deep.x + 0.5, w.gen_height(deep.x, deep.z) + 1.0, deep.z + 0.5)
		var up := Ambience.levels(Ambience.context(a, 1))
		t.check(float(up["cave"]) == 0.0 and float((up["echo"] as Dictionary)["wet"]) == 0.0, "on the hill above, no cave sounds")
		a.players[1]["pos"] = keep


static func _echo_bus(t) -> void:
	GameSettings.apply_audio()
	Ambience.apply_echo({"wet": 0.4, "room": 0.8, "predelay_ms": 90.0, "damping": 0.3})
	var bi := AudioServer.get_bus_index(GameSettings.BUS_EFFECTS)
	var rv: AudioEffectReverb = null
	var at := -1
	for k in AudioServer.get_bus_effect_count(bi):
		if AudioServer.get_bus_effect(bi, k) is AudioEffectReverb:
			rv = AudioServer.get_bus_effect(bi, k)
			at = k
	t.check(rv != null and AudioServer.is_bus_effect_enabled(bi, at) and t._approx(rv.wet, 0.4) and t._approx(rv.room_size, 0.8),
		"underground the Effects bus echoes (swings and hits ring in the cave)")
	Ambience.apply_echo({"wet": 0.0})
	t.check(rv != null and not AudioServer.is_bus_effect_enabled(bi, at), "out of the cave the echo is switched off")
	var n := 0
	for k in AudioServer.get_bus_effect_count(bi):
		if AudioServer.get_bus_effect(bi, k) is AudioEffectReverb:
			n += 1
	Ambience.apply_echo({"wet": 0.3})
	var n2 := 0
	for k in AudioServer.get_bus_effect_count(bi):
		if AudioServer.get_bus_effect(bi, k) is AudioEffectReverb:
			n2 += 1
	t.check(n == 1 and n2 == 1, "the echo is one reverb, reused, not stacked")
	Ambience.apply_echo({"wet": 0.0})
