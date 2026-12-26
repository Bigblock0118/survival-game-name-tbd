class_name PaintViews
extends Node3D
## Draws painted marks (Paint) on block faces near the camera: one mesh per
## chunk that holds paint, rebuilt when that chunk's paint changes. Reads only
## the world's per-block data (`paint`), so it works the same on co-op
## clients. The marks come from one atlas (assets/textures/paint/marks.png,
## Paint.MARKS in order, white on clear) tinted by the paint's colour.
## Water paint marks (Block, question 155) fade with Paint.strength: they are
## drawn on a second, alpha-blended surface at that strength, and gone once
## it is nearly nothing. The signature rounds the strength, so a fading mark
## is rebuilt a few times a game day at most.

const ATLAS := "res://assets/textures/paint/marks.png"
const RANGE_CHUNKS := 3          # chunks around the camera, across
const SCAN_EVERY_S := 0.5
const SIZE := 0.42               # half the mark's side, in metres
const LIFT := 0.006              # off the face, against z-fighting

var world: VoxelWorld
var clock: GameClock             # for water paint fading (null: drawn full)
var _meshes := {}                # chunk coord -> MeshInstance3D
var _sigs := {}                  # chunk coord -> paint signature drawn
var _timer := 0.0
var _mat: StandardMaterial3D
var _wet_mat: StandardMaterial3D
var _scene_mats := {}   # _scene_material's cache


func now_h() -> float:
	return clock.hours if clock != null else 0.0


func setup(w: VoxelWorld, c: GameClock = null) -> void:
	world = w
	clock = c


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or world == null:
		return
	_timer = SCAN_EVERY_S
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	scan(WorldOrigin.world_of(cam))


## Rebuild the paint meshes around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var cc := Vector3i(floori(p.x / 16.0), 0, floori(p.z / 16.0))
	var seen := {}
	for cz in range(cc.z - RANGE_CHUNKS, cc.z + RANGE_CHUNKS + 1):
		for cx in range(cc.x - RANGE_CHUNKS, cc.x + RANGE_CHUNKS + 1):
			if not world.filled.has(Vector2i(cx, cz)):
				continue   # land no one has filled holds no paint, and looking at it would fill it (and make its region) in this frame
			for cy in world.levels(cx, cz):
				var c := world.chunk_at(Vector3i(cx, cy, cz))
				if c == null or c.data.is_empty():
					continue
				var entries := _paint_in(c, world, now_h())
				if entries.is_empty():
					continue
				seen[c.coord] = true
				var sig := str(entries)
				if _sigs.get(c.coord, "") == sig:
					continue
				_sigs[c.coord] = sig
				_build(c.coord, entries)
	for k in _meshes.keys():
		if not seen.has(k):
			(_meshes[k] as Node).queue_free()
			_meshes.erase(k)
			_sigs.erase(k)


## Number of chunk meshes drawn (smoke test).
func mesh_count() -> int:
	return _meshes.size()


## [[block, face index, mark, colour name, strength (-1 = fat paint, else 0-1
## in tenths)], ...] for chunk c at game hour `now`.
static func _paint_in(c: ChunkData, w: VoxelWorld = null, now := 0.0) -> Array:
	var out: Array = []
	for key in c.data:
		var k := int(key)
		if k >= ChunkData.CELL_KEY_BASE:
			continue
		var d: Dictionary = c.data[key]
		if not d.has("paint"):
			continue
		var b := c.coord * 16 + Vector3i(k & 15, (k >> 8) & 15, (k >> 4) & 15)
		var faces: Dictionary = d["paint"][0]
		for f in faces:
			var m: Array = faces[f]
			var sgt := -1.0
			if m.size() >= 3:
				sgt = snappedf(Paint.strength(w, b, int(f), m, now), 0.1)
				if sgt < 0.05:
					continue   # faded or washed off
			out.append([b, int(f), str(m[0]), str(m[1]), sgt])
	out.sort_custom(func(x, y): return str(x) < str(y))
	return out


