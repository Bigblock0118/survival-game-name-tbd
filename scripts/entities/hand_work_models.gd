class_name HandWorkModels
extends RefCounted
## Weaving and coil pots worked on the piece where it lies, without the
## crafting window (Block, 2026-12-20, questions 781 and 782). Looks and aim
## only: nothing here reads or changes game state beyond the workpiece passed
## in; the authority decides what a crossing or a coil does
## (request_craft_weave, Workpieces.weave and coil).
##
## A weave lies flat on the ground as a mat: the warp stakes run front to
## back (the grid's rows), the weft is laid across them one crossing at a
## time, over (above the stake) or under (the stake shows on top). Crossings
## are aimed on the mat's plane, like knapping.
##
## A coil pot stands where the clay was laid and grows coil by coil from the
## base up: blocky rings (a twelve-sided prism, so it keeps the voxel look) as
## wide as each coil was laid, with a groove and a dark line under a coil not
## yet smoothed in. The lump of clay still to use lies beside it. Coils are
## aimed on an upright plane through the pot's middle that faces the player:
## how far from the middle the crosshair is says how wide the coil is laid,
## its height says which coil.

const WEAVE_SPAN := 0.6       # the mat's longer side, in metres
const WARP_Y := 0.012         # the warp stakes' middle height
const WARP_T := 0.012         # their thickness
const WEFT_T := 0.008
const COIL_CELL := 0.03       # one cell of a coil row: 3 cm out from the middle
const COIL_ROW := 0.035       # one coil's height
const SIDES := 12             # sides of a coil ring
const LUMP_X := 0.24          # the clay still to use lies this far to the side

const WARP_COL := Color(0.62, 0.62, 0.62)
const WEFT_COL := Color(0.82, 0.82, 0.82)
const WRONG_COL := Color(0.95, 0.42, 0.36)   # a crossing that doesn't match the pattern
const CLAY_COL := Color(0.72, 0.72, 0.72)
const SEAM_COL := Color(0.36, 0.34, 0.33)    # the line under a coil not smoothed in


static func is_weave(e: Dictionary) -> bool:
	return Weaving.is_weave(Crafting.recipe_of(e)) and int(e.get("w", 0)) > 0


static func is_coil(e: Dictionary) -> bool:
	return Coiling.is_coil(Crafting.recipe_of(e)) and int(e.get("w", 0)) > 0


## True for a workpiece worked by hand on the spot (weaving or coiling).
static func handles(e: Dictionary) -> bool:
	return is_weave(e) or is_coil(e)


static func weave_cell(e: Dictionary) -> float:
	return WEAVE_SPAN / float(maxi(int(e["w"]), int(e["h"])))


# --- aim ---------------------------------------------------------------------

## The piece's box in the world, for aiming at it (EntityManager.aabb_of).
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	if is_weave(e):
		var cs := weave_cell(e)
		var hx := maxf(0.25, int(e["w"]) * cs * 0.5 + 0.02)
		var hz := maxf(0.25, int(e["h"]) * cs * 0.5 + cs * 0.3)
		return AABB(p - Vector3(hx, 0, hz), Vector3(hx * 2.0, 0.12, hz * 2.0))
	var r := maxf(0.25, int(e["w"]) * COIL_CELL * 0.5 + 0.02)
	return AABB(p - Vector3(r, 0, r), Vector3(r * 2.0, maxf(0.12, int(e["h"]) * COIL_ROW + 0.03), r * 2.0))


## The horizontal facing of the upright coil plane for a look direction:
## [normal, right] (right is the plane's "x" axis, seen from the player).
static func coil_frame(dir: Vector3) -> Array:
	var n := Vector3(dir.x, 0.0, dir.z)
	if n.length() < 0.001:
		n = Vector3(0, 0, -1)
	n = n.normalized()
	return [n, Vector3(-n.z, 0.0, n.x)]


