class_name VoxelWorld
extends Node
## Authoritative voxel storage. Gameplay never writes here directly: it goes
## through GameAuthority, which validates and then calls set_micro/set_block.
## Coordinates: block (1 m) and cell ("micro", 0.5 m = block * 2 + local cell).

const SIZE_CHUNKS := Vector3i(64, 8, 64)   # 1024 x 128 x 1024 blocks (world generation phase 2; Block, Q32)

var size_chunks := SIZE_CHUNKS
var size_blocks := SIZE_CHUNKS * VoxelDefs.CHUNK
var world_seed := 1
var chunks: Array[ChunkData] = []
var heightmap := PackedInt32Array()      # generator surface height per column (for spawning/trees)
## Generator distance per column to the nearest water channel or pond, scaled so the
## channel edge reads like the old stream's (2.5 at the bank). Used for placement.
var water_dist := PackedFloat32Array()
## Generator current per column in m/s (x, z): the river and streams flow
## downhill, ponds and dry ground are still. Read by swimming and the water shader.
var water_flow := PackedVector2Array()
## Generator soil per column, 3 bytes each: the top soil block as generated
## (0 = bare rock), its depth in blocks, and the hill share (0-255). Soil
## reads its traits from these (Block, Q54); never saved, always regenerated.
var soil_ground := PackedByteArray()
## Springs where streams rise (water surface position), from the generator.
var springs := PackedVector3Array()
## Limestone outcrop centres (x, z), from the generator: every 512 m region
## has its own (world generation phase 2). Hints point to the nearest.
var outcrops := PackedVector2Array()
var generated_entities: Array = []       # entity dictionaries produced by the generator
var gen_stats := {}
## Blocks edited since the authority last looked (water flow reacts to them).
## Only logged while `log_edits` is on, so generation and loading add nothing.
var log_edits := false
var edit_log: Array[Vector3i] = []
var growth_log: Array[Vector3i] = []   # the same edits, for grass creeping back (PlantSpread)
## Bumped on every block or cell edit: room checks (Shelters) cache on it.
var edit_count := 0
## Co-op host (NetSync): chunks whose blocks or per-block data changed since the
## host last sent them. Only kept while `net_track` is on.
var net_track := false
var net_dirty := {}                      # chunk coord -> true
var _dirty := {}
var _solid := PackedByteArray()          # BlockRegistry solid table (refreshed by generate)
var _shape := PackedInt32Array()         # BlockRegistry shape index per state (0 = not a shape)
var _half := PackedInt32Array()          # BlockRegistry half_base: half-height ground state -> its full block (0 = none)
var _uniform := {}                       # block state -> shared PackedByteArray for uniform chunks


func generate(p_seed: int, threaded := true) -> void:
	world_seed = p_seed
	Climate.set_seed(p_seed)   # the weather follows the world seed
	chunks.clear()
	for cy in size_chunks.y:
		for cz in size_chunks.z:
			for cx in size_chunks.x:
				chunks.append(ChunkData.new(Vector3i(cx, cy, cz)))
	refresh_tables()
	_uniform.clear()
	remove_meta("grass_canopy")   # TallGrass shade, rebuilt from the new trees
	var gen := WorldGenerator.new(self, p_seed)
	gen.run(threaded)
	for c in chunks:
		_after_generate(c)
	Camps.stamp(self)   # the camps' standing pieces (Block's progression aids)
	Carvings.place(self)   # rock carvings on the outcrops (read from the finished blocks)
	_dirty.clear()
	for c in chunks:
		_dirty[c.coord] = true


## Put the given chunk columns back to generator output and mark them (and
## their neighbours) for remeshing.
func regenerate_columns(cols: Array) -> void:
	var indices := []
	for col in cols:
		indices.append(col.x + col.y * size_chunks.x)
	WorldGenerator.new(self, world_seed).regenerate_columns(indices)
	for col in cols:
		for cy in size_chunks.y:
			_after_generate(chunk_at(Vector3i(col.x, cy, col.y)))
	Camps.stamp(self, cols)
	for col in cols:
		for cy in size_chunks.y:
			for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var cc: Vector3i = Vector3i(col.x, cy, col.y) + d
				var c := chunk_at(cc)
				if c != null:
					c.version += 1
					_dirty[cc] = true


