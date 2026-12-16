class_name TallGrassView
extends Node3D
## Draws tall grass (TallGrass) near the player: one MultiMeshInstance3D per
## 16x16 chunk column within RADIUS_CHUNKS, each instance a small clump of
## blade triangles scaled by how far the stand has grown back. Visual only:
## reads the world and GameAuthority.grass, never changes them.
##
## Stand positions per chunk column are cached and found again only when a
## chunk in that column is edited (ChunkData.version, compared every
## EDIT_CHECK_SECONDS rather than every frame). Columns with pulled
## stands redraw when the grass state changes, and every REGROW_SECONDS while
## they grow back. A few columns are built per frame, nearest first.

const RADIUS_CHUNKS := 3
const COLUMNS_PER_FRAME := 2
const REGROW_SECONDS := 4.0
const EDIT_CHECK_SECONDS := 0.5   # how often chunk edit versions are compared
const BLADES := 7
## Subdued olive from docs/texture_style.md (about RGB 88, 102, 56), darker
## at the base so clumps read against the grass block top.
const TIP_COLOR := Color(0.37, 0.42, 0.23)
const BASE_COLOR := Color(0.23, 0.27, 0.14)

var world: VoxelWorld
var authority: GameAuthority
var target: Node3D            # the player: grass is drawn around it
var _mesh: ArrayMesh
var _cols := {}               # Vector2i chunk column -> {"node", "sig", "stands", "drawn_grass", "growing"}
var _seen_grass := -1
var _regrow_timer := 0.0
var _edit_timer := 0.0


func setup(w: VoxelWorld, a: GameAuthority, follow: Node3D) -> void:
	world = w
	authority = a
	target = follow
	_mesh = _make_clump()


func _process(delta: float) -> void:
	if world == null or target == null:
		return
	var p := target.global_position if target.is_inside_tree() else target.position
	var center := Vector2i(floori(p.x / VoxelDefs.CHUNK), floori(p.z / VoxelDefs.CHUNK))
	var want := {}
	for dz in range(-RADIUS_CHUNKS, RADIUS_CHUNKS + 1):
		for dx in range(-RADIUS_CHUNKS, RADIUS_CHUNKS + 1):
			var cc := center + Vector2i(dx, dz)
			if cc.x < 0 or cc.y < 0 or cc.x >= world.size_chunks.x or cc.y >= world.size_chunks.z:
				continue
			if Vector2(dx, dz).length() <= RADIUS_CHUNKS + 0.5:
				want[cc] = true
	for cc in _cols.keys():
		if not want.has(cc):
			(_cols[cc]["node"] as Node).queue_free()
			_cols.erase(cc)
	var grass_v := int(authority.grass["version"])
	var grass_changed := grass_v != _seen_grass
	_seen_grass = grass_v
	_regrow_timer += delta
	var regrow := _regrow_timer >= REGROW_SECONDS
	if regrow:
		_regrow_timer = 0.0
	_edit_timer += delta
	var check_edits := _edit_timer >= EDIT_CHECK_SECONDS
	if check_edits:
		_edit_timer = 0.0
	var todo: Array = []
	for cc in want:
		var col: Dictionary = _cols.get(cc, {})
		if col.is_empty() or (check_edits and int(col["sig"]) != _signature(cc)):
			todo.append([Vector2(cc - center).length(), cc, true])
		elif (grass_changed or regrow) and (col["growing"] or _has_cut(cc)):
			todo.append([Vector2(cc - center).length(), cc, false])
	todo.sort_custom(func(x, y): return x[0] < y[0])
	var budget := COLUMNS_PER_FRAME
	for t in todo:
		var cc: Vector2i = t[1]
		if t[2]:
			if budget <= 0:
				continue
			budget -= 1
			_scan(cc)
		_draw(cc)


## Sum of the edit versions of the chunks in a chunk column.
func _signature(cc: Vector2i) -> int:
	var s := 0
	for cy in world.size_chunks.y:
		s += world.chunk_at(Vector3i(cc.x, cy, cc.y)).version * (cy + 1)
	return s


func _has_cut(cc: Vector2i) -> bool:
	for k in authority.grass["cut"]:
		if floori(float(k.x) / VoxelDefs.CHUNK) == cc.x and floori(float(k.y) / VoxelDefs.CHUNK) == cc.y:
			return true
	return false


## Find the stands in a chunk column: [x, top y, z, look hash] each.
func _scan(cc: Vector2i) -> void:
	var stands: Array = []
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.y * VoxelDefs.CHUNK
	for z in range(z0, z0 + VoxelDefs.CHUNK):
		for x in range(x0, x0 + VoxelDefs.CHUNK):
			var y := TallGrass.stand_y(world, x, z)
			if y >= 0:
				stands.append([x, y + 1, z, TallGrass.column_hash(world.world_seed, x, z)])
	var col: Dictionary = _cols.get(cc, {})
	if col.is_empty():
		var node := MultiMeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _mesh
		node.multimesh = mm
		add_child(node)
		col = {"node": node}
		_cols[cc] = col
	col["sig"] = _signature(cc)
	col["stands"] = stands


func _draw(cc: Vector2i) -> void:
	var col: Dictionary = _cols[cc]
	var stands: Array = col["stands"]
	var hours := authority.clock.hours
	var h := float(TallGrass.cfg()["height_m"])
	var xf: Array[Transform3D] = []
	var colors: Array[Color] = []
	var growing := false
	for s in stands:
		var g := TallGrass.growth(authority.grass, int(s[0]), int(s[2]), hours)
		if g < 1.0:
			growing = true
		if g < 0.05:
			continue
		var r: float = s[3]
		var r2 := fposmod(r * 7.31, 1.0)
		var r3 := fposmod(r * 13.7, 1.0)
		var basis := Basis(Vector3.UP, r2 * TAU).scaled(Vector3(0.8 + r3 * 0.5, h * g * (0.75 + r2 * 0.5), 0.8 + r3 * 0.5))
		var pos := Vector3(float(s[0]) + 0.3 + r2 * 0.4, float(s[1]), float(s[2]) + 0.3 + r3 * 0.4)
		xf.append(Transform3D(basis, pos))
		var tint := 0.88 + r3 * 0.2
		colors.append(Color(tint, tint * (0.97 + r2 * 0.06), tint, 1.0))
	var mm: MultiMesh = (col["node"] as MultiMeshInstance3D).multimesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, colors[i])
	col["growing"] = growing


## One clump: BLADES thin triangles, 1 m tall before scaling, leaning out.
## Normals point up so the clump is lit evenly, like the flat-lit block tops.
func _make_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BLADES:
		var ang := TAU * float(i) / BLADES + float(i % 3) * 0.4
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x)
		var base := out * (0.05 + 0.04 * float(i % 2))
		var w := 0.035 + 0.01 * float(i % 3)
		var tip := base + out * (0.12 + 0.05 * float(i % 4)) + Vector3(0, 0.8 + 0.2 * float((i * 5) % 3) / 2.0, 0)
		for v in [[base - side * w, BASE_COLOR], [base + side * w, BASE_COLOR], [tip, TIP_COLOR]]:
			st.set_color(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	st.set_material(mat)
	return st.commit()
