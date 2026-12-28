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
## There is one MultiMeshInstance3D per 16x16 chunk column within NEAR_M,
## clump shape and detail level, as before: the tufts of a shape are
## instances of one tuft mesh, picked per column from the tufts its clump was
## cut into, so there is nothing more to draw. Visual only:
## reads the world and GameAuthority.grass, never changes them.
##
## Far off (Block, 2026-12-20: "Can we render distant grass more without
## hurting fps") grass is drawn out to DRAW_M, twice the 46 m it reached,
## without costing more than it did: past LOD_DISTANT_M a stand is one
## distant tuft (`make_distant_mesh`, 24 triangles, in its clump's colour),
## and the distant tufts of DISTANT_TILE by DISTANT_TILE columns share one
## MultiMesh (`_flush_tiles`). Only a column within NEAR_M has its tufts
## laid out and its own nodes; a column further off is scanned for its
## stands alone (`TallGrass.row_stands`), which is most of the columns.
##
## Stand positions per chunk column are cached and found again only when a
## chunk in that column is edited (ChunkData.version, compared every
## EDIT_CHECK_SECONDS rather than every frame, a few columns a frame in
## turn; a far column every FAR_CHECK_SECONDS). Columns with pulled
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
## size, and from LOD_FAR_M four times (`voxel_mesh_coarse`), and from
## LOD_DISTANT_M its stand is one distant tuft. Each near column
## has a MultiMesh per clump shape and level, all holding the same clumps;
## the shader draws each clump at one level by its own distance and hands
## over by a dither (`_material`), and a level no clump of a column can be
## drawn at is hidden whole (`_show_levels`), which is what saves the work.
##
## Sending less (Block, 2026-12-21: grass was still the biggest triangle
## load). A level's node used to hold every tuft of its column, so a column
## the player stood in sent all its tufts three times and the shader threw
## two thirds away. A column's tufts are now laid out in CELLS by CELLS
## squares of 4 m, one after the other in the buffer, and each level's node
## holds only the cells some tuft can be drawn at that level in
## (`cell_masks`, `_show_cells`, checked a few columns a frame as the camera
## moves, `_step_cells`): what is drawn is the same to the pixel, about 38%
## fewer triangles are sent. The full-detail tuft meshes share their corners
## (`shared_corners`: 4 vertices a face, not 6), which halves the vertices.

const FADE_BAND_M := 16.0     # tufts thin out over the last metres of the grass's reach
const DRAW_M := 92.0          # the grass's full reach: columns with a point this near the player are drawn (46 m until the distant tufts; Block, 2026-12-20)
const FADE_FROM_M := DRAW_M - FADE_BAND_M   # at the full reach, tufts start to go beyond this distance from the camera
const FADE_TO_M := DRAW_M     # and none are left beyond this
const KEEP_MARGIN_M := 8.0    # a drawn column is dropped once all of it is this far past the reach
const KEEP_M := DRAW_M + KEEP_MARGIN_M
const MAX_DRAW_M := 256.0     # the furthest the Grass distance option reaches (128 m, Kyle, 2026-12-21: grass further off without slowing the game; 256 m for fast cards, Kyle, 2026-12-22; DRAW_M stays the default)
const THIN_M := Vector2(40.0, 128.0)   # the distant tufts thin out with distance from the camera over these metres,
const THIN_KEEP := 0.25       # down to this share of the stands at the far end, the kept ones wider (the shader's grass_thin, grass_widen)
const THIN_WIDEN := 0.7
const THIN_SOFT := 0.08       # a stand shrinks away over this much of the share (grass_thin_soft)
const THIN_MARGIN_M := 1.0    # a tile is sent the tufts it could show from this much nearer (the camera is above the player's feet, and a frame's movement)
const THIN_STEPS := 16        # a tile's distant tufts are kept in this many runs by thinning number, so a far tile is sent only the first of them (`_flush_tiles`, `_show_levels`)
const MIN_REACH_M := 24.0     # the reach is never less than this (unless the grass is Off; Low draws 24 m, question 1611),
const SURE_GROUND_M := 46.0   # ground this near the player is always made, so its columns are read without waiting
const VIEW_MARGIN_M := 16.0   # and stays this far inside the view distance (Graphics)
const NEAR_M := 40.0          # a column with a point this near has its tufts laid out, for the near detail levels
const NEAR_KEEP_M := 48.0     # and keeps them until all of it is further than this
const WANT_STEP_M := 1.0      # the columns to draw are found again once the player has moved this far
const LEVELS_STEP_M := 0.5    # the levels shown are found again once the camera has moved this far
const APPEAR_SECONDS := 0.6   # a newly found column's clumps come in over this
const SCAN_BUDGET_US := 3000   # most time a frame spends finding stands (FrameBudget may give less)
var _budget_us := SCAN_BUDGET_US   # this frame's share (FrameBudget.take)
## Detail levels: how many times larger each level's cubes are, and the
## camera distances over which a clump hands over to the next level
## ([from, to] in metres, moved per clump by up to LOD_JITTER_M either way).
## Past LOD_DISTANT_M a stand is one distant tuft (`make_distant_mesh`).
const LOD_CUBES: Array[int] = [1, 2, 4]
const LOD_NEAR_M := Vector2(11.0, 13.0)
const LOD_FAR_M := Vector2(23.0, 26.0)
## The near hand-overs when the Graphics option "Full grass detail distance" is
## 6 m (Low; Block, question 1711: full detail to about 6 m, half to about
## 12 m, so only the grass at the player's feet is drawn whole). The full
## and half levels then end here instead of at LOD_NEAR_M and LOD_FAR_M; the
## distant tufts take over where they always do (LOD_DISTANT_M). Read the
## bands in use through `lod_near` and `lod_far`, never the constants.
const LOD_LIGHT_NEAR_M := Vector2(5.0, 7.0)
const LOD_LIGHT_FAR_M := Vector2(11.5, 13.0)
const LIGHT_DETAIL_M := 6.0   # a "Full grass detail distance" value this short or shorter uses the LOD_LIGHT_* bands
const LOD_META := "tall_grass_lod"   # Engine metadata: [near, far] hand-over bands in use (set_detail)
const LOD_DISTANT_M := Vector2(30.0, 34.0)
const LOD_JITTER_M := 2.0
const LOD_MARGIN_M := 1.0     # a level's nodes are shown this much before a clump can need them
const DISTANT_BIT := 8        # `levels_between`'s bit for the distant tufts
const CELLS := 4              # a near column keeps its tufts by cell, CELLS by CELLS to a column (4 m each): a detail level is sent only the cells one of its tufts can be drawn in (`cell_masks`)
const CELL_COUNT := CELLS * CELLS
const ALL_CELLS := (1 << CELL_COUNT) - 1
const CELLS_MARGIN_M := 1.5   # a level's nodes must hold the cells a tuft could be drawn in if the camera moved this far,
const CELLS_AHEAD_M := 1.5    # and are given those of this much further when they are filled, so a walk fills them a few times and not at every step;
const CELLS_SPARE := 5        # cells no longer needed stay with a node until there are more than this many
const CELLS_SPARE_NEAR := 1   # the same for the full tufts' nodes, which are filled with no cells ahead
const CELLS_STEP_M := 0.8     # a near column's cells are looked at again once the camera is this far from where they were,
const CELLS_FORCE_M := 1.3    # at once when it is this far (it must stay under CELLS_MARGIN_M, with a frame's movement to spare),
const CELLS_BUDGET_US := 50   # and otherwise a few columns a frame, for this long
const CELLS_REST_M := 0.1     # no column is looked at until the camera has moved this far from where none was due
const DISTANT_FILL := 0.4     # a distant tuft is this much wider for each tuft more its stand has
const DISTANT_TILE := 3       # the distant tufts of this many chunk columns a side share one node (a 48 m tile; 2 until grass reached 128 m, Kyle, 2026-12-21: the further reach then costs no more draw calls)
const DREF_SEED := 1 << 24    # in a stand's distant tuft number: it is drawn as a seeded one
const DREF_INDEX := DREF_SEED - 1
const REGROW_SECONDS := 4.0
const EDIT_CHECK_SECONDS := 0.5   # how often a near column's chunk edit versions and items are compared
const FAR_CHECK_SECONDS := 3.0    # the same for a column drawn only as distant tufts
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
var _distant: ArrayMesh              # the distant tuft (make_distant_mesh), one mesh for every clump shape
var _shape_tint: Array[Color] = []   # each clump shape's colour as a distant tuft (shape_tints)
var _tuft_w: Array[float] = []       # how wide a tuft of each clump shape is, in metres (tuft_widths)
var _materials: Array[ShaderMaterial] = []   # every grass material, for the reach (_set_reach)
var _reach := DRAW_M          # how far grass is drawn now (reach_for the view distance)
var _cols := {}               # Vector2i chunk column -> {"nodes" (its laid-out tufts'), "lods" (per shape, per level; near columns only), "counts", "shown", "y0", "y1", "sig", "stands", "bases", "fi", "ff", "dist", "dalt", "dref", "dbuf", "dcount", "growing", and for a near column "tufts", "base", "far", "base_at", "far_at" (where each cell's tufts begin), "bufs", "fars" (as drawn), "cells" (the cells each level's nodes hold)}
var _tiles := {}              # Vector2i tile (tile_of) -> {"node", "count", "on"}: the distant tufts of its columns, drawn as one
var _tiles_dirty := {}        # tiles whose columns' distant tufts changed since they were put together
var _tile_appearing := {}     # Vector2i tile -> how far in it is (0 to 1), while under 1
var _want := {}               # the columns to draw: those with a point within the reach, and drawn ones not yet past the keep margin
var _want_at := Vector3(INF, INF, INF)   # where the player stood when they were found
var _want_timer := 0.0
var _waiting := false         # a column in reach has no ground yet: looked for again every EDIT_CHECK_SECONDS
var _queue: Array = []        # [distance, column] to scan or lay out, nearest first
var _stale := {}              # scanned columns whose ground has changed since
var _redraw: Array[Vector2i] = []   # scanned columns to draw again (a stand pulled, growing back, pressed flat)
var _redraw_has := {}
var _near_list: Array[Vector2i] = []   # scanned columns with their tufts laid out, and the rest, in the order they are checked
var _far_list: Array[Vector2i] = []
var _near_i := 0
var _far_i := 0
var _near_due := 0.0
var _far_due := 0.0
var _levels_cam := Vector3(INF, INF, INF)   # where the camera was when the levels shown were last set
var _levels_dirty := true
var _cells_i := 0             # where in `_near_list` the next frame's look at the cells begins
var _cells_rest := Vector3(INF, INF, INF)   # where the camera was when no near column's cells were due
var _seen_grass := -1
var _made := 0                # the world's `made` the drawn grass belongs to
var _regrow_timer := 0.0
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
	_distant = make_distant_mesh()
	_shape_tint = shape_tints()
	_tuft_w = tuft_widths()
	_materials.clear()
	var meshes: Array = [_distant]
	for variants: Array in _pool:
		for levels: Array in variants:
			meshes.append_array(levels)
	for m in meshes:
		if m == null:
			continue
		for si in (m as Mesh).get_surface_count():
			var mat := (m as Mesh).surface_get_material(si) as ShaderMaterial
			if mat != null:
				_materials.append(mat)
	_set_reach(wanted_reach())
	set_detail(wanted_bands())


