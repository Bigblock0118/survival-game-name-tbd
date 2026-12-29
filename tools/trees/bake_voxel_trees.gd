extends SceneTree
## Step 4 of the voxel trees (docs/design/voxel-trees.md): bakes each shape's
## far view from its lighter model, as bake_impostors.gd did for the older
## trees: FRAMES directions round the trunk into an albedo atlas, a normal
## atlas (its alpha how far out in the crown) and, for a species that drops its
## leaves, a bare atlas, under assets/models/trees/voxel/far/. Writes each
## one's numbers into data/textures/voxel_trees.json.
##
## Run (a display and Vulkan; the container uses xvfb and lavapipe):
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tools/trees/bake_voxel_trees.gd -- [key ...]
## (keys such as beech~0; all of them without any), then
## `godot --headless --path . --import`.
## With `cards` as the first word it bakes the card trees instead
## (save_card_trees.gd; keys such as beech~c0, into trees/card/far/).

const FRAMES := 16
const COLS := 4
const FRAME_MAX := 512    # longest side of one frame in pixels
const OUT := "trees/voxel/far/"
const Saver := preload("res://tools/trees/save_voxel_trees.gd")
const Pack := preload("res://tools/trees/bake_impostors.gd")
const Cards := preload("res://tools/trees/save_card_trees.gd")

var _vp: SubViewport
var _cam: Camera3D
var _mi := MeshInstance3D.new()
var _out := OUT


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := Array(OS.get_cmdline_user_args())
	var cards: bool = not only.is_empty() and only[0] == "cards"
	if cards:
		only.pop_front()
		_out = "trees/card/far/"
	var list: String = Cards.LIST if cards else Saver.LIST
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/" + _out))
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.1
	_cam.far = 200.0
	_vp.add_child(_cam)
	_vp.add_child(_mi)
	root.add_child(_vp)
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(list))["models"]
	var baked := {}
	for key: String in models:
		var name := key.trim_prefix("tree.")
		if only.is_empty() or only.has(name):
			baked[key] = await _bake(key, name.replace("~", "_"), "res://assets/models/" + String((models[key]["far"] as Array)[0]))
	# Read again: several bakes may run side by side.
	models = JSON.parse_string(FileAccess.get_file_as_string(list))["models"]
	for key: String in baked:
		models[key]["impostor"] = baked[key]
	if cards:
		Cards.write_list(models)
	else:
		Saver.write_list(models)
	quit()


func _bake(key: String, name: String, path: String) -> Dictionary:
	var mesh := VoxelTrees.mesh(path)
	var box := mesh.get_aabb()
	var y0 := box.position.y - box.size.y * 0.01
	var y1 := box.end.y + box.size.y * 0.01
	var half_w := 0.0
	for s in mesh.get_surface_count():
		for p: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			half_w = maxf(half_w, Vector2(p.x, p.z).length())
	half_w *= 1.02
	var aspect := 2.0 * half_w / (y1 - y0)
	var fw := FRAME_MAX
	var fh := FRAME_MAX
	if aspect < 1.0:
		fw = int(round(FRAME_MAX * aspect / 4.0)) * 4
	else:
		fh = int(round(FRAME_MAX / aspect / 4.0)) * 4
	half_w = (y1 - y0) * float(fw) / float(fh) * 0.5   # whole pixels
	_vp.size = Vector2i(fw, fh)
	_cam.size = y1 - y0
	_mi.mesh = mesh
	var low := y0 + (y1 - y0) * 0.35
	var species := key.trim_prefix("tree.").get_slice("~", 0)
	var drops := not SeasonLook.leaf_params(species).is_empty()
	var albedo := await _atlas(fw, fh, y0, y1, {"bake": 1})
	var normal := await _atlas(fw, fh, y0, y1, {"bake": 2,
		"crown_c": Vector3(box.get_center().x, (low + y1) * 0.5, box.get_center().z), "crown_r": Vector3(box.size.x, y1 - low, box.size.z) * 0.5})
	var depth := await _atlas(fw, fh, y0, y1, {"bake": 3})
	for y in normal.get_height():
		for x in normal.get_width():
			var c := normal.get_pixel(x, y)
			c.a = depth.get_pixel(x, y).r
			normal.set_pixel(x, y, c if albedo.get_pixel(x, y).a > 0.5 else Color(0, 0, 0, 0))
	var look := {"albedo": _out + name + "_albedo.png", "normal": _out + name + "_normal.png", "frames": FRAMES, "cols": COLS,
		"half_w": snappedf(half_w, 0.001), "y0": snappedf(y0, 0.001), "y1": snappedf(y1, 0.001)}
	if _out != OUT:
		albedo = _rounded(albedo)
		normal = _rounded(normal)
	albedo.save_png("res://assets/models/" + String(look["albedo"]))
	normal.save_png("res://assets/models/" + String(look["normal"]))
	if drops:
		var bare := await _atlas(fw, fh, y0, y1, {"bake": 1, "leaf_seen": 0.0})
		Pack.fill_clear(bare, fw, fh)
		look["bare"] = _out + name + "_bare.png"
		if _out != OUT:
			bare = _rounded(bare)
		bare.save_png("res://assets/models/" + String(look["bare"]))
	print("baked ", name, " ", fw, "x", fh)
	return look


## Painted leaves make far pictures that pack badly; with colours rounded to
## 5 bits a channel they are a third smaller, and the video compression hides
## it. Alpha stays as it is.
static func _rounded(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	for i in range(0, data.size(), 4):
		data[i] = (data[i] & 0xF8) | 4
		data[i + 1] = (data[i + 1] & 0xF8) | 4
		data[i + 2] = (data[i + 2] & 0xF8) | 4
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)


## One atlas of the model with these shader settings.
func _atlas(fw: int, fh: int, y0: float, y1: float, set_to: Dictionary) -> Image:
	for s in _mi.mesh.get_surface_count():
		var m := _mi.mesh.surface_get_material(s) as ShaderMaterial
		for k in set_to:
			m.set_shader_parameter(k, set_to[k])
	var out := Image.create(fw * COLS, fh * ceili(float(FRAMES) / COLS), false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var th := TAU * float(f) / FRAMES
		_cam.transform = Transform3D(Basis(Vector3.UP, th), Vector3(sin(th) * 80.0, (y0 + y1) * 0.5, cos(th) * 80.0))
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		out.blit_rect(img, Rect2i(0, 0, fw, fh), Vector2i((f % COLS) * fw, (f / COLS) * fh))
	return out
