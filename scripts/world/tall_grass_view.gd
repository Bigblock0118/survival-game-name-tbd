class_name TallGrassView
extends Node3D
## Draws tall grass (TallGrass) near the player. A stand is drawn as a few
## small tufts scattered over its block (GrassTufts; Block, 2026-12-20: grass
## should spread over its block, placement looked too uniform, and sparse
## areas and a transition from one block to the next were missing). Each
## clump shape of data/plants.json "models" (meadow, fine, tussock, turf from
## Block's tall grass pack, plus the seeded stand) is cut into tufts; thick
## ground shows many tall ones a block, thin ground one short one
## (TallGrass.thick_at), on spots that ignore the block grid
## (GrassTufts.scatter), each turned its own way, its own height and width
## and leaning a little. A tuft's foot stays on its own block; its blades may
## lean over the next block where that is open ground, never into a wall.
## There is one MultiMeshInstance3D per 16x16 chunk column within DRAW_M,
## clump shape and detail level, as before: the tufts of a shape are
## instances of one tuft mesh, picked per column from the tufts its clump was
## cut into, so there is nothing more to draw. Visual only:
## reads the world and GameAuthority.grass, never changes them.
##
## Stand positions per chunk column are cached and found again only when a
## chunk in that column is edited (ChunkData.version, compared every
## EDIT_CHECK_SECONDS rather than every frame). Columns with pulled
## stands redraw when the grass state changes, and every REGROW_SECONDS while
## they grow back. Columns are scanned a few rows a frame (SCAN_BUDGET_US),
## nearest first; the scan lays every tuft out once, and a redraw (a stand
## pulled, growing back or pressed flat) only changes those stands' tufts.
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
var _pool: Array = []         # per clump shape (one per model, then the seeded stand): its tuft meshes, each at every detail level (make_tuft_meshes)
var _clump_h: Array[float] = []      # each clump shape's own height in metres, before it was cut into tufts
var _whole: Array[bool] = []         # clump shapes drawn whole, one to a stand in its block's middle (not voxel scenes, or "tufts" 1)
var _cols := {}               # Vector2i chunk column -> {"nodes" (all), "lods" (per shape, per level), "counts", "shown", "y0", "y1", "sig", "stands", "tufts", "bases", "base", "bufs", "growing"}
var _seen_grass := -1
var _regrow_timer := 0.0
var _edit_timer := 0.0
var _job := {}                # column being scanned (_new_job)
var _appearing := {}          # Vector2i chunk column -> how far in it is (0 to 1), while under 1


func setup(w: VoxelWorld, a: GameAuthority, follow: Node3D) -> void:
	world = w
	authority = a
	target = follow
	_pool = make_tuft_meshes()
	_clump_h = clump_heights()
	GrassTufts.scatter()   # made here, behind the loading screen, not on the first column scanned
	_whole.clear()
	for i in _pool.size():
		_whole.append(not is_voxel_shape(i) or shape_tufts(i) <= 1)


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
				_job = _new_job(cc)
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


## A scan of chunk column cc, not begun: "z" the next row of blocks,
## "stands" [x, base y, z] each, "tufts" Vector2i(x, z) -> PackedInt32Array
## (three numbers for each tuft of the stand: its clump shape, its place
## among that shape's tufts, and its place among those drawn far off, or
## -1), "bases" Vector2i(x, z) -> the stand's base y, "base" the tufts of
## each clump shape as one MultiMesh buffer (12 transform floats and 4 of
## colour each), "far" the same for the furthest detail level, which draws
## only the first "far_most" tufts of a stand. The settings every stand of
## the column reads are kept with it.
func _new_job(cc: Vector2i) -> Dictionary:
	var c := TallGrass.cfg()
	var tc := GrassTufts.cfg()
	var sc := GrassTufts.scatter()
	var base: Array = []
	var far: Array = []
	for i in _pool.size():
		base.append(PackedFloat32Array())
		far.append(PackedFloat32Array())
	var mh: Array[float] = []
	for m in c.get("models", [{"height": 1.0}]):
		mh.append(float((m as Dictionary).get("height", 1.0)))
	var width: Array = tc.get("width", [1.0, 1.0])
	return {"cc": cc, "z": 0, "stands": [], "tufts": {}, "bases": {}, "base": base, "far": far, "sig": _signature(cc),
		"shape_of": model_shapes(), "far_most": maxi(1, int(tc.get("far_most", 99))),
		"h": float(c["height_m"]), "mh": mh, "tile": int(sc["tile"]), "per": int(sc["per"]), "pts": sc["pts"], "rnd": sc["rnd"],
		"edge": clampf(float(tc.get("edge_m", 0.14)), 0.0, 0.45), "wall": clampf(float(tc.get("wall_m", 0.3)), 0.0, 0.5),
		"jitter": float(tc.get("height_jitter", 0.0)), "curve": float(tc.get("count_curve", 1.0)), "thin": float(tc.get("thin_height", 1.0)), "thin_w": float(tc.get("thin_width", 1.0)),
		"w0": float(width[0]), "w1": float(width[1]), "lean": float(tc.get("lean", 0.0)),
		"seeded_h": float(tc.get("seeded_height", 1.2)), "seeded_every": maxi(1, int(tc.get("seeded_every", 2)))}


