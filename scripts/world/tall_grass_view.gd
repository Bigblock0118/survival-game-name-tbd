class_name TallGrassView
extends Node3D
## Draws tall grass (TallGrass) near the player: one MultiMeshInstance3D per
## 16x16 chunk column within RADIUS_CHUNKS and clump model (meadow, fine,
## tussock, turf from data/plants.json "models", plus seed heads on full
## seeding stands), each instance a small clump of blades scaled by how far
## the stand has grown back. Visual only:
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
## Subdued olive from docs/texture_style.md (about RGB 88, 102, 56), darker
## at the base so clumps read against the grass block top.
const TIP_COLOR := Color(0.37, 0.42, 0.23)
const BASE_COLOR := Color(0.23, 0.27, 0.14)

var world: VoxelWorld
var authority: GameAuthority
var target: Node3D            # the player: grass is drawn around it
var _meshes: Array[ArrayMesh] = []   # one per model, then the seed heads
var _cols := {}               # Vector2i chunk column -> {"nodes", "sig", "stands", "growing"}
var _seen_grass := -1
var _regrow_timer := 0.0
var _edit_timer := 0.0


func setup(w: VoxelWorld, a: GameAuthority, follow: Node3D) -> void:
	world = w
	authority = a
	target = follow
	_meshes = make_meshes()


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
			for nd in _cols[cc]["nodes"]:
				(nd as Node).queue_free()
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


## Find the stands in a chunk column: [x, top y, z, look hash, model, seeds] each.
func _scan(cc: Vector2i) -> void:
	var stands: Array = []
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.y * VoxelDefs.CHUNK
	var ws := world.world_seed
	for z in range(z0, z0 + VoxelDefs.CHUNK):
		for x in range(x0, x0 + VoxelDefs.CHUNK):
			var y := TallGrass.stand_y(world, x, z)
			if y >= 0:
				stands.append([x, y + 1, z, TallGrass.column_hash(ws, x, z), TallGrass.model_at(ws, x, z), TallGrass.seeds_at(ws, x, z)])
	var col: Dictionary = _cols.get(cc, {})
	if col.is_empty():
		var nodes: Array = []
		for m in _meshes:
			var node := MultiMeshInstance3D.new()
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = m
			node.multimesh = mm
			add_child(node)
			nodes.append(node)
		col = {"nodes": nodes}
		_cols[cc] = col
	col["sig"] = _signature(cc)
	col["stands"] = stands


func _draw(cc: Vector2i) -> void:
	var col: Dictionary = _cols[cc]
	var stands: Array = col["stands"]
	var hours := authority.clock.hours
	var h := float(TallGrass.cfg()["height_m"])
	var models: Array = TallGrass.cfg().get("models", [{"height": 1.0}])
	var per: Array = []   # per mesh: [[Transform3D, Color], ...]
	for i in _meshes.size():
		per.append([])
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
		var m: int = mini(int(s[4]), _meshes.size() - 2)
		var mh := float((models[m] as Dictionary).get("height", 1.0)) if m < models.size() else 1.0
		var hh := h * mh * g * (0.75 + r2 * 0.5)
		var basis := Basis(Vector3.UP, r2 * TAU).scaled(Vector3(0.8 + r3 * 0.5, hh, 0.8 + r3 * 0.5))
		var pos := Vector3(float(s[0]) + 0.3 + r2 * 0.4, float(s[1]), float(s[2]) + 0.3 + r3 * 0.4)
		var tint := 0.88 + r3 * 0.2
		var c := Color(tint, tint * (0.97 + r2 * 0.06), tint, 1.0)
		per[m].append([Transform3D(basis, pos), c])
		if bool(s[5]) and g >= 1.0:   # seed heads stand above a full stand
			var sb := Basis(Vector3.UP, r3 * TAU).scaled(Vector3(1.0, h * (0.9 + r3 * 0.3), 1.0))
			per[_meshes.size() - 1].append([Transform3D(sb, pos), Color(tint, tint, tint, 1.0)])
	var nodes: Array = col["nodes"]
	for i in nodes.size():
		var mm: MultiMesh = (nodes[i] as MultiMeshInstance3D).multimesh
		var list: Array = per[i]
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, list[k][0])
			mm.set_instance_color(k, list[k][1])
		(nodes[i] as Node3D).visible = not list.is_empty()
	col["growing"] = growing


