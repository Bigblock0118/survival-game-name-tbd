extends RefCounted
## Smoke checks for Block's answers to the second code review's questions
## (2026-12-19): predators and scavengers sense about 12 m (Q730), a game
## minute's fire spread rolls over frames with the same outcome (Q732), and
## kept animals far from every player step a few times a second (Q733).
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.

const MINUTE := 1.0 / 60.0
const SPREAD := "res://tests/smoke_fire_spread.gd"


static func run(t, site: Vector3i) -> void:
	print("-- Review answers: sense ranges, fire spread over frames, far kept animals")
	_sense_ranges(t)
	_near_few(t)
	_spread_over_frames(t, site)
	_far_kept(t, site)


## Q730: about 12 m, as playtests had (wolves 16 m, past their 12 m rush).
static func _sense_ranges(t) -> void:
	var fox := Predators.cfg("fox")
	var wolf := Predators.cfg("wolf")
	var sc: Dictionary = GameData.animals_cfg("scavenge")
	var wi: Dictionary = GameData.animals_cfg("walk_ins")
	t.check(float(fox["sense_m"]) == 12.0 and float(wolf["sense_m"]) == 16.0,
		"foxes sense prey 12 m off and wolves 16 m (question 730)")
	t.check(float(wolf["sense_m"]) > float(wolf["rush_m"]), "a wolf still senses prey before it is close enough to rush")
	t.check(float(sc["look_m"]) == 12.0 and float(wi["look_m"]) == 12.0,
		"scavengers and animals walking into traps or stores look 12 m (question 730)")
	var a: GameAuthority = t.authority
	var spot := Vector3(-6000.5, 60.0, -6000.5)
	var wid := a.entities.add(Animals.make("wolf", spot))
	var near_id := a.entities.add(Animals.make("roe_deer", spot + Vector3(9.0, 0, 9.0)))
	var got := Predators.pick_prey(a, a.entities.get_entity(wid), wolf)
	t.check(int(got.get("id", -1)) == near_id, "a wolf finds a deer 12.7 m away (past the 8 m lookup the old bug had)")
	a.entities.remove(near_id)
	var far_id := a.entities.add(Animals.make("roe_deer", spot + Vector3(15.0, 0, 15.0)))
	got = Predators.pick_prey(a, a.entities.get_entity(wid), wolf)
	t.check(got.is_empty(), "a deer 21 m away is past a wolf's sense now")
	a.entities.remove(far_id)
	a.entities.remove(wid)


## near() checks the few entities of a rare type directly (a woodpile search
## beside every spot of a big grass fire); same answers either way.
static func _near_few(t) -> void:
	var em := EntityManager.new()
	var p0 := Vector3(100.0, 10.0, 100.0)
	for i in 3:
		em.add({"type": "test_mark", "pos": p0 + Vector3(i * 0.7, 0, 0)})
	for i in EntityManager.NEAR_FEW_TYPED + 8:
		em.add({"type": "fire", "pos": p0 + Vector3(fposmod(i * 1.37, 6.0), 0, fposmod(i * 2.11, 6.0))})
	var ok := true
	for q in [p0, p0 + Vector3(1.0, 0, 0.5), p0 + Vector3(9.0, 0, 0)]:
		for tn in ["test_mark", "fire"]:
			var want := []
			for id in em.entities:
				var e: Dictionary = em.entities[id]
				if e["type"] == tn and (e["pos"] as Vector3).distance_to(q) <= 1.5:
					want.append(id)
			want.sort()
			var got := em.near(q, 1.5, tn).map(func(e): return int(e["id"]))
			ok = ok and got == want
	t.check(ok, "near() gives the same answers for a type with few entities and one with many")
	em.free()
	t.check(float(FireSpread.cfg()["grass"]["hours"]) < float(Mining.fcfg()["min_h"]),
		"burning grass never lasts long enough to fire-set rock (so Mining.fire_set skips it)")