## Find the stands in the chunk column being scanned (`_job`) and lay out
## their tufts (`_add_stand`), a row of blocks at a time until
## SCAN_BUDGET_US has passed since `t0`. Returns true once the column is
## done (its stands and tufts kept for _draw).
func _scan_rows(t0: int) -> bool:
	var cc: Vector2i = _job["cc"]
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.y * VoxelDefs.CHUNK
	var ws := world.world_seed
	while int(_job["z"]) < VoxelDefs.CHUNK:
		if Time.get_ticks_usec() - t0 >= SCAN_BUDGET_US:
			return false
		var z := z0 + int(_job["z"])
		for x in range(x0, x0 + VoxelDefs.CHUNK):
			if not world.in_bounds_block(x, 0, z):
				continue
			var ld := TallGrass.local_density(ws, x, z)
			var d := TallGrass.site_density_from(world, x, z, ld)
			var y := TallGrass.stand_y_for(world, x, z, d)
			if y >= 0:
				_add_stand(_job, x, y, z, ld, d)
		_job["z"] = int(_job["z"]) + 1
	var stands: Array = _job["stands"]
	var col: Dictionary = _cols.get(cc, {})
	if col.is_empty():
		var nodes: Array = []
		var lods: Array = []   # per clump shape: its node at each detail level (null where it has none)
		for i in _pool.size():
			# Each column draws a shape's tufts as one of the tufts its clump
			# was cut into, so columns side by side don't share one tuft.
			var variants: Array = _pool[i]
			var levels: Array = variants[int(WorldGenerator.hash3(cc.x, 400 + i, cc.y, world.world_seed) * float(variants.size())) % variants.size()]
			var per_level: Array = []
			for lv in levels.size():
				var m: ArrayMesh = levels[lv]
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
	col["tufts"] = _job["tufts"]
	col["bases"] = _job["bases"]
	col["base"] = _job["base"]
	col["far"] = _job["far"]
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


