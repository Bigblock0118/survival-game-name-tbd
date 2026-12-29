extends Node3D
## The look-check scene (asked for by Block, 2026-12-28): a small set stage for
## judging block textures, shading, light and the player model in seconds,
## without making a world. It is a developer tool: nothing in the game loads it,
## and `tools/*` is left out of exports.
##
##   godot --path . res://tools/lookdev/lookdev.tscn
##   godot --path . res://tools/lookdev/lookdev.tscn -- --block=limestone --light=dusk --view=mid --shot=/tmp/a.png
##
## The stage is built from the game's own parts, so what a branch changes in
## them shows here: ChunkMesher and the block shader, WorldLighting,
## WeatherView, EntityViews (the fire and the workpiece) and PlayerModel.
##
## Keys: 1-6 dawn, noon, dusk, campfire, rain, snow; Z, X, C stand 1 m, 10 m
## and 40 m off the test wall; [ and ] change the wall's block; T turns the
## camera round the stage; drag to orbit, wheel to move in and out.
##
## Options: --block=NAME, --light=NAME, --view=near|mid|far, --shot=FILE (save
## one picture and quit), --sheet=DIR with --blocks=a,b (the tile sheet's
## shots; tools/pictures/tile_sheet.py runs this).

const GROUND_Y := 64          # the block layer the stage stands on
const FLOOR_Y := 65.0         # the top of it
## Where the stage stands: inside the map (blocks west or north of 0 are
## outside it). Positions below are metres from here.
const BASE := Vector3i(512, 0, 512)
const LIGHTS := ["dawn", "noon", "dusk", "campfire", "rain", "snow"]
## Hour of the day, season, weather preset (data/climate.json) and cloud.
const LOOKS := {
	"dawn": {"hour": 6.6, "season": "summer", "weather": "clear", "cloud": 0.0},
	"noon": {"hour": 12.0, "season": "summer", "weather": "clear", "cloud": 0.0},
	"dusk": {"hour": 17.6, "season": "summer", "weather": "clear", "cloud": 0.0},
	"campfire": {"hour": 23.0, "season": "summer", "weather": "clear", "cloud": 0.0},
	"rain": {"hour": 13.0, "season": "summer", "weather": "rain", "cloud": 0.95},
	"snow": {"hour": 12.0, "season": "winter", "weather": "snow", "cloud": 0.95},
}
const VIEWS := {"near": 1.0, "mid": 10.0, "far": 40.0}
const SETTLE_FRAMES := 8

var world: VoxelWorld
var renderer: ChunkRenderer
var lighting: WorldLighting
var weather: WeatherView
var entities: EntityManager
var views: EntityViews
var camera: Camera3D
var block := "limestone"
var light := "noon"
var view := "mid"
var _hours := 12.0
var _cloud := 0.0
var _target := Vector3.ZERO
var _yaw := 0.0
var _pitch := -0.12
var _dist := 10.0
var _turn := false
var _fire_id := -1
var _chunks := {}             # Vector3i -> true, chunks with blocks set
var _picker: OptionButton
var _blocks: PackedStringArray


func _ready() -> void:
	GameData.ensure_loaded()
	var args := _args()
	block = str(args.get("block", block))
	light = str(args.get("light", light))
	view = str(args.get("view", view))
	_blocks = textured_blocks()
	if not _blocks.has(block) or not LOOKS.has(light) or not VIEWS.has(view):
		push_error("lookdev: no block, light or view called that (blocks: %s)" % ", ".join(_blocks))
		get_tree().quit(1)
		return
	_setup_sky()
	if args.has("sheet"):
		_sheet(str(args["sheet"]), str(args.get("blocks", block)).split(",", false))
		return
	_build_stage()
	_build_figures()
	_set_light(light)
	_set_view(view)
	if args.has("shot"):
		_shot_and_quit(str(args["shot"]))
		return
	_build_ui()


static func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var s := str(a).trim_prefix("--")
		var i := s.find("=")
		if i < 0:
			out[s] = ""
		else:
			out[s.substr(0, i)] = s.substr(i + 1)
	return out


## Every block type with a texture of its own, in blocks.json's order.
static func textured_blocks() -> PackedStringArray:
	var out := PackedStringArray()
	var tex := BlockTextures.mesh_table()
	var names: PackedStringArray = BlockRegistry.tables()["type_names"]
	for n in names:
		var s := BlockRegistry.state_of(n)
		if s > 0 and tex[s * BlockTextures.STRIDE + 3] > 0:   # the side face has a picture
			out.append(n)
	return out


func _setup_sky() -> void:
	lighting = WorldLighting.new()
	add_child(lighting)
	lighting.apply_graphics(float(GameSettings.get_value("graphics", "view_m")), true,
		float(GameSettings.get_value("graphics", "shadow_m")), bool(GameSettings.get_value("graphics", "bloom")),
		float(GameSettings.get_value("graphics", "night_brightness")), false)
	lighting.env.ssao_enabled = bool(GameSettings.get_value("graphics", "ssao"))
	weather = WeatherView.new()
	add_child(weather)
	camera = Camera3D.new()
	camera.fov = float(GameSettings.get_value("graphics", "fov"))
	camera.near = 0.05
	camera.far = 600.0
	add_child(camera)
	camera.make_current()


