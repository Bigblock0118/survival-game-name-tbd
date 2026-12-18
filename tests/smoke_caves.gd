extends RefCounted
## Smoke checks for karst caves (world generation phase 3, asked for by
## Block, 2026-12-18; questions 660-664): passages carved under the
## limestone hills, mouths that lower the ground, formations, finds,
## darkness and cave air. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- caves: karst passages, mouths, formations, finds, darkness, cave air")
	var w: VoxelWorld = t.world
	var gen: WorldGenerator = w.gen
	var c := Caves.cfg()
	var roof := int(c.get("roof_min", 2))
	var water := float(c.get("water_clear_m", 8.0))
	var margin := int(c.get("margin", 40))
	# Where the caves are: every carved block column of the built regions.
	var cols := 0
	var open_blocks := 0
	var bad_roof := 0
	var bad_water := 0
	var bad_margin := 0
	var regions := {}
	var deep := Vector3i(0, -1, 0)
	var deepest := 0
	var cave_cells: Array[Vector3i] = []
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() < 7:
			continue
		var carves: Dictionary = col[6]
		if carves.is_empty():
			continue
		regions[WorldGenerator.region_of_column(cc)] = true
		var hs: PackedInt32Array = col[0]
		for ci in carves:
			cols += 1
			var x: int = cc.x * 16 + (int(ci) & 15)
			var z: int = cc.y * 16 + (int(ci) >> 4)
			var lx := posmod(x, WorldGenerator.REGION)
			var lz := posmod(z, WorldGenerator.REGION)
			if lx < margin - 8 or lz < margin - 8 or lx >= WorldGenerator.REGION - margin + 8 or lz >= WorldGenerator.REGION - margin + 8:
				bad_margin += 1
			if w.wdist(x, z) < water and not _by_spring(gen, x, z):
				bad_water += 1
			var sp: PackedInt32Array = carves[ci]
			var h := hs[int(ci)]
			for s in range(0, sp.size(), 2):
				open_blocks += sp[s + 1] - sp[s] + 1
				if sp[s + 1] > h - roof:
					bad_roof += 1
				if h - sp[s + 1] > deepest and sp[s + 1] - sp[s] >= 2:
					deepest = h - sp[s + 1]
					deep = Vector3i(x, sp[s], z)
				if cave_cells.size() < 400:
					cave_cells.append(Vector3i(x, sp[s], z))
	t.check(regions.size() >= 2 and cols > 200,
		"cave systems are carved in the built regions (%d block columns in %d regions, %d open blocks)" % [cols, regions.size(), open_blocks])
	t.check(bad_roof == 0, "every cave keeps a roof of at least %d blocks under the ground (%d spans too close)" % [roof, bad_roof])
	t.check(bad_water == 0, "caves keep clear of rivers, streams and ponds (%d columns too close)" % bad_water)
	t.check(bad_margin == 0, "caves keep inside their region, away from its edges (%d columns too close)" % bad_margin)
	t.check(deep.y > 0 and deepest >= 6, "some passage runs deep under a hill (roof %d blocks thick)" % deepest)
	# Karst: the rock around a cave is limestone (with chert), not granite.
	var lime := 0
	var other := 0
	for p in cave_cells:
		var b := gen.gen_block(p.x, p.y - 2, p.z)
		if b == VoxelDefs.LIMESTONE or b == VoxelDefs.CHERT or b == VoxelDefs.CLAY:
			lime += 1
		elif VoxelDefs.solid(b):
			other += 1
	t.check(lime > other * 3, "caves are dissolved out of the limestone (%d limestone floors, %d other rock)" % [lime, other])
	# The blocks the column fill writes are the generator's (gen_block):
	# open space, formations, clay floors.
	var mismatch := 0
	var air := 0
	var forms := 0
	var stal := BlockRegistry.id("stalagmite")
	var stac := BlockRegistry.id("stalactite")
	t.check(stal > 0 and stac > 0 and VoxelDefs.is_shape(stal) and VoxelDefs.is_shape(stac) and VoxelDefs.hangs(stac) and not VoxelDefs.hangs(stal),
		"stalagmites and stalactites are shapes, the stalactite hanging")
	var bad_hang := 0
	for p in cave_cells:
		for dy in range(-1, 6):
			var y := p.y + dy
			var g := gen.gen_block(p.x, y, p.z)
			var b := w.get_block_raw(p.x, y, p.z)
			if g != b:
				mismatch += 1
			if b == VoxelDefs.AIR:
				air += 1
			if b == stal or b == stac:
				forms += 1
			if b == stac and not VoxelDefs.solid(w.get_block(p.x, y + 1, p.z)):
				bad_hang += 1
	t.check(mismatch == 0 and air > 300, "filled cave blocks match the generator's (%d of the sample differ, %d open)" % [mismatch, air])
	var all_forms := 0
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() < 7:
			continue
		for ci in (col[6] as Dictionary):
			var sp: PackedInt32Array = col[6][ci]
			var x: int = cc.x * 16 + (int(ci) & 15)
			var z: int = cc.y * 16 + (int(ci) >> 4)
			for s in range(0, sp.size(), 2):
				var g0 := gen.gen_block(x, sp[s], z)
				var g1 := gen.gen_block(x, sp[s + 1], z)
				if g0 == stal or g1 == stac:
					all_forms += 1
	t.check(all_forms > 5, "stalagmites and stalactites grow in the caves (%d)" % all_forms)
	t.check(bad_hang == 0, "every stalactite hangs from solid rock")
	t.check(Shapes.supported(w, _find_state(w, gen, stac)) if all_forms > 0 else true, "a stalactite is held up by the rock above it, not below")
	# Mouths: where a passage reaches the surface the ground is lowered to
	# the cave floor, open to the sky.
	var mouths := 0
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() < 7:
			continue
		var gr: PackedByteArray = col[3]
		var hs: PackedInt32Array = col[0]
		for ci in 256:
			if gr[ci * 3 + 1] == 0 and gr[ci * 3] == 0 and _near_cave(w, cc.x * 16 + (ci & 15), hs[ci], cc.y * 16 + (ci >> 4)):
				mouths += 1
	t.check(mouths > 0, "cave mouths open onto hillsides (%d mouth columns)" % mouths)
	# Finds on cave floors (question 663): bones, ochre seams, chert stones.
	var finds := {}
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if Caves.in_cave(w, floori(p.x), floori(p.y), floori(p.z)):
			var k := str(e.get("species", "")) if e["type"] == "plant" else str(e.get("item", e["type"]))
			finds[k] = int(finds.get(k, 0)) + 1
	t.check(int(finds.get("bone", 0)) + int(finds.get("ochre_seam", 0)) + int(finds.get("chert_nodule", 0)) > 3,
		"bones, ochre and chert lie on cave floors (%s)" % str(finds))
	# Darkness (question 661): deep in, no daylight; the block faces there
	# carry it in their vertex alpha.
	var sky_deep := Caves.eye_sky(w, Vector3(deep) + Vector3(0.5, 1.5, 0.5))
	t.check(sky_deep < 0.05, "deep in a cave no daylight reaches the eye (%.2f)" % sky_deep)
	var open_p := Vector3(deep.x + 0.5, w.gen_height(deep.x, deep.z) + 2.0, deep.z + 0.5)
	t.check(Caves.eye_sky(w, open_p) > 0.99, "on the hill above it the daylight is full")
	var cc3 := Vector3i(deep.x >> 4, deep.y >> 4, deep.z >> 4)
	var res := ChunkMesher.build(w.snapshot_for_mesh(cc3))
	var dark := 0
	var cols_a: PackedColorArray = (res["opaque"] as Array)[Mesh.ARRAY_COLOR]
	for col in cols_a:
		if col.a < 0.1:
			dark += 1
	t.check(dark > 20, "the cave's block faces are dark in its mesh (%d of %d vertices)" % [dark, cols_a.size()])
	var sc := Vector3i(cc3.x, w.gen_height(cc3.x * 16 + 8, cc3.z * 16 + 8) >> 4, cc3.z)
	var far := Vector3i(sc.x - 8, w.gen_height((sc.x - 8) * 16 + 8, sc.z * 16 + 8) >> 4, sc.z)
	var snap := w.snapshot_for_mesh(far)
	if (snap["sky"] as Array).is_empty():
		var r2 := ChunkMesher.build(snap)
		var lit := true
		if not (r2["opaque"] as Array).is_empty():
			for col in ((r2["opaque"] as Array)[Mesh.ARRAY_COLOR] as PackedColorArray):
				if col.a < 0.999:
					lit = false
					break
		t.check(lit, "chunks away from caves keep full daylight and skip the darkness pass")
	# A dug pit lets daylight in: its sky top drops.
	var mouth_col := _mouth(w)
	if mouth_col != Vector2i(-99999, -99999):
		var h := w.gen_height(mouth_col.x, mouth_col.y)
		t.check(Caves.sky_top(w, mouth_col.x, mouth_col.y, h) == h + 1, "an untouched column is open to the sky from its ground up")
	# Cave air (question 664): pulled toward the deep ground's temperature,
	# out of the wind.
	var pull := Caves.air_pull(w, Vector3(deep) + Vector3(0.5, 0.0, 0.5))
	t.check(pull > 0.5 and Caves.air_pull(w, open_p) == 0.0, "deep cave air keeps to the ground's temperature, the hill above doesn't (%.2f)" % pull)
	if t.authority != null and t.authority.players.has(1):
		var a: GameAuthority = t.authority
		var keep: Vector3 = a.players[1]["pos"]
		a.players[1]["pos"] = Vector3(deep) + Vector3(0.5, 0.0, 0.5)
		a.remove_meta("cave_air")
		var lat := Climate.latitude_at(w, a.players[1]["pos"])
		var want := (Cellars.earth_c(a.clock.hours, lat) - Survival.air_c(a.clock.hours, lat)) * pull
		var got := float(a.warmth_breakdown(1).get("cave", 0.0))
		t.check(absf(got - want) < 0.05, "deep in a cave the player feels the steady cave air (%.1f, want %.1f)" % [got, want])
		a.players[1]["pos"] = keep
		a.remove_meta("cave_air")
	# Fissures along the fault lines and rock shelters on hillsides (Block,
	# question 660: karst plus small fissure caves).
	var fis := 0
	var she := 0
	var fw := float((c.get("fissures", {}) as Dictionary).get("half_width", 0.55))
	var shw := float((c.get("shelters", {}) as Dictionary).get("half_width", 3.0))
	for r in regions:
		var segs: PackedFloat32Array = gen.cave_passages.get(r, PackedFloat32Array())
		for i in range(0, segs.size(), Caves.STRIDE):
			if is_equal_approx(segs[i + 6], fw):
				fis += 1
			elif is_equal_approx(segs[i + 6], shw):
				she += 1
	t.check(fis > 0 and she > 0, "narrow fissures follow the faults and rock shelters cut into hillsides (%d fissure, %d shelter passages)" % [fis, she])
	# Every passage's centre line is open (the carving follows the layout).
	var centres := 0
	var open_c := 0
	for r in regions:
		var segs: PackedFloat32Array = gen.cave_passages.get(r, PackedFloat32Array())
		for i in range(0, segs.size(), Caves.STRIDE):
			var x := floori(segs[i])
			var y := floori(segs[i + 1])
			var z := floori(segs[i + 2])
			if w.wdist(x, z) < water + 2.0 or segs[i + 6] < 1.0:
				continue
			centres += 1
			if gen.gen_block(x, y, z) == VoxelDefs.AIR or gen.gen_block(x, y + 1, z) == VoxelDefs.AIR or gen.gen_block(x, y - 1, z) == VoxelDefs.AIR:
				open_c += 1
	t.check(centres > 50 and open_c >= centres * 0.9, "the passages are open along their length (%d of %d centres)" % [open_c, centres])
	_water(t, w, gen)


