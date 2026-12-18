extends RefCounted
## Smoke checks for flowing water as a power source (asked for by Block:
## ready for waterwheels later; WaterPower). Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- flowing water ready for waterwheels")
	var w: VoxelWorld = t.world
	var river: FastNoiseLite = w.gen._noises()["river"]
	var z := 200
	var x := int(round(WorldGenerator.river_center(z, w.gen.seed, river, 0)))
	var s := WaterPower.sample(w, x, z)
	t.check(s["kind"] == "running" and float(s["speed"]) > 0.5 and float(s["depth_m"]) >= 1.0 and (s["dir"] as Vector2).y > 0.3,
		"mid-river the water runs south with depth (%.2f m/s, %.0f m deep)" % [float(s["speed"]), float(s["depth_m"])])
	t.check(float(s["slope"]) > 0.0 and float(s["slope"]) < 0.05, "the river's surface falls downstream (%.4f a metre)" % float(s["slope"]))
	var dry := WaterPower.sample(w, x + 40, z)
	t.check(not dry["water"] and dry["kind"] == "none" and WaterPower.wheel_power_w(w, x + 40, z, "undershot") == 0.0,
		"dry ground has no water and no power")
	var q := WaterPower.discharge_m3s(w, x, z)
	t.check(q > float(s["speed"]) * float(s["depth_m"]) * 3.0, "the river's whole channel carries water downstream (%.1f m3/s)" % q)
	var under := WaterPower.wheel_power_w(w, x, z, "undershot", 1.0, 0.5)
	var over := WaterPower.wheel_power_w(w, x, z, "overshot", 1.0, 0.5, 2.0, 0.1)
	t.check(under > 10.0 and over > under, "a paddle wheel in the current and an overshot wheel on a race both make power (%.0f W, %.0f W)" % [under, over])
	# Ponds are still water.
	var pond := Vector2i(-1, -1)
	for k in 4000:
		var px := int(WorldGenerator.hash3(k, 81, 0, 7) * (w.size_blocks.x - 2)) + 1
		var pz := int(WorldGenerator.hash3(k, 82, 0, 7) * (w.size_blocks.z - 2)) + 1
		if w.water_surface(px, pz) >= 0 and w.flow_at(px, pz).length() < 0.01:
			pond = Vector2i(px, pz)
			break
	if pond.x >= 0:
		var ps := WaterPower.sample(w, pond.x, pond.y)
		t.check(ps["kind"] == "still" and WaterPower.wheel_power_w(w, pond.x, pond.y, "undershot") == 0.0
			and WaterPower.discharge_m3s(w, pond.x, pond.y) == 0.0, "still water turns no wheel")
	else:
		t.check(false, "the test map has still water to sample")
	t.check(WaterPower.flow_mult(0.0) == 1.0, "a fixed climate leaves the current as it is")
	# Block, question 166: the current changes with the seasons and rain, levels stay.
	Climate.set_fixed(false)
	var spring_h := (Calendar.season_days() * 0.5 - float(Calendar.cfg()["start_day"])) * 24.0
	var summer_h := spring_h + Calendar.season_days() * 24.0
	var ms := WaterPower.flow_mult(spring_h)
	var mu := WaterPower.flow_mult(summer_h)
	var s1 := WaterPower.sample(w, x, z, spring_h)
	var s2 := WaterPower.sample(w, x, z, summer_h)
	Climate.set_fixed(true)
	t.check(ms > 1.0 and mu < 1.0 and ms > mu * 1.4, "spring melt runs the river faster than summer (x%.2f, x%.2f)" % [ms, mu])
	t.check(float(s1["speed"]) > float(s2["speed"]) and int(s1["surface_y"]) == int(s2["surface_y"]),
		"the current changes but the water level stays")
