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
var bug_report: BugReportPanel   # Report a bug (Block, 2026-12-23), saved on this PC only
var page := ""             # "main", "new", "load", "join", "update", "options" or "bug"
var updates: UpdateCheck   # the Update button's check and download (GameUpdate)
var _update_line: Label = null   # the download's progress on the Update page

var _title: Control   # the logo picture, or the name as text without it
var _panel: PanelContainer
var _box: VBoxContainer
var _notice: Label
var _confirm_delete := ""  # the world whose Delete is waiting for a second press
var _renaming := ""        # the world whose name is being edited
var _older := ""           # the world whose older saves are listed
## "Host for co-op" on New game and Load game (Block, question 754): the
## world started is hosted (NetSession launch mode "host"), as with `--host`.
var host_on := false
## "One life only" on New game (OneLife; Block, question 1062).
var one_life_on := false
## The season length picked on New game (SeasonLength), in game days.
var season_days := 0
## "Allow debug / cheats" on New game (Cheats).
var cheats_on := false
var host_name := "Player"
var host_port := NetSession.DEFAULT_PORT
## The join password while hosting ("" lets anyone join; JoinGuard). Not saved.
var host_password := ""

## Block's title picture (question 751), shown behind the menu when present:
## his campfire video, looping, with its first frame as the still under it.
const TITLE_ART := "res://assets/ui/title.png"
const TITLE_VIDEO := "res://assets/ui/title.ogv"
## The title logo (stone "Stone", glowing "Embers"; Block's mockup), drawn by
## tools/ui/make_title_logo.py. Smaller on the pages with tall panels.
const TITLE_LOGO := "res://assets/ui/title_logo.png"
const LOGO_H := 236.0
const MENU_BOTTOM := 0.8
const LOGO_H_SMALL := 132.0
## The gentle camera pan Block asked for: the picture is drawn a little larger
## than the window and drifts slowly side to side (and a little up and down).
const PAN_ZOOM := 1.12
const PAN_PERIOD_S := 60.0
var _pan: Control = null
var _col: VBoxContainer = null
var _pan_aspect := 16.0 / 9.0
var _pan_t := 0.0


func _ready() -> void:
	UserDataMove.run()   # worlds and settings from before the game was named
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UiStyle.apply(get_tree().root)
	UiScale.apply(get_tree().root)
	TextSize.watch(get_tree())
	if change_scene:   # not in the smoke test, which keeps its own window
		get_tree().set_auto_accept_quit(true)   # main turns it off to save on close
		PadInput.ensure(get_tree())   # gamepads, from the start screen on (PadInput)
		GameSettings.apply_audio()
		GameSettings.apply_window(get_window())
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()
	SaveSlots.adopt_legacy()
	var nl := NetSession.launch()
	host_on = nl["mode"] == "host"   # `-- --host` turns the switch on
	host_name = str(nl.get("name", CoopPrefs.last_name()))
	host_port = int(nl.get("port", NetSession.DEFAULT_PORT))
	if str(nl.get("notice", "")) != "":
		_notice.text = str(nl["notice"])
		NetSession.set_launch(nl.merged({"notice": ""}, true))
	show_page("main")
	if change_scene:   # not in the smoke test
		var steam := SteamLink.ensure(get_tree())
		if steam != null:   # an invite accepted here, or while coming back here
			steam.invited.connect(_on_steam_invite)
			_on_steam_invite.call_deferred()
	# A copy that can update itself (a clone too) looks once when the start screen opens.
	if change_scene and DisplayServer.get_name() != "headless" and GameUpdate.current_mode() in ["source", "release", "clone"]:
		updates.check()
	# `-- --join=ADDRESS` on the command line goes straight into the game.
	if nl["mode"] == "join" and not Engine.has_meta("net_launch") and change_scene:
		_start({"join": nl})


## The title picture behind the menu: a clipped holder ("TitleArt") whose
## child ("Pan") holds the still and, over it, the looping video.
func _build_title_art() -> void:
	var has_pic := ResourceLoader.exists(TITLE_ART)
	var has_video := ResourceLoader.exists(TITLE_VIDEO)
	if not has_pic and not has_video:
		return
	var holder := Control.new()
	holder.name = "TitleArt"
	holder.clip_contents = true
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_pan = Control.new()
	_pan.name = "Pan"
	_pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_pan)
	if has_pic:
		var pic := TextureRect.new()
		pic.name = "Still"
		pic.texture = load(TITLE_ART)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pan.add_child(pic)
		var ts := pic.texture.get_size()
		if ts.y > 0.0:
			_pan_aspect = ts.x / ts.y
	# Headless runs (the tests) keep the still: nothing is drawn to decode for.
	if has_video and DisplayServer.get_name() != "headless":
		var vid := VideoStreamPlayer.new()
		vid.name = "Video"
		vid.stream = load(TITLE_VIDEO)
		vid.expand = true
		vid.loop = true
		vid.set_anchors_preset(Control.PRESET_FULL_RECT)
		vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if AudioServer.get_bus_index(GameSettings.BUS_AMBIENT) >= 0:
			vid.bus = GameSettings.BUS_AMBIENT   # the fire's sound follows the Ambient slider
		_pan.add_child(vid)
		vid.play()
	_place_pan()


