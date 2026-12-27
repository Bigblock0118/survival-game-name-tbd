class_name VesselModels
extends RefCounted
## The water carriers in Block's voxel style (his 2026-12-18 water containers
## reference, chosen over the rounded pack models): the birch-bark pail, the
## log trough and the waterskin, built from boxes with chunky pixel textures
## (surface.pix_birch, _wood, _leather, _water from the generator's
## vessel_pix.py), so the look matches the box animals. The pail and trough
## show their water at the level they hold (fill 0..1). Look only.

## Item id -> what it is drawn as.
const KINDS := {"bark_bucket": "pail", "log_trough": "trough", "waterskin": "skin"}
## Size of one texture pixel in metres (16 pixels a tile).
const PX := 0.022
const DARK_WOOD := Color(0.34, 0.24, 0.15)
const HANDLE := Color(0.62, 0.46, 0.28)
const STOPPER := Color(0.2, 0.15, 0.11)
const LACE := Color(0.32, 0.2, 0.12)
## Height up the model where the hand holds it (the handle's top, the neck).
const HOLD_AT := {"bark_bucket": 0.52, "log_trough": 0.15, "waterskin": 0.5}
## Prefix of the ground-item model paths EntityViews draws through these.
const PATH := "built:"


static func has_model(item_id: String) -> bool:
	return KINDS.has(item_id)


## The model of item_id holding fill (0..1) of its capacity, standing on y = 0
## and centred on x and z; boiling water shows white. Null for other items.
static func build(item_id: String, fill := 0.0, boiling := false, flowers := false) -> Node3D:
	if not has_model(item_id):
		return null
	var root := Node3D.new()
	root.name = "Vessel_" + item_id
	match KINDS[item_id]:
		"pail":
			_pail(root, fill, boiling, flowers)
		"trough":
			_trough(root, fill, boiling, flowers)
		"skin":
			_skin(root)
	return root


## One mesh of the whole model (a surface per material), for MultiMeshes such
## as the ground items. Cached per item and fill step.
static func mesh(item_id: String, fill := 0.0) -> Mesh:
	var key := "vessel_mesh|%s|%d" % [item_id, roundi(fill * 4.0)]
	var cache := _cache()
	if cache.has(key):
		return cache[key]
	var n := build(item_id, fill)
	var out: ArrayMesh = null
	if n != null:
		out = ArrayMesh.new()
		var by_mat := {}   # material -> SurfaceTool
		for c in n.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var m := mi.material_override
			if not by_mat.has(m):
				var st0 := SurfaceTool.new()
				st0.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[m] = st0
			(by_mat[m] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		for m in by_mat:
			var st: SurfaceTool = by_mat[m]
			st.commit(out)
			out.surface_set_material(out.get_surface_count() - 1, m)
		n.free()
	cache[key] = out
	return out


static func _cache() -> Dictionary:
	if not Engine.has_meta("vessel_models"):
		Engine.set_meta("vessel_models", {})
	return Engine.get_meta("vessel_models")


static func _tex(key: String, flat: Color, shade := 1.0) -> Material:
	var tint := Color.WHITE * (AnimalModels.SEEN * shade)
	tint.a = 1.0
	return AnimalModels._tex(key, flat, tint, 1.0 / (16.0 * PX))


static func _pix(c: Color) -> Material:
	var tint := c * (AnimalModels.SEEN / AnimalModels.PIX_MEAN)
	tint.a = 1.0
	return AnimalModels._tex(AnimalModels.PIX, c, tint, 1.0 / (16.0 * PX))


static func _water(boiling: bool, flowers: bool) -> Material:
	if flowers:
		return _pix(BerryMead.AMBER)
	if boiling:
		return _pix(Color(0.86, 0.9, 0.92))
	return _tex("surface.pix_water", Color(0.16, 0.38, 0.48), 0.8)


static func _box(root: Node3D, c: Vector3, sz: Vector3, m: Material, yaw := 0.0) -> void:
	AnimalModels.box(root, c, sz, m, Vector3(0, yaw, 0))


## An eight-sided birch-bark pail: four flat walls and four corner staves, a
## floor, wooden lugs on two sides and a stepped withy handle over the top.
static func _pail(root: Node3D, fill: float, boiling: bool, flowers: bool) -> void:
	var bark := _tex("surface.pix_birch", Color(0.55, 0.48, 0.4), 0.5)   # darker (Block, 2026-12-21: "the pail needs to be darker"; was 0.88)
	var w := 0.28       # across the flats
	var h := 0.38
	var t := PX * 1.5   # wall thickness
	var face := w * 0.42
	for i in 4:
		var a := i * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a))
		_box(root, out * (w * 0.5 - t * 0.5) + Vector3(0, h * 0.5, 0), Vector3(face, h, t), bark, a)
		var d := a + PI * 0.25
		var outd := Vector3(sin(d), 0, cos(d))
		_box(root, outd * (w * 0.5 - t * 0.5) + Vector3(0, h * 0.5, 0), Vector3(face, h, t), bark, d)
	_box(root, Vector3(0, PX, 0), Vector3(w * 0.86, PX * 2.0, w * 0.86), bark)
	var wood := _pix(DARK_WOOD)
	for s: float in [-1.0, 1.0]:
		_box(root, Vector3(s * (w * 0.5 + PX * 0.5), h - PX * 2.5, 0), Vector3(PX * 2.0, PX * 3.0, PX * 3.0), wood)
	var withy := _pix(HANDLE)
	var steps := 19
	var r := w * 0.5 + PX * 0.5
	for i in steps:
		var ang := PI * float(i) / float(steps - 1)
		var x := snappedf(cos(ang) * r, PX)
		var y := h + snappedf(sin(ang) * r * 0.95, PX)
		_box(root, Vector3(x, y, 0), Vector3(PX * 1.8, PX * 1.8, PX * 1.8), withy)
	if fill > 0.01:
		var floor_y := PX * 2.0
		var y := floor_y + (h - floor_y - PX * 1.5) * clampf(fill, 0.0, 1.0)
		var inner := w - t * 2.0 - 0.004
		var water := _water(boiling, flowers)
		_box(root, Vector3(0, y - PX * 0.5, 0), Vector3(inner * 0.72, PX, inner), water)
		_box(root, Vector3(0, y - PX * 0.5, 0), Vector3(inner, PX, inner * 0.72), water)


