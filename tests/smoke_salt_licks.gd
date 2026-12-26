extends RefCounted
## Smoke checks for grazing animals coming to salt springs (Block, question
## 2015 (b), 2026-12-23; SaltLicks): a deer herd's leader within reach of a
## spring sets off for it now and then, walks there, licks a while on the
## crust and goes back to its routes; animals that don't take salt, or are
## too far off, never do; spawns near a spring come to it. The first map has
## no salt spring, so this lays one in the generator's cache on flat ground
## for the step and puts the cache back after. Kept in its own file; run
## from smoke_test.gd with `t` = the smoke test; passes run alone (--only).


static func run(t, site: Vector3i) -> void:
	print("-- salt licks: deer, goats and sheep come to salt springs (question 2015)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the salt lick tests")
	if site == Vector3i(-1, -1, -1):
		return
	var sx := float(site.x) + 0.5
	var sz := float(site.z) + 0.5
	var sr := WorldGenerator.region_of_column(Vector2i(site.x >> 4, site.z >> 4))
	var had: PackedFloat32Array = w.gen._net_salt.get(sr, PackedFloat32Array())
	w.gen._net_salt[sr] = PackedFloat32Array([sx, sz, 1.5, float(site.y)])
	var saved_hours: float = a.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	# The player stands well away, so no animal here takes fright.
	a.players[1]["pos"] = Vector3(sx + 400.0, saved_pos.y, sz + 400.0)

	var d := SaltLicks.of("red_deer")
	t.check(not d.is_empty() and SaltLicks.of("hare").is_empty() and not SaltLicks.of("goat").is_empty() and not SaltLicks.of("sheep").is_empty(),
		"deer, goats and sheep come to salt, hares don't")
	var s := SaltLicks.nearest(a, Vector3(sx + 40.0, 0, sz), 250.0)
	t.check(s.z > 0.0 and is_equal_approx(s.x, sx), "the spring is found from 40 m off")
	t.check(SaltLicks.nearest(a, Vector3(sx + 400.0, 0, sz), 250.0).z <= 0.0, "and not from 400 m")

	_set_season(a, "summer")
	_set_hour(a, 22.0)   # deer are out from late afternoon to morning
	var deer_at = _ground(a, sx + 30.0, sz)
	t.check(deer_at != null, "there is ground for a deer 30 m from the spring")
	if deer_at == null:
		_restore(a, w, sr, had, saved_hours, saved_pos)
		return
	var deer := Animals.make("red_deer", deer_at)
	deer["until_h"] = a.clock.hours
	var did := ents.add(deer)
	var e: Dictionary = ents.get_entity(did)
	# A trip starts by the hourly roll: about one summer day in three.
	var started := 0
	for i in 24 * 20:
		SaltLicks.goal(a, e)
		if e.has("lick"):
			started += 1
			e.erase("lick")
			e.erase("lick_rest_h")
		a.clock.hours += 1.0
	t.check(started >= 2 and started <= 16, "a red deer near a spring sets off for it now and then in summer (%d trips in 20 days)" % started)
	# It walks there, licks a while on the crust, then goes on its way.
	_set_hour(a, 22.0)
	e["state"] = "idle"
	e["until_h"] = a.clock.hours
	SaltLicks.start(a, e, s)
	var arrived := false
	var left := false
	for i in 6000:
		Animals.step(a, e, 0.2)
		a.clock.hours += 0.2 * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		if SaltLicks.at_spring(e):
			arrived = true
		if arrived and not e.has("lick"):
			left = true
			break
	t.check(arrived, "the deer walks to the spring's crust (%.1f m off)" % Vector2((e["pos"] as Vector3).x - sx, (e["pos"] as Vector3).z - sz).length())
	t.check(left and float(e.get("lick_rest_h", -1.0)) > a.clock.hours, "after licking a while it goes back to its routes, with no new trip for a day")
	ents.remove(did)

	# Too far off, or a hare: never.
	var far_at = _ground(a, sx + 320.0, sz)
	if far_at != null:
		var fd := Animals.make("red_deer", far_at)
		var fid := ents.add(fd)
		var fe: Dictionary = ents.get_entity(fid)
		for i in 24 * 10:
			SaltLicks.goal(a, fe)
			a.clock.hours += 1.0
		t.check(not fe.has("lick"), "a deer beyond its draw distance never sets off")
		ents.remove(fid)
	var hare := Animals.make("hare", deer_at)
	var hid := ents.add(hare)
	var he: Dictionary = ents.get_entity(hid)
	for i in 24 * 10:
		SaltLicks.goal(a, he)
		a.clock.hours += 1.0
	t.check(not he.has("lick"), "a hare never goes to lick salt")
	ents.remove(hid)

	# Spawning near a spring: at the spring itself when it is close, on its
	# side of the player when it is further.
	_set_season(a, "summer")
	var near_pp := Vector3(sx + 30.0, float(site.y) + 1.0, sz)
	var at_spring := 0
	var toward := 0
	var tries := 0
	for i in 200:
		a.clock.hours += 1.0 / 60.0
		var spot = SaltLicks.spawn_spot(a, "red_deer", near_pp, 1.3, 36.0, i % 8)
		if spot != null:
			tries += 1
			if (spot as Vector3).y > 0.5 and Vector2((spot as Vector3).x - sx, (spot as Vector3).z - sz).length() <= 1.5 + SaltSprings.CRUST_M:
				at_spring += 1
	var far_pp := Vector3(sx + 200.0, float(site.y) + 1.0, sz)
	for i in 200:
		a.clock.hours += 1.0 / 60.0
		var spot = SaltLicks.spawn_spot(a, "red_deer", far_pp, 1.3, 36.0, i % 8)
		if spot != null and (spot as Vector3).x < far_pp.x - 20.0:
			toward += 1
	t.check(tries > 20 and at_spring == tries, "a spawn near a spring often comes as a herd already on its crust (%d of %d)" % [at_spring, tries])
	t.check(toward > 20, "further off, spawns come on the spring's side of the player (%d)" % toward)
	_set_season(a, "winter")
	var winter := 0
	for i in 200:
		a.clock.hours += 1.0 / 60.0
		if SaltLicks.spawn_spot(a, "red_deer", near_pp, 1.3, 36.0, i % 8) != null:
			winter += 1
	t.check(winter < tries / 4, "in winter red deer hardly come (%d against %d in summer)" % [winter, tries])
	_restore(a, w, sr, had, saved_hours, saved_pos)


static func _restore(a: GameAuthority, w: VoxelWorld, sr: Vector2i, had: PackedFloat32Array, hours: float, pos: Vector3) -> void:
	if had.is_empty():
		w.gen._net_salt.erase(sr)
	else:
		w.gen._net_salt[sr] = had
	a.clock.hours = hours
	a.players[1]["pos"] = pos


static func _set_season(a: GameAuthority, season: String) -> void:
	for i in 120:
		if Calendar.season(a.clock.hours) == season:
			return
		a.clock.hours += 24.0


static func _set_hour(a: GameAuthority, hour: float) -> void:
	a.clock.hours += fposmod(hour - a.clock.hour_of_day(), 24.0)


static func _ground(a: GameAuthority, x: float, z: float) -> Variant:
	return Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, float(a.world.size_blocks.y) - 1.0))
