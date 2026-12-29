extends RefCounted
## Smoke checks for the trail look (Block, 2026-12-20: trampled paths get their
## own look, not plain dirt): every wear stage is its own textured block, half
## blocks too, and the mesher marks where tops of different wear meet so the
## block shader frays the edge (ChunkMesher._edge_code). Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- trail look")
	var tg := Trails.trodden()
	var te := Trails.trail_earth()
	var pk := Trails.packed()
	t.check(tg > 0 and te > 0 and tg != te, "trodden grass and trail earth are block states")
	for m in [tg, te, pk]:
		t.check(VoxelDefs.solid(m) and BlockTextures.is_textured(m, 0) and BlockTextures.is_textured(m, 2),
			"%s is solid and textured" % BlockRegistry.state_name(m))
	var tex := BlockTextures.mesh_table()
	var hv: PackedInt32Array = BlockRegistry.tables()["half_variant"]
	var top := func(m: int) -> int: return tex[m * BlockTextures.STRIDE]
	t.check(top.call(tg) != top.call(VoxelDefs.GRASS) and top.call(te) != top.call(VoxelDefs.DIRT) and top.call(pk) != top.call(VoxelDefs.DIRT)
		and top.call(te) != top.call(pk), "each wear stage has its own top texture, none plain grass or dirt")
	# Path sides (Kyle, 2026-12-22): a step's side shows the path's worn edge, not plain dug dirt.
	var side := func(m: int) -> int: return tex[m * BlockTextures.STRIDE + 2]
	t.check(side.call(te) != side.call(VoxelDefs.DIRT) and side.call(pk) != side.call(VoxelDefs.DIRT) and side.call(te) != side.call(pk),
		"trail and packed earth sides have their own worn edge textures")
	t.check(hv[tg] > 0 and hv[te] > 0 and hv[tg] < BlockRegistry.IDENTITY_MAX and hv[te] < BlockRegistry.IDENTITY_MAX,
		"trodden grass and trail earth have half-height blocks for the hills' 0.5 m steps")
	var worn: PackedByteArray = BlockRegistry.tables()["worn"]
	t.check(worn[VoxelDefs.GRASS] == 1 and worn[tg] == 2 and worn[te] == 3 and worn[pk] == 4 and worn[VoxelDefs.DIRT] == 0,
		"tops carry their wear for blending (grass 1, trodden 2, trail 3, packed 4; dug dirt none)")
	t.check(ToolDefs.cut_yield(tg) == "sod_block" and ToolDefs.cut_yield(te) == "dirt_block", "a spade still cuts sod or dirt out of a path")

	# Edge codes: a padded block with a 1-wide trail along z (x = 8) in grass.
	var P := ChunkMesher.P
	var P2 := ChunkMesher.P2
	var pad := PackedInt32Array()
	pad.resize(P * P2)
	pad.fill(VoxelDefs.AIR)
	for z in P:
		for x in P:
			for y in 5:
				pad[x + z * P + y * P2] = VoxelDefs.DIRT
			pad[x + z * P + 5 * P2] = te if x == 8 else VoxelDefs.GRASS
	var coff := PackedInt32Array()
	coff.resize(pad.size())
	coff.fill(-1)
	var cells := PackedInt32Array()
	var halfp := PackedByteArray()
	halfp.resize(pad.size())
	var op: PackedByteArray = BlockRegistry.tables()["solid"]
	var p_trail := 8 + 8 * P + 5 * P2
	var p_grass := 9 + 8 * P + 5 * P2
	var p_far := 3 + 8 * P + 5 * P2
	var c_trail := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, p_trail, te, false)
	var c_grass := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, p_grass, VoxelDefs.GRASS, false)
	var c_far := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, p_far, VoxelDefs.GRASS, false)
	var dec := func(c: float) -> Array:
		var r := int(c) - 1
		var out: Array = []
		for i in 9:
			out.append(r % 5)
			r /= 5
		return out
	t.check(dec.call(c_trail) == [3, 1, 1, 3, 3, 1, 1, 1, 1],
		"a trail top carries its wear and its neighbours': grass on both sides, trail ahead and behind (%s)" % [dec.call(c_trail)])
	t.check(dec.call(c_grass) == [1, 1, 3, 1, 1, 1, 3, 1, 3],
		"the grass beside it sees the trail on its -x side and corners (%s)" % [dec.call(c_grass)])
	var wl := ChunkMesher.worn_layers(tex, worn)
	t.check(int(wl.x) == top.call(VoxelDefs.GRASS) and int(wl.y) == top.call(tg) and int(wl.z) == top.call(te) and int(wl.w) == top.call(pk),
		"the shader gets each wear's top texture (%s)" % wl)
	t.check(c_far == 0.0, "grass far from any path draws as before (no blend)")
	t.check(ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, 4 + 4 * P + 4 * P2, VoxelDefs.DIRT, false) == 0.0,
		"dug dirt never blends")
	# A covered neighbour (a block on top of it) isn't a top, so it doesn't count.
	pad[7 + 8 * P + 6 * P2] = VoxelDefs.GRANITE
	pad[9 + 8 * P + 6 * P2] = VoxelDefs.GRANITE
	pad[7 + 7 * P + 6 * P2] = VoxelDefs.GRANITE
	pad[7 + 9 * P + 6 * P2] = VoxelDefs.GRANITE
	pad[9 + 7 * P + 6 * P2] = VoxelDefs.GRANITE
	pad[9 + 9 * P + 6 * P2] = VoxelDefs.GRANITE
	# What is left is the trail's own kind to the north and south: no blend, but the
	# top is on a path that runs along z, so it carries the turn flag (question 1223).
	var c_cov := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, p_trail, te, false)
	t.check(c_cov >= ChunkMesher.TURN_CODE and dec.call(c_cov - ChunkMesher.TURN_CODE) == [3, 0, 0, 3, 3, 0, 0, 0, 0],
		"a neighbour covered by another block isn't part of the ground's top")
	_diagonal(t, pad, coff, cells, halfp, op, worn, te, wl)
	# A real chunk mesh: the trail and the grass beside it carry codes in UV.y.
	_spring_back(t, tg)
	_chunk_corner(t, te)
	var mesh_codes := _mesh_codes(t, te)
	t.check(mesh_codes > 0, "a meshed chunk carries path edge codes on the tops beside a trail (%d faces)" % mesh_codes)