## Where the panned picture sits `t` seconds in: it always covers `view`.
static func pan_rect(view: Vector2, aspect: float, t: float) -> Rect2:
	var sz := Vector2(view.x, view.x / aspect)
	if sz.y < view.y:
		sz = Vector2(view.y * aspect, view.y)
	sz *= PAN_ZOOM
	var spare := sz - view
	var a := TAU * t / PAN_PERIOD_S
	# Side to side; only a slight rise and fall, kept low so the fire shows under the menu.
	var f := Vector2(0.5 + 0.5 * sin(a), 0.9 + 0.1 * sin(a * 0.5 + 1.0))
	return Rect2(-spare * f, sz)


func _place_pan() -> void:
	if _pan == null:
		return
	var r := pan_rect(size, _pan_aspect, _pan_t)
	_pan.position = r.position
	_pan.size = r.size


func _process(delta: float) -> void:
	if _update_line != null and is_instance_valid(_update_line) and updates.state == "downloading":
		var p := updates.progress_mb()
		_update_line.text = "Downloading: %.0f MB%s" % [p.x, " of %.0f MB" % p.y if p.y > 0.0 else ""]
	if _pan != null:
		_pan_t += delta
		_place_pan()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.045)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_title_art()
	var shade := _Vignette.new(has_node("TitleArt"))
	shade.name = "Shade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	_col = col
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	add_child(col)
	if ResourceLoader.exists(TITLE_LOGO):
		var logo := TextureRect.new()
		logo.name = "TitleLogo"
		logo.texture = load(TITLE_LOGO)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(0, LOGO_H)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_title = logo
	else:
		var lab := Label.new()
		lab.text = game_title()
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_override("font", UiStyle.heading_font())
		lab.add_theme_font_size_override("font_size", 54)
		lab.add_theme_color_override("font_color", UiStyle.ACCENT)
		lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		lab.add_theme_constant_override("outline_size", 10)
		_title = lab
	col.add_child(_title)
	var sub := Label.new()
	sub.text = "From the Stone Age onward."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	col.add_child(sub)
	var center := CenterContainer.new()
	col.add_child(center)
	_panel = PanelContainer.new()
	MenuSkin.dress(_panel, Color(0.07, 0.07, 0.06, 0.95))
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
	var ver := Label.new()
	ver.text = "Save version %d" % SaveSystem.VERSION
	var mods_line := Mods.status_line()   # mods loaded and left out (Block, 2026-12-24)
	if mods_line != "":
		ver.text = mods_line + "\n" + ver.text
	ver.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)
	options = OptionsPanel.new()
	options.closed.connect(func(): show_page("main"))
	add_child(options)
	bug_report = BugReportPanel.new()
	bug_report.context = func() -> Dictionary: return {"where": "start screen"}
	bug_report.closed.connect(_bug_report_closed)
	add_child(bug_report)
	updates = UpdateCheck.new()
	updates.name = "Updates"
	updates.changed.connect(_on_update_changed)
	add_child(updates)


func _bug_report_closed() -> void:
	if page == "bug":
		show_page("main")


## The game's name, from the project settings (also the window title).
static func game_title() -> String:
	return str(ProjectSettings.get_setting("application/config/name", "Stone and Embers"))


# --- pages --------------------------------------------------------------------

func show_page(p: String) -> void:
	page = p
	_confirm_delete = ""
	_renaming = ""
	_older = ""
	_panel.visible = p != "options" and p != "bug"
	_title.visible = p != "options" and p != "bug"
	if _title is TextureRect:
		_title.custom_minimum_size.y = LOGO_H if p == "main" else LOGO_H_SMALL
	# The main menu sits higher over the title picture, so the campfire shows below it;
	# the taller pages keep the whole window.
	_col.anchor_bottom = MENU_BOTTOM if p == "main" and has_node("TitleArt") else 1.0
	_col.offset_bottom = 0.0
	if p == "options":
		options.open()
		return
	if p == "bug":
		bug_report.open(null)   # no game to take a picture of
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
		"update":
			_update_page()