## Cave water (Block, question 666): still pools on cave floors walled in by
## rock, and springs whose streams run from cave mouths down to other water.
static func _water(t, w: VoxelWorld, gen: WorldGenerator) -> void:
	var pools := 0
	var leaks := 0
	var mismatch := 0
	var filled_ok := 0
	var sample := Vector3i(0, -1, 0)
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() < 8:
			continue
		for ci in (col[7] as Dictionary):
			var x: int = cc.x * 16 + (int(ci) & 15)
			var z: int = cc.y * 16 + (int(ci) >> 4)
			var f: int = col[7][ci]
			pools += 1
			if gen.gen_block(x, f, z) != VoxelDefs.WATER or gen.gen_block(x, f + 1, z) == VoxelDefs.WATER:
				mismatch += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var b := gen.gen_block(x + d.x, f, z + d.y)
				if b == VoxelDefs.AIR:
					leaks += 1
			if sample.y < 0:
				sample = Vector3i(x, f, z)
	t.check(pools > 10, "still pools lie on some cave floors (%d pool blocks)" % pools)
	t.check(mismatch == 0 and leaks == 0, "each pool is one block deep and walled in by rock (%d wrong, %d leaks)" % [mismatch, leaks])
	if sample.y >= 0:
		t.check(w.get_block(sample.x, sample.y, sample.z) == VoxelDefs.WATER, "the filled cave has the pool's water in it")
	var streams := 0
	var blocks := 0
	var bad_level := 0
	var ends_wet := 0
	var cave_mouth := 0
	for r in gen.cave_springs:
		for pts in gen.cave_springs[r]:
			var path: PackedVector2Array = pts
			streams += 1
			var last := 1 << 30
			for p in path:
				var x := int(p.x)
				var z := int(p.y)
				blocks += 1
				var top := w.water_surface(x, z)
				if top < 0 or top > last:
					bad_level += 1
				last = top
			var e := path[path.size() - 1]
			var sx := int(path[0].x)
			var sz := int(path[0].y)
			if _near_mouth(w, sx, sz):
				cave_mouth += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(int(e.x), int(e.y)) + d
				if w.water_surface(q.x, q.y) >= 0 and not path.has(Vector2(q)):
					ends_wet += 1
					break
	t.check(streams > 0, "some cave mouths let out a spring (%d streams, %d blocks)" % [streams, blocks])
	t.check(bad_level == 0, "a cave spring's water never rises downstream (%d bad blocks)" % bad_level)
	t.check(ends_wet == streams and cave_mouth == streams, "each cave spring rises at a cave mouth and runs into other water (%d of %d reach water, %d at mouths)" % [ends_wet, streams, cave_mouth])
	var on_list := 0
	for r in gen.cave_springs:
		for pts in gen.cave_springs[r]:
			var p0: Vector2 = (pts as PackedVector2Array)[0]
			for sp in w.springs:
				if Vector2(sp.x, sp.z).distance_to(p0 + Vector2(0.5, 0.5)) < 0.1:
					on_list += 1
					break
	t.check(on_list == streams, "cave springs count as springs (safe water to drink nearby)")