## Re-read the block tables (after BlockRegistry is reloaded).
func refresh_tables() -> void:
	_solid = VoxelDefs.solid_table()
	_shape = BlockRegistry.tables()["shape"]
	_half = BlockRegistry.tables()["half_base"]


## A chunk the generator just wrote: identity palette, no data, and a uniform
## chunk shares one array per block state (most of the sky is all air).
func _after_generate(c: ChunkData) -> void:
	c.reset_palette(BlockRegistry.tables()["identity"])
	c.data = {}
	c.modified = false
	c.blocks_shared = false
	var first: int = c.blocks[0]
	if (c.non_air == 0 or c.opaque_full == VoxelDefs.CHUNK_VOLUME) and c.blocks.count(first) == VoxelDefs.CHUNK_VOLUME:
		if not _uniform.has(first):
			_uniform[first] = c.blocks
		c.blocks = _uniform[first]
		c.blocks_shared = true


func chunk_at(c: Vector3i) -> ChunkData:
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= size_chunks.x or c.y >= size_chunks.y or c.z >= size_chunks.z:
		return null
	return chunks[c.x + c.z * size_chunks.x + c.y * size_chunks.x * size_chunks.z]


func in_bounds_block(x: int, y: int, z: int) -> bool:
	return x >= 0 and y >= 0 and z >= 0 and x < size_blocks.x and y < size_blocks.y and z < size_blocks.z


