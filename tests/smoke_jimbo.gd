extends RefCounted
## Smoke checks for the Jimbo debuff (asked for by Block, 2026-12-23, a joke
## for playtests; Jimbo): the F6 switch, off by default, holds back every
## player with "jimbo" in their name. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Jimbo debuff: the F6 playtest joke")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the Jimbo tests")
	if site == Vector3i(-1, -1, -1):
		return
	var p: Dictionary = a.players[1]
	var had_name := p.has("name")
	var old_name := str(p.get("name", ""))
	var saved_pos: Vector3 = p["pos"]
	var saved_vitals: Dictionary = (p["vitals"] as Dictionary).duplicate(true)
	var gy := w.surface_block_y(site.x + 1, site.z + 1) + 1
	t._stand(Vector3(site.x + 1.5, gy, site.z + 1.5))
	_names_and_data(t, a)
	_effects(t, a, site, gy)
	_meters(t, a)
	_coop(t, a, w)
	_saved(t, a)
	Jimbo.set_on(a, false)
	if had_name:
		p["name"] = old_name
	else:
		p.erase("name")
	p["vitals"] = saved_vitals
	p["pos"] = saved_pos
	a.survival_frozen = false


static func _names_and_data(t, a: GameAuthority) -> void:
	t.check(not Jimbo.is_on(a), "the Jimbo debuff starts off")
	t.check(Jimbo.is_jimbo_name("Jimbo") and Jimbo.is_jimbo_name("big JIMBO 2") and Jimbo.is_jimbo_name("xXjImBoXx"),
		"any name with jimbo in it counts, whatever the capitals")
	t.check(not Jimbo.is_jimbo_name("Jim") and not Jimbo.is_jimbo_name("Bo Jim") and not Jimbo.is_jimbo_name(""),
		"other names don't count")
	var errors: Array[String] = []
	Jimbo.validate(GameData._db()["survival"], errors)
	t.check(errors.is_empty(), "survival.json jimbo passes its check (%s)" % ", ".join(errors))
	var bad: Array[String] = []
	Jimbo.validate({"jimbo": {"name_has": "jimbo", "walk_mult": 0.0, "work_time_mult": 1.5, "strike_mult": 0.5, "hunger_mult": 1.5, "colder_c": 5.0}}, bad)
	t.check(not bad.is_empty(), "a walk_mult of 0 (a player who can't move) is refused")
	var text := Jimbo.effects_text()
	t.check(text.contains("40% slower") and text.contains("50% longer") and text.contains("50% less") and text.contains("50% faster")
		and text.contains(Units.temp_diff(5.0, 0)), "the debug menu says what it does in percentages and the player's units: " + text)


static func _effects(t, a: GameAuthority, site: Vector3i, gy: int) -> void:
	var p: Dictionary = a.players[1]
	p["name"] = "Jimbo the Tester"
	var speed0 := a.speed_factor(1)
	var target := {"kind": "voxel", "micro": Vector3i((site.x + 2) * 2, (gy - 1) * 2 + 1, (site.z + 1) * 2)}
	var swing0 := a.swing_seconds(1, target, true)
	var deer0 := _strike_loss(a, site, gy)
	var now: int = a.now_ms.call()
	p["last_swing"] = now - 1200
	t.check(a._rate_ok(1, 1.0), "with the debuff off, a 1 s swing 1.2 s after the last is allowed")
	t.check(Jimbo.walk_mult(a, 1) == 1.0 and Jimbo.work_mult(a, 1) == 1.0 and Jimbo.colder_c(a, 1) == 0.0,
		"with the switch off, even a Jimbo is not held back")

	a.debug_set_jimbo(1, true)
	var c := Jimbo.cfg()
	t.check(Jimbo.is_on(a) and Jimbo.applies(a, 1), "the F6 switch turns it on for a Jimbo")
	t.check(t._approx(a.speed_factor(1), speed0 * float(c["walk_mult"]), 0.0001), "a Jimbo walks slower (%.2f of %.2f)" % [a.speed_factor(1), speed0])
	t.check(swing0 > 0.0 and t._approx(a.swing_seconds(1, target, true), swing0 * float(c["work_time_mult"]), 0.0001),
		"every swing of work takes a Jimbo longer (%.2f s, was %.2f s)" % [a.swing_seconds(1, target, true), swing0])
	now = a.now_ms.call()
	p["last_swing"] = now - 1200
	t.check(not a._rate_ok(1, 1.0), "the host's swing-rate check holds a Jimbo to the slower pace too")
	var deer1 := _strike_loss(a, site, gy)
	t.check(deer0 > 0.0 and t._approx(deer1, deer0 * float(c["strike_mult"]), 0.001),
		"a Jimbo's strike hurts a deer less (%.1f, was %.1f)" % [deer1, deer0])

	p["name"] = "Kyle"
	t.check(not Jimbo.applies(a, 1) and t._approx(a.speed_factor(1), speed0, 0.0001) and t._approx(a.swing_seconds(1, target, true), swing0, 0.0001),
		"anyone else is left alone while it's on")
	p["name"] = "Jimbo the Tester"
	t.check(Jimbo.jimbo_names(a) == PackedStringArray(["Jimbo the Tester"]) and Jimbo.affected_text(a).contains("Jimbo the Tester"),
		"the debug menu names who it holds back")
	a.debug_set_jimbo(1, false)
	t.check(not Jimbo.is_on(a) and t._approx(a.speed_factor(1), speed0, 0.0001), "switching it off gives the speed back")


