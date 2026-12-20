class_name TallGrassView
extends Node3D
## Draws tall grass (TallGrass) near the player: one MultiMeshInstance3D per
## 16x16 chunk column within DRAW_M and clump model (meadow, fine,
## tussock, turf from data/plants.json "models", plus the seeded stand drawn
## instead on full seeding stands), each instance one clump scaled by how far
## the stand has grown back. The clumps are Block's tall grass pack
## (assets/models/tall_grass, named by each model's "mesh"), sized and set
## on the block by TallGrass.fill_at, spread over it as a few tufts
## (GrassClumps), each stand its own height (TallGrass.height_at), turned
## any way, stretched and leaning a little (Block, 2026-12-20). Visual only:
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
##
## Detail levels (the performance patch, asked for by Kyle, 2026-12-20: the
## clumps within DRAW_M were about 15 million triangles, two thirds of what
## the graphics card drew). A voxel clump is 1,800 to 5,100 triangles of 3 cm
## cubes; from LOD_NEAR_M it is drawn as a lighter copy with cubes twice the
## size, and from LOD_FAR_M four times (`voxel_mesh_coarse`). Each column
## has a MultiMesh per clump shape and level, all holding the same clumps;
## the shader draws each clump at one level by its own distance and hands
## over by a dither (`_material`), and a level no clump of a column can be
## drawn at is hidden whole (`_show_levels`), which is what saves the work.

const FADE_FROM_M := 34.0     # clumps start to go beyond this distance from the camera
const FADE_TO_M := 46.0       # and none are left beyond this
const DRAW_M := 46.0          # columns with a point this near the player are drawn: every one the fade can show (34 to 41 of them; 37 before)
const KEEP_M := 54.0          # a drawn column is dropped once all of it is further than this
const APPEAR_SECONDS := 0.6   # a newly found column's clumps come in over this
const SCAN_BUDGET_US := 3000   # time a frame spends finding stands
## Detail levels: how many times larger each level's cubes are, and the
## camera distances over which a clump hands over to the next level
## ([from, to] in metres, moved per clump by up to LOD_JITTER_M either way).
const LOD_CUBES: Array[int] = [1, 2, 4]
const LOD_NEAR_M := Vector2(11.0, 13.0)
const LOD_FAR_M := Vector2(23.0, 26.0)
const LOD_JITTER_M := 2.0
const LOD_MARGIN_M := 1.0     # a level's nodes are shown this much before a clump can need them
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
var _lod_meshes: Array = []          # per detail level: its mesh for each of _meshes, null where the full one serves
var _mesh_h: Array[float] = []       # each mesh's own height in metres
var _cols := {}               # Vector2i chunk column -> {"nodes" (all), "lods" (per mesh, per level), "counts", "shown", "y0", "y1", "sig", "stands", "growing"}
var _seen_grass := -1
var _regrow_timer := 0.0
var _edit_timer := 0.0
var _job := {}                # column being scanned: {"cc", "z" (next row), "stands", "sig"}
var _appearing := {}          # Vector2i chunk column -> how far in it is (0 to 1), while under 1


func setup(w: VoxelWorld, a: GameAuthority, follow: Node3D) -> void:
	world = w
	authority = a
	target = follow
	_lod_meshes = make_lod_meshes()
	_meshes.assign(_lod_meshes[0])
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
	_show_levels()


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
## z, look hash, model, seeds, fill ([size, dx, dz]: `_placed`), height
## (TallGrass.height_at)] each. Returns true once the column is done (its stands kept for _draw).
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
				stands.append([x, TallGrass.stand_base(world, x, y, z), z, TallGrass.column_hash(ws, x, z), TallGrass.model_at(ws, x, z), TallGrass.seeds_at(ws, x, z), _placed(ws, x, y, z),
					TallGrass.height_at(ws, x, z)])
		_job["z"] = int(_job["z"]) + 1
	var col: Dictionary = _cols.get(cc, {})
	if col.is_empty():
		var nodes: Array = []
		var lods: Array = []   # per mesh: its node at each detail level (null where it has none)
		for i in _meshes.size():
			var per_level: Array = []
			for lv in _lod_meshes.size():
				var m: ArrayMesh = _lod_meshes[lv][i]
				if m == null:
					per_level.append(null)
					continue
				var node := MultiMeshInstance3D.new()
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = m
				node.multimesh = mm
				node.visible = false
				node.set_instance_shader_parameter("appear", 0.0)
				add_child(node)
				nodes.append(node)
				per_level.append(node)
			lods.append(per_level)
		col = {"nodes": nodes, "lods": lods, "counts": [], "shown": -1}
		_cols[cc] = col
		_appearing[cc] = 0.0
	col["sig"] = _job["sig"]
	col["stands"] = stands
	# How high its stands stand, for the detail levels' distances.
	var y0 := INF
	var y1 := -INF
	for s in stands:
		y0 = minf(y0, float(s[1]))
		y1 = maxf(y1, float(s[1]))
	col["y0"] = y0 if not stands.is_empty() else 0.0
	col["y1"] = y1 if not stands.is_empty() else 0.0
	_job = {}
	return true


