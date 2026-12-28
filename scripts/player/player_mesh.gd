class_name PlayerMesh
extends RefCounted
## The shaped boxes PlayerModel is built from (Block, 2026-12-28: tapered
## limbs, painted detail and joints without gaps, still chunky). A part is a
## stack of rectangles joined by flat sides, so an arm narrows to the wrist
## and a skirt flares, and it knows where it lies on the painted sheet
## (data/player_sheet.json, tools/players/player_sheet_art.py).
##
## Meshes and materials are shared by everything alike that is on screen: a
## camp of fourteen people has one forearm, not twenty-eight. They are held
## by weak references, so they go when the last body using them does.

const SHEET := "res://assets/textures/player/player_sheet.png"
const PX := 128.0         ## texels a metre on the sheet
const SHARED := "player_shared"   ## Engine metadata: key -> WeakRef


## The resource kept under key, made by `make` when nothing has it now.
static func shared(key: String, make: Callable) -> Resource:
	if not Engine.has_meta(SHARED):
		Engine.set_meta(SHARED, {})
	var kept: Dictionary = Engine.get_meta(SHARED)
	if kept.has(key):
		var r = (kept[key] as WeakRef).get_ref()
		if r != null:
			return r
	if kept.size() > 600:   # drop the keys whose resource has gone
		for k in kept.keys():
			if (kept[k] as WeakRef).get_ref() == null:
				kept.erase(k)
	var fresh: Resource = make.call()
	kept[key] = weakref(fresh)
	return fresh


## Where a part lies on the sheet: [x, y, front width, side width, height].
static func region(name: String) -> Array:
	return (GameData.player_sheet().get("parts", {}) as Dictionary).get(name, [])