## HP a bare-handed strike takes off a fresh red deer by the player.
static func _strike_loss(a: GameAuthority, site: Vector3i, gy: int) -> float:
	var deer := Animals.make("red_deer", Vector3(site.x + 3.5, gy, site.z + 1.5))
	var id := a.entities.add(deer)
	var e := a.entities.get_entity(id)
	var hp0 := float(e["hp"])
	Hunting.land_strike(a, 1, id, e, ToolDefs.HAND, -1.0)
	var loss := hp0 - float(e["hp"])
	if not a.entities.get_entity(id).is_empty():
		a.entities.remove(id)
	for cc in a.entities.typed("carcass"):
		if (cc["pos"] as Vector3).distance_to(deer["pos"]) < 0.5:
			a.entities.remove(int(cc["id"]))
	return loss


## Hunger burns faster and the body cools faster; the meters step the same way.
static func _meters(t, a: GameAuthority) -> void:
	var base := Survival.new_vitals()
	var v0 := base.duplicate(true)
	var v1 := base.duplicate(true)
	Survival.step(v0, 1.0, {"air_c": 0.0, "warmth_c": 0.0})
	Survival.step(v1, 1.0, {"air_c": 0.0, "warmth_c": -5.0, "burn_mult": 1.5})
	t.check(float(v1["kcal"]) < float(v0["kcal"]) and float(v1["core"]) < float(v0["core"]),
		"more burn and less warmth: a Jimbo goes hungry and cold faster (%.0f vs %.0f kcal)" % [float(v1["kcal"]), float(v0["kcal"])])
	var p: Dictionary = a.players[1]
	p["name"] = "Jimbo the Tester"
	a.survival_frozen = false
	var burned := []
	for on in [false, true]:
		Jimbo.set_on(a, on)
		p["vitals"] = base.duplicate(true)
		a.survive_k = 0
		a.survived_until = a.clock.hours - 0.5
		PlayerSurvival.step_all(a)
		burned.append(float(base["kcal"]) - float(p["vitals"]["kcal"]))
	t.check(float(burned[0]) > 0.0 and float(burned[1]) > float(burned[0]) * 1.2,
		"the host's meters burn a Jimbo's food faster (%.0f kcal in half an hour, was %.0f)" % [float(burned[1]), float(burned[0])])
	Jimbo.set_on(a, false)
	a.survived_until = a.clock.hours


## Co-op: the host's switch reaches clients, and a client can't change it.
static func _coop(t, a: GameAuthority, w: VoxelWorld) -> void:
	t.check(NetSync.STATE_EVERY_MS.has("debug"), "co-op clients are sent the host's debug switches")
	Jimbo.set_on(a, true)
	var ns := NetSync.new(w, t.entities, a, a.clock)
	var part := ns.shared_part("debug")
	Jimbo.set_on(a, false)
	NetSync.apply({"state": {"debug": part}}, w, t.entities, a, 1)
	t.check(bool(part.get("jimbo", false)) and Jimbo.is_on(a), "the host's Jimbo switch reaches co-op players through the shared state")
	NetSync.apply({"state": {"debug": {"jimbo": false}}}, w, t.entities, a, 1)
	t.check(not Jimbo.is_on(a), "and so does switching it off")
	t.check(not ReplicaAuthority.FORWARDED.has("debug_set_jimbo"), "a client's debug menu doesn't send the switch to the host")
	var ra := ReplicaAuthority.new()
	ra.debug_set_jimbo(1, true)
	t.check(not Jimbo.is_on(ra), "a client can't switch the Jimbo debuff itself")
	ra.free()


## The switch is saved with the world (Block, question 2901): on, saved and
## loaded it is still on; off, it loads off; a save from before loads off.
static func _saved(t, a: GameAuthority) -> void:
	var keep_p: Dictionary = a.players   # from_save swaps in a copy; the run keeps a hold on player 1
	Jimbo.set_on(a, true)
	var snap := SaveSystem.snapshot(t.world, t.entities, a, t.clock)
	var d: Dictionary = snap["authority"]
	t.check(d.get("jimbo", null) == true, "a world saved with the Jimbo debuff on keeps it in the save")
	Jimbo.set_on(a, false)
	a.from_save(d)
	t.check(Jimbo.is_on(a), "loading that save switches the Jimbo debuff back on")
	Jimbo.set_on(a, false)
	var off := a.to_save()
	t.check(off.get("jimbo", null) == false, "a world saved with it off keeps it off in the save")
	Jimbo.set_on(a, true)
	a.from_save(off)
	t.check(not Jimbo.is_on(a), "loading a save made with it off switches it off")
	var old := off.duplicate()
	old.erase("jimbo")
	Jimbo.set_on(a, true)
	a.from_save(old)
	t.check(not Jimbo.is_on(a), "a save from before the switch was saved loads with it off")
	Jimbo.set_on(a, false)
	a.players = keep_p

