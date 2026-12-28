extends RefCounted
## Smoke checks for the corner shading of blocks (voxel ambient occlusion;
## Block, 2026-12-28; docs/design/world-lighting.md): every corner of every
## square face is as dark as the cells round it say, counted here from the
## world's own cells and not from the mesher's padded copy, across chunk
## borders too, and an edit redraws the chunks it shades.

const UP := 210   # blocks up: open sky over the test world's land


static func run(t) -> void:
	print("-- corner shading")
	var w: VoxelWorld = t.world
	check_levels(t)
	check_natural(t, w)
	check_built(t, w)


## The pure part: levels from the eight neighbours in front of a face.
static func check_levels(t) -> void:
	var open := ChunkMesher.CORNER_OPEN
	t.check(ChunkMesher._corner_code(0, 0, 0, 0, 0, 0, 0, 0) == open, "a face with nothing beside it stays bright")
	t.check(ChunkMesher._corner_code(1, 0, 0, 0, 0, 0, 0, 0) == 0b10_11_11_10, "a wall on the left takes a level off the two left corners")
	t.check(ChunkMesher._corner_code(0, 0, 0, 0, 0, 0, 1, 0) == 0b11_10_11_11, "a block across a corner darkens that corner alone")
	t.check(ChunkMesher._corner_code(1, 0, 1, 0, 0, 0, 0, 0) == 0b10_11_10_00 and ChunkMesher._corner_code(1, 0, 1, 0, 1, 0, 0, 0) == 0b10_11_10_00,
		"two walls that meet shut the corner between them, whatever is behind it")
	t.check(ChunkMesher._corner_code(1, 1, 1, 1, 1, 1, 1, 1) == 0, "the bottom of a one block pit is dark at every corner")
	var s: Array[float] = ChunkMesher.CORNER_SHADE
	t.check(s[3] == 1.0 and s[0] < s[1] and s[1] < s[2] and s[2] < 1.0 and s[0] >= 0.4, "each level is darker than the last, none near black")


## Land as the generator lays it: whole and half blocks, slopes and streams.
static func check_natural(t, w: VoxelWorld) -> void:
	var quads := 0
	var shaded := 0
	var wrong := 0
	var done := 0
	for x in range(4, 9):
		for y in w.levels(x, 6):
			var cc := Vector3i(x, y, 6)
			if done >= 8 or not w.chunk_needs_mesh(cc):
				continue
			var r := count_wrong(w, cc)
			quads += r[0]
			shaded += r[1]
			wrong += r[2]
			done += 1
	t.check(quads > 500 and shaded > 50 and wrong == 0,
		"natural ground is shaded at its corners as its cells say (%d faces, %d shaded, %d wrong)" % [quads, shaded, wrong])


## A heap of whole, half, dug and built blocks over the point where eight chunks meet.
static func check_built(t, w: VoxelWorld) -> void:
	var c := Vector3i(6 * 16, UP / 16 * 16, 6 * 16)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var half: PackedInt32Array = BlockRegistry.tables()["half_variant"]
	var walls: Array[int] = [BlockRegistry.id("stone_block"), BlockRegistry.id("brick_block")]
	t.check(walls.all(func(id: int) -> bool: return id > 0 and BlockRegistry.tables()["crowd"][id] == 1),
		"a built wall that fills its block shades the corners round it")
	for x in range(-3, 3):
		for y in range(-3, 3):
			for z in range(-3, 3):
				var b := c + Vector3i(x, y, z)
				var r := rng.randf()
				if r < 0.3:
					w.set_block(b.x, b.y, b.z, VoxelDefs.GRANITE)
				elif r < 0.4:
					w.set_block(b.x, b.y, b.z, half[VoxelDefs.GRASS])
				elif r < 0.5:
					w.set_block(b.x, b.y, b.z, walls[rng.randi() % 2])
				elif r < 0.65:
					w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
					for i in 3:
						w.set_micro(b.x * 2 + rng.randi() % 2, b.y * 2 + rng.randi() % 2, b.z * 2 + rng.randi() % 2, VoxelDefs.AIR)
	# A brick wall along a row of half-height grass, its feet down to the ground.
	for x in range(-3, 3):
		w.set_block(c.x + x, c.y + 4, c.z, half[VoxelDefs.GRASS])
		w.set_block(c.x + x, c.y + 4, c.z + 1, half[VoxelDefs.GRASS])
		w.set_block(c.x + x, c.y + 5, c.z, walls[1] if x != 1 else 0)
	var quads := 0
	var shaded := 0
	var wrong := 0
	for i in 8:
		var r := count_wrong(w, Vector3i(c / 16) - Vector3i(i & 1, (i >> 1) & 1, i >> 2))
		quads += r[0]
		shaded += r[1]
		wrong += r[2]
	t.check(quads > 200 and shaded > 100 and wrong == 0,
		"a heap of whole, half, dug and built blocks over a chunk corner is too (%d faces, %d shaded, %d wrong)" % [quads, shaded, wrong])
	# An edit in a chunk's corner shades faces in all seven chunks round it.
	w.pop_dirty()
	w.set_block(c.x, c.y, c.z, VoxelDefs.AIR)
	w.set_block(c.x, c.y, c.z, VoxelDefs.GRANITE)
	var dirty: Array = w.pop_dirty()
	var missed := 0
	for i in 8:
		var cc := Vector3i(c / 16) - Vector3i(i & 1, (i >> 1) & 1, i >> 2)
		if not dirty.has(cc):
			missed += 1
	t.check(missed == 0 and dirty.size() == 8, "a block set in a chunk's corner redraws the eight chunks that touch it (%d of 8 missed, %d redrawn)" % [missed, dirty.size()])
	for x in range(-3, 3):
		for y in range(-3, 6):
			for z in range(-3, 3):
				w.set_block(c.x + x, c.y + y, c.z + z, VoxelDefs.AIR)