func _main_page() -> void:
	var last := SaveSlots.latest()
	var cont := _button("Continue", func(): _play(last, ""))
	UiStyle.menu_button(cont, "resume")
	cont.disabled = last.is_empty()
	if not last.is_empty():
		cont.text = "Continue: %s" % last["name"]
		cont.tooltip_text = SaveSlots.describe(last)
	UiStyle.menu_button(_button("New game", func(): show_page("new")), "new")
	var ld := _button("Load game", func(): show_page("load"))
	UiStyle.menu_button(ld, "load")
	ld.disabled = SaveSlots.list().is_empty()
	UiStyle.menu_button(_button("Join a co-op game", func(): show_page("join")), "coop")
	UiStyle.menu_button(_button("Options", func(): show_page("options")), "options")
	var bug := _button("Report a bug", func(): show_page("bug"))
	bug.name = "ReportBug"
	UiStyle.menu_button(bug, "bug")
	if shows_update(GameUpdate.current_mode()):
		var up := _button(update_button_text(updates.state), func(): show_page("update"))
		up.name = "Update"
		UiStyle.menu_button(up, "update")
	var quit := _button("Quit", func(): get_tree().quit())
	UiStyle.menu_button(quit, "quit")


## The Update button is for the developers' own copies (Block, 2026-12-23):
## a copy that can't update itself doesn't show it.
static func shows_update(mode: String) -> bool:
	return mode != "none"


## The main page's Update button, which says when a newer version is found.
static func update_button_text(state: String) -> String:
	match state:
		"available":
			return "Update: a new version is out"
		"downloading":
			return "Update: downloading ..."
		"ready":
			return "Update: ready to install"
	return "Update"


## The Update page (Kyle, 2026-12-22): what this copy is, whether a newer one
## is out and what it changes, and the buttons to get it (GameUpdate).
func _update_page() -> void:
	_heading("Update")
	if updates.state == "idle":
		updates.check.call_deferred()   # it redraws this page when it starts
	_update_line = null
	for t in updates.describe(SaveSystem.VERSION):
		var l := _note(t)
		if t.begins_with("Downloading"):
			_update_line = l
	var row := _row()
	match updates.state:
		"available":
			if updates.can_install():
				var get_it: String = "Pull update" if updates.mode == "clone" else "Download update"
				_button(get_it, func(): updates.download(), row).name = "Download"
		"ready":
			if updates.mode != "clone" or not UpdateCheck.in_editor():
				_button("Restart and install", func(): updates.install(get_tree()), row).name = "Install"
	if not updates.busy() and updates.state != "ready":
		_button("Check again", func(): updates.check(), row).name = "CheckAgain"
	_button("Back", func(): show_page("main"), row)


func _on_update_changed() -> void:
	if page == "update" or page == "main":
		show_page(page)


func _new_page() -> void:
	_heading("New game")
	var name_edit := _field("World name", SaveSlots.next_name())
	name_edit.name = "WorldName"
	name_edit.max_length = SaveSlots.NAME_MAX
	var note := _note("Day 1, early spring. You start near a stream with nothing. Each world is new and saves on its own.")
	note.name = "Note"
	_season_row()
	# One life only (Block, question 1062): the first death ends the world.
	one_life_on = false
	var ol := CheckButton.new()
	ol.name = "OneLife"
	ol.text = "One life: if you die, this world ends"
	ol.toggled.connect(func(on: bool): one_life_on = on)
	_box.add_child(ol)
	# The testing tools, off unless ticked (Block, 2026-12-28; Cheats).
	cheats_on = false
	var ch := CheckButton.new()
	ch.name = "AllowCheats"
	ch.text = "Cheats: F6 menu, flying, skipping time"
	ch.toggled.connect(func(on: bool): cheats_on = on)
	_box.add_child(ch)
	_host_rows()
	var row := _row()
	var go := _button("Start", func(): new_game(name_edit.text, one_life_on, cheats_on, season_days), row)
	go.name = "Start"
	name_edit.text_submitted.connect(func(_t): go.pressed.emit())
	_button("Back", func(): show_page("main"), row)
	_focus_later(name_edit)


