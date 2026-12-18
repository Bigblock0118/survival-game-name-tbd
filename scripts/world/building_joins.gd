class_name BuildingJoins
extends RefCounted
## How building pieces drawn from models meet their neighbours (Block asked
## that building pieces join seamlessly, 2026-12-18; first draft). Visual
## only: rooms, rain, collision and support still go by whole blocks.
##
## For a wall panel (a piece type in JOINS), at each end:
## - a post beside it in line: the panel reaches on to the post's face;
## - a wall, door or shutter across its line in the next block: the panel
##   reaches on to that piece's middle, closing the corner;
## - nothing in line, but a wall panel crossing beside it (an outside
##   corner): the panel is cut back to that wall's far face, so no stub sticks
##   out past the corner.
## A panel that reaches or is cut back is stretched or narrowed to its new
## length (not cut or copied), so its frame meets what it joins on both ends
## and the frames of neighbouring panels line up (Block, 2026-12-18).
## Under a sloped roof covering or a ridge cap (the block over a wall, door
## or shutter), a copy of the wall panel, stretched like it, fills the gap
## up to the roof's underside (a cap's covering slab): the eave over a wall and the
## top of a gable end. Over a door or shutter the wall beside it is used.
## A sloped covering in line beside a wall panel's end (the eave over a
## gable's corner) gets a copy carried on into it the same way, out to the
## corner below, so the gable triangle under the eave is closed.
##
## Every part is [model path, transform in the block, cut] where the cut is
## piece_clip.gdshader's custom data in the model's own space (the fill under
## a roof is cut along the roof's underside). Ridge caps
## close against the roof in the mesher (`ChunkMesher._ridge_saddle`).

const JOINS: Array[String] = ["wattle_wall", "bark_wall"]
const POST := "post"
const POST_HALF := 0.125     # half a post's width (its shape is 4/16 m)
const OVERLAP := 0.02        # how far a reaching panel goes into what it meets
const LINE_META := "survival_piece_lines"


## The parts to draw for the piece at `pieces[i]` (PieceModels.STRIDE ints:
## x, y, z, state, +x, -x, +z, -z, over its top, under +x, -x, +z, -z).
static func parts(pieces: PackedInt32Array, i: int) -> Array:
	var st := pieces[i + 3]
	var out := []
	var path := PieceModels.path_of(st)
	var mesh: Mesh = ModelMeshes.mesh(path) if path != "" else null
	if mesh == null:
		return out
	var aabb := mesh.get_aabb()
	var f := PieceModels.fit(st, aabb)
	var pl := PieceModels.place(st, f * aabb)
	var nb := {Vector3i(1, 0, 0): pieces[i + 4], Vector3i(-1, 0, 0): pieces[i + 5],
		Vector3i(0, 0, 1): pieces[i + 6], Vector3i(0, 0, -1): pieces[i + 7]}
	var under := {Vector3i(1, 0, 0): pieces[i + 9], Vector3i(-1, 0, 0): pieces[i + 10],
		Vector3i(0, 0, 1): pieces[i + 11], Vector3i(0, 0, -1): pieces[i + 12]}
	var lo := -0.5
	var hi := 0.5
	if JOINS.has(BlockRegistry.type_name(st)) and not line_of(st).is_empty():
		for ell in [-1, 1]:
			var e := _end(st, pl, ell, nb)
			if e.has("reach"):
				if ell > 0:
					hi = 0.5 + float(e["reach"])
				else:
					lo = -0.5 - float(e["reach"])
			elif e.has("cut"):
				if ell > 0:
					hi = e["cut"]
				else:
					lo = e["cut"]
	# The panel is stretched (or narrowed) to span lo..hi, so its frame still
	# meets whatever it reaches or is cut back to, and the grids line up.
	var span := Transform3D(Basis.from_scale(Vector3(hi - lo, 1.0, 1.0)), Vector3((hi + lo) * 0.5, 0.0, 0.0))
	out.append([path, pl * span * f, PieceModels.NO_CUT])
	var fill := _under_roof(st, pieces[i + 8], nb, span)
	if not fill.is_empty():
		out.append(fill)
	if JOINS.has(BlockRegistry.type_name(st)) and not line_of(st).is_empty():
		for ell in [-1, 1]:
			var side := _beside_roof(st, pl, f, aabb, ell, nb, under)
			if not side.is_empty():
				out.append(side)
	return out