## Every material the grass is drawn with (SnowView buries it in snow).
func materials() -> Array[ShaderMaterial]:
	return _materials


## How far grass is drawn at a view distance and a grass distance (the
## Graphics options): the grass distance (Off, 24, 46, 70, 92, 128, 160, 192 or 256 m, so a weaker card
## can pull the grass in; Block, question 1274) where the view reaches
## VIEW_MARGIN_M past it, less on a short view (the ground out there may not
## be made), never under MIN_REACH_M or over MAX_DRAW_M (256 m, the
## furthest choice; 128 m Kyle, 2026-12-21, 256 m for fast cards, Kyle, 2026-12-22).
static func reach_for(view_m: float, grass_m := DRAW_M) -> float:
	if grass_m <= 0.0:
		return 0.0   # the grass distance option's Off step: no grass drawn (Block, question 1611)
	return clampf(minf(view_m - VIEW_MARGIN_M, grass_m), MIN_REACH_M, MAX_DRAW_M)


## The reach the player's Graphics options ask for now.
static func wanted_reach() -> float:
	return reach_for(float(GameSettings.get_value("graphics", "view_m")), float(GameSettings.get_value("graphics", "grass_m")))


## How many metres the tufts thin out over at the end of a reach: FADE_BAND_M,
## less on a short reach, so the grass near the player isn't thinned on Low's
## 24 m (question 1611); the same as before from 40 m on.
static func fade_band(r: float) -> float:
	return minf(FADE_BAND_M, r * 0.4)


func _set_reach(r: float) -> void:
	_reach = r
	for mat in _materials:
		mat.set_shader_parameter("grass_fade", Vector2(r - fade_band(r), r))


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("tall grass (TallGrassView)", t0)   # F10 report: where frame time goes


## One frame. Standing still in grass that is all drawn, this looks at two
## or three columns for changes and nothing else: the columns to draw are
## found again only when the player has moved, the levels shown only when the
## camera has, and scanning and redrawing share SCAN_BUDGET_US.
func _process_step(delta: float) -> void:
	if world == null or target == null:
		return
	var p := WorldOrigin.world_of(target) if target.is_inside_tree() else target.position
	if world.times_made != _made:   # the world was made again (joining a host): none of this grass is its
		_made = world.times_made
		for cc: Vector2i in _cols.keys():
			_drop(cc)
		_job = {}
		_redraw.clear()
		_redraw_has.clear()
		_want_at = Vector3(INF, INF, INF)
	_step_appearing(delta)
	_want_timer += delta
	var again := p.distance_squared_to(_want_at) > WANT_STEP_M * WANT_STEP_M
	if not again and _want_timer >= EDIT_CHECK_SECONDS:
		_want_timer = 0.0
		again = _waiting or not is_equal_approx(_reach, wanted_reach())
		var bands := wanted_bands()
		if bands != lod_bands():
			set_detail(bands)
	if again:
		_find_wanted(p)
	var grass_v := int(authority.grass["version"])
	_regrow_timer += delta
	if grass_v != _seen_grass or _regrow_timer >= REGROW_SECONDS:
		if _regrow_timer >= REGROW_SECONDS:
			_regrow_timer = 0.0
		_seen_grass = grass_v
		_queue_growing()
	_check_some(delta)
	var tw := Time.get_ticks_usec()
	_budget_us = FrameBudget.take(SCAN_BUDGET_US)   # from the frame's shared background budget
	_work(tw, p)
	FrameBudget.spend(tw)
	_flush_tiles()
	_show_levels()
	_step_cells()


## Find the columns to draw around p, drop the drawn ones past the keep
## margin, and line up what is left to do, nearest first: columns not scanned
## yet, ones whose ground changed, and far ones now near enough to need their
## tufts laid out. A column whose ground isn't made yet waits (reading it
## would make it here, on this thread, and hold the frame), except close by,
## where the ground is always there.
func _find_wanted(p: Vector3) -> void:
	_want_at = p
	_want_timer = 0.0
	var reach := wanted_reach()
	if not is_equal_approx(reach, _reach):
		_set_reach(reach)
	var bands := wanted_bands()
	if bands != lod_bands():
		set_detail(bands)
	var want := {}
	_waiting = false
	# WANT_STEP_M further than the reach: the player can walk that far before
	# this is asked again.
	var off := _reach <= 0.0   # the grass distance option is Off: draw none, drop what is drawn
	var found: Array[Vector2i] = []
	if not off:
		found = columns_within(p, _reach + WANT_STEP_M)
	for cc in found:
		if not world.in_map_column(cc.x, cc.y):
			continue
		if not _cols.has(cc) and not world.filled.has(cc) and column_distance(cc, p) > SURE_GROUND_M:
			_waiting = true
			continue
		want[cc] = true
	var keep := -1.0 if off else _reach + KEEP_MARGIN_M
	for cc: Vector2i in _cols.keys():
		if not want.has(cc):
			if column_distance(cc, p) <= keep:
				want[cc] = true
			else:
				_drop(cc)
	_want = want
	_near_list.clear()
	_far_list.clear()
	_queue.clear()
	for cc: Vector2i in want:
		var dist := column_distance(cc, p)
		var col: Dictionary = _cols.get(cc, {})
		if not col.has("stands"):
			_queue.append([dist, cc])
			continue
		var near := col.has("base")
		if near and dist > NEAR_KEEP_M:
			_drop_near(cc)
			near = false
		if _stale.has(cc) or (not near and dist <= NEAR_M):
			_queue.append([dist, cc])
		if near:
			_near_list.append(cc)
		else:
			_far_list.append(cc)
	_queue.sort_custom(func(x, y): return x[0] < y[0])
	if not _job.is_empty() and not want.has(_job["cc"]):
		_job = {}   # walked away from it
	_levels_dirty = true


## Stop drawing column cc.
func _drop(cc: Vector2i) -> void:
	for nd in _cols[cc]["nodes"]:
		(nd as Node).queue_free()
	_cols.erase(cc)
	_appearing.erase(cc)
	_stale.erase(cc)
	_tiles_dirty[tile_of(cc)] = true


## Column cc is far off again: let go of its laid-out tufts and their nodes,
## and draw it as distant tufts alone.
func _drop_near(cc: Vector2i) -> void:
	var col: Dictionary = _cols[cc]
	var nodes: Array = col["nodes"]
	for per_level: Array in col.get("lods", []):
		for node in per_level:
			if node != null:
				nodes.erase(node)
				(node as Node).queue_free()
	for k in ["lods", "tufts", "base", "far", "bufs", "fars", "base_at", "far_at", "cells", "cam"]:
		col.erase(k)
	col["counts"] = []
	col["shown"] = -1
	_tiles_dirty[tile_of(cc)] = true   # its distant tufts are drawn at every distance again
	_levels_dirty = true


## The grass state changed, or stands have had time to grow: draw again the
## columns with a stand pulled or growing back.
func _queue_growing() -> void:
	var cut_cols := {}
	for k: Vector2i in authority.grass["cut"]:
		cut_cols[Vector2i(k.x >> 4, k.y >> 4)] = true
	for cc: Vector2i in _cols:
		var col: Dictionary = _cols[cc]
		if col.has("stands") and (bool(col.get("growing", false)) or cut_cols.has(cc)):
			_ask_redraw(cc)


func _ask_redraw(cc: Vector2i) -> void:
	if not _redraw_has.has(cc):
		_redraw_has[cc] = true
		_redraw.append(cc)


## Look at a few scanned columns for changes, so that each near one is
## looked at every EDIT_CHECK_SECONDS and each far one every
## FAR_CHECK_SECONDS, a couple a frame instead of all in one.
func _check_some(delta: float) -> void:
	var n := _near_list.size()
	_near_due = minf(_near_due + float(n) * delta / EDIT_CHECK_SECONDS, float(n))
	while _near_due >= 1.0:
		_near_due -= 1.0
		_near_i = (_near_i + 1) % n
		_check(_near_list[_near_i])
	n = _far_list.size()
	_far_due = minf(_far_due + float(n) * delta / FAR_CHECK_SECONDS, float(n))
	while _far_due >= 1.0:
		_far_due -= 1.0
		_far_i = (_far_i + 1) % n
		_check(_far_list[_far_i])