## The cell under a look ray, or -1: on the mat's plane for a weave, on the
## upright plane facing the player for a coil pot.
static func cell_at(e: Dictionary, origin: Vector3, dir: Vector3) -> int:
	var w := int(e["w"])
	var h := int(e["h"])
	var p: Vector3 = e["pos"]
	if is_weave(e):
		if absf(dir.y) < 0.05:
			return -1
		var cs := weave_cell(e)
		var t := (p.y + WARP_Y - origin.y) / dir.y
		if t <= 0.0:
			return -1
		var hit := origin + dir * t - p
		var x := floori(hit.x / cs + w * 0.5)
		var y := floori(hit.z / cs + h * 0.5)
		return -1 if x < 0 or y < 0 or x >= w or y >= h else y * w + x
	if not is_coil(e):
		return -1
	var fr := coil_frame(dir)
	var n: Vector3 = fr[0]
	var den := dir.dot(n)
	if absf(den) < 0.01:
		return -1
	var t2 := (p - origin).dot(n) / den
	if t2 <= 0.0:
		return -1
	var hit2 := origin + dir * t2 - p
	var x2 := floori(hit2.dot(fr[1]) / COIL_CELL + w * 0.5)
	var k := floori(hit2.y / COIL_ROW)   # coil from the base
	if x2 < 0 or x2 >= w or k < 0 or k >= h:
		return -1
	return (h - 1 - k) * w + x2


## Where the aimed cell is, for sounds and the crosshair: a crossing's middle
## on the mat, or the cell's middle on the upright plane of a pot.
static func cell_center(e: Dictionary, i: int, dir: Vector3) -> Vector3:
	var w := int(e["w"])
	var h := int(e["h"])
	var p: Vector3 = e["pos"]
	if is_weave(e):
		var cs := weave_cell(e)
		return p + Vector3((i % w + 0.5 - w * 0.5) * cs, WARP_Y, (i / w + 0.5 - h * 0.5) * cs)
	var fr := coil_frame(dir)
	var k := h - 1 - i / w
	return p + (fr[1] as Vector3) * ((i % w + 0.5 - w * 0.5) * COIL_CELL) + Vector3(0, (k + 0.5) * COIL_ROW, 0)


## A crossing's box on the mat (for the aimed-crossing highlight).
static func crossing_box(e: Dictionary, i: int) -> AABB:
	var cs := weave_cell(e)
	var c := cell_center(e, i, Vector3.FORWARD)
	return AABB(c - Vector3(cs * 0.5, WARP_Y, cs * 0.5), Vector3(cs, WARP_Y + WARP_T, cs))


# --- highlight lines (pairs of points for a PRIMITIVE_LINES mesh) -----------

## Weave: a dashed frame round the row being worked, and on each crossing of
## it still to weave the pattern's mark: a bar across the stake where the
## weft goes over ("over"), a short mark along the stake where it goes under
## ("under"). With `frame_only`, the mat's whole edge (the pick list's
## preview before anything is chosen for real).
static func weave_lines(e: Dictionary, frame_only := false) -> Dictionary:
	var frame := PackedVector3Array()
	var overs := PackedVector3Array()
	var unders := PackedVector3Array()
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := weave_cell(e)
	var p: Vector3 = e["pos"]
	var lift := WARP_Y + WARP_T + 0.004
	var row := Weaving.current_row(e)
	var y0 := 0
	var y1 := h
	if not frame_only:
		if row < 0:
			return {"row": frame, "over": overs, "under": unders}
		y0 = row
		y1 = row + 1
	var x0 := -w * 0.5 * cs
	var x1 := w * 0.5 * cs
	var z0 := (y0 - h * 0.5) * cs
	var z1 := (y1 - h * 0.5) * cs
	_dashes(frame, p + Vector3(x0, lift, z0), p + Vector3(x1, lift, z0), cs)
	_dashes(frame, p + Vector3(x0, lift, z1), p + Vector3(x1, lift, z1), cs)
	_dashes(frame, p + Vector3(x0, lift, z0), p + Vector3(x0, lift, z1), cs)
	_dashes(frame, p + Vector3(x1, lift, z0), p + Vector3(x1, lift, z1), cs)
	if frame_only:
		return {"row": frame, "over": overs, "under": unders}
	var r := Crafting.recipe_of(e)
	var woven: String = e.get("woven", "")
	for x in w:
		var i := row * w + x
		if i >= woven.length() or woven[i] != " ":
			continue
		var c := p + Vector3((x + 0.5 - w * 0.5) * cs, lift, (row + 0.5 - h * 0.5) * cs)
		if Weaving.target(r, e, i) == "X":
			overs.append_array([c - Vector3(cs * 0.32, 0, 0), c + Vector3(cs * 0.32, 0, 0)])
		else:
			unders.append_array([c - Vector3(0, 0, cs * 0.18), c + Vector3(0, 0, cs * 0.18)])
	return {"row": frame, "over": overs, "under": unders}


