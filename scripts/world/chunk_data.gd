class_name ChunkData
extends RefCounted
## One 16x16x16-block chunk. Full blocks live in `blocks` (one byte each).
## A block that has been chipped is stored as SUBDIV in `blocks`, and its
## 8 cells (0.5 m) live in `micro[block_index]`. Untouched terrain therefore
## costs one byte per block; only edited blocks pay for micro detail.
##
## Bytes are indices into the chunk's `palette` of 16-bit block states
## (BlockRegistry). Every chunk starts with the shared identity palette
## (index i = state i for the first states), so the generator writes those
## state ids as raw bytes; any later state the generator writes gets the next
## byte of the chunk's own list (`gen_extra`, made on the worker), and a state
## placed later gets a palette entry when first placed. 255 stays the
## subdivided marker, so a chunk holds up to 255 different states.
## Uniform chunks (all air, all one stone) share one array (VoxelWorld).
## GDScript packed arrays are shared by reference, not copied on write, so a
## chunk copies a shared array (`blocks_shared`, the identity palette) before
## its first write.
##
## `data` is the sparse per-block data layer: values that change with game
## time but not the look (moisture, fertility, growth) and links to bigger
## objects (a beam's ID), stored with the game time they were set.

const SUBDIV := 255
const CELL_KEY_BASE := 4096   # data keys: block index, or CELL_KEY_BASE + block index * 8 + cell

var coord: Vector3i
var blocks := PackedByteArray()
var micro := {}            # int block index -> PackedByteArray(8) of palette indices
var palette := PackedInt32Array()   # palette index -> block state
var identity := 0          # leading palette entries with index == state
var data := {}             # int key -> {name: [value, game_hours]}
var modified := false      # differs from the generator output (saved)
var version := 0           # bumped on every edit (stale mesh results are dropped)
var non_air := 0           # blocks that are not AIR
var opaque_full := 0       # full opaque blocks (not water, not subdivided)
var blocks_shared := false # `blocks` is shared with other chunks: copy before writing
## Not generated yet (world generation phase 2): `blocks` is the shared air
## array until VoxelWorld fills the chunk's column from the generator, which
## it does the first time anything reads or writes the column.
var pending := false
## The states past the identity palette that the generator wrote into this
## chunk, in byte order (byte IDENTITY_MAX + i is gen_extra[i]). Set by the
## fill worker; VoxelWorld appends them to the identity palette when it
## finishes the fill, and clears it.
var gen_extra := PackedInt32Array()
var _lookup := {}          # block state -> palette index, for entries past the identity prefix
var _palette_shared := true


func _init(c: Vector3i = Vector3i.ZERO, shared_air := PackedByteArray()) -> void:
	coord = c
	if shared_air.is_empty():
		blocks.resize(VoxelDefs.CHUNK_VOLUME)
	else:
		# A chunk waiting for the generator: share the world's air array.
		blocks = shared_air
		blocks_shared = true
		pending = true
	reset_palette(BlockRegistry.tables()["identity"])


## Start over with `ident` as the palette (index i = state ident[i]). Bytes are
## not touched: use this only when they are rewritten to match.
func reset_palette(ident: PackedInt32Array) -> void:
	palette = ident
	_palette_shared = true
	identity = 0
	while identity < ident.size() and ident[identity] == identity:
		identity += 1
	_lookup.clear()
	for i in range(identity, ident.size()):
		_lookup[ident[i]] = i


## True while the palette is still `ident` as `reset_palette` set it, with
## nothing added: resetting it again would change nothing.
func has_palette(ident: PackedInt32Array) -> bool:
	return _palette_shared and identity == ident.size() and palette.size() == identity and _lookup.is_empty()


func is_all_air() -> bool:
	return non_air == 0


func is_all_opaque() -> bool:
	return opaque_full == VoxelDefs.CHUNK_VOLUME


## Block state for a palette index (SUBDIV stays SUBDIV).
func state(idx: int) -> int:
	return SUBDIV if idx == SUBDIV else palette[idx]


func state_at(i: int) -> int:
	return state(blocks[i])


## Palette index for a block state, adding an entry when needed. -1 when the
## palette is full even after dropping unused entries.
func index_of(s: int) -> int:
	if s < identity:
		return s
	var idx: int = _lookup.get(s, -1)
	if idx >= 0:
		return idx
	if palette.size() >= SUBDIV:
		compact()
		if palette.size() >= SUBDIV:
			push_error("ChunkData %s: palette full (255 block states)" % coord)
			return -1
	idx = palette.size()
	if _palette_shared:
		palette = palette.duplicate()
		_palette_shared = false
	palette.append(s)
	_lookup[s] = idx
	return idx


func recount() -> void:
	non_air = 0
	opaque_full = 0
	var solid := VoxelDefs.solid_table()
	for i in VoxelDefs.CHUNK_VOLUME:
		var b: int = blocks[i]
		if b == SUBDIV:
			non_air += 1
			continue
		var s: int = palette[b]
		if s != VoxelDefs.AIR:
			non_air += 1
			if solid[s] == 1:
				opaque_full += 1