## Column cc is scanned again when a chunk in it was edited, and drawn again
## when something was dropped, picked up, set up or taken away on it.
func _check(cc: Vector2i) -> void:
	var col: Dictionary = _cols.get(cc, {})
	if not col.has("stands") or _stale.has(cc):
		return
	if int(col["sig"]) != _signature(cc):
		_stale[cc] = true
		_queue.push_front([0.0, cc])
	elif int(col.get("isig", 0)) != _item_sig(cc) or int(col.get("wsig", 0)) != _weed_sig(col):
		_ask_redraw(cc)


## The weed tufts' looks of drawn column `col` (WeedTufts.look), in steps of
## a twentieth, so a column is drawn again when its weeds have grown a step
## or been pulled.
func _weed_sig(col: Dictionary) -> int:
	var weeds: Dictionary = col.get("weeds", {})
	if weeds.is_empty() or authority == null:
		return 0
	var s := []
	for k: Vector2i in weeds:
		var lk := WeedTufts.look(authority, k.x, int(weeds[k]), k.y)
		s.append(roundi(float(lk[1]) * 20.0))
	return hash(s)


## Redraw and scan until SCAN_BUDGET_US has passed since t0: redraws first
## (a pulled stand should go at once), then the nearest column waiting. A
## column is scanned a few rows a frame (a whole column at once held a frame
## for about 15 ms).
func _work(t0: int, p: Vector3) -> void:
	while Time.get_ticks_usec() - t0 < _budget_us:
		if not _redraw.is_empty():
			var rc: Vector2i = _redraw.pop_back()
			_redraw_has.erase(rc)
			if _cols.has(rc) and (_cols[rc] as Dictionary).has("stands"):
				_draw(rc)
			continue
		if _job.is_empty() and not _next_job(p):
			return
		var cc: Vector2i = _job["cc"]
		if not _scan_rows(t0):
			return
		_near_list.erase(cc)
		_far_list.erase(cc)
		if (_cols[cc] as Dictionary).has("base"):
			_near_list.append(cc)
		else:
			_far_list.append(cc)
		_draw(cc)


## Begin the nearest piece of work waiting in `_queue`: a scan of a column
## not scanned yet or changed since (with its tufts laid out when it is
## within NEAR_M), or the laying out alone for a scanned column that has
## come that near. False when nothing is waiting.
func _next_job(p: Vector3) -> bool:
	while not _queue.is_empty():
		var cc: Vector2i = _queue.pop_front()[1]
		if not _want.has(cc):
			continue
		var col: Dictionary = _cols.get(cc, {})
		var near := column_distance(cc, p) <= NEAR_M or col.has("base")
		if not col.has("stands") or _stale.has(cc):
			_stale.erase(cc)
			_job = _new_job(cc, near)
			return true
		if near and not col.has("base"):
			_job = _layout_job(cc)
			return true
	return false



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
	for tc in _tile_appearing.keys():
		var ta := minf(1.0, float(_tile_appearing[tc]) + delta / APPEAR_SECONDS)
		if not _tiles.has(tc):
			_tile_appearing.erase(tc)
			continue
		(_tiles[tc]["node"] as GeometryInstance3D).set_instance_shader_parameter("appear", ta)
		if ta >= 1.0:
			_tile_appearing.erase(tc)
		else:
			_tile_appearing[tc] = ta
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
	world.chunk_at(Vector3i(cc.x, 0, cc.y))   # filled first, so `levels` knows its top
	for cy in world.levels(cc.x, cc.y):
		s += world.chunk_at(Vector3i(cc.x, cy, cc.y)).version * (cy + 1)
	return s


## The ids of the items lying in chunk column cc, sorted.
func _items_in(cc: Vector2i) -> Array:
	if authority == null or authority.entities == null:
		return []
	return authority.entities.item_ids_in_square(Vector2(cc.x * VoxelDefs.CHUNK, cc.y * VoxelDefs.CHUNK), float(VoxelDefs.CHUNK))


## What stands in or by chunk column cc that changes how its grass is drawn,
## as two sorted lists of ids from one look at the entities: the plants and
## placed things standing in it (TallGrass.clears), whose blocks grow no
## grass, and the low plants in it or within a block of it
## (TallGrass.gives_way_to), round which the grass is drawn shorter and
## sparser (Block, question 1150).
func _things_by(cc: Vector2i) -> Array:
	var clearing: Array = []
	var low: Array = []
	if authority == null or authority.entities == null:
		return [clearing, low]
	var x0 := float(cc.x * VoxelDefs.CHUNK)
	var z0 := float(cc.y * VoxelDefs.CHUNK)
	var size := float(VoxelDefs.CHUNK)
	var by := 1.0 if TallGrass.gives_way() else 0.0
	var hours := authority.clock.hours if authority.clock != null else -1.0   # a hidden mushroom stand lets grass grow (question 2028)
	for id in authority.entities.ids_in_square(Vector2(x0 - by, z0 - by), size + 2.0 * by):
		var e: Dictionary = authority.entities.get_entity(int(id))
		if not TallGrass.clears(e, hours):
			continue
		var p: Vector3 = e["pos"]
		if p.x >= x0 and p.x < x0 + size and p.z >= z0 and p.z < z0 + size:
			clearing.append(id)
		if by > 0.0 and TallGrass.gives_way_to(e, hours):
			low.append(id)
	return [clearing, low]


func _item_sig(cc: Vector2i) -> int:
	var things := _things_by(cc)
	return hash([_items_in(cc), things[0], things[1]])


