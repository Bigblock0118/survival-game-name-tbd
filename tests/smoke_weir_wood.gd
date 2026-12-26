extends RefCounted
## Smoke checks for weir hurdles on stakes of a wood that keeps in water
## (Block, question 3434): an oak or alder hurdle in the same current wears
## more slowly than a pine or hazel one, the target line says so, and a
## hurdle whose block keeps no stack wears as other wood. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- weir hurdles on oak and alder stakes wear more slowly in water")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(is_equal_approx(Weirs.wood_mult_of("oak"), 0.5) and is_equal_approx(Weirs.wood_mult_of("alder"), 0.5)
		and Weirs.wood_mult_of("pine") == 1.0 and Weirs.wood_mult_of("") == 1.0,
		"oak and alder stakes wear at half the rate in water, other woods at the usual rate (data/animals.json)")
	var run := Vector3i(-1, -1, -1)
	for z in range(40, w.size_blocks.z - 40, 2):
		for x in range(20, w.size_blocks.x - 20, 2):
			var h := w.surface_block_y(x, z)
			if w.get_block(x, h + 1, z) != VoxelDefs.WATER or w.get_block(x, h + 2, z) != VoxelDefs.WATER:
				continue
			if w.flow_at(x, z).length() > 0.3:
				run = Vector3i(x, h, z)
				break
		if run.x >= 0:
			break
	t.check(run.x >= 0, "found running water for the weir wood tests")
	if run.x < 0:
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var h0: float = a.clock.hours
	a.survival_frozen = true
	t._clear_inv()
	var top := run.y + 1
	while w.get_block(run.x, top + 1, run.z) == VoxelDefs.WATER:
		top += 1
	a.players[1]["pos"] = Vector3(run.x + 0.5, top + 1.0, run.z - 1.0)
	var wt := {"kind": "water", "micro": Vector3i(run.x * 2, top * 2 + 1, run.z * 2), "normal": Vector3i(0, 1, 0),
		"position": Vector3(run.x + 0.5, top + 1.0, run.z + 0.5)}
	var bed := Vector3i(run.x, run.y + 1, run.z)
	var bed_was := w.get_block(bed.x, bed.y, bed.z)
	a.give(1, "wooden_mallet", 1)
	var per := {}
	for wood in ["pine", "oak", "alder"]:
		var st := Quality.make_stack("pen_hurdle", 1, [{"material": wood, "condition": "green"}, {"material": "willow", "condition": "green"}])
		a.give_stack(1, st)
		t._select("pen_hurdle")
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		var r := a.request_place(1, "", wt)
		t.check(r.get("ok", false) and Weirs.is_weir(w, bed) and Weirs.stake_wood(w, bed) == wood,
			"a hurdle on %s stakes driven into the bed keeps its stakes' wood (%s)" % [wood, r.get("reason", Weirs.stake_wood(w, bed))])
		per[wood] = Weirs.wear_per_hour(w, bed)
		var line := Weirs.describe(a, bed)
		if wood == "pine":
			t.check(not line.contains("keep in water"), "the target line of a pine hurdle says nothing of keeping in water (%s)" % line)
		else:
			t.check(line.contains("%s stakes keep in water" % wood), "the target line says the %s stakes keep in water (%s)" % [wood, line])
		Shapes._remove(a, bed)
		w.set_block(bed.x, bed.y, bed.z, bed_was)
	t.check(float(per["pine"]) > 0.0 and is_equal_approx(float(per["oak"]), float(per["pine"]) * 0.5) and is_equal_approx(float(per["alder"]), float(per["pine"]) * 0.5),
		"in the same current an oak or alder hurdle wears at half a pine one's rate (pine %.5f, oak %.5f, alder %.5f an hour)" % [per["pine"], per["oak"], per["alder"]])
	var pine_life := 1.0 / float(per["pine"])
	# The oak hurdle is still standing when a pine one would have washed out.
	var st2 := Quality.make_stack("pen_hurdle", 1, [{"material": "oak", "condition": "green"}, {"material": "willow", "condition": "green"}])
	a.give_stack(1, st2)
	t._select("pen_hurdle")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	a.request_place(1, "", wt)
	a.clock.hours = h0 + pine_life + 1.0
	Weirs.step(a)
	t.check(Weirs.is_weir(w, bed) and Weirs.condition(w, bed, a.clock.hours) > 0.4,
		"an oak hurdle still stands when a pine one in the same current would have washed out (%.0f%% sound)" % (Weirs.condition(w, bed, a.clock.hours) * 100.0))
	# A hurdle whose kept stack names no parts wears as other wood.
	w.set_block_data(bed, Shapes.DATA_KEY, {"item": "pen_hurdle", "count": 1}, a.clock.hours)
	t.check(Weirs.stake_wood(w, bed) == "" and Weirs.wood_mult(w, bed) == 1.0, "a hurdle whose kept stack names no stakes wears as other wood")
	Shapes._remove(a, bed)
	w.set_block(bed.x, bed.y, bed.z, bed_was)
	a.settle_all()
	a.clock.hours = h0
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
	t._clear_inv()