## Where stand (x, z) on grass block y sits on its block: TallGrass.fill_at
## ([size, dx, dz]) moved by TallGrass.drift_at, the drift dropped on each
## side where the block beside it isn't open ground at the same level
## (`open_beside`), so a clump drifts over its neighbours' grass but never
## into a wall or out over a drop.
func _placed(ws: int, x: int, y: int, z: int) -> Array:
	var fill: Array = TallGrass.fill_at(ws, x, z)
	var d := TallGrass.drift_at(ws, x, z)
	var sx := int(signf(d.x))
	var sz := int(signf(d.y))
	if sx != 0 and not open_beside(world, x + sx, y, z):
		d.x = 0.0
		sx = 0
	if sz != 0 and not open_beside(world, x, y, z + sz):
		d.y = 0.0
		sz = 0
	if sx != 0 and sz != 0 and not open_beside(world, x + sx, y, z + sz):
		if absf(d.x) < absf(d.y):
			d.x = 0.0
		else:
			d.y = 0.0
	return [fill[0], float(fill[1]) + d.x, float(fill[2]) + d.y]


## Whether a clump on grass block y beside column (x, z) may lean over it:
## the column is loaded (never filled from here: reading an unfilled column
## would fill it on this thread), its block at y is ground and the one above
## is open air.
static func open_beside(w: VoxelWorld, x: int, y: int, z: int) -> bool:
	if not w.filled.has(Vector2i(x >> 4, z >> 4)) or not w.in_bounds_block(x, y + 1, z):
		return false
	return w.get_block(x, y, z) != VoxelDefs.AIR and w.get_block(x, y + 1, z) == VoxelDefs.AIR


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
		(per[int(inst[0])] as Array).append([inst[1], inst[2]])
	# Every detail level of a shape holds the same clumps: the shader draws
	# each clump at one of them.
	var lods: Array = col["lods"]
	var counts: Array = []
	for i in lods.size():
		var list: Array = per[i]
		var n := list.size()
		counts.append(n)
		# The clumps as one MultiMesh buffer (12 transform floats and 4 of
		# colour each), set whole on each level's MultiMesh.
		var buf := PackedFloat32Array()
		buf.resize(n * 16)
		for k in n:
			var xf: Transform3D = list[k][0]
			var b := xf.basis
			var o := xf.origin
			var c: Color = list[k][1]
			var at := k * 16
			buf[at] = b.x.x
			buf[at + 1] = b.y.x
			buf[at + 2] = b.z.x
			buf[at + 3] = o.x
			buf[at + 4] = b.x.y
			buf[at + 5] = b.y.y
			buf[at + 6] = b.z.y
			buf[at + 7] = o.y
			buf[at + 8] = b.x.z
			buf[at + 9] = b.y.z
			buf[at + 10] = b.z.z
			buf[at + 11] = o.z
			buf[at + 12] = c.r
			buf[at + 13] = c.g
			buf[at + 14] = c.b
			buf[at + 15] = c.a
		for node in lods[i]:
			if node == null:
				continue
			var mm: MultiMesh = (node as MultiMeshInstance3D).multimesh
			mm.instance_count = n
			if n > 0:
				mm.buffer = buf
	col["counts"] = counts
	col["shown"] = -1   # _show_levels sets what is visible
	col["growing"] = growing


