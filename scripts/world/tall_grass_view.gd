class_name TallGrassView
extends Node3D
## Draws tall grass (TallGrass) near the player: one MultiMeshInstance3D per
## 16x16 chunk column within DRAW_M and clump model (meadow, fine,
## tussock, turf from data/plants.json "models", plus the seeded stand drawn
## instead on full seeding stands), each instance one clump scaled by how far
## the stand has grown back. The clumps are Block's tall grass pack
## (assets/models/tall_grass, named by each model's "mesh"), sized and set
## on the block by TallGrass.fill_at and turned by quarter turns only so they
## stay inside it. Visual only:
## reads the world and GameAuthority.grass, never changes them.
##
## Stand positions per chunk column are cached and found again only when a
## chunk in that column is edited (ChunkData.version, compared every
## EDIT_CHECK_SECONDS rather than every frame). Columns with pulled
## stands redraw when the grass state changes, and every REGROW_SECONDS while
## they grow back. Columns are scanned a few rows a frame (SCAN_BUDGET_US),
## nearest first.
##
## Where something lies on a stand (an item entity on that block), the stand
## is drawn pressed flat (GroundLook.GRASS_FLAT), so whatever was dropped in
## the grass can be seen (Block, 2026-12-19). The block of a wild plant or a
## thing set up on the ground grows no tall grass: it stands in the grass's
## place, so the two are never drawn one inside the other (asked for by Kyle,
## 2026-12-20; TallGrass.cleared_at). Each drawn column keeps the ids of the
## items, plants and placed things on it, compared every EDIT_CHECK_SECONDS.
##
## Grass comes in smoothly (Block, 2026-12-19: it popped in a 16 m square at
## a time). Every column with a point within DRAW_M of the player is drawn, so
## the grass reaches the same distance all round, and the shader
## (grass_sway.gdshaderinc) brings each clump in between FADE_FROM_M and
## FADE_TO_M of the camera: it rises out of the ground and fills in by a
## dither, each clump at its own distance. A column found late (a new game,
## a respawn, running) comes in over APPEAR_SECONDS the same way.

const FADE_FROM_M := 34.0     # clumps start to go beyond this distance from the camera
const FADE_TO_M := 46.0       # and none are left beyond this
const DRAW_M := 46.0          # columns with a point this near the player are drawn: every one the fade can show (34 to 41 of them; 37 before)
const KEEP_M := 54.0          # a drawn column is dropped once all of it is further than this
const APPEAR_SECONDS := 0.6   # a newly found column's clumps come in over this
const SCAN_BUDGET_US := 3000   # time a frame spends finding stands
const REGROW_SECONDS := 4.0
const EDIT_CHECK_SECONDS := 0.5   # how often chunk edit versions are compared
## Subdued olive from docs/texture_style.md (about RGB 88, 102, 56), darker
## at the base so clumps read against the grass block top.
const TIP_COLOR := Color(0.37, 0.42, 0.23)
const BASE_COLOR := Color(0.23, 0.27, 0.14)

var world: VoxelWorld
var authority: GameAuthority
var target: Node3D            # the player: grass is drawn around it
const MESH_DIR := "res://assets/models/tall_grass/"
var _meshes: Array[ArrayMesh] = []   # one per model, then the seeded stand
var _mesh_h: Array[float] = []       # each mesh's own height in metres
var _cols := {}               # Vector2i chunk column -> {"nodes", "sig", "stands", "growing"}
var _seen_grass := -1
var _regrow_timer := 0.0
var _edit_timer := 0.0
var _job := {}                # column being scanned: {"cc", "z" (next row), "stands", "sig"}
var _appearing := {}          # Vector2i chunk column -> how far in it is (0 to 1), while under 1


func setup(w: VoxelWorld, a: GameAuthority, follow: Node3D) -> void:
	world = w
	authority = a
	target = follow
	_meshes = make_meshes()
	for m in _meshes:
		_mesh_h.append(maxf(m.get_aabb().size.y, 0.05))


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("tall grass (TallGrassView)", t0)   # F10 report: where frame time goes