## Blocks (x, z) where the entities `ids` lie, with the height each lies
## at: the stands under items are drawn pressed flat, those under plants not
## at all.
func _pressed(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		var p: Vector3 = authority.entities.get_entity(int(id)).get("pos", Vector3.ZERO)
		out[Vector2i(floori(p.x), floori(p.z))] = p.y
	return out


## A scan of chunk column cc, not begun. It runs in two parts. First the
## rows of blocks ("z" the next one): each stand found is kept in "stands"
## ([x, base y, z]), "bases" (Vector2i(x, z) -> base y), "fi" and "ff" (four
## numbers a stand: x, grass block y, z, its model with 256 added when it
## seeds; and the local share, the site's share, its thickness and its
## height patch), and gets its distant tuft: "dist" (one MultiMesh buffer,
## 12 transform floats and 4 of colour a stand), "dalt" (its colour and
## height share while its seed heads are gone) and "dref" (Vector2i(x, z) ->
## its place in "dist", with DREF_SEED when it is drawn seeded).
## Then, for a column near enough (`near`), the tufts of each stand are laid
## out ("laid" the next stand): "tufts" Vector2i(x, z) -> PackedInt32Array
## (three numbers for each tuft of the stand: its clump shape, its place
## among that shape's tufts, and its place among those drawn far off, or
## -1), "base" the tufts of each clump shape as one MultiMesh buffer, "far"
## the same for the furthest tuft level, which draws only the first
## "far_most" tufts of a stand. The settings every stand of the column reads
## are kept with it.
func _new_job(cc: Vector2i, near := true) -> Dictionary:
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
	var base_at: Array = []
	var far_at: Array = []
	for i in _pool.size():
		base_at.append(PackedInt32Array())
		far_at.append(PackedInt32Array())
	return {"cc": cc, "z": 0, "near": near, "laid": 0, "stands": [], "tufts": {}, "bases": {}, "weeds": {}, "base": base, "far": far, "sig": _signature(cc),
		"base_at": base_at, "far_at": far_at, "cell": -1,
		"fi": PackedInt32Array(), "ff": PackedFloat32Array(), "dist": PackedFloat32Array(), "dalt": PackedFloat32Array(), "dref": {},
		"shape_of": model_shapes(), "far_most": maxi(1, int(tc.get("far_most", 99))),
		"h": float(c["height_m"]), "mh": mh, "tile": int(sc["tile"]), "per": int(sc["per"]), "pts": sc["pts"], "rnd": sc["rnd"],
		"edge": clampf(float(tc.get("edge_m", 0.14)), 0.0, 0.45), "wall": clampf(float(tc.get("wall_m", 0.3)), 0.0, 0.5),
		"jitter": float(tc.get("height_jitter", 0.0)), "curve": float(tc.get("count_curve", 1.0)), "thin": float(tc.get("thin_height", 1.0)), "thin_w": float(tc.get("thin_width", 1.0)),
		"w0": float(width[0]), "w1": float(width[1]), "lean": float(tc.get("lean", 0.0)),
		"seeded_h": float(tc.get("seeded_height", 1.2)), "seeded_every": maxi(1, int(tc.get("seeded_every", 2)))}


## The second part of a scan alone, for scanned column cc that has come
## near: its stands are known, only their tufts are laid out.
func _layout_job(cc: Vector2i) -> Dictionary:
	var col: Dictionary = _cols[cc]
	var job := _new_job(cc, true)
	job["z"] = VoxelDefs.CHUNK
	job["fi"] = col["fi"]
	job["ff"] = col["ff"]
	job["sig"] = col["sig"]
	job["weeds"] = col.get("weeds", {})
	job["layout_only"] = true
	return job


## Go on with the scan of the chunk column in `_job` until SCAN_BUDGET_US has
## passed since `t0`: find its stands a row of blocks at a time
## (TallGrass.row_stands, `_found_stand`), then lay out their tufts a few
## stands at a time (`_add_stand`) when the column is near. Returns true once
## the column is done (kept for _draw by `_finish_scan`).
func _scan_rows(t0: int) -> bool:
	var cc: Vector2i = _job["cc"]
	var x0 := cc.x * VoxelDefs.CHUNK
	var z0 := cc.y * VoxelDefs.CHUNK
	while int(_job["z"]) < VoxelDefs.CHUNK:
		if Time.get_ticks_usec() - t0 >= _budget_us:
			return false
		var lz := int(_job["z"])
		var row := TallGrass.row_stands(world, cc, lz)
		for lx in VoxelDefs.CHUNK:
			if row[lx * 4] >= 0.0:
				_found_stand(_job, x0 + lx, int(row[lx * 4]), z0 + lz, row[lx * 4 + 1], row[lx * 4 + 2], row[lx * 4 + 3] > 0.5)
		_job["z"] = lz + 1
	if not _job.has("layout_only") and not _job.has("weeds_found"):
		_found_weeds(_job)
	if bool(_job["near"]):
		var fi: PackedInt32Array = _job["fi"]
		var ff: PackedFloat32Array = _job["ff"]
		var n := fi.size() / 4
		# Cell by cell, so each cell's tufts lie together in the buffers.
		if not _job.has("order"):
			_job["order"] = cell_order(fi)
		var order: PackedInt32Array = _job["order"]
		var i := int(_job["laid"])
		while i < n:
			if (i & 3) == 0 and Time.get_ticks_usec() - t0 >= _budget_us:
				_job["laid"] = i
				return false
			var o := order[i] * 4
			var cell := cell_of(fi[o], fi[o + 2])
			if cell != int(_job["cell"]):
				_mark_cells(_job, cell)
			_add_stand(_job, fi[o], fi[o + 1], fi[o + 2], ff[o], ff[o + 1], ff[o + 2], ff[o + 3], fi[o + 3] & 255, (fi[o + 3] >> 8) & 1)
			i += 1
		_job["laid"] = i
		_mark_cells(_job, CELL_COUNT)
	_finish_scan()
	return true


## The farm plots of the scanned column, laid out as stands like grass
## blocks', for their weed tufts (Block, question 2243 (a); WeedTufts): each
## is drawn by its weeds in `_draw`.
func _found_weeds(job: Dictionary) -> void:
	job["weeds_found"] = true
	if authority == null:
		return
	var ws := world.world_seed
	var weeds: Dictionary = job["weeds"]
	var plots := WeedTufts.plots_in(world, job["cc"])
	for k: Vector2i in plots:
		var y: int = plots[k]
		_found_stand(job, k.x, y, k.y, TallGrass.local_density(ws, k.x, k.y), WeedTufts.density(), world.is_half_block(k.x, y, k.y), WeedTufts.density())
		weeds[k] = y


## The cell (0 to CELL_COUNT - 1, row by row) of its chunk column that block
## column (x, z) lies in.
static func cell_of(x: int, z: int) -> int:
	return (posmod(z, VoxelDefs.CHUNK) * CELLS / VoxelDefs.CHUNK) * CELLS + posmod(x, VoxelDefs.CHUNK) * CELLS / VoxelDefs.CHUNK


## The stands of a scan (`fi`: four numbers a stand, x first and z third) in
## the order their tufts are laid out: cell by cell, and within a cell as the
## scan found them.
static func cell_order(fi: PackedInt32Array) -> PackedInt32Array:
	var n := fi.size() / 4
	var cells := PackedInt32Array()
	cells.resize(n)
	var at := PackedInt32Array()
	at.resize(CELL_COUNT + 1)
	for i in n:
		var c := cell_of(fi[i * 4], fi[i * 4 + 2])
		cells[i] = c
		at[c + 1] += 1
	for c in CELL_COUNT:
		at[c + 1] += at[c]
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		out[at[cells[i]]] = i
		at[cells[i]] += 1
	return out


## The tufts laid out into scan `job` from here on are cell `cell`'s (or, at
## CELL_COUNT, none are left): note where they begin in each clump shape's
## buffers ("base_at" and "far_at": per shape, the first float of each cell,
## then the buffer's length).
static func _mark_cells(job: Dictionary, cell: int) -> void:
	var bufs: Array = job["base"]
	var fars: Array = job["far"]
	for s in bufs.size():
		var ba: PackedInt32Array = job["base_at"][s]
		var size := (bufs[s] as PackedFloat32Array).size()
		while ba.size() <= cell:
			ba.append(size)
		var fa: PackedInt32Array = job["far_at"][s]
		size = (fars[s] as PackedFloat32Array).size()
		while fa.size() <= cell:
			fa.append(size)
	job["cell"] = cell


## The scan in `_job` is done: keep what it found with its column, making
## the column's nodes once its tufts are laid out (one per clump shape and
## detail level; its distant tufts are drawn by its tile, `_flush_tiles`).
func _finish_scan() -> void:
	var cc: Vector2i = _job["cc"]
	var col: Dictionary = _cols.get(cc, {})
	if col.is_empty():
		col = {"nodes": [], "counts": [], "shown": -1}
		_cols[cc] = col
		_appearing[cc] = 0.0
	if not _job.has("layout_only"):
		var stands: Array = _job["stands"]
		col["sig"] = _job["sig"]
		col["stands"] = stands
		col["bases"] = _job["bases"]
		col["fi"] = _job["fi"]
		col["ff"] = _job["ff"]
		col["dist"] = _job["dist"]
		col["dalt"] = _job["dalt"]
		col["dref"] = _job["dref"]
		col["weeds"] = _job["weeds"]
		# How high its stands stand, for the detail levels' distances.
		var y0 := INF
		var y1 := -INF
		for s in stands:
			y0 = minf(y0, float(s[1]))
			y1 = maxf(y1, float(s[1]))
		col["y0"] = y0 if not stands.is_empty() else 0.0
		col["y1"] = y1 if not stands.is_empty() else 0.0
	if bool(_job["near"]):
		if not col.has("lods"):
			_make_near_nodes(cc, col)
		col["tufts"] = _job["tufts"]
		col["base"] = _job["base"]
		col["far"] = _job["far"]
		col["base_at"] = _job["base_at"]
		col["far_at"] = _job["far_at"]
	elif col.has("lods"):
		_drop_near(cc)
	_job = {}
	_levels_dirty = true


## The nodes of column cc's laid-out tufts: per clump shape, one at each
## detail level.
func _make_near_nodes(cc: Vector2i, col: Dictionary) -> void:
	var nodes: Array = col["nodes"]
	var lods: Array = []   # per clump shape: its node at each detail level (null where it has none)
	var appear := float(_appearing.get(cc, 1.0))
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
			node.set_instance_shader_parameter("appear", appear)
			add_child(node)
			nodes.append(node)
			per_level.append(node)
		lods.append(per_level)
	col["lods"] = lods


## A stand was found on grass block (x, y, z) (`half`: a half-height one):
## keep it in scan `job` with what its look depends on, and add its distant
## tuft. Past LOD_DISTANT_M a stand is one tuft of the distant mesh, on its
## first tuft's spot, as tall as that tuft, wider for each tuft more the
## stand has (DISTANT_FILL), in its clump shape's colour (`shape_tints`), or
## the seeded stand's when one of its tufts is seeded.
## ld, d: TallGrass.local_density and site_density there.
func _found_stand(job: Dictionary, x: int, y: int, z: int, ld: float, d: float, half: bool, thick_as := -1.0) -> void:
	var ws := world.world_seed
	var base_y := float(y) + (0.5 if half else 1.0)
	var shape_of: Array[int] = job["shape_of"]
	var m := mini(TallGrass.model_at(ws, x, z, ld), shape_of.size() - 2)
	var seeds := TallGrass.seeds_at(ws, x, z, m)
	var thick := TallGrass.thick_at(ws, x, z, d) if thick_as < 0.0 else thick_as
	var hgt := TallGrass.height_at(ws, x, z)
	var fi: PackedInt32Array = job["fi"]
	fi.append(x)
	fi.append(y)
	fi.append(z)
	fi.append(m | (256 if seeds else 0))
	var ff: PackedFloat32Array = job["ff"]
	ff.append(ld)
	ff.append(d)
	ff.append(thick)
	ff.append(hgt)
	(job["stands"] as Array).append([x, base_y, z])
	var at := Vector2i(x, z)
	(job["bases"] as Dictionary)[at] = base_y
	var r := TallGrass.column_hash(ws, x, z)
	var shape := shape_of[m]
	var per: int = job["per"]
	var n := GrassTufts.count_for(thick, fposmod(r * 91.7, 1.0), per, float(job["curve"]))
	if _whole[shape]:
		n = 1
	var seeded_every: int = job["seeded_every"]
	var seed_first := int(fposmod(r * 53.9, 1.0) * float(seeded_every))
	var has_seed := seeds and n > posmod(seeded_every - 1 - seed_first, seeded_every)
	var fill: Array = TallGrass.fill_at(ws, x, z, ld)
	var size := float(fill[0])
	var tile: int = job["tile"]
	var ti := (posmod(x, tile) + posmod(z, tile) * tile) * per
	var rnd: PackedFloat32Array = job["rnd"]
	var q := ti * GrassTufts.RANDOMS
	var yaw := fposmod(rnd[q] + r, 1.0) * TAU
	var hj := fposmod(rnd[q + 1] + r * 7.31, 1.0)
	var wj := fposmod(rnd[q + 2] + r * 13.7, 1.0)
	var lj := fposmod(rnd[q + 3] + r * 29.3, 1.0)
	var mhs: Array[float] = job["mh"]
	var tall := float(job["h"]) * hgt * lerpf(float(job["thin"]), 1.0, thick) * (1.0 + (hj - 0.5) * 2.0 * float(job["jitter"]))
	var plain_h := tall * (mhs[m] if m < mhs.size() else 1.0)
	var high := tall * float(job["seeded_h"]) if has_seed else plain_h
	var wide := lerpf(float(job["w0"]), float(job["w1"]), wj) * size * lerpf(float(job["thin_w"]), 1.0, thick) * _tuft_w[shape] * (1.0 + DISTANT_FILL * float(n - 1))
	var px := 0.5
	var pz := 0.5
	if not _whole[shape]:
		var sp: Vector2 = (job["pts"] as PackedVector2Array)[ti]
		px = sp.x
		pz = sp.y
	px = 0.5 + (px - 0.5) * size + float(fill[1])
	pz = 0.5 + (pz - 0.5) * size + float(fill[2])
	var ca := cos(yaw) * wide
	var sa := sin(yaw) * wide
	var la := lj * TAU
	var lean := float(job["lean"]) * fposmod(lj * 5.3, 1.0) * high
	var tint := 0.9 + wj * 0.18
	var plain := _shape_tint[shape]
	var col := _shape_tint[shape_of[shape_of.size() - 1]] if has_seed else plain
	var buf: PackedFloat32Array = job["dist"]
	(job["dref"] as Dictionary)[at] = (buf.size() / 16) | (DREF_SEED if has_seed else 0)
	buf.append(ca)
	buf.append(cos(la) * lean)
	buf.append(sa)
	buf.append(float(x) + px)
	buf.append(0.0)
	buf.append(high)
	buf.append(0.0)
	buf.append(base_y)
	buf.append(-sa)
	buf.append(sin(la) * lean)
	buf.append(ca)
	buf.append(float(z) + pz)
	buf.append(col.r * tint)
	buf.append(col.g * tint * (0.97 + hj * 0.06))
	buf.append(col.b * tint)
	buf.append(0.0)   # the colour's alpha: 1 once the column's laid-out tufts take over nearer the camera (_flush_tiles)
	var alt: PackedFloat32Array = job["dalt"]
	alt.append(plain.r * tint)
	alt.append(plain.g * tint * (0.97 + hj * 0.06))
	alt.append(plain.b * tint)
	alt.append(plain_h / maxf(high, 0.001))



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
## ld, d: TallGrass.local_density and site_density there. thick, hgt, m and
## seeding: TallGrass.thick_at, height_at, model_at and seeds_at (1 or 0)
## there, when the scan has them already (`_found_stand`).
func _add_stand(job: Dictionary, x: int, y: int, z: int, ld: float, d: float, thick := -1.0, hgt := -1.0, m := -1, seeding := -1) -> void:
	var ws := world.world_seed
	var base_y := TallGrass.stand_base(world, x, y, z)
	var r := TallGrass.column_hash(ws, x, z)
	var shape_of: Array[int] = job["shape_of"]
	if m < 0:
		m = mini(TallGrass.model_at(ws, x, z, ld), shape_of.size() - 2)
	var seeds := TallGrass.seeds_at(ws, x, z, m) if seeding < 0 else seeding == 1
	if thick < 0.0:
		thick = TallGrass.thick_at(ws, x, z, d)
	if hgt < 0.0:
		hgt = TallGrass.height_at(ws, x, z)
	var shape := shape_of[m]
	var seeded_shape := shape_of[shape_of.size() - 1]
	var far_most: int = job["far_most"]
	var fars: Array = job["far"]
	var fill: Array = TallGrass.fill_at(ws, x, z, ld)
	var size := float(fill[0])
	var mhs: Array[float] = job["mh"]
	var mh := mhs[m] if m < mhs.size() else 1.0
	var tall := float(job["h"]) * hgt * lerpf(float(job["thin"]), 1.0, thick)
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
	(job["tufts"] as Dictionary)[Vector2i(x, z)] = refs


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
## isn't drawn (a tuft is left out by drawing it with no size). The distant
## tufts are set the same way, and the laid-out ones when the column is near.
func _draw(cc: Vector2i) -> void:
	var col: Dictionary = _cols[cc]
	var bases: Dictionary = col["bases"]
	var near := col.has("base")
	var tufts := {}
	var bufs: Array = []
	var fars: Array = []
	if near:
		tufts = col["tufts"]
		# Each buffer is the scan's own until a stand in it changes.
		bufs = (col["base"] as Array).duplicate()
		fars = (col["far"] as Array).duplicate()
	var dist: PackedFloat32Array = col["dist"]
	var dist_own := false
	var dref: Dictionary = col["dref"]
	var hours := authority.clock.hours
	var own := {}   # clump shapes whose buffers are this draw's own copies
	var growing := false
	var ids := _items_in(cc)
	var things := _things_by(cc)
	var plants: Array = things[0]
	var low: Array = things[1]
	col["isig"] = hash([ids, plants, low])
	var changed := {}   # Vector2i(x, z) -> [height share, width share, growing] and, round a low plant, how many of its tufts are drawn at most
	for k: Vector2i in authority.grass["cut"]:
		if not bases.has(k):
			continue
		var g := TallGrass.growth(authority.grass, k.x, k.y, hours)
		if g < 1.0:
			growing = true
			changed[k] = [g if g >= 0.05 else 0.0, 1.0, true]
	var pressed := _pressed(ids)
	for at: Vector2i in pressed:
		if bases.has(at) and absf(float(pressed[at]) - float(bases[at])) < 0.6:
			# Something lies here: the stand is pressed flat.
			var was: Array = changed.get(at, [1.0, 1.0, false])
			changed[at] = [float(was[0]) * GroundLook.GRASS_FLAT, GroundLook.GRASS_WIDE, was[2]]
	if not low.is_empty():
		# Round a low plant the grass gives way: shorter, thinner, fewer tufts
		# (looks only: the stand is all there to pull or cut).
		var gw: Dictionary = TallGrass.cfg()["give_way"]
		var beside := _pressed(low)
		for at: Vector2i in beside:
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var k := at + Vector2i(dx, dz)
					if k == at or not bases.has(k) or absf(float(beside[at]) - float(bases[k])) > 1.1:
						continue
					var was: Array = changed.get(k, [1.0, 1.0, false])
					if was.size() > 3:
						continue   # two plants beside one stand: once is enough
					changed[k] = [float(was[0]) * float(gw["height"]), float(was[1]) * float(gw["width"]), was[2], int(gw["tufts"])]
	var cleared := _pressed(plants)   # blocks a plant or placed thing stands on grow no grass
	for at: Vector2i in cleared:
		if bases.has(at) and absf(float(cleared[at]) - float(bases[at])) < 0.6:
			changed[at] = [0.0, 1.0, false]
	# A farm plot's weed tufts, crop or not, as tall and as many as its weeds
	# have grown (WeedTufts; Block, question 2243 (a)).
	var weeds: Dictionary = col.get("weeds", {})
	for at: Vector2i in weeds:
		if not dref.has(at):
			continue
		var lk := WeedTufts.look(authority, at.x, int(weeds[at]), at.y)
		var n := (tufts[at] as PackedInt32Array).size() / 3 if near and tufts.has(at) else 1
		changed[at] = [float(lk[0]), 1.0, false, ceili(float(lk[1]) * float(n)) if float(lk[1]) > 0.0 else 0]
	col["wsig"] = _weed_sig(col)
	for at: Vector2i in changed:
		var ch: Array = changed[at]
		# The stand's distant tuft.
		if not dist_own:
			# Packed arrays are shared, not copied, when handed on.
			dist = dist.duplicate()
			dist_own = true
		var dr: int = dref[at]
		var d0 := (dr & DREF_INDEX) * 16
		var d_high: float = ch[0]
		var d_wide: float = ch[1]
		if (dr & DREF_SEED) != 0 and bool(ch[2]):
			# Seed heads come once the stand is full: its plain look till then.
			var alt: PackedFloat32Array = col["dalt"]
			var a0 := (dr & DREF_INDEX) * 4
			dist[d0 + 12] = alt[a0]
			dist[d0 + 13] = alt[a0 + 1]
			dist[d0 + 14] = alt[a0 + 2]
			d_high *= alt[a0 + 3]
		if d_high <= 0.0:
			d_wide = 0.0
		for row in 3:
			dist[d0 + row * 4] *= d_wide
			dist[d0 + row * 4 + 1] *= d_high
			dist[d0 + row * 4 + 2] *= d_wide
		if not near:
			continue
		var refs: PackedInt32Array = tufts[at]
		var most := int(ch[3]) if ch.size() > 3 else 1 << 20
		for i in range(0, refs.size(), 3):
			var slot := refs[i]
			var high: float = ch[0]
			var wide: float = ch[1]
			if slot < 0:
				slot = -1 - slot
				if bool(ch[2]):
					high = 0.0   # seed heads come once the stand is full
			if i / 3 >= most:
				high = 0.0   # the grass gives way round a low plant: its first tufts only
			if not own.has(slot):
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
	if near:
		# The detail levels of a shape hold the same tufts, and the shader draws
		# each tuft at one of them; the furthest level holds only the first
		# "far_most" tufts of each stand, drawn there with its larger cubes.
		# Each level's node is given the cells it can draw (_show_cells).
		var counts: Array = []
		for i in bufs.size():
			counts.append((bufs[i] as PackedFloat32Array).size() / 16)
		col["bufs"] = bufs
		col["fars"] = fars
		col["counts"] = counts
		col.erase("cells")   # every level's node is filled again, now
		_show_cells(cc, col, _camera_pos())
	# The distant tufts: drawn by the column's tile (_flush_tiles).
	col["dbuf"] = dist
	col.erase("dsort")
	col["dcount"] = dist.size() / 16
	_tiles_dirty[tile_of(cc)] = true
	col["shown"] = -1   # _show_levels sets what is visible
	col["growing"] = growing
	_levels_dirty = true


## How tall the stand on column (x, z) of drawn chunk column cc is drawn: the
## tallest of its tufts' height scales, or its distant tuft's height in
## metres when the column's tufts aren't laid out (0 when it isn't drawn, -1
## when there is no stand there). For checks.
func stand_height(cc: Vector2i, at: Vector2i) -> float:
	var col: Dictionary = _cols.get(cc, {})
	if not col.has("dbuf") or not (col["bases"] as Dictionary).has(at):
		return -1.0
	if not col.has("bufs"):
		return (col["dbuf"] as PackedFloat32Array)[(int(col["dref"][at]) & DREF_INDEX) * 16 + 5]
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
	if not col.has("dbuf"):
		return 0
	var n := 0
	for at: Vector2i in col["bases"]:
		if stand_height(cc, at) > 0.0:
			n += 1
	return n



## The detail levels (bit lv set; DISTANT_BIT for the distant tufts) that a
## clump between `dmin` and `dmax` metres from the camera can be drawn at,
## given that each clump's hand-overs are moved by up to LOD_JITTER_M either
## way.
static func levels_between(dmin: float, dmax: float) -> int:
	var reach := LOD_JITTER_M + LOD_MARGIN_M
	var bands := lod_bands()
	var near: Vector2 = bands[0]
	var far: Vector2 = bands[1]
	var mask := 0
	if dmin - reach < near.y:
		mask |= 1
	if dmax + reach > near.x and dmin - reach < far.y:
		mask |= 2
	if dmax + reach > far.x and dmin - reach < LOD_DISTANT_M.y:
		mask |= 4
	if dmax + reach > LOD_DISTANT_M.x:
		mask |= DISTANT_BIT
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


## Show the distant tufts' tiles that a clump can be drawn in from where the
## camera is now (found again when the camera has moved LEVELS_STEP_M or a
## column was drawn): a tile whose columns are all so near that every stand
## is drawn as its laid-out tufts is hidden. A column with no laid-out tufts
## shows its distant ones alone. The laid-out tufts' own nodes are shown by
## `_show_cells`.
func _show_levels() -> void:
	var cam_pos := _camera_pos()
	if not _levels_dirty and cam_pos.distance_squared_to(_levels_cam) < LEVELS_STEP_M * LEVELS_STEP_M:
		return
	_levels_cam = cam_pos
	_levels_dirty = false
	var tile_on := {}   # tiles with a column that can show a distant tuft
	for cc in _cols:
		var col: Dictionary = _cols[cc]
		if not col.has("dbuf"):
			continue
		var mask := DISTANT_BIT
		if col.has("lods"):
			var reach := column_reach(cc, float(col["y0"]), float(col["y1"]), cam_pos)
			mask = levels_between(reach.x, reach.y)
		col["shown"] = mask
		if (mask & DISTANT_BIT) != 0 and int(col["dcount"]) > 0:
			tile_on[tile_of(cc)] = true
	for tc: Vector2i in _tiles:
		var tile: Dictionary = _tiles[tc]
		var on := tile_on.has(tc) and int(tile["count"]) > 0
		if on != bool(tile["on"]):
			tile["on"] = on
			(tile["node"] as Node3D).visible = on
		if on:
			# Far off the shader draws only a share of the stands
			# (THIN_*): send the tile no more than its nearest point
			# can show.
			var sent := tile_sent(tile["cuts"], thin_keep(tile_distance(tc, cam_pos) - LEVELS_STEP_M - THIN_MARGIN_M))
			if sent != int(tile["sent"]):
				tile["sent"] = sent
				(tile["node"] as MultiMeshInstance3D).multimesh.visible_instance_count = sent


## Where the camera is (the player, when there is no camera to ask).
func _camera_pos() -> Vector3:
	if is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			return WorldOrigin.world_of(cam)
	return WorldOrigin.world_of(target) if target.is_inside_tree() else target.position


## Keep the near columns' cells in step with the camera: a column's are
## found again (`_show_cells`) once the camera is CELLS_STEP_M from where
## they were found, a few columns a frame in turn within CELLS_BUDGET_US, and
## whatever the time once it is CELLS_FORCE_M from there, so a level's nodes
## never lack a tuft they should draw (they allow for CELLS_MARGIN_M). Standing
## still, or only looking round, this does nothing.
func _step_cells() -> void:
	var cam := _camera_pos()
	if cam.distance_squared_to(_cells_rest) < CELLS_REST_M * CELLS_REST_M:
		return
	var n := _near_list.size()
	var t0 := Time.get_ticks_usec()
	var spent := false
	var left := -1
	for k in n:
		var at := (_cells_i + k) % n
		var cc := _near_list[at]
		var col: Dictionary = _cols.get(cc, {})
		if not col.has("cells"):
			continue
		var moved := cam.distance_squared_to(col["cam"])
		if moved < CELLS_STEP_M * CELLS_STEP_M:
			continue
		if moved < CELLS_FORCE_M * CELLS_FORCE_M:
			spent = spent or Time.get_ticks_usec() - t0 >= CELLS_BUDGET_US
			if spent:
				if left < 0:
					left = at   # the next frame begins with this one
				continue
		_show_cells(cc, col, cam)
	if left < 0:
		_cells_rest = cam
	else:
		_cells_i = left


## Give each detail level's nodes of near column cc the tufts of the cells
## that level can draw from `cam` (`cell_masks`), and hide a node left with
## none. A level's nodes are filled again only when a cell they need is
## missing (then with the cells of CELLS_AHEAD_M further, so the next few
## steps need nothing), when more than CELLS_SPARE of their cells are no
## longer needed, or when the column was drawn again (`_draw` forgets its
## "cells").
func _show_cells(cc: Vector2i, col: Dictionary, cam: Vector3) -> void:
	var y0 := float(col["y0"])
	var y1 := float(col["y1"])
	var levels := LOD_CUBES.size()
	var near := column_reach(cc, y0, y1, cam).x - LOD_JITTER_M < LOD_DISTANT_M.y + CELLS_MARGIN_M + CELLS_AHEAD_M
	var need := PackedInt32Array()
	if near:
		need = cell_masks(cc, y0, y1, cam, CELLS_MARGIN_M)
	else:
		need.resize(levels)   # too far for any of its levels
	var have: PackedInt32Array = col.get("cells", PackedInt32Array())
	var fresh := have.size() != levels
	if fresh:
		have = PackedInt32Array()
		have.resize(levels)
	col["cam"] = cam
	var ahead := PackedInt32Array()
	var fill := 0   # the levels to fill, as bits
	for lv in levels:
		var to := have[lv]
		if need[lv] == 0:
			to = 0
		elif lv == 0:
			# The full tufts are most of the triangles, and few columns hold
			# any: their nodes are kept to just the cells needed.
			if fresh or (need[0] & ~to) != 0 or _more_bits(to & ~need[0], CELLS_SPARE_NEAR):
				to = need[0]
		elif fresh or (need[lv] & ~to) != 0 or _more_bits(to & ~need[lv], CELLS_SPARE):
			if ahead.is_empty():
				ahead = cell_masks(cc, y0, y1, cam, CELLS_MARGIN_M + CELLS_AHEAD_M)
			to = ahead[lv]
		if fresh or to != have[lv]:
			have[lv] = to
			fill |= 1 << lv
	col["cells"] = have
	if fill == 0:
		return
	var lods: Array = col["lods"]
	var last := levels - 1
	var bufs: Array = col["bufs"]
	for i in lods.size():
		# A clump shape the column has no tuft of is hidden once, then left.
		if not fresh and (bufs[i] as PackedFloat32Array).is_empty():
			continue
		var per_level: Array = lods[i]
		# A shape with no lighter copies is drawn whole by its one node.
		var only: bool = per_level.count(null) == last
		if only and not fresh:
			continue
		for lv in levels:
			if (fill & (1 << lv)) == 0:
				continue
			var node = per_level[lv]
			if node == null:
				continue
			var far: bool = lv == last and lv > 0
			var src: PackedFloat32Array = col["fars"][i] if far else bufs[i]
			var buf: PackedFloat32Array = src
			if not only and have[lv] != ALL_CELLS:
				buf = cells_slice(src, col["far_at"][i] if far else col["base_at"][i], have[lv])
			var n := buf.size() / 16
			if n > 0:
				var mm: MultiMesh = (node as MultiMeshInstance3D).multimesh
				if mm.instance_count != n:
					mm.instance_count = n
				mm.buffer = buf
			(node as Node3D).visible = n > 0


## Whether more than `most` bits of `bits` are set.
static func _more_bits(bits: int, most: int) -> bool:
	var n := 0
	while bits != 0:
		n += 1
		if n > most:
			return true
		bits &= bits - 1
	return false


## The part of a clump shape's tuft buffer `src` that lies in the cells of
## `cells` (bit c for cell c), in cell order. `at`: where each cell begins in
## it, then its length (`_mark_cells`).
static func cells_slice(src: PackedFloat32Array, at: PackedInt32Array, cells: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if cells == 0 or src.is_empty():
		return out
	var c := 0
	while c < CELL_COUNT:
		if (cells & (1 << c)) == 0:
			c += 1
			continue
		var c1 := c + 1
		while c1 < CELL_COUNT and (cells & (1 << c1)) != 0:
			c1 += 1
		if at[c1] > at[c]:
			out.append_array(src.slice(at[c], at[c1]))
		c = c1
	return out


## The cells of chunk column cc (bit c for cell c, `cell_of`) a tuft can be
## drawn in at each detail level of LOD_CUBES, seen from `cam`, for tufts
## standing between heights y0 and y1, were the camera to move up to `margin`
## metres: `levels_between` asked of each cell, so a level's nodes carry only
## the tufts near enough to its distances and the graphics card isn't sent
## the rest to draw as nothing.
static func cell_masks(cc: Vector2i, y0: float, y1: float, cam: Vector3, margin := CELLS_MARGIN_M) -> PackedInt32Array:
	var reach := LOD_JITTER_M + margin
	var bands := lod_bands()
	var near: Vector2 = bands[0]
	var far: Vector2 = bands[1]
	var in0 := (near.y + reach) * (near.y + reach)
	var out1 := maxf(near.x - reach, 0.0) * maxf(near.x - reach, 0.0)
	var in1 := (far.y + reach) * (far.y + reach)
	var out2 := maxf(far.x - reach, 0.0) * maxf(far.x - reach, 0.0)
	var in2 := (LOD_DISTANT_M.y + reach) * (LOD_DISTANT_M.y + reach)
	var size := float(VoxelDefs.CHUNK) / float(CELLS)
	var near_y := maxf(0.0, maxf(y0 - cam.y, cam.y - y1))
	var far_y := maxf(absf(cam.y - y0), absf(cam.y - y1))
	near_y *= near_y
	far_y *= far_y
	# Along each axis, the nearest and furthest a cell's ground can be, squared.
	var near_x := PackedFloat32Array()
	var far_x := PackedFloat32Array()
	var near_z := PackedFloat32Array()
	var far_z := PackedFloat32Array()
	for i in CELLS:
		var lo := float(cc.x * VoxelDefs.CHUNK) + float(i) * size
		var dn := maxf(0.0, maxf(lo - cam.x, cam.x - lo - size))
		var df := maxf(cam.x - lo, lo + size - cam.x)
		near_x.append(dn * dn)
		far_x.append(df * df)
		lo = float(cc.y * VoxelDefs.CHUNK) + float(i) * size
		dn = maxf(0.0, maxf(lo - cam.z, cam.z - lo - size))
		df = maxf(cam.z - lo, lo + size - cam.z)
		near_z.append(dn * dn)
		far_z.append(df * df)
	var m0 := 0
	var m1 := 0
	var m2 := 0
	var bit := 1
	for cz in CELLS:
		var nz := near_z[cz] + near_y
		var fz := far_z[cz] + far_y
		for cx in CELLS:
			var dn := near_x[cx] + nz
			var df := far_x[cx] + fz
			if dn < in0:
				m0 |= bit
			if df > out1 and dn < in1:
				m1 |= bit
			if df > out2 and dn < in2:
				m2 |= bit
			bit <<= 1
	return PackedInt32Array([m0, m1, m2])


## The share of the distant tufts drawn d metres from the camera (the
## shader's grass_thin): all of them up to THIN_M.x, THIN_KEEP at THIN_M.y.
static func thin_keep(d: float) -> float:
	return lerpf(1.0, THIN_KEEP, clampf((d - THIN_M.x) / (THIN_M.y - THIN_M.x), 0.0, 1.0))


## A stand's thinning number, 0 to 1: it is drawn where the share kept
## (`thin_keep`) is above it. The same wherever the stand is found from.
static func thin_number(world_seed: int, x: int, z: int) -> float:
	return fposmod(TallGrass.column_hash(world_seed, x, z) * 71.3, 1.0)


## How far the camera is from the nearest point of tile tc, level with it.
static func tile_distance(tc: Vector2i, cam: Vector3) -> float:
	var side := float(DISTANT_TILE * VoxelDefs.CHUNK)
	var lo := Vector2(tc.x, tc.y) * side
	var at := Vector2(cam.x, cam.z)
	return at.distance_to(at.clamp(lo, lo + Vector2(side, side)))


## How many of a tile's tufts (kept in THIN_STEPS runs by thinning number,
## `cuts` where each begins) are sent where at most the share `keep` shows.
static func tile_sent(cuts: PackedInt32Array, keep: float) -> int:
	return cuts[clampi(ceili(keep * float(THIN_STEPS)), 1, THIN_STEPS)]


## Column `col`'s distant tufts in the order a tile keeps them: by thinning
## number, in THIN_STEPS runs. [the buffer, where each run begins (in tufts,
## THIN_STEPS + 1 numbers)]. Each tuft's colour alpha carries its number
## (half of it, and 0.5 more once the column's laid-out tufts take over
## nearer the camera: grass_sway.gdshaderinc). Kept with the column until it
## is drawn again or its tufts are laid out or let go.
func _thin_sorted(col: Dictionary) -> Array:
	var laid := col.has("base")
	if col.has("dsort") and bool(col["dsort"][2]) == laid:
		return col["dsort"]
	var dbuf: PackedFloat32Array = col["dbuf"]
	var n := dbuf.size() / 16
	var ws := world.world_seed
	var keys := PackedInt64Array()
	keys.resize(n)
	for i in n:
		var o := i * 16
		keys[i] = (int(thin_number(ws, floori(dbuf[o + 3]), floori(dbuf[o + 11])) * 65535.0) << 16) | i
	keys.sort()
	var out := PackedFloat32Array()
	var cuts := PackedInt32Array()
	cuts.resize(THIN_STEPS + 1)
	var run := 0
	var add := 0.5 if laid else 0.0
	for k in n:
		var key := keys[k]
		var num := float(key >> 16) / 65536.0
		while run < int(num * float(THIN_STEPS)):
			run += 1
			cuts[run] = k
		var o := (key & 0xffff) * 16
		out.append_array(dbuf.slice(o, o + 16))
		out[out.size() - 1] = add + num * 0.5
	while run < THIN_STEPS:
		run += 1
		cuts[run] = n
	var res: Array = [out, cuts, laid]
	col["dsort"] = res
	return res


## The tile chunk column cc's distant tufts are drawn in.
static func tile_of(cc: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cc.x) / float(DISTANT_TILE)), floori(float(cc.y) / float(DISTANT_TILE)))


