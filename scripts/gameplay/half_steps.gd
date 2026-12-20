class_name HalfSteps
extends RefCounted
## Building on half-height steps (Block, 2026-12-20: "all blocks and building
## pieces should be placeable on half blocks where it logically makes sense";
## this changes his question 191 answer, levelling by hand first).
##
## A step is a block whose upper half is open over solid ground in its lower
## half: a half-height ground block, a river or pond bed half under water, or
## a block dug down to half height (VoxelWorld.is_step).
##
## - Pieces (Shapes) aimed at a step go into the block above it and stand on
##   the step: a post, pole, wall panel, door, hurdle, fence or chimney
##   reaches 0.5 m further down to it, and a bed, mat, slab or paving lies on
##   it 0.5 m lower, and a door keeps its 2 m over a threshold you step over
##   (Block, 2026-12-20) (BlockRegistry `step` and `sill` tables, `on_step`
##   in blocks.json).
##   Their tops stay on the 1 m grid, so beams, roofs and walls above still
##   line up. Nothing is stored: the world says it, so filling the step up
##   or digging it out changes how the piece stands or lets it fall
##   (VoxelWorld.step_drop, piece_boxes; the mesher and PieceModels draw it,
##   collision and aiming follow it).
## - A whole block (cut sod, dirt) aimed at a dry half-height ground block is
##   set into the step, level with the whole ground beside it.
## - Refused: a two-block piece (a bed) with one end over a step and the other
##   on whole ground; tilling a half block (question 190); roofs, beams and
##   caps rest on frames and don't reach down.
## The authority's request_place forwards to Shapes and Digging, which ask here.


## The block a piece aimed at `target` (a voxel hit) goes into: the block in
## front of the aimed face, or the block above it when that is a step's open
## upper half (aiming at a step's top, or into its upper half from the side).
static func piece_block(world: VoxelWorld, target: Dictionary) -> Vector3i:
	var c: Vector3i = target["micro"] + target["normal"]
	var b := GameAuthority.block_of(c)
	if (c.y & 1) == 1 and world.in_bounds_block(b.x, b.y, b.z) and world.is_step(b.x, b.y, b.z):
		return b + Vector3i.UP
	return b


## Is a whole block aimed at `target` set into a step: the block in front of
## the aimed face is a dry half-height ground block (natural ground or rock)
## and the aim is into its open upper half (its top, or from the side)?
static func sets_in(world: VoxelWorld, target: Dictionary) -> bool:
	var c: Vector3i = target["micro"] + target["normal"]
	var b := GameAuthority.block_of(c)
	return (c.y & 1) == 1 and world.is_half_block(b.x, b.y, b.z) and not world.is_wet_half(b.x, b.y, b.z)


## Does piece state s at block b stand on a step under it (reaching down to
## it or lying on it)?
static func on_step(world: VoxelWorld, b: Vector3i, s: int) -> bool:
	return world.step_drop(b.x, b.y, b.z, s) > 0.0


## The bedding (or other piece) block a body at `pos` is on: the block at its
## feet, or the block above when the feet are in a step's open upper half
## under a piece lying on the step.
static func piece_at_feet(world: VoxelWorld, pos: Vector3) -> Vector3i:
	var b := Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))
	if not VoxelDefs.is_shape(world.get_block(b.x, b.y, b.z)):
		var pv := world.piece_over_step(b.x, b.y, b.z)
		if not pv.is_empty():
			return pv[0]
	return b