## Block state, or SUBDIV. Below the world is bedrock, outside is air.
## A half-height ground block (quarter-block terrain) reads as SUBDIV: its
## cells come from get_cells / get_micro like any subdivided block's.
func get_block(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(x, y, z):
		return VoxelDefs.AIR
	var c: ChunkData = chunks[(x >> 4) + (z >> 4) * size_chunks.x + (y >> 4) * size_chunks.x * size_chunks.z]
	var b: int = c.blocks[(x & 15) + (z & 15) * 16 + (y & 15) * 256]
	var s: int = b if b < c.identity else c.state(b)
	return VoxelDefs.SUBDIV if _half[s] != 0 else s


## Block state as stored: a half-height ground block keeps its own state
## (grass_half and so on) instead of reading as SUBDIV.
func get_block_raw(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(x, y, z):
		return VoxelDefs.AIR
	var c: ChunkData = chunks[(x >> 4) + (z >> 4) * size_chunks.x + (y >> 4) * size_chunks.x * size_chunks.z]
	var b: int = c.blocks[(x & 15) + (z & 15) * 16 + (y & 15) * 256]
	return b if b < c.identity else c.state(b)


## The ground a block is made of: a half-height block gives its full block
## (grass_half -> grass), anything else its own state (SUBDIV for cells).
func ground_block(x: int, y: int, z: int) -> int:
	var s := get_block_raw(x, y, z)
	return _half[s] if s != VoxelDefs.SUBDIV and _half[s] != 0 else s


## True when the block is a half-height ground block (top at y + 0.5).
func is_half_block(x: int, y: int, z: int) -> bool:
	var s := get_block_raw(x, y, z)
	return s != VoxelDefs.SUBDIV and _half[s] != 0


## Material of one micro cell (never SUBDIV).
func get_micro(mx: int, my: int, mz: int) -> int:
	var bx := mx >> 1
	var by := my >> 1
	var bz := mz >> 1
	if by < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(bx, by, bz):
		return VoxelDefs.AIR
	var c: ChunkData = chunks[(bx >> 4) + (bz >> 4) * size_chunks.x + (by >> 4) * size_chunks.x * size_chunks.z]
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var b: int = c.blocks[bi]
	if b != VoxelDefs.SUBDIV:
		var s: int = b if b < c.identity else c.palette[b]
		if _half[s] != 0:
			return _half[s] if (my & 1) == 0 else VoxelDefs.AIR
		return s
	b = (c.micro[bi] as PackedByteArray)[(mx & 1) + (mz & 1) * 2 + (my & 1) * 4]
	return b if b < c.identity else c.palette[b]


## Movement solidity. Outside the map edges counts as solid (invisible wall).
func is_solid_micro(mx: int, my: int, mz: int) -> bool:
	var bx := mx >> 1
	var bz := mz >> 1
	if bx < 0 or bz < 0 or bx >= size_blocks.x or bz >= size_blocks.z:
		return true
	if (my >> 1) >= size_blocks.y:
		return false
	return _solid[get_micro(mx, my, mz)] == 1


## Movement: does cell (mx, my, mz) block an AABB `box` (world metres)? A
## solid cell or the map edge always does; a shape only where its boxes
## overlap the box.
func cell_blocks_box(mx: int, my: int, mz: int, box: AABB) -> bool:
	var bx := mx >> 1
	var bz := mz >> 1
	if bx < 0 or bz < 0 or bx >= size_blocks.x or bz >= size_blocks.z:
		return true
	if (my >> 1) >= size_blocks.y:
		return false
	var m := get_micro(mx, my, mz)
	if _solid[m] == 1:
		return true
	if m >= _shape.size() or _shape[m] == 0:
		return false
	var origin := Vector3(bx, my >> 1, bz)
	var cell := AABB(Vector3(mx, my, mz) * 0.5, Vector3.ONE * 0.5)
	for sb in VoxelDefs.shape_boxes(m):
		var w := AABB(origin + sb.position, sb.size).intersection(cell)
		if w.size.x > 0.0 and w.size.y > 0.0 and w.size.z > 0.0 and w.intersects(box):
			return true
	return false


## True when block state m is a shape (fast: no registry lookup).
func is_shape_state(m: int) -> bool:
	return m >= 0 and m < _shape.size() and _shape[m] > 0


## True when block state m is solid (fast: no registry lookup).
func is_solid_state(m: int) -> bool:
	return m >= 0 and m < _solid.size() and _solid[m] == 1


## States of a block's 8 cells (a full block is expanded).
func get_cells(bx: int, by: int, bz: int) -> PackedInt32Array:
	var m := get_block_raw(bx, by, bz)
	if m != VoxelDefs.SUBDIV:
		return VoxelDefs.make_cells(m)   # a half block's lower cells are its full block
	var c := chunk_at(Vector3i(bx >> 4, by >> 4, bz >> 4))
	var raw: PackedByteArray = c.micro[(bx & 15) + (bz & 15) * 16 + (by & 15) * 256]
	var out := PackedInt32Array()
	out.resize(8)
	for ci in 8:
		out[ci] = c.palette[raw[ci]]
	return out


func set_micro(mx: int, my: int, mz: int, m: int) -> bool:
	var bx := mx >> 1
	var by := my >> 1
	var bz := mz >> 1
	if not in_bounds_block(bx, by, bz):
		return false
	var c: ChunkData = chunks[(bx >> 4) + (bz >> 4) * size_chunks.x + (by >> 4) * size_chunks.x * size_chunks.z]
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var idx := c.index_of(m)
	if idx < 0:
		return false
	var cur: int = c.blocks[bi]
	var cells: PackedByteArray
	if cur == VoxelDefs.SUBDIV:
		cells = c.micro[bi]
	else:
		if cur == idx:
			return false
		var states := VoxelDefs.make_cells(c.state(cur))
		cells = PackedByteArray()
		cells.resize(8)
		for k in 8:
			var ki := c.index_of(states[k])
			if ki < 0:
				return false
			cells[k] = ki
	var ci := (mx & 1) + (mz & 1) * 2 + (my & 1) * 4
	if cells[ci] == idx:
		return false
	cells[ci] = idx
	var first: int = cells[0]
	var uniform := true
	for v in cells:
		if v != first:
			uniform = false
			break
	if uniform:
		c.set_block_raw(bi, first)
	else:
		c.set_block_raw(bi, VoxelDefs.SUBDIV)
		c.micro[bi] = cells
	c.clear_data(ChunkData.CELL_KEY_BASE + bi * 8 + ci)
	_mark_edit(c, bx, by, bz)
	return true


## Turn natural ground into another ground block (grass dying back to dirt,
## a trail packing it) without changing its height: a half-height block
## becomes the new block's half state, or, when it has none, real cells
## (lower 4 the new block). Other blocks are simply replaced.
func set_ground(bx: int, by: int, bz: int, m: int) -> bool:
	if not is_half_block(bx, by, bz):
		return set_block(bx, by, bz, m)
	var hv: int = (BlockRegistry.tables()["half_variant"] as PackedInt32Array)[m] if m >= 0 and m < _half.size() else 0
	if hv != 0:
		return set_block(bx, by, bz, hv)
	var changed := false
	for ci in 4:
		changed = set_micro(bx * 2 + (ci & 1), by * 2, bz * 2 + (ci >> 1), m) or changed
	return changed


func set_block(bx: int, by: int, bz: int, m: int) -> bool:
	# SUBDIV is a marker, never a state: copying a block read with get_block
	# (a half-height or dug block reads as SUBDIV) must use get_block_raw.
	if m == VoxelDefs.SUBDIV or not in_bounds_block(bx, by, bz):
		return false
	var c: ChunkData = chunks[(bx >> 4) + (bz >> 4) * size_chunks.x + (by >> 4) * size_chunks.x * size_chunks.z]
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var idx := c.index_of(m)
	if idx < 0 or c.blocks[bi] == idx:
		return false
	c.set_block_raw(bi, idx)
	# Per-block data belongs to the block that was there.
	c.clear_data(bi)
	for ci in 8:
		c.clear_data(ChunkData.CELL_KEY_BASE + bi * 8 + ci)
	_mark_edit(c, bx, by, bz)
	return true


## Edited blocks since the last call (and clears the log).
func take_edits() -> Array[Vector3i]:
	var out := edit_log
	edit_log = []
	return out


## Edited blocks since PlantSpread last looked (and clears that log).
func take_growth_edits() -> Array[Vector3i]:
	var out := growth_log
	growth_log = []
	return out


# --- per-block data (see ChunkData.data) -------------------------------------
# Values that change with game time but not the look, stored with the game
# hours they were set; readers compute the current value from both. Cleared
# when the block (or cell) is replaced. Gameplay writes go through
# GameAuthority like every other world change.

func _data_target(b: Vector3i, cell: int) -> Array:
	if not in_bounds_block(b.x, b.y, b.z):
		return []
	var c := chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4))
	var bi := (b.x & 15) + (b.z & 15) * 16 + (b.y & 15) * 256
	return [c, bi if cell < 0 else ChunkData.CELL_KEY_BASE + bi * 8 + cell]


