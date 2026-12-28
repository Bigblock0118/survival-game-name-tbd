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
	w.gen.wait_workers()
	w.queue_free()