## The detail levels (bit lv set) that a clump between `dmin` and `dmax`
## metres from the camera can be drawn at, given that each clump's
## hand-overs are moved by up to LOD_JITTER_M either way.
static func levels_between(dmin: float, dmax: float) -> int:
	var reach := LOD_JITTER_M + LOD_MARGIN_M
	var mask := 0
	if dmin - reach < LOD_NEAR_M.y:
		mask |= 1
	if dmax + reach > LOD_NEAR_M.x and dmin - reach < LOD_FAR_M.y:
		mask |= 2
	if dmax + reach > LOD_FAR_M.x:
		mask |= 4
	return mask


## The nearest and furthest a clump of chunk column cc, standing between
## heights y0 and y1, can be from `cam`: [nearest, furthest] in metres.
static func column_reach(cc: Vector2i, y0: float, y1: float, cam: Vector3) -> Vector2:
	var c := float(VoxelDefs.CHUNK)
	var lo := Vector3(cc.x * c, y0, cc.y * c)
	var hi := Vector3(cc.x * c + c, y1, cc.y * c + c)
	var near := cam.clamp(lo, hi)
	var far := Vector3(lo.x if cam.x - lo.x > hi.x - cam.x else hi.x, lo.y if cam.y - lo.y > hi.y - cam.y else hi.y,
		lo.z if cam.z - lo.z > hi.z - cam.z else hi.z)
	return Vector2(cam.distance_to(near), cam.distance_to(far))


## Show, of each drawn column, only the detail levels one of its clumps can
## be drawn at from where the camera is now (each frame; a node changes only
## when its column's levels do).
func _show_levels() -> void:
	var cam_pos := target.global_position if target.is_inside_tree() else target.position
	if is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			cam_pos = cam.global_position
	for cc in _cols:
		var col: Dictionary = _cols[cc]
		if not col.has("stands"):
			continue
		var reach := column_reach(cc, float(col["y0"]), float(col["y1"]), cam_pos)
		var mask := levels_between(reach.x, reach.y)
		if mask == int(col["shown"]):
			continue
		col["shown"] = mask
		var lods: Array = col["lods"]
		var counts: Array = col["counts"]
		for i in lods.size():
			var n: int = counts[i] if i < counts.size() else 0
			var per_level: Array = lods[i]
			# A shape with no lighter copies is drawn whole by its one node.
			var only: bool = per_level.count(null) == per_level.size() - 1
			for lv in per_level.size():
				var node = per_level[lv]
				if node == null:
					continue
				(node as Node3D).visible = n > 0 and (only or (mask & (1 << lv)) != 0)


## How stand s (as _scan_rows finds it) grown back to g is drawn: [mesh
## index, Transform3D, Color]; pressed flat where `pressed` (_pressed) has
## something lying on its block. h and models: TallGrass.cfg()'s height_m
## and models.
func _stand_instance(s: Array, g: float, pressed: Dictionary, h: float, models: Array) -> Array:
	var r: float = s[3]
	var r2 := fposmod(r * 7.31, 1.0)
	var r3 := fposmod(r * 13.7, 1.0)
	var r4 := fposmod(r * 29.3, 1.0)
	var r5 := fposmod(r * 53.9, 1.0)
	var m: int = mini(int(s[4]), _meshes.size() - 2)
	var mh := float((models[m] as Dictionary).get("height", 1.0)) if m < models.size() else 1.0
	if bool(s[5]) and g >= 1.0:   # a full seeding stand shows its seed stalks
		m = _meshes.size() - 1
		mh = 1.2
	var fill: Array = s[6]
	var size := float(fill[0])
	var look: Dictionary = TallGrass.cfg()
	# Each stand its own height (TallGrass.height_at: taller and shorter
	# patches, and each stand swung again; Block, 2026-12-20). Smaller tufts
	# on thin ground are a little shorter too.
	var tall := float(s[7]) if s.size() > 7 else 1.0
	var hh := h * mh * g * tall * lerpf(0.8, 1.0, size) / _mesh_h[m]
	# Turned any way (the spread clumps stay within "clump_spread" within_m of the
	# middle, so inside the block whichever way they face), and a little
	# wider one way than the other ("stretch").
	var stretch := float(look.get("stretch", 0.0)) * (r3 * 2.0 - 1.0)
	var wide := size   # the clump stays within its block: never wider
	var at := Vector2i(int(s[0]), int(s[2]))
	var flat := pressed.has(at) and absf(float(pressed[at]) - float(s[1])) < 0.6
	if flat:
		hh *= GroundLook.GRASS_FLAT   # something lies here: the stand is pressed flat
		wide = minf(wide * GroundLook.GRASS_WIDE, 1.0)
	var basis := Basis(Vector3.UP, r2 * TAU) * Basis.from_scale(Vector3(wide * (1.0 + stretch), hh, wide * (1.0 - stretch)))
	# Leaning a little one way ("lean": how far the top moves per metre up).
	if not flat:
		var la := r4 * TAU
		var lean := float(look.get("lean", 0.0)) * r5
		basis.y += Vector3(cos(la), 0.0, sin(la)) * lean * hh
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


