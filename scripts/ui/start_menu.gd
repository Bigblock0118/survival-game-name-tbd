class_name StartMenu
extends Control
## The start screen and main menu (asked for by Block, 2026-12-19; first
## draft): Continue the last world played, start a New game in a world of its
## own, Load, rename or delete a world, Join a co-op game, Options, Quit.
## Worlds and their files are SaveSlots'; the game itself is main.tscn, which
## reads what to play from SaveSlots.launch() (and NetSession.launch() to join).
## Leather look from UiStyle, like the in-game menus.

const GAME_SCENE := "res://scenes/main.tscn"
const SCENE := "res://scenes/start_menu.tscn"

## Tests set false: buttons that would start the game only record what they
## would play (`started`) instead of changing the scene.
var change_scene := true
var started := {}          # the last launch asked for: {"world", "load", "seed"} or {"join": ...}
var options: OptionsPanel
var page := ""             # "main", "new", "load", "join" or "options"

var _title: Label
var _panel: PanelContainer
var _box: VBoxContainer
var _notice: Label
var _busy: Label
var _confirm_delete := ""  # the world whose Delete is waiting for a second press
var _renaming := ""        # the world whose name is being edited
var _older := ""           # the world whose older saves are listed
## "Host for co-op" on New game and Load game (Block, question 754): the
## world started is hosted (NetSession launch mode "host"), as with `--host`.
var host_on := false
var host_name := "Player"
var host_port := NetSession.DEFAULT_PORT

## Block's title picture (question 751), shown behind the menu when present.
const TITLE_ART := "res://assets/ui/title.png"


func _ready() -> void:
	UserDataMove.run()   # worlds and settings from before the game was named
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UiStyle.apply(get_tree().root)
	UiScale.apply(get_tree().root)
	TextSize.watch(get_tree())
	if change_scene:   # not in the smoke test, which keeps its own window
		get_tree().set_auto_accept_quit(true)   # main turns it off to save on close
		GameSettings.apply_audio()
		GameSettings.apply_window(get_window())
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()
	SaveSlots.adopt_legacy()
	var nl := NetSession.launch()
	host_on = nl["mode"] == "host"   # `-- --host` turns the switch on
	host_name = str(nl.get("name", "Player"))
	host_port = int(nl.get("port", NetSession.DEFAULT_PORT))
	if str(nl.get("notice", "")) != "":
		_notice.text = str(nl["notice"])
		NetSession.set_launch(nl.merged({"notice": ""}, true))
	show_page("main")
	# `-- --join=ADDRESS` on the command line goes straight into the game.
	if nl["mode"] == "join" and not Engine.has_meta("net_launch") and change_scene:
		_start({"join": nl})


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.045)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if ResourceLoader.exists(TITLE_ART):
		var pic := TextureRect.new()
		pic.name = "TitleArt"
		pic.texture = load(TITLE_ART)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
	var shade := _Vignette.new(has_node("TitleArt"))
	shade.name = "Shade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	add_child(col)
	_title = Label.new()
	_title.text = game_title()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", UiStyle.heading_font())
	_title.add_theme_font_size_override("font_size", 54)
	_title.add_theme_color_override("font_color", UiStyle.ACCENT)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_title.add_theme_constant_override("outline_size", 10)
	col.add_child(_title)
	var sub := Label.new()
	sub.text = "From the Stone Age onward. You start with nothing."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	col.add_child(sub)
	var center := CenterContainer.new()
	col.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.95)))
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.custom_minimum_size = Vector2(460, 0)
	_panel.add_child(_box)
	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size = Vector2(560, 0)
	_notice.add_theme_color_override("font_color", Color(0.93, 0.86, 0.68))
	var nc := CenterContainer.new()
	nc.add_child(_notice)
	col.add_child(nc)
	_busy = Label.new()
	_busy.set_anchors_preset(Control.PRESET_FULL_RECT)
	_busy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_busy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_busy.add_theme_font_size_override("font_size", 28)
	_busy.visible = false
	add_child(_busy)
	var ver := Label.new()
	ver.text = "Save version %d" % SaveSystem.VERSION
	ver.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)
	options = OptionsPanel.new()
	options.closed.connect(func(): show_page("main"))
	add_child(options)


## The game's name, from the project settings (also the window title).
static func game_title() -> String:
	return str(ProjectSettings.get_setting("application/config/name", "Stone and Embers"))


# --- pages --------------------------------------------------------------------

func show_page(p: String) -> void:
	page = p
	_confirm_delete = ""
	_renaming = ""
	_older = ""
	_panel.visible = p != "options"
	_title.visible = p != "options"
	if p == "options":
		options.open()
		return
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	match p:
		"main":
			_main_page()
		"new":
			_new_page()
		"load":
			_load_page()
		"join":
			_join_page()