## A closed wall, door or shutter's line in its block: `axis` (1, 0, 0) or
## (0, 0, 1) along it, `c` its middle (block-local) and `t` its thickness.
## Empty for anything else (open pieces, fences, the chimney, blocks).
static func line_of(st: int) -> Dictionary:
	if not Engine.has_meta(LINE_META):
		Engine.set_meta(LINE_META, {})
	var cache: Dictionary = Engine.get_meta(LINE_META)
	if cache.has(st):
		return cache[st]
	var out := {}
	var sname := BlockRegistry.state_name(st)
	var path := PieceModels.path_of(st)
	if sname.contains("inset=") and not sname.contains("open=true") and path != "":
		var mesh := ModelMeshes.mesh(path)
		if mesh != null:
			var aabb := mesh.get_aabb()
			var f := PieceModels.fit(st, aabb)
			var na := f * aabb
			var pl := PieceModels.place(st, na)
			var ax := pl.basis.x
			out = {"axis": Vector3i(1, 0, 0) if absf(ax.x) > absf(ax.z) else Vector3i(0, 0, 1),
				"c": pl * na.get_center(), "t": na.size.z}
	cache[st] = out
	return out


## What the end of a wall panel at local x = 0.5 * ell does: {"reach": metres
## on past the end}, {"cut": the local x to end at} or {} to stay.
static func _end(st: int, pl: Transform3D, ell: int, nb: Dictionary) -> Dictionary:
	var me := line_of(st)
	var dv := pl.basis.x * float(ell)
	var d := Vector3i(roundi(dv.x), 0, roundi(dv.z))
	if not nb.has(d):
		return {}
	var ax: Vector3i = me["axis"]
	var nrm := Vector3i(ax.z, 0, ax.x)   # across the line
	var c: Vector3 = me["c"]
	var q: int = nb[d]
	var along := Vector3(absi(d.x), 0, absi(d.z))
	if q >= 0 and q < 0xFFFF and BlockRegistry.type_name(q) == POST:
		if absf(c.dot(Vector3(nrm)) - 0.5) <= POST_HALF:
			return {"reach": 0.5 - POST_HALF + OVERLAP}
		return {}
	var ql := line_of(q) if q >= 0 else {}
	if not ql.is_empty():
		if ql["axis"] == ax:
			return {}   # the wall runs on
		var cq: float = (ql["c"] as Vector3).dot(along)
		var l := cq if (d.x + d.z) > 0 else 1.0 - cq
		return {"reach": l} if l > 0.01 else {}
	# Nothing in line: an outside corner when a wall crosses beside it.
	var best := -INF
	for side in [nrm, -nrm]:
		var r: int = nb.get(side, -1)
		if r < 0 or not JOINS.has(BlockRegistry.type_name(r)):
			continue
		var rl := line_of(r)
		if rl.is_empty() or rl["axis"] == ax:
			continue
		var cr: float = (rl["c"] as Vector3).dot(along)
		var e: float = cr + float(d.x + d.z) * float(rl["t"]) * 0.5
		var q3 := Vector3(0.5, 0.5, 0.5) * (Vector3.ONE - along) + along * e
		var xl: float = (pl.affine_inverse() * q3).x
		if float(ell) * xl < 0.5 - 0.01:
			best = maxf(best, float(ell) * xl)
	if best > -INF:
		return {"cut": float(ell) * best}
	return {}


## A wall panel's copy filling up to the underside of the roof covering or
## ridge cap over a piece, or [] when there is none (or no wall to copy).
static func _under_roof(st: int, over: int, nb: Dictionary, span: Transform3D) -> Array:
	var t := BlockRegistry.tables()
	var rk: PackedByteArray = t["roof_kind"]
	if over < 0 or over >= rk.size() or rk[over] == 0:
		return []
	var line := line_of(st)
	if line.is_empty():
		return []
	var src := st
	if not JOINS.has(BlockRegistry.type_name(st)):
		# A door or shutter: copy the wall beside it, set like this piece.
		src = -1
		var ax: Vector3i = line["axis"]
		for d in [ax, -ax]:
			var n: int = nb.get(d, -1)
			if n >= 0 and JOINS.has(BlockRegistry.type_name(n)):
				src = BlockRegistry.state_of(BlockRegistry.type_name(n),
					{"facing": BlockRegistry.property(st, "facing"), "inset": BlockRegistry.property(st, "inset")})
				break
		if src < 0:
			return []
	var path := PieceModels.path_of(src)
	var mesh: Mesh = ModelMeshes.mesh(path) if path != "" else null
	if mesh == null:
		return []
	var h := 2.0 if BlockRegistry.state_name(st).contains("half=") else 1.0
	var pts := _roof_points(over, Vector3(0.0, h, 0.0))
	if pts.is_empty():
		return []
	var aabb := mesh.get_aabb()
	var f := PieceModels.fit(src, aabb)
	if src != st:
		span = Transform3D.IDENTITY
	var xf := Transform3D(Basis.IDENTITY, Vector3(0.0, h, 0.0)) * PieceModels.place(src, f * aabb) * span * f
	return _clipped(path, xf, aabb, pts)