## A hollowed log trough: thick sides and ends with stepped corners, the
## hollow floor, and its water.
static func _trough(root: Node3D, fill: float, boiling: bool, flowers: bool) -> void:
	var wood := _tex("surface.pix_wood", Color(0.55, 0.4, 0.26))
	var l := 1.2
	var w := 0.5
	var h := 0.3
	var t := PX * 3.0
	for s: float in [-1.0, 1.0]:
		_box(root, Vector3(s * (w * 0.5 - t * 0.5), h * 0.5, 0), Vector3(t, h, l - t * 2.0), wood)
		_box(root, Vector3(0, h * 0.5, s * (l * 0.5 - t * 0.5)), Vector3(w - t * 2.0, h, t), wood)
		# Corners stepped in, as the log rounds off there.
		for k: float in [-1.0, 1.0]:
			_box(root, Vector3(k * (w * 0.5 - t), (h - PX) * 0.5, s * (l * 0.5 - t)), Vector3(t, h - PX, t), wood)
	_box(root, Vector3(0, PX * 1.5, 0), Vector3(w - t, PX * 3.0, l - t), wood)
	if fill > 0.01:
		var floor_y := PX * 3.0
		var y := floor_y + (h - floor_y - PX * 1.5) * clampf(fill, 0.0, 1.0)
		_box(root, Vector3(0, y - PX * 0.5, 0), Vector3(w - t * 2.0 - 0.004, PX, l - t * 2.0 - 0.004), _water(boiling, flowers))


## A waterskin standing on its base: a teardrop of stacked leather blocks,
## a laced seam up the front, a dark tie under the neck and a stopper.
static func _skin(root: Node3D) -> void:
	var hide := _tex("surface.pix_leather", Color(0.6, 0.38, 0.22))
	# [height of the slab top, width] from the base up.
	var rows := [[0.03, 0.12], [0.08, 0.17], [0.14, 0.2], [0.21, 0.21], [0.27, 0.2], [0.32, 0.17], [0.36, 0.13], [0.4, 0.09], [0.44, 0.06]]
	var y0 := 0.0
	for row in rows:
		var top: float = row[0]
		var wd: float = row[1]
		_box(root, Vector3(0, (y0 + top) * 0.5, 0), Vector3(wd, top - y0, wd * 0.6), hide)
		y0 = top
	var tie := _pix(STOPPER)
	_box(root, Vector3(0, 0.455, 0), Vector3(0.06, PX * 1.5, 0.05), tie)
	_box(root, Vector3(0, 0.49, 0), Vector3(0.04, 0.05, 0.035), hide)
	_box(root, Vector3(0, 0.525, 0), Vector3(0.03, PX * 1.2, 0.03), _pix(HANDLE))
	var lace := _pix(LACE)
	var i := 0
	for row in rows:
		var wd2: float = row[1]
		_box(root, Vector3(0, float(row[0]) - 0.03, wd2 * 0.3 + PX * 0.3), Vector3(PX, PX, PX), lace)
		i += 1
