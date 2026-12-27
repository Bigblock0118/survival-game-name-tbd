extends RefCounted
## Smoke checks for summer heat (Block, question 3533 (b): summer only spoils
## food faster and dries wet things, using systems already built):
## SummerHeat, Spoilage.step_item's sun, Weather.dry_share's heat, drying
## greenware, a wet player drying in the sun. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.
## Turns seasons on and puts the fixed climate back at the end.


## The first hour from `from_h` (stepping `step`) where pred holds, or -1.
static func _find(from_h: float, pred: Callable, step := 24.0, limit := 112.0 * 24.0) -> float:
	var h := from_h
	while h < from_h + limit:
		if pred.call(h):
			return h
		h += step
	return -1.0


static func run(t, site: Vector3i) -> void:
	print("-- summer heat: food in the sun, drying in warm weather")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the summer heat tests")
	var saved_h: float = a.clock.hours
	a.survival_frozen = true
	var where := {"x": 0.0, "z": 0.0, "lat": 0.0, "cool": 0.0}

	# --- a fixed climate (tests) changes nothing ------------------------------------
	t.check(SummerHeat.sun_c(12.0, where) == 0.0, "in a fixed climate the sun adds no heat")
	t.check(SummerHeat.dry_mult(12.0, where, true) == 1.0 and SummerHeat.dry_over(a.world, Vector3(site) + Vector3(0.5, 1.0, 0.5), 0.0, 24.0) == 1.0,
		"in a fixed climate nothing dries faster")
	t.check(Weather.wet_share(a.world, Vector3(site) + Vector3(0.5, 1.0, 0.5), 0.0, 24.0) == 0.0, "in a fixed climate no rain falls on things set out")

	# --- the drying curve -------------------------------------------------------------
	var c := SummerHeat.cfg()
	var from_c := float(c["dry_from_c"])
	t.check(SummerHeat.dry_mult_c(from_c - 10.0) == 1.0 and SummerHeat.dry_mult_c(from_c) == 1.0, "cool air dries things as before")
	t.check(is_equal_approx(SummerHeat.dry_mult_c(from_c + 10.0), 1.0 + 10.0 * float(c["dry_per_c"])), "warm air dries things faster by each degree")
	t.check(is_equal_approx(SummerHeat.dry_mult_c(200.0), 1.0 + float(c["dry_max_add"])), "drying speeds up only to its cap")

	Climate.set_fixed(false)
	var day := 24.0
	var spring_left := (28.0 - Calendar.day_of_year(0.0)) * day
	var summer0 := spring_left + 7.0 * day
	var winter0 := spring_left + 56.0 * day + 7.0 * day
	var noon := float(Calendar.cfg()["solar_noon_h"])
	var clear := func(h: float) -> bool: return float(Weather.at(h, where)["cloud"]) < 0.1
	var s_noon := _find(summer0 + noon, clear)
	var w_noon := _find(winter0 + noon, clear)
	t.check(s_noon > 0.0 and w_noon > 0.0, "found a clear summer noon and a clear winter noon")
	if s_noon < 0.0 or w_noon < 0.0:
		Climate.set_fixed(true)
		a.survival_frozen = false
		return

	# --- the sun's heat -----------------------------------------------------------------
	var s_sun := SummerHeat.sun_c(s_noon, where)
	var w_sun := SummerHeat.sun_c(w_noon, where)
	t.check(s_sun > 8.0, "the clear summer sun at noon warms things out in it a lot (%s)" % Units.temp_diff(s_sun))
	t.check(w_sun > 0.0 and w_sun < s_sun * 0.5, "the winter sun at noon warms them much less (%s vs %s)" % [Units.temp_diff(w_sun), Units.temp_diff(s_sun)])
	t.check(SummerHeat.sun_c(s_noon + 12.0, where) == 0.0, "no sun heat at midnight")
	var cloudy := _find(summer0 + noon, func(h: float) -> bool: return float(Weather.at(h, where)["cloud"]) > 0.9)
	t.check(cloudy < 0.0 or SummerHeat.sun_c(cloudy, where) < s_sun * 0.2, "thick cloud keeps the sun's heat off")

	# --- drying: a summer day vs a winter day ------------------------------------------
	var s_day := SummerHeat.dry_over_at(where, true, s_noon - 12.0, s_noon + 12.0)
	var w_day := SummerHeat.dry_over_at(where, true, w_noon - 12.0, w_noon + 12.0)
	var s_shade := SummerHeat.dry_over_at(where, false, s_noon - 12.0, s_noon + 12.0)
	t.check(s_day > 1.05, "things out in a summer day's sun dry faster (x%.2f)" % s_day)
	t.check(s_shade >= 1.0 and s_shade < s_day, "under a roof the warm summer air still dries them, less than in the sun (x%.2f)" % s_shade)
	t.check(is_equal_approx(w_day, 1.0), "a winter day dries things as before (x%.2f)" % w_day)
	t.check(SummerHeat.dry_mult(s_noon, where, true) > SummerHeat.dry_mult(s_noon + 12.0, where, true), "midday dries faster than midnight in summer")
	# The average is kept for things catching up together; a kept one matches a fresh one.
	Engine.remove_meta("summer_dry_memo")
	t.check(is_equal_approx(SummerHeat.dry_over_at(where, true, s_noon - 12.0, s_noon + 12.0), s_day), "a freshly worked average matches the kept one")
	var t0 := Time.get_ticks_usec()
	SummerHeat.dry_over_at(where, false, s_noon - 48.0, s_noon + 48.0)
	var t1 := Time.get_ticks_usec()
	SummerHeat.dry_over_at(where, false, s_noon - 48.0, s_noon + 48.0)
	t.check(Time.get_ticks_usec() - t1 < maxi(50, (t1 - t0) / 4), "a second thing catching up on the same days reads the kept average (%d us, then %d us)" % [t1 - t0, Time.get_ticks_usec() - t1])

	# Weather.dry_share carries the heat to woodpiles, peat, cut grass and racks.
	var spot := Vector3(site) + Vector3(0.5, float(a.world.ground_height_at(site.x + 0.5, site.z + 0.5, VoxelWorld.ceiling_y())) + 0.1, 0.5)
	var dry_noon := _find(summer0 + noon, func(h: float) -> bool:
		return Weather.precip(h, Weather.place(a.world, spot)) <= 0.0 and SummerHeat.heat_c(h, SummerHeat.place(a.world, spot), true) > from_c + 5.0)
	t.check(dry_noon > 0.0, "found a dry, hot summer noon at the test site")
	if dry_noon > 0.0 and Weather.exposed(a.world, spot):
		var share := Weather.dry_share(a.world, spot, dry_noon - 0.5, dry_noon + 0.5)
		var wind_only := Wind.dry_mult(dry_noon, Weather.place(a.world, spot))
		t.check(share > wind_only * 1.05, "a woodpile out in the summer noon dries faster than the wind alone dries it (x%.2f vs x%.2f)" % [share, wind_only])

	# --- greenware and mud bricks -----------------------------------------------------
	var slow := {"item": "wet_mud_brick", "count": 1}
	var fast := {"item": "wet_mud_brick", "count": 1}
	if Pottery.is_greenware("wet_mud_brick"):
		Pottery.dry_stack(slow, 4.0)
		Pottery.dry_stack(fast, 4.0, false, 1.5)
		t.check(is_equal_approx(Pottery.dryness(fast), Pottery.dryness(slow) * 1.5), "summer heat dries a mud brick faster (%.2f vs %.2f)" % [Pottery.dryness(fast), Pottery.dryness(slow)])
	else:
		t.check(false, "wet_mud_brick is greenware that dries")

	# --- a wet player out in the sun -----------------------------------------------------
	var v1 := Survival.new_vitals()
	var v2 := Survival.new_vitals()
	v1["wet"] = 60.0
	v2["wet"] = 60.0
	var ctx := {"air_c": 18.0, "warmth_c": 0.0, "activity": 0.0, "worn": []}
	Survival.step(v1, 0.5, ctx)
	var sunny := ctx.duplicate()
	sunny["sun_c"] = s_sun
	Survival.step(v2, 0.5, sunny)
	t.check(float(v2["wet"]) < float(v1["wet"]), "a wet player dries faster out in the summer sun (%.0f vs %.0f)" % [float(v2["wet"]), float(v1["wet"])])
	t.check(is_equal_approx(float(v2["core"]), float(v1["core"])), "half an hour resting in mild sun at 18 degrees doesn't heat the body")

	# --- food lying out in the sun spoils faster in summer -------------------------------
	var top := spot
	var air_s := Climate.air_c(dry_noon, Climate.latitude_at(a.world, top), Climate.cool_at(a.world, top))
	var meat := {"type": "item", "item": "meat_raw", "count": 1, "q": 50, "state": {}, "pos": top, "spoil": 0.0}
	Spoilage.step_item(a, meat, 0.25, dry_noon + 0.125)
	var keeps := float(Spoilage.def_of("meat_raw")["keeps_h"])
	var shade_gain := 0.25 * Spoilage.temp_mult(air_s) / keeps
	var open_sky := a.world.ground_height_at(top.x, top.z, VoxelWorld.ceiling_y()) <= top.y + 0.3
	t.check(not open_sky or Spoilage.frac(meat) > shade_gain * 1.2, "meat left in the summer noon sun spoils faster than in the air's warmth alone (%.4f vs %.4f)" % [Spoilage.frac(meat), shade_gain])

	_body_heat(t, s_sun)

	Climate.set_fixed(true)
	a.clock.hours = saved_h
	a.survival_frozen = false