## Set a value on block b (cell = -1) or on one of its cells (0..7).
func set_block_data(b: Vector3i, name: String, value, hours: float, cell := -1) -> bool:
	var t := _data_target(b, cell)
	if t.is_empty():
		return false
	(t[0] as ChunkData).set_data(t[1], name, value, hours)
	if net_track:
		net_dirty[(t[0] as ChunkData).coord] = true
	return true


## [value, game hours when set], or [] when unset.
func get_block_data(b: Vector3i, name: String, cell := -1) -> Array:
	var t := _data_target(b, cell)
	if t.is_empty():
		return []
	return (t[0] as ChunkData).get_data(t[1], name)


func _mark_edit(c: ChunkData, bx: int, by: int, bz: int) -> void:
	if log_edits:
		edit_log.append(Vector3i(bx, by, bz))
		growth_log.append(Vector3i(bx, by, bz))
	if net_track:
		net_dirty[c.coord] = true
	c.modified = true
	c.version += 1
	edit_count += 1
	_dirty[c.coord] = true
	var lx := bx & 15
	var ly := by & 15
	var lz := bz & 15
	if lx == 0: _dirty_neighbor(c.coord + Vector3i(-1, 0, 0))
	if lx == 15: _dirty_neighbor(c.coord + Vector3i(1, 0, 0))
	if ly == 0: _dirty_neighbor(c.coord + Vector3i(0, -1, 0))
	if ly == 15: _dirty_neighbor(c.coord + Vector3i(0, 1, 0))
	if lz == 0: _dirty_neighbor(c.coord + Vector3i(0, 0, -1))
	if lz == 15: _dirty_neighbor(c.coord + Vector3i(0, 0, 1))