## Lay out the tufts of the stand on grass block (x, y, z) into scan `job`:
## how many by how thick the grass is there (TallGrass.thick_at,
## GrassTufts.count_for), each on its block's next spot of the scatter
## (GrassTufts.scatter), turned, sized and leaning its own way from the
## numbers baked with the spot and the stand's own hash. Thin grass is
## shorter and narrower ("thin_height", "thin_width"), heights swing in
## patches (TallGrass.height_at) and per tuft ("height_jitter"). On a full seeding stand every
## "seeded_every"th tuft is the seeded one. Spots keep "edge_m" from the
## block's sides, and "wall_m" from a side where the next block isn't open
## (`_closed`), so blades lean over open ground only.
## ld, d: TallGrass.local_density and site_density there.
func _add_stand(job: Dictionary, x: int, y: int, z: int, ld: float, d: float) -> void:
	var ws := world.world_seed
	var base_y := TallGrass.stand_base(world, x, y, z)
	var r := TallGrass.column_hash(ws, x, z)
	var shape_of: Array[int] = job["shape_of"]
	var m := mini(TallGrass.model_at(ws, x, z, ld), shape_of.size() - 2)
	var seeds := TallGrass.seeds_at(ws, x, z, m)
	var shape := shape_of[m]
	var seeded_shape := shape_of[shape_of.size() - 1]
	var far_most: int = job["far_most"]
	var fars: Array = job["far"]
	var thick := TallGrass.thick_at(ws, x, z, d)
	var fill: Array = TallGrass.fill_at(ws, x, z, ld)
	var size := float(fill[0])
	var mhs: Array[float] = job["mh"]
	var mh := mhs[m] if m < mhs.size() else 1.0
	var tall := float(job["h"]) * TallGrass.height_at(ws, x, z) * lerpf(float(job["thin"]), 1.0, thick)
	var thin_w := lerpf(float(job["thin_w"]), 1.0, thick)
	var per: int = job["per"]
	var n := GrassTufts.count_for(thick, fposmod(r * 91.7, 1.0), per, float(job["curve"]))
	if _whole[shape]:
		n = 1
	var edge: float = job["edge"]
	var lo := Vector2(edge, edge)
	var hi := Vector2(1.0 - edge, 1.0 - edge)
	var closed := _closed(x, y, z, world.is_half_block(x, y, z), Vector2i(x >> 4, z >> 4))
	if closed != 0:
		var wall: float = job["wall"]
		if closed & 1:
			lo.x = maxf(lo.x, wall)
		if closed & 2:
			hi.x = minf(hi.x, 1.0 - wall)
		if closed & 4:
			lo.y = maxf(lo.y, wall)
		if closed & 8:
			hi.y = minf(hi.y, 1.0 - wall)
	var span := maxf(1.0 - 2.0 * edge, 0.01)
	var tile: int = job["tile"]
	var ti := (posmod(x, tile) + posmod(z, tile) * tile) * per
	var pts: PackedVector2Array = job["pts"]
	var rnd: PackedFloat32Array = job["rnd"]
	var jitter: float = job["jitter"]
	var w0: float = job["w0"]
	var w1: float = job["w1"]
	var lean_most: float = job["lean"]
	var seeded_every: int = job["seeded_every"]
	var seed_first := int(fposmod(r * 53.9, 1.0) * float(seeded_every))   # which of a seeding stand's tufts seed: its own pick
	var bufs: Array = job["base"]
	var refs := PackedInt32Array()
	for i in n:
		var q := (ti + i) * GrassTufts.RANDOMS
		var yaw := fposmod(rnd[q] + r, 1.0) * TAU
		var hj := fposmod(rnd[q + 1] + r * 7.31, 1.0)
		var wj := fposmod(rnd[q + 2] + r * 13.7, 1.0)
		var lj := fposmod(rnd[q + 3] + r * 29.3, 1.0)
		var slot := shape
		var slot_h := mh
		var seed_tuft := seeds and (i + seed_first) % seeded_every == seeded_every - 1
		if seed_tuft:
			slot = seeded_shape   # the seeded tuft, shown once the stand is full (_draw)
			slot_h = float(job["seeded_h"])
		var hh := tall * slot_h * (1.0 + (hj - 0.5) * 2.0 * jitter) / _clump_h[slot]
		var wide := lerpf(w0, w1, wj) * size * thin_w
		var px := 0.5
		var pz := 0.5
		if not _whole[slot]:
			var sp := pts[ti + i]
			px = lo.x + (sp.x - edge) / span * (hi.x - lo.x)
			pz = lo.y + (sp.y - edge) / span * (hi.y - lo.y)
		px = 0.5 + (px - 0.5) * size + float(fill[1])
		pz = 0.5 + (pz - 0.5) * size + float(fill[2])
		var ca := cos(yaw) * wide
		var sa := sin(yaw) * wide
		var la := lj * TAU
		var lean := lean_most * fposmod(lj * 5.3, 1.0) * hh
		var tint := 0.9 + wj * 0.18
		var buf: PackedFloat32Array = bufs[slot]
		# The seeded tuft is marked by a clump shape below 0 (-1 - shape).
		refs.append(-1 - slot if seed_tuft else slot)
		refs.append(buf.size() / 16)
		var at0 := buf.size()
		# Basis columns x = (ca, 0, -sa), y = (lean, hh, lean), z = (sa, 0, ca),
		# then the origin, row by row as a MultiMesh keeps them; then colour.
		buf.append(ca)
		buf.append(cos(la) * lean)
		buf.append(sa)
		buf.append(float(x) + px)
		buf.append(0.0)
		buf.append(hh)
		buf.append(0.0)
		buf.append(base_y)
		buf.append(-sa)
		buf.append(sin(la) * lean)
		buf.append(ca)
		buf.append(float(z) + pz)
		buf.append(tint)
		buf.append(tint * (0.97 + hj * 0.06))
		buf.append(tint)
		buf.append(1.0)
		if i < far_most:
			var fbuf: PackedFloat32Array = fars[slot]
			refs.append(fbuf.size() / 16)
			fbuf.append_array(buf.slice(at0))
		else:
			refs.append(-1)
	(job["stands"] as Array).append([x, base_y, z])
	var at := Vector2i(x, z)
	(job["tufts"] as Dictionary)[at] = refs
	(job["bases"] as Dictionary)[at] = base_y