## Put together again each tile whose columns' distant tufts changed: one
## MultiMesh of them all (a node per column was 130 draw calls more). A
## column with laid-out tufts marks its distant ones (colour alpha 1) so the
## shader hands over to them past LOD_DISTANT_M; the others' are drawn at
## every distance, so there is never a gap while a column waits to be laid
## out. A new tile waits for all its columns in reach to be scanned and comes
## in as one over APPEAR_SECONDS, not a column at a time.
func _flush_tiles() -> void:
	for tc: Vector2i in _tiles_dirty.keys():
		var tile: Dictionary = _tiles.get(tc, {})
		var buf := PackedFloat32Array()
		var held := false
		var any := false
		var parts: Array = []   # each column's distant tufts in thinning order (`_thin_sorted`)
		for i in DISTANT_TILE * DISTANT_TILE:
			var cc := Vector2i(tc.x * DISTANT_TILE + i % DISTANT_TILE, tc.y * DISTANT_TILE + i / DISTANT_TILE)
			var col: Dictionary = _cols.get(cc, {})
			if not col.has("dbuf"):
				held = held or _want.has(cc)
				continue
			any = true
			parts.append(_thin_sorted(col))
		# Run by run of the thinning numbers, every column's tufts of that
		# run: the first runs are then all a far tile needs to be sent.
		var cuts := PackedInt32Array()
		cuts.resize(THIN_STEPS + 1)
		for b in THIN_STEPS:
			for part: Array in parts:
				var pc: PackedInt32Array = part[1]
				if pc[b + 1] > pc[b]:
					buf.append_array((part[0] as PackedFloat32Array).slice(pc[b] * 16, pc[b + 1] * 16))
			cuts[b + 1] = buf.size() / 16
		if tile.is_empty():
			if held:
				continue
			_tiles_dirty.erase(tc)
			if not any:
				continue
			var node := MultiMeshInstance3D.new()
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _distant
			node.multimesh = mm
			node.extra_cull_margin = 1.5   # the thinned far tufts are drawn up to twice as wide (THIN_*)
			node.visible = false
			node.set_instance_shader_parameter("appear", 0.0)
			add_child(node)
			tile = {"node": node, "count": 0, "on": false, "sent": -1}
			_tiles[tc] = tile
			_tile_appearing[tc] = 0.0
		else:
			_tiles_dirty.erase(tc)
			if not any:
				(tile["node"] as Node).queue_free()
				_tiles.erase(tc)
				_tile_appearing.erase(tc)
				continue
		var count := buf.size() / 16
		var tmm: MultiMesh = (tile["node"] as MultiMeshInstance3D).multimesh
		tmm.instance_count = count
		if count > 0:
			tmm.buffer = buf
		tile["count"] = count
		tile["cuts"] = cuts
		tile["sent"] = -1   # the MultiMesh draws all of a new buffer until _show_levels says how much
		tmm.visible_instance_count = -1
		_levels_dirty = true