## Coil pot: the wall's outline, dashed, on the upright plane facing the
## player (each coil's wanted width, stepping up from the base).
static func coil_outline(e: Dictionary, dir: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r := Crafting.recipe_of(e)
	var h := int(e["h"])
	var fr := coil_frame(dir)
	var right: Vector3 = fr[1]
	var p: Vector3 = e["pos"]
	var prev := -1
	for k in h:
		var half := Coiling.target_half(r, k) * COIL_CELL
		for s: float in [-1.0, 1.0]:
			var a: Vector3 = p + right * (half * s) + Vector3(0, k * COIL_ROW, 0)
			_dashes(out, a, a + Vector3(0, COIL_ROW, 0), COIL_ROW * 0.5)
			if prev >= 0:
				_dashes(out, p + right * (prev * COIL_CELL * s) + Vector3(0, k * COIL_ROW, 0), a, COIL_CELL)
		if k == 0:
			_dashes(out, p - right * half, p + right * half, COIL_CELL)
		prev = Coiling.target_half(r, k)
	var top := Coiling.target_half(r, h - 1) * COIL_CELL
	_dashes(out, p + right * (-top) + Vector3(0, h * COIL_ROW, 0), p + right * (-top + COIL_CELL * 0.9) + Vector3(0, h * COIL_ROW, 0), COIL_CELL)
	_dashes(out, p + right * (top - COIL_CELL * 0.9) + Vector3(0, h * COIL_ROW, 0), p + right * top + Vector3(0, h * COIL_ROW, 0), COIL_CELL)
	return out


## A ring round the pot's middle at coil k's height, `half` cells out: the
## coil a click would lay, or the one to smooth in.
static func coil_ring(e: Dictionary, k: int, half: int, at_top := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var p: Vector3 = e["pos"]
	var rad := maxf(half, 0.5) * COIL_CELL
	var y := (k + (1.0 if at_top else 0.5)) * COIL_ROW
	for s in SIDES * 2:
		var a0 := TAU * s / (SIDES * 2)
		var a1 := TAU * (s + 1) / (SIDES * 2)
		out.append(p + Vector3(cos(a0) * rad, y, sin(a0) * rad))
		out.append(p + Vector3(cos(a1) * rad, y, sin(a1) * rad))
	return out


## A dashed line from a to b, dashes about `step` long.
static func _dashes(out: PackedVector3Array, a: Vector3, b: Vector3, step: float) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / maxf(step, 0.001)))
	for k in n:
		out.append(a.lerp(b, (k + 0.15) / n))
		out.append(a.lerp(b, (k + 0.85) / n))


# --- meshes --------------------------------------------------------------------

## The mat as woven so far: warp stakes the length of the mat, and a strip of
## weft for each crossing woven, over or under the stake (red where it
## doesn't match the pattern). Blocky boxes, vertex coloured; the material
## tints by the stock's colour (WorkpieceModels.tint_of).
static func weave_mesh(e: Dictionary) -> ArrayMesh:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := weave_cell(e)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in w:
		_box(st, Vector3((x + 0.5 - w * 0.5) * cs, WARP_Y, 0.0), Vector3(cs * 0.24, WARP_T, h * cs + cs * 0.5), WARP_COL)
	var woven: String = e.get("woven", "")
	for i in mini(woven.length(), w * h):
		var c := woven[i]
		if c == " ":
			continue
		var over := c == "X" or c == "x"
		var col := WRONG_COL if c == "x" or c == "o" else WEFT_COL
		var y := WARP_Y + (WARP_T + WEFT_T) * 0.5 if over else WARP_Y - (WARP_T + WEFT_T) * 0.5 + 0.004
		_box(st, Vector3((i % w + 0.5 - w * 0.5) * cs, y, (i / w + 0.5 - h * 0.5) * cs), Vector3(cs * 1.02, WEFT_T, cs * 0.55), col)
	var m := st.commit()
	return m if m.get_surface_count() > 0 else ArrayMesh.new()