## The sides of grass block (x, y, z) a tuft's blades may not lean over, as
## bits: 1 toward -x, 2 toward +x, 4 toward -z, 8 toward +z. A side is
## closed when the block beside it, at the height the blades stand in, isn't
## open (`open_beside`). The four corner blocks aren't asked: only blade tips
## reach them, by a hand's width. `cc`: the chunk column being scanned.
func _closed(x: int, y: int, z: int, half: bool, cc: Vector2i) -> int:
	var mask := 0
	if not open_beside(world, x - 1, y, z, half, cc):
		mask |= 1
	if not open_beside(world, x + 1, y, z, half, cc):
		mask |= 2
	if not open_beside(world, x, y, z - 1, half, cc):
		mask |= 4
	if not open_beside(world, x, y, z + 1, half, cc):
		mask |= 8
	return mask


## Whether the blades of a stand on grass block y may lean over column
## (x, z) beside it: the column is filled (never filled from here: reading
## an unfilled column would fill it on this thread; `cc` is the column being
## scanned, known to be filled) and the block above y there is open air, so
## the ground there is level with the stand or lower. For a stand on a
## half-height block (`half`) the block at y must be a half block too, or air.
static func open_beside(w: VoxelWorld, x: int, y: int, z: int, half: bool, cc := Vector2i(1 << 30, 0)) -> bool:
	var nc := Vector2i(x >> 4, z >> 4)
	if (nc != cc and not w.filled.has(nc)) or not w.in_bounds_block(x, y + 1, z):
		return false
	if w.get_block(x, y + 1, z) != VoxelDefs.AIR:
		return false
	return not half or w.get_block(x, y, z) == VoxelDefs.AIR or w.is_half_block(x, y, z)