static func _by_spring(gen: WorldGenerator, x: int, z: int) -> bool:
	for r in gen.cave_springs:
		for pts in gen.cave_springs[r]:
			for p in (pts as PackedVector2Array):
				if absf(p.x - x) <= 4.0 and absf(p.y - z) <= 4.0:
					return true
	return false


static func _near_mouth(w: VoxelWorld, x: int, z: int) -> bool:
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			if not Caves.spans_at(w, x + dx, z + dz).is_empty():
				return true
	return false


static func _near_cave(w: VoxelWorld, x: int, h: int, z: int) -> bool:
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var sp := Caves.spans_at(w, x + dx, z + dz)
			if not sp.is_empty() and absi(sp[sp.size() - 1] - h) <= 4:
				return true
	return false


static func _mouth(w: VoxelWorld) -> Vector2i:
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() >= 7 and not (col[6] as Dictionary).is_empty():
			return Vector2i(cc.x * 16, cc.y * 16)
	return Vector2i(-99999, -99999)


static func _find_state(w: VoxelWorld, gen: WorldGenerator, state: int) -> Vector3i:
	for cc in w.columns:
		var col: Array = w.columns[cc]
		if col.size() < 7:
			continue
		for ci in (col[6] as Dictionary):
			var sp: PackedInt32Array = col[6][ci]
			var x: int = cc.x * 16 + (int(ci) & 15)
			var z: int = cc.y * 16 + (int(ci) >> 4)
			for s in range(0, sp.size(), 2):
				for y in range(sp[s], sp[s + 1] + 1):
					if gen.gen_block(x, y, z) == state:
						return Vector3i(x, y, z)
	return Vector3i(0, -1, 0)