func _process_step(delta: float) -> void:
	if world == null or target == null:
		return
	var p := target.global_position if target.is_inside_tree() else target.position
	_step_appearing(delta)
	# Columns to draw, and the wider set a drawn column is kept in, so one on
	# the line isn't found again with every step back and forth.
	var want := {}
	for cc in columns_within(p, DRAW_M):
		if world.in_map_column(cc.x, cc.y):
			want[cc] = true
	for cc in _cols.keys():
		if not want.has(cc):
			if column_distance(cc, p) <= KEEP_M:
				want[cc] = true
				continue
			for nd in _cols[cc]["nodes"]:
				(nd as Node).queue_free()
			_cols.erase(cc)
			_appearing.erase(cc)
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
	if not _job.is_empty() and not want.has(_job["cc"]):
		_job = {}   # walked away from it
	if not _job.is_empty():
		todo.append([-1.0, _job["cc"], true])   # finish the column begun first
	for cc in want:
		if not _job.is_empty() and cc == _job["cc"]:
			continue
		var col: Dictionary = _cols.get(cc, {})
		if col.is_empty() or (check_edits and int(col["sig"]) != _signature(cc)):
			todo.append([column_distance(cc, p), cc, true])
		elif (grass_changed or regrow) and (col["growing"] or _has_cut(cc)):
			todo.append([column_distance(cc, p), cc, false])
		elif check_edits and col.has("stands") and int(col.get("isig", 0)) != _item_sig(cc):
			todo.append([column_distance(cc, p), cc, false])   # something dropped or picked up
	todo.sort_custom(func(x, y): return x[0] < y[0])
	var t0 := Time.get_ticks_usec()
	for t in todo:
		var cc: Vector2i = t[1]
		if t[2]:
			# Columns are scanned a few rows a frame, nearest first, one at a
			# time (a whole column at once held a frame for about 15 ms).
			if _job.is_empty():
				_job = {"cc": cc, "z": 0, "stands": [], "sig": _signature(cc)}
			elif _job["cc"] != cc:
				continue
			if not _scan_rows(t0):
				continue
		_draw(cc)


## Horizontal distance from p to the nearest point of chunk column cc.
static func column_distance(cc: Vector2i, p: Vector3) -> float:
	var c := float(VoxelDefs.CHUNK)
	var dx := maxf(0.0, maxf(cc.x * c - p.x, p.x - (cc.x + 1) * c))
	var dz := maxf(0.0, maxf(cc.y * c - p.z, p.z - (cc.y + 1) * c))
	return Vector2(dx, dz).length()