## Set column cc's tufts on its MultiMeshes: as the scan laid them out,
## changed only for the stands that aren't standing full. A stand growing
## back is drawn that share of its height (none under 5%) and without its
## seeded tufts until it is full; a stand with something lying on its block
## is pressed flat; a stand whose block a plant or placed thing stands on
## isn't drawn (a tuft is left out by drawing it with no size).
func _draw(cc: Vector2i) -> void:
	var col: Dictionary = _cols[cc]
	var tufts: Dictionary = col["tufts"]
	var bases: Dictionary = col["bases"]
	var hours := authority.clock.hours
	# Each buffer is the scan's own until a stand in it changes.
	var bufs: Array = (col["base"] as Array).duplicate()
	var fars: Array = (col["far"] as Array).duplicate()
	var own := {}   # clump shapes whose buffers are this draw's own copies
	var growing := false
	var ids := _items_in(cc)
	var plants := _clearing_in(cc)
	col["isig"] = hash([ids, plants])
	var changed := {}   # Vector2i(x, z) -> [height share, width share]
	for k: Vector2i in authority.grass["cut"]:
		if not tufts.has(k):
			continue
		var g := TallGrass.growth(authority.grass, k.x, k.y, hours)
		if g < 1.0:
			growing = true
			changed[k] = [g if g >= 0.05 else 0.0, 1.0, true]
	var pressed := _pressed(ids)
	for at: Vector2i in pressed:
		if tufts.has(at) and absf(float(pressed[at]) - float(bases[at])) < 0.6:
			# Something lies here: the stand is pressed flat.
			var was: Array = changed.get(at, [1.0, 1.0, false])
			changed[at] = [float(was[0]) * GroundLook.GRASS_FLAT, GroundLook.GRASS_WIDE, was[2]]
	var cleared := _pressed(plants)   # blocks a plant or placed thing stands on grow no grass
	for at: Vector2i in cleared:
		if tufts.has(at) and absf(float(cleared[at]) - float(bases[at])) < 0.6:
			changed[at] = [0.0, 1.0, false]
	for at: Vector2i in changed:
		var ch: Array = changed[at]
		var refs: PackedInt32Array = tufts[at]
		for i in range(0, refs.size(), 3):
			var slot := refs[i]
			var high: float = ch[0]
			var wide: float = ch[1]
			if slot < 0:
				slot = -1 - slot
				if bool(ch[2]):
					high = 0.0   # seed heads come once the stand is full
			if not own.has(slot):
				# Packed arrays are shared, not copied, when handed on.
				bufs[slot] = (bufs[slot] as PackedFloat32Array).duplicate()
				fars[slot] = (fars[slot] as PackedFloat32Array).duplicate()
				own[slot] = true
			if high <= 0.0:
				wide = 0.0
			for set in 2:
				var buf: PackedFloat32Array = bufs[slot] if set == 0 else fars[slot]
				var o := refs[i + 1 + set] * 16
				if o < 0:
					continue
				for row in 3:
					buf[o + row * 4] *= wide
					buf[o + row * 4 + 1] *= high
					buf[o + row * 4 + 2] *= wide
	# The detail levels of a shape hold the same tufts, and the shader draws
	# each tuft at one of them; the furthest level holds only the first
	# "far_most" tufts of each stand, drawn there with its larger cubes.
	var lods: Array = col["lods"]
	var counts: Array = []
	for i in lods.size():
		var per_level: Array = lods[i]
		counts.append((bufs[i] as PackedFloat32Array).size() / 16)
		for lv in per_level.size():
			var node = per_level[lv]
			if node == null:
				continue
			var buf: PackedFloat32Array = fars[i] if lv > 0 and lv == per_level.size() - 1 else bufs[i]
			var n := buf.size() / 16
			var mm: MultiMesh = (node as MultiMeshInstance3D).multimesh
			mm.instance_count = n
			if n > 0:
				mm.buffer = buf
	col["bufs"] = bufs
	col["counts"] = counts
	col["shown"] = -1   # _show_levels sets what is visible
	col["growing"] = growing


## How tall the stand on column (x, z) of drawn chunk column cc is drawn, as
## the tallest of its tufts' height scales (0 when it isn't drawn, -1 when
## there is no stand there). For checks.
func stand_height(cc: Vector2i, at: Vector2i) -> float:
	var col: Dictionary = _cols.get(cc, {})
	if not col.has("bufs") or not (col["tufts"] as Dictionary).has(at):
		return -1.0
	var refs: PackedInt32Array = col["tufts"][at]
	var high := 0.0
	for i in range(0, refs.size(), 3):
		var buf: PackedFloat32Array = col["bufs"][refs[i] if refs[i] >= 0 else -1 - refs[i]]
		high = maxf(high, buf[refs[i + 1] * 16 + 5])
	return high


## How many stands of drawn chunk column cc are drawn (at least one tuft
## with a size). For checks.
func stands_drawn(cc: Vector2i) -> int:
	var col: Dictionary = _cols.get(cc, {})
	if not col.has("bufs"):
		return 0
	var n := 0
	for at: Vector2i in col["tufts"]:
		if stand_height(cc, at) > 0.0:
			n += 1
	return n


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


## The names of the clump shapes: each different "mesh" of the models in
## data/plants.json, then the seeded stand's ("seeded_mesh"). Models that
## name the same mesh (tussock and short turf: one clump at two heights)
## share a shape, so they are drawn together. A model without a mesh is a
## shape of its own ("#<model index>", drawn blades).
static func shape_names() -> Array[String]:
	var out: Array[String] = []
	var models: Array = TallGrass.cfg().get("models", [])
	for i in models.size():
		var name := String((models[i] as Dictionary).get("mesh", ""))
		if name == "":
			name = "#%d" % i
		if not out.has(name):
			out.append(name)
	var seeded := String(TallGrass.cfg().get("seeded_mesh", ""))
	if not out.has(seeded):
		out.append(seeded)
	return out


