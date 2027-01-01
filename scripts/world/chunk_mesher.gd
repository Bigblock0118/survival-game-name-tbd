class_name ChunkMesher
extends RefCounted
## Dual-resolution face-culled mesher. Pure function of a snapshot, so it runs
## on worker threads. Full blocks emit 1 m faces; faces next to a subdivided
## neighbour are split into 0.5 m faces; subdivided blocks emit per-cell faces.
## Godot treats clockwise triangles as front faces; the corner order is
## checked by the smoke test.
##
## THREADING RULE (measured in M0.2): on worker threads, calling a method on a
## script object, even one the thread created itself, or reading another
## object's property becomes 8-17x slower once several threads do it at once.
## Static functions, local variables and packed arrays scale normally. So this
## file has no inner classes and no object calls: everything is a static
## function working on packed arrays (packed arrays are passed by reference).
##
## Chunk bytes are palette indices; _pad translates them into block states
## (16-bit) through each chunk's palette, so the rest works on state ids and
## the block tables (solid, colours, side_as) that come with the snapshot.

const P := 18
const P2 := 324
const OFF := [1, -1, 324, -324, 18, -18]
const DX := [1, -1, 0, 0, 0, 0]
const DY := [0, 0, 1, -1, 0, 0]
const DZ := [0, 0, 0, 0, 1, -1]
const NORMALS := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const SHADE := [0.86, 0.86, 1.0, 0.68, 0.92, 0.92]
const CORNERS := [
	Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(1, 1, 0),
	Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1),
	Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1),
	Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0),
	Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1),
	Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0),
]
const WATER_DROP := 0.12
const CURTAIN_MAX := 3     # cells (0.5 m) water may pour down a ledge beside its face
const CURTAIN_OFF := 0.01  # metres a pouring face stands off the ledge it covers
const WATER_OWN := 8.0         # a water top's vertex colour red is its own column's depth over this (the water shader's own_m)
const WATER_DEEP := 6         # depth (blocks) past which water counts as deep
const CS := 0.5   # cell size
## Neighbours of a block's top for path edges, in the bit order the block
## shader reads (`_edge_code`): +x, -x, +z, -z, then the corners +x+z, -x+z,
## +x-z, -x-z.
const EDGE_NB := [1, -1, 18, -18, 19, 17, -17, -19]
const AIR := 0
## Corner shading (voxel ambient occlusion; Block, 2026-12-28): what a face's
## corner is multiplied by with 3, 2, 1 or 0 of the three cells that crowd it
## in front of the face solid (two solid sides shut the corner whatever lies
## between them), as drawn (sRGB, like SHADE).
const CORNER_SHADE: Array[float] = [0.42, 0.60, 0.80, 1.0]
const CORNER_OPEN := 0xFF   # all four corners at level 3, two bits each
## Per face direction, the pad steps along the face so that its four corners
## (CORNERS) come in the order (0, 0), (1, 0), (1, 1), (0, 1) of (u, v).
const FACE_U := [18, 324, 1, 18, 324, 1]
const FACE_V := [324, 18, 18, 1, 1, 324]
## The same two steps from cell to cell inside a block, and the first of the
## four cells of the block in front that touch the face.
const CELL_U := [2, 4, 1, 2, 4, 1]
const CELL_V := [4, 2, 2, 1, 1, 4]
const CELL_NEAR := [0, 1, 0, 4, 0, 2]
## The chunks round a chunk that touch it only along a level edge or at a
## corner (above and below its sides): the snapshot carries their blocks for
## the corner shading ("nround", `VoxelWorld._round_blocks`).
const ROUND := [
	Vector3i(1, 1, 0), Vector3i(-1, 1, 0), Vector3i(0, 1, 1), Vector3i(0, 1, -1),
	Vector3i(1, -1, 0), Vector3i(-1, -1, 0), Vector3i(0, -1, 1), Vector3i(0, -1, -1),
	Vector3i(1, 1, 1), Vector3i(-1, 1, 1), Vector3i(1, 1, -1), Vector3i(-1, 1, -1),
	Vector3i(1, -1, 1), Vector3i(-1, -1, 1), Vector3i(1, -1, -1), Vector3i(-1, -1, -1),
]
const ROUND_EDGES := 8   # the first ones touch along an edge (16 blocks), the rest at a corner (1)
const BEDROCK := 1
const GRASS := 6      # VoxelDefs.GRASS and CUT_SOD (literals: this runs on worker threads)
const CUT_SOD := 18
const STRIP := 0.25   # metres deep the earth strip under a roof on the ground is (_ground_strip)
const WATER := 10
const SUBDIV := 255
const STEP_REACH := 1   # BlockRegistry.STEP_REACH (a literal: this runs on worker threads)
const STEP_LIE := 2     # BlockRegistry.STEP_LIE
const STEP_SILL := 3    # BlockRegistry.STEP_SILL


static func _tint(x: int, y: int, z: int, salt: int) -> float:
	var h: int = (x * 73856093 ^ y * 19349663 ^ z * 83492791 ^ salt * 2654435761) & 0xFFFF
	return 0.93 + float(h) / 65535.0 * 0.12