## The pot as built so far: the base a solid disc, each coil above it a ring
## as wide as it was laid; a coil smoothed in tapers into the one below, one
## that isn't sits on it as a roll with a dark seam under it.
static func coil_mesh(e: Dictionary) -> ArrayMesh:
	var laid: Array = e.get("laid", [])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_out := 0.0
	for k in laid.size():
		var ro := maxf(float(laid[k]), 0.5) * COIL_CELL
		var ri := maxf(0.0, ro - COIL_CELL)
		var y0 := k * COIL_ROW
		var y1 := y0 + COIL_ROW
		if k == 0:
			_ring(st, 0.0, ro, 0.0, ro, y0, y1, CLAY_COL, CLAY_COL)
		else:
			var joined := not Coiling.needs_join(e, k)
			var ro0 := (prev_out + ro) * 0.5 if joined else ro - COIL_CELL * 0.35
			var ri0 := maxf(0.0, ro0 - COIL_CELL)
			_ring(st, ri0, ro0, ri, ro, y0, y1, CLAY_COL if joined else SEAM_COL, CLAY_COL)
		prev_out = ro
	var m := st.commit()
	return m if m.get_surface_count() > 0 else ArrayMesh.new()


## The share of the clay still in the lump beside the pot (1 before the
## first coil, 0 once the last is laid).
static func lump_share(e: Dictionary) -> float:
	var n := Coiling.total(Crafting.recipe_of(e))
	return clampf(1.0 - float(Coiling.laid_count(e)) / float(maxi(n, 1)), 0.0, 1.0)


## A ring prism with SIDES flat sides from y0 to y1: inner and outer radius
## at the bottom (ri0, ro0) and the top (ri1, ro1). An inner radius of 0 is a
## solid disc. `bottom` colours the lower edge (the seam), `col` the rest.
static func _ring(st: SurfaceTool, ri0: float, ro0: float, ri1: float, ro1: float, y0: float, y1: float, bottom: Color, col: Color) -> void:
	for s in SIDES:
		var a0 := TAU * s / SIDES
		var a1 := TAU * (s + 1) / SIDES
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		# Outer wall: faces out.
		_quad(st, d1 * ro0 + Vector3(0, y0, 0), d0 * ro0 + Vector3(0, y0, 0), d0 * ro1 + Vector3(0, y1, 0), d1 * ro1 + Vector3(0, y1, 0),
			bottom, bottom, col, col)
		# Top: faces up.
		_quad(st, d1 * ro1 + Vector3(0, y1, 0), d0 * ro1 + Vector3(0, y1, 0), d0 * ri1 + Vector3(0, y1, 0), d1 * ri1 + Vector3(0, y1, 0),
			col, col, col, col)
		if ri1 > 0.0 or ri0 > 0.0:
			# Inner wall: faces the middle.
			_quad(st, d0 * ri0 + Vector3(0, y0, 0), d1 * ri0 + Vector3(0, y0, 0), d1 * ri1 + Vector3(0, y1, 0), d0 * ri1 + Vector3(0, y1, 0),
				col * 0.8, col * 0.8, col * 0.8, col * 0.8)


## One flat quad a, b, c, d; its front is the side from which a→b→c runs
## counter-clockwise (Godot draws clockwise fronts, so the triangles are
## added reversed). Normal from the winding.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-9:
		n = (c - a).cross(d - a)
	n = n.normalized()
	for v in [[a, ca], [c, cc], [b, cb], [a, ca], [d, cd], [c, cc]]:
		st.set_normal(n)
		st.set_color(v[1])
		st.add_vertex(v[0])


## An axis-aligned box, centre c and size sz, each face flat.
static func _box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var v := func(x: float, y: float, z: float) -> Vector3: return c + Vector3(x * hx, y * hy, z * hz)
	# Each face listed counter-clockwise seen from outside.
	var top := col
	var side := col * 0.85
	_quad(st, v.call(-1, 1, -1), v.call(-1, 1, 1), v.call(1, 1, 1), v.call(1, 1, -1), top, top, top, top)        # +y
	_quad(st, v.call(-1, -1, -1), v.call(1, -1, -1), v.call(1, -1, 1), v.call(-1, -1, 1), side, side, side, side)  # -y
	_quad(st, v.call(1, -1, -1), v.call(1, 1, -1), v.call(1, 1, 1), v.call(1, -1, 1), side, side, side, side)      # +x
	_quad(st, v.call(-1, -1, -1), v.call(-1, -1, 1), v.call(-1, 1, 1), v.call(-1, 1, -1), side, side, side, side)  # -x
	_quad(st, v.call(-1, -1, 1), v.call(1, -1, 1), v.call(1, 1, 1), v.call(-1, 1, 1), side, side, side, side)      # +z
	_quad(st, v.call(-1, -1, -1), v.call(-1, 1, -1), v.call(1, 1, -1), v.call(1, -1, -1), side, side, side, side)  # -z