func _main_page() -> void:
	var last := SaveSlots.latest()
	var cont := _button("Continue", func(): _play(last, ""))
	cont.disabled = last.is_empty()
	if not last.is_empty():
		cont.text = "Continue: %s" % last["name"]
		cont.tooltip_text = SaveSlots.describe(last)
	_button("New game", func(): show_page("new"))
	var ld := _button("Load game", func(): show_page("load"))
	ld.disabled = SaveSlots.list().is_empty()
	_button("Join a co-op game", func(): show_page("join"))
	_button("Options", func(): show_page("options"))
	_button("Quit", func(): get_tree().quit())


func _new_page() -> void:
	_heading("New game")
	var name_edit := _field("World name", SaveSlots.next_name())
	name_edit.name = "WorldName"
	name_edit.max_length = SaveSlots.NAME_MAX
	var note := _note("Early spring, day 1. You start with nothing, near a stream. Every new world is different, and keeps its own save and autosaves.")
	note.name = "Note"
	_host_rows()
	var row := _row()
	var go := _button("Start", func(): new_game(name_edit.text), row)
	go.name = "Start"
	name_edit.text_submitted.connect(func(_t): go.pressed.emit())
	_button("Back", func(): show_page("main"), row)
	_focus_later(name_edit)


func _load_page() -> void:
	_heading("Load game")
	var worlds := SaveSlots.list()
	if worlds.is_empty():
		_note("No saved worlds yet.")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, mini(420, 118 * maxi(worlds.size(), 1)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "Worlds"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for w in worlds:
		list.add_child(_world_row(w))
	if not worlds.is_empty():
		_host_rows()
	_button("Back", func(): show_page("main"))


func _world_row(w: Dictionary) -> Control:
	var id: String = w["id"]
	var card := PanelContainer.new()
	card.name = id
	card.add_theme_stylebox_override("panel", UiStyle.art_box("slot_normal", Vector4(10, 8, 10, 8)))
	var box := VBoxContainer.new()
	card.add_child(box)
	if _renaming == id:
		var hr := HBoxContainer.new()
		box.add_child(hr)
		var ed := LineEdit.new()
		ed.name = "NameEdit"
		ed.text = w["name"]
		ed.max_length = SaveSlots.NAME_MAX
		ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(ed)
		var done := func() -> void:
			SaveSlots.rename(id, ed.text)
			_renaming = ""
			_refresh_load()
		ed.text_submitted.connect(func(_t): done.call())
		_button("OK", done, hr)
		_focus_later(ed)
	else:
		var nm := Label.new()
		nm.text = w["name"]
		nm.add_theme_font_size_override("font_size", 19)
		nm.add_theme_color_override("font_color", UiStyle.ACCENT)
		box.add_child(nm)
	var info := Label.new()
	info.text = SaveSlots.describe(w)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	box.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	if _confirm_delete == id:
		var warn := Label.new()
		warn.text = "Delete this world and its saves for good?"
		row.add_child(warn)
		var really := func() -> void:
			SaveSlots.delete(id)
			_confirm_delete = ""
			_refresh_load()
		var keep := func() -> void:
			_confirm_delete = ""
			_refresh_load()
		_button("Delete", really, row).name = "ConfirmDelete"
		_button("Keep", keep, row)
		return card
	var load_btn := _button("Load", func(): _play(w, SaveSlots.newest_save(id)), row)
	load_btn.name = "Load"
	load_btn.disabled = not bool(w["loadable"])
	var all := SaveSlots.saves(id)
	if all.size() > 1:
		# The world's save and its last few autosaves (Block, question 753).
		var toggle := func() -> void:
			_older = "" if _older == id else id
			_refresh_load()
		var ob := _button("Hide older saves" if _older == id else "Older saves (%d)" % (all.size() - 1), toggle, row)
		ob.name = "Older"
		ob.disabled = not bool(w["loadable"])
		if _older == id:
			var olist := VBoxContainer.new()
			olist.name = "OlderList"
			box.add_child(olist)
			for i in range(1, all.size()):
				var s: Dictionary = all[i]
				var orow := HBoxContainer.new()
				orow.add_theme_constant_override("separation", 8)
				olist.add_child(orow)
				var path: String = s["path"]
				_button("Load", func(): _play(w, path), orow).name = "LoadOlder%d" % i
				var ol := Label.new()
				ol.text = SaveSlots.save_label(s)
				ol.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
				orow.add_child(ol)
	var ren := func() -> void:
		_renaming = id
		_refresh_load()
	var del := func() -> void:
		_confirm_delete = id
		_refresh_load()
	_button("Rename", ren, row).name = "Rename"
	_button("Delete", del, row).name = "Delete"
	return card


## Rebuild the world list, keeping the rename or delete in progress.
func _refresh_load() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_load_page()


func _join_page() -> void:
	_heading("Join a co-op game")
	var nl := NetSession.launch()
	var nm := _field("Your name", str(nl.get("name", "Player")))
	nm.max_length = 24
	var addr := _field("Host address", str(nl.get("address", "127.0.0.1")))
	var prow := _row()
	var pl := Label.new()
	pl.text = "Port"
	pl.custom_minimum_size = Vector2(130, 0)
	prow.add_child(pl)
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = int(nl.get("port", NetSession.DEFAULT_PORT))
	prow.add_child(port)
	_note("The host plays and saves the world; you join it as you are in their save.")
	var row := _row()
	var go := func() -> void:
		var n := nm.text.strip_edges()
		join_game(addr.text.strip_edges(), int(port.value), n if n != "" else "Player")
	_button("Join", go, row).name = "Join"
	_button("Back", func(): show_page("main"), row)


# --- starting the game ----------------------------------------------------------

## New game: a world folder of its own, played from a new world.
func new_game(world_name: String) -> void:
	var w := SaveSlots.create(world_name, SaveSlots.random_seed())
	_start({"world": w["id"], "load": "", "seed": int(w["seed"])})


func join_game(address: String, port: int, player_name: String) -> void:
	_start({"join": {"mode": "join", "address": address, "port": port, "name": player_name}})


func _play(w: Dictionary, path: String) -> void:
	if w.is_empty():
		return
	if path == "":
		path = SaveSlots.newest_save(w["id"])
	_start({"world": w["id"], "load": path, "seed": int(w["seed"])})


func _start(l: Dictionary) -> void:
	started = l
	if l.has("join"):
		SaveSlots.clear_launch()
		NetSession.set_launch(l["join"])
	else:
		SaveSlots.set_launch(l)
		var nl := NetSession.launch()
		if host_on:
			NetSession.set_launch(nl.merged({"mode": "host", "port": host_port, "name": host_name}, true))
		elif nl["mode"] != "":
			NetSession.set_launch(nl.merged({"mode": ""}, true))
	if not change_scene:
		return
	_panel.visible = false
	_busy.text = "Joining..." if l.has("join") else ("Loading..." if str(l.get("load", "")) != "" else "Generating world...")
	_busy.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(GAME_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if page == "options":
			options.close()
		elif page != "main":
			show_page("main")
		get_viewport().set_input_as_handled()


# --- small builders ---------------------------------------------------------------

## The "Host for co-op" switch, with your name and the port while it is on.
func _host_rows() -> void:
	var sw := CheckButton.new()
	sw.name = "Host"
	sw.text = "Host for co-op (others can join this world)"
	sw.button_pressed = host_on
	_box.add_child(sw)
	var r := _row()
	r.name = "HostDetails"
	r.visible = host_on
	var nl := Label.new()
	nl.text = "Your name"
	r.add_child(nl)
	var ne := LineEdit.new()
	ne.name = "HostName"
	ne.text = host_name
	ne.max_length = 24
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ne.text_changed.connect(func(t: String):
		var n := t.strip_edges()
		host_name = n if n != "" else "Player")
	r.add_child(ne)
	var pl := Label.new()
	pl.text = "Port"
	r.add_child(pl)
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = host_port
	port.value_changed.connect(func(v: float): host_port = int(v))
	r.add_child(port)
	sw.toggled.connect(func(on: bool):
		host_on = on
		r.visible = on)

## Focus a field once it is on screen (not if its page was already left).
func _focus_later(c: Control) -> void:
	var grab := func() -> void:
		if is_instance_valid(c) and c.is_inside_tree():
			c.grab_focus()
	grab.call_deferred()


func _button(text: String, cb: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	if parent == null:
		b.custom_minimum_size = Vector2(0, 38)
		_box.add_child(b)
	else:
		b.custom_minimum_size = Vector2(96, 0)
		parent.add_child(b)
	return b


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	_box.add_child(l)


func _note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_box.add_child(l)
	return l


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	_box.add_child(r)
	return r


func _field(label: String, value: String) -> LineEdit:
	var r := _row()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(130, 0)
	r.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(e)
	return e


## Smooth shading behind the menu, one stretched radial gradient (no stepped
## rectangles): a warm glow in the middle on the plain background, or darker
## edges over the title picture so the menu text stays readable.
class _Vignette extends TextureRect:
	const DITHER := """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float n = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(c.rgb + (n - 0.5) / 255.0, c.a);
}
"""

	func _init(over_picture: bool = false) -> void:
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		var t := GradientTexture2D.new()
		if over_picture:
			g.set_color(0, Color(0.02, 0.015, 0.01, 0.0))
			g.set_color(1, Color(0.02, 0.015, 0.01, 0.8))
			g.add_point(0.4, Color(0.02, 0.015, 0.01, 0.0))
			t.fill_to = Vector2(1.1, 0.5)
		else:
			# Opaque warm glow over the plain background, dithered so the
			# dark gradient shows no rings.
			var edge := Color(0.07, 0.06, 0.045)
			g.set_color(0, edge.lerp(Color(0.2, 0.15, 0.08), 0.75))
			g.set_color(1, edge)
			t.fill_to = Vector2(1.0, 0.5)
			var sh := Shader.new()
			sh.code = DITHER
			material = ShaderMaterial.new()
			(material as ShaderMaterial).shader = sh
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.use_hdr = true
		t.fill_from = Vector2(0.5, 0.5)
		t.width = 512
		t.height = 512
		texture = t
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_SCALE