## A block's hash, for picking its look variant (`_layer`). The three odd
## primes alone left the low bit as the parity of x + y + z, so a material
## with two variants (sand, grass, dirt, granite) alternated them block by
## block in a checkerboard (Kyle, 2026-12-25: the sea bed); the high bits are
## folded down and mixed so neighbours pick their variants at random.
static func _hash(x: int, y: int, z: int) -> int:
	var h: int = ((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) & 0xFFFFFFFF
	h = ((h ^ (h >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	h = ((h ^ (h >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0x7FFFFFFF


## Texture face slot for direction d: 0 top, 1 side, 2 bottom.
static func _face(d: int) -> int:
	return 0 if d == 2 else (2 if d == 3 else 1)


## Vertex colour: face shade only on a textured face (the texture and its
## look variants carry the colour, so neighbouring blocks of one material
## match; a per-block brightness tint there showed as a patchwork of light
## and dark squares on open ground: Kyle, 2026-12-21; only a wooden block's
## state carries a tint, its wood's colour); the material's flat
## colour with shade and the per-block tint on an untextured one.
static func _col(colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array,
		m: int, d: int, tint: float) -> Color:
	if tex[m * BlockTextures.STRIDE + _face(d) * 2 + 1] > 0:
		var s: float = shade[d]
		var wt: int = tex[m * BlockTextures.STRIDE + BlockTextures.TINT_AT + _face(d)]
		if wt != 0:   # a wooden block takes its wood's colour (BlockTextures._wood_looks)
			return Color(s * float((wt >> 16) & 255) / 255.0, s * float((wt >> 8) & 255) / 255.0, s * float(wt & 255) / 255.0, 1.0)
		return Color(s, s, s, 1.0)
	var k: float = shade[d] * tint
	var c: Color = colors[m if d == 2 else side_as[m]]
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


## Texture-array layer for face d of material m; h picks the variant (per
## block). The part after the point is the face's look for the block shader,
## in 32nds (BlockTextures.LOOK_*): 1 natural ground, 2 stone, and 4 times one
## of eight turns for a picture that may lie any way round.
static func _layer(tex: PackedInt32Array, m: int, d: int, h: int) -> float:
	var i: int = m * BlockTextures.STRIDE + _face(d) * 2
	var n: int = tex[i + 1]
	if n <= 0:
		return 0.0
	var look: int = tex[m * BlockTextures.STRIDE + BlockTextures.LOOK_AT + _face(d)]
	return float(tex[i] + h % n) + float((look & 3) + (((h >> 8) & 7) * 4 if look & BlockTextures.LOOK_TURN else 0)) / 32.0


## Path edges (trails; Block, 2026-12-20): the wear (`worn` in blocks.json:
## 1 grass, 2 trodden grass, 3 trail earth, 4 packed earth) of the top of
## ground block p (material m) and of its 8 neighbours' tops at the same
## height or half a block up or down (a path frays across a half-metre step;
## Block, question 1221), packed for the block shader into UV.y (free on top
## faces) as base-5 digits: 1 + own + 5 * (+x, -x, +z, -z, +x+z, -x+z, +x-z,
## -x-z), a digit 0 where a neighbour isn't ground with a wear. 0 when every
## neighbour with a wear has this top's own (nothing to blend), so plain
## ground draws as before.
## The shader picks, at each point, the wear nearest to it with a ragged
## noise, so a path frays into the grass, and its stages into each other,
## instead of stopping at a block's side. `half`: p is a half-height block,
## whose neighbours at its height are half blocks too.
## A trodden or worn top on a path that runs along z (more of its +z and -z
## neighbours are worn than its +x and -x ones; Block, question 1223) also
## carries TURN_CODE, so the shader turns its texture a quarter so the prints
## and blades lie along the path; a bend or a junction (an equal count) keeps
## the texture as drawn, and the textures meet in a seam there.
## A path that runs along a diagonal (more of the two corners on one diagonal
## worn than of any side pair; Block, question 1404) carries 2 * TURN_CODE
## (south-east, +x+z) or 3 * TURN_CODE (north-east, +x-z) instead: the shader
## reads the diagonal layers (`worn_diag_shift`), mirrored for north-east.
const TURN_CODE := 3906250.0   # 2 * 5^9: above every base-5 code of nine digits (the shader's TURN_CODE)
const TURN_MIN_WEAR := 2
const POW5 := [1, 5, 25, 125, 625, 3125, 15625, 78125, 390625, 1953125]
## The four chunks beside a chunk's vertical edges (x, z): the snapshot carries
## the one column of each that touches it (`VoxelWorld.snapshot_for_mesh`,
## "nedge"), so a top at a chunk's corner sees its diagonal neighbour.
const DIAG_XZ := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


static func _edge_code(pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, halfp: PackedByteArray,
		op: PackedByteArray, worn: PackedByteArray, p: int, m: int, half: bool) -> float:
	if m >= worn.size() or worn[m] == 0:
		return 0.0
	var wm: int = worn[m]
	var code := wm
	var mul := 5
	var differs := false
	var along_x := 0
	var along_z := 0
	var diag_se := 0
	var diag_ne := 0
	for i in 8:
		var q: int = p + EDGE_NB[i]
		var n: int = _near_top(pad, coff, cells, halfp, op, worn, q, half)
		if n < 0:
			mul *= 5
			continue
		var wn: int = mini(worn[n], 4) if n < worn.size() else 0
		code += wn * mul
		mul *= 5
		differs = differs or (wn != 0 and wn != wm)
		if wn >= TURN_MIN_WEAR:
			if i < 2:
				along_x += 1
			elif i < 4:
				along_z += 1
			elif i == 4 or i == 7:
				diag_se += 1
			else:
				diag_ne += 1
	var mode := 0.0   # 0 plain, 1 turned a quarter (along z), 2 south-east diagonal, 3 north-east diagonal
	if wm >= TURN_MIN_WEAR:
		var axis := maxi(along_x, along_z)
		if diag_se > axis and diag_se > diag_ne:
			mode = 2.0
		elif diag_ne > axis and diag_ne > diag_se:
			mode = 3.0
		elif along_z > along_x:
			mode = 1.0
	if mode == 0.0 and differs:
		mode = _band_mode(code, wm)
	if not differs and mode == 0.0:
		return 0.0
	return 1.0 + float(code) + TURN_CODE * mode


## The diagonal a path's band runs along across this top's corner, or 0: when
## its two sides at a corner are worn alike and more than it, and the top
## across the corner is its own ground, the shader lays the path on across
## that corner (Block, question 2060), and the band reads the diagonal drawing
## that runs along it (2 south-east, 3 north-east; grass keeps its own texture
## as drawn). `code` holds the own wear and the eight neighbours' as base-5
## digits (`_edge_code`).
static func _band_mode(code: int, wm: int) -> float:
	for ci in 4:
		var s1 := 0 if ci == 0 or ci == 2 else 1
		var s2 := 2 if ci < 2 else 3
		var k := _digit(code, s1)
		if k > wm and k >= TURN_MIN_WEAR and _digit(code, s2) == k and _digit(code, 4 + ci) == wm:
			return 3.0 if ci == 0 or ci == 3 else 2.0
	return 0.0


## Neighbour i's wear in an edge code (0 where it isn't ground with a wear).
static func _digit(code: int, i: int) -> int:
	return (code / POW5[i + 1]) % 5


## The ground material whose top is beside a top at column q's height, or -1:
## the block at q (a half block beside a half block, a whole block beside a
## whole one), or one half a block up or down, so a path frays across a
## half-metre step as it does on the level (Block, question 1221, 2026-12-21):
## beside a whole block's top (`half` false) a half block at q (0.5 m lower)
## or one standing on the block at q (0.5 m higher); beside a half block's top
## a whole block at q (0.5 m higher) or one under the air at q (0.5 m lower).
static func _near_top(pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, halfp: PackedByteArray,
		op: PackedByteArray, worn: PackedByteArray, q: int, half: bool) -> int:
	var above: int = q + P2
	if half:
		if halfp[q] == 1:
			return cells[coff[q]]
		var n: int = pad[q]
		if n == AIR:
			# A whole block's top 0.5 m under this half block's top.
			var lo: int = pad[q - P2]
			if lo == SUBDIV or lo == AIR or lo >= worn.size():
				return -1
			return lo
		if n == SUBDIV or n >= worn.size() or pad[above] == SUBDIV or op[pad[above]] != 0:
			return -1
		return n   # a whole block's top 0.5 m over this half block's top
	if halfp[above] == 1:
		return cells[coff[above]]   # a half block standing on the block at q: its top is 0.5 m higher
	if halfp[q] == 1:
		return cells[coff[q]]   # its top is 0.5 m lower
	var m: int = pad[q]
	if m == SUBDIV or m >= worn.size() or pad[above] == SUBDIV or op[pad[above]] != 0:
		return -1
	return m


## The block shader's `worn_diag_shift`: how many layers on from each wear's
## top texture its diagonal drawing is (x is 0: grass has none), read from the
## `pathdiag` entity textures (trodden_grass, trail_earth, packed_earth) in
## `layers` (one wear each for y, z, w), 0 where there is none.
static func worn_diag_shift(wl: Vector4, diag_layers: Array) -> Vector4:
	var out := Vector4.ZERO
	for k in 3:
		var l: int = diag_layers[k]
		if l > 0 and wl[k + 1] > 0.0:
			out[k + 1] = float(l) - wl[k + 1]
	return out



## The block shader's `worn_layers`: the top texture layer of each wear
## (x grass, y trodden grass, z trail earth, w packed earth), the first
## state with that wear in `worn` giving it.
static func worn_layers(tex: PackedInt32Array, worn: PackedByteArray) -> Vector4:
	var out := Vector4.ZERO
	var found := [false, false, false, false]
	for s in mini(worn.size(), tex.size() / BlockTextures.STRIDE):
		var l: int = worn[s]
		if l < 1 or l > 4 or found[l - 1] or tex[s * BlockTextures.STRIDE + 1] <= 0:
			continue
		found[l - 1] = true
		out[l - 1] = float(tex[s * BlockTextures.STRIDE])
	return out


## Append one quad to the given vertex, normal, colour and index arrays.
## uu carries the texture layer in UV.x; the shader derives texture
## coordinates from the world position, so 0.5 m cells line up with blocks.
## Water depth and bank share at a top corner (padded x, z of the corner's
## +x/+z column, padded y of the water surface block): the four columns
## that meet there, each counted as water down from y (at most WATER_DEEP
## blocks), or as bank. A subdivided column (a half block on a river bed, a
## dug block water has flowed into) counts half a block of water where its
## upper cell at the corner is water, and so does one under whole water
## blocks (a sea bed 1.5 m down is a water block over a half block).
static func _water_corner(pad: PackedInt32Array, cx: int, y: int, cz: int,
		coff := PackedInt32Array(), cells := PackedInt32Array()) -> Vector2:
	var depth := 0.0
	var bank := 0.0
	for o in 4:
		var x := cx - 1 + (o & 1)
		var z := cz - 1 + (o >> 1)
		if x < 0 or z < 0 or x >= P or z >= P:
			continue
		var p := x + z * P + y * P2
		var n := 0.0
		var yy := y
		if pad[p] == SUBDIV and not coff.is_empty() and coff[p] >= 0:
			# The cell of this column that touches the corner, upper layer.
			if cells[coff[p] + (1 - (o & 1)) + (1 - (o >> 1)) * 2 + 4] != WATER:
				bank += 0.25
				continue
			n = 0.5
			yy -= 1
		elif pad[p] != WATER:
			bank += 0.25
			continue
		while yy >= 0 and pad[x + z * P + yy * P2] == WATER and n < WATER_DEEP:
			n += 1.0
			yy -= 1
		if yy < 0:
			n = WATER_DEEP   # deeper than this chunk shows
		elif pad[p] == WATER:
			n += _half_under(pad, coff, cells, x + z * P + yy * P2, 1 - (o & 1), 1 - (o >> 1))
		depth += minf(n, WATER_DEEP) * 0.25
	return Vector2(depth, bank)


## Water in the upper half of padded block q, the bed under water blocks, at
## its cell column (cx, cz): 0.5 in a wet half block, else 0.
static func _half_under(pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, q: int, cx: int, cz: int) -> float:
	if pad[q] != SUBDIV or coff.is_empty() or coff[q] < 0:
		return 0.0
	return 0.5 if cells[coff[q] + cx + cz * 2 + 4] == WATER else 0.0


## Mark a water top's four vertices (from `base`) with the water that stands
## in its own column, in the colour's red (depth / WATER_OWN): the corner
## depths (_water_corner) are means with the columns beside it, which can't
## say whether the tide has left this one dry. `n` is the water counted so
## far, `q` the padded block under it, (cx, cz) its cell column.
static func _mark_own(wc: PackedColorArray, base: int, pad: PackedInt32Array, coff: PackedInt32Array,
		cells: PackedInt32Array, n: float, q: int, cx: int, cz: int) -> void:
	while q >= 0 and pad[q] == WATER and n < WATER_DEEP:
		n += 1.0
		q -= P2
	n = float(WATER_DEEP) if q < 0 else n + _half_under(pad, coff, cells, q, cx, cz)
	for k in range(base, base + 4):
		wc[k].r = minf(n / WATER_OWN, 1.0)


## Mark the water a storm surge laid over the sea's top level (StormSurge)
## in the colour's green, so the shader draws it at the surge's smooth height
## instead of its cells' top. `beds` is the bed's top block of each padded
## column a surge can flood, -1 for others (StormSurge.mesh_input; empty away
## from the coast). Its tops' depths are counted again: a column beside it
## the surge's cells don't reach is still the same sea, not a bank to foam
## against.
static func _mark_surge(wv: PackedVector3Array, wn: PackedVector3Array, wc: PackedColorArray, wu: PackedVector2Array,
		beds: PackedInt32Array, wy0: int, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array) -> void:
	if beds.is_empty():
		return
	for q in range(0, wv.size(), 4):
		var mid: Vector3 = (wv[q] + wv[q + 1] + wv[q + 2] + wv[q + 3]) * 0.25 - wn[q] * 0.25
		var over := wy0 + floori(mid.y) - Basins.SEA_LEVEL
		var bed := beds[floori(mid.x) + 1 + (floori(mid.z) + 1) * P]
		if over <= 0 or bed < 0:
			continue
		for k in range(q, q + 4):
			wc[k].g = 1.0
		if wn[q].y < 0.5:
			continue
		var y := floori(mid.y) + 1
		for k in range(q, q + 4):
			wu[k] = _surge_corner(pad, roundi(wv[k].x) + 1, y, roundi(wv[k].z) + 1, coff, cells, beds, over)
			if wc[k].r * WATER_OWN >= WATER_DEEP - 0.01:   # (as deep as the chunk shows, or deeper: ask the bed)
				wc[k].r = clampf(float(Basins.SEA_LEVEL + over - bed) / WATER_OWN, 0.0, 1.0)


## Mark a tide pool's water in the colour's blue, so the shader keeps it at its
## own level whatever the tide. `pools` has 1 for each pool column of the
## chunk (TidePools.mesh_input; empty with none). The flow map can't be
## trusted with it: it is read smoothed, so a cliff beside a pool drew the
## pool down, and after a fast trip the pools past its edge were taken for the
## sea and stood empty at low tide (Kyle, 2026-12-28).
static func _mark_pools(wv: PackedVector3Array, wn: PackedVector3Array, wc: PackedColorArray, pools: PackedByteArray, wy0: int) -> void:
	if pools.is_empty():
		return
	for q in range(0, wv.size(), 4):
		var mid: Vector3 = (wv[q] + wv[q + 1] + wv[q + 2] + wv[q + 3]) * 0.25 - wn[q] * 0.25
		if wy0 + floori(mid.y) > Basins.SEA_LEVEL or pools[clampi(floori(mid.x), 0, 15) + clampi(floori(mid.z), 0, 15) * 16] == 0:
			continue
		for k in range(q, q + 4):
			wc[k].b = 1.0


## _water_corner for a surge's water `over` blocks over the sea's top one: a
## column with air there and the sea under it counts as the sea, up to the
## same level.
static func _surge_corner(pad: PackedInt32Array, cx: int, y: int, cz: int, coff: PackedInt32Array, cells: PackedInt32Array,
		beds: PackedInt32Array, over: int) -> Vector2:
	var depth := 0.0
	var bank := 0.0
	for o in 4:
		var x := cx - 1 + (o & 1)
		var z := cz - 1 + (o >> 1)
		var c := x + z * P
		var n := 0.0
		var wet := false
		var yy := y
		while yy >= 0 and (pad[c + yy * P2] == WATER or pad[c + yy * P2] == AIR):
			wet = wet or pad[c + yy * P2] == WATER
			n += 1.0
			yy -= 1
		if yy < 0:
			# Deeper than this chunk shows: from the generated bed.
			n = float(Basins.SEA_LEVEL + over - beds[c]) if beds[c] >= 0 else float(WATER_DEEP)
			wet = wet or (beds[c] >= 0 and beds[c] < Basins.SEA_LEVEL)
		else:
			var half := _half_under(pad, coff, cells, c + yy * P2, 1 - (o & 1), 1 - (o >> 1))
			wet = wet or half > 0.0
			n += half
		if wet:
			depth += clampf(n, 0.0, float(WATER_DEEP + over)) * 0.25
		else:
			bank += 0.25
	return Vector2(depth, bank)


## Material at cell (cx, cy, cz) counted from block p's own cells (each -1 to
## 2, so a neighbouring block's touching cell): a whole block gives itself.
static func _cell_at(pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, p: int,
		cx: int, cy: int, cz: int) -> int:
	var q := p + (cx >> 1) + (cz >> 1) * P + (cy >> 1) * P2
	if q < 0 or q >= pad.size():
		return AIR
	var m: int = pad[q]
	if m != SUBDIV:
		return m
	return cells[coff[q] + (cx & 1) + (cz & 1) * 2 + (cy & 1) * 4]


## True when the water surface just below block q's floor is lowered (water
## with air over it, block or upper cells): a water face beside q reaches
## WATER_DROP further down so no seam shows at a step or a fall's foot.
static func _drop_below(pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, q: int) -> bool:
	var b := q - P2
	if b < 0:
		return false
	if pad[b] == WATER:
		return true
	if pad[b] == SUBDIV:
		for ci in range(4, 8):
			if cells[coff[b] + ci] == WATER:
				return true
	return false


## How many 0.5 m cells water pours down past the side face d of water cell
## (cx, cy, cz) of block p (cells counted from p's own, so a full water
## block's face uses cy 0): the cells below the face that are air on the
## open side, over a ledge of ground on the water's side, ending on water.
## 0 when the face ends on water straight away, or the drop ends on dry
## ground, or the water's own side holds water lower down (it draws its own
## face). The water then hangs down over the ledge to the lower surface
## instead of stopping short with the bed showing under it (Kyle,
## 2026-12-23).
static func _curtain_cells(pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, p: int,
		cx: int, cy: int, cz: int, d: int) -> int:
	var nx: int = cx + DX[d]
	var nz: int = cz + DZ[d]
	for k in range(1, CURTAIN_MAX + 2):
		var ncell := _cell_at(pad, coff, cells, p, nx, cy - k, nz)
		if ncell == WATER:
			return k - 1
		if ncell != AIR:
			return 0
		var own := _cell_at(pad, coff, cells, p, cx, cy - k, cz)
		if own == AIR or own == WATER:
			return 0
	return 0


## Water pouring over a ledge: n quads of 0.5 m on side d, below water cell
## (cx, cy, cz) of block p (at bpos), a little off the ledge's own face, the
## last reaching WATER_DROP further down to the lowered surface below.
static func _curtain(wv: PackedVector3Array, wn: PackedVector3Array, wc: PackedColorArray, wu: PackedVector2Array,
		wi: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, bpos: Vector3,
		cx: int, cy: int, cz: int, d: int, n: int, water_col: Color) -> void:
	var push: Vector3 = (normals[d] as Vector3) * CURTAIN_OFF
	for k in range(1, n + 1):
		var base := wv.size()
		var origin := bpos + Vector3(cx, cy - k, cz) * CS + push
		_quad(wv, wn, wc, wu, wi, corners, normals, origin, CS, d, water_col, 0.0)
		if k == n:
			for v in range(base, base + 4):
				if wv[v].y < origin.y + 0.25:
					wv[v] = wv[v] - Vector3(0, WATER_DROP, 0)


## Water faces of the water cells in subdivided block p (a half block with
## water over it on a bed, or a dug block water has flowed into): each open
## face against air, the top lowered like a water block's, sides reaching
## down over a lowered surface below.
static func _water_cells(wv: PackedVector3Array, wn: PackedVector3Array, wc: PackedColorArray, wu: PackedVector2Array,
		wi: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, pad: PackedInt32Array,
		coff: PackedInt32Array, cells: PackedInt32Array, tdx: PackedInt32Array, tdy: PackedInt32Array,
		tdz: PackedInt32Array, p: int, bpos: Vector3, x: int, y: int, z: int, water_col: Color) -> void:
	var co: int = coff[p]
	for ci in 8:
		if cells[co + ci] != WATER:
			continue
		var cx := ci & 1
		var cz := (ci >> 1) & 1
		var cy := ci >> 2
		var origin := bpos + Vector3(cx, cy, cz) * CS
		var top_open := _cell_at(pad, coff, cells, p, cx, cy + 1, cz) == AIR
		for d in 6:
			if d == 3:
				continue
			var nx: int = cx + tdx[d]
			var ny: int = cy + tdy[d]
			var nz: int = cz + tdz[d]
			if _cell_at(pad, coff, cells, p, nx, ny, nz) != AIR:
				continue
			var base := wv.size()
			_quad(wv, wn, wc, wu, wi, corners, normals, origin, CS, d, water_col, 0.0)
			if d == 2:
				for k in range(base, base + 4):
					wu[k] = _water_corner(pad, x + int(round(wv[k].x - bpos.x)), y, z + int(round(wv[k].z - bpos.z)), coff, cells)
				var solid: bool = cy == 0 or cells[co + cx + cz * 2] != WATER
				if solid:
					for k in range(base, base + 4):
						wc[k].r = 0.5 / WATER_OWN
				else:
					_mark_own(wc, base, pad, coff, cells, 1.0, p - P2, cx, cz)
			var low := d != 2 and _cell_at(pad, coff, cells, p, nx, ny - 1, nz) == WATER
			for k in range(base, base + 4):
				if wv[k].y > origin.y + 0.25:
					if top_open:
						wv[k] = wv[k] - Vector3(0, WATER_DROP, 0)
				elif low:
					wv[k] = wv[k] - Vector3(0, WATER_DROP, 0)
			if d != 2:
				var fall := _curtain_cells(pad, coff, cells, p, cx, cy, cz, d)
				if fall > 0:
					_curtain(wv, wn, wc, wu, wi, corners, normals, bpos, cx, cy, cz, d, fall, water_col)


## One square face. `code`: its corner shading (_corner_code). A shaded one is
## split along its brighter diagonal, so a dark corner fades the same way
## whichever way the square lies.
static func _quad(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array, ii: PackedInt32Array,
		corners: PackedVector3Array, normals: PackedVector3Array, origin: Vector3, s: float, d: int, col: Color, layer: float,
		voff := 0.0, code := CORNER_OPEN) -> void:
	var base := vv.size()
	var nrm: Vector3 = normals[d]
	var k0 := d * 4
	vv.append(origin + corners[k0] * s)
	vv.append(origin + corners[k0 + 1] * s)
	vv.append(origin + corners[k0 + 2] * s)
	vv.append(origin + corners[k0 + 3] * s)
	nn.append(nrm)
	nn.append(nrm)
	nn.append(nrm)
	nn.append(nrm)
	var uv := Vector2(layer, voff)
	uu.append(uv)
	uu.append(uv)
	uu.append(uv)
	uu.append(uv)
	if code == CORNER_OPEN:
		cc.append(col)
		cc.append(col)
		cc.append(col)
		cc.append(col)
	else:
		var a := col.a
		cc.append(Color(col * CORNER_SHADE[code & 3], a))
		cc.append(Color(col * CORNER_SHADE[(code >> 2) & 3], a))
		cc.append(Color(col * CORNER_SHADE[(code >> 4) & 3], a))
		cc.append(Color(col * CORNER_SHADE[code >> 6], a))
		if (code & 3) + ((code >> 4) & 3) < ((code >> 2) & 3) + (code >> 6):
			ii.append(base + 1)
			ii.append(base + 2)
			ii.append(base + 3)
			ii.append(base + 1)
			ii.append(base + 3)
			ii.append(base)
			return
	ii.append(base)
	ii.append(base + 1)
	ii.append(base + 2)
	ii.append(base)
	ii.append(base + 2)
	ii.append(base + 3)


## Corner shading ---------------------------------------------------------------
## A corner is darker the more of the three cells round it, in the layer in
## front of its face, are solid ground: crevices, the foot of a step, under an
## overhang and the corners of a room. It goes into the vertex colour's red,
## green and blue (the alpha is the daylight underground), so it costs the
## graphics card nothing. Solid means a full or half block (`occ`: 0 open, 1
## solid, 2 a subdivided block) or a cell of a subdivided one (`bits`: a bit a
## cell, 0 for every other block); shapes, pieces and trees aren't in it.
## Corner levels are packed two bits a corner in the order of CORNERS, 3 open
## to 0 shut.

## The corner levels of a whole block's face whose eight neighbours in front
## (`l`eft, `r`ight, `d`own, `u`p and the four corners between) are whole
## blocks or open: every solid one takes a level off the corners it touches,
## and two sides that meet shut theirs.
static func _corner_code(l: int, r: int, d: int, u: int, ld: int, rd: int, ru: int, lu: int) -> int:
	return CORNER_OPEN - l * 65 - r * 20 - d * 5 - u * 80 - (ld | l & d) - (rd | r & d) * 4 - (ru | r & u) * 16 - (lu | l & u) * 64


## The same where some of the eight are half blocks or dug: only the cells
## that touch the corner count. `q` is the block in front, `near` the first of
## its cells that touch the face, `su` and `sv` the steps between its cells.
static func _corner_blocks(pad: PackedInt32Array, occ: PackedByteArray, bits: PackedByteArray,
		q: int, fu: int, fv: int, near: int, su: int, sv: int) -> int:
	var a: int = q - fu
	var b: int = q + fu
	var ml: int = (bits[a] if occ[pad[a]] == 2 else occ[pad[a]] * 255) >> near
	var mr: int = (bits[b] if occ[pad[b]] == 2 else occ[pad[b]] * 255) >> near
	a = q - fv
	b = q + fv
	var md: int = (bits[a] if occ[pad[a]] == 2 else occ[pad[a]] * 255) >> near
	var mu: int = (bits[b] if occ[pad[b]] == 2 else occ[pad[b]] * 255) >> near
	a -= fu
	b += fu
	var mld: int = (bits[a] if occ[pad[a]] == 2 else occ[pad[a]] * 255) >> near
	var mru: int = (bits[b] if occ[pad[b]] == 2 else occ[pad[b]] * 255) >> near
	a = q + fu - fv
	b = q - fu + fv
	var mrd: int = (bits[a] if occ[pad[a]] == 2 else occ[pad[a]] * 255) >> near
	var mlu: int = (bits[b] if occ[pad[b]] == 2 else occ[pad[b]] * 255) >> near
	var suv := su + sv
	var l0: int = (ml >> su) & 1
	var l1: int = (ml >> suv) & 1
	var r0: int = mr & 1
	var r1: int = (mr >> sv) & 1
	var d0: int = (md >> sv) & 1
	var d1: int = (md >> suv) & 1
	var u0: int = mu & 1
	var u1: int = (mu >> su) & 1
	return CORNER_OPEN - l0 - d0 - ((mld >> suv) & 1 | l0 & d0) - (r0 + d1 + ((mrd >> sv) & 1 | r0 & d1)) * 4 \
		- (r1 + u1 + (mru & 1 | r1 & u1)) * 16 - (l1 + u0 + ((mlu >> su) & 1 | l1 & u0)) * 64


## The corner levels of a half-metre face: `q` the block its front cell is in,
## (u, v) that cell's place in it along the face, 0 or 1.
static func _corner_cell(pad: PackedInt32Array, occ: PackedByteArray, bits: PackedByteArray,
		q: int, fu: int, fv: int, near: int, su: int, sv: int, u: int, v: int) -> int:
	var qu: int = q + (fu if u == 1 else -fu)
	var qv: int = q + (fv if v == 1 else -fv)
	var qd: int = qu + qv - q
	var m0: int = bits[q] if occ[pad[q]] == 2 else occ[pad[q]] * 255
	var mu: int = bits[qu] if occ[pad[qu]] == 2 else occ[pad[qu]] * 255
	var mv: int = bits[qv] if occ[pad[qv]] == 2 else occ[pad[qv]] * 255
	var md: int = bits[qd] if occ[pad[qd]] == 2 else occ[pad[qd]] * 255
	if m0 | mu | mv | md == 0:
		return CORNER_OPEN
	# The cell beside it along u, along v and across the corner: each once in
	# its own block and once in the next one.
	var au := near + (1 - u) * su + v * sv
	var av := near + u * su + (1 - v) * sv
	var ad := near + (1 - u) * su + (1 - v) * sv
	var ui: int = (m0 >> au) & 1
	var uo: int = (mu >> au) & 1
	var vi: int = (m0 >> av) & 1
	var vo: int = (mv >> av) & 1
	var ii: int = (m0 >> ad) & 1
	var oi: int = (mu >> ad) & 1
	var io: int = (mv >> ad) & 1
	var oo: int = (md >> ad) & 1
	if u == 0:
		if v == 0:
			return _corner_code(uo, ui, vo, vi, oo, io, ii, oi)
		return _corner_code(uo, ui, vi, vo, oi, ii, io, oo)
	if v == 0:
		return _corner_code(ui, uo, vo, vi, io, oo, oi, ii)
	return _corner_code(ui, uo, vi, vo, ii, oi, oo, io)


## Faces of a shape block's boxes. A face on the block's boundary is hidden
## by an opaque neighbour; every other face is drawn. Textures come from the
## world position (as for cells), so a post shows a slice of its texture.
static func _shape_faces(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, pad: PackedInt32Array,
		op: PackedByteArray, off: PackedInt32Array, p: int, m: int, bpos: Vector3, boxes: PackedFloat32Array, first: int,
		count: int, colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array,
		tint: float, h: int, step := 0) -> void:
	for k in count:
		var i := (first + k) * 6
		var lo := Vector3(boxes[i], boxes[i + 1], boxes[i + 2])
		var hi := Vector3(boxes[i + 3], boxes[i + 4], boxes[i + 5])
		var down := false
		if step == STEP_LIE:
			lo.y -= 0.5   # lying on the half-height step under it (HalfSteps)
			hi.y -= 0.5
			down = true
		elif step == STEP_REACH and lo.y <= 0.0:
			lo.y -= 0.5   # its foot reaches down to the step
			down = true
		var size := hi - lo
		for d in 6:
			var edge: bool
			match d:
				0: edge = hi.x >= 1.0
				1: edge = lo.x <= 0.0
				2: edge = hi.y >= 1.0
				3: edge = lo.y <= 0.0
				4: edge = hi.z >= 1.0
				_: edge = lo.z <= 0.0
			if d == 3 and down:
				continue   # resting on the step's ground, which hides it
			if edge and op[pad[p + off[d]]] == 1:
				continue
			var base := vv.size()
			var nrm: Vector3 = normals[d]
			var col := _col(colors, side_as, shade, tex, m, d, tint)
			var uv := Vector2(_layer(tex, m, d, h), 0.0)
			for c in 4:
				vv.append(bpos + lo + corners[d * 4 + c] * size)
				nn.append(nrm)
				cc.append(col)
				uu.append(uv)
			ii.append(base)
			ii.append(base + 1)
			ii.append(base + 2)
			ii.append(base)
			ii.append(base + 2)
			ii.append(base + 3)


## Mesh arrays of shape blocks standing in the open, each [corner, state], as a
## chunk would draw them: for a piece that moves (VillageGateViews).
static func shape_arrays(blocks: Array) -> Array:
	var t := BlockRegistry.tables()
	var op: PackedByteArray = t["solid"]
	var tex := BlockTextures.mesh_table()
	if tex.size() < op.size() * BlockTextures.STRIDE:
		tex.resize(op.size() * BlockTextures.STRIDE)
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uu := PackedVector2Array()
	var ii := PackedInt32Array()
	var air := PackedInt32Array([AIR])
	var none := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for b: Array in blocks:
		var m: int = b[1]
		_shape_faces(vv, nn, cc, uu, ii, PackedVector3Array(CORNERS), PackedVector3Array(NORMALS), air, op, none, 0, m, b[0],
			t["boxes"], t["box_first"][m], t["box_count"][m], t["colors"], t["side_as"], PackedFloat32Array(SHADE), tex, 1.0, 0)
	return _arrays(vv, nn, cc, uu, ii)


## Faces of a built piece that fills its block (a plank, log or brick wall),
## shaded at the corners like ground. `reach`: it stands on a half-height step
## and its foot fills the half metre down to it (`_step_mode`).
static func _wall_faces(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, pad: PackedInt32Array,
		coff: PackedInt32Array, cells: PackedInt32Array, op: PackedByteArray, occ: PackedByteArray, bits: PackedByteArray,
		off: PackedInt32Array, p: int, m: int, bpos: Vector3, colors: PackedColorArray, side_as: PackedInt32Array,
		shade: PackedFloat32Array, tex: PackedInt32Array, tint: float, h: int, reach: bool) -> void:
	for d in 6:
		if d == 3 and reach:
			continue   # resting on the step's ground, which hides it
		var q: int = p + off[d]
		var col := _col(colors, side_as, shade, tex, m, d, tint)
		var layer := _layer(tex, m, d, h)
		if op[pad[q]] != 1:
			_quad(vv, nn, cc, uu, ii, corners, normals, bpos, 1.0, d, col, layer, 0.0,
				_corner_blocks(pad, occ, bits, q, FACE_U[d], FACE_V[d], CELL_NEAR[d], CELL_U[d], CELL_V[d]))
		if not reach or d == 2:
			continue
		q -= P2
		if op[pad[q]] == 1:
			continue
		for a in 2:
			# The foot's half-metre cell in this block, its place along the face
			# (u, v), and the cell in front of it.
			var fx := (1 if d == 0 else 0) if d < 2 else a
			var fz := (1 if d == 4 else 0) if d > 3 else a
			if pad[q] == SUBDIV and op[cells[coff[q] + (1 - fx if d < 2 else fx) + (1 - fz if d > 3 else fz) * 2 + 4]] == 1:
				continue
			_quad(vv, nn, cc, uu, ii, corners, normals, bpos + Vector3(fx * CS, -CS, fz * CS), CS, d, col, layer, 0.0,
				_corner_cell(pad, occ, bits, q, FACE_U[d], FACE_V[d], CELL_NEAR[d], CELL_U[d], CELL_V[d],
				a if d == 0 or d == 5 else 1, 1 if d == 0 or d == 5 else a))


## The feet of built walls that reach down to a half-height step fill the upper
## half of the step's block: marked in `bits`, so they shade the corners of the
## ground beside them. A chunk with no such wall in its palettes is passed over.
static func _wall_feet(snap: Dictionary, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array,
		op: PackedByteArray, occ: PackedByteArray, bits: PackedByteArray) -> void:
	var step_t: PackedByteArray = snap.get("step", PackedByteArray())
	var palettes: Array = [snap["palette"]]
	palettes.append_array(snap["npalette"])
	var done := {}
	for pal: PackedInt32Array in palettes:
		for i in range(BlockRegistry.IDENTITY_MAX, pal.size()):
			var m: int = pal[i]
			if m >= step_t.size() or step_t[m] != STEP_REACH or occ[m] != 1 or done.has(m):
				continue
			done[m] = true
			var p := pad.find(m)
			while p >= 0:
				if _step_mode(step_t, pad, coff, cells, op, p, m) == STEP_REACH:
					bits[p - P2] |= 0xF0
				p = pad.find(m, p + 1)


## How the piece m at pad index p stands (BlockRegistry step table): 0 on
## its own block's floor, STEP_REACH / STEP_LIE when the block under it is a
## step (its upper half open over solid ground: a half-height block or one
## dug to half height), so it reaches down to it or lies on it (HalfSteps).
## Worker thread: packed arrays only.
static func _step_mode(step_t: PackedByteArray, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array,
		op: PackedByteArray, p: int, m: int) -> int:
	if m >= step_t.size() or step_t[m] == 0:
		return 0
	var q := p - P2
	if q < 0 or pad[q] != SUBDIV or coff[q] < 0:
		return 0
	var co: int = coff[q]
	for ci in range(4, 8):
		if op[cells[co + ci]] == 1:
			return 0
	for ci in 4:
		if op[cells[co + ci]] == 1:
			return step_t[m]
	return 0


## A straight roof piece standing on a solid wall block draws the wall on up
## to the slab so the roof has no gaps (Block, 2026-12-28: "the roofs shouldn't
## have gaps"): along the eave, the strip between the wall's top and the slab's
## low edge, and at a gable end where the roof stops, the wedge between the
## wall's stepped edge and the slope's underside. Both are drawn with the wall
## block's own side texture, so the wall seems to carry on under the roof. Only
## over a built wall block (`wall`): the ground under a roof that comes down to
## it would seem to stand up with its grass edge again a metre up, so there
## only a low strip of plain earth closes the gap under the eave
## (`_ground_strip`; Kyle, 2026-12-28). The sod on top of a turf wall roots
## into grass while it waits for its roof, so grass over laid sod counts as the
## sod wall it is. A wall made of model panels fills its own gaps
## (`BuildingJoins`), and a roof on posts or rafters stays open. A piece with
## another roof piece beside it (the way the roof runs on, or down the slope)
## has no eave or gable end there. A whole wall block piece (log, plank or
## framed wall; `_wall_full`) is a built wall too.
static func _roof_infill(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, normals: PackedVector3Array, pad: PackedInt32Array, op: PackedByteArray, shp: PackedInt32Array,
		roof_kind: PackedByteArray, wall: PackedByteArray, p: int, bpos: Vector3, slopes: PackedFloat32Array, first: int, count: int,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array, h: int,
		box_first: PackedInt32Array, box_count: PackedInt32Array, boxes: PackedFloat32Array) -> void:
	var mb: int = pad[p - P2]
	if mb == GRASS and p >= 2 * P2 and pad[p - 2 * P2] == CUT_SOD:
		mb = CUT_SOD
	if not _wall_full(mb, op, shp, box_first, box_count, boxes):
		return
	# A whole-wall piece is laid by hand, never natural ground.
	var built := (mb < shp.size() and shp[mb] > 0) or (mb < wall.size() and wall[mb] == 1)
	var best := -1
	var area := 0.0
	for k in count:
		var i := (first + k) * 8
		var a := (slopes[i + 3] - slopes[i]) * (slopes[i + 5] - slopes[i + 2])
		if a > area:
			area = a
			best = i
	if best < 0:
		return
	var lo := Vector3(slopes[best], slopes[best + 1], slopes[best + 2])
	var hi := Vector3(slopes[best + 3], slopes[best + 4], slopes[best + 5])
	var sx := slopes[best + 6]
	var sz := slopes[best + 7]
	if (sx == 0.0) == (sz == 0.0):
		return   # flat or diagonal: no eave or gable end to close
	var along_z := sx == 0.0   # the slab rises along z, so its gable ends are the x faces
	var rise := sz if along_z else sx
	# The low edge is on the far side of the rise (the slab climbs toward the other).
	var low_hi := rise < 0.0   # the low edge is at the high coordinate (+z or +x)
	var step := P if along_z else 1   # pad offset along that axis
	var cross := 1 if along_z else P   # pad offset along the ridge
	# Eave: the strip from the block's floor to the slab's low edge's underside.
	var eave_n := 4 if (along_z and low_hi) else 5 if along_z else 0 if low_hi else 1
	var e_off: int = step if low_hi else -step
	var e_near := true
	for dy in 3:
		var n: int = pad[p + e_off - dy * P2]
		if n > AIR and n != SUBDIV and n < roof_kind.size() and roof_kind[n] == 3:
			e_near = false
		if dy == 0 and _wall_full(n, op, shp, box_first, box_count, boxes):
			e_near = false   # a wall right beside it hides the strip
	if e_near:
		var yl := lo.y + (rise if low_hi else 0.0)
		var cl := (hi.z if along_z else hi.x) if low_hi else (lo.z if along_z else lo.x)
		if not built:
			_ground_strip(vv, nn, cc, uu, ii, normals, pad, op, roof_kind, p, bpos, lo, hi, yl, cl, along_z, low_hi,
				colors, side_as, shade, tex, side_as[mb], h)
			return
		var a0 := lo.x if along_z else lo.z
		var a1 := hi.x if along_z else hi.z
		var v0 := Vector3(a0, 0.0, cl) if along_z else Vector3(cl, 0.0, a0)
		var v1 := Vector3(a1, 0.0, cl) if along_z else Vector3(cl, 0.0, a1)
		var t1 := Vector3(a1, yl, cl) if along_z else Vector3(cl, yl, a1)
		var t0 := Vector3(a0, yl, cl) if along_z else Vector3(cl, yl, a0)
		_infill_quad(vv, nn, cc, uu, ii, normals, bpos, [v0, v1, t1, t0], eave_n,
			colors, side_as, shade, tex, mb, h)
	if not built:
		return
	# Gable ends: the wedge between the wall and the slope's underside.
	for e in 2:
		var end_off: int = cross if e == 0 else -cross
		var n2: int = pad[p + end_off]
		if _wall_full(n2, op, shp, box_first, box_count, boxes) or (n2 > AIR and n2 != SUBDIV and n2 < roof_kind.size() and roof_kind[n2] == 3):
			continue
		if n2 == SUBDIV:
			continue
		var d := (0 if e == 0 else 1) if along_z else (4 if e == 0 else 5)
		var edge := (hi.x if e == 0 else lo.x) if along_z else (hi.z if e == 0 else lo.z)
		var ca := lo.z if along_z else lo.x
		var cb := hi.z if along_z else hi.x
		var ya := lo.y   # underside at the far (high) end of the climb
		var yb := lo.y + rise
		var pts: Array
		if along_z:
			pts = [Vector3(edge, 0.0, ca), Vector3(edge, 0.0, cb), Vector3(edge, yb, cb), Vector3(edge, ya, ca)]
		else:
			pts = [Vector3(ca, 0.0, edge), Vector3(cb, 0.0, edge), Vector3(cb, yb, edge), Vector3(ca, ya, edge)]
		_infill_quad(vv, nn, cc, uu, ii, normals, bpos, pts, d, colors, side_as, shade, tex, mb, h)


## Does block `m` fill its cell as a wall: a full, opaque block, or a whole
## wall block piece (one box as big as the block: log, plank, framed walls)?
static func _wall_full(m: int, op: PackedByteArray, shp: PackedInt32Array, box_first: PackedInt32Array,
		box_count: PackedInt32Array, boxes: PackedFloat32Array) -> bool:
	if m <= AIR or m == SUBDIV or m >= op.size():
		return false
	if shp[m] <= 0:
		return op[m] == 1
	if m >= box_count.size() or box_count[m] != 1:
		return false
	var i := box_first[m] * 6
	return boxes[i] <= 0.0 and boxes[i + 1] <= 0.0 and boxes[i + 2] <= 0.0 \
		and boxes[i + 3] >= 1.0 and boxes[i + 4] >= 1.0 and boxes[i + 5] >= 1.0


## The low strip of plain earth (`mb`, what the ground's sides show) along the
## eave of a roof piece that stands on natural ground, from the ground up to
## the slab's low edge at `yl` (Kyle, 2026-12-28): STRIP deep, so it is there
## from inside too, with its ends drawn where the roof stops.
static func _ground_strip(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, normals: PackedVector3Array, pad: PackedInt32Array, op: PackedByteArray, roof_kind: PackedByteArray,
		p: int, bpos: Vector3, lo: Vector3, hi: Vector3, yl: float, cl: float, along_z: bool, low_hi: bool,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array, mb: int, h: int) -> void:
	if yl <= 0.01 or yl > 0.5:
		return   # the slab is on the ground already, or too far up for a low strip
	var ci := cl - STRIP if low_hi else cl + STRIP
	var a := Vector3(lo.x, 0.0, minf(cl, ci)) if along_z else Vector3(minf(cl, ci), 0.0, lo.z)
	var b := Vector3(hi.x, yl, maxf(cl, ci)) if along_z else Vector3(maxf(cl, ci), yl, hi.z)
	for d in 6:
		if d == 3:
			continue
		if (d < 2) == along_z and d != 2:
			var n: int = pad[p + OFF[d]]   # an end: hidden where the roof or a block goes on beside it
			if n > AIR and n != SUBDIV and ((n < roof_kind.size() and roof_kind[n] == 3) or (n < op.size() and op[n] == 1)):
				continue
		var pts: Array
		if d < 2:
			var x := b.x if d == 0 else a.x
			pts = [Vector3(x, a.y, a.z), Vector3(x, a.y, b.z), Vector3(x, b.y, b.z), Vector3(x, b.y, a.z)]
		elif d == 2:
			pts = [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
		else:
			var z := b.z if d == 4 else a.z
			pts = [Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z)]
		_infill_quad(vv, nn, cc, uu, ii, normals, bpos, pts, d, colors, side_as, shade, tex, mb, h, false)


## One face of a roof infill: four points in the block's own space, drawn with
## block `mb`'s texture for face `d`. Drawn from both sides: a wall's infill
## stands in the roof's cell, so from indoors it is seen from behind. The
## ground strip and a carried-up post are closed, so they ask for the outer
## side only.
static func _infill_quad(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, normals: PackedVector3Array, bpos: Vector3, pts: Array, d: int, colors: PackedColorArray,
		side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array, mb: int, h: int, both_sides := true) -> void:
	var base := vv.size()
	var col := _col(colors, side_as, shade, tex, mb, d, 1.0)
	var uv := Vector2(_layer(tex, mb, d, h), 0.0)
	var wind: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[2] as Vector3) - (pts[0] as Vector3))
	if wind.dot(normals[d]) > 0.0:
		pts = [pts[3], pts[2], pts[1], pts[0]]   # wind it to face out
	for q in 4:
		vv.append(bpos + (pts[q] as Vector3))
		nn.append(normals[d])
		cc.append(col)
		uu.append(uv)
	for k in [0, 1, 2, 0, 2, 3]:
		ii.append(base + k)
	if not both_sides:
		return
	for q in 4:
		vv.append(bpos + (pts[q] as Vector3))
		nn.append(-normals[d])
		cc.append(col)
		uu.append(uv)
	for k in [4, 6, 5, 4, 7, 6]:
		ii.append(base + k)


## A post under a straight roof piece is drawn on up to the slab, so it carries
## the thatch instead of ending short of it (Block, 2026-12-28: "the roofs
## shouldn't have gaps"; found on the copper smith's shed). `mb` is the block
## under the roof piece: any shape of one upright box narrower than its block
## and as tall as it.
static func _post_up(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, normals: PackedVector3Array, mb: int, bpos: Vector3, slopes: PackedFloat32Array, first: int, count: int,
		boxes: PackedFloat32Array, box_first: PackedInt32Array, box_count: PackedInt32Array, shp: PackedInt32Array,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array, h: int) -> void:
	if mb <= AIR or mb == SUBDIV or mb >= box_count.size() or shp[mb] <= 0 or box_count[mb] != 1:
		return
	var bi := box_first[mb] * 6
	# A centimetre in from the post's own sides: a rafter is as wide as a post,
	# and two faces in one plane flicker.
	var x0 := boxes[bi] + 0.01
	var z0 := boxes[bi + 2] + 0.01
	var x1 := boxes[bi + 3] - 0.01
	var z1 := boxes[bi + 5] - 0.01
	if boxes[bi + 1] > 0.0 or boxes[bi + 4] < 1.0 or x1 - x0 > 0.5 or z1 - z0 > 0.5:
		return
	var best := -1
	var area := 0.0
	for k in count:
		var i := (first + k) * 8
		var a := (slopes[i + 3] - slopes[i]) * (slopes[i + 5] - slopes[i + 2])
		if a > area:
			area = a
			best = i
	if best < 0:
		return
	# The slab's underside over each corner of the post.
	var tops := PackedFloat32Array()
	for c in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
		var tx := ((c as Vector2).x - slopes[best]) / maxf(0.001, slopes[best + 3] - slopes[best])
		var tz := ((c as Vector2).y - slopes[best + 2]) / maxf(0.001, slopes[best + 5] - slopes[best + 2])
		tops.append(slopes[best + 1] + slopes[best + 6] * tx + slopes[best + 7] * tz)
	if maxf(maxf(tops[0], tops[1]), maxf(tops[2], tops[3])) <= 0.0:
		return
	var at := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for k in 4:
		var a: Vector2 = at[k]
		var b: Vector2 = at[(k + 1) % 4]
		var ya := maxf(0.0, tops[k])
		var yb := maxf(0.0, tops[(k + 1) % 4])
		_infill_quad(vv, nn, cc, uu, ii, normals, bpos, [Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, yb, b.y), Vector3(a.x, ya, a.y)],
			[5, 0, 4, 1][k], colors, side_as, shade, tex, mb, h, false)


## Faces of a shape block's sloped slabs (rafters, roofs): boxes sheared
## upward along x or z. Every face is drawn; the top and bottom get the
## slope's normal, so the shader picks the top or the side projection by pitch.
static func _slope_faces(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, m: int, bpos: Vector3,
		slopes: PackedFloat32Array, first: int, count: int, colors: PackedColorArray, side_as: PackedInt32Array,
		shade: PackedFloat32Array, tex: PackedInt32Array, tint: float, h: int) -> void:
	for k in count:
		var i := (first + k) * 8
		var lo := Vector3(slopes[i], slopes[i + 1], slopes[i + 2])
		var hi := Vector3(slopes[i + 3], slopes[i + 4], slopes[i + 5])
		var sx := slopes[i + 6]
		var sz := slopes[i + 7]
		var size := hi - lo
		var up := Vector3(-sx / size.x, 1.0, -sz / size.z).normalized()
		for d in 6:
			var base := vv.size()
			var nrm: Vector3 = normals[d]
			if d == 2:
				nrm = up
			elif d == 3:
				nrm = -up
			var col := _col(colors, side_as, shade, tex, m, d, tint)
			var uv := Vector2(_layer(tex, m, d, h), 0.0)
			for c in 4:
				var cr: Vector3 = corners[d * 4 + c]
				vv.append(bpos + lo + cr * size + Vector3(0.0, sx * cr.x + sz * cr.z, 0.0))
				nn.append(nrm)
				cc.append(col)
				uu.append(uv)
			ii.append(base)
			ii.append(base + 1)
			ii.append(base + 2)
			ii.append(base)
			ii.append(base + 2)
			ii.append(base + 3)


## The upper edge of roof covering n beside a ridge block, on its `sgn` side
## (-1 or +1 across the ridge): [the edge's top, the slab's thickness, its rise
## per metre toward the ridge], heights from n's own floor. Empty when n is no
## straight covering that rises to the face it shares with the ridge.
static func roof_edge(n: int, along_x: bool, sgn: int, roof_kind: PackedByteArray,
		slopes: PackedFloat32Array, slope_first: PackedInt32Array, slope_count: PackedInt32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if n < 0 or n >= roof_kind.size() or roof_kind[n] != 3 or n >= slope_count.size() or slope_count[n] == 0:
		return out
	# The covering's slab is its widest slope (a rafter's is narrow).
	var best := -1
	var area := 0.0
	for k in slope_count[n]:
		var i := (slope_first[n] + k) * 8
		var a := (slopes[i + 3] - slopes[i]) * (slopes[i + 5] - slopes[i + 2])
		if a > area:
			area = a
			best = i
	if best < 0:
		return out
	# Across the ridge (`ax`: x or z), the slab's extent and its rise, and its
	# rise along the ridge (which must be none).
	var ax := 2 if along_x else 0
	var lo := slopes[best + ax]
	var hi := slopes[best + 3 + ax]
	var up := slopes[best + (7 if along_x else 6)]
	var aside := slopes[best + (6 if along_x else 7)]
	var face := 1.0 if sgn < 0 else 0.0
	if hi - lo < 0.01 or (face == 1.0 and hi < 0.99) or (face == 0.0 and lo > 0.01) or absf(aside) > 0.01:
		return out
	var r := up / (hi - lo) * (-1.0 if sgn > 0 else 1.0)
	if r <= 0.01:
		return out
	out.append_array([slopes[best + 4] + up * (face - lo) / (hi - lo), slopes[best + 4] - slopes[best + 1], r])
	return out


## The roof carried on to a bare ridge beam (asked for by Kyle, 2026-12-21:
## the roof should go all the way up its frame). A covering ends at its own
## block's edge, which left a gap of open air before the beam in the next
## block. Per side (-1, +1), the covering beside beam m, or the one a block
## lower whose edge comes out at the beam's floor (`sides`: the states [-1
## level, +1 level, -1 lower, +1 lower]), runs on at its own pitch: over the
## beam to its middle, or up against the beam's side when it meets it.
## Empty when neither side reaches it; else 14 floats, per side [how far in it
## runs (0: nothing), its bottom at the block's edge, thickness, rise per metre,
## 1 when taken from the block lower, its top end's height], then the beam's
## top and 1 when the two sides close the ridge between them (also what Roofs.ridge_closed answers).
static func ridge_carry(m: int, sides: PackedInt32Array, above: int, roof_kind: PackedByteArray,
		boxes: PackedFloat32Array, box_first: PackedInt32Array, box_count: PackedInt32Array,
		slopes: PackedFloat32Array, slope_first: PackedInt32Array, slope_count: PackedInt32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if box_count[m] == 0:
		return out
	var along_x := roof_kind[m] == 4
	var bi := box_first[m] * 6
	var near := boxes[bi + (2 if along_x else 0)]   # the beam's side, in from the block's edge
	var beam_lo := boxes[bi + 1]
	var beam_top := boxes[bi + 4]
	out.resize(14)
	out[12] = beam_top
	var any := false
	for si in 2:
		var lower := 0
		var edge := roof_edge(sides[si], along_x, -1 if si == 0 else 1, roof_kind, slopes, slope_first, slope_count)
		if edge.is_empty():
			edge = roof_edge(sides[si + 2], along_x, -1 if si == 0 else 1, roof_kind, slopes, slope_first, slope_count)
			if edge.is_empty():
				continue
			lower = 1
		var top := edge[0] - float(lower)
		var bot := top - edge[1]
		if top <= 0.0:
			continue   # it ends below this block: another piece goes between
		var over := bot + edge[2] * near >= beam_top - 0.02
		var under := top + edge[2] * near <= beam_lo + 0.02
		var run := 0.5 if over or under else near
		# Something stands on the beam (a roof running on over it, a post).
		if above != AIR and top + edge[2] * run > 1.01:
			continue
		var o := si * 6
		out[o] = run
		out[o + 1] = bot
		out[o + 2] = edge[1]
		out[o + 3] = edge[2]
		out[o + 4] = lower
		out[o + 5] = top + edge[2] * run
		any = true
	if not any:
		out.clear()
		return out
	if out[0] > 0.0 and is_equal_approx(out[0], out[6]):
		if out[0] < 0.5:
			out[13] = 1.0   # both up against the beam, which fills the gap
		elif absf(out[5] - out[11]) < 0.02 and out[1] + out[3] * near >= beam_top - 0.02:
			out[13] = 1.0   # they meet over the beam's middle
	return out


## A ridge saddle for the ridge cap at pad index p (Block asked that building
## pieces join seamlessly): where a roof covering beside the cap rises toward
## it and ends above the cap's top, two slabs carry each side's roof on to an
## apex over the cap's middle, at that side's pitch, so no slit shows between
## the cap and the roof edges. Slopes (8 floats each, like the registry's) in
## the cap's block; empty when the cap already meets the roof.
static func _ridge_saddle(pad: PackedInt32Array, p: int, m: int, roof_kind: PackedByteArray,
		boxes: PackedFloat32Array, box_first: PackedInt32Array, box_count: PackedInt32Array,
		slopes: PackedFloat32Array, slope_first: PackedInt32Array, slope_count: PackedInt32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var along_x := roof_kind[m] == 1   # the ridge runs along x: its sides are -z and +z
	var cap_top := 0.0
	for k in box_count[m]:
		cap_top = maxf(cap_top, boxes[(box_first[m] + k) * 6 + 4])
	var step := P if along_x else 1
	# Per side (-1, +1): the roof edge's top, its thickness, its rise per metre.
	var tops := PackedFloat32Array([-1.0, -1.0])
	var thick := PackedFloat32Array([0.0, 0.0])
	var rise := PackedFloat32Array([0.0, 0.0])
	for si in 2:
		var sgn := -1 if si == 0 else 1
		var edge := roof_edge(pad[p + sgn * step], along_x, sgn, roof_kind, slopes, slope_first, slope_count)
		if edge.is_empty():
			continue
		tops[si] = edge[0]
		thick[si] = edge[1]
		rise[si] = edge[2]
	if tops[0] < 0.0 and tops[1] < 0.0:
		return out
	if maxf(tops[0], tops[1]) <= cap_top + 0.02:
		return out
	# A lone side is mirrored, so the ridge is closed both ways.
	for si in 2:
		if tops[si] < 0.0:
			tops[si] = tops[1 - si]
			thick[si] = thick[1 - si]
			rise[si] = rise[1 - si]
	var apex := maxf(tops[0] + rise[0] * 0.5, tops[1] + rise[1] * 0.5)
	for si in 2:
		var edge_bot := tops[si] - thick[si]
		var apex_bot := apex - thick[si]
		var a0 := 0.0 if si == 0 else 0.5
		var a1 := a0 + 0.5
		# Bottom at the start of the half (a0), and the rise across it.
		var y0 := edge_bot if si == 0 else apex_bot
		var dy := (apex_bot - edge_bot) if si == 0 else (edge_bot - apex_bot)
		if along_x:
			out.append_array([0.0, y0, a0, 1.0, y0 + thick[si], a1, 0.0, dy])
		else:
			out.append_array([a0, y0, 0.0, a1, y0 + thick[si], 1.0, dy, 0.0])
	# The end profile for _ridge_end: the cap's top, each edge's top, the apex.
	out.append_array([cap_top, tops[0], apex, tops[1]])
	return out


## The end of a ridge saddle where the ridge stops (e = 0 at the block's low
## side along the ridge, 1 at its high side): one face, from the cap's top up
## to the saddle's top outline, so the gap under the saddle doesn't show.
## `saddle` is _ridge_saddle's result (its last 4 floats are the profile).
static func _ridge_end(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, m: int, bpos: Vector3, along_x: bool, e: int, saddle: PackedFloat32Array,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array,
		tint: float, h: int) -> void:
	var k := saddle.size() - 4
	var cap := saddle[k]
	var prof := [Vector2(0.0, cap), Vector2(0.0, saddle[k + 1]), Vector2(0.5, saddle[k + 2]), Vector2(1.0, saddle[k + 3]), Vector2(1.0, cap)]
	var at := float(e)
	var pts := PackedVector3Array()
	for q in prof:
		var v: Vector2 = q
		pts.append(bpos + (Vector3(at, v.y, v.x) if along_x else Vector3(v.x, v.y, at)))
	var d := (0 if e == 1 else 1) if along_x else (4 if e == 1 else 5)
	var nrm: Vector3 = NORMALS[d]
	var col := _col(colors, side_as, shade, tex, m, d, tint)
	var layer := _layer(tex, m, d, h)
	# Both windings, so the face shows from either side whatever the culling.
	for flip in 2:
		var base := vv.size()
		for v in pts:
			vv.append(v)
			nn.append(nrm if flip == 0 else -nrm)
			cc.append(col)
			uu.append(Vector2(layer, 0.0))
		for t in [[0, 1, 2], [0, 2, 3], [0, 3, 4]]:
			if flip == 0:
				ii.append_array([base + t[0], base + t[1], base + t[2]])
			else:
				ii.append_array([base + t[0], base + t[2], base + t[1]])


## Draws `ridge_carry` for the bare beam m at pad index p (`at`: its padded
## world block, for the tints), each side in its own covering, and closes the
## ends where the ridge stops.
static func _carry_faces(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, pad: PackedInt32Array, p: int, m: int,
		bpos: Vector3, at: Vector3i, roof_kind: PackedByteArray,
		boxes: PackedFloat32Array, box_first: PackedInt32Array, box_count: PackedInt32Array,
		slopes: PackedFloat32Array, slope_first: PackedInt32Array, slope_count: PackedInt32Array,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array) -> void:
	var along_x := roof_kind[m] == 4
	var step := P if along_x else 1
	var sides := PackedInt32Array([pad[p - step], pad[p + step], pad[p - step - P2], pad[p + step - P2]])
	var c := ridge_carry(m, sides, pad[p + P2], roof_kind, boxes, box_first, box_count, slopes, slope_first, slope_count)
	if c.is_empty():
		return
	for si in 2:
		var o := si * 6
		var run := c[o]
		if run <= 0.0:
			continue
		var lower := int(c[o + 4])
		var n := sides[si + 2 * lower]
		var q := at + (Vector3i(0, 0, 1) if along_x else Vector3i(1, 0, 0)) * (-1 if si == 0 else 1) - Vector3i(0, lower, 0)
		var dy := c[o + 3] * run
		var a0 := 0.0 if si == 0 else 1.0 - run
		var y0 := c[o + 1] if si == 0 else c[o + 1] + dy
		var d := dy if si == 0 else -dy
		var slab := PackedFloat32Array([0.0, y0, a0, 1.0, y0 + c[o + 2], a0 + run, 0.0, d]) if along_x \
			else PackedFloat32Array([a0, y0, 0.0, a0 + run, y0 + c[o + 2], 1.0, d, 0.0])
		_slope_faces(vv, nn, cc, uu, ii, corners, normals, n, bpos, slab, 0, 1,
			colors, side_as, shade, tex, _tint(q.x, q.y, q.z, 0), _hash(q.x, q.y, q.z))
	if c[13] < 0.5 or c[0] < 0.5:
		return
	# The two sides meet over the beam: close the gable end above it.
	var prof := PackedFloat32Array([c[12], c[1] + c[2], c[5], c[7] + c[8]])
	var gable := sides[2 * int(c[4])]
	var along := 1 if along_x else P
	for e in 2:
		var n: int = pad[p + (along if e == 1 else -along)]
		if n >= roof_kind.size() or roof_kind[n] != roof_kind[m]:
			_ridge_end(vv, nn, cc, uu, ii, gable, bpos, along_x, e, prof,
				colors, side_as, shade, tex, _tint(at.x, at.y, at.z, 0), _hash(at.x, at.y, at.z))


## Faces of a shape block's quads (roof corners and hips): a slab over a
## footprint whose surface is raised by a height at each corner, split into
## two flat triangles along its diagonal (ring corners 0 and 2). The top and
## bottom triangles get their own normals; the four sides are quads.
static func _quad_faces(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, m: int, bpos: Vector3, quads: PackedFloat32Array, first: int, count: int,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array,
		tint: float, h: int) -> void:
	var stride := 14   # BlockRegistry.QUAD_STRIDE (a literal: this runs on worker threads)
	for k in count:
		var i := (first + k) * stride
		var y0 := quads[i + 12]
		var y1 := quads[i + 13]
		var bot := PackedVector3Array()
		var top := PackedVector3Array()
		for c in 4:
			var x := quads[i + c * 3]
			var z := quads[i + c * 3 + 1]
			var r := quads[i + c * 3 + 2]
			bot.append(bpos + Vector3(x, y0 + r, z))
			top.append(bpos + Vector3(x, y1 + r, z))
		# Top: triangles (0, 1, 2) and (0, 2, 3), wound like the cube's top.
		for tri in [[0, 1, 2], [0, 2, 3]]:
			_tri(vv, nn, cc, uu, ii, top[tri[0]], top[tri[1]], top[tri[2]], true,
				_col(colors, side_as, shade, tex, m, 2, tint), _layer(tex, m, 2, h))
			_tri(vv, nn, cc, uu, ii, bot[tri[0]], bot[tri[2]], bot[tri[1]], false,
				_col(colors, side_as, shade, tex, m, 3, tint), _layer(tex, m, 3, h))
		for c in 4:
			var j := (c + 1) % 4
			var e := top[j] - top[c]
			var out := Vector3(0, 1, 0).cross(Vector3(e.x, 0.0, e.z)).normalized()
			var d := 0
			if absf(out.x) >= absf(out.z):
				d = 0 if out.x > 0.0 else 1
			else:
				d = 4 if out.z > 0.0 else 5
			var base := vv.size()
			for v in [bot[c], bot[j], top[j], top[c]]:
				vv.append(v)
				nn.append(out)
				cc.append(_col(colors, side_as, shade, tex, m, d, tint))
				uu.append(Vector2(_layer(tex, m, d, h), 0.0))
			ii.append(base)
			ii.append(base + 1)
			ii.append(base + 2)
			ii.append(base)
			ii.append(base + 2)
			ii.append(base + 3)


## One flat triangle; its normal faces up (or down) from its winding.
static func _tri(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, up: bool, col: Color, layer: float) -> void:
	var nrm := (c - a).cross(b - a).normalized()
	if (nrm.y < 0.0) == up:
		nrm = -nrm
	var base := vv.size()
	for v in [a, b, c]:
		vv.append(v)
		nn.append(nrm)
		cc.append(col)
		uu.append(Vector2(layer, 0.0))
	ii.append(base)
	ii.append(base + 1)
	ii.append(base + 2)


## Faces of a half-height ground block (quarter-block terrain): one 1 m top
## at half height, 0.5 m quads on the sides and bottom where they show. Side
## textures are shifted up half a block (UV.y, read by blocks.gdshader) so a
## grass half block shows the grass edge of its side texture.
static func _half_faces(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array,
		ii: PackedInt32Array, corners: PackedVector3Array, normals: PackedVector3Array, pad: PackedInt32Array,
		coff: PackedInt32Array, cells: PackedInt32Array, op: PackedByteArray, off: PackedInt32Array,
		tdx: PackedInt32Array, tdy: PackedInt32Array, tdz: PackedInt32Array, p: int, bpos: Vector3,
		colors: PackedColorArray, side_as: PackedInt32Array, shade: PackedFloat32Array, tex: PackedInt32Array,
		tint: float, h: int, halfp: PackedByteArray, worn: PackedByteArray, occ: PackedByteArray, bits: PackedByteArray) -> void:
	var full: int = cells[coff[p]]
	if op[full] == 0:
		return
	# Top: always open (the block's own upper half is air). Its corners meet
	# the upper halves beside it, so only a neighbour that isn't open or a half
	# block itself (with no wall's foot in it, `_wall_feet`) can shade it.
	var code := CORNER_OPEN
	for i in 8:
		var n: int = p + EDGE_NB[i]
		if occ[pad[n]] != 0 and (halfp[n] == 0 or bits[n] > 15):
			code = _corner_blocks(pad, occ, bits, p, 1, P, 4, 1, 2)
			break
	_quad(vv, nn, cc, uu, ii, corners, normals, bpos - Vector3(0.0, 0.5, 0.0), 1.0, 2, _col(colors, side_as, shade, tex, full, 2, tint),
		_layer(tex, full, 2, h), _edge_code(pad, coff, cells, halfp, op, worn, p, full, true), code)
	for d in 6:
		if d == 2:
			continue
		var q: int = p + off[d]
		var nmat: int = pad[q]
		var col := _col(colors, side_as, shade, tex, full, d, tint)
		var lay := _layer(tex, full, d, h)
		var voff := 0.0 if d == 3 else 0.5
		var whole := nmat != SUBDIV
		if whole and op[nmat] == 1:
			continue
		if d == 3 and whole:
			_quad(vv, nn, cc, uu, ii, corners, normals, bpos, 1.0, d, col, lay, 0.0, _corner_blocks(pad, occ, bits, q, P, 1, 4, 2, 1))
			continue
		# 0.5 m quads over the lower cell layer's face (the bottom: all four).
		for a in 2:
			for b in 2:
				var fx: int
				var fy: int
				var fz: int
				match d:
					0: fx = 1; fy = 0; fz = a
					1: fx = 0; fy = 0; fz = a
					3: fx = a; fy = 0; fz = b
					4: fx = a; fy = 0; fz = 1
					_: fx = a; fy = 0; fz = 0
				if d != 3 and b == 1:
					continue
				if not whole:
					var nx: int = (fx + tdx[d]) & 1
					var ny: int = (fy + tdy[d]) & 1
					var nz: int = (fz + tdz[d]) & 1
					if op[cells[coff[q] + nx + nz * 2 + ny * 4]] == 1:
						continue
				_quad(vv, nn, cc, uu, ii, corners, normals, bpos + Vector3(fx, fy, fz) * CS, CS, d, col, lay, voff,
					_corner_cell(pad, occ, bits, q, FACE_U[d], FACE_V[d], CELL_NEAR[d], CELL_U[d], CELL_V[d],
					fz if d == 0 or d == 3 else (fy if d == 1 or d == 4 else fx), fy if d == 0 or d == 5 else (fz if d == 1 else fx)))


static func _arrays(vv: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uu: PackedVector2Array, ii: PackedInt32Array) -> Array:
	if vv.is_empty():
		return []
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vv
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_COLOR] = cc
	a[Mesh.ARRAY_TEX_UV] = uu
	a[Mesh.ARRAY_INDEX] = ii
	return a


## Source (neighbour chunk) index and padded destination index for face d,
## at face coordinates (a, b).
static func _face_indices(d: int, a: int, b: int) -> Vector2i:
	match d:
		0: return Vector2i(0 + b * 16 + a * 256, 17 + (b + 1) * P + (a + 1) * P2)
		1: return Vector2i(15 + b * 16 + a * 256, 0 + (b + 1) * P + (a + 1) * P2)
		2: return Vector2i(a + b * 16, (a + 1) + (b + 1) * P + 17 * P2)
		3: return Vector2i(a + b * 16 + 15 * 256, (a + 1) + (b + 1) * P)
		4: return Vector2i(a + b * 256, (a + 1) + 17 * P + (b + 1) * P2)
	return Vector2i(a + 15 * 16 + b * 256, (a + 1) + (b + 1) * P2)


## A 256-entry lookup from palette index to block state (SUBDIV stays SUBDIV).
static func _lut(palette: PackedInt32Array) -> PackedInt32Array:
	var lut := PackedInt32Array()
	lut.resize(256)
	for i in palette.size():
		lut[i] = palette[i]
	lut[SUBDIV] = SUBDIV
	return lut


## Append a block's 8 cells as block states.
static func _add_cells(cells: PackedInt32Array, raw: PackedByteArray, lut: PackedInt32Array) -> void:
	for ci in 8:
		cells.append(lut[raw[ci]])


## A half-height ground block (quarter-block terrain) as a subdivided one:
## its lower 4 cells are its full block, the upper 4 air (water on a bed).
static func _add_half(cells: PackedInt32Array, full: int, top: int) -> void:
	for ci in 4:
		cells.append(full)
	for ci in 4:
		cells.append(top)


## Build the padded block-state array (18^3) plus a flat cell store: coff[p]
## is the offset of block p's 8 cells in `cells`, or -1. Half-height ground
## blocks become SUBDIV with their cells, flagged in `halfp` so their side
## faces line their texture up with the half block's top.
static func _pad(snap: Dictionary, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array,
		halfp: PackedByteArray, op: PackedByteArray, bits: PackedByteArray) -> void:
	var center: PackedByteArray = snap["center"]
	var lut := _lut(snap["palette"])
	var hb: PackedInt32Array = snap.get("half_base", PackedInt32Array())
	var has_half := hb.size() >= 256
	var ht: PackedInt32Array = snap.get("half_top", PackedInt32Array())
	if ht.size() < hb.size():
		ht.resize(hb.size())
	for y in 16:
		for z in 16:
			var src := z * 16 + y * 256
			var dst := 1 + (z + 1) * P + (y + 1) * P2
			for x in 16:
				var m: int = lut[center[src + x]]
				if has_half and hb[m] != 0:
					pad[dst + x] = SUBDIV
					coff[dst + x] = cells.size()
					halfp[dst + x] = 1
					bits[dst + x] = op[hb[m]] * 15 + op[ht[m]] * 240
					_add_half(cells, hb[m], ht[m])
				else:
					pad[dst + x] = m
	var cm: Dictionary = snap["micro"]
	for k in cm:
		var x: int = k & 15
		var z: int = (k >> 4) & 15
		var y: int = k >> 8
		var at := (x + 1) + (z + 1) * P + (y + 1) * P2
		coff[at] = cells.size()
		_add_cells(cells, cm[k], lut)
		bits[at] = _last_bits(cells, op)
	var nb: Array = snap["nblocks"]
	var nm: Array = snap["nmicro"]
	var npal: Array = snap["npalette"]
	for d in 6:
		var blocks = nb[d]
		if blocks == null:
			if d == 3 and snap["below_world"]:
				for a in 16:
					for b in 16:
						pad[_face_indices(d, a, b).y] = BEDROCK
		else:
			var bl: PackedByteArray = blocks
			var micro: Dictionary = nm[d]
			var nlut := _lut(npal[d])
			for a in 16:
				for b in 16:
					var ix := _face_indices(d, a, b)
					var m: int = nlut[bl[ix.x]]
					if has_half and hb[m] != 0:
						pad[ix.y] = SUBDIV
						coff[ix.y] = cells.size()
						halfp[ix.y] = 1
						bits[ix.y] = op[hb[m]] * 15 + op[ht[m]] * 240
						_add_half(cells, hb[m], ht[m])
						continue
					pad[ix.y] = m
					if m == SUBDIV:
						coff[ix.y] = cells.size()
						_add_cells(cells, micro[ix.x], nlut)
						bits[ix.y] = _last_bits(cells, op)
	# The diagonal chunks' columns at this chunk's vertical edges (block states).
	var ne: Array = snap.get("nedge", [])
	for e in ne.size():
		if ne[e] == null:
			continue
		var st: PackedInt32Array = ne[e][0]
		var ec: Dictionary = ne[e][1]
		var dg: Vector2i = DIAG_XZ[e]
		var col := (17 if dg.x > 0 else 0) + (17 if dg.y > 0 else 0) * P
		for ly in 16:
			var dst := col + (ly + 1) * P2
			var m: int = st[ly]
			if m == SUBDIV:
				if ec.has(ly):
					pad[dst] = SUBDIV
					coff[dst] = cells.size()
					cells.append_array(ec[ly])
					bits[dst] = _last_bits(cells, op)
				continue
			if has_half and hb[m] != 0:
				pad[dst] = SUBDIV
				coff[dst] = cells.size()
				halfp[dst] = 1
				bits[dst] = op[hb[m]] * 15 + op[ht[m]] * 240
				_add_half(cells, hb[m], ht[m])
				continue
			pad[dst] = m
	# The chunks that touch this one along a level edge or at a corner, for
	# the corner shading.
	var nr: Array = snap.get("nround", [])
	for e in nr.size():
		if nr[e] == null:
			continue
		var dg: Vector3i = ROUND[e]
		var dst := (17 if dg.x > 0 else 0 if dg.x < 0 else 1) + (17 if dg.z > 0 else 0 if dg.z < 0 else 1) * P \
			+ (17 if dg.y > 0 else 0) * P2
		var count := 16 if e < ROUND_EDGES else 1
		var step_d := 1 if dg.x == 0 else P
		var got: Array = nr[e]
		if got.is_empty():   # all solid blocks
			for i in count:
				pad[dst] = BEDROCK
				dst += step_d
			continue
		var bl: PackedByteArray = got[0]
		var rpal: PackedInt32Array = got[1]
		var rc: Dictionary = got[2]
		var src := round_first(dg) if count == 16 else 0
		var step_s := 1 if dg.x == 0 else 16
		for i in count:
			var raw: int = bl[src]
			var m: int = SUBDIV if raw == SUBDIV else rpal[raw]
			if m == SUBDIV:
				if rc.has(src):
					pad[dst] = SUBDIV
					coff[dst] = cells.size()
					for c in (rc[src] as PackedByteArray):
						cells.append(rpal[c])
					bits[dst] = _last_bits(cells, op)
			elif has_half and hb[m] != 0:
				pad[dst] = SUBDIV
				coff[dst] = cells.size()
				halfp[dst] = 1
				bits[dst] = op[hb[m]] * 15 + op[ht[m]] * 240
				_add_half(cells, hb[m], ht[m])
			else:
				pad[dst] = m
			src += step_s
			dst += step_d


## Which of the 8 cells appended last are solid, a bit each (`bits` in build).
static func _last_bits(cells: PackedInt32Array, op: PackedByteArray) -> int:
	var n := cells.size() - 8
	var out := 0
	for ci in 8:
		out |= op[cells[n + ci]] << ci
	return out


## The first block of the row a chunk at offset dg (ROUND) shares with this one.
static func round_first(dg: Vector3i) -> int:
	return (0 if dg.x >= 0 else 15) + (0 if dg.z >= 0 else 15) * 16 + (0 if dg.y > 0 else 15) * 256


static func build(snap: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	# Thread-local tables.
	var off := PackedInt32Array(OFF)
	var tdx := PackedInt32Array(DX)
	var tdy := PackedInt32Array(DY)
	var tdz := PackedInt32Array(DZ)
	var normals := PackedVector3Array(NORMALS)
	var corners := PackedVector3Array(CORNERS)
	var shade := PackedFloat32Array(SHADE)
	# Block tables (BlockRegistry, sized at least 256 so SUBDIV can be looked
	# up), put in the snapshot on the main thread.
	var colors: PackedColorArray = snap["colors"]
	var side_as: PackedInt32Array = snap["side_as"]
	var op: PackedByteArray = snap["solid"]
	var shp: PackedInt32Array = snap["shape"]
	var box_first: PackedInt32Array = snap["box_first"]
	var box_count: PackedInt32Array = snap["box_count"]
	var boxes: PackedFloat32Array = snap["boxes"]
	var slope_first: PackedInt32Array = snap.get("slope_first", PackedInt32Array())
	var slope_count: PackedInt32Array = snap.get("slope_count", PackedInt32Array())
	var slopes: PackedFloat32Array = snap.get("slopes", PackedFloat32Array())
	var quad_first: PackedInt32Array = snap.get("quad_first", PackedInt32Array())
	var quad_count: PackedInt32Array = snap.get("quad_count", PackedInt32Array())
	var quads: PackedFloat32Array = snap.get("quads", PackedFloat32Array())
	# Texture layer table (BlockTextures.mesh_table). Without one every face
	# keeps its flat colour.
	var piece: PackedInt32Array = snap.get("piece", PackedInt32Array())
	var roof_kind: PackedByteArray = snap.get("roof_kind", PackedByteArray())
	var wall: PackedByteArray = snap.get("wall", PackedByteArray())   # built wall blocks (_roof_infill)
	var step_t: PackedByteArray = snap.get("step", PackedByteArray())   # how a piece stands over a half-height step
	var sill_t: PackedFloat32Array = snap.get("sill", PackedFloat32Array())   # a door's threshold over a step
	var worn: PackedByteArray = snap.get("worn", PackedByteArray())
	var pieces := PackedInt32Array()   # x, y, z, state of each piece drawn from a model
	var tex: PackedInt32Array = snap.get("tex", PackedInt32Array())
	if tex.size() < op.size() * BlockTextures.STRIDE:
		tex = PackedInt32Array()
		tex.resize(op.size() * BlockTextures.STRIDE)
	var pad := PackedInt32Array()
	pad.resize(P * P * P)
	var coff := PackedInt32Array()
	coff.resize(P * P * P)
	coff.fill(-1)
	var cells := PackedInt32Array()
	var face_u := PackedInt32Array(FACE_U)
	var face_v := PackedInt32Array(FACE_V)
	var cell_u := PackedInt32Array(CELL_U)
	var cell_v := PackedInt32Array(CELL_V)
	var cell_near := PackedInt32Array(CELL_NEAR)
	var occ: PackedByteArray = snap["crowd"]   # what shades a face's corner: 0 open, 1 solid, 2 look at its cells (`bits`)
	var bits := PackedByteArray()
	bits.resize(P * P * P)
	var halfp := PackedByteArray()
	halfp.resize(P * P * P)
	_pad(snap, pad, coff, cells, halfp, op, bits)
	_wall_feet(snap, pad, coff, cells, op, occ, bits)

	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var oi := PackedInt32Array()
	var wv := PackedVector3Array()
	var wn := PackedVector3Array()
	var wc := PackedColorArray()
	var wu := PackedVector2Array()
	var wi := PackedInt32Array()
	var water_col: Color = colors[WATER]
	water_col.g = 0.0   # 1 marks a storm surge's water (_mark_surge)
	water_col.b = 0.0   # 1 marks a tide pool's water (_mark_pools)
	water_col.a = 1.0   # the alpha is daylight underground (the water shader's AO)

	var cc: Vector3i = snap["coord"]
	var wx0 := cc.x * 16
	var wy0 := cc.y * 16
	var wz0 := cc.z * 16
	for y in range(1, 17):
		for z in range(1, 17):
			var row := z * P + y * P2
			for x in range(1, 17):
				var p := row + x
				var m: int = pad[p]
				if m == AIR:
					continue
				var bpos := Vector3(x - 1, y - 1, z - 1)
				if m < piece.size() and piece[m] != 0:
					if piece[m] > 0:
						# Its neighbours (+x, -x, +z, -z), what is over its top and
						# what is under each neighbour go with it, for the joins
						# PieceModels draws (BuildingJoins).
						var top := p + P2
						if pad[top] < piece.size() and piece[pad[top]] < 0:
							top += P2   # over a door's upper half
						pieces.append_array([x - 1, y - 1, z - 1, m, pad[p + 1], pad[p - 1], pad[p + P], pad[p - P],
							pad[top] if top < pad.size() else AIR,
							pad[p + 1 - P2], pad[p - 1 - P2], pad[p + P - P2], pad[p - P - P2],
							_step_mode(step_t, pad, coff, cells, op, p, m)])
						if _step_mode(step_t, pad, coff, cells, op, p, m) == STEP_SILL:
							# A door over a half-height step: its threshold under the leaf.
							_shape_faces(ov, on, oc, ou, oi, corners, normals, pad, op, off, p, m, bpos, sill_t, m, 1,
								colors, side_as, shade, tex, _tint(wx0 + x, wy0 + y, wz0 + z, 0), _hash(wx0 + x, wy0 + y, wz0 + z))
					continue
				if halfp[p] == 1:
					_half_faces(ov, on, oc, ou, oi, corners, normals, pad, coff, cells, op, off, tdx, tdy, tdz, p, bpos,
						colors, side_as, shade, tex, _tint(wx0 + x, wy0 + y, wz0 + z, 0), _hash(wx0 + x, wy0 + y, wz0 + z), halfp, worn, occ, bits)
					if cells[coff[p] + 4] == WATER:
						_water_cells(wv, wn, wc, wu, wi, corners, normals, pad, coff, cells, tdx, tdy, tdz, p, bpos, x, y, z, water_col)
					continue
				if m == SUBDIV:
					# Per-cell faces of a subdivided block.
					var co: int = coff[p]
					var wet := false
					for ci in 8:
						var cm: int = cells[co + ci]
						if op[cm] == 0:
							wet = wet or cm == WATER
							continue
						var cx := ci & 1
						var cz := (ci >> 1) & 1
						var cy := ci >> 2
						var tint := -1.0
						var bh := _hash(wx0 + x, wy0 + y, wz0 + z)
						for d in 6:
							var nx: int = cx + tdx[d]
							var ny: int = cy + tdy[d]
							var nz: int = cz + tdz[d]
							var open: bool
							var q: int = p
							if nx >= 0 and nx < 2 and ny >= 0 and ny < 2 and nz >= 0 and nz < 2:
								open = op[cells[co + nx + nz * 2 + ny * 4]] == 0
							else:
								q = p + off[d]
								var nmat: int = pad[q]
								if nmat == SUBDIV:
									open = op[cells[coff[q] + (nx & 1) + (nz & 1) * 2 + (ny & 1) * 4]] == 0
								else:
									open = op[nmat] == 0
							if open:
								if tint < 0.0:
									tint = _tint((wx0 + x) * 2 + cx, (wy0 + y) * 2 + cy, (wz0 + z) * 2 + cz, 1)
								_quad(ov, on, oc, ou, oi, corners, normals, bpos + Vector3(cx, cy, cz) * CS, CS, d,
									_col(colors, side_as, shade, tex, cm, d, tint), _layer(tex, cm, d, bh), 0.0,
									_corner_cell(pad, occ, bits, q, face_u[d], face_v[d], cell_near[d if q != p else d ^ 1], cell_u[d], cell_v[d],
									cz if d == 0 or d == 3 else (cy if d == 1 or d == 4 else cx), cy if d == 0 or d == 5 else (cz if d == 1 or d == 2 else cx)))
					if wet:
						_water_cells(wv, wn, wc, wu, wi, corners, normals, pad, coff, cells, tdx, tdy, tdz, p, bpos, x, y, z, water_col)
					continue
				if shp[m] > 0 and m < quad_count.size() and quad_count[m] > 0:
					_quad_faces(ov, on, oc, ou, oi, m, bpos, quads, quad_first[m], quad_count[m],
						colors, side_as, shade, tex, _tint(wx0 + x, wy0 + y, wz0 + z, 0), _hash(wx0 + x, wy0 + y, wz0 + z))
					continue
				if shp[m] > 0 and m < slope_count.size() and slope_count[m] > 0:
					if m < roof_kind.size() and roof_kind[m] == 3:
						_post_up(ov, on, oc, ou, oi, normals, pad[p - P2], bpos, slopes, slope_first[m], slope_count[m], boxes, box_first,
							box_count, shp, colors, side_as, shade, tex, _hash(wx0 + x, wy0 + y, wz0 + z))
					_slope_faces(ov, on, oc, ou, oi, corners, normals, m, bpos, slopes, slope_first[m], slope_count[m],
						colors, side_as, shade, tex, _tint(wx0 + x, wy0 + y, wz0 + z, 0), _hash(wx0 + x, wy0 + y, wz0 + z))
					if m < roof_kind.size() and roof_kind[m] == 3:
						_roof_infill(ov, on, oc, ou, oi, normals, pad, op, shp, roof_kind, wall, p, bpos, slopes, slope_first[m], slope_count[m],
							colors, side_as, shade, tex, _hash(wx0 + x, wy0 + y, wz0 + z), box_first, box_count, boxes)
					continue
				if shp[m] > 0 and m < roof_kind.size() and (roof_kind[m] == 1 or roof_kind[m] == 2):
					# A ridge cap below the roof edges beside it: close the ridge.
					var saddle := _ridge_saddle(pad, p, m, roof_kind, boxes, box_first, box_count, slopes, slope_first, slope_count)
					if not saddle.is_empty():
						var rt := _tint(wx0 + x, wy0 + y, wz0 + z, 0)
						var rh := _hash(wx0 + x, wy0 + y, wz0 + z)
						_slope_faces(ov, on, oc, ou, oi, corners, normals, m, bpos, saddle, 0, 2,
							colors, side_as, shade, tex, rt, rh)
						# Close the saddle's ends where the ridge stops (a gable end).
						var along := 1 if roof_kind[m] == 1 else P
						for e in 2:
							var n: int = pad[p + (along if e == 1 else -along)]
							if n >= roof_kind.size() or roof_kind[n] != roof_kind[m]:
								_ridge_end(ov, on, oc, ou, oi, m, bpos, roof_kind[m] == 1, e, saddle,
									colors, side_as, shade, tex, rt, rh)
				elif shp[m] > 0 and m < roof_kind.size() and roof_kind[m] >= 4:
					# A bare ridge beam: the roof beside it is carried on to it.
					_carry_faces(ov, on, oc, ou, oi, corners, normals, pad, p, m, bpos, Vector3i(wx0 + x, wy0 + y, wz0 + z), roof_kind,
						boxes, box_first, box_count, slopes, slope_first, slope_count, colors, side_as, shade, tex)
				if shp[m] > 0 and occ[m] == 1:
					_wall_faces(ov, on, oc, ou, oi, corners, normals, pad, coff, cells, op, occ, bits, off, p, m, bpos,
						colors, side_as, shade, tex, _tint(wx0 + x, wy0 + y, wz0 + z, 0), _hash(wx0 + x, wy0 + y, wz0 + z),
						_step_mode(step_t, pad, coff, cells, op, p, m) == STEP_REACH)
					continue
				if shp[m] > 0:
					_shape_faces(ov, on, oc, ou, oi, corners, normals, pad, op, off, p, m, bpos, boxes, box_first[m], box_count[m],
						colors, side_as, shade, tex, _tint(wx0 + x, wy0 + y, wz0 + z, 0), _hash(wx0 + x, wy0 + y, wz0 + z),
						_step_mode(step_t, pad, coff, cells, op, p, m))
					continue
				if m == WATER:
					var top_open := pad[p + P2] == AIR
					for d in 6:
						if d == 3:
							continue
						var q: int = p + off[d]
						var nmat: int = pad[q]
						if nmat == SUBDIV:
							# Against a half block or a dug block: 0.5 m quads
							# where its touching cell is air, so no hole shows
							# where water meets the open half of a block.
							for a in 2:
								for b in 2:
									var fx: int
									var fy: int
									var fz: int
									match d:
										0: fx = 1; fy = a; fz = b
										1: fx = 0; fy = a; fz = b
										2: fx = a; fy = 1; fz = b
										4: fx = a; fy = b; fz = 1
										_: fx = a; fy = b; fz = 0
									if cells[coff[q] + ((fx + tdx[d]) & 1) + ((fz + tdz[d]) & 1) * 2 + ((fy + tdy[d]) & 1) * 4] != AIR:
										continue
									var sb := wv.size()
									var so := bpos + Vector3(fx, fy, fz) * CS
									_quad(wv, wn, wc, wu, wi, corners, normals, so, CS, d, water_col, 0.0)
									if d == 2:
										for k in range(sb, sb + 4):
											wu[k] = _water_corner(pad, x + int(round(wv[k].x - bpos.x)), y, z + int(round(wv[k].z - bpos.z)), coff, cells)
										_mark_own(wc, sb, pad, coff, cells, 0.0, p, fx, fz)
									var sl := d != 2 and fy == 0 and _drop_below(pad, coff, cells, q)
									for k in range(sb, sb + 4):
										if wv[k].y > bpos.y + 0.75 and (top_open or d == 2):
											wv[k] = wv[k] - Vector3(0, WATER_DROP, 0)
										elif sl and wv[k].y < bpos.y + 0.25:
											wv[k] = wv[k] - Vector3(0, WATER_DROP, 0)
									if d != 2 and fy == 0:
										var fall := _curtain_cells(pad, coff, cells, p, fx, 0, fz, d)
										if fall > 0:
											_curtain(wv, wn, wc, wu, wi, corners, normals, bpos, fx, 0, fz, d, fall, water_col)
							continue
						if nmat != AIR:
							continue
						var base := wv.size()
						_quad(wv, wn, wc, wu, wi, corners, normals, bpos, 1.0, d, water_col, 0.0)
						if d == 2:
							# Per corner: UV.x the water's depth (mean of the four
							# columns around it, banks counting 0), UV.y how much of
							# the bank meets it, for the shader's colour and foam.
							for k in range(base, base + 4):
								wu[k] = _water_corner(pad, x + int(round(wv[k].x - bpos.x)), y, z + int(round(wv[k].z - bpos.z)), coff, cells)
							_mark_own(wc, base, pad, coff, cells, 0.0, p, 0, 0)
						# A side over a lowered water surface (a step down, a
						# waterfall's foot) reaches down to it: no seam.
						var low := d != 2 and _drop_below(pad, coff, cells, q)
						for k in range(base, base + 4):
							if wv[k].y > bpos.y + 0.5:
								# Lower the water surface slightly below the bank.
								if top_open:
									wv[k] = wv[k] - Vector3(0, WATER_DROP, 0)
							elif low:
								wv[k] = wv[k] - Vector3(0, WATER_DROP, 0)
						if d != 2 and not low:
							# Over a ledge down to lower water: pour down it.
							for a in 2:
								var hx: int = 1 if d == 0 else (0 if d == 1 else a)
								var hz: int = 1 if d == 4 else (0 if d == 5 else a)
								var fall := _curtain_cells(pad, coff, cells, p, hx, 0, hz, d)
								if fall > 0:
									_curtain(wv, wn, wc, wu, wi, corners, normals, bpos, hx, 0, hz, d, fall, water_col)
					continue
				# Fast reject: buried block (all six neighbours opaque full blocks).
				if (op[pad[p + 1]] & op[pad[p - 1]] & op[pad[p + P2]] & op[pad[p - P2]] & op[pad[p + P]] & op[pad[p - P]]) == 1:
					continue
				var btint := _tint(wx0 + x, wy0 + y, wz0 + z, 0)
				var bh := _hash(wx0 + x, wy0 + y, wz0 + z)
				for d in 6:
					var q: int = p + off[d]
					var nmat: int = pad[q]
					if nmat == SUBDIV:
						# Full face against a subdivided neighbour: 0.5 m quads
						# where the neighbour's touching cell layer is open.
						var col := _col(colors, side_as, shade, tex, m, d, btint)
						var lay := _layer(tex, m, d, bh)
						var nco: int = coff[q]
						for a in 2:
							for b in 2:
								var fx: int
								var fy: int
								var fz: int
								match d:
									0: fx = 1; fy = a; fz = b
									1: fx = 0; fy = a; fz = b
									2: fx = a; fy = 1; fz = b
									3: fx = a; fy = 0; fz = b
									4: fx = a; fy = b; fz = 1
									_: fx = a; fy = b; fz = 0
								var nx: int = (fx + tdx[d]) & 1
								var ny: int = (fy + tdy[d]) & 1
								var nz: int = (fz + tdz[d]) & 1
								if op[cells[nco + nx + nz * 2 + ny * 4]] == 0:
									_quad(ov, on, oc, ou, oi, corners, normals, bpos + Vector3(fx, fy, fz) * CS, CS, d, col, lay, 0.0,
										_corner_cell(pad, occ, bits, q, face_u[d], face_v[d], cell_near[d], cell_u[d], cell_v[d],
										fz if d == 0 or d == 3 else (fy if d == 1 or d == 4 else fx), fy if d == 0 or d == 5 else (fz if d == 1 or d == 2 else fx)))
					elif op[nmat] == 0:
						# Corner shading: most open faces have nothing beside them.
						var fu: int = face_u[d]
						var fv: int = face_v[d]
						var nl: int = occ[pad[q - fu]]
						var nr: int = occ[pad[q + fu]]
						var nd: int = occ[pad[q - fv]]
						var nu: int = occ[pad[q + fv]]
						var nld: int = occ[pad[q - fu - fv]]
						var nrd: int = occ[pad[q + fu - fv]]
						var nru: int = occ[pad[q + fu + fv]]
						var nlu: int = occ[pad[q - fu + fv]]
						var near: int = nl | nr | nd | nu | nld | nrd | nru | nlu
						var code := CORNER_OPEN
						if near > 1:
							code = _corner_blocks(pad, occ, bits, q, fu, fv, cell_near[d], cell_u[d], cell_v[d])
						elif near == 1:
							code = _corner_code(nl, nr, nd, nu, nld, nrd, nru, nlu)
						_quad(ov, on, oc, ou, oi, corners, normals, bpos, 1.0, d, _col(colors, side_as, shade, tex, m, d, btint),
							_layer(tex, m, d, bh), _edge_code(pad, coff, cells, halfp, op, worn, p, m, false) if d == 2 else 0.0, code)
	ShoreDamp.mark(ov, ou, pad, coff, cells)
	_mark_surge(wv, wn, wc, wu, snap.get("surge", PackedInt32Array()), wy0, pad, coff, cells)
	_mark_pools(wv, wn, wc, snap.get("tide_pools", PackedByteArray()), wy0)
	# A fall over a slanting lip: one smooth sheet (Block, question 921).
	FallSheet.apply(wv, wn, snap.get("fall_sheet", {}), wx0, wz0)
	# Daylight underground (caves, question 661): in the colour's alpha.
	var sky_tops := PackedInt32Array()
	if snap.has("sky"):
		sky_tops = Caves.tops_from(snap["sky"], cc)
	if not sky_tops.is_empty():
		Caves.shade_vertices(ov, on, oc, sky_tops, wy0, float(snap["sky_lit"]), float(snap["sky_fade"]))
		if wv.size() > 0:
			# Water underground (cave pools) darkens the same way; the water
			# shader reads the alpha as AO too.
			Caves.shade_vertices(wv, wn, wc, sky_tops, wy0, float(snap["sky_lit"]), float(snap["sky_fade"]))
	return {"coord": snap["coord"], "version": snap["version"],
		"opaque": _arrays(ov, on, oc, ou, oi), "water": _arrays(wv, wn, wc, wu, wi),
		"tris": (oi.size() + wi.size()) / 3, "pieces": pieces,
		"conn": ChunkVisibility.faces_of(pad, op),   # which faces open space joins (hidden-chunk culling)
		"ms": (Time.get_ticks_usec() - t0) / 1000.0}
