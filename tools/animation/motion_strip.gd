extends SceneTree
## A contact sheet of one player motion (asked for by Block, 2026-12-28): six
## moments, t = 0, 0.2, the blow, 0.6, 0.8 and 1, in first person and in third
## person from two sides, to check the tool's line, the forearms and the pose
## without playing the game. It plays the motion through the game's own code
## (ActionFeedback and ActionMotions.pose), so hand-made and baked motions
## show as they do in play.
##
##   godot --path . --rendering-driver vulkan -s res://tools/animation/motion_strip.gd -- --motion=chop --out=/tmp/chop.png
##
## Options: --motion=NAME (--list prints them), --item=ID (what is in the hand;
## by default an item that uses the motion), --view=fp|tp|all, --out=FILE.
## With no display, run it under `xvfb-run -a`.

const LOOKDEV := preload("res://tools/lookdev/lookdev.gd")
const FRAME := Vector2i(640, 360)
const SETTLE_FRAMES := 5
const NOON_HOURS := 24.0 * 40.0 + 12.0   # noon on a summer day, for a plain even light

var _out := "motion_strip.png"
var _motion := ""
var _item := ""
var _label: Label


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	GameData.ensure_loaded()
	var args := {}
	for a in OS.get_cmdline_user_args():
		var s := str(a).trim_prefix("--")
		var i := s.find("=")
		args[s if i < 0 else s.substr(0, i)] = "" if i < 0 else s.substr(i + 1)
	if args.has("list"):
		print("\n".join(PackedStringArray(ActionMotions.names())))
		quit()
		return
	_motion = str(args.get("motion", ""))
	if not ActionMotions.has_motion(_motion):
		printerr("motion_strip: --motion= one of %s" % ", ".join(PackedStringArray(ActionMotions.names())))
		quit(1)
		return
	_item = str(args.get("item", item_for(_motion)))
	_out = str(args.get("out", _motion + ".png"))
	var view := str(args.get("view", "all"))
	var rows: Array[String] = []
	if view in ["fp", "all"]:
		rows.append("fp")
	if view in ["tp", "all"]:
		rows.append("front")
		rows.append("side")
	var times := [0.0, 0.2, ActionMotions.impact(_motion), 0.6, 0.8, 1.0]
	RenderingServer.render_loop_enabled = false
	root.size = FRAME
	var sheet := Image.create(FRAME.x * times.size(), FRAME.y * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		var stage := _stage()
		var hands: ActionFeedback = null
		var model: Node3D = null
		if rows[r] == "fp":
			hands = _first_person(stage)
		else:
			model = _third_person(stage, rows[r] == "side")
		for c in times.size():
			var t: float = times[c]
			if hands != null:
				_pose_hands(hands, t)
			else:
				ActionMotions.pose(model, _motion, t)
			_label.text = "%s  %s  %s  t = %.2f%s" % [_motion, _item, rows[r], t, "  (the blow)" if c == 2 else ""]
			var img := await _grab()
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, FRAME), Vector2i(c * FRAME.x, r * FRAME.y))
		stage.free()
	sheet.save_png(_out)
	print("motion_strip: saved ", _out)
	quit()


## An item whose swing uses `motion`: by name, then by its tool form.
static func item_for(motion: String) -> String:
	var d: Dictionary = GameData.motions()
	var by_item: Dictionary = d.get("by_item", {})
	for id: String in by_item:
		if str(by_item[id]) == motion and HeldModels.has_model(str(id)):
			return str(id)
	var by_form: Dictionary = d.get("by_form", {})
	for id: String in GameData.items():
		if str(by_form.get(ToolDefs.form_of(str(id)), "")) == motion and HeldModels.has_model(str(id)):
			return str(id)
	return "hands"


func _stage() -> Node3D:
	var stage := Node3D.new()
	root.add_child(stage)
	var lighting := WorldLighting.new()
	stage.add_child(lighting)
	lighting.apply_graphics(200.0, true, 30.0, false, 50.0, false)
	lighting.fog_wanted = false
	lighting.update(NOON_HOURS, Vector3.ZERO, 0.0)
	var ground := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(20, 0.2, 20)
	ground.mesh = box
	ground.position.y = -0.1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.42, 0.24)
	m.roughness = 1.0
	ground.material_override = m
	stage.add_child(ground)
	var layer := CanvasLayer.new()
	stage.add_child(layer)
	_label = Label.new()
	_label.position = Vector2(6, 2)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_label)
	return stage


func _first_person(stage: Node3D) -> ActionFeedback:
	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.05
	camera.position.y = 1.6
	stage.add_child(camera)
	camera.make_current()
	var hands := ActionFeedback.new()
	stage.add_child(hands)
	hands.setup(camera)
	hands.set_tool("" if _item == "hands" else _item)
	return hands


## Play from rest up to t. The hands are moved by the motion's own clock.
func _pose_hands(hands: ActionFeedback, t: float) -> void:
	if hands.current_motion() != "":
		hands._process(60.0)   # ends the motion the way play does
	var seconds := ActionMotions.duration(_motion, 1.0)
	hands.play_motion(_motion, seconds)
	hands._process(t * seconds)


func _third_person(stage: Node3D, side: bool) -> Node3D:
	var model := PlayerModel.build({}, Callable(), "male", {})
	stage.add_child(model)
	LOOKDEV.put_in_hand(model, _item)
	var camera := Camera3D.new()
	camera.fov = 40.0
	stage.add_child(camera)
	var from := Vector3(3.6, 1.3, 0.0) if side else Vector3(1.6, 1.6, 3.2)
	camera.look_at_from_position(from, Vector3(0.0, 1.05, 0.0))
	camera.make_current()
	return model


## Draw a few frames and hand back what the camera sees. Drawing is off in
## between, which makes a software renderer many times quicker.
func _grab() -> Image:
	RenderingServer.render_loop_enabled = true
	for i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	if img.get_size() != FRAME:
		img.resize(FRAME.x, FRAME.y)
	img.convert(Image.FORMAT_RGB8)
	return img