## Set block i to palette index idx (or SUBDIV), keeping the counts.
func set_block_raw(i: int, idx: int) -> void:
	var old: int = blocks[i]
	if old == idx:
		return
	var solid := VoxelDefs.solid_table()
	var os := state(old)
	var ns := state(idx)
	if os != VoxelDefs.AIR:
		non_air -= 1
		if os != SUBDIV and solid[os] == 1:
			opaque_full -= 1
	if ns != VoxelDefs.AIR:
		non_air += 1
		if ns != SUBDIV and solid[ns] == 1:
			opaque_full += 1
	if blocks_shared:
		blocks = blocks.duplicate()
		blocks_shared = false
	blocks[i] = idx
	if idx != SUBDIV:
		micro.erase(i)


## Set block i to a block state. False when the palette is full.
func set_state(i: int, s: int) -> bool:
	var idx := index_of(s)
	if idx < 0:
		return false
	set_block_raw(i, idx)
	return true


## Drop palette entries past the identity prefix that no block or cell uses,
## renumbering the bytes. Returns how many entries were freed.
func compact() -> int:
	if palette.size() <= identity:
		return 0
	var used := PackedByteArray()
	used.resize(256)
	for b in blocks:
		used[b] = 1
	for k in micro:
		for b in micro[k]:
			used[b] = 1
	var remap := PackedInt32Array()
	remap.resize(256)
	var np := palette.slice(0, identity)
	for i in identity:
		remap[i] = i
	remap[SUBDIV] = SUBDIV
	for i in range(identity, palette.size()):
		if used[i] == 1:
			remap[i] = np.size()
			np.append(palette[i])
	var freed := palette.size() - np.size()
	if freed == 0:
		return 0
	_reencode(remap)
	reset_palette(np)
	_palette_shared = false
	return freed


## Rewrite every byte through remap (old index -> new index).
func _reencode(remap: PackedInt32Array) -> void:
	if blocks_shared:
		blocks = blocks.duplicate()
		blocks_shared = false
	for i in VoxelDefs.CHUNK_VOLUME:
		blocks[i] = remap[blocks[i]]
	for k in micro:
		var cells: PackedByteArray = micro[k]
		for ci in 8:
			cells[ci] = remap[cells[ci]]
		micro[k] = cells


## Re-encode the chunk with another palette (states kept). Used by tests to
## check that nothing depends on the identity palette.
func use_palette(p: PackedInt32Array) -> void:
	var states := PackedInt32Array()
	states.resize(palette.size())
	for i in palette.size():
		states[i] = palette[i]
	reset_palette(p)
	var remap := PackedInt32Array()
	remap.resize(256)
	remap[SUBDIV] = SUBDIV
	for i in states.size():
		remap[i] = index_of(states[i])
	_reencode(remap)


# --- per-block data ------------------------------------------------------------

func set_data(key: int, name: String, value, hours: float) -> void:
	var d: Dictionary = data.get(key, {})
	d[name] = [value, hours]
	data[key] = d
	modified = true


## [value, game hours when set], or [] when unset.
func get_data(key: int, name: String) -> Array:
	return (data.get(key, {}) as Dictionary).get(name, [])


func clear_data(key: int) -> void:
	if data.erase(key):
		modified = true


# --- saves ---------------------------------------------------------------------

## The palette is saved as state names, so saves survive new block types and
## reordering in data/blocks.json.
func to_save() -> Dictionary:
	var names := PackedStringArray()
	for s in palette:
		names.append(BlockRegistry.state_name(s))
	return {"blocks": blocks, "micro": micro.duplicate(true), "palette": names, "data": data.duplicate(true)}


## Load a saved chunk. Returns the saved state names this game doesn't know
## (those blocks become the "unknown" placeholder).
func from_save(d: Dictionary) -> PackedStringArray:
	blocks = (d["blocks"] as PackedByteArray).duplicate()
	blocks_shared = false
	micro = (d["micro"] as Dictionary).duplicate(true)
	data = (d.get("data", {}) as Dictionary).duplicate(true)
	var unknown := PackedStringArray()
	var names: PackedStringArray = d["palette"]
	var states := PackedInt32Array()
	var ident: PackedInt32Array = BlockRegistry.tables()["identity"]
	var same := names.size() <= ident.size()
	for i in names.size():
		var s := BlockRegistry.id_of_saved(names[i])
		if s < 0:
			if not unknown.has(names[i]):
				unknown.append(names[i])
			s = int(BlockRegistry.tables()["unknown"])
		states.append(s)
		if s != i:
			same = false
	reset_palette(ident)
	if not same:
		var remap := PackedInt32Array()
		remap.resize(256)
		remap[SUBDIV] = SUBDIV
		for i in states.size():
			remap[i] = maxi(index_of(states[i]), 0)
		_reencode(remap)
	modified = true
	version += 1
	recount()
	return unknown