## The chunk columns with a point within r metres of p: every spot that near
## lies in one of them, so the grass ends at the same distance all round.
static func columns_within(p: Vector3, r: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := float(VoxelDefs.CHUNK)
	for cz in range(floori((p.z - r) / c), floori((p.z + r) / c) + 1):
		for cx in range(floori((p.x - r) / c), floori((p.x + r) / c) + 1):
			var cc := Vector2i(cx, cz)
			if column_distance(cc, p) <= r:
				out.append(cc)
	return out


## Bring newly found columns in (the shader's `appear`, per node).
func _step_appearing(delta: float) -> void:
	for cc in _appearing.keys():
		var a := minf(1.0, float(_appearing[cc]) + delta / APPEAR_SECONDS)
		if not _cols.has(cc):
			_appearing.erase(cc)
			continue
		for nd in _cols[cc]["nodes"]:
			(nd as GeometryInstance3D).set_instance_shader_parameter("appear", a)
		if a >= 1.0:
			_appearing.erase(cc)
		else:
			_appearing[cc] = a


## Sum of the edit versions of the chunks in a chunk column.
func _signature(cc: Vector2i) -> int:
	var s := 0
	for cy in world.size_chunks.y:
		s += world.chunk_at(Vector3i(cc.x, cy, cc.y)).version * (cy + 1)
	return s


## The ids of the items lying in chunk column cc, sorted.
func _items_in(cc: Vector2i) -> Array:
	if authority == null or authority.entities == null:
		return []
	return authority.entities.item_ids_in_square(Vector2(cc.x * VoxelDefs.CHUNK, cc.y * VoxelDefs.CHUNK), float(VoxelDefs.CHUNK))


## The ids of the plants and placed things standing in chunk column cc
## (TallGrass.clears), sorted.
func _clearing_in(cc: Vector2i) -> Array:
	if authority == null or authority.entities == null:
		return []
	var out: Array = []
	for id in authority.entities.ids_in_square(Vector2(cc.x * VoxelDefs.CHUNK, cc.y * VoxelDefs.CHUNK), float(VoxelDefs.CHUNK)):
		if TallGrass.clears(authority.entities.get_entity(int(id))):
			out.append(id)
	return out


func _item_sig(cc: Vector2i) -> int:
	return hash([_items_in(cc), _clearing_in(cc)])


## Blocks (x, z) where the entities `ids` lie, with the height each lies
## at: the stands under items are drawn pressed flat, those under plants not
## at all.
func _pressed(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		var p: Vector3 = authority.entities.get_entity(int(id)).get("pos", Vector3.ZERO)
		out[Vector2i(floori(p.x), floori(p.z))] = p.y
	return out


func _has_cut(cc: Vector2i) -> bool:
	for k in authority.grass["cut"]:
		if floori(float(k.x) / VoxelDefs.CHUNK) == cc.x and floori(float(k.y) / VoxelDefs.CHUNK) == cc.y:
			return true
	return false


## Find the stands in the chunk column being scanned (`_job`), a row of
## blocks at a time until SCAN_BUDGET_US has passed since `t0`: [x, top y,
## z, look hash, model, seeds, fill ([size, dx, dz] from TallGrass.fill_at)]
## each. Returns true once the column is done (its stands kept for _draw).
func _scan_rows(t0: int) -> bool:
	var cc: Vector2i = _job["cc"]
	var stands: Array = _job["stands"]
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.y * VoxelDefs.CHUNK
	var ws := world.world_seed
	while int(_job["z"]) < VoxelDefs.CHUNK:
		if Time.get_ticks_usec() - t0 >= SCAN_BUDGET_US:
			return false
		var z := z0 + int(_job["z"])
		for x in range(x0, x0 + VoxelDefs.CHUNK):
			var y := TallGrass.stand_y(world, x, z)
			if y >= 0:
				stands.append([x, TallGrass.stand_base(world, x, y, z), z, TallGrass.column_hash(ws, x, z), TallGrass.model_at(ws, x, z), TallGrass.seeds_at(ws, x, z), TallGrass.fill_at(ws, x, z)])
		_job["z"] = int(_job["z"]) + 1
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
			node.set_instance_shader_parameter("appear", 0.0)
			add_child(node)
			nodes.append(node)
		col = {"nodes": nodes}
		_cols[cc] = col
		_appearing[cc] = 0.0
	col["sig"] = _job["sig"]
	col["stands"] = stands
	_job = {}
	return true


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
	var ids := _items_in(cc)
	var plants := _clearing_in(cc)
	col["isig"] = hash([ids, plants])
	var pressed := _pressed(ids)
	var cleared := _pressed(plants)   # blocks a plant or placed thing stands on grow no grass
	for s in stands:
		var at := Vector2i(int(s[0]), int(s[2]))
		if cleared.has(at) and absf(float(cleared[at]) - float(s[1])) < 0.6:
			continue
		var g := TallGrass.growth(authority.grass, int(s[0]), int(s[2]), hours)
		if g < 1.0:
			growing = true
		if g < 0.05:
			continue
		var inst := _stand_instance(s, g, pressed, h, models)
		per[int(inst[0])].append([inst[1], inst[2]])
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


## How stand s (as _scan_rows finds it) grown back to g is drawn: [mesh
## index, Transform3D, Color]; pressed flat where `pressed` (_pressed) has
## something lying on its block. h and models: TallGrass.cfg()'s height_m
## and models.
func _stand_instance(s: Array, g: float, pressed: Dictionary, h: float, models: Array) -> Array:
	var r: float = s[3]
	var r2 := fposmod(r * 7.31, 1.0)
	var r3 := fposmod(r * 13.7, 1.0)
	var m: int = mini(int(s[4]), _meshes.size() - 2)
	var mh := float((models[m] as Dictionary).get("height", 1.0)) if m < models.size() else 1.0
	if bool(s[5]) and g >= 1.0:   # a full seeding stand shows its seed stalks
		m = _meshes.size() - 1
		mh = 1.2
	var fill: Array = s[6]
	var size := float(fill[0])
	# Smaller tufts on thin ground are a little shorter too.
	var hh := h * mh * g * (0.85 + r2 * 0.3) * lerpf(0.8, 1.0, size) / _mesh_h[m]
	var wide := (0.92 + r3 * 0.08) * size   # the pack stays within its block: never wider
	var at := Vector2i(int(s[0]), int(s[2]))
	if pressed.has(at) and absf(float(pressed[at]) - float(s[1])) < 0.6:
		hh *= GroundLook.GRASS_FLAT   # something lies here: the stand is pressed flat
		wide = minf(wide * GroundLook.GRASS_WIDE, 1.0)
	var basis := Basis(Vector3.UP, float(int(r2 * 4.0)) * PI * 0.5).scaled(Vector3(wide, hh, wide))
	var pos := Vector3(float(s[0]) + 0.5 + float(fill[1]), float(s[1]), float(s[2]) + 0.5 + float(fill[2]))
	var tint := 0.9 + r3 * 0.18
	var c := Color(tint, tint * (0.97 + r2 * 0.06), tint, 1.0)
	return [m, Transform3D(basis, pos), c]


## The clump meshes: one per model in data/plants.json (its "mesh" from
## Block's pack), then the seeded stand ("seeded_mesh"). A model without a
## mesh, or whose file is missing, falls back to drawn blades (meadow, fine,
## tussock, turf, and seed heads), 1 m tall before scaling.
static func make_meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var models: Array = TallGrass.cfg().get("models", [])
	var fallback := [[8, 0.035, 0.0], [12, 0.02, 0.0], [6, 0.06, 0.55], [9, 0.03, 0.25]]
	for i in models.size():
		var pm := pack_mesh(String((models[i] as Dictionary).get("mesh", "")))
		if pm == null:
			var f: Array = fallback[mini(i, fallback.size() - 1)]
			pm = _clump(int(f[0]), float(f[1]), float(f[2]), i + 1)
		out.append(pm)
	var seeded := pack_mesh(String(TallGrass.cfg().get("seeded_mesh", "")))
	out.append(seeded if seeded != null else _seed_heads())
	return out


## A clump from Block's tall grass pack (a .glb scene holding one
## vertex-coloured mesh), rebuilt with this view's material. Its colours are
## linear in the file; they are taken to sRGB like the drawn blades and pulled
## a little toward the style guide's subdued olive. Normals lean up so a clump
## lights evenly, like the flat-lit block tops. Null when there is no such file.
static func pack_mesh(name: String) -> ArrayMesh:
	if name == "":
		return null
	if name.begins_with(VoxelItems.PATH):
		return voxel_mesh(name.trim_prefix(VoxelItems.PATH))
	var path := MESH_DIR + name + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var root := ps.instantiate()
	var found := root.find_children("*", "MeshInstance3D", true, false)
	var out: ArrayMesh = null
	if not found.is_empty():
		var src: Mesh = (found[0] as MeshInstance3D).mesh
		out = ArrayMesh.new()
		for si in src.get_surface_count():
			var a := src.surface_get_arrays(si)
			if a[Mesh.ARRAY_INDEX] == null or a[Mesh.ARRAY_COLOR] == null:
				continue
			var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
			for k in cols.size():
				cols[k] = olive(cols[k].linear_to_srgb())
			a[Mesh.ARRAY_COLOR] = cols
			var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for k in nrm.size():
				nrm[k] = (nrm[k] * 0.35 + Vector3.UP).normalized()
			# Each blade twice, once wound each way, so both sides face front
			# and keep their upward normals (a double-sided material would
			# flip the back's normals down and draw it black).
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var both := PackedInt32Array(idx)
			for k in range(0, idx.size() - 2, 3):
				both.append_array([idx[k], idx[k + 2], idx[k + 1]])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
			arr[Mesh.ARRAY_NORMAL] = nrm
			arr[Mesh.ARRAY_COLOR] = cols
			arr[Mesh.ARRAY_INDEX] = both
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat := _material(true)
			out.surface_set_material(out.get_surface_count() - 1, mat)
	root.free()
	return out


## A voxel clump (question 702: VoxelItems scene "grass.<name>", built by
## the art generator's scenes_voxel.py in the pack clump's frame), rebuilt
## with this view's material: its cell colours are already the style guide's
## olive and drawn as given, and its normals lean up like
## the pack clumps'. The cubes are closed, so back faces are culled as they
## are. Null when there is no such scene.
static func voxel_mesh(key: String) -> ArrayMesh:
	if not VoxelItems.has_scene(key):
		return null
	var src := VoxelItems.mesh(key)
	if src == null:
		return null
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for k in nrm.size():
			nrm[k] = (nrm[k] * 0.35 + Vector3.UP).normalized()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_COLOR] = cols
		if a[Mesh.ARRAY_INDEX] != null:
			arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, _material(true))
	return out


## Pulls a pack colour toward the subdued olive of docs/texture_style.md:
## a little less saturated, a touch warmer and darker, and the palest straw
## (the seed stalks) held down so it doesn't read as white in sunlight.
static func olive(c: Color) -> Color:
	var grey := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	var d := Color(grey, grey, grey).lerp(c, 0.78)
	var k := 0.86 - maxf(0.0, grey - 0.45) * 0.5
	return Color(clampf(d.r * 1.06 * k, 0, 1), clampf(d.g * 0.98 * k, 0, 1), clampf(d.b * 1.04 * k, 0, 1), 1.0)


## Vertex-coloured grass that sways in the wind (grass_sway.gdshaderinc);
## `back_only` culls back faces, for pack meshes wound both ways.
static func _material(back_only := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/tall_grass_back.gdshader" if back_only else "res://scripts/world/tall_grass.gdshader")
	mat.set_shader_parameter("grass_fade", Vector2(FADE_FROM_M, FADE_TO_M))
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
