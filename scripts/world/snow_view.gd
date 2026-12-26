class_name SnowView
extends Node
## Lying snow and ice on screen (Block, question 200; first draft). Client
## side only: reads Snow and Ice for the clock's time and sets the block and
## water shaders' uniforms; never changes the game.
##
## Snow shows on the tops of blocks open to the sky. The block shader can't
## see what is overhead, so this builds a small cover map around the camera
## (`WIN` metres, one texel a metre, R = the height of the highest thing
## that covers the column) a few columns a frame, and only while snow lies.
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

const WIN := 96
const STEP := 16                # the window moves in whole steps
const BUDGET_US := 1500         # time spent building per frame
const UP := 24                  # blocks above the generated surface scanned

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
var snow_any := 0.0                   # the most at any height


func _init(w: VoxelWorld, blocks: ShaderMaterial, water: ShaderMaterial) -> void:
	name = "SnowView"
	world = w
	block_mat = blocks
	water_mat = water
	_img = Image.create(WIN, WIN, false, Image.FORMAT_RGF)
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
	water_mat.set_shader_parameter("ice_walk_cm", float(c["walk_cm"]))
	water_mat.set_shader_parameter("ice_open_mps", float(c["open_mps"]))
	water_mat.set_shader_parameter("ice_shallow_m", float(c["shallow_m"]))
	water_mat.set_shader_parameter("deep_ice_levels", none)
	water_mat.set_shader_parameter("ice_deep_m", float(c["deep_m"]))


func _set_origin(o: Vector2i) -> void:
	_origin = o
	block_mat.set_shader_parameter("cover_origin", Vector2(o))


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
	water_mat.set_shader_parameter("snow_levels", sn)
	water_mat.set_shader_parameter("ice_levels", ic)
	water_mat.set_shader_parameter("deep_ice_levels", Snow.levels(hours, lat, "deep_ice"))
	water_mat.set_shader_parameter("sea_ice_cm", Ice.sea_cm(hours, lat))
	water_mat.set_shader_parameter("tide_m", world.tide_m if world != null else 0.0)
	block_mat.set_shader_parameter("tide_m", world.tide_m if world != null else 0.0)
	SeaWaves.to_shader(water_mat, world, cam, hours)
	if snow_any < 0.05:
		_build_row = -1
		return
	var want := Vector2i(floori((cam.x - WIN * 0.5) / STEP) * STEP, floori((cam.z - WIN * 0.5) / STEP) * STEP)
	if _build_row < 0 and (want != _origin or world.edit_count != _shown_edit):
		_build_origin = want
		_build_row = 0
		_build_col = 0
		_next = Image.create(WIN, WIN, false, Image.FORMAT_RGF)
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
				_next.set_pixel(_build_col, _build_row, Color(cv.x, cv.y, 0))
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


## cover_height and the share of the tide that cover takes (Vector2): 1 for
## the sea's water, less up the last reach of a river at the sea's level
## (Sea.tide_share), 0 for anything else. The shader lowers the cover by
## the tide times the share, so the flats the tide leaves are open to the sky.
static func cover_at(w: VoxelWorld, x: int, z: int) -> Vector2:
	var g := w.gen_height(x, z)
	if g < 0:
		return Vector2(1e6, 0.0)
	var y := mini(g + UP, w.size_blocks.y - 1)
	while y >= 0:
		var m := w.get_block(x, y, z)
		if m == VoxelDefs.SUBDIV:
			if w.is_half_block(x, y, z):
				return Vector2(float(y) + 0.5, 0.0)
			for my in range(y * 2 + 1, y * 2 - 1, -1):
				for k in 4:
					if w.is_solid_micro(x * 2 + (k & 1), my, z * 2 + (k >> 1)):
						return Vector2(float(my + 1) * 0.5, 0.0)
		elif m == VoxelDefs.WATER:
			return Vector2(float(y + 1), tide_share_at(w, x, y, z))
		elif m != VoxelDefs.AIR and (VoxelDefs.covers(m) or Roofs.ridge_closed(w, Vector3i(x, y, z), m)):
			return Vector2(float(y) if w.is_shape_state(m) else float(y + 1), 0.0)
		y -= 1
	return Vector2.ZERO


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