## The distant tuft: what a whole stand is drawn as past LOD_DISTANT_M, where
## a tuft is a few pixels (Block, 2026-12-20: draw grass further off without
## it costing frames). Three square blades leaning apart, of three heights,
## 24 triangles, one mesh for every clump shape: it is 1 m tall and 1 m
## across before the instance sizes it, and grey, light at the tips and dark
## at the foot, so the instance's colour makes it its shape's (`shape_tints`).
## Blocky like the rest (Block's art rule), with the tufts' upward normals
## and material.
static func make_distant_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var heights: Array[float] = [1.0, 0.78, 0.6]
	var low := Color(0.5, 0.62, 0.42)   # the foot stays green under a straw tip
	for k in heights.size():
		var ang := TAU * float(k) / float(heights.size()) + 0.35
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var foot := out * 0.17
		var tip := out * 0.46 + Vector3(0.0, heights[k], 0.0)
		var high := Color(1.0, 1.0, 1.0).lerp(low, (1.0 - heights[k]) * 0.6) * 1.12
		var corners: Array[Vector3] = []
		for c in 4:
			var sx := -1.0 if c == 0 or c == 3 else 1.0
			var sz := -1.0 if c < 2 else 1.0
			corners.append(side * sx + out * sz)
		for c in 4:   # the four sides; the top is left open (it is a few centimetres, seen from far off)
			var a := corners[c]
			var b := corners[(c + 1) % 4]
			var normal := ((a + b).normalized() * 0.35 + Vector3.UP).normalized()
			var quad: Array[Vector3] = [foot + a * 0.14, foot + b * 0.14, tip + b * 0.1, tip + a * 0.1]
			# Wound clockwise seen from outside, like the tufts' cubes.
			if (quad[1] - quad[0]).cross(quad[2] - quad[0]).dot(a + b) > 0.0:
				quad = [quad[1], quad[0], quad[3], quad[2]]
			var at := verts.size()
			for v in quad:
				verts.append(v)
				nrm.append(normal)
				var shade := low.lerp(high, clampf(v.y / heights[k], 0.0, 1.0))
				cols.append(Color(shade.r, shade.g, shade.b, 1.0))
			idx.append_array([at, at + 1, at + 2, at, at + 2, at + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _material(true, LOD_CUBES.size()))
	return mesh


## Each clump shape's colour as a distant tuft (as the shader takes cell
## colours: linear): the mean of the lightest third of the cells in the
## upper part of its clump, which is what catches the eye from far off (the
## light blade tips, the seeded stand's straw heads); the distant mesh
## darkens it toward the foot. A shape that isn't a voxel scene takes the
## drawn blades' tip colour.
static func shape_tints() -> Array[Color]:
	var out: Array[Color] = []
	var names := shape_names()
	for i in names.size():
		var tint := TIP_COLOR.srgb_to_linear()
		if is_voxel_shape(i):
			var cells: Dictionary = VoxelItems.scene_cells(names[i].trim_prefix(VoxelItems.PATH))["cells"]
			var top := 0
			for k: Vector3i in cells:
				top = maxi(top, k.y + 1)
			var upper: Array = []   # [lightness, colour]
			for k: Vector3i in cells:
				if k.y * 5 >= top * 3:
					var c: Color = (cells[k] as Color).srgb_to_linear()
					upper.append([c.r * 0.3 + c.g * 0.59 + c.b * 0.11, c])
			upper.sort_custom(func(x, y): return x[0] > y[0])
			var n := maxi(1, upper.size() / 3)
			if not upper.is_empty():
				var sum := Vector3.ZERO
				for j in n:
					var c: Color = upper[j][1]
					sum += Vector3(c.r, c.g, c.b)
				tint = Color(sum.x / n, sum.y / n, sum.z / n)
		out.append(tint)
	return out


## How wide a tuft of each clump shape is, in metres: the mean of the tufts
## its clump is cut into (0.4 for a shape that isn't a voxel scene).
static func tuft_widths() -> Array[float]:
	var out: Array[float] = []
	for i in shape_names().size():
		var tc := tuft_cells(i)
		if tc.is_empty():
			out.append(0.4)
			continue
		var sum := 0.0
		for piece: Dictionary in tc["pieces"]:
			var lo := Vector2i(1 << 20, 1 << 20)
			var hi := Vector2i(-(1 << 20), -(1 << 20))
			for k: Vector3i in piece:
				lo = Vector2i(mini(lo.x, k.x), mini(lo.y, k.z))
				hi = Vector2i(maxi(hi.x, k.x), maxi(hi.y, k.z))
			sum += float(hi.x - lo.x + 1 + hi.y - lo.y + 1) * 0.5 * float(tc["v"])
		out.append(sum / float((tc["pieces"] as Array).size()))
	return out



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
## A face's two triangles share their corners (`shared_corners`): the same
## triangles from a third fewer vertices, and the tufts near the camera were
## most of the vertices the grass sent the graphics card.
static func cells_mesh(cells: Dictionary, v: float, level := -1) -> ArrayMesh:
	var src := VoxelItems.grid_mesh(cells, v, Vector3.ZERO, false, "", false)
	if src == null:
		return null
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for k in nrm.size():
			nrm[k] = (nrm[k] * 0.35 + Vector3.UP).normalized()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_COLOR] = a[Mesh.ARRAY_COLOR]
		if a[Mesh.ARRAY_INDEX] != null:
			arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		else:
			arr = shared_corners(arr)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, _material(true, level))
	return out