## Diagonal paths (Block, question 1404): a line of trail earth along x = z marks
## its tops for the south-east drawing, one along x + z for the north-east one;
## a straight path and a wide patch keep the older marks, and each wear's
## diagonal drawing sits a fixed number of layers on from its straight one.
static func _diagonal(t, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, halfp: PackedByteArray,
		op: PackedByteArray, worn: PackedByteArray, te: int, wl: Vector4) -> void:
	var P := ChunkMesher.P
	var P2 := ChunkMesher.P2
	for z in P:
		for x in P:
			pad[x + z * P + 6 * P2] = VoxelDefs.AIR   # nothing covers a top (the checks above left some covered)
			pad[x + z * P + 5 * P2] = VoxelDefs.GRASS
	for i in range(3, 14):
		pad[i + i * P + 5 * P2] = te
	var c_se := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, 8 + 8 * P + 5 * P2, te, false)
	t.check(c_se >= 2.0 * ChunkMesher.TURN_CODE and c_se < 3.0 * ChunkMesher.TURN_CODE,
		"a trail along the south-east diagonal marks its tops for the diagonal drawing (%s)" % c_se)
	for z in P:
		for x in P:
			pad[x + z * P + 5 * P2] = VoxelDefs.GRASS
	for i in range(3, 14):
		pad[i + (16 - i) * P + 5 * P2] = te
	var c_ne := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, 8 + 8 * P + 5 * P2, te, false)
	t.check(c_ne >= 3.0 * ChunkMesher.TURN_CODE and c_ne < 4.0 * ChunkMesher.TURN_CODE,
		"one along the north-east diagonal is marked for the mirrored drawing (%s)" % c_ne)
	for z in P:
		for x in P:
			pad[x + z * P + 5 * P2] = te if (x >= 5 and x <= 11 and z >= 5 and z <= 11) else VoxelDefs.GRASS
	var c_wide := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, 8 + 8 * P + 5 * P2, te, false)
	t.check(c_wide < ChunkMesher.TURN_CODE, "the middle of a wide patch has no direction (%s)" % c_wide)
	_corner_joins(t, pad, coff, cells, halfp, op, worn, te)
	var keys := ["pathdiag.trodden_grass", "pathdiag.trail_earth", "pathdiag.packed_earth"]
	var layers := []
	for k in keys:
		layers.append(BlockTextures.entity_layer(k))
		t.check(BlockTextures.entity_layer(k) > 0 and BlockTextures.entity_variants(k) == 2, "%s has two diagonal drawings" % k)
	var shift := ChunkMesher.worn_diag_shift(wl, layers)
	var tex := BlockTextures.mesh_table()
	var top := func(m: int) -> int: return tex[m * BlockTextures.STRIDE]
	var stages := [Trails.trodden(), Trails.trail_earth(), Trails.packed()]
	for k in 3:
		t.check(shift[k + 1] != 0.0 and BlockTextures.entity_layer(keys[k]) + 1 - (top.call(stages[k]) + 1) == int(shift[k + 1]),
			"%s's second variant is the same number of layers on as its first" % keys[k])
	# The shader picks the turn and the diagonal layer with selects, never by
	# branching on a whole number worked out from the code: that form reset
	# the AMD RX 5600 XT's driver within minutes (Kyle's PC, question 2070).
	var code: String = (load("res://scripts/world/blocks.gdshader") as Shader).code
	t.check(code.contains("worn_diag_shift") and not code.contains("int mode") and not code.contains("worn_diag_shift["),
		"the ground shader picks diagonal layers with selects (question 2070)")