## The clump shape (an index into shape_names) of each model, then of the
## seeded stand.
static func model_shapes() -> Array[int]:
	var names := shape_names()
	var out: Array[int] = []
	var models: Array = TallGrass.cfg().get("models", [])
	for i in models.size():
		var name := String((models[i] as Dictionary).get("mesh", ""))
		out.append(names.find(name if name != "" else "#%d" % i))
	out.append(names.find(String(TallGrass.cfg().get("seeded_mesh", ""))))
	return out


## Whether clump shape i (shape_names) is a voxel scene, which is cut into
## tufts; any other shape is drawn whole, one to a stand.
static func is_voxel_shape(i: int) -> bool:
	var name := shape_names()[i]
	return name.begins_with(VoxelItems.PATH) and VoxelItems.has_scene(name.trim_prefix(VoxelItems.PATH))


## How many tufts clump shape i is cut into: the "tufts" of the first model
## with that shape, or "seeded_tufts" for the seeded stand's (1: drawn
## whole).
static func shape_tufts(i: int) -> int:
	var models: Array = TallGrass.cfg().get("models", [])
	var of := model_shapes()
	for m in models.size():
		if of[m] == i:
			return maxi(1, int((models[m] as Dictionary).get("tufts", 1)))
	return maxi(1, int(TallGrass.cfg().get("seeded_tufts", 1)))


## The tufts voxel clump shape i is cut into (GrassTufts.pieces, each shape
## from its own starting direction, so two shapes of one clump differ):
## {"v": cell size in metres, "h": the whole clump's height in metres,
## "pieces": [Vector3i -> Color (sRGB), ...]}, or {} when the shape isn't a
## voxel scene.
static func tuft_cells(i: int) -> Dictionary:
	if not is_voxel_shape(i):
		return {}
	var sc := VoxelItems.scene_cells(shape_names()[i].trim_prefix(VoxelItems.PATH))
	var cells: Dictionary = sc["cells"]
	if cells.is_empty():
		return {}
	var top := 0
	for k: Vector3i in cells:
		top = maxi(top, k.y + 1)
	var v := float(sc["v"])
	return {"v": v, "h": float(top) * v, "pieces": GrassTufts.pieces(cells, shape_tufts(i), 31 + i * 7, GrassTufts.cfg())}


## Each clump shape's own height in metres (the whole clump's, so the tufts
## cut from it keep their heights beside each other).
static func clump_heights() -> Array[float]:
	var out: Array[float] = []
	var plain: Array[ArrayMesh] = []
	for i in shape_names().size():
		var tc := tuft_cells(i)
		if not tc.is_empty():
			out.append(maxf(float(tc["h"]), 0.05))
			continue
		if plain.is_empty():
			plain = _plain_meshes()
		out.append(maxf(plain[i].get_aabb().size.y, 0.05))
	return out


## The tuft meshes: per clump shape (shape_names), per tuft its clump is cut
## into, the tuft at each detail level (LOD_CUBES): the full cells, then
## lighter copies with larger cubes. A shape that isn't a voxel scene has one
## entry, its whole mesh at level 0 and null after (drawn at every distance).
static func make_tuft_meshes() -> Array:
	var out: Array = []
	var plain: Array[ArrayMesh] = []
	for i in shape_names().size():
		var tc := tuft_cells(i)
		if tc.is_empty():
			if plain.is_empty():
				plain = _plain_meshes()
			var whole: Array = [plain[i]]
			for lv in range(1, LOD_CUBES.size()):
				whole.append(null)
			out.append([whole])
			continue
		var variants: Array = []
		for piece: Dictionary in tc["pieces"]:
			var levels: Array = []
			for lv in LOD_CUBES.size():
				levels.append(cells_mesh(piece, float(tc["v"]), 0) if lv == 0 else cells_mesh_coarse(piece, float(tc["v"]), LOD_CUBES[lv], lv))
			variants.append(levels)
		out.append(variants)
	return out