## 28-day seasons or 14, fixed for the world (SeasonLength).
func _season_row() -> void:
	season_days = SeasonLength.usual()
	var row := _row()
	row.name = "Seasons"
	var label := Label.new()
	label.text = "Season length"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var group := ButtonGroup.new()
	var note := _note(SeasonLength.first_winter_line(season_days))
	note.name = "SeasonNote"
	for days in SeasonLength.choices():
		var b := _button("%d days" % days, func():
			season_days = days
			note.text = SeasonLength.first_winter_line(days), row)
		b.name = "Days%d" % days
		b.custom_minimum_size = Vector2(130, 0)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = days == season_days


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
	MenuSkin.card(card)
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
	if bool(w["lookable"]):
		# An ended one-life world opens to look around, not to play (Block, question 1391).
		_button("Look around", func(): look_around(w), row).name = "LookAround"
	else:
		var load_btn := _button("Load", func(): _play(w, SaveSlots.newest_save(id)), row)
		load_btn.name = "Load"
		load_btn.disabled = not bool(w["loadable"])
	var all := SaveSlots.saves(id)
	if all.size() > 1 and not bool(w["one_life"]):   # no going back to an older save in a one-life world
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
	# Starts with the last name used for joining or hosting (Block, question 2431).
	var nm := _field("Your name", str(nl.get("name", CoopPrefs.last_name())))
	nm.name = "JoinName"
	nm.max_length = 24
	# Starts with the last address joined, never 127.0.0.1 (Block, question 2081).
	var addr := _field("Host address", str(nl.get("address", CoopPrefs.last_address())))
	addr.name = "Address"
	addr.placeholder_text = "the host's IP address"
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
	var pw := _field("Password", "")
	pw.name = "JoinPassword"
	pw.secret = true
	pw.max_length = 64
	pw.placeholder_text = "only if the host gave you one"
	_note("The host plays and saves the world; you join it as you are in their save.")
	_note("Host address: the host's public IP over the internet, or their home network address in the same house. If a join finds no host, the message says what to check (and the field guide's co-op page explains ports).")
	var ask := _note("")
	ask.name = "JoinAsk"
	ask.add_theme_color_override("font_color", UiStyle.TEXT)
	var row := _row()
	var go := func() -> void:
		var a := addr.text.strip_edges()
		if a == "":   # Join with no address asks for one (question 2081)
			ask.text = JoinHelp.failed("", int(port.value))
			if addr.is_inside_tree():
				addr.grab_focus()
			return
		var n := nm.text.strip_edges()
		join_game(a, int(port.value), n if n != "" else "Player", pw.text.strip_edges())
	_button("Join", go, row).name = "Join"
	_button("Back", func(): show_page("main"), row)


# --- starting the game ----------------------------------------------------------

## New game: a world folder of its own, played from a new world.
func new_game(world_name: String, one_life := false, cheats := false, days := 0) -> void:
	var w := SaveSlots.create(world_name, SaveSlots.random_seed(), one_life, cheats, days)
	_start({"world": w["id"], "load": "", "seed": int(w["seed"]), "one_life": one_life})


func join_game(address: String, port: int, player_name: String, password := "") -> void:
	_start({"join": {"mode": "join", "address": address, "port": port, "name": player_name, "password": password}})


## A Steam invite was accepted on the start screen: join it, with the name and
## password typed on the Join page if that is the page open.
func _on_steam_invite() -> void:
	var steam := SteamLink.current()
	var invite: Dictionary = steam.take_invite() if steam != null else {}
	if invite.is_empty():
		return
	var nm := _box.find_child("JoinName", true, false) as LineEdit if page == "join" else null
	var pw := _box.find_child("JoinPassword", true, false) as LineEdit if page == "join" else null
	var who := nm.text.strip_edges() if nm != null else ""
	_start({"join": SteamLink.join_launch(invite, who if who != "" else CoopPrefs.last_name(),
		pw.text.strip_edges() if pw != null else "")})


func _play(w: Dictionary, path: String) -> void:
	if w.is_empty():
		return
	if path == "":
		path = SaveSlots.newest_save(w["id"])
	_start({"world": w["id"], "load": path, "seed": int(w["seed"])})


## An ended one-life world: its last save, opened only to look around (the
## game flies freely and never saves or hosts it; question 1391). Never hosted.
func look_around(w: Dictionary) -> void:
	if w.is_empty() or not bool(w.get("lookable", false)):
		return
	var was_host := host_on
	host_on = false
	_start({"world": w["id"], "load": SaveSlots.newest_save(w["id"]), "seed": int(w["seed"]), "look": true})
	host_on = was_host


