class_name CarcassCuts
extends RefCounted
## Builds the cuts on a carcass as one mesh of small blocks in the carcass's
## own frame (CarcassMarks.dress): cut lines, bared patches with the skin
## folded back at their edge, and nicks. Looks only.

const META := "survival_carcass_cut_material"

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _lay := {}
var _m := {}
var _under := Color.WHITE
var _coat := Color.WHITE
var _strip := Color.WHITE


## What the next lines and patches lie on, and their colours.
func begin(lay: Dictionary, e: Dictionary, lk: Dictionary) -> void:
	_lay = lay
	_m = lay["shape"]
	var spoil := clampf(float(e.get("spoil", 0.0)) - 0.6, 0.0, 1.4) / 1.4
	var mul := Color.WHITE.lerp(Color(0.55, 0.58, 0.42), spoil)   # duller as it goes off, as the model is
	_under = Color.html(str(lk["under"])) * mul
	var a: Array = Animals.spec(e["species"]).get("color", [0.5, 0.45, 0.4])
	_coat = Color(float(a[0]), float(a[1]), float(a[2])) * mul
	_strip = Color.html(str(lk["strip"])) * mul if lk.has("strip") else Color(CarcassMarks.SKIN_PALE * mul, 1.0)
	if lk.has("strip"):
		_coat = _strip


func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	if _v.is_empty():
		return out
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, _material())
	return out


static func _material() -> Material:
	if not Engine.has_meta(META):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.75
		Engine.set_meta(META, m)
	return Engine.get_meta(META)


## A dark cut through the places `did`, running half the way on to the next one
## on each side; `ragged` ones have a nick across them.
func line(did: Array, ragged: Array, wide: float) -> void:
	var pts: Array = _lay["pts"]
	var c: float = _m["c"]
	for k: int in did:
		var p: Vector3 = pts[k]
		for o: int in [k - 1, k + 1]:
			if o < 0 or o >= pts.size() or (pts[o] as Vector3).distance_to(p) > float(_m["l"]) * 0.4:
				continue
			_run(p, p.lerp(pts[o], 1.0 if did.has(o) else 0.5), c * 0.5 * wide)
		_block(p, Vector3(c * wide, c * 0.5, c * wide) * 0.5, _shade(_under, k))
		if ragged.has(k):
			_nick(p, k)


func _run(a: Vector3, b: Vector3, w: float) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) / w))
	for i in steps:
		var p := a.lerp(b, (i + 0.5) / steps)
		var over := CarcassShape.height(_m, p.x, p.z)
		if over > p.y - float(_m["c"]) * 3.0 and over < p.y + float(_m["c"]) * 3.0:
			p.y = over   # along the body; a leg's stays on the straight line
		_block(p, Vector3(w, float(_m["c"]) * 0.45, w) * 0.5, _shade(_under, i))


## A pale ragged tear beside the cut, or a hole in a patch worked too long.
func _nick(p: Vector3, k: int) -> void:
	var c: float = _m["c"]
	for i in 5:
		var q := p + Vector3((i - 2) * c * 0.8, 0.0, (i % 2) * c * 0.8 - c * 0.4 + (k % 2) * c)
		q.y = maxf(q.y, CarcassShape.height(_m, q.x, q.z)) if absf(CarcassShape.height(_m, q.x, q.z) - p.y) < c * 3.0 else p.y
		_block(q, Vector3(c, c * 0.8, c) * 0.5, Color(0.2, 0.04, 0.04))


## The cells of the body that belong to the places `did`, bared. With `folds`
## what covered them lies rolled back along the edge that is still fast.
func patches(did: Array, ragged: Array, folds: bool) -> void:
	if did.is_empty():
		return
	var nx: int = _m["nx"]
	var nz: int = _m["nz"]
	var h: PackedFloat32Array = _m["h"]
	var all: PackedFloat32Array = _m["all"]
	var owner: PackedInt32Array = _lay["owner"]
	var c: float = _m["c"]
	var o: Vector3 = _m["o"]
	var e := maxf(c * 0.12, 0.004)
	for j in nz:
		for i in nx:
			var at := j * nx + i
			var own := owner[at]
			if own < 0:
				continue
			var x := o.x + i * c
			var z := o.z + j * c
			var on := did.has(own)
			var y := h[at] + e
			var fold := false
			for s: Array in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var ii: int = i + s[0]
				var jj: int = j + s[1]
				var there := ii >= 0 and ii < nx and jj >= 0 and jj < nz and owner[jj * nx + ii] >= 0
				if not on:
					fold = fold or (there and did.has(owner[jj * nx + ii]))
					continue
				var beside := all[jj * nx + ii] if ii >= 0 and ii < nx and jj >= 0 and jj < nz else CarcassShape.NONE
				var low := beside + e if beside > CarcassShape.NONE else maxf(0.01, y - float(_m["w"]) * 0.5)
				if low < y - 0.001:   # the side of a step down, or of the body
					_wall(Vector3(x, y, z), c, Vector3(s[0], 0, s[1]), low, e, _shade(_under, at).darkened(0.1))
			if on:
				_quad(Vector3(x, y, z), Vector3(x + c, y, z), Vector3(x + c, y, z + c), Vector3(x, y, z + c), Vector3.UP, _shade(_under, at))
			elif fold and folds:
				var mid := Vector3(x + c * 0.5, h[at] + c * 0.3, z + c * 0.5)
				_block(mid, Vector3(c, c * 0.8, c) * 0.5, _coat)
				_block(mid + Vector3(0, c * 0.5, 0), Vector3(c, c * 0.3, c) * 0.5, _strip)
	for k: int in ragged:
		if did.has(k):
			_nick((_lay["pts"][k] as Vector3) + Vector3(0, e, 0), k)


## Where a part came away: red flesh round the bone's end.
func stump(at: Vector3, out: Vector3, size: float) -> void:
	var r := minf(float(_m["w"]) * 0.13, size * 0.45)
	at.y = clampf(at.y, r, maxf(r, CarcassShape.height(_m, at.x, at.z) - r * 1.05))
	_block(at, Vector3.ONE * r, Color(0.42, 0.13, 0.12))
	_block(at + out * r * 0.35 + Vector3(0, r * 0.1, 0), Vector3.ONE * r * 0.75, CarcassMarks.BONE)


## Neighbouring blocks differ a little, as they do on the animals.
static func _shade(c: Color, k: int) -> Color:
	return c * Color(1, 1, 1, 1).darkened(0.16 * float((k * 7919 + (k >> 3) * 104729) % 97) / 96.0)


func _wall(p: Vector3, c: float, side: Vector3, low: float, e: float, tone: Color) -> void:
	var mid := p + Vector3(c * 0.5, 0, c * 0.5) + side * (c * 0.5 + e)
	var along := side.cross(Vector3.UP) * c * 0.5
	var down := Vector3(0, low - p.y, 0)
	_quad(mid - along, mid + along, mid + along + down, mid - along + down, side, tone)


func _block(mid: Vector3, half: Vector3, tone: Color) -> void:
	for f: Array in [[Vector3.UP, Vector3.RIGHT], [Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]:
		var up: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b := up.cross(a)
		var p := mid + up * half
		_quad(p - a * half - b * half, p + a * half - b * half, p + a * half + b * half, p - a * half + b * half, up, tone if up == Vector3.UP else tone.darkened(0.12))


## Two triangles facing `n`, whichever way round the corners were given.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tone: Color) -> void:
	var q := [a, b, c, d]
	var order := [0, 1, 2, 0, 2, 3] if (b - a).cross(c - a).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		_v.append(q[i])
		_n.append(n)
		_c.append(tone)