# --- the blocks ----------------------------------------------------------------

## An empty world with no generator: only the chunks the stage is set in, and
## air chunks round them so meshing never asks for land to be made.
func _new_world() -> void:
	if world != null:
		renderer.queue_free()
		world.free()
	world = VoxelWorld.new()
	_chunks.clear()
	var mid := BASE / VoxelDefs.CHUNK
	for cx in range(mid.x - 5, mid.x + 6):
		for cy in range(2, 8):
			for cz in range(mid.z - 5, mid.z + 6):
				world.chunks[Vector3i(cx, cy, cz)] = ChunkData.new(Vector3i(cx, cy, cz))
	renderer = ChunkRenderer.new(world)
	add_child(renderer)
	renderer.set_process(false)


func _put(x: int, y: int, z: int, name_of: String, values := {}) -> void:
	var s := BlockRegistry.state_of(name_of, values)
	if s < 0:
		push_warning("lookdev: no block %s" % name_of)
		return
	var at := BASE + Vector3i(x, y, z)
	world.set_block(at.x, at.y, at.z, s)
	_chunks[Vector3i(at.x >> 4, at.y >> 4, at.z >> 4)] = true


static func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(BASE) + Vector3(x, y, z)


func _mesh() -> void:
	for cc: Vector3i in _chunks:
		renderer._apply(ChunkMesher.build(world.snapshot_for_mesh(cc)))


## The 4x4 test wall, its face on z = 1.
func _wall(name_of: String) -> void:
	for x in range(-2, 2):
		for y in 4:
			_put(x, GROUND_Y + 1 + y, 0, name_of)


## A stepped bank of the block, 16 wide and 16 deep, rising away from the eye.
func _hillside(name_of: String, x0: int, z0: int) -> void:
	for x in 16:
		for i in 16:
			for y in range(0, i / 2 + 1):
				_put(x0 + x, GROUND_Y + 1 + y, z0 - i, name_of)