## A wall panel's copy carried on into a sloped roof covering beside its end
## (the covering at the eave, sitting in line with a gable wall), filling the
## gable triangle under it out to the corner below (`under`: the states under
## each neighbour), or [] when there is none.
static func _beside_roof(st: int, pl: Transform3D, f: Transform3D, aabb: AABB, ell: int, nb: Dictionary, under: Dictionary) -> Array:
	var rk: PackedByteArray = BlockRegistry.tables()["roof_kind"]
	var dv := pl.basis.x * float(ell)
	var d := Vector3i(roundi(dv.x), 0, roundi(dv.z))
	var q: int = nb.get(d, -1)
	if q < 0 or q >= rk.size() or rk[q] != 3:
		return []
	# Out to the corner under the covering: past a post there, to the far face
	# of a wall crossing there, or across the block over a wall running on.
	# Nothing under it (the roof hangs out past the walls): no fill.
	var me := line_of(st)
	var u: int = under.get(d, -1)
	var r := 0.0
	if u >= 0 and u < 0xFFFF and BlockRegistry.type_name(u) == POST:
		r = 0.5 + POST_HALF
	else:
		var ul := line_of(u) if u >= 0 and u < 0xFFFF else {}
		if ul.is_empty():
			return []
		if ul["axis"] == me["axis"]:
			r = 1.0
		else:
			var cq: float = (ul["c"] as Vector3).dot(Vector3(absi(d.x), 0, absi(d.z)))
			r = minf(1.0, (cq if (d.x + d.z) > 0 else 1.0 - cq) + float(ul["t"]) * 0.5)
	var lo := 0.5 if ell > 0 else -0.5 - r
	var hi := 0.5 + r if ell > 0 else -0.5
	var span := Transform3D(Basis.from_scale(Vector3(hi - lo, 1.0, 1.0)), Vector3((hi + lo) * 0.5, 0.0, 0.0))
	var pts := _roof_points(q, Vector3(d))
	if pts.is_empty():
		return []
	return _clipped(PieceModels.path_of(st), pl * span * f, aabb, pts)


## Three points on the underside of roof piece `rs` (a covering's widest
## slope, a cap's slab underside), in the block-local space of the piece being
## filled, with the roof's block at `off`; [] when there are none.
static func _roof_points(rs: int, off: Vector3) -> Array:
	var t := BlockRegistry.tables()
	var rk: PackedByteArray = t["roof_kind"]
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var c := Vector3.ZERO
	if rk[rs] == 3:
		# A covering: its slab is its widest slope (a rafter's is narrow).
		var first: int = (t["slope_first"] as PackedInt32Array)[rs]
		var count: int = (t["slope_count"] as PackedInt32Array)[rs]
		var sl: PackedFloat32Array = t["slopes"]
		var best := -1
		var area := 0.0
		for k in count:
			var j := (first + k) * 8
			var ar := (sl[j + 3] - sl[j]) * (sl[j + 5] - sl[j + 2])
			if ar > area:
				area = ar
				best = j
		if best < 0:
			return []
		a = Vector3(sl[best], sl[best + 1], sl[best + 2])
		b = Vector3(sl[best + 3], a.y + sl[best + 6], a.z)
		c = Vector3(a.x, a.y + sl[best + 7], sl[best + 5])
	else:
		# A ridge cap: up to the underside of its covering slab (the box
		# that starts highest), past its beam, so a low cap's ends are closed.
		var bf: int = (t["box_first"] as PackedInt32Array)[rs]
		var bc: int = (t["box_count"] as PackedInt32Array)[rs]
		var bx: PackedFloat32Array = t["boxes"]
		var y := 0.0
		for k in bc:
			y = maxf(y, bx[(bf + k) * 6 + 1])
		a = Vector3(0.0, y, 0.0)
		b = Vector3(1.0, y, 0.0)
		c = Vector3(0.0, y, 1.0)
	return [a + off, b + off, c + off]


## The part [path, xf, cut] for a model at `xf` cut along the plane through
## `pts` (kept below it), or [] when nothing of it is left or the plane is
## too steep to cut along.
static func _clipped(path: String, xf: Transform3D, aabb: AABB, pts: Array) -> Array:
	var inv := xf.affine_inverse()
	var plane := Plane(inv * (pts[0] as Vector3), inv * (pts[1] as Vector3), inv * (pts[2] as Vector3))
	if plane.normal.y < 0.0:
		plane = -plane
	if plane.normal.y < 0.05:
		return []
	var zc := aabb.get_center().z
	var c0 := (plane.d - plane.normal.z * zc) / plane.normal.y
	var c1 := -plane.normal.x / plane.normal.y
	var top := maxf(c0 + c1 * aabb.position.x, c0 + c1 * aabb.end.x)
	if top < aabb.position.y + 0.01:
		return []
	return [path, xf, Color(-9.0, 9.0, c0, c1)]
