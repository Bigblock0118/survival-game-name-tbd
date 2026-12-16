class_name MapModels
extends RefCounted
## First-person models of the Stone Age maps (held in hand, or in the left
## hand from the off-hand), after Block's concept art
## (docs/concepts/map_tiers_stone_age.jpg): a flat pecked fieldstone, a
## sheet of birch bark curling at one edge, a thin wooden slab with a cord
## through a corner hole and ochre marks, and a book of wooden boards bound
## to a pole spine. Built like HeldModels: parts in metres, the face toward
## the camera (+Z), tilted back to be read. HeldModels.build forwards here.

const OCHRE := ["detail.soft", Color(0.72, 0.3, 0.14), Color(0.92, 0.42, 0.24)]
const GROOVE_STONE := ["surface.stone", Color(0.32, 0.31, 0.3), Color(0.55, 0.53, 0.5)]
const GROOVE_WOOD := ["surface.wood", Color(0.3, 0.2, 0.12), Color(0.45, 0.32, 0.2)]
const GROOVE_BARK := ["detail.soft", Color(0.32, 0.25, 0.18), Color(0.45, 0.36, 0.26)]
const IDS := ["map_stone", "map_bark", "map_slab", "map_bound"]


static func has_model(item_id: String) -> bool:
	return item_id in IDS


static func _box(root: Node3D, size: Vector3, pos: Vector3, m: Material, rot_z := 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.z = rot_z
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Marks on a face at depth z: a river line, two peaks and a few trees, in
## groove look g (and accents in a, where the tier has them).
static func _marks(root: Node3D, w: float, h: float, z: float, g: Material, a: Material, line: float, ox := 0.0) -> void:
	var river := [Vector2(-0.45, -0.4), Vector2(-0.15, -0.1), Vector2(0.05, 0.05), Vector2(0.3, 0.35), Vector2(0.45, 0.42)]
	for i in river.size() - 1:
		var p0: Vector2 = river[i]
		var p1: Vector2 = river[i + 1]
		var mid := (p0 + p1) * 0.5
		var d := (p1 - p0) * Vector2(w, h)
		_box(root, Vector3(d.length(), line, 0.002), Vector3(mid.x * w + ox, mid.y * h, z), g, d.angle())
	for pk in [Vector2(-0.3, 0.3), Vector2(-0.16, 0.3)]:
		var c: Vector2 = pk * Vector2(w, h)
		_box(root, Vector3(h * 0.16, line, 0.002), Vector3(c.x - h * 0.05 + ox, c.y, z), a, 1.0)
		_box(root, Vector3(h * 0.16, line, 0.002), Vector3(c.x + h * 0.05 + ox, c.y, z), a, -1.0)
	for tr in [Vector2(0.22, -0.25), Vector2(0.32, -0.2), Vector2(0.27, -0.33)]:
		var c: Vector2 = tr * Vector2(w, h)
		_box(root, Vector3(line, h * 0.1, 0.002), Vector3(c.x + ox, c.y, z), g)
		_box(root, Vector3(h * 0.07, line, 0.002), Vector3(c.x + ox, c.y + h * 0.04, z), g)


## The model for a map item, or null.
static func build(item_id: String, mat: Callable) -> Node3D:
	if not has_model(item_id):
		return null
	var t := Node3D.new()
	t.rotation_degrees = Vector3(-55, 0, 0)
	match item_id:
		"map_stone":
			# A flat fieldstone, rounded at the corners, marks pecked in.
			_box(t, Vector3(0.2, 0.17, 0.035), Vector3.ZERO, mat.call(HeldModels.STONE))
			_box(t, Vector3(0.26, 0.11, 0.035), Vector3.ZERO, mat.call(HeldModels.STONE))
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var sm := SphereMesh.new()
				sm.radius = 0.03
				sm.height = 0.035
				var mi := MeshInstance3D.new()
				mi.mesh = sm
				mi.material_override = mat.call(HeldModels.STONE)
				mi.position = Vector3(c.x * 0.115, c.y * 0.07, 0)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				t.add_child(mi)
			_marks(t, 0.22, 0.14, 0.0185, mat.call(GROOVE_STONE), mat.call(GROOVE_STONE), 0.006)
		"map_bark":
			# A sheet of birch bark, white side up, rolling at its far edge.
			_box(t, Vector3(0.26, 0.19, 0.004), Vector3.ZERO, mat.call(HeldModels.BIRCH))
			HeldModels.seg(t, Vector3(-0.13, 0.1, 0.01), Vector3(0.13, 0.1, 0.01), 0.014, 0.014, mat.call(HeldModels.BIRCH), 10)
			_marks(t, 0.22, 0.15, 0.0025, mat.call(GROOVE_BARK), mat.call(GROOVE_BARK), 0.003)
		"map_slab":
			# A thin hewn board with carved marks and ochre, a cord through one corner.
			_box(t, Vector3(0.26, 0.17, 0.016), Vector3.ZERO, mat.call(HeldModels.WOOD))
			_marks(t, 0.22, 0.14, 0.0085, mat.call(GROOVE_WOOD), mat.call(OCHRE), 0.004)
			HeldModels.seg(t, Vector3(-0.11, 0.065, 0.0), Vector3(-0.16, 0.02, 0.01), 0.003, 0.003, mat.call(HeldModels.CORD), 5)
			HeldModels.seg(t, Vector3(-0.16, 0.02, 0.01), Vector3(-0.15, -0.05, 0.0), 0.003, 0.003, mat.call(HeldModels.CORD), 5)
		"map_bound":
			# Two boards open like a book, bound to a pole spine with cord.
			t.rotation_degrees = Vector3(-50, 0, 0)
			for sx in [-1.0, 1.0]:
				_box(t, Vector3(0.17, 0.24, 0.02), Vector3(sx * 0.09, 0, 0), mat.call(HeldModels.WOOD))
				_marks(t, 0.14, 0.2, 0.0105, mat.call(GROOVE_WOOD), mat.call(OCHRE), 0.004, sx * 0.09)
			HeldModels.seg(t, Vector3(-0.19, -0.13, 0.005), Vector3(-0.19, 0.13, 0.005), 0.016, 0.016, mat.call(HeldModels.PEELED), 10)
			for y in [-0.08, 0.0, 0.08]:
				HeldModels.lash(t, Vector3(-0.19, y, 0.005), Vector3.UP, 0.017, 0.012, 2, mat.call(HeldModels.CORD))
	return t
