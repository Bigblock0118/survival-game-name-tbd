extends RefCounted
## Smoke checks for sea fog and the tide's warning (asked for by Kyle,
## 2026-12-24; questions 4953 and 4954): fog only near the sea, in the
## morning, in calm weather, mostly in spring and early summer, on some
## mornings only; thick enough to leave a few tens of metres of sight; and
## a player by the sea told when the tide turns to come in. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test. Needs no world of its own: the place's share reads
## the sea's distance from the seed.


static func run(t) -> void:
	print("-- sea fog and the tide turning")
	var w: VoxelWorld = t.world
	var seed: int = w.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if mainland_dist(shore.x, shore.y, seed) >= 0.0:
			break
	var on_shore := Vector3(shore.x, 20.0, shore.y)
	var at_sea := Vector3(shore.x, 20.0, shore.y) - Vector3(toward.x, 0.0, toward.y) * 200.0
	var inland := Vector3(shore.x, 20.0, shore.y) + Vector3(toward.x, 0.0, toward.y) * 400.0
	t.check(SeaFog.strength(w, on_shore, 6.5) == 0.0, "no sea fog in a fixed climate")
	t.check(is_equal_approx(SeaFog.place_share(w, at_sea.x, at_sea.z), 1.0) and SeaFog.place_share(w, on_shore.x, on_shore.z) > 0.95,
		"fog lies full over the sea and on the shore")
	t.check(SeaFog.place_share(w, inland.x, inland.z) == 0.0 and SeaFog.place_share(w, 512.0, 512.0) == 0.0, "none far inland")
	t.check(SeaFog.density(40.0) > float(SkyLight.cfg()["fog"]["density_per_view"]) / 40.0, "full sea fog is thicker than the view's own haze")
	Climate.set_fixed(false)
	var c := SeaFog.cfg()
	var foggy := {"spring": 0, "summer": 0, "autumn": 0, "winter": 0}
	var mornings := {"spring": 0, "summer": 0, "autumn": 0, "winter": 0}
	var afternoon := 0.0
	var windy := true
	var where := Weather.place(w, on_shore)
	for day in 360:
		var h := float(day) * 24.0 + 6.5
		var s := Calendar.season(h)
		mornings[s] += 1
		var f := SeaFog.weather_share(h, where)
		if f > 0.5:
			foggy[s] += 1
		afternoon = maxf(afternoon, SeaFog.weather_share(float(day) * 24.0 + 15.0, where))
		if f > 0.0 and float(Weather.at(h, where)["wind"]) >= float(c["calm_wind"]):
			windy = false
	var spring_share := float(foggy["spring"]) / maxf(1.0, float(mornings["spring"]))
	t.check(spring_share > 0.05 and spring_share < 0.6, "some spring mornings are foggy by the sea, not all (%.0f%%)" % (spring_share * 100.0))
	t.check(foggy["winter"] == 0, "no sea fog in winter")
	t.check(foggy["spring"] >= foggy["autumn"], "fog is commoner in spring than autumn (%d to %d)" % [foggy["spring"], foggy["autumn"]])
	t.check(afternoon == 0.0, "sea fog is gone by the afternoon")
	t.check(windy, "no fog in a wind")
	# The tide turning.
	var low := -1.0
	var last := ""
	for i in 400:
		var h := 100.0 + i * 0.05
		var wy := TideWatch.way(h)
		if last == "falling" and wy == "rising":
			low = h
			break
		if wy != "":
			last = wy
	t.check(low > 0.0, "the tide turns from falling to rising (at %.2f h)" % low)
	t.check(TideWatch.turn_text(w, at_sea).contains("high water"), "out on ground the sea covers, the warning says to get back")
	t.check(TideWatch.turn_text(w, on_shore + Vector3(toward.x, 0.0, toward.y) * 20.0) != "" and not TideWatch.turn_text(w, on_shore + Vector3(toward.x, 0.0, toward.y) * 20.0).contains("high water"),
		"on the beach the turn is told plainly")
	t.check(TideWatch.turn_text(w, inland) == "", "far inland nothing is said")
	Climate.set_fixed(true)


## The distance from the mainland's shore, islands left out. With islands
## (pull request 627) the first land out from a sea's middle can be an
## island, and sea_dist_at takes a flag to leave them out; main's has none
## yet, so this asks for the flag only where the function takes it.
static func mainland_dist(x: float, z: float, s: int) -> float:
	var sc: Script = Basins
	for m in sc.get_script_method_list():
		if str(m["name"]) == "sea_dist_at" and (m["args"] as Array).size() >= 4:
			return float(sc.callv("sea_dist_at", [x, z, s, false]))
	return Basins.sea_dist_at(x, z, s)
