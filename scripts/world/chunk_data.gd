class_name ChunkData
extends RefCounted
## One 16x16x16-block chunk. Full blocks live in `blocks` (one byte each).
## A block that has been chipped is stored as SUBDIV in `blocks`, and its
## 8 cells (0.5 m) live in `micro[block_index]`. Untouched terrain therefore
## costs one byte per block; only edited blocks pay for micro detail.

var coord: Vector3i
var blocks := PackedByteArray()
var micro := {}            # int block index -> PackedByteArray(8)
var modified := false      # differs from the generator output (saved)
var version := 0           # bumped on every edit (stale mesh results are dropped)
var non_air := 0           # blocks that are not AIR
var opaque_full := 0       # full opaque blocks (not water, not subdivided)


func _init(c: Vector3i = Vector3i.ZERO) -> void:
	coord = c
	blocks.resize(VoxelDefs.CHUNK_VOLUME)


func is_all_air() -> bool:
	return non_air == 0


func is_all_opaque() -> bool:
	return opaque_full == VoxelDefs.CHUNK_VOLUME


func recount() -> void:
	non_air = 0
	opaque_full = 0
	for i in VoxelDefs.CHUNK_VOLUME:
		var m: int = blocks[i]
		if m != VoxelDefs.AIR:
			non_air += 1
			if m != VoxelDefs.SUBDIV and VoxelDefs.SOLID[m] == 1:
				opaque_full += 1


func set_block_raw(i: int, m: int) -> void:
	var old: int = blocks[i]
	if old == m:
		return
	if old != VoxelDefs.AIR:
		non_air -= 1
		if old != VoxelDefs.SUBDIV and VoxelDefs.SOLID[old] == 1:
			opaque_full -= 1
	if m != VoxelDefs.AIR:
		non_air += 1
		if m != VoxelDefs.SUBDIV and VoxelDefs.SOLID[m] == 1:
			opaque_full += 1
	blocks[i] = m
	if m != VoxelDefs.SUBDIV:
		micro.erase(i)


func to_save() -> Dictionary:
	return {"blocks": blocks, "micro": micro.duplicate()}


func from_save(d: Dictionary) -> void:
	blocks = d["blocks"]
	micro = (d["micro"] as Dictionary).duplicate()
	modified = true
	version += 1
	recount()
