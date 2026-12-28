extends RefCounted

const RangeTest = preload("res://tests/smoke_mountains.gd")


static func run(t: SceneTree) -> void:
	var stone := BlockRegistry.id("weathered_limestone")
	var half := BlockRegistry.id("weathered_limestone_half")
	t.check(stone >= BlockRegistry.IDENTITY_MAX and half > stone, "both mountain states use the extended palette")
	t.check(VoxelDefs.breaks_to(stone) == VoxelDefs.LIMESTONE_RUBBLE and VoxelDefs.toughness(stone) == VoxelDefs.toughness(VoxelDefs.LIMESTONE), "same rubble and toughness as limestone")
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(2, 5, 1, 1)
	w.keep_m = 10.0
	var r := RangeTest.MOUNTAIN_REGION
	var start := r * WorldGenerator.REGION
	w.generate(RangeTest.SEED, true, [Vector3(start.x + 256, 0, start.y + 256)])
	var detail: FastNoiseLite = w.gen._noises()["detail"]
	var caps := 0
	var steps := 0
	var walls := 0
	var pale := 0
	var bad := 0
	for dz: int in range(1, 511, 2):
		for dx: int in range(1, 511, 2):
			var x := start.x + dx
			var z := start.y + dz
			var h := w.gen_height(x, z)
			var line := ceili(Mountains.TREE_LINE + Mountains.wobble(detail, x, z) * Mountains.LINE_NOISE)
			var low := mini(mini(w.gen_height(x-1, z), w.gen_height(x+1, z)), mini(w.gen_height(x, z-1), w.gen_height(x, z+1)))
			for y: int in range(mini(low, h), h + 1):
				var m := w.gen.gen_block(x, y, z)
				if m == VoxelDefs.LIMESTONE and y < line:
					pale += 1
				if m != stone and m != half:
					continue
				if y < line or (y < h and y <= low):
					bad += 1
				if y < h:
					walls += 1
				elif m == half:
					steps += 1
				else:
					caps += 1
	t.check(bad == 0 and pale > 0, "no weathering below local tree line or inside rock, %d ordinary limestone" % pale)
	t.check(caps > 0 and steps > 0 and walls > 0, "weathered limestone tops %d, half steps %d, cliff blocks %d" % [caps, steps, walls])
	# Pick the highest shared edge of this mountain region.
	var best := -1
	var side := Vector2i.ZERO
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for k: int in WorldGenerator.REGION:
			var pt := _edge(start, d, k)
			var height := w.gen_height(pt.x, pt.y)
			if height > best:
				best = height
				side = d
	w.gen.build_region(r + side, true)
	var forward := _snapshot(w, start, side)
	w.gen.wait_workers()
	var rev := VoxelWorld.new()
	t.root.add_child(rev)
	rev.set_span(2, 5, 1, 1)
	rev.keep_m = 10.0
	var next := start + side * WorldGenerator.REGION
	rev.generate(RangeTest.SEED, true, [Vector3(next.x + 256, 0, next.y + 256)])
	rev.gen.build_region(r, true)
	var reverse := _snapshot(rev, start, side)
	t.check(forward.has(stone) and forward == reverse, "same weathered edge in both region orders %s (peak %d)" % [side, best])
	rev.gen.wait_workers()
	rev.queue_free()
	w.queue_free()


static func _edge(start: Vector2i, d: Vector2i, k: int) -> Vector2i:
	var end := WorldGenerator.REGION - 1
	if d.x != 0:
		return start + Vector2i(end if d.x > 0 else 0, k)
	return start + Vector2i(k, end if d.y > 0 else 0)


static func _snapshot(w: VoxelWorld, start: Vector2i, side: Vector2i) -> PackedInt32Array:
	var blocks := PackedInt32Array()
	for k: int in WorldGenerator.REGION:
		var edge := _edge(start, side, k)
		for pt: Vector2i in [edge, edge + side]:
			var h := w.gen_height(pt.x, pt.y)
			blocks.append(h)
			for y: int in range(floori(Mountains.TREE_LINE - Mountains.LINE_NOISE), h + 1):
				blocks.append(w.gen.gen_block(pt.x, y, pt.y))
	return blocks
