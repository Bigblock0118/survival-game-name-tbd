class_name SnowView
extends Node
## Lying snow and ice on screen (Block, question 200; first draft). Client
## side only: reads Snow and Ice for the clock's time and sets the block and
## water shaders' uniforms; never changes the game.
##
## Snow shows on the tops of blocks open to the sky. The block shader can't
## see what is overhead, so this builds a small cover map around the camera
## (`WIN` metres, one texel a metre, R = the height of the highest thing
## that covers the column) a few columns a frame, and only while snow lies or
## the ground is wet enough for puddles, which keep out from under roofs too.
## A top face at or above its column's cover height gets the snow; beyond the
## map every top face counts as open. Sea water's cover moves with the tide
## (G = the share of the tide it takes, Sea.surface_shift): the flats the
## tide leaves get their snow near the camera as they do beyond the map
## (Kyle, 2026-12-26: "snow starts far away and is not close to the
## player", standing on the flats at low water). Water freezes in the water shader by
## the current (the flow map it already reads) and the still-water ice
## thickness at the camera's latitude.
##
## Colder up high (Block, question 3225): the snow and ice are handed over
## at each of Snow's height levels (`Snow.levels`) with the cooling per
## metre (Climate.cool_c), and the shaders pick them by the face's height,
## so the mountain tops stay white while the valleys thaw.
##
## Snow builds up (Kyle, 2026-12-26: "the more it snows it should build
## up", card: a raised snow layer near you): near the camera a snow surface
## is drawn over each open column, raised by the depth lying there, from
## LAYER_MIN_CM up to Snow's max_cm, with a side down to the column's top
## where it steps. One mesh of WIN by WIN columns and one material (one draw
## call, no shadows), placed with the cover map; its shader reads the cover
## map (B: 1 water, 2 a sloped cover; no layer on either) and the depth by
## height, and thins the layer out over the last LAYER_FADE_M before
## `cover_far`, past which the block shader's white tops go on alone.

const WIN := 96
const STEP := 16                # the window moves in whole steps
const BUDGET_US := 1500         # time spent building per frame
const PUDDLE_WET := 0.15         # ground this wet has puddles (blocks.gdshader), which need the cover map too
const UP := 24                  # blocks above the generated surface scanned
const LAYER_MIN_CM := 2.0       # the raised layer shows from this depth (thinner snow is the block shader's white alone)
const LAYER_FADE_M := 8.0       # the layer thins out over this before cover_far
const LAYER_SHADER := "res://scripts/world/snow_layer.gdshader"
const TRAIL_SHADER := "res://scripts/world/snow_trail.gdshader"

var world: VoxelWorld
var block_mat: ShaderMaterial
var water_mat: ShaderMaterial

var _img: Image
var _tex: ImageTexture
var _origin := Vector2i(1 << 30, 0)   # the shown map's north-west corner
var _build_origin := Vector2i.ZERO
var _build_row := -1                  # row being built, -1 when idle
var _build_col := 0                   # next column of that row
var _reuse := Rect2i()                # world columns copied from the shown map
var _build_edit := -1
var _shown_edit := -1
var _next: Image
var snow_cm := 0.0                    # at the camera
var ice_cm := 0.0
var _holes_shown := 0   # broken ice columns the water draws open (ThinIce)
var snow_any := 0.0                   # the most at any height
var ground_wet := 0.0                 # 0..1 after rain (WeatherView.wet, set by main)
var layer: MeshInstance3D             # the raised snow layer near the camera
var layer_mat: ShaderMaterial
var trail_mat: ShaderMaterial         # the trails pressed into the layer (SnowTrailViews)
var _grass: Array[ShaderMaterial] = []   # the tall grass, buried by deep snow
var _grass_levels := PackedFloat32Array()   # the depths the grass was last given