## Corner joints (Block, question 2060): the grass beside a one-wide diagonal,
## whose two sides at a corner are the path and whose top across the corner is
## grass, is marked for the band's diagonal drawing, so the shader lays the
## path on across that corner; grass away from the joints, and grass beside a
## straight path, is not.
static func _corner_joins(t, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, halfp: PackedByteArray,
		op: PackedByteArray, worn: PackedByteArray, te: int) -> void:
	var P := ChunkMesher.P
	var P2 := ChunkMesher.P2
	var mode := func(x: int, z: int) -> int:
		var c := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, x + z * P + 5 * P2, pad[x + z * P + 5 * P2], false)
		return int(floor(c / ChunkMesher.TURN_CODE + 0.001))
	for z in P:
		for x in P:
			pad[x + z * P + 5 * P2] = VoxelDefs.GRASS
	for i in range(3, 14):
		pad[i + i * P + 5 * P2] = te
	t.check(mode.call(9, 8) == 2 and mode.call(8, 9) == 2,
		"the grass either side of a south-east joint carries the band across its corner (%d, %d)" % [mode.call(9, 8), mode.call(8, 9)])
	t.check(mode.call(10, 8) == 0 and mode.call(11, 8) == 0, "grass a block further off carries nothing (%d)" % mode.call(10, 8))
	for z in P:
		for x in P:
			pad[x + z * P + 5 * P2] = VoxelDefs.GRASS
	for i in range(3, 14):
		pad[i + (16 - i) * P + 5 * P2] = te
	t.check(mode.call(9, 8) == 3 and mode.call(8, 7) == 3,
		"and either side of a north-east joint, mirrored (%d, %d)" % [mode.call(9, 8), mode.call(8, 7)])
	for z in P:
		for x in P:
			pad[x + z * P + 5 * P2] = te if x == 8 else VoxelDefs.GRASS
	t.check(mode.call(9, 8) == 0 and mode.call(7, 8) == 0, "grass beside a straight path has no corner joint")