## The clump meshes at each detail level: [level 0, level 1, ...], each a
## list like make_meshes()'s. A voxel clump has a lighter copy at each
## further level (LOD_CUBES); any other clump is null there and its level 0
## mesh is drawn at every distance.
static func make_lod_meshes() -> Array:
	var names: Array = []
	for m in TallGrass.cfg().get("models", []):
		names.append(String((m as Dictionary).get("mesh", "")))
	names.append(String(TallGrass.cfg().get("seeded_mesh", "")))
	var plain := make_meshes()
	var out: Array = []
	for lv in LOD_CUBES.size():
		var level: Array = []
		for i in plain.size():
			var key := String(names[i]).trim_prefix(VoxelItems.PATH)
			var voxel := String(names[i]).begins_with(VoxelItems.PATH) and VoxelItems.has_scene(key)
			if not voxel:
				level.append(plain[i] if lv == 0 else null)
			elif lv == 0:
				level.append(voxel_mesh(key, 0))
			else:
				level.append(voxel_mesh_coarse(key, LOD_CUBES[lv], lv))
		out.append(level)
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
## the art generator's scenes_voxel.py in the pack clump's frame), spread
## over its block as a few tufts (`clump_cells`), rebuilt with this view's
## material: its cell colours are already the style guide's olive and drawn
## as given, and its normals lean up like the pack clumps'. The cubes are
## closed, so back faces are culled as they are. Null when there is no such
## scene.
static func voxel_mesh(key: String, level := -1) -> ArrayMesh:
	var sc := clump_cells(key)
	if sc.is_empty() or (sc["cells"] as Dictionary).is_empty():
		return null
	var src := VoxelItems.grid_mesh(sc["cells"], float(sc["v"]), Vector3.ZERO)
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
		out.surface_set_material(out.get_surface_count() - 1, _material(true, level))
	return out


## The cells of voxel clump `key` as they are drawn: {"v": cell size,
## "cells": Vector3i -> Color (sRGB)}, spread over the block as a few tufts
## by GrassClumps.spread (tall_grass "clump_spread"; Block, 2026-12-20), each
## clump shape its own way. {} when there is no such scene.
static func clump_cells(key: String) -> Dictionary:
	var sc := VoxelItems.scene_cells(key)
	if sc.is_empty():
		return sc
	var cfg: Dictionary = TallGrass.cfg().get("clump_spread", {})
	return {"v": sc["v"], "cells": GrassClumps.spread(sc["cells"], float(sc["v"]), absi(hash(key)) % 100003, cfg)}


