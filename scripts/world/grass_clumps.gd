class_name GrassClumps
extends RefCounted
## Tall grass clumps spread over their block (asked for by Block, 2026-12-20:
## "tall grass needs to spread more across a block, not be so tightly
## grouped"). Block's voxel clumps (question 702) each rise from one narrow
## base in the middle of the block, so a meadow read as a grid of tufts with
## bare ground between. `spread` rebuilds a clump's cells as a few smaller
## tufts set apart over the block, each its own height and turned its own
## way, from the same cells (about as many triangles, so no extra drawing).
## Settings are data/plants.json tall_grass "clump_spread". TallGrassView builds
## its clump meshes, and their lighter copies, from these cells.


## The cells (Vector3i -> Color) of a clump split into a few pieces by the
## direction each cell lies in from the clump's middle ("tufts": a count, or
## [fewest, most] picked by `salt`), the pieces of uneven widths. Each piece
## is drawn in (its lean cut to "narrow"), turned by quarter turns, made its
## own height (one of "heights"), and set out from the middle in its own
## direction by its own distance (between "reach_min_m" and "reach_m"), the
## whole layout pushed off to one side by up to "shift_m", so tufts bunch
## on one side and leave gaps on another instead of sitting evenly round
## the middle (Block, 2026-12-20: "the placement is too uniform"). A piece
## is pulled back toward the middle until all of it lies within "within_m"
## of the middle, so a clump turned any way stays inside its block. `v`: the
## cell size in metres; `salt` picks the counts, widths, turns, heights and
## directions, so each clump shape is spread its own way. The same cells
## come back when there would be fewer than 2 tufts.
static func spread(cells: Dictionary, v: float, salt: int, cfg: Dictionary) -> Dictionary:
	var n := _count(cfg.get("tufts", 1), salt)
	if n < 2 or cells.is_empty():
		return cells
	var heights: Array = cfg.get("heights", [1.0])
	var narrow := float(cfg.get("narrow", 1.0))
	var reach := float(cfg.get("reach_m", 0.0)) / v
	var reach_min := minf(reach, float(cfg.get("reach_min_m", cfg.get("reach_m", 0.0))) / v)
	var within := float(cfg.get("within_m", 0.45)) / v
	var shift_a := _hash(salt, 3) * TAU
	var shift := Vector2(cos(shift_a), sin(shift_a)) * float(cfg.get("shift_m", 0.0)) / v * (0.5 + 0.5 * _hash(salt, 4))
	var a0 := _hash(salt, 1) * TAU
	# Uneven piece widths: each piece's share of the circle, from a0 on.
	var edges: Array[float] = [0.0]
	var total := 0.0
	for i in n:
		total += 0.45 + _hash(salt, 30 + i)
		edges.append(total)
	for i in edges.size():
		edges[i] = edges[i] / total * TAU
	var pieces: Array = []   # per tuft: [Vector3i -> Color]
	for i in n:
		pieces.append({})
	for k: Vector3i in cells:
		var ang := fposmod(atan2(float(k.z) + 0.5, float(k.x) + 0.5) - a0, TAU)
		var i := 0
		while i < n - 1 and ang >= edges[i + 1]:
			i += 1
		(pieces[i] as Dictionary)[k] = cells[k]
	var out := {}
	for i in n:
		var piece: Dictionary = pieces[i]
		if piece.is_empty():
			continue
		var f := float(heights[(i + int(_hash(salt, 2) * 97.0)) % heights.size()])
		var turn := int(_hash(salt, 10 + i) * 4.0)
		var dir_a := a0 + lerpf(edges[i], edges[i + 1], 0.2 + _hash(salt, 20 + i) * 0.6)
		var target := Vector2(cos(dir_a), sin(dir_a)) * lerpf(reach_min, reach, _hash(salt, 40 + i)) + shift
		var shaped := _shape(piece, f, narrow, turn)
		var t := 1.0
		while true:
			var off := Vector2i(roundi(target.x * t), roundi(target.y * t))
			if _radius(shaped, off) <= within or t <= 0.0:
				for k: Vector3i in shaped:
					out[Vector3i(k.x + off.x, k.y, k.z + off.y)] = shaped[k]
				break
			t = maxf(0.0, t - 0.05)
	return out


## How many tufts: `c` itself, or between c[0] and c[1] picked by `salt`.
static func _count(c, salt: int) -> int:
	if c is Array:
		var lo := int((c as Array)[0])
		var hi := int((c as Array)[-1])
		return lo + mini(hi - lo, int(_hash(salt, 5) * float(hi - lo + 1)))
	return int(c)


## Piece `cells` drawn in by `narrow` about the clump's middle, turned by
## `turn` quarter turns, and stretched or shrunk upward by `f`: each cell
## covers the rows its own row reaches at that height, so no gaps open.
static func _shape(cells: Dictionary, f: float, narrow: float, turn: int) -> Dictionary:
	var out := {}
	for k: Vector3i in cells:
		var x := roundi((float(k.x) + 0.5) * narrow - 0.5)
		var z := roundi((float(k.z) + 0.5) * narrow - 0.5)
		for t in turn:
			var was := x
			x = -z - 1
			z = was
		var y0 := floori(float(k.y) * f)
		var y1 := maxi(y0, ceili(float(k.y + 1) * f) - 1)
		for y in range(y0, y1 + 1):
			out[Vector3i(x, y, z)] = cells[k]
	return out


## The furthest any cell of `cells` moved by `off` lies from the clump's
## middle, in cells (its outer corner).
static func _radius(cells: Dictionary, off: Vector2i) -> float:
	var r := 0.0
	for k: Vector3i in cells:
		var x := float(k.x + off.x)
		var z := float(k.z + off.y)
		var fx := maxf(absf(x), absf(x + 1.0))
		var fz := maxf(absf(z), absf(z + 1.0))
		r = maxf(r, sqrt(fx * fx + fz * fz))
	return r


## The furthest a clump's cells reach from its middle, in metres (outer
## corners), for the smoke test and the view's limits.
static func reach_of(cells: Dictionary, v: float) -> float:
	return _radius(cells, Vector2i.ZERO) * v


static func _hash(salt: int, k: int) -> float:
	return WorldGenerator.hash3(salt, k, 907, 20261220)