## Q732: the same grass fire, rolled all at once and a fire a frame, lights
## the same spots (same fire ids, same seeded rolls).
static func _spread_over_frames(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var fs = load(SPREAD)
	var sc: Dictionary = FireSpread.cfg()
	var saved_dry := float(sc["fixed_dryness"])
	var saved_base := float(sc["base_per_hour"])
	var saved_budget := FireSpread.budget_us(a)
	a.fire_spread = true
	sc["fixed_dryness"] = 1.0
	sc["base_per_hour"] = 200.0
	fs._clear_wild(a)
	var spot: Vector3i = fs._grass_patch(a, w, site)
	t.check(spot.x > -9999, "found tall grass to burn for the frame-budget check")
	if spot.x > -9999:
		var stand := {}
		for c in FireSpread.candidates(a, Vector3(spot.x + 0.5, spot.y + 1.0, spot.z + 0.5), 1.0):
			if c["kind"] == "grass" and c["at"] == spot:
				stand = c
		var first_id := a.entities.next_id
		# All at once (no budget).
		FireSpread.set_budget_us(a, 0)
		FireSpread.ignite(a, stand)
		var at_once := []
		for i in 4:
			Fires.step_all(a, MINUTE)
			at_once.append(_burning(a))
		fs._clear_wild(a)
		# The same fire again with the same ids, one fire's rolls a frame.
		a.entities.next_id = first_id
		FireSpread.set_budget_us(a, 1)
		FireSpread.ignite(a, stand)
		var framed := []
		var most_frames := 0
		var was_pending := false
		for i in 4:
			Fires.step_all(a, MINUTE)
			var frames := 0
			while FireSpread.pending(a) and frames < 1000:
				was_pending = true
				FireSpread.work(a)
				frames += 1
			most_frames = maxi(most_frames, frames)
			framed.append(_burning(a))
		t.check(was_pending and most_frames > 1, "a minute's spread with a small budget is rolled over several frames (%d)" % most_frames)
		t.check(framed == at_once and (at_once[3] as Dictionary).size() > 1,
			"rolled over frames, the fire lights the same spots as rolled at once (%s)" % [(at_once[3] as Dictionary).size()])
		# A save finishes a minute still rolling.
		Fires.step_all(a, MINUTE)
		var left := FireSpread.pending(a)
		SaveSystem.snapshot(w, a.entities, a, a.clock)
		t.check(left and not FireSpread.pending(a), "saving rolls what is left of the minute's spread first")
		fs._clear_wild(a)
	FireSpread.set_budget_us(a, saved_budget)
	sc["fixed_dryness"] = saved_dry
	sc["base_per_hour"] = saved_base
	a.fire_spread = false


## Burning wild fires: key -> id.
static func _burning(a: GameAuthority) -> Dictionary:
	var out := {}
	for f in a.entities.typed("fire"):
		if FireSpread.is_wild(f) and FireSpread.SOURCES.has(str(f["stage"])):
			out[str(f["key"])] = int(f["id"])
	return out


## Q733: a kept animal more than 64 m from every player banks its time and
## steps 0.2 s at a time, and walks as far as one near a player.
static func _far_kept(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var gy := a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 3.0)
	var start := Vector3(site.x + 0.5, gy, site.z + 0.5)
	var goat := Animals.make("goat", start)
	goat["kept"] = true
	goat["owner"] = 1
	var id := a.entities.add(goat)
	var e := a.entities.get_entity(id)
	a.players[1]["pos"] = start
	t.check(Animals.far_from_players(a, start + Vector3(70, 0, 0)) and not Animals.far_from_players(a, start + Vector3(60, 0, 0)),
		"far from players means more than 64 m from every one")
	var walked := []
	for far in [false, true]:
		a.players[1]["pos"] = start + (Vector3(100, 0, 0) if far else Vector3(4, 0, 0))
		e["pos"] = start
		e["state"] = "walk"
		e["goal"] = start + Vector3(0, 0, 3.0)
		e.erase("prog")
		a.remove_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else null
		for i in 30:
			Animals.step_all(a, MINUTE)
		var fm: Dictionary = a.get_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else {}
		if far:
			var phase := fposmod(float(id) * 0.618, 1.0) * Animals.FAR_STEP_S
			var want := fposmod(phase + 30.0 * MINUTE, Animals.FAR_STEP_S)
			t.check(fm.has(id) and absf(float(fm[id]) - want) < 0.001,
				"a kept animal far from players banks its time and steps every %.1f s, losing none (%.3f vs %.3f)" % [Animals.FAR_STEP_S, float(fm.get(id, -1.0)), want])
		else:
			t.check(not fm.has(id), "a kept animal near a player steps every frame")
		walked.append(Vector2((e["pos"] as Vector3).x - start.x, (e["pos"] as Vector3).z - start.z).length())
	t.check(float(walked[0]) > 0.2 and absf(float(walked[1]) - float(walked[0])) < 0.35,
		"far from players it walks about as far as near one (%.2f vs %.2f m in 0.5 s)" % [float(walked[1]), float(walked[0])])
	a.entities.remove(id)
	a.remove_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else null
	# Wild animals past FAR_WILD_M do the same, ten steps a second (the
	# performance patch, Kyle, 2026-12-20).
	var wild := Animals.make("boar", start)
	var wid := a.entities.add(wild)
	var we := a.entities.get_entity(wid)
	var wwalked := []
	# A calm one between CALM_NEAR_M and FAR_WILD_M banks its time the same
	# way (the trim pass, asked for by Block, 2026-12-20); nearer than
	# CALM_NEAR_M it steps every frame.
	for far in [false, true]:
		a.players[1]["pos"] = start + (Vector3(Animals.FAR_WILD_M + 8.0, 0, 0) if far else Vector3(Animals.CALM_NEAR_M - 5.0, 0, 0))
		we["pos"] = start
		we["state"] = "walk"
		we["goal"] = start + Vector3(0, 0, 3.0)
		we["until_h"] = a.clock.hours + 1.0
		we.erase("prog")
		a.remove_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else null
		for i in 30:
			Animals.step_all(a, MINUTE)
		var fm: Dictionary = a.get_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else {}
		if far:
			var phase := fposmod(float(wid) * 0.618, 1.0) * Animals.FAR_WILD_STEP_S
			var want := fposmod(phase + 30.0 * MINUTE, Animals.FAR_WILD_STEP_S)
			t.check(fm.has(wid) and absf(float(fm[wid]) - want) < 0.001,
				"a wild animal more than %d m from every player banks its time and steps every %.1f s, losing none (%.3f vs %.3f)" % [int(Animals.FAR_WILD_M), Animals.FAR_WILD_STEP_S, float(fm.get(wid, -1.0)), want])
		else:
			t.check(not fm.has(wid), "a wild animal nearer than that steps every frame")
		wwalked.append(Vector2((we["pos"] as Vector3).x - start.x, (we["pos"] as Vector3).z - start.z).length())
	t.check(absf(float(wwalked[1]) - float(wwalked[0])) < 0.2,
		"far off it walks about as far as nearer (%.2f vs %.2f m in 0.5 s)" % [float(wwalked[1]), float(wwalked[0])])
	# Calm and out of reach (CALM_NEAR_M to FAR_WILD_M): ten steps a second;
	# fleeing at the same spot: every frame again.
	var mid := start + Vector3((Animals.CALM_NEAR_M + Animals.FAR_WILD_M) * 0.5, 0, 0)
	for state in ["walk", "flee"]:
		a.players[1]["pos"] = mid
		we["pos"] = start
		we["state"] = state
		we["goal"] = start + Vector3(0, 0, 3.0)
		we["until_h"] = a.clock.hours + 1.0
		we["flee_h"] = a.clock.hours + 1.0
		a.remove_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else null
		t.check(Animals.calm_unseen(a, we) == (state == "walk"), "a %s wild boar %d m from the player %s calm and out of reach" % [state, int(mid.x - start.x), "is" if state == "walk" else "isn't"])
		Animals.step_all(a, MINUTE)
		var fm2: Dictionary = a.get_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else {}
		t.check(fm2.has(wid) == (state == "walk"), "a %s wild animal between %d and %d m from every player %s" % [state, int(Animals.CALM_NEAR_M), int(Animals.FAR_WILD_M), "banks its time (ten steps a second)" if state == "walk" else "steps every frame"])
	var fox := Animals.make("fox", start)
	t.check(not Animals.calm_unseen(a, fox), "a predator always steps every frame within %d m" % int(Animals.FAR_WILD_M))
	a.entities.remove(wid)
	a.remove_meta(Animals.FAR_META) if a.has_meta(Animals.FAR_META) else null
	a.players[1]["pos"] = saved_pos
