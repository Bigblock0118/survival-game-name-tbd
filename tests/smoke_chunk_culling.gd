extends RefCounted
## Smoke checks for chunks the camera can't see (ChunkVisibility,
## ChunkCulling, Q1623, decided by Block, 2026-12-21): face connections, the
## search, what changed between two searches, and the renderer drawing a
## sealed underground chunk for shadows only. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.

const P := ChunkVisibility.P
const P2 := ChunkVisibility.P2


static func run(t) -> void:
	print("-- chunk culling: chunks the camera can't see")
	var op := PackedByteArray()
	op.resize(256)
	op[1] = 1
	var pad := PackedInt32Array()
	pad.resize(P * P * P)
	t.check(ChunkVisibility.faces_of(pad, op) == ChunkVisibility.ALL, "an all-air chunk joins every pair of faces")
	pad.fill(1)
	t.check(ChunkVisibility.faces_of(pad, op) == 0, "an all-solid chunk joins none")
	for x in 16:
		pad[(x + 1) + 9 * P + 9 * P2] = 0
	t.check(ChunkVisibility.faces_of(pad, op) == ChunkVisibility.pair_bit(0, 1),
		"a tunnel along x joins only the two x faces")
	for x in 16:
		pad[(x + 1) + 9 * P + 9 * P2] = 1
	pad[8 + 9 * P + 9 * P2] = 0
	t.check(ChunkVisibility.faces_of(pad, op) == 0, "a pocket that touches no face joins none")

	# A wall of shut chunks at x = 3 on a 5 x 5 x 3 grid: the wall is reached,
	# nothing behind it is.
	var w := 5
	var h := 3
	var conn := PackedInt32Array()
	conn.resize(w * w * h)
	conn.fill(ChunkVisibility.ALL)
	for y in h:
		for z in w:
			conn[3 + z * w + y * w * w] = 0
	var reach := ChunkVisibility.search_grid(conn, w, h, 1, 1, 2)
	var wall_ok := true
	for y in h:
		for z in w:
			wall_ok = wall_ok and reach[3 + z * w + y * w * w] == 1 and reach[4 + z * w + y * w * w] == 0 \
				and reach[0 + z * w + y * w * w] == 1
	t.check(wall_ok, "the search reaches a wall of shut chunks but nothing behind it")
	# A chunk open only from +y to -x: reached from above, the way on goes -x.
	conn.fill(ChunkVisibility.ALL)
	var all_reached := true
	reach = ChunkVisibility.search_grid(conn, w, h, 2, 1, 2)
	for i in reach.size():
		all_reached = all_reached and reach[i] == 1
	t.check(all_reached, "with every chunk open the search reaches all of them")
	var ch := ChunkVisibility.changes(PackedByteArray(), Vector2i.ZERO, 0, ChunkVisibility.search_grid(_walled(w, h), w, h, 1, 1, 2), Vector2i(10, 20), w, h)
	t.check(ch.size() == 4 * w * h and ch[0] == 14 and ch[2] == 20 and ch[3] == 1,
		"the first search lists each chunk it hides, in world chunk coords (%d)" % (ch.size() / 4))
	var back := ChunkVisibility.changes(ChunkVisibility.search_grid(_walled(w, h), w, h, 1, 1, 2), Vector2i(10, 20), w,
		reach, Vector2i(12, 20), w, h)
	var back_ok := back.size() == 4 * w * h
	var k := 0
	while k < back.size():
		back_ok = back_ok and back[k + 3] == 0 and back[k] == 14
		k += 4
	t.check(back_ok, "chunks hidden before and seen now, or off the new grid, are listed as seen (%d)" % (back.size() / 4))

	# The renderer: a meshed chunk walled in by rock two chunks deep all round
	# (its neighbours' connections set shut, as deep rock is) is drawn for
	# shadows only until the camera is beside it. A neighbour of an open
	# chunk is always entered, so a shell that thick is what hides one.
	var r: ChunkRenderer = t.renderer
	var target := Vector3i(-99999, 0, 0)
	for cc in r._instances.keys():
		if cc.y >= 2 and cc.y <= VoxelWorld.SIZE_CHUNKS.y - 3:
			target = cc
			break
	if target.x == -99999:
		t.check(false, "the test world has a meshed chunk to wall in")
		return
	var saved := r.culling._cols.duplicate(true)
	for dy in range(-2, 3):
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				if absi(dx) + absi(dy) + absi(dz) <= 2:
					r.culling.set_conn(target + Vector3i(dx, dy, dz), 0)
	# From the sky, four chunks off to the side.
	var cam := Vector3(target * VoxelDefs.CHUNK) + Vector3(8 + VoxelDefs.CHUNK * 4, 0, 8)
	cam.y = VoxelWorld.SIZE_CHUNKS.y * VoxelDefs.CHUNK - 1.0
	_search(r, cam)
	var mi: MeshInstance3D = r._instances.get(target)
	t.check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and r.culling._hidden.has(target),
		"a chunk walled in by rock is drawn for shadows only (%d hidden)" % r.culling.hidden_count())
	_search(r, Vector3(target * VoxelDefs.CHUNK) + Vector3(8, 8, 8))
	t.check(mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"with the camera inside it the chunk is drawn")
	_search(r, cam)
	var hid := mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	r.cull_hidden = false
	r._step_culling(cam)
	t.check(hid and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and r.culling.hidden_count() == 0,
		"with culling off every chunk is drawn")
	r.cull_hidden = true
	r.culling._cols = saved
	_search(r, cam)
	t.check(not r.culling._hidden.has(target), "with the rock open again the chunk is drawn")
	# The renderer keeps the mesher's face connections for what it meshed.
	var same := 0
	var n := 0
	for cc in r._instances.keys():
		if n >= 20:
			break
		n += 1
		var want := int(ChunkMesher.build(r.world.snapshot_for_mesh(cc))["conn"])
		var col: PackedInt32Array = r.culling._cols.get(Vector2i(cc.x, cc.z), PackedInt32Array())
		var have := ChunkVisibility.ALL if col.is_empty() else col[cc.y]
		if have == want:
			same += 1
	t.check(same == n, "the renderer keeps each meshed chunk's face connections (%d of %d)" % [same, n])


## A camera at `cam` and the search run until it has answered.
static func _search(r: ChunkRenderer, cam: Vector3) -> void:
	r.culling._dirty = true
	r.culling._last_ms = -100000
	r._step_culling(cam)
	for i in 400:
		OS.delay_msec(5)
		r._step_culling(cam)
		if r.culling._task < 0:
			break


static func _walled(w: int, h: int) -> PackedInt32Array:
	var conn := PackedInt32Array()
	conn.resize(w * w * h)
	conn.fill(ChunkVisibility.ALL)
	for y in h:
		for z in w:
			conn[3 + z * w + y * w * w] = 0
	return conn
