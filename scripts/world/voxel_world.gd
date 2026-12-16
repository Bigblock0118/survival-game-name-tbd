class_name VoxelWorld
extends Node
## Authoritative voxel storage. Gameplay never writes here directly: it goes
## through GameAuthority, which validates and then calls set_micro/set_block.
## Coordinates: block (1 m) and cell ("micro", 0.5 m = block * 2 + local cell).

const SIZE_CHUNKS := Vector3i(32, 8, 32)   # 512 x 128 x 512 blocks (world generation phase 1)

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
## Springs where streams rise (water surface position), from the generator.
var springs := PackedVector3Array()
var generated_entities: Array = []       # entity dictionaries produced by the generator
var gen_stats := {}
## Blocks edited since the authority last looked (water flow reacts to them).
## Only logged while `log_edits` is on, so generation and loading add nothing.
var log_edits := false
var edit_log: Array[Vector3i] = []
var _dirty := {}


func generate(p_seed: int, threaded := true) -> void:
	world_seed = p_seed
	chunks.clear()
	for cy in size_chunks.y:
		for cz in size_chunks.z:
			for cx in size_chunks.x:
				chunks.append(ChunkData.new(Vector3i(cx, cy, cz)))
	var gen := WorldGenerator.new(self, p_seed)
	gen.run(threaded)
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
			for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var cc: Vector3i = Vector3i(col.x, cy, col.y) + d
				var c := chunk_at(cc)
				if c != null:
					c.version += 1
					_dirty[cc] = true


func chunk_at(c: Vector3i) -> ChunkData:
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= size_chunks.x or c.y >= size_chunks.y or c.z >= size_chunks.z:
		return null
	return chunks[c.x + c.z * size_chunks.x + c.y * size_chunks.x * size_chunks.z]


func in_bounds_block(x: int, y: int, z: int) -> bool:
	return x >= 0 and y >= 0 and z >= 0 and x < size_blocks.x and y < size_blocks.y and z < size_blocks.z


## Block material, or SUBDIV. Below the world is bedrock, outside is air.
func get_block(x: int, y: int, z: int) -> int:
	if y < 0:
		return VoxelDefs.BEDROCK
	if not in_bounds_block(x, y, z):
		return VoxelDefs.AIR
	var c: ChunkData = chunks[(x >> 4) + (z >> 4) * size_chunks.x + (y >> 4) * size_chunks.x * size_chunks.z]
	return c.blocks[(x & 15) + (z & 15) * 16 + (y & 15) * 256]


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
	var m: int = c.blocks[bi]
	if m != VoxelDefs.SUBDIV:
		return m
	return (c.micro[bi] as PackedByteArray)[(mx & 1) + (mz & 1) * 2 + (my & 1) * 4]


## Movement solidity. Outside the map edges counts as solid (invisible wall).
func is_solid_micro(mx: int, my: int, mz: int) -> bool:
	var bx := mx >> 1
	var bz := mz >> 1
	if bx < 0 or bz < 0 or bx >= size_blocks.x or bz >= size_blocks.z:
		return true
	if (my >> 1) >= size_blocks.y:
		return false
	var m := get_micro(mx, my, mz)
	return VoxelDefs.SOLID[m] == 1


## Cells of a block as 8 bytes (a full block is expanded).
func get_cells(bx: int, by: int, bz: int) -> PackedByteArray:
	var m := get_block(bx, by, bz)
	if m != VoxelDefs.SUBDIV:
		return VoxelDefs.make_cells(m)
	var c := chunk_at(Vector3i(bx >> 4, by >> 4, bz >> 4))
	return c.micro[(bx & 15) + (bz & 15) * 16 + (by & 15) * 256]


func set_micro(mx: int, my: int, mz: int, m: int) -> bool:
	var bx := mx >> 1
	var by := my >> 1
	var bz := mz >> 1
	if not in_bounds_block(bx, by, bz):
		return false
	var c: ChunkData = chunks[(bx >> 4) + (bz >> 4) * size_chunks.x + (by >> 4) * size_chunks.x * size_chunks.z]
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	var cur: int = c.blocks[bi]
	var cells: PackedByteArray
	if cur == VoxelDefs.SUBDIV:
		cells = c.micro[bi]
	else:
		if cur == m:
			return false
		cells = VoxelDefs.make_cells(cur)
	var ci := (mx & 1) + (mz & 1) * 2 + (my & 1) * 4
	if cells[ci] == m:
		return false
	cells[ci] = m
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
	_mark_edit(c, bx, by, bz)
	return true


func set_block(bx: int, by: int, bz: int, m: int) -> bool:
	if not in_bounds_block(bx, by, bz):
		return false
	var c: ChunkData = chunks[(bx >> 4) + (bz >> 4) * size_chunks.x + (by >> 4) * size_chunks.x * size_chunks.z]
	var bi := (bx & 15) + (bz & 15) * 16 + (by & 15) * 256
	if c.blocks[bi] == m:
		return false
	c.set_block_raw(bi, m)
	_mark_edit(c, bx, by, bz)
	return true


## Edited blocks since the last call (and clears the log).
func take_edits() -> Array[Vector3i]:
	var out := edit_log
	edit_log = []
	return out


func _mark_edit(c: ChunkData, bx: int, by: int, bz: int) -> void:
	if log_edits:
		edit_log.append(Vector3i(bx, by, bz))
	c.modified = true
	c.version += 1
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
		if VoxelDefs.SOLID[get_micro(mx, my, mz)] == 1:
			return (my + 1) * 0.5
		my -= 1
	return 0.0


func surface_block_y(bx: int, bz: int) -> int:
	for y in range(size_blocks.y - 1, -1, -1):
		var m := get_block(bx, y, bz)
		if m == VoxelDefs.SUBDIV or VoxelDefs.SOLID[m] == 1:
			return y
	return 0


## Snapshot used by the mesher thread. Packed arrays are copy-on-write, so
## later edits on the main thread never touch the data the worker reads.
func snapshot_for_mesh(cc: Vector3i) -> Dictionary:
	var c := chunk_at(cc)
	var snap := {"coord": cc, "version": c.version, "center": c.blocks, "micro": c.micro.duplicate()}
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	var nb := []
	var nm := []
	for d in dirs:
		var n := chunk_at(cc + d)
		if n == null:
			nb.append(null)
			nm.append({})
		else:
			nb.append(n.blocks)
			nm.append(n.micro.duplicate())
	snap["nblocks"] = nb
	snap["nmicro"] = nm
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
			var parts := [h, c.coord, c.blocks]
			for k in keys:
				parts.append(k)
				parts.append(c.micro[k])
			h = hash(parts)
	return h
