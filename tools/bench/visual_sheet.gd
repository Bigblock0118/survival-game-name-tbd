extends "res://tests/capture/capture_shots.gd"
## The visual sheet (Block, 2026-12-28): fixed pictures of the real game,
## for looking at a UI, art or shader change before it merges. It boots
## main.tscn, takes the pictures and joins them into one sheet.png, with each
## picture also saved on its own at full size. CI runs it on such pull
## requests (.github/workflows/visual-sheet.yml); by hand:
##
##   godot --path . --rendering-driver vulkan --resolution 1600x900 -s res://tools/bench/visual_sheet.gd -- --out=/tmp/sheet
##
## (under xvfb-run on a machine with no screen; about 10 minutes there).
## Block asked for six; the hint box and the craft list are two screens in the
## game, so they are two pictures and there are seven.
## Options after `--`: --out=DIR (needed), --shots=a,b (only these, by the
## names in SHOTS), --preset=N (0 Low, 1 Medium, 2 High; Medium when left out).
## It never saves the world or the settings.

const SHOTS: Array[String] = ["forest", "campfire", "inventory", "craft_list", "tech_tree", "hint", "people"]
const CELL := Vector2i(960, 540)
const COLUMNS := 4
## Frames drawn before a picture, for TAA, grass and views to settle.
const SETTLE := 8

var out_dir := ""
var failed: Array[String] = []
var caption: Label
var taken := {}


