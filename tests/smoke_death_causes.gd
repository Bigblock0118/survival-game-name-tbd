extends RefCounted


static func run(t: SceneTree) -> void:
	# A private clock and authority leave the shared clock and survival_frozen alone.
	var a := GameAuthority.new()
	var entities := EntityManager.new()
	var clock := GameClock.new()
	t.root.add_child(entities)
	t.root.add_child(a)
	var w: VoxelWorld = t.world
	var filled := w.on_filled
	var logging := w.log_edits
	a.setup(w, entities, clock)
	a.survival_frozen = false
	var at: Vector3 = t.authority.players[1]["spawn"]
	a.add_player(1, at)
	var deaths: Array[String] = []
	a.player_died.connect(func(_pid: int, cause: String, _at: Vector3) -> void: deaths.append(cause))
	var fire := Fires.make_fire(at)
	fire["stage"] = "fuel"
	entities.add(fire, true)
	var names := {"wolf": "a wolf", "bees": "bee stings", "cave_in": "a cave-in", "fall": "a fall",
		"smoke": "smoke inhalation", "food_poisoning": "food poisoning", "bad_water": "drinking contaminated water", "drowning": "drowning"}
	for cause: String in names:
		deaths.clear()
		var v := a.vitals(1)
		v["health"] = 0.001
		match cause:
			"wolf":
				Animals.bite(a, 1, Animals.make("wolf", at + Vector3.RIGHT))
			"bees":
				Stings.sting(a, 1, 10.0)
			"cave_in":
				Mining._roof_hit(a, 1, 35.0)
			"fall":
				FallDamage.land(a, 1, 30.0, at)
			_:
				var ctx := {"air_c": 15.0}
				if cause == "smoke":
					Smokehouses.indoor_smoke(a, 1, {"interior": {Cellars.block_of(at): true}}, Survival.STEP_HOURS)
				elif cause == "drowning":
					v["breath"] = 0.0
					v["drowning_h"] = 1.0
					ctx["head_under"] = true
				else:
					var kind := "gut" if cause == "food_poisoning" else "pond_water"
					FoodPoisoning.start(v, kind, 1.0)
					FoodPoisoning.courses(v)[0]["t"] = FoodPoisoning.kind_cfg(kind)["onset_h"]
					v[FireBurns.MARK] = true   # an earlier nonfatal burn must not mask the poison
				for event: Dictionary in Survival.step(v, Survival.STEP_HOURS, ctx):
					if event["kind"] == "death":
						PlayerSurvival.die(a, 1, event["cause"])
		var screen := DeathScreen.texts({"cause": deaths[0] if not deaths.is_empty() else ""})
		t.check(deaths == [cause] and screen["cause"] == "Of %s." % names[cause] and screen["tip"] != "",
			"%s kills once and gives a named cause and tip (%s)" % [cause, screen["cause"]])
	w.on_filled = filled
	w.log_edits = logging
	a.queue_free()
	entities.queue_free()
	clock.free()