func _build_stage() -> void:
	_new_world()
	for x in range(-12, 13):
		for z in range(-6, 13):
			_put(x, GROUND_Y, z, "dirt" if absi(x) <= 1 and z > 1 else "grass")
	_wall(block)
	# A step, a half block and a corner for the shading where faces meet.
	for y in 3:
		_put(-6, GROUND_Y + 1 + y, 0, block)
		if y < 2:
			_put(-5, GROUND_Y + 1 + y, 0, block)
		if y < 1:
			_put(-6, GROUND_Y + 1 + y, 1, block)
	_put(-4, GROUND_Y + 1, 1, "dirt_half")
	# Plank block, plank floor and a thatch slope on a small frame.
	_put(4, GROUND_Y + 1, 0, "plank_block")
	_put(5, GROUND_Y + 1, 0, "plank_floor")
	for z in 2:
		_put(7, GROUND_Y + 1 + z, -z, "thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
		_put(8, GROUND_Y + 1 + z, -z, "thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
	_put(7, GROUND_Y + 1, -1, "dry_stone_granite")
	_put(8, GROUND_Y + 1, -1, "dry_stone_granite")
	_mesh()


# --- the fire, the workpiece and the player -----------------------------------

func _build_figures() -> void:
	entities = EntityManager.new()
	add_child(entities)
	views = EntityViews.new(entities)
	views.focus_node = camera
	add_child(views)
	views.set_light_shadows(true)
	_fire_id = entities.add(_fire(false), false)
	var wp := Crafting.make_workpiece({"item": "chert_nodule", "count": 1, "q": 60.0}, _at(1.6, FLOOR_Y, 3.0), "ground")
	entities.add(wp, false)
	var model := PlayerModel.build({}, Callable(), "male", {})
	model.position = _at(3.0, FLOOR_Y, 3.0)
	model.rotation_degrees.y = -30.0
	add_child(model)
	put_in_hand(model, "hafted_stone_axe")


## Put a held item in a PlayerModel's right hand, as other players see it
## (RemotePlayers makes the same holder under the elbow).
static func put_in_hand(model: Node3D, item_id: String) -> void:
	var elbow := model.get_node_or_null("hips/torso/shoulder_r/elbow_r")
	var held := HeldModels.build(item_id, PlayerModel.material) if item_id != "hands" else null
	if elbow == null or held == null:
		return
	var hand := Node3D.new()
	hand.name = "held"
	hand.position = RemotePlayers.HELD_POS
	hand.rotation_degrees = RemotePlayers.HELD_ROT
	elbow.add_child(hand)
	hand.add_child(held)


func _fire(lit: bool) -> Dictionary:
	var f := Fires.make_fire(_at(-3.5, FLOOR_Y, 4.5))
	f["lay"] = [{"item": "stick", "count": 4, "q": 50.0}, {"item": "firewood", "count": 3, "q": 50.0}]
	if lit:
		f["stage"] = "fuel"
		f["burn_h"] = 1.0
		f["heat_v"] = 700.0
	return f


func _light_fire(on: bool) -> void:
	if entities == null:
		return
	entities.remove(_fire_id)
	_fire_id = entities.add(_fire(on), false)


# --- light and camera ----------------------------------------------------------

## Game hours at `hour` of a day in the middle of `season`.
static func hours_of(season: String, hour: float) -> float:
	var first := -1
	var count := 0
	for d in int(Calendar.year_days()):
		if Calendar.season(d * 24.0 + 12.0) == season:
			first = d if first < 0 else first
			count += 1
	return float(maxi(0, first) + count / 2) * 24.0 + hour


func _set_light(to: String) -> void:
	light = to
	var look: Dictionary = LOOKS[to]
	_hours = hours_of(str(look["season"]), float(look["hour"]))
	_cloud = float(look["cloud"])
	Climate.set_weather_override(str(look["weather"]))
	SeasonLook.apply(_hours, 50.0)
	_light_fire(to == "campfire")
	lighting.overcast = _cloud
	lighting.declination = 23.4 * Calendar.light_phase(Climate.season_hours(_hours))
	for p: GPUParticles3D in [weather.rain, weather.snow]:
		p.preprocess = p.lifetime
		p.restart()


func _set_view(to: String) -> void:
	view = to
	_dist = float(VIEWS[to])
	_yaw = 0.0
	_target = _at(0.0, FLOOR_Y + 2.0, 1.0)
	_pitch = 0.0 if to == "near" else (-0.1 if to == "mid" else -0.25)
	_place_camera()


func _place_camera() -> void:
	var b := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	camera.position = _target + b * Vector3(0, 0, _dist)
	camera.basis = b


func _process(delta: float) -> void:
	if lighting == null or weather == null:
		return
	if _turn:
		_yaw += delta * 0.4
		_place_camera()
	weather.update(_hours, camera.position, delta, 200.0)
	# The ground is wet while it rains here, whatever the seed's weather was.
	RenderingServer.global_shader_parameter_set("rain_wet", 1.0 if light == "rain" else 0.0)
	lighting.update(_hours, camera.position, 0.0, "none", false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * 0.006
		_pitch = clampf(_pitch - m.relative.y * 0.006, -1.4, 0.6)
		_place_camera()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_dist = clampf(_dist * (0.9 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.6, 60.0)
			_place_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_6:
			_set_light(LIGHTS[k - KEY_1])
		elif k == KEY_Z:
			_set_view("near")
		elif k == KEY_X:
			_set_view("mid")
		elif k == KEY_C:
			_set_view("far")
		elif k == KEY_T:
			_turn = not _turn
		elif k == KEY_BRACKETLEFT or k == KEY_BRACKETRIGHT:
			var step := -1 if k == KEY_BRACKETLEFT else 1
			_set_block(_blocks[posmod(_blocks.find(block) + step, _blocks.size())])


func _set_block(to: String) -> void:
	block = to
	_build_stage()
	if _picker != null:
		_picker.select(_blocks.find(to))


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var row := HFlowContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	layer.add_child(row)
	for i in LIGHTS.size():
		_button(row, "%d %s" % [i + 1, str(LIGHTS[i]).capitalize()], _set_light.bind(LIGHTS[i]))
	for n: Array in [["Z 1 m", "near"], ["X 10 m", "mid"], ["C 40 m", "far"]]:
		_button(row, n[0], _set_view.bind(n[1]))
	_button(row, "T Turn", func() -> void: _turn = not _turn)
	_picker = OptionButton.new()
	_picker.focus_mode = Control.FOCUS_NONE
	for n in _blocks:
		_picker.add_item(n)
	_picker.select(_blocks.find(block))
	_picker.item_selected.connect(func(i: int) -> void: _set_block(_blocks[i]))
	row.add_child(_picker)


func _button(row: Container, text: String, act: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(act)
	row.add_child(b)


# --- pictures ------------------------------------------------------------------

## Draw a few frames and save what the camera sees. The drawing is switched off
## in between, which makes a software renderer many times quicker.
func _save(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
	print("lookdev: saved ", path)


func _shot_and_quit(path: String) -> void:
	RenderingServer.render_loop_enabled = false
	for i in 4:
		await get_tree().process_frame
	await _save(path)
	get_tree().quit()


## For each block: the 4x4 wall from 1 m and 10 m, and a 16x16 bank from 40 m.
func _sheet(dir: String, names: PackedStringArray) -> void:
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(dir)
	for n in names:
		if not _blocks.has(n):
			push_error("lookdev: no textured block called %s" % n)
			get_tree().quit(1)
			return
	for n in names:
		for shot: String in ["near", "mid", "far"]:
			_new_world()
			var at_z := 0
			for x in range(-20, 21):
				for z in range(-18, 13):
					_put(x, GROUND_Y, z, "grass")
			if shot == "far":
				_hillside(n, -8, 0)
				at_z = -6
			else:
				_wall(n)
			_mesh()
			_set_light(light)
			_set_view(shot)
			if shot == "far":
				_target = _at(0.0, FLOOR_Y + 3.0, at_z)
				_pitch = -0.2
				_place_camera()
			await _save(dir.path_join("%s_%s.png" % [n, shot]))
	get_tree().quit()