func _start(l: Dictionary) -> void:
	started = l
	if l.has("join"):
		SaveSlots.clear_launch()
		NetSession.set_launch(l["join"])
	else:
		SaveSlots.set_launch(l)
		var nl := NetSession.launch()
		if host_on:
			NetSession.set_launch(nl.merged({"mode": "host", "port": host_port, "name": host_name, "upnp": CoopPrefs.upnp(), "password": host_password}, true))
		elif nl["mode"] != "":
			NetSession.set_launch(nl.merged({"mode": ""}, true))
	if not change_scene:
		return
	# The loading screen carries on from this picture and stays up through
	# the change of scene (LoadingScreen; Kyle, 2026-12-22).
	var vid := get_node_or_null("TitleArt/Pan/Video") as VideoStreamPlayer
	var words := loading_words(l)
	LoadingScreen.open(get_tree().root, words[0], words[1], _pan_t, vid.stream_position if vid != null else 0.0)
	visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(GAME_SCENE)


## [name, line under it] for the loading screen: the world's name with its
## date and time played, or who is being joined.
static func loading_words(l: Dictionary) -> Array:
	if l.has("join"):
		return ["Joining a co-op game", ""]
	var id := str(l.get("world", ""))
	if id == "" or not FileAccess.file_exists(SaveSlots.info_path(id)):
		return ["", ""]   # played without the start screen
	var w := SaveSlots.info(id)
	if str(l.get("load", "")) == "":
		return [str(w["name"]), "A new world, early spring, day 1"]
	var line := "played " + SaveSlots.played_text(float(w["play_s"]))
	if float(w["hours"]) >= 0.0:
		line = SaveSlots.date_text(float(w["hours"]), int(w["season_days"])) + " · " + line
	return [str(w["name"]), line]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if page == "options":
			options.close()
		elif page == "bug":
			bug_report.close()
		elif page != "main":
			show_page("main")
		get_viewport().set_input_as_handled()


# --- small builders ---------------------------------------------------------------

## The "Host for co-op" switch, with your name and the port while it is on.
func _host_rows() -> void:
	var sw := CheckButton.new()
	sw.name = "Host"
	sw.text = "Co-op: let others join this world"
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
	# A join password (Block, 2026-12-25): blank lets anyone join.
	var pw := LineEdit.new()
	pw.name = "HostPassword"
	pw.secret = true
	pw.max_length = 64
	pw.placeholder_text = "Password (blank: anyone can join)"
	pw.custom_minimum_size = Vector2(150, 0)
	pw.text = host_password
	pw.text_changed.connect(func(t: String): host_password = t.strip_edges())
	r.add_child(pw)
	# Ask the router to open the port while hosting (UPnP; Block, question 2080).
	var up := CheckBox.new()
	up.name = "Upnp"
	up.text = "Let my router open the way in for players (UPnP)"
	up.tooltip_text = "Ask your home router to forward the port to this PC while you host, so players over the internet can join without router settings."
	up.button_pressed = CoopPrefs.upnp()
	up.visible = host_on
	up.toggled.connect(func(on: bool): CoopPrefs.set_upnp(on, change_scene))   # the smoke test leaves the settings file alone
	_box.add_child(up)
	sw.toggled.connect(func(on: bool):
		host_on = on
		r.visible = on
		up.visible = on)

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


## A page's title, with the medallion of the button that opened it.
func _heading(text: String) -> void:
	var medallion: String = {"new": "new", "load": "load", "join": "coop", "update": "update"}.get(page, "")
	_box.add_child(UiStyle.title(text, medallion))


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


## The shading over the title picture as a finished picture, for the loading
## screen (a GradientTexture2D only fills itself in later).
static func shade_texture() -> Texture2D:
	var v := _Vignette.new(true)
	var t := ImageTexture.create_from_image(v.texture.get_image())
	v.free()
	return t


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
			# Dim all over (Block: keep the video dark, like his mockup), darker at the edges.
			g.set_color(0, Color(0.02, 0.015, 0.01, 0.28))
			g.set_color(1, Color(0.02, 0.015, 0.01, 0.8))
			g.add_point(0.4, Color(0.02, 0.015, 0.01, 0.34))
			t.fill_from = Vector2(0.5, 0.66)   # lightest around the fire, low in the picture
			t.fill_to = Vector2(1.15, 0.66)
		else:
			# Opaque warm glow over the plain background, dithered so the
			# dark gradient shows no rings.
			var edge := Color(0.07, 0.06, 0.045)
			g.set_color(0, edge.lerp(Color(0.2, 0.15, 0.08), 0.75))
			g.set_color(1, edge)
			t.fill_from = Vector2(0.5, 0.5)
			t.fill_to = Vector2(1.0, 0.5)
			var sh := Shader.new()
			sh.code = DITHER
			material = ShaderMaterial.new()
			(material as ShaderMaterial).shader = sh
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.use_hdr = true
		t.width = 512
		t.height = 512
		texture = t
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_SCALE