func _dirty_neighbor(cc: Vector3i) -> void:
	var n := chunk_at(cc)
	if n != null:
		n.version += 1
		_dirty[cc] = true


func mark_all_dirty() -> void:
	for c in chunks:
		c.version += 1
		_dirty[c.coord] = true


func pop_dirty() -> Array:
	var out := _dirty.keys()
	_dirty.clear()
	return out


## Highest y whose micro column at (mx, mz) is solid, in metres (top surface).
func ground_height_at(x: float, z: float, from_y: float) -> float:
	var mx := floori(x * 2.0)
	var mz := floori(z * 2.0)
	var my := floori(from_y * 2.0)
	while my >= 0:
		if _solid[get_micro(mx, my, mz)] == 1:
			return (my + 1) * 0.5
		my -= 1
	return 0.0


func surface_block_y(bx: int, bz: int) -> int:
	for y in range(size_blocks.y - 1, -1, -1):
		var m := get_block(bx, y, bz)
		if m == VoxelDefs.SUBDIV or _solid[m] == 1:
			return y
	return 0


## Snapshot used by the mesher thread. Block arrays are shared, not copied
## (GDScript packed arrays are references): an edit during meshing bumps the
## chunk version and the stale result is dropped. Palettes are copied, since
## adding an entry can reallocate one. Block tables come from BlockRegistry.
func snapshot_for_mesh(cc: Vector3i) -> Dictionary:
	var c := chunk_at(cc)
	# Copies, not references: packed arrays are shared by reference, so a block
	# edited on the main thread while a worker meshes would otherwise change
	# under it (a SUBDIV byte with no cells in the copied micro, a crash).
	var snap := {"coord": cc, "version": c.version, "center": c.blocks.duplicate(), "micro": c.micro.duplicate(true),
		"palette": c.palette.duplicate()}
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	var nb := []
	var nm := []
	var np := []
	for d in dirs:
		var n := chunk_at(cc + d)
		if n == null:
			nb.append(null)
			nm.append({})
			np.append(PackedInt32Array())
		else:
			nb.append(n.blocks.duplicate())
			nm.append(n.micro.duplicate(true))
			np.append(n.palette.duplicate())
	snap["nblocks"] = nb
	snap["nmicro"] = nm
	snap["npalette"] = np
	var t := BlockRegistry.tables()
	snap["solid"] = t["solid"]
	snap["colors"] = t["colors"]
	snap["side_as"] = t["side_as"]
	snap["shape"] = t["shape"]
	snap["half_base"] = t["half_base"]
	snap["box_first"] = t["box_first"]
	snap["box_count"] = t["box_count"]
	snap["boxes"] = t["boxes"]
	snap["slope_first"] = t["slope_first"]
	snap["slope_count"] = t["slope_count"]
	snap["slopes"] = t["slopes"]
	snap["quad_first"] = t["quad_first"]
	snap["quad_count"] = t["quad_count"]
	snap["quads"] = t["quads"]
	snap["below_world"] = cc.y == 0
	snap["tex"] = BlockTextures.mesh_table()   # read-only on the worker thread
	return snap


## True when the chunk and all six neighbours are solid or the chunk is empty:
## nothing to draw.
func chunk_needs_mesh(cc: Vector3i) -> bool:
	var c := chunk_at(cc)
	if c.is_all_air():
		return false
	if not c.is_all_opaque():
		return true
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var n := chunk_at(cc + d)
		if n == null:
			if d.y == -1:
				continue   # bedrock below the world
			return true
		if not n.is_all_opaque():
			return true
	return false


func checksum() -> int:
	var h := 0
	for c in chunks:
		if c.modified:
			var keys := c.micro.keys()
			keys.sort()
			var parts := [h, c.coord, c.blocks, c.palette, c.data]
			for k in keys:
				parts.append(k)
				parts.append(c.micro[k])
			h = hash(parts)
	return h
