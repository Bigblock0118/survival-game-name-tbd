extends RefCounted
## Exercise the same stream edits without inheriting a previous step's water.
const Stream = preload("res://tests/smoke_dams.gd")


static func run(t) -> void:
	var a := GameAuthority.new()
	var w := VoxelWorld.new()
	w.generate(t.SEED, true)
	a.setup(w, EntityManager.new(), GameClock.new())
	a.add_player(1, Vector3.ZERO)
	WaterFlow.set_budget_us(a, -1)
	var spot := Stream._find_stream(w)
	t.check(not spot.is_empty(), "a narrow stream runs near the test site")
	if not spot.is_empty():
		_play(t, a, spot.c, spot.along, spot.level)
	w.prefill_poll(true)
	w.free()
	a.entities.free()
	a.clock.free()
	a.free()


static func _play(t, a: GameAuthority, c: Vector2i, along: Vector2i, level: int) -> void:
	var w := a.world
	w.prefill(w.columns_near(Vector3(c.x, level, c.y), 48.0))
	var up := c - along
	var down := c + along
	var across := Vector2i(along.y, along.x)
	var top := level + 2
	var wall := _wall(w, c, across, top)
	var wet := c + across * 2
	var bed := Vector3i(wet.x, w.gen_height(wet.x, wet.y) + 1, wet.y)
	for item in ["dirt", "granite_rubble", "wall_log", "dry_stone"]:
		var attempt := _place(a, bed, item)
		if item == "wall_log" or item == "dry_stone":
			var stands: bool = attempt.ok
			if stands and item == "dry_stone":
				var cell: Vector3i = attempt.cell
				stands = w.get_micro(cell.x, cell.y, cell.z) == DryStone.state_for("granite_rubble")
			elif stands:
				stands = w.get_block(bed.x, bed.y, bed.z) == attempt.shape
			t.check(stands, "%s stands on a solid submerged bed: %s" % [item, attempt])
		# Placement rules can change independently of the dam simulation.
		if attempt.ok:
			t.check(w.get_block(bed.x, bed.y, bed.z) != VoxelDefs.WATER, item + " reaches the bed")
			w.set_block(bed.x, bed.y, bed.z, VoxelDefs.WATER)
		else:
			t.check(str(attempt.reason).contains("water") and a.count_item(1,
				"granite_rubble" if item == "dry_stone" else item) == 1,
				"%s is refused without spending it: %s" % [item, attempt])
	# A bank cell may carry a current in a half block but cannot drive a wheel.
	var wheel := down
	for i: int in [0, 1, -1, 2, -2, 3, -3]:
		var at := down + across * i
		if WaterPower.wheel_power_w(w, at.x, at.y, "undershot") > 0.0:
			wheel = at
			break
	var current := w.flow_at(wheel.x, wheel.y)
	var power := WaterPower.wheel_power_w(w, wheel.x, wheel.y, "undershot")
	_build(t, a, wall)
	_wait(a, 0.1)
	t.check(w.water_surface(up.x, up.y) == level, "the impoundment takes game time")
	var weak := w.flow_at(wheel.x, wheel.y)
	var watts := WaterPower.wheel_power_w(w, wheel.x, wheel.y, "undershot")
	t.check(weak.is_equal_approx(current * float(Dams.cfg()["current_share"])) and watts > 0.0 and watts < power
		and w.water_surface(down.x, down.y) == level, "a filling dam slows the current and wheel without lowering the stream")
	Dams.mirror(a, Dams.for_clients(a))
	t.check(w.flow_at(wheel.x, wheel.y).is_equal_approx(weak), "mirrored filling dams keep the reduced current")
	_wait(a, 2.0)
	t.check(w.flow_at(wheel.x, wheel.y).is_equal_approx(current)
		and is_equal_approx(WaterPower.wheel_power_w(w, wheel.x, wheel.y, "undershot"), power),
		"spilling restores downstream current and wheel power")
	t.check(a.dams.size() == 1 and w.water_surface(up.x, up.y) == top and not w.spills.is_empty(),
		"an intact dirt wall raises one pool to its crest and spills")
	t.check(w.water_surface(down.x, down.y) == level, "the downstream channel stays at stream level")
	w.set_block(wet.x, top, wet.y, VoxelDefs.AIR)
	_wait(a, 2.0)
	t.check(w.water_surface(up.x, up.y) == top - 1 and not w.spills.is_empty(),
		"taking one crest block lowers the spill by one block")
	t.check(_place(a, Vector3i(wet.x, top, wet.y), "dirt_block").ok, "the notch can be plugged")
	_wait(a, 2.0)
	t.check(w.water_surface(up.x, up.y) == top, "the repaired pool rises again")
	var second := c + along * 5
	var lower := _wall(w, second, across, level + 1)
	_build(t, a, lower)
	_wait(a, 2.0)
	t.check(a.dams.size() == 2 and w.water_surface(up.x, up.y) == top
		and w.water_surface(down.x, down.y) == level + 1, "the lower dam holds a separate pool")
	_remove(a, lower)
	t.check(a.dams.size() == 1 and w.water_surface(up.x, up.y) == top
		and w.water_surface(down.x, down.y) == level, "taking out the lower wall drains only its pool")
	# A U-shaped bypass from the pool to the channel beyond the wall.
	for i in [-2, 2]:
		for j in range(1, 4):
			var bank: Vector2i = c + along * i - across * j
			for y in range(top + 2, level - 1, -1):
				w.set_block(bank.x, y, bank.y, VoxelDefs.AIR)
	var cut := c - across * 3
	for i in range(-2, 3):
		var p := cut + along * i
		for y in range(top + 2, level - 1, -1):
			w.set_block(p.x, y, p.y, VoxelDefs.AIR)
	_wait(a, 2.0)
	t.check(a.dams.is_empty() and w.water_surface(up.x, up.y) == level
		and w.get_block(cut.x, top, cut.y) != VoxelDefs.WATER,
		"a trench round the wall drains the pool even when water fills the trench first")
	_remove(a, wall)
	t.check(w.get_block(wet.x, level, wet.y) == VoxelDefs.WATER and w.spills.is_empty()
		and w.flow_at(up.x, up.y).length() > 0.01, "the stream runs through the removed wall")