## The clump meshes, 1 m tall before scaling: meadow grass (straight
## blades), fine grass (many thin blades), tussock (fewer broad blades that
## arch over), short turf, then seed heads (stems with open panicles), drawn
## on full stands that seed. Normals point up so clumps light evenly, like
## the flat-lit block tops.
static func make_meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	out.append(_clump(8, 0.035, 0.0, 1))      # meadow
	out.append(_clump(12, 0.02, 0.0, 2))      # fine
	out.append(_clump(6, 0.06, 0.55, 3))      # tussock: arching blades
	out.append(_clump(9, 0.03, 0.25, 4))      # turf
	out.append(_seed_heads())
	return out


static func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	return mat


## `blades` blades of width w leaning out; arch > 0 bends each over in two
## segments. Darker at the base so clumps read against the grass top.
static func _clump(blades: int, w0: float, arch: float, salt: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var hv := WorldGenerator.hash3(i, salt, 3, 17)
		var ang := TAU * float(i) / blades + hv * 0.8
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x)
		var base := out * (0.04 + 0.05 * hv)
		var w := w0 * (0.8 + 0.4 * WorldGenerator.hash3(i, salt, 4, 17))
		var tall := 0.75 + 0.25 * WorldGenerator.hash3(i, salt, 5, 17)
		var lean := 0.1 + 0.08 * WorldGenerator.hash3(i, salt, 6, 17) + arch * 0.4
		var tip := base + out * lean + Vector3(0, tall * (1.0 - arch * 0.35), 0)
		if arch <= 0.0:
			_tri(st, base - side * w, base + side * w, tip, BASE_COLOR, TIP_COLOR)
			continue
		# Two segments: up, then over.
		var mid := base + out * lean * 0.25 + Vector3(0, tall * 0.7, 0)
		var mid_c := BASE_COLOR.lerp(TIP_COLOR, 0.65)
		_quad(st, base - side * w, base + side * w, mid + side * w * 0.6, mid - side * w * 0.6, BASE_COLOR, mid_c)
		_tri(st, mid - side * w * 0.6, mid + side * w * 0.6, tip, mid_c, TIP_COLOR)
	st.set_material(_material())
	return st.commit()


## Three stems with open, nodding panicles of straw-coloured spikelets.
static func _seed_heads() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := Color(0.42, 0.42, 0.26)
	var seed_c := Color(0.6, 0.55, 0.36)
	for i in 3:
		var ang := TAU * float(i) / 3.0 + 0.5
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x)
		var base := out * 0.04
		var top := base + out * (0.12 + 0.05 * float(i)) + Vector3(0, 1.35 + 0.15 * float(i % 2), 0)
		_tri(st, base - side * 0.008, base + side * 0.008, top, BASE_COLOR, stem)
		for k in 6:   # spikelets hang off both sides down the top of the stem
			var u := float(k) / 6.0
			var p := top.lerp(base, u * 0.14)
			var sd := side * (1.0 if k % 2 == 0 else -1.0)
			var reach := 0.025 + 0.05 * (1.0 - absf(u - 0.35))
			var e := p + sd * reach + out * reach * 0.5 - Vector3(0, reach * 1.2, 0)
			_tri(st, p - Vector3(0, 0.012, 0), p + Vector3(0, 0.012, 0), e, stem, seed_c)
	st.set_material(_material())
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cc: Color) -> void:
	for v in [[a, ca], [b, ca], [c, cc]]:
		st.set_color(v[1])
		st.set_normal(Vector3.UP)
		st.add_vertex(v[0])


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, cl: Color, ch: Color) -> void:
	_tri(st, a, b, c, cl, ch)
	_tri(st, a, c, d, cl, ch)