## Body heat running hot (Block, questions 2503 (a) and 3630 (c)).
static func _body_heat(t, sun: float) -> void:
	var normal := float(Survival.cfg("body")["normal_c"])
	var h := SummerHeat.hot_cfg()
	var cool := {"air_c": 15.0, "warmth_c": 0.0, "activity": 1.0, "worn": []}
	var v0 := Survival.new_vitals()
	for i in 60:
		Survival.step(v0, Survival.STEP_HOURS, cool)
	t.check(is_equal_approx(float(v0["core"]), normal), "working on a mild day keeps the body at normal (%s)" % Units.temp(float(v0["core"]), 1))

	var hot := {"air_c": 27.0, "warmth_c": 0.0, "activity": 0.0, "worn": [], "sun_c": sun}
	var v := Survival.new_vitals()
	var drain0 := Survival.new_vitals()
	for i in 120:
		Survival.step(v, Survival.STEP_HOURS, hot)
		Survival.step(drain0, Survival.STEP_HOURS, {"air_c": 20.0, "warmth_c": 0.0, "activity": 0.0, "worn": []})
	t.check(float(v["core"]) > normal + 0.5, "two hours out in the hot summer sun heat the body up (%s)" % Units.temp(float(v["core"]), 1))
	t.check(Survival.temp_name(v) != str(Survival.cfg("body")["normal_name"]), "the Body meter names it (%s)" % Survival.temp_name(v))
	t.check(float(v["water"]) < float(drain0["water"]), "a hot body gets thirsty faster (%.1f vs %.1f)" % [float(v["water"]), float(drain0["water"])])
	t.check(SummerHeat.heating(v), "the HUD can tell the body is heating up")

	var work := hot.duplicate()
	work["activity"] = 1.0
	var vw := Survival.new_vitals()
	for i in 120:
		Survival.step(vw, Survival.STEP_HOURS, work)
	t.check(float(vw["core"]) > float(v["core"]), "work in the heat heats you faster than resting (%s vs %s)" % [Units.temp(float(vw["core"]), 1), Units.temp(float(v["core"]), 1)])

	var shade := hot.duplicate()
	shade["sun_c"] = 0.0
	var vs := v.duplicate(true)
	for i in 120:
		Survival.step(vs, Survival.STEP_HOURS, shade)
	t.check(float(vs["core"]) < float(v["core"]), "resting in the shade cools a hot body back down (%s)" % Units.temp(float(vs["core"]), 1))

	var swim := hot.duplicate()
	swim["water_depth_m"] = 1.5
	var vd := v.duplicate(true)
	var vsh := v.duplicate(true)
	for i in 30:
		Survival.step(vd, Survival.STEP_HOURS, swim)
		Survival.step(vsh, Survival.STEP_HOURS, shade)
	t.check(float(vd["core"]) < float(vsh["core"]), "a swim cools you faster than shade alone (%s vs %s)" % [Units.temp(float(vd["core"]), 1), Units.temp(float(vsh["core"]), 1)])

	var cloak := [Quality.make_stack("fur_cloak", 1)] if not GameData.item("fur_cloak").is_empty() else []
	if not cloak.is_empty():
		var dressed := hot.duplicate()
		dressed["worn"] = cloak
		t.check(SummerHeat.heat_load_c(Survival.new_vitals(), dressed) > SummerHeat.heat_load_c(Survival.new_vitals(), hot), "a fur cloak adds to the heat on you in summer")
	var wet := Survival.new_vitals()
	wet["wet"] = 80.0
	t.check(SummerHeat.heat_load_c(wet, hot) < SummerHeat.heat_load_c(Survival.new_vitals(), hot), "wet skin takes heat off")
	var fire := hot.duplicate()
	fire["warmth_c"] = 15.0
	t.check(is_equal_approx(SummerHeat.heat_load_c(Survival.new_vitals(), fire), SummerHeat.heat_load_c(Survival.new_vitals(), hot)), "a fire's warmth doesn't count in the heat load")

	var stroke_c := 0.0
	for st in h["stages"]:
		if st.has("health_per_hour"):
			stroke_c = float(st["above"])
	var vh := Survival.new_vitals()
	vh["core"] = stroke_c + 0.5
	var health0 := Survival.health(vh)
	Survival.step(vh, 0.5, hot)
	t.check(Survival.health(vh) < health0, "heatstroke costs health (%.1f to %.1f)" % [health0, Survival.health(vh)])
	t.check(not Survival.can_sprint(vh) and Survival.speed_mult(vh) < 1.0, "heatstroke slows you and stops sprinting")
	vh["health"] = 0.5
	var died := ""
	for ev in Survival.step(vh, 0.5, hot):
		if ev["kind"] == "death":
			died = str(ev["cause"])
	t.check(died == "heatstroke", "dying of it is heatstroke (%s)" % died)
	# At the stage's edge the body isn't in Heatstroke, so a death there isn't labelled heatstroke (Grok's review of PR 652).
	var edge := Survival.new_vitals()
	edge["core"] = stroke_c
	t.check(not SummerHeat.hot_stage(edge).has("health_per_hour"), "a core right at the Heatstroke stage's edge isn't in it yet")
	edge["health"] = 0.0
	var edge_cause := ""
	for ev in Survival.step(edge, 0.01, {"air_c": 20.0}):
		if ev["kind"] == "death":
			edge_cause = str(ev["cause"])
	t.check(edge_cause != "" and edge_cause != "heatstroke", "a death just under the Heatstroke stage isn't labelled heatstroke (%s)" % edge_cause)
	# In heatstroke but already out of health from something else: that is the cause, not the heat.
	var other := Survival.new_vitals()
	other["core"] = stroke_c + 0.5
	other["health"] = 0.0
	var other_cause := ""
	for ev in Survival.step(other, 0.01, hot):
		if ev["kind"] == "death":
			other_cause = str(ev["cause"])
	t.check(other_cause != "" and other_cause != "heatstroke", "harm taken before the heat this step keeps its own cause (%s)" % other_cause)
	# Burned this minute (FireBurns.MARK) in both orders (Codex's review of PR 652): a burn that took
	# the last health is burns; a burn that left a sliver the heat then took is heatstroke.
	var burnt := Survival.new_vitals()
	burnt["core"] = stroke_c + 0.5
	burnt["health"] = 0.0
	burnt[FireBurns.MARK] = true
	var burnt_cause := ""
	for ev in Survival.step(burnt, 0.01, hot):
		if ev["kind"] == "death":
			burnt_cause = str(ev["cause"])
	t.check(burnt_cause == "burns", "a burn that took the last health is burns (%s)" % burnt_cause)
	var sliver := Survival.new_vitals()
	sliver["core"] = stroke_c + 0.5
	sliver["health"] = 0.01
	sliver[FireBurns.MARK] = true
	var sliver_cause := ""
	for ev in Survival.step(sliver, 0.5, hot):
		if ev["kind"] == "death":
			sliver_cause = str(ev["cause"])
	t.check(sliver_cause == "heatstroke", "a burn's sliver of health taken by the heat is heatstroke (%s)" % sliver_cause)
	t.check(float(vh["core"]) <= float(h["max_c"]), "the body never heats past its cap")