static func _place(a: GameAuthority, b: Vector3i, item: String) -> Dictionary:
	a.players[1].pos = Vector3(b) + Vector3(0.5, 0, 2.5)
	a.players[1].inv = Inventory.create()
	a.give(1, "granite_rubble" if item == "dry_stone" else item, 1)
	var target := {"kind": "voxel", "micro": b * 2 + Vector3i.DOWN,
		"normal": Vector3i.UP, "fitted": item == "dry_stone"}
	if a.world.is_half_block(b.x, b.y, b.z):
		target.micro += Vector3i.UP
	for addr in Inventory.addresses(a.inventory(1)):
		if Inventory.get_slot(a.inventory(1), addr) != null:
			return a.request_place(1, addr, target)
	return {"ok": false, "reason": "empty inventory"}


static func _build(t, a: GameAuthority, wall: Array[Vector3i]) -> void:
	for b in wall:
		var result := _place(a, b, "dirt_block")
		if not result.ok:
			t.check(false, "placing at %s: %s" % [b, result])
			return


static func _remove(a: GameAuthority, wall: Array[Vector3i]) -> void:
	for b in wall:
		a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	_wait(a, 3.0)


static func _wall(w: VoxelWorld, c: Vector2i, across: Vector2i, top: int) -> Array[Vector3i]:
	var blocks: Array[Vector3i] = []
	for sign_dir in [1, -1]:
		for i in range(0 if sign_dir == 1 else 1, 24):
			var p: Vector2i = c + across * sign_dir * i
			var bed := w.gen_height(p.x, p.y)
			if bed > top:
				break
			# A dry half-height bank top is set into first (a block aimed at its
			# top goes into the step), or the pool's water runs under the wall.
			var from := bed if w.is_half_block(p.x, bed, p.y) and not w.is_wet_half(p.x, bed, p.y) else bed + 1
			for y in range(from, top + 1):
				blocks.append(Vector3i(p.x, y, p.y))
	return blocks


static func _wait(a: GameAuthority, hours: float) -> void:
	# Quarter minutes let ordinary flow run before the two-minute dam check.
	for i in ceili(hours * 240):
		a.clock.hours += 0.25 / 60.0
		WaterFlow.step(a)
		a.world.dam_seeds.clear()
		Dams.step(a, -1)
