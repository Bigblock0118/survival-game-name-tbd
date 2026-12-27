class_name WhatIfWorld
extends VoxelWorld
## A read-only view of a VoxelWorld with some blocks taken away (WhatIf). It
## owns no chunks: every read goes to `base`, except that a block in `gone`
## reads as air with no data. Writing to it is never done.

var base: VoxelWorld
var gone := {}   # Vector3i block -> true


func _init(of: VoxelWorld = null) -> void:
	base = of
	if of != null:
		size_blocks = of.size_blocks


func get_block(x: int, y: int, z: int) -> int:
	if not gone.is_empty() and gone.has(Vector3i(x, y, z)):
		return VoxelDefs.AIR
	return base.get_block(x, y, z)


func get_block_raw(x: int, y: int, z: int) -> int:
	if not gone.is_empty() and gone.has(Vector3i(x, y, z)):
		return VoxelDefs.AIR
	return base.get_block_raw(x, y, z)


func get_block_data(b: Vector3i, name: String, cell := -1) -> Array:
	if gone.has(b):
		return []
	return base.get_block_data(b, name, cell)


func get_cells(bx: int, by: int, bz: int) -> PackedInt32Array:
	return base.get_cells(bx, by, bz)


func in_bounds_block(x: int, y: int, z: int) -> bool:
	return base.in_bounds_block(x, y, z)


func in_map_xz(x: int, z: int) -> bool:
	return base.in_map_xz(x, z)


func is_step(x: int, y: int, z: int) -> bool:
	return base.is_step(x, y, z)


func is_half_block(x: int, y: int, z: int) -> bool:
	return base.is_half_block(x, y, z)


func is_wet_half(x: int, y: int, z: int) -> bool:
	return base.is_wet_half(x, y, z)


func step_drop(x: int, y: int, z: int, m: int) -> float:
	if m < 0 or y <= 0 or not base.is_step(x, y - 1, z):
		return 0.0
	return base.step_drop(x, y, z, m)


func get_micro(mx: int, my: int, mz: int) -> int:
	if not gone.is_empty() and gone.has(Vector3i(mx >> 1, my >> 1, mz >> 1)):
		return VoxelDefs.AIR
	return base.get_micro(mx, my, mz)


func is_solid_micro(mx: int, my: int, mz: int) -> bool:
	return VoxelDefs.solid(get_micro(mx, my, mz))