## Surface arrays of faces given as VoxelItems.grid_mesh gives them (six
## vertices a face: corners 0, 1, 2, then 0, 2, 3), with each face's four
## corners kept once and its two triangles naming them by index. The
## triangles are the same ones; arrays of any other length come back as
## they are.
static func shared_corners(arr: Array) -> Array:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	if verts.size() % 6 != 0:
		return arr
	var faces := verts.size() / 6
	var v2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	var c2 := PackedColorArray()
	var idx := PackedInt32Array()
	v2.resize(faces * 4)
	n2.resize(faces * 4)
	c2.resize(faces * 4)
	idx.resize(faces * 6)
	for f in faces:
		var from := f * 6
		var to := f * 4
		# The fourth corner is the face's last vertex.
		if verts[from + 3] != verts[from] or verts[from + 4] != verts[from + 2]:
			return arr
		for c in 4:
			var at := from + (c if c < 3 else 5)
			v2[to + c] = verts[at]
			n2[to + c] = nrm[at]
			c2[to + c] = cols[at]
		idx[from] = to
		idx[from + 1] = to + 1
		idx[from + 2] = to + 2
		idx[from + 3] = to
		idx[from + 4] = to + 2
		idx[from + 5] = to + 3
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v2
	out[Mesh.ARRAY_NORMAL] = n2
	out[Mesh.ARRAY_COLOR] = c2
	out[Mesh.ARRAY_INDEX] = idx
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
## fade_dither.gdshaderinc; the level after the last of LOD_CUBES is the
## distant tufts'); -1 is a clump drawn at every distance.
static func _material(back_only := false, level := -1) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/tall_grass_back.gdshader" if back_only else "res://scripts/world/tall_grass.gdshader")
	mat.set_shader_parameter("grass_fade", Vector2(FADE_FROM_M, FADE_TO_M))
	mat.set_shader_parameter("grass_tone", tone())
	var vary := vary()
	mat.set_shader_parameter("grass_vary", vary["bend"])
	mat.set_shader_parameter("grass_splay", vary["splay"])
	mat.set_shader_parameter("grass_vary_h", vary["height_m"])
	mat.set_shader_parameter("grass_vary_tint", vary["tint"])
	if level >= 0:
		mat.set_meta("lod_level", level)
		mat.set_shader_parameter("fade_jitter", LOD_JITTER_M)
		_set_level_bands(mat, level)
		if level >= LOD_CUBES.size():   # the distant tufts thin out further off, the kept ones wider (THIN_*)
			mat.set_shader_parameter("grass_thin", Vector3(THIN_M.x, THIN_M.y, THIN_KEEP))
			mat.set_shader_parameter("grass_widen", THIN_WIDEN)
			mat.set_shader_parameter("grass_thin_soft", THIN_SOFT)
	return mat


