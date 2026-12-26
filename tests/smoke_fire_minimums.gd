extends RefCounted
## Smoke checks for the fixed fire minimums (asked for by Block, 2026-12-26,
## after his playtest: "a set minimum amount of kindling/sticks firewood/timber
## needs to be set so we cant get proportions wrong on fires, same for pit
## kilns"): a log needs min_kindling pieces of kindling first, and a pit or
## kiln load isn't lit until the wood laid on it burns for the whole firing.
## Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- Fire minimums: kindling before logs, wood for a whole firing")
	var c := Fires.cfg()
	var need_k := int(c["min_kindling"])
	t.check(need_k == 3, "a log needs 3 pieces of kindling first (%d)" % need_k)
	var stick := {"item": "stick", "material": "birch", "condition": "deadwood"}
	var billet := {"item": "billet", "material": "oak", "condition": "seasoned"}
	var e := Fires.make_fire(Vector3.ZERO)
	t.check(not Fires.kindling_enough(e), "a bare fire hasn't the kindling a log needs")
	e["lay"] = [stick.duplicate(), stick.duplicate()]
	t.check(not Fires.kindling_enough(e), "two sticks are too few")
	e["lay"].append(stick.duplicate())
	t.check(Fires.kindling_enough(e), "three sticks are enough")
	e["lay"] = [billet.duplicate()]
	t.check(not Fires.kindling_enough(e), "a log laid on its own doesn't count as kindling")
	e["lay"] = []
	e["kindle_n"] = 3
	t.check(Fires.kindling_enough(e), "three pieces of kindling that caught are enough")
	e["kindle_n"] = 0
	e["stage"] = "fuel"
	t.check(Fires.kindling_enough(e), "a fire already on fuel needs no more")

	# An ordinary fire has no firing to finish.
	var plain := Fires.make_fire(Vector3.ZERO)
	t.check(Fires.firing_hours(plain) == 0.0 and Fires.firing_refusal(plain) == "", "an ordinary fire has no minimum of wood")

	# A pit with a pot in it needs wood for the pit firing's hours.
	var pit := Fires.make_fire(Vector3.ZERO)
	pit["firing"] = [{"stack": {"item": "clay_pot", "count": 1}, "heat_h": 0.0, "cool_h": 0.0}]
	var pit_h := Fires.firing_hours(pit)
	t.check(is_equal_approx(pit_h, float(Pottery.cfg()["fire_hours"])), "a pit firing needs %s of fire (%.2f h)" % [Fires.game_time(pit_h), pit_h])
	pit["lay"] = [stick.duplicate()]
	var why := Fires.firing_refusal(pit)
	t.check(why.contains("Lay more wood") and why.contains("min"), "one stick can't fire a pit (%s)" % why)
	pit["lay"] = [billet.duplicate()]
	t.check(Fires.firing_refusal(pit) == "", "a log is enough wood for a pit firing")

	# A finished kiln needs wood for its chamber's firing, in its draught.
	var kc := Kiln.cfg()
	var kiln := Fires.make_fire(Vector3.ZERO)
	kiln["kiln"] = {"bricks": int(kc["bricks"]), "seal": int(kc["seal"]), "chamber": [{"heat_h": 0.0, "cool_h": 0.0, "stack": {"item": "clay_pot", "count": 1}}]}
	t.check(Kiln.complete(kiln) and is_equal_approx(Fires.firing_hours(kiln), float(kc["fire_hours"]) * float(kc["burn_mult"])),
		"a kiln firing needs its fire hours times the draught (%.2f h)" % Fires.firing_hours(kiln))
	kiln["kiln"]["chamber"] = [{"heat_h": 0.0, "cool_h": 0.0, "lime": true, "stack": {"item": "limestone_rubble", "count": 1}}]
	t.check(is_equal_approx(Fires.firing_hours(kiln), float(kc["lime_hours"]) * float(kc["burn_mult"])), "burning lime needs its longer hours (%.2f h)" % Fires.firing_hours(kiln))
	kiln["lay"] = [billet.duplicate()]
	t.check(Fires.firing_refusal(kiln).contains("Lay more wood"), "one log is too little for a lime burn")
	kiln["lay"] = [billet.duplicate(), billet.duplicate()]
	t.check(Fires.firing_refusal(kiln) == "", "two logs are enough for a lime burn")