## A top at a chunk's corner sees its diagonal neighbour (question 2060): the
## snapshot carries the diagonal chunks' columns at its vertical edges, the
## mesher pads them in, and an edit there redraws the chunk across the corner.
static func _chunk_corner(t, te: int) -> void:
	var w: VoxelWorld = t.world
	var gs: Vector3i = t._find_flat_site(360, 360)
	if gs == Vector3i(-1, -1, -1):
		return
	var cc := Vector3i(gs.x >> 4, gs.y >> 4, gs.z >> 4)
	var bx := cc.x * 16 - 1
	var bz := cc.z * 16 - 1
	var by := cc.y * 16 + 3
	w.prefill([Vector2i(cc.x - 1, cc.z - 1), Vector2i(cc.x, cc.z), Vector2i(cc.x - 1, cc.z), Vector2i(cc.x, cc.z - 1)])
	var was := w.get_block(bx, by, bz)
	if was == VoxelDefs.SUBDIV:
		by -= 1
		was = w.get_block(bx, by, bz)
	t.check(was != VoxelDefs.SUBDIV, "found a whole block at a chunk corner")
	w._dirty.erase(cc)
	w.set_block(bx, by, bz, te)
	t.check(w._dirty.has(cc), "an edit at a chunk's corner column redraws the chunk across that corner too")
	var snap := w.snapshot_for_mesh(cc)
	var ne: Array = snap.get("nedge", [])
	t.check(ne.size() == 4 and ne[3] != null and (ne[3][0] as PackedInt32Array)[by & 15] == te,
		"the snapshot carries the diagonal chunk's column at the shared edge")
	var P := ChunkMesher.P
	var pad := PackedInt32Array()
	pad.resize(P * P * P)
	var coff := PackedInt32Array()
	coff.resize(pad.size())
	coff.fill(-1)
	var halfp := PackedByteArray()
	halfp.resize(pad.size())
	var bits := PackedByteArray()
	bits.resize(pad.size())
	ChunkMesher._pad(snap, pad, coff, PackedInt32Array(), halfp, snap["solid"], bits)
	t.check(pad[((by & 15) + 1) * ChunkMesher.P2] == te, "the mesher pads it in at the chunk's corner (was air)")
	w.set_block(bx, by, bz, was)


## Lay a short trail across a flat grass site and mesh its chunk: count top
## faces (normal up) with UV.y >= 1. Puts the ground back after.
static func _mesh_codes(t, te: int) -> int:
	var w: VoxelWorld = t.world
	var gs: Vector3i = t._find_flat_site(360, 360)
	t.check(gs != Vector3i(-1, -1, -1), "found a flat grass site for a meshed trail")
	if gs == Vector3i(-1, -1, -1):
		return 0
	for i in 5:
		w.set_ground(gs.x + i, gs.y, gs.z, te)
	var res := ChunkMesher.build(w.snapshot_for_mesh(Vector3i(gs.x >> 4, gs.y >> 4, gs.z >> 4)))
	var arr: Array = res["opaque"]
	var n := 0
	if arr.size() > Mesh.ARRAY_TEX_UV and arr[Mesh.ARRAY_TEX_UV] != null:
		var uu: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for k in range(0, uu.size(), 4):
			if nn[k].y > 0.5 and uu[k].y >= 1.0:
				n += 1
	for i in 5:
		w.set_ground(gs.x + i, gs.y, gs.z, VoxelDefs.GRASS)
	return n


## Trodden grass springs back to grass once its wear fades below the stage.
static func _spring_back(t, tg: int) -> void:
	var a: GameAuthority = t.authority
	var gs: Vector3i = t._find_flat_site(300, 420)
	if gs == Vector3i(-1, -1, -1):
		return
	var kept: Dictionary = a.trails
	a.trails = Trails.new_state()
	a.trails["seeded"] = true
	Trails.tread(a, gs, Trails.stage_at("trodden"))
	t.check(t.world.get_block(gs.x, gs.y, gs.z) == tg, "a few passes press the grass flat (trodden grass)")
	a.clock.hours += 24.0 * 3.0
	a.trails["fade_h"] = -1.0
	Trails.fade(a)
	t.check(t.world.get_block(gs.x, gs.y, gs.z) == VoxelDefs.GRASS, "left alone, trodden grass springs back to grass")
	t.world.set_block(gs.x, gs.y, gs.z, VoxelDefs.GRASS)
	a.trails = kept