## [square faces, shaded ones, faces with a corner that isn't what the cells
## round it say or that is split along its darker diagonal] of chunk cc.
static func count_wrong(w: VoxelWorld, cc: Vector3i) -> Array[int]:
	var out: Array[int] = [0, 0, 0]
	var m: Array = ChunkMesher.build(w.snapshot_for_mesh(cc))["opaque"]
	if m.is_empty():
		return out
	var vv: PackedVector3Array = m[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = m[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = m[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = m[Mesh.ARRAY_INDEX]
	var solid: PackedByteArray = BlockRegistry.tables()["crowd"]
	var org := Vector3(cc * 16)
	for q in range(0, vv.size() / 4):
		var b := q * 4
		var mid := (vv[b] + vv[b + 2]) * 0.5
		var n := nn[b]
		var lv: Array[int] = []
		for k in 4:
			var p := vv[b + k]
			var to := (mid - p).sign() * 0.25
			var a1 := Vector3(to.x, 0, 0) if to.x != 0.0 else Vector3(0, to.y, 0)
			var a2 := to - a1
			var at := org + p + n * 0.25
			var s1 := _solid(w, solid, at - a1 + a2)
			var s2 := _solid(w, solid, at + a1 - a2)
			lv.append(0 if s1 + s2 == 2 else 3 - s1 - s2 - _solid(w, solid, at - a1 - a2))
		# A textured face carries only its direction's own brightness.
		var full: float = ChunkMesher.SHADE[ChunkMesher.NORMALS.find(n.round())]
		var bad := false
		for k in 4:
			if absf(col[b + k].r - full * ChunkMesher.CORNER_SHADE[lv[k]]) > 0.004:
				bad = true
		# The shared edge of its two triangles joins the brighter pair.
		var first := idx[q * 6] - b
		if lv[first] + lv[(first + 2) % 4] < lv[(first + 1) % 4] + lv[(first + 3) % 4]:
			bad = true
		out[0] += 1
		if lv != [3, 3, 3, 3]:
			out[1] += 1
		if bad:
			out[2] += 1
	return out


static func _solid(w: VoxelWorld, solid: PackedByteArray, at: Vector3) -> int:
	var c := Vector3i((at * 2.0).floor())
	if solid[w.get_micro(c.x, c.y, c.z)] == 1:
		return 1
	# A built wall over a half-height step fills the open half down to it.
	var up := w.get_micro(c.x, c.y + 1, c.z)
	if c.y % 2 == 0 or BlockRegistry.tables()["shape"][up] == 0 or solid[up] == 0:
		return 0
	var low := 0
	for i in 4:
		var x := (c.x >> 1) * 2 + (i & 1)
		var z := (c.z >> 1) * 2 + (i >> 1)
		if solid[w.get_micro(x, c.y, z)] == 1:
			return 0
		low += solid[w.get_micro(x, c.y - 1, z)]
	return 1 if low > 0 else 0
