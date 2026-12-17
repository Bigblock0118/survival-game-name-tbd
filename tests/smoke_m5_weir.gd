extends RefCounted
## Smoke checks for the M5 leftovers, the wattle fish weir: pen hurdles
## driven into a stream bed, and weir arms leading fish into a basket trap
## where the water runs. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- M5 fish weir: hurdles in a stream, weir arms raise a fish trap's catch")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var sx := w.size_blocks.x
	# A running stream or river at least 2 blocks deep, and still pond water.
	var run := Vector3i(-1, -1, -1)
	var pond := Vector3i(-1, -1, -1)
	for z in range(40, w.size_blocks.z - 40, 2):
		for x in range(20, sx - 20, 2):
			var h := w.surface_block_y(x, z)
			if w.get_block(x, h + 1, z) != VoxelDefs.WATER or w.get_block(x, h + 2, z) != VoxelDefs.WATER:
				continue
			if run.x < 0 and w.water_flow[x + z * sx].length() > 0.3:
				run = Vector3i(x, h, z)
			elif pond.x < 0 and not Traps.running_water(a, Vector3(x + 0.5, h + 1.5, z + 0.5), 8.0, 0.05):
				pond = Vector3i(x, h, z)
		if run.x >= 0 and pond.x >= 0:
			break
	t.check(run.x >= 0 and pond.x >= 0, "found running water and still water for the weir tests")
	if run.x < 0 or pond.x < 0:
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	# A pen hurdle aimed at the water's surface is driven into the bed.
	var top := run.y + 1
	while w.get_block(run.x, top + 1, run.z) == VoxelDefs.WATER:
		top += 1
	a.players[1]["pos"] = Vector3(run.x + 0.5, top + 1.0, run.z - 1.0)
	a.give(1, "wooden_mallet", 1)
	a.give(1, "pen_hurdle", 1)
	t._select("pen_hurdle")
	var wt := {"kind": "water", "micro": Vector3i(run.x * 2, top * 2 + 1, run.z * 2), "normal": Vector3i(0, 1, 0),
		"position": Vector3(run.x + 0.5, top + 1.0, run.z + 0.5)}
	var bed := Vector3i(run.x, run.y + 1, run.z)
	var res := a.request_place(1, "", wt)
	var bs := w.get_block(bed.x, bed.y, bed.z)
	t.check(res.get("ok", false) and VoxelDefs.is_shape(bs) and BlockRegistry.type_name(bs) == "pen_hurdle",
		"a pen hurdle right-clicked onto water stands on the stream bed (%s)" % res.get("reason", ""))
	w.set_block(bed.x, bed.y, bed.z, VoxelDefs.WATER)
	a.give(1, "wattle_panel", 1)
	t._select("wattle_panel")
	res = a.request_place(1, "", wt)
	t.check(not res.get("ok", false) and w.get_block(bed.x, bed.y, bed.z) == VoxelDefs.WATER,
		"a wall panel isn't driven in on stakes, so it won't stand in water")
	# Two arms of hurdles meeting in a V at a fish trap.
	var pos := Vector3(run.x + 0.5, run.y + 1.5, run.z + 0.5)
	t.check(Traps.weir_arms(a, pos) == 0, "no weir arms before any hurdles stand")
	var hs := BlockRegistry.state_of("pen_hurdle", {"facing": "north"})
	var spots := [Vector3i(2, 0, 2), Vector3i(3, 0, 3), Vector3i(2, 0, -2), Vector3i(3, 0, -3)]
	var old := {}
	for off in spots:
		var b: Vector3i = bed + (off as Vector3i)
		old[b] = w.get_block(b.x, b.y, b.z)
		w.set_block(b.x, b.y, b.z, hs)
	t.check(Traps.weir_arms(a, pos) == 2, "hurdles in two arms make a V weir at the trap")
	var plain: Dictionary = Traps.kind_cfg("fish_trap")["catch"]
	var led := Traps.weir_catch("fish_trap", plain, 2)
	t.check(is_equal_approx(float(led["eel"]), float(plain["eel"]) * 2.5) and Traps.weir_catch("snare", {"hare": 0.05}, 2)["hare"] == 0.05,
		"a V weir raises a fish trap's catch 2.5 times, and only water traps")
	# Over 300 game hours the weir trap catches more than the plain one.
	var with_n := _catches(t, a, pos)
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))
	var without_n := _catches(t, a, pos)
	t.check(with_n > without_n, "a basket trap at a weir's mouth catches more fish (%d vs %d)" % [with_n, without_n])
	# Still water: no current, no weir.
	var ppos := Vector3(pond.x + 0.5, pond.y + 1.5, pond.z + 0.5)
	var pb := Vector3i(pond.x, pond.y + 1, pond.z)
	var pold := {}
	for off in spots:
		var b: Vector3i = pb + (off as Vector3i)
		pold[b] = w.get_block(b.x, b.y, b.z)
		w.set_block(b.x, b.y, b.z, hs)
	t.check(Traps.weir_arms(a, ppos) == 0, "hurdles in still pond water lead no fish: a weir needs a current")
	for b in pold:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(pold[b]))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## Catches a fish trap at `pos` makes over 300 game hours (taken at once).
static func _catches(t, a: GameAuthority, pos: Vector3) -> int:
	var e := {"type": "trap", "kind": "fish_trap", "pos": pos, "rolled_h": a.clock.hours, "catch": "", "caught_h": -1.0}
	var n := 0
	var h0: float = a.clock.hours
	for i in 300:
		a.clock.hours = h0 + float(i + 1)
		if Traps.step(a, 9001, e):
			n += 1
			e["catch"] = ""
	a.clock.hours = h0
	return n