## One mesh per clump shape, at full detail: the first tuft of each (the
## whole clump for a shape that isn't cut into tufts).
static func make_meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	for variants: Array in make_tuft_meshes():
		out.append(variants[0][0])
	return out


## The first tuft of each clump shape at each detail level: [level 0,
## level 1, ...], each a list like make_meshes()'s; null where a shape has
## no lighter copy and its level 0 mesh is drawn at every distance.
static func make_lod_meshes() -> Array:
	var pool := make_tuft_meshes()
	var out: Array = []
	for lv in LOD_CUBES.size():
		var level: Array = []
		for variants: Array in pool:
			level.append(variants[0][lv])
		out.append(level)
	return out


## The whole clump mesh of every shape (shape_names), for shapes that
## aren't voxel scenes: its mesh from Block's pack. A shape
## without a mesh, or whose file is missing, falls back to drawn blades
## (meadow, fine, tussock, turf, and seed heads), 1 m tall before scaling.
static func _plain_meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var models: Array = TallGrass.cfg().get("models", [])
	var of := model_shapes()
	var names := shape_names()
	var fallback := [[8, 0.035, 0.0], [12, 0.02, 0.0], [6, 0.06, 0.55], [9, 0.03, 0.25]]
	for i in names.size():
		var pm := pack_mesh(names[i])
		if pm == null:
			var m := of.find(i)
			if m >= models.size():
				pm = _seed_heads()
			else:
				var f: Array = fallback[mini(m, fallback.size() - 1)]
				pm = _clump(int(f[0]), float(f[1]), float(f[2]), m + 1)
		out.append(pm)
	return out


## A clump from Block's tall grass pack (a .glb scene holding one
## vertex-coloured mesh), rebuilt with this view's material. Its colours are
## linear in the file; they are taken to sRGB like the drawn blades and pulled
## a little toward the style guide's subdued olive. Normals lean up so a clump
## lights evenly, like the flat-lit block tops. Null when there is no such file.
static func pack_mesh(name: String) -> ArrayMesh:
	if name == "" or name.begins_with("#"):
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
## the art generator's scenes_voxel.py in the pack clump's frame), whole,
## with this view's material (`cells_mesh`). Null when there is no such
## scene.
static func voxel_mesh(key: String, level := -1) -> ArrayMesh:
	var sc := VoxelItems.scene_cells(key)
	if sc.is_empty() or (sc["cells"] as Dictionary).is_empty():
		return null
	return cells_mesh(sc["cells"], float(sc["v"]), level)


## The mesh of grass cells (Vector3i -> Color in sRGB, `v` metres to a
## side: a tuft, or a whole clump) with this view's material: the cell
## colours are already the style guide's olive and drawn as given, and the
## normals lean up so it lights evenly, like the flat-lit block tops. The
## cubes are closed, so back faces are culled as they are.
static func cells_mesh(cells: Dictionary, v: float, level := -1) -> ArrayMesh:
	var src := VoxelItems.grid_mesh(cells, v, Vector3.ZERO)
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


## A lighter copy of voxel clump `key` for further off (`cells_mesh_coarse`
## of its cells). Null when there is no such scene.
static func voxel_mesh_coarse(key: String, by: int, level: int) -> ArrayMesh:
	var sc := VoxelItems.scene_cells(key)
	if sc.is_empty() or (sc["cells"] as Dictionary).is_empty():
		return null
	return cells_mesh_coarse(sc["cells"], float(sc["v"]), by, level)


## A lighter copy of grass cells (as `cells_mesh` takes them) for further
## off (detail level `level`): the cells gathered `by` to a side into larger
## cubes, each the mean colour of the cells in it, and the flat runs of
## faces between them drawn as one quad each (the corners carry the colours
## of the cubes there). Same frame, normals and material as cells_mesh's.
static func cells_mesh_coarse(fine: Dictionary, fine_v: float, by: int, level: int) -> ArrayMesh:
	if fine.is_empty():
		return null
	var v := fine_v * float(by)
	var sums := {}   # coarse cell -> [colour sum, cells]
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
