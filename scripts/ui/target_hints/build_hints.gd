class_name BuildHints
extends RefCounted
## Target box lines that tell a builder whether what stands will keep standing
## (the building review's round 2, Block chose option B on question 95101,
## 2026-12-27): a placed beam or rafter says how much of its span it uses.
## Read only; nothing here changes a rule (`Beams.why_not` decides).

## At or above this share of its span a run is "near its limit".
const NEAR := 0.8
## Whole blocks a builder lays (not the ground): taking one down can bring what it holds up down too.
const PLACED_SOLIDS := ["cut_dirt", "cut_sod", "packed_earth"]


## The line for the block `b` (state `bm`): "" unless it is part of a beam or
## rafter run.
static func run_line(a: GameAuthority, bm: int, b: Vector3i) -> String:
	if not (VoxelDefs.is_shape(bm) and Beams.is_run_state(bm)):
		return ""
	var id := Beams.id_at(a.world, b)
	if not a.beams.has(id):
		return ""
	var rec: Dictionary = a.beams[id]
	var limit := float(rec.get("limit_m", 0.0))
	if limit <= 0.0:
		return ""
	var share := float(rec["span_m"]) / limit
	var word := "held well" if share < NEAR else ("near its limit: don't load it more" if share <= 1.0 else "over its limit")
	return "%s\n%s" % [Beams.describe(a, b), word.substr(0, 1).to_upper() + word.substr(1)]


## What taking the piece at block b (state bm) down would bring down with it
## ("" for ground, or when nothing else falls). Worked out once for each piece
## and world edit, then kept, so aiming at it again costs nothing.
static func fall_line(a: GameAuthority, bm: int, b: Vector3i) -> String:
	if not (VoxelDefs.is_shape(bm) or VoxelDefs.carries(bm) or PLACED_SOLIDS.has(BlockRegistry.type_name(bm))):
		return ""
	return WhatIf.cached_line(a, b)