func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mat.alpha_scissor_threshold = 0.4
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.roughness = 1.0
		if ResourceLoader.exists(ATLAS):
			_mat.albedo_texture = load(ATLAS)
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return _mat


## Water paint: blended by the vertex alpha (its strength).
func _wet_material() -> StandardMaterial3D:
	if _wet_mat == null:
		_wet_mat = _material().duplicate() as StandardMaterial3D
		_wet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _wet_mat


## One material per copied scene's motif (and wet or set paint), shared by
## every quarter of it the view draws (see "Share materials" in CLAUDE.md).
func _scene_material(motif: String, wet: bool) -> StandardMaterial3D:
	var key := "%s|%s" % [motif, wet]
	if not _scene_mats.has(key):
		var m := (_wet_material() if wet else _material()).duplicate() as StandardMaterial3D
		m.albedo_texture = load(Carvings.decal_path({"motif": motif, "style": "cave"}))
		_scene_mats[key] = m
	return _scene_mats[key]


func _build(coord: Vector3i, entries: Array) -> void:
	if _meshes.has(coord):
		(_meshes[coord] as Node).queue_free()
		_meshes.erase(coord)
	var holder := Node3D.new()
	var fat: Array = []
	var wet: Array = []
	var scenes := {}   # "motif|wet" -> the quarters of copied scenes drawn with that motif's shared material
	for en in entries:
		var id := str(en[2]).get_slice("/", 0)
		if id.begins_with("cave_") and Paint.cave_mark(id):
			var skey := "%s|%s" % [id, float(en[4]) >= 0.0]
			if not scenes.has(skey):
				scenes[skey] = []
			(scenes[skey] as Array).append(en)
		else:
			(wet if float(en[4]) >= 0.0 else fat).append(en)
	if not fat.is_empty():
		holder.add_child(_mesh_of(fat, _material()))
	if not wet.is_empty():
		holder.add_child(_mesh_of(wet, _wet_material()))
	for skey in scenes:
		var parts := str(skey).split("|")
		holder.add_child(_mesh_of(scenes[skey], _scene_material(parts[0], parts[1] == "true"), true))
	add_child(holder)
	_meshes[coord] = holder


func _mesh_of(entries: Array, mat: Material, quarter := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_marks := float(Paint.MARKS.size())
	for en in entries:
		var b: Vector3i = en[0]
		var n: Vector3i = Paint.FACES[int(en[1])]
		var nf := Vector3(n)
		var up := Vector3.UP if n.y == 0 else Vector3(0, 0, -1)
		var right := up.cross(nf)
		if n.y != 0:
			right = Vector3(1, 0, 0) if n.y > 0 else Vector3(-1, 0, 0)
		var centre := Vector3(b) + Vector3(0.5, 0.5, 0.5) + nf * (0.5 + LIFT)
		var col := Paint.colour_of(str(en[3]))
		if float(en[4]) >= 0.0:
			col.a = float(en[4])
		var i := float(Paint.mark_index(str(en[2])))
		var u0 := i / n_marks
		var u1 := (i + 1.0) / n_marks
		var v0 := 0.0
		var v1 := 1.0
		var half := SIZE
		if quarter:
			var index := int(str(en[2]).get_slice("/", 1))
			u0 = 0.5 * (index % 2)
			u1 = u0 + 0.5
			v0 = 0.5 if index < 2 else 0.0
			v1 = v0 + 0.5
			half = 0.5
		var tl := centre - right * half + up * half
		var tr := centre + right * half + up * half
		var br := centre + right * half - up * half
		var bl := centre - right * half - up * half
		for v in [[tl, Vector2(u0, v0)], [tr, Vector2(u1, v0)], [br, Vector2(u1, v1)], [tl, Vector2(u0, v0)], [br, Vector2(u1, v1)], [bl, Vector2(u0, v1)]]:
			st.set_color(col)
			st.set_normal(nf)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