func _run() -> void:
	out_dir = _arg("out", "")
	if out_dir == "":
		print("SHEET: say where with -- --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var want := _arg("shots", "")
	var names: Array = Array(SHOTS) if want == "" else Array(want.split(","))
	for n: String in names:
		if not SHOTS.has(n):
			print("SHEET: no shot named ", n, " (", ", ".join(SHOTS), ")")
			quit(1)
			return
	_make_cover()
	_make_caption()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var guard := 0
	while not main._ready_done and guard < 6000:
		await process_frame
		guard += 1
	var cc: CharacterCreator = main.hud.get_node_or_null(CharacterCreator.NODE)
	if cc != null:
		cc.persist = false
		cc.choose()
	guard = 0
	while (LoadProgress.active() or (is_instance_valid(main.loading) and not main.loading.is_queued_for_deletion())) and guard < 6000:
		await process_frame
		guard += 1
	cover.visible = false
	# Drawing is off between pictures: on a machine with no graphics card a
	# frame takes seconds.
	RenderingServer.render_loop_enabled = false
	_setup(int(_arg("preset", "1")))
	var spawn: Vector3 = main.player.position
	spots["spawn"] = {"p": Vector3(spawn.x, _ground(spawn.x, spawn.z), spawn.z), "fwd": Vector3(0, 0, -1)}
	for n: String in names:
		print("SHEET: %s ..." % n)
		await call("_shot_" + n)
	_join(names)
	if failed.is_empty():
		print("SHEET DONE: %d picture(s) in %s" % [taken.size(), out_dir])
		quit()
	else:
		print("SHEET FAILED: ", "; ".join(failed))
		quit(1)


# ------------------------------------------------------------- the pictures


func _shot_forest() -> void:
	var spot := await _place_of(["camp", "spawn"])
	var o: Vector3 = spot["p"]
	var fwd: Vector3 = spot["fwd"]
	_weather(1, 10.0, "clear")
	await _look(o - fwd * 3.0 + Vector3(0, 1.7, 0), o + fwd * 14.0 + Vector3(0, 2.5, 0))
	await _take("forest", "Daylight: forest and grass")


func _shot_campfire() -> void:
	var spot := await _place_of(["pond", "river", "camp", "spawn"])
	var o: Vector3 = spot["p"]
	var fwd: Vector3 = spot["fwd"]
	_weather(1, Calendar.sunset_h(_season_day(1, 0.3) + 12.0, Climate.latitude_at(main.world, o)) - 0.8, "clear")
	_stage([{"kind": "fire", "at": [1.2, 0.7]},
		{"kind": "item", "item": "firewood", "count": 4, "at": [0.6, 1.7]},
		{"kind": "item", "item": "hammerstone", "count": 1, "at": [0.9, -0.8]}], o, fwd, false)
	await _look(o - fwd * 2.5 + Vector3(0, 2.3, 0), o + fwd * 4.0 + Vector3(0, 0.0, 0))
	await _take("campfire", "Sunset: campfire and water")
	_unstage()


func _shot_inventory() -> void:
	await _home()
	_weather(1, 11.0, "clear")
	if not Inventory.stacks(_inv()).any(func(s: Dictionary) -> bool: return str(s.get("item", "")) == "basket"):
		main.authority.give_test_kit(main.local_pid, main.player.position)
	main.hud.visible = true
	main.player.input_enabled = true
	root.push_input(_key(KEY_TAB))
	await _frames(3)
	if not main.inv_panel.visible:
		failed.append("Tab did not open the inventory")
	await _take("inventory", "Inventory with the test kit")
	main._unhandled_input(_key(KEY_ESCAPE))
	await _frames(2)
	main.player.input_enabled = false


func _shot_tech_tree() -> void:
	await _home()
	main.hud.visible = true
	# The whole tree, so the page has the same boxes on every run (not saved).
	TechPrefs.set_mode(TechGraph.MODE_ALL, false)
	main._open_guide(GuidePanel.TECH)
	await _frames(4)
	# The panel was made before the mode was set: show its button pressed too.
	for b: Button in main.guide_panel.find_children("*", "Button", true, false):
		if b.text == "The whole tree":
			b.set_pressed_no_signal(true)
		elif b.text == "What I have found":
			b.set_pressed_no_signal(false)
	await _take("tech_tree", "Tech tree")
	main._close_guide()
	await _frames(2)


## A stick laid down as a workpiece, the player looking at it: the HUD with
## the hint box under the crosshair.
func _shot_hint() -> void:
	await _lay_stick()
	await _take("hint", "HUD with the hint box")
	_clear_stick()


## The same stick with the short craft list open.
func _shot_craft_list() -> void:
	var id := await _lay_stick()
	main.craft_picker.open_on(id)
	await _frames(4)
	if not main.craft_picker.visible:
		failed.append("the craft list did not open")
	await _take("craft_list", "Craft list")
	main.craft_picker.close()
	_clear_stick()


func _lay_stick() -> int:
	await _home()
	_weather(1, 11.0, "clear")
	var o: Vector3 = spots["home"]["p"]
	var fwd: Vector3 = spots["home"]["fwd"]
	var wp_at := o + fwd * 1.3
	wp_at.y = _ground(wp_at.x, wp_at.z)
	var id: int = main.entities.add(Crafting.make_workpiece(
		Gathering.stack_of("stick", "oak", "deadwood", 1), wp_at, "dirt"))
	extra.append(id)
	main.player.input_enabled = true
	main.player.flying = false
	await _look(o + Vector3(0, 1.6, 0), wp_at + Vector3(0, 0.05, 0))
	main.hud.visible = true
	await _frames(4)
	return id


func _clear_stick() -> void:
	main.player.input_enabled = false
	main.player.flying = true
	_unstage()


func _shot_people() -> void:
	var spot := await _place_of(["home"])
	var o: Vector3 = spot["p"]
	var fwd: Vector3 = spot["fwd"]
	var side := CapturePath.side_of(fwd)
	_weather(1, 10.0, "clear")
	var made: Array[Node3D] = []
	# A man in leather and a woman in fibre, so a clothing change shows.
	var worn: Array[Dictionary] = [
		{"shirt": "leather_tunic", "pants": "leather_leggings", "shoes": "moccasins"},
		{"shirt": "rough_fibre_tunic", "pants": "rough_fibre_leggings", "shoes": "rough_fibre_wraps"}]
	for i in 2:
		var model := PlayerModel.build(worn[i], Callable(), "male" if i == 0 else "female", {})
		main.add_child(model)
		var at := o + fwd * 2.4 + side * (-0.55 if i == 0 else 0.55)
		at.y = _ground(at.x, at.z)
		WorldOrigin.place(model, at)
		# The model's front is +Z: turn it towards the camera.
		model.rotation.y = atan2(-fwd.x, -fwd.z)
		made.append(model)
	await _look(o + Vector3(0, 1.4, 0), o + fwd * 2.4 + Vector3(0, 1.0, 0), 55.0)
	await _take("people", "Character close-up")
	for model in made:
		model.queue_free()


# ---------------------------------------------------------------- the parts


## The first of these places that the world has near the start.
func _place_of(kinds: Array) -> Dictionary:
	for k: String in kinds:
		var s := await _spot(k)
		if not s.is_empty():
			return s
	return spots["spawn"]


## Open level ground near the start, for the pictures with panels and people.
func _home() -> void:
	if not spots.has("home"):
		var spot := await _place_of(["camp", "spawn"])
		spots["home"] = spot
	var o: Vector3 = spots["home"]["p"]
	var fwd: Vector3 = spots["home"]["fwd"]
	await _look(o + Vector3(0, 1.6, 0), o + fwd * 4.0 + Vector3(0, 0.6, 0))


func _inv() -> Dictionary:
	return main.authority.inventory(main.local_pid)


## A season (0 spring to 3 winter), an hour of the day and the weather.
func _weather(season: int, hour: float, kind: String) -> void:
	var h := _season_day(season, 0.3) + hour
	Climate.set_weather_override(kind)
	main.clock.hours = h
	main.authority.survived_until = h


## Put the eye at `eye` looking at `at`, the land round it built.
func _look(eye: Vector3, at: Vector3, fov := 70.0) -> void:
	_build_near(eye)
	_place(eye, at, fov)
	main.renderer.build_all_now()
	main.views.build_near_now()
	await _frames(20)
	_place(eye, at, fov)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _unstage() -> void:
	for id in extra:
		if not main.entities.get_entity(id).is_empty():
			main.entities.remove(id)
	extra.clear()


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _make_caption() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 127
	root.add_child.call_deferred(layer)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 28)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	caption.add_theme_constant_override("outline_size", 8)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.visible = false
	layer.add_child(caption)


func _take(name: String, text: String) -> void:
	caption.text = text
	caption.visible = true
	RenderingServer.render_loop_enabled = true
	for i in SETTLE:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	caption.visible = false
	if img == null or img.is_empty():
		failed.append("no picture for " + name)
		return
	img.save_png(out_dir.path_join(name + ".png"))
	taken[name] = img
	print("SHEET: %s saved" % name)


func _join(names: Array) -> void:
	var sheet := Image.create_empty(CELL.x * COLUMNS, CELL.y * ceili(names.size() / float(COLUMNS)), false, Image.FORMAT_RGB8)
	for i in names.size():
		if not taken.has(names[i]):
			continue
		var img: Image = (taken[names[i]] as Image).duplicate()
		img.convert(Image.FORMAT_RGB8)
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % COLUMNS, i / COLUMNS) * CELL)
	sheet.save_png(out_dir.path_join("sheet.png"))
