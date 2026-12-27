extends RefCounted
## Smoke checks for the mountain ranges in the tall world (Block,
## 2026-12-23, questions 3220 to 3224): peaks near 200 m with headroom left
## under the ceiling, mostly walkable slopes with some cliff faces, rivers,
## streams and ponds kept in broad valleys, trees thinning to a tree line,
## bare rock tops, and the quick limestone run of the column fill making the
## same blocks as `gen_block`. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const SEED := 20261215
## A region of the test seed where a range rises (the noise is highest
## round it within 4 km of the start).
const MOUNTAIN_REGION := Vector2i(-1, -4)


static func run(t) -> void:
	print("-- mountains: the shape of the ranges")
	var w0 := VoxelWorld.new()
	w0.set_span(8, 8, 8, 8)
	var g0 := WorldGenerator.new(w0, SEED)
	var n: Dictionary = g0._noises()
	var mount: FastNoiseLite = n["mount"]
	# Low land gets nothing; the rise is smooth where it starts.
	var low_ok := true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var samples := 0
	var walk := 0
	var hop := 0
	var cliff := 0
	var top := 0.0
	var tries := 0
	while samples < 3000 and tries < 200000:
		tries += 1
		var x := rng.randf_range(-8000.0, 8000.0)
		var z := rng.randf_range(-8000.0, 8000.0)
		var r := Mountains.rise(x, z, mount, n["large"], n["ridge"], n["hills"])
		if mount.get_noise_2d(x, z) <= Mountains.FROM and r != 0.0:
			low_ok = false
		if r < 30.0:
			continue
		samples += 1
		var h := _h(x, z, n)
		top = maxf(top, h)
		var s := maxf(absf(_h(x + 1.0, z, n) - h), absf(_h(x, z + 1.0, n) - h))
		if s <= 0.5:
			walk += 1
		if s <= 1.0:
			hop += 1
		if s > 2.0:
			cliff += 1
	t.check(low_ok, "no rise where the mountain noise is below FROM")
	t.check(samples == 3000, "mountains rise over a good share of the land (%d of %d spots)" % [samples, tries])
	# All heights stand Basins.LIFT above the world's floor (the room under the
	# sea for deep water; Kyle, 2026-12-23), so the peaks are measured from
	# there. Block raised the ceiling to 384 for it (question 3830), so the
	# headroom check asks for 60 m again.
	t.check(top - Basins.LIFT >= 180.0 and top - Basins.LIFT <= 245.0, "the highest peaks are near 200 m over the world's lift (%.0f m)" % (top - Basins.LIFT))
	var ceiling := float(VoxelWorld.SIZE_CHUNKS.y * VoxelDefs.CHUNK)
	t.check(top < ceiling - 60.0, "headroom is left under the %.0f m ceiling (%.0f m)" % [ceiling, top])
	var fw := walk * 100.0 / maxf(1.0, samples)
	var fh := hop * 100.0 / maxf(1.0, samples)
	var fc := cliff * 100.0 / maxf(1.0, samples)
	t.check(fw >= 55.0 and fh >= 85.0, "mountain slopes are mostly walkable: %.0f%% in half-metre steps, %.0f%% with a hop (question 3223)" % [fw, fh])
	t.check(fc >= 0.5 and fc <= 6.0, "some cliff faces (%.1f%% steeper than 2 m a metre)" % fc)
	# The gap round waters: none in a valley, all of it far beyond.
	t.check(Mountains.gap(10.0, 26.0, Mountains.RIVER_GAP) == 0.0 and Mountains.gap(26.0 + Mountains.RIVER_GAP + 1.0, 26.0, Mountains.RIVER_GAP) == 1.0 \
			and Mountains.gap(INF, 26.0, Mountains.RIVER_GAP) == 1.0, "the mountains fall away into each water's valley (Mountains.gap)")
	t.check(Mountains.tree_share(60.0, 0.0) == 1.0 and Mountains.tree_share(Mountains.TREE_LINE + Mountains.LINE_NOISE, 0.0) == 0.0 \
			and Mountains.tree_share(Mountains.TREE_LINE - Mountains.TREE_THIN * 0.5, 0.0) > 0.0, "trees thin out below the tree line and stop at it")
	t.check(Mountains.TREE_LINE <= top - 45.0 and Mountains.TREE_LINE >= top - 80.0, "the tree line is about 60 m below the peaks (%.0f m, peaks %.0f m; question 3222)" % [Mountains.TREE_LINE, top])

	print("-- mountains: a region with a range")
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(2, 5, 1, 1)
	w.keep_m = 10.0
	var at := Vector3((MOUNTAIN_REGION.x + 0.5) * WorldGenerator.REGION, 0.0, (MOUNTAIN_REGION.y + 0.5) * WorldGenerator.REGION)
	w.generate(SEED, true, [at])
	t.check(w.gen.is_built(MOUNTAIN_REGION), "the mountain region is made")
	var hmax := 0
	var cells := 0
	var steep := 0
	var rock_ok := true
	var rock_n := 0
	var high := [0, 0, 0]   # above the tree line: bare rock, scree, meadow
	var x0 := MOUNTAIN_REGION.x * WorldGenerator.REGION
	var z0 := MOUNTAIN_REGION.y * WorldGenerator.REGION
	var tall: Array[Vector2i] = []
	for cz in range(z0 >> 4, (z0 + WorldGenerator.REGION) >> 4):
		for cx in range(x0 >> 4, (x0 + WorldGenerator.REGION) >> 4):
			var col = w.column(Vector2i(cx, cz))
			if col == null:
				continue
			var hs: PackedInt32Array = col[0]
			var gr: PackedInt32Array = col[3]
			var tops: PackedInt32Array = col[4]
			for ci in 256:
				var h := hs[ci]
				if h > hmax:
					hmax = h
				if h > 150 and tall.size() < 3 and not tall.has(Vector2i(cx, cz)):
					tall.append(Vector2i(cx, cz))
				if tops[ci] < 0 and h >= Mountains.TREE_LINE + Mountains.LINE_NOISE + 1:
					high[0 if gr[ci * 3 + 1] == 0 else (1 if gr[ci * 3] == VoxelDefs.GRAVEL else 2)] += 1
				if tops[ci] < 0 and h >= Mountains.ROCK_LINE + Mountains.LINE_NOISE + 1:
					rock_n += 1
					if gr[ci * 3 + 1] != 0 and gr[ci * 3] != VoxelDefs.GRAVEL:
						rock_ok = false   # (bare rock, or the loose stone of scree: no soil)
				if (ci & 15) < 15 and (ci >> 4) < 15:
					cells += 1
					if absi(hs[ci + 1] - h) > 2 or absi(hs[ci + 16] - h) > 2:
						steep += 1
	t.check(hmax - Basins.LIFT >= 160 and hmax - Basins.LIFT <= 250, "the region's peaks are near 200 m over the world's lift (%d)" % (hmax - Basins.LIFT))
	t.check(rock_n > 0 and rock_ok, "the highest tops are bare rock or scree (%d spots above the rock line)" % rock_n)
	# The high ground is a mix (Kyle, 2026-12-23): bare rock on the steep
	# parts, scree round it and under the cliffs, thin meadow where gentler.
	var hn := maxf(1.0, high[0] + high[1] + high[2])
	t.check(high[0] / hn > 0.1 and high[1] / hn > 0.05 and high[2] / hn > 0.1,
		"above the tree line: %.0f%% bare rock, %.0f%% scree, %.0f%% meadow" % [high[0] * 100.0 / hn, high[1] * 100.0 / hn, high[2] * 100.0 / hn])
	t.check(Mountains.cover(Mountains.TREE_LINE + 20.0, 1.5, 0.0, 0.0) == Mountains.ROCK and Mountains.cover(Mountains.TREE_LINE + 20.0, 0.2, 0.0, 0.0) == Mountains.MEADOW \
			and Mountains.cover(Mountains.TREE_LINE - 40.0, 1.5, 0.0, 0.0) == Mountains.LOWLAND and Mountains.cover(Mountains.TREE_LINE + 20.0, 0.8, 0.0, 0.3) == Mountains.SCREE,
		"Mountains.cover: steep high ground is rock, gentler meadow, steepish scree, below the tree line left alone")
	t.check(steep * 100.0 / maxf(1.0, cells) < 12.0, "few steps over 2 blocks in the range (%.1f%%)" % (steep * 100.0 / maxf(1.0, cells)))
	# Trees thin out to the tree line and none stand above it.
	var below := 0
	var above := 0
	for e in w.generated_entities:
		if String(e.get("type", "")) != "tree":
			continue
		var p: Vector3 = e["pos"]
		if p.x < x0 or p.z < z0 or p.x >= x0 + WorldGenerator.REGION or p.z >= z0 + WorldGenerator.REGION:
			continue
		if p.y >= Mountains.TREE_LINE + Mountains.LINE_NOISE + 1.0:
			above += 1
		else:
			below += 1
	t.check(below > 0 and above == 0, "trees grow below the tree line and not above it (%d below, %d above)" % [below, above])
	# The column fill's quick limestone run makes what gen_block says.
	var same := true
	var checked := 0
	for cc in tall:
		w.chunk_at(Vector3i(cc.x, 0, cc.y))
		for lz in range(0, 16, 5):
			for lx in range(0, 16, 5):
				var x := cc.x * 16 + lx
				var z := cc.y * 16 + lz
				# Below the ground's top block (the top can be cut into cells
				# by what is laid on it after the fill).
				for y in range(0, (w.column(cc)[0] as PackedInt32Array)[lx + lz * 16]):
					checked += 1
					if w.get_block(x, y, z) != w.gen.gen_block(x, y, z):
						if same:
							print("  first difference at ", Vector3i(x, y, z), ": filled ", BlockRegistry.state_name(w.get_block(x, y, z)),
								", generator ", BlockRegistry.state_name(w.gen.gen_block(x, y, z)))
						same = false
	t.check(tall.size() > 0 and checked > 1000 and same, "a mountain column's fill matches the generator block by block (%d blocks)" % checked)
	w.gen.wait_workers()
	w.queue_free()


static func _h(x: float, z: float, n: Dictionary) -> float:
	return Mountains.soften(WorldGenerator.base_height(x, z, n["large"], n["detail"], n["hills"], n["ridge"], 0.0)
		+ Mountains.rise(x, z, n["mount"], n["large"], n["ridge"], n["hills"]))
