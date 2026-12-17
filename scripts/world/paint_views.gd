class_name PaintViews
extends Node3D
## Draws painted marks (Paint) on block faces near the camera: one mesh per
## chunk that holds paint, rebuilt when that chunk's paint changes. Reads only
## the world's per-block data (`paint`), so it works the same on co-op
## clients. The marks come from one atlas (assets/textures/paint/marks.png,
## Paint.MARKS in order, white on clear) tinted by the paint's colour.

const ATLAS := "res://assets/textures/paint/marks.png"
const RANGE_CHUNKS := 3          # chunks around the camera, across
const SCAN_EVERY_S := 0.5
const SIZE := 0.42               # half the mark's side, in metres
const LIFT := 0.006              # off the face, against z-fighting

var world: VoxelWorld
var _meshes := {}                # chunk coord -> MeshInstance3D
var _sigs := {}                  # chunk coord -> paint signature drawn
var _timer := 0.0
var _mat: StandardMaterial3D


func setup(w: VoxelWorld) -> void:
	world = w


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or world == null:
		return
	_timer = SCAN_EVERY_S
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	scan(cam.global_position)


## Rebuild the paint meshes around p (also used by the smoke test).
func scan(p: Vector3) -> void:
	var cc := Vector3i(floori(p.x / 16.0), 0, floori(p.z / 16.0))
	var seen := {}
	for cz in range(cc.z - RANGE_CHUNKS, cc.z + RANGE_CHUNKS + 1):
		for cx in range(cc.x - RANGE_CHUNKS, cc.x + RANGE_CHUNKS + 1):
			for cy in world.size_chunks.y:
				var c := world.chunk_at(Vector3i(cx, cy, cz))
				if c == null or c.data.is_empty():
					continue
				var entries := _paint_in(c)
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


## [[block, face index, mark, colour name], ...] for chunk c.
static func _paint_in(c: ChunkData) -> Array:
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
			out.append([b, int(f), str(m[0]), str(m[1])])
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


func _build(coord: Vector3i, entries: Array) -> void:
	if _meshes.has(coord):
		(_meshes[coord] as Node).queue_free()
		_meshes.erase(coord)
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
		var i := float(Paint.mark_index(str(en[2])))
		var u0 := i / n_marks
		var u1 := (i + 1.0) / n_marks
		var tl := centre - right * SIZE + up * SIZE
		var tr := centre + right * SIZE + up * SIZE
		var br := centre + right * SIZE - up * SIZE
		var bl := centre - right * SIZE - up * SIZE
		for v in [[tl, Vector2(u0, 0)], [tr, Vector2(u1, 0)], [br, Vector2(u1, 1)], [tl, Vector2(u0, 0)], [br, Vector2(u1, 1)], [bl, Vector2(u0, 1)]]:
			st.set_color(col)
			st.set_normal(nf)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_meshes[coord] = mi