## Give detail level `level`'s material the hand-over distances in use
## (`lod_bands`): it fades in over the band before its own and out over its
## own; the distant tufts' level only fades in.
static func _set_level_bands(mat: ShaderMaterial, level: int) -> void:
	var b := lod_bands()
	var bands: Array[Vector2] = [b[0], b[1], LOD_DISTANT_M]
	if level > 0:
		mat.set_shader_parameter("fade_in", bands[level - 1])
	if level < bands.size():
		mat.set_shader_parameter("fade_out", bands[level])


## The near detail levels' hand-over bands in use, [full to half, half to
## quarter] (each a Vector2 of [from, to] metres): LOD_NEAR_M and LOD_FAR_M,
## or the LOD_LIGHT_* pair when the Graphics option "Full grass detail distance" is
## short (`set_detail`; Low, question 1711). Kept in Engine metadata, so the
## static helpers and tests read the same bands as the view.
static func lod_bands() -> Array:
	if Engine.has_meta(LOD_META):
		return Engine.get_meta(LOD_META)
	return [LOD_NEAR_M, LOD_FAR_M]


static func lod_near() -> Vector2:
	return lod_bands()[0]


static func lod_far() -> Vector2:
	return lod_bands()[1]


## The bands for a "Full grass detail distance" value in metres (GameSettings
## graphics/grass_detail_m): the light pair at LIGHT_DETAIL_M or less.
static func bands_for(detail_m: float) -> Array:
	if detail_m <= LIGHT_DETAIL_M:
		return [LOD_LIGHT_NEAR_M, LOD_LIGHT_FAR_M]
	return [LOD_NEAR_M, LOD_FAR_M]


## The bands the player's Graphics options ask for now.
static func wanted_bands() -> Array:
	return bands_for(float(GameSettings.get_value("graphics", "grass_detail_m")))


## Use the hand-over bands `bands` ([near, far], `bands_for`): every detail
## level's material is given them, and the levels and cells shown are found
## again at once, so the change shows on the next frame. Called by `setup`
## and when the Graphics option changes (`_process_step`).
func set_detail(bands: Array) -> void:
	Engine.set_meta(LOD_META, bands)
	for mat in _materials:
		if mat.has_meta("lod_level"):
			_set_level_bands(mat, int(mat.get_meta("lod_level")))
	_levels_dirty = true
	_cells_rest = Vector3(INF, INF, INF)
	for cc in _near_list:
		var col: Dictionary = _cols.get(cc, {})
		if col.has("cells"):
			col["cam"] = Vector3(INF, INF, INF)


## What every grass colour is multiplied by, red, green and blue (plants.json
## tall_grass "tone"; Block, 2026-12-21: "tall grass needs to be darker so
## the color matches the grass block better"). The shader applies it to near
## tufts and distant tufts alike, before the season's colours.
## How each tuft is bent into its own shape in the shader (Kyle, 2026-12-23:
## the tufts all looked alike; grass_sway.gdshaderinc's grass_vary): from
## data/plants.json tall_grass "tufts" "vary": {"bend": [curl in radians,
## squash share, bow per metre out], "splay": [in, out], "height_m": the
## height they are reached at, "tint": [warm or cool share, paler tips]}. A missing "vary" turns it off.
static func vary() -> Dictionary:
	var v: Dictionary = GrassTufts.cfg().get("vary", {})
	var curl := clampf(float(v.get("curl", 0.0)), 0.0, PI)
	var squash := clampf(float(v.get("squash", 0.0)), 0.0, 0.6)
	var bow := clampf(float(v.get("bow", 0.0)), 0.0, 2.0)
	var splay: Array = v.get("splay", [0.0, 0.0])
	return {"bend": Vector3(curl, squash, bow),
		"splay": Vector2(clampf(float(splay[0]), 0.0, 0.8), clampf(float(splay[1]), 0.0, 1.5)),
		"height_m": maxf(0.0, float(v.get("height_m", 0.0))),
		"tint": Vector2(clampf(float(v.get("warm", 0.0)), 0.0, 0.5), clampf(float(v.get("tips", 0.0)), 0.0, 1.0))}


static func tone() -> Vector3:
	var t: Array = TallGrass.cfg().get("tone", [1.0, 1.0, 1.0])
	if t.size() != 3:
		return Vector3.ONE
	return Vector3(clampf(float(t[0]), 0.1, 2.0), clampf(float(t[1]), 0.1, 2.0), clampf(float(t[2]), 0.1, 2.0))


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