## A part of the body or a garment under parent at `at`. rows: from the top
## down, [y, width, depth] or [y, width, depth, z] (z: how far that rectangle
## is moved forward). name: its painted part ("" for the tile alone).
## mirror: the right limb's, so the outer side stays outside.
static func part(parent: Node3D, name: String, at: Vector3, rows: Array, m: Material, mirror := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shared("%s|%s|%s" % [name, rows, mirror], func() -> Resource: return _stack(name, rows, mirror))
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi


## The filler of a joint that bends about x (elbow, knee, shoulder): an
## eight-sided pin through the pivot as deep as the limb, so the outside of a
## bent joint never opens. r: half the limb's depth, w: its width.
static func joint(parent: Node3D, r: float, w: float, m: Material, dark := 0.9, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shared("pin|%.4f|%.4f|%.3f" % [r, w, dark], func() -> Resource: return _pin(r, w, dark))
	mi.position = at
	mi.material_override = m
	parent.add_child(mi)
	return mi


## A plain box in the tile alone, a little darker toward its foot.
static func block(size: Vector3) -> Mesh:
	return shared("box|%.4f|%.4f|%.4f" % [size.x, size.y, size.z], func() -> Resource:
		var h := size * 0.5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		add_box(st, Vector3.ZERO, h)
		return st.commit()) as Mesh


const TOP_SHADE := Color(1, 1, 1)
const FOOT_SHADE := Color(0.8, 0.79, 0.8)
const UNDER_SHADE := Color(0.6, 0.58, 0.6)


## A box of half size h at c, its foot scaled by taper across (a tuft of fur
## or a lock of hair narrows to its tip) and shaded toward it; dark
## multiplies the whole box (the bottom of a groove).
static func add_box(st: SurfaceTool, c: Vector3, h: Vector3, taper := 1.0, dark := 1.0) -> void:
	var top := Color(TOP_SHADE.r * dark, TOP_SHADE.g * dark, TOP_SHADE.b * dark)
	var foot := Color(FOOT_SHADE.r * dark, FOOT_SHADE.g * dark, FOOT_SHADE.b * dark)
	var under := Color(UNDER_SHADE.r * dark, UNDER_SHADE.g * dark, UNDER_SHADE.b * dark)
	var lo := Vector2(h.x, h.z) * taper
	var ring := func(y: float, s: Vector2) -> Array:
		return [c + Vector3(-s.x, y, s.y), c + Vector3(s.x, y, s.y), c + Vector3(s.x, y, -s.y), c + Vector3(-s.x, y, -s.y)]
	var a: Array = ring.call(h.y, Vector2(h.x, h.z))
	var b: Array = ring.call(-h.y, lo)
	for i in 4:
		var j := (i + 1) % 4
		_quad(st, [a[i], a[j], b[j], b[i]], [top, top, foot, foot])
	_quad(st, [a[3], a[2], a[1], a[0]], [top, top, top, top])
	_quad(st, [b[0], b[1], b[2], b[3]], [under, under, under, under])


## A quad seen from outside: q goes round it clockwise from the top left.
static func _quad(st: SurfaceTool, q: Array, cols: Array, uvs: Array = []) -> void:
	var n := ((q[2] as Vector3) - (q[0] as Vector3)).cross((q[1] as Vector3) - (q[0] as Vector3)).normalized()
	if n == Vector3.ZERO:
		n = ((q[3] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_color(cols[i])
		st.set_uv(uvs[i] if not uvs.is_empty() else Vector2.ZERO)
		st.add_vertex(q[i])


static func _stack(name: String, rows: Array, mirror: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := region(name)
	var on := not r.is_empty()
	var size := float(GameData.player_sheet().get("size", 512))
	# Where each corner of a rectangle starts along the strip.
	var us := [0.0, 0.0, 0.0, 0.0, 0.0]
	if on:
		us = [0.0, float(r[2]), float(r[2]) + float(r[3]), 2.0 * float(r[2]) + float(r[3]), 2.0 * (float(r[2]) + float(r[3]))]
	var y0 := float(rows[0][0])
	var col := Color(1, 1, 1, 0.0 if on else 1.0)
	var uv := func(u: float, y: float) -> Vector2:
		return Vector2(float(r[0]) + u, float(r[1]) + clampf((y0 - y) * PX, 0.02, float(r[4]) - 0.02)) / size if on else Vector2.ZERO
	var rings: Array = []
	for row: Array in rows:
		var w := float(row[1]) * 0.5
		var d := float(row[2]) * 0.5
		var z := float(row[3]) if row.size() > 3 else 0.0
		var y := float(row[0])
		rings.append([Vector3(-w, y, z + d), Vector3(w, y, z + d), Vector3(w, y, z - d), Vector3(-w, y, z - d)])
	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		var ya := float(rows[k][0])
		var yb := float(rows[k + 1][0])
		for i in 4:
			var j := (i + 1) % 4
			# The strip runs front, outer side, back, inner side; a right
			# limb runs it the other way round, so its outer side is -x.
			var u0: float = us[i]
			var u1: float = us[i + 1]
			if mirror:
				var o: int = [0, 3, 2, 1][i]
				u0 = us[o + 1]
				u1 = us[o]
			_quad(st, [a[i], a[j], b[j], b[i]], [col, col, col, col], [uv.call(u0, ya), uv.call(u1, ya), uv.call(u1, yb), uv.call(u0, yb)])
	# The ends take the tone of the edge they close.
	var top: Array = rings[0]
	var foot: Array = rings[rings.size() - 1]
	var ut: Vector2 = uv.call(us[1] * 0.3, y0)
	var ub: Vector2 = uv.call(us[1] * 0.3, float(rows[rows.size() - 1][0]))
	var under := Color(0.75, 0.74, 0.75, col.a)
	_quad(st, [top[3], top[2], top[1], top[0]], [col, col, col, col], [ut, ut, ut, ut])
	_quad(st, [foot[0], foot[1], foot[2], foot[3]], [under, under, under, under], [ub, ub, ub, ub])
	return st.commit()


static func _pin(r: float, w: float, dark: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(dark, dark, dark)
	var k := r / cos(PI / 8.0)   # flats, not corners, at the limb's faces
	var hw := w * 0.5
	for i in 8:
		var a := (float(i) + 0.5) * TAU / 8.0
		var b := (float(i) + 1.5) * TAU / 8.0
		var pa := Vector3(0, cos(a), sin(a)) * k
		var pb := Vector3(0, cos(b), sin(b)) * k
		var x := Vector3(hw, 0, 0)
		_quad(st, [pa - x, pa + x, pb + x, pb - x], [col, col, col, col])
		_quad(st, [x, x + pa, x + pb, x], [col, col, col, col])
		_quad(st, [-x, pb - x, pa - x, -x], [col, col, col, col])
	return st.commit()
