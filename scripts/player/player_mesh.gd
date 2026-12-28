class_name PlayerMesh
extends RefCounted
## What the people's stiff things are built from (belts, packs, the map at the
## hip, first-person hands), and how people share what they are drawn with. The
## bodies, clothes, heads and hair are skinned layers (PeopleRig).
##
## Meshes and materials are shared by everything alike that is on screen: a
## camp of fourteen people has one fibre cloth, not fourteen. They are held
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