## A lighter copy of voxel clump `key` for further off (detail level
## `level`): its cells gathered `by` to a side into larger cubes, each the
## mean colour of the cells in it, and the flat runs of faces between them
## drawn as one quad each (the corners carry the colours of the cubes there).
## Same frame, normals and material as voxel_mesh's. Null when there is no
## such scene.
static func voxel_mesh_coarse(key: String, by: int, level: int) -> ArrayMesh:
	var sc := clump_cells(key)
	if sc.is_empty() or (sc["cells"] as Dictionary).is_empty():
		return null
	var v := float(sc["v"]) * float(by)
	var sums := {}   # coarse cell -> [colour sum, cells]
	var fine: Dictionary = sc["cells"]
	for k: Vector3i in fine:
		var ck := Vector3i(floori(float(k.x) / by), floori(float(k.y) / by), floori(float(k.z) / by))
		var e: Array = sums.get(ck, [Color(0, 0, 0, 0), 0])
		var fc: Color = fine[k]
		var was: Color = e[0]
		e[0] = Color(was.r + fc.r, was.g + fc.g, was.b + fc.b, 1.0)
		e[1] = int(e[1]) + 1
		sums[ck] = e
	var cells := {}   # coarse cell -> Color (linear, as VoxelItems.grid_mesh draws them)
	for ck: Vector3i in sums:
		var n := float(sums[ck][1])
		var sum: Color = sums[ck][0]
		cells[ck] = Color(sum.r / n, sum.g / n, sum.b / n, 1.0).srgb_to_linear()
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for ax in 3:
		var ua := (ax + 1) % 3
		var va := (ax + 2) % 3
		for sgn: int in [1, -1]:
			var dir := Vector3i.ZERO
			dir[ax] = sgn
			var normal := (Vector3(dir) * 0.35 + Vector3.UP).normalized()
			# The faces that show on this side, by slice along the axis.
			var slices := {}   # slice -> {Vector2i(u, v): true}
			for ck: Vector3i in cells:
				if cells.has(ck + dir):
					continue
				if not slices.has(ck[ax]):
					slices[ck[ax]] = {}
				(slices[ck[ax]] as Dictionary)[Vector2i(ck[ua], ck[va])] = true
			for sl: int in slices:
				var mask: Dictionary = slices[sl]
				var keys: Array = mask.keys()
				keys.sort()
				var used := {}
				for k0: Vector2i in keys:
					if used.has(k0):
						continue
					var w := 1
					while mask.has(k0 + Vector2i(w, 0)) and not used.has(k0 + Vector2i(w, 0)):
						w += 1
					var hgt := 1
					var grow := true
					while grow:
						for i in w:
							var q := k0 + Vector2i(i, hgt)
							if not mask.has(q) or used.has(q):
								grow = false
								break
						if grow:
							hgt += 1
					for j in hgt:
						for i in w:
							used[k0 + Vector2i(i, j)] = true
					var plane := (float(sl) + (1.0 if sgn > 0 else 0.0)) * v
					# Corners (u, v) with the cell whose colour each takes;
					# wound clockwise seen from outside, like grid_mesh's.
					var cu: Array[int] = [k0.x, k0.x, k0.x + w, k0.x + w]
					var cv: Array[int] = [k0.y, k0.y + hgt, k0.y + hgt, k0.y]
					if sgn < 0:
						cu = [k0.x, k0.x + w, k0.x + w, k0.x]
						cv = [k0.y, k0.y, k0.y + hgt, k0.y + hgt]
					var base := verts.size()
					for c in 4:
						var p := Vector3.ZERO
						p[ax] = plane
						p[ua] = float(cu[c]) * v
						p[va] = float(cv[c]) * v
						verts.append(p)
						nrm.append(normal)
						var cell := Vector3i.ZERO
						cell[ax] = sl
						cell[ua] = mini(cu[c], k0.x + w - 1)
						cell[va] = mini(cv[c], k0.y + hgt - 1)
						cols.append(cells[cell])
					idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, _material(true, level))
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
## `level` 0 and up makes it a detail level's material: its clumps are drawn
## only over that level's distances and handed over by a dither (LOD_*;
## fade_dither.gdshaderinc); -1 is a clump drawn at every distance.
static func _material(back_only := false, level := -1) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/tall_grass_back.gdshader" if back_only else "res://scripts/world/tall_grass.gdshader")
	mat.set_shader_parameter("grass_fade", Vector2(FADE_FROM_M, FADE_TO_M))
	if level >= 0:
		var bands: Array[Vector2] = [LOD_NEAR_M, LOD_FAR_M]
		mat.set_shader_parameter("fade_jitter", LOD_JITTER_M)
		if level > 0:
			mat.set_shader_parameter("fade_in", bands[level - 1])
		if level < bands.size():
			mat.set_shader_parameter("fade_out", bands[level])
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
