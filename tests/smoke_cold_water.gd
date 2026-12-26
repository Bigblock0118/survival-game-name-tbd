extends RefCounted
## Smoke checks for cold water (asked for by Kyle, 2026-12-24; questions
## 93721 to 93724): the water's temperature by season and latitude, cold shock
## cutting your breath, numb arms in cold water, clothes in the water. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test. Needs no world.


static func run(t) -> void:
	print("-- cold water: seasons, cold shock, numb arms, clothes")
	t.check(is_equal_approx(ColdWater.water_c(null, Vector3.ZERO, 100.0), float(GameData.survival_cfg("water")["water_c"])),
		"a fixed climate keeps water at water.water_c")
	# The water's temperature over a year (the season moves only out of a fixed climate).
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var yh := Calendar.year_days() * 24.0
	var sea_lo := INF
	var sea_hi := -INF
	var sea_lo_day := 0.0
	var fresh_lo_day := 0.0
	var fresh_lo := INF
	var north_hi := -INF
	for i in 96:
		var h := yh * 10.0 + yh * i / 96.0
		var s := ColdWater.season_c(h, 0.0, true)
		var f := ColdWater.season_c(h, 0.0, false)
		north_hi = maxf(north_hi, ColdWater.season_c(h, 10.0, true))
		if s < sea_lo:
			sea_lo = s
			sea_lo_day = Calendar.day_of_year(h)
		sea_hi = maxf(sea_hi, s)
		if f < fresh_lo:
			fresh_lo = f
			fresh_lo_day = Calendar.day_of_year(h)
	Climate.set_fixed(was_fixed)
	var yd := Calendar.year_days()
	# Its low was about 5 before the start's midwinter went to -5 (Block,
	# question 91007): the sea follows the air, so it is colder in winter too.
	t.check(sea_lo > 1.0 and sea_lo < 5.0 and sea_hi > 13.0 and sea_hi < 17.0,
		"the sea runs about 2.5 to 15 degrees through the year at the start (%.1f to %.1f)" % [sea_lo, sea_hi])
	t.check(sea_lo_day < yd * 0.25, "the sea is coldest in spring (day %.0f of %.0f)" % [sea_lo_day, yd])
	t.check(fposmod(sea_lo_day - fresh_lo_day, yd) > yd * 0.05, "the sea lags the ponds and rivers")
	t.check(fresh_lo < sea_lo, "ponds and rivers get colder than the sea in winter")
	t.check(north_hi < sea_hi - 3.0, "the sea is colder up north (%.1f at most)" % north_hi)

	# Cold shock: fresh in cold water the breath goes faster.
	var cold := Survival.new_vitals()
	var mild := Survival.new_vitals()
	var events := []
	for i in 3:
		events.append_array(Survival.step(cold, 1.0 / 60.0, {"water_depth_m": 2.0, "head_under": true, "water_c": 4.0}))
		Survival.step(mild, 1.0 / 60.0, {"water_depth_m": 2.0, "head_under": true, "water_c": 18.0})
	t.check(float(cold["breath"]) < float(mild["breath"]) - 20.0,
		"cold shock cuts the breath (%.0f left in 4 degrees, %.0f in 18)" % [float(cold["breath"]), float(mild["breath"])])
	var shocked := false
	for e in events:
		shocked = shocked or str(e.get("kind", "")) == "cold_shock"
	t.check(shocked, "going into cold water says the cold takes your breath away")
	var later := Survival.new_vitals()
	later["cold_in_h"] = 1.0
	t.check(is_equal_approx(ColdWater.breath_mult(later, 4.0), 1.0), "the shock passes after its first minutes")

	# Numb arms: an hour and a half swimming in 5 degree water.
	var arms := Survival.new_vitals()
	var warm := Survival.new_vitals()
	var said := 0
	for i in 95:
		for e in Survival.step(arms, 1.0 / 60.0, {"water_depth_m": 2.0, "water_c": 5.0}):
			if str(e.get("kind", "")) == "cold_arms":
				said += 1
		Survival.step(warm, 1.0 / 60.0, {"water_depth_m": 2.0, "water_c": 19.0})
	t.check(not ColdWater.can_climb(arms) and ColdWater.can_climb(warm),
		"numb arms can't pull you up a bank after a long cold swim, but can in mild water")
	t.check(said == 2, "numb arms are told twice: going numb, then too numb to climb (%d)" % said)
	t.check(ColdWater.swim_mult(arms, []) < 0.4 and is_equal_approx(ColdWater.swim_mult(Survival.new_vitals(), []), 1.0),
		"numb arms swim slowly (%.2f)" % ColdWater.swim_mult(arms, []))
	for i in 70:
		Survival.step(arms, 1.0 / 60.0, {"water_depth_m": 0.0})
	t.check(ColdWater.can_climb(arms) and float(arms.get("cold_arms", 0.0)) <= 0.0, "out of the water the arms come back")

	# Clothes in the water: wet fur still keeps some chill off, but drags.
	var cloak := {"item": "fur_cloak", "count": 1, "q": 50.0}
	var keep := ColdWater.clothes_keep([cloak])
	t.check(keep > 0.0 and keep <= float(ColdWater.cfg()["clothes"]["keep_max"]), "a wet fur cloak keeps some of the chill off (%.2f)" % keep)
	t.check(ColdWater.clothes_drag([cloak]) > 0.0 and ColdWater.clothes_drag([]) == 0.0, "heavy clothes slow swimming")
	var bare := Survival.new_vitals()
	var clad := Survival.new_vitals()
	for i in 30:
		Survival.step(bare, 1.0 / 60.0, {"water_depth_m": 2.0, "water_c": 5.0, "worn": []})
		Survival.step(clad, 1.0 / 60.0, {"water_depth_m": 2.0, "water_c": 5.0, "worn": [cloak]})
	t.check(float(clad["core"]) > float(bare["core"]), "clothes slow the chill in cold water (%.2f vs %.2f)" % [float(clad["core"]), float(bare["core"])])
	t.check(Survival.water_chill_per_hour(2.0, 5.0) > Survival.water_chill_per_hour(2.0, 15.0), "colder water chills faster")