func _init(w: VoxelWorld, blocks: ShaderMaterial, water: ShaderMaterial) -> void:
	name = "SnowView"
	world = w
	block_mat = blocks
	water_mat = water
	_img = Image.create(WIN, WIN, false, Image.FORMAT_RGBF)
	_img.fill(Color(1e6, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	block_mat.set_shader_parameter("cover", _tex)
	block_mat.set_shader_parameter("cover_size", float(WIN))
	_set_origin(Vector2i.ZERO)
	var c := Snow.cfg()
	var t := Climate.cfg("temperature")
	var none := PackedFloat32Array()
	none.resize(Snow.LEVELS)
	none.fill(0.0)
	for m in [block_mat, water_mat]:
		m.set_shader_parameter("snow_levels", none)
		m.set_shader_parameter("ice_levels", none)
		m.set_shader_parameter("cool_from_m", float(t["cool_from_m"]))
		m.set_shader_parameter("cool_per_m", float(t["c_per_m_up"]))
		m.set_shader_parameter("cool_max_c", float(t["cool_max_c"]))
		m.set_shader_parameter("level_c", Snow.LEVEL_C)
	block_mat.set_shader_parameter("snow_any", 0.0)
	block_mat.set_shader_parameter("cover_far", WIN * 0.5 - float(STEP))
	water_mat.set_shader_parameter("ice_walk_cm", float(c["thin"]["run_cm"]))   # white and solid only where it is safe: clear, dark ice is thin (ThinIce)
	water_mat.set_shader_parameter("ice_open_mps", float(c["open_mps"]))
	water_mat.set_shader_parameter("ice_shallow_m", float(c["shallow_m"]))
	water_mat.set_shader_parameter("deep_ice_levels", none)
	water_mat.set_shader_parameter("ice_any", 0.0)
	water_mat.set_shader_parameter("ice_deep_m", float(c["deep_m"]))
	_make_layer(t)


func _make_layer(t: Dictionary) -> void:
	layer_mat = _layer_material(LAYER_SHADER, t)
	trail_mat = _layer_material(TRAIL_SHADER, t)
	layer = MeshInstance3D.new()
	layer.name = "SnowLayer"
	layer.mesh = layer_mesh(WIN)
	layer.material_override = layer_mat
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.extra_cull_margin = 16384.0   # the shader moves the columns up and down
	layer.visible = false
	add_child(layer)


## A material of the raised snow: the layer itself or the trails in it.
func _layer_material(shader: String, t: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	mat.set_shader_parameter("cover", _tex)
	mat.set_shader_parameter("cover_far", WIN * 0.5 - float(STEP))
	mat.set_shader_parameter("fade_m", LAYER_FADE_M)
	mat.set_shader_parameter("min_cm", LAYER_MIN_CM)
	_height_params(mat, t)
	return mat


## The cooling with height and no snow yet (snow_height.gdshaderinc).
static func _height_params(mat: ShaderMaterial, t: Dictionary) -> void:
	mat.set_shader_parameter("cool_from_m", float(t["cool_from_m"]))
	mat.set_shader_parameter("cool_per_m", float(t["c_per_m_up"]))
	mat.set_shader_parameter("cool_max_c", float(t["cool_max_c"]))
	mat.set_shader_parameter("level_c", Snow.LEVEL_C)
	var none := PackedFloat32Array()
	none.resize(Snow.LEVELS)
	none.fill(0.0)
	mat.set_shader_parameter("snow_levels", none)


## Bury the tall grass drawn with `mats` (TallGrassView.materials) as the
## snow deepens (Kyle, 2026-12-28).
func bury_grass(mats: Array[ShaderMaterial]) -> void:
	_grass = mats
	_grass_levels = PackedFloat32Array()
	for m in _grass:
		_height_params(m, Climate.cfg("temperature"))
		m.set_shader_parameter("grass_bury_cm", TallGrass.bury_cm())
		m.set_shader_parameter("cover", _tex)
		m.set_shader_parameter("cover_origin", Vector2(_origin))


## Hand the grass the snow's depths, only when they have changed enough to
## see: it has many materials.
func _snow_on_grass(sn: PackedFloat32Array) -> void:
	var same := _grass_levels.size() == sn.size()
	for i in sn.size():
		same = same and absf(_grass_levels[i] - sn[i]) < 0.1
	if same:
		return
	_grass_levels = sn.duplicate()
	for m in _grass:
		m.set_shader_parameter("snow_levels", sn)
		m.set_shader_parameter("snow_any", snow_any)


## Has the raised layer a flat top at height `y` (m) on column (x, z), as far
## as the shown cover map knows? A trail is only drawn where it has.
func has_layer(x: int, z: int, y: float) -> bool:
	var c := Vector2i(x, z) - _origin
	if not layer.visible or c.x < 0 or c.y < 0 or c.x >= WIN or c.y >= WIN:
		return false
	var cv := _img.get_pixel(c.x, c.y)
	return cv.b < 0.5 and absf(cv.r - y) < 0.1


## The layer's mesh: `n` by `n` one-metre columns, each a top and four sides.
## UV is the column (cover map texel), UV2.x 1 on a top edge and 0 on a
## side's foot, which the shader puts at the column's top. `size` is a
## column's width in metres (a trail's cells are smaller, SnowTrailViews).
static func layer_mesh(n: int, size := 1.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	var sides := [
		[Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],   # north edge
		[Vector3(1, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)],    # south
		[Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(-1, 0, 0)],   # west
		[Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(1, 0, 0)],    # east
	]
	for z in n:
		for x in n:
			var o := Vector3(x, 0, z)
			var cell := Vector2(x, z)
			var b := verts.size()
			for c in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]:
				verts.append((o + c) * size)
				norms.append(Vector3.UP)
				uvs.append(cell)
				uv2s.append(Vector2(1, 0))
			idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
			for sd in sides:
				b = verts.size()
				var a: Vector3 = o + sd[0]
				var e: Vector3 = o + sd[1]
				for v in [[a, 1.0], [e, 1.0], [e, 0.0], [a, 0.0]]:
					verts.append((v[0] as Vector3) * size)
					norms.append(sd[2])
					uvs.append(cell)
					uv2s.append(Vector2(v[1], 0))
				idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2s
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## How high the raised layer stands over open ground for `cm` of lying snow
## (metres; 0 below LAYER_MIN_CM): footprints in snow are lifted onto it.
static func layer_m(cm: float) -> float:
	return cm / 100.0 if cm >= LAYER_MIN_CM else 0.0


func _set_origin(o: Vector2i) -> void:
	_origin = o
	block_mat.set_shader_parameter("cover_origin", Vector2(o))
	if layer != null:
		layer.position = Vector3(o.x, 0.0, o.y)
		layer_mat.set_shader_parameter("cover_origin", Vector2(o))
		trail_mat.set_shader_parameter("cover_origin", Vector2(o))
	for m in _grass:
		m.set_shader_parameter("cover_origin", Vector2(o))


## Each frame from main.
func update(hours: float, cam: Vector3) -> void:
	var lat := Climate.latitude_at(world, cam)
	Snow.warm_near(hours, lat)   # the next latitudes' snow, a little each frame
	var cool := Climate.cool_at(world, cam)
	snow_cm = Snow.depth_cm(hours, lat, cool)
	ice_cm = Ice.still_cm(hours, lat, cool)
	var sn := Snow.levels(hours, lat, "snow")
	var ic := Snow.levels(hours, lat, "ice")
	snow_any = 0.0
	for v in sn:
		snow_any = maxf(snow_any, v)
	block_mat.set_shader_parameter("snow_levels", sn)
	block_mat.set_shader_parameter("snow_any", snow_any)
	block_mat.set_shader_parameter("cover_centre", Vector2(cam.x, cam.z))
	for m: ShaderMaterial in [layer_mat, trail_mat]:
		m.set_shader_parameter("snow_levels", sn)
		m.set_shader_parameter("cover_centre", Vector2(cam.x, cam.z))
	_snow_on_grass(sn)
	layer.visible = snow_any >= LAYER_MIN_CM and _shown_edit >= 0
	water_mat.set_shader_parameter("snow_levels", sn)
	water_mat.set_shader_parameter("ice_levels", ic)
	var deep := Snow.levels(hours, lat, "deep_ice")
	water_mat.set_shader_parameter("deep_ice_levels", deep)
	var ice_any := 0.0
	for v in ic:
		ice_any = maxf(ice_any, v)
	for v in deep:
		ice_any = maxf(ice_any, v)
	water_mat.set_shader_parameter("ice_any", ice_any)
	water_mat.set_shader_parameter("sea_ice_cm", Ice.sea_cm(hours, lat))
	water_mat.set_shader_parameter("tide_m", world.tide_m if world != null else 0.0)
	block_mat.set_shader_parameter("tide_m", world.tide_m if world != null else 0.0)
	_show_holes(hours, cam)
	SeaWaves.to_shader(water_mat, world, cam, hours)
	# Frost needs the cover map too: none under a roof.
	if snow_any < 0.05 and ground_wet < PUDDLE_WET and WinterSigns.frost(hours, lat, cool) < 0.01:
		_build_row = -1
		return
	var want := Vector2i(floori((cam.x - WIN * 0.5) / STEP) * STEP, floori((cam.z - WIN * 0.5) / STEP) * STEP)
	if _build_row < 0 and (want != _origin or world.edit_count != _shown_edit):
		_build_origin = want
		_build_row = 0
		_build_col = 0
		_next = Image.create(WIN, WIN, false, Image.FORMAT_RGBF)
		# Moved on with nothing edited: the part of the shown map that is
		# still in the window is copied over and only the new strip is found.
		_reuse = Rect2i()
		if world.edit_count == _shown_edit and _origin.x < (1 << 29):
			var keep := Rect2i(_origin, Vector2i(WIN, WIN)).intersection(Rect2i(want, Vector2i(WIN, WIN)))
			if keep.has_area():
				_next.blit_rect(_img, Rect2i(keep.position - _origin, keep.size), keep.position - want)
				_reuse = keep
		_build_edit = world.edit_count
	if _build_row >= 0:
		_build_some()


const MAX_HOLES := 48   # as in water.gdshader


## Tell the water where the ice is broken round the camera (ThinIce): each
## hole's column middle and how much of its ice is back.
func _show_holes(hours: float, cam: Vector3) -> void:
	if world == null or (world.ice_holes.is_empty() and _holes_shown == 0):
		return
	var at := PackedVector3Array()
	for k in world.ice_holes:
		var b: Vector2i = k
		if at.size() < MAX_HOLES and Vector2(b.x + 0.5 - cam.x, b.y + 0.5 - cam.z).length() < 64.0:
			at.append(Vector3(b.x + 0.5, b.y + 0.5, ThinIce.refrozen(world.ice_holes, b, hours)))
	_holes_shown = at.size()
	at.resize(MAX_HOLES)
	water_mat.set_shader_parameter("ice_holes", at)
	water_mat.set_shader_parameter("ice_hole_n", _holes_shown)


func _build_some() -> void:
	var t0 := Time.get_ticks_usec()
	var budget := FrameBudget.take(BUDGET_US)   # from the frame's shared background budget
	_build_rows(t0, budget)
	FrameBudget.spend(t0)


func _build_rows(t0: int, budget: int) -> void:
	while _build_row < WIN:
		var z := _build_origin.y + _build_row
		while _build_col < WIN:
			if (_build_col & 15) == 0 and Time.get_ticks_usec() - t0 >= budget:
				return
			var x := _build_origin.x + _build_col
			if not _reuse.has_point(Vector2i(x, z)):
				var cv := cover_at(world, x, z)
				_next.set_pixel(_build_col, _build_row, Color(cv.x, cv.y, cv.z))
			_build_col += 1
		_build_col = 0
		_build_row += 1
	_build_row = -1
	_img = _next
	_tex.update(_img)
	_set_origin(_build_origin)
	_shown_edit = _build_edit


## Height (m) of the highest thing that covers column (x, z): the top of a
## full block or water, a half block's middle, the base of a shape that covers
## (a roof's slope lies inside its block). Very high when unknown.
static func cover_height(w: VoxelWorld, x: int, z: int) -> float:
	return cover_at(w, x, z).x


## cover_height (x), the share of the tide that cover takes (y): 1 for the
## sea's water, less up the last reach of a river at the sea's level
## (Sea.tide_share), 0 for anything else; the block shader lowers the cover
## by the tide times the share, so the flats the tide leaves are open to the
## sky. And what the cover is (z): 0 a flat top, 1 water, 2 a sloped cover
## (a roof's slope), which take no raised snow layer.
static func cover_at(w: VoxelWorld, x: int, z: int) -> Vector3:
	var g := w.gen_height(x, z)
	if g < 0:
		return Vector3(1e6, 0.0, 0.0)
	if HotSprings.warm_at(w, x + 0.5, z + 0.5):
		return Vector3(1e6, 0.0, 2.0)   # the warm ground by a hot spring keeps no snow (HotSprings)
	var y := mini(g + UP, w.size_blocks.y - 1)
	while y >= 0:
		var m := w.get_block(x, y, z)
		if m == VoxelDefs.SUBDIV:
			if w.is_half_block(x, y, z):
				return Vector3(float(y) + 0.5, 0.0, 0.0)
			for my in range(y * 2 + 1, y * 2 - 1, -1):
				for k in 4:
					if w.is_solid_micro(x * 2 + (k & 1), my, z * 2 + (k >> 1)):
						return Vector3(float(my + 1) * 0.5, 0.0, 0.0)
		elif m == VoxelDefs.WATER:
			return Vector3(float(y + 1), tide_share_at(w, x, y, z), 1.0)
		elif m != VoxelDefs.AIR and (VoxelDefs.covers(m) or Roofs.ridge_closed(w, Vector3i(x, y, z), m)):
			if w.is_shape_state(m):
				return Vector3(float(y), 0.0, 2.0)
			return Vector3(float(y + 1), 0.0, 0.0)
		y -= 1
	return Vector3.ZERO


## The share of the tide the water whose top block is (x, y, z) takes, as
## Sea.surface_shift reads it: all of it out at sea, fading up a river's
## last reach at the sea's level, none in other water.
static func tide_share_at(w: VoxelWorld, x: int, y: int, z: int) -> float:
	if y != Basins.SEA_LEVEL:
		return 0.0
	var d := Basins.sea_dist_at(x + 0.5, z + 0.5, w.world_seed)
	if d < 0.0:
		return 1.0
	if d >= Sea.TIDE_REACH:
		return 0.0
	return Sea.tide_share(d)
