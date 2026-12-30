extends RefCounted
## Smoke checks for the start screen and main menu (asked for by Block,
## 2026-12-19): worlds in their own save folders (SaveSlots), the start
## screen's pages (StartMenu) and the Esc menu's Main menu and Quit game.
## Kept in its own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test. Works in its own saves folder
## (SaveSlots.ROOT_META), so the player's worlds are never touched.

const TEST_ROOT := "user://smoke_start_menu_saves"


static func run(t) -> void:
	print("-- start screen and main menu")
	var had_net := Engine.has_meta("net_launch")
	var net_launch = Engine.get_meta("net_launch") if had_net else null
	_wipe(TEST_ROOT)
	Engine.set_meta(SaveSlots.ROOT_META, TEST_ROOT)
	_backup_slots(t)
	_slots(t)
	_legacy(t)
	_menu(t)
	_pause_menu(t)
	_wipe(TEST_ROOT)
	Engine.remove_meta(SaveSlots.ROOT_META)
	SaveSlots.clear_launch()
	if had_net:
		Engine.set_meta("net_launch", net_launch)
	elif Engine.has_meta("net_launch"):
		Engine.remove_meta("net_launch")


## A power cut between the atomic writer's two renames leaves only .bak.
static func _backup_slots(t) -> void:
	var w := SaveSlots.create("Interrupted camp", SaveSlots.DEFAULT_SEED)
	var id: String = w["id"]
	var path := SaveSlots.save_path(id)
	_touch(path + ".tmp")
	t.check(SaveSlots.saves(id).is_empty() and not bool(SaveSlots.info(id)["loadable"]),
		"a temporary file from a cut-off write isn't a save")
	_touch(path + ".bak")
	var all := SaveSlots.saves(id)
	w = SaveSlots.info(id)
	t.check(all.size() == 1 and all[0]["path"] == path and bool(all[0].get("backup", false))
		and int(all[0]["time"]) == FileAccess.get_modified_time(path + ".bak"),
		"a backup without its primary is listed once, with the canonical path and backup time")
	t.check(bool(w["saved"]) and bool(w["loadable"]) and int(w["saves"]) == 1
		and SaveSlots.latest().get("id", "") == id and SaveSlots.describe(w).contains("backup"),
		"a backup-only world can Continue and its world description explains the backup")
	var menu := StartMenu.new()
	menu.change_scene = false
	t.get_root().add_child(menu)
	menu.options.persist = false
	var cont := _find_button(menu._box, "Continue")
	t.check(cont != null and not cont.disabled, "Continue is enabled for a backup-only world")
	if cont != null and not cont.disabled:
		cont.pressed.emit()
	t.check(menu.started.get("load", "") == path, "Continue sends the canonical path to the recovery loader")
	menu.show_page("load")
	menu.started = {}
	var row: Node = menu._box.find_child(id, true, false)
	var load_btn := row.find_child("Load", true, false) as Button if row != null else null
	t.check(load_btn != null and not load_btn.disabled, "Load is also enabled for a backup-only world")
	if load_btn != null and not load_btn.disabled:
		load_btn.pressed.emit()
	t.check(menu.started.get("load", "") == path, "Load sends the canonical path to the recovery loader")
	# A surviving primary always wins, even if a stale backup is also present.
	_touch(path)
	all = SaveSlots.saves(id)
	t.check(all.size() == 1 and not bool(all[0].get("backup", false))
		and int(all[0]["time"]) == FileAccess.get_modified_time(path),
		"a primary and its backup are a single ordinary save, using the primary's time")
	# Ensure the autosave backup is newer than the manual primary.
	OS.delay_msec(1100)
	_touch(SaveSlots.autosave_path(id) + ".bak")
	t.check(SaveSlots.newest_save(id) == SaveSlots.autosave_path(id)
		and bool(SaveSlots.info(id)["autosave"]), "a newer autosave backup wins over the manual primary")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".bak")
	for n in range(2, SaveSlots.AUTOSAVES + 1):
		_touch(SaveSlots.autosave_n_path(id, n) + ".bak")
	all = SaveSlots.saves(id)
	var labeled := 0
	for s in all:
		if bool(s["auto"]) and bool(s.get("backup", false)) and SaveSlots.save_label(s).contains("Autosave backup"):
			labeled += 1
	t.check(all.size() == SaveSlots.AUTOSAVES and labeled == SaveSlots.AUTOSAVES,
		"every rolling autosave backup is listed and labeled as a backup")
	menu.show_page("load")
	row = menu._box.find_child(id, true, false)
	var older := row.find_child("Older", true, false) as Button if row != null else null
	t.check(older != null, "the Load page offers the older autosave backups")
	if older != null:
		older.pressed.emit()
		row = menu._box.find_child(id, true, false)
		var older_list: Node = row.find_child("OlderList", true, false)
		if older_list != null and older_list.get_child_count() > 0:
			menu.started = {}
			(older_list.get_child(older_list.get_child_count() - 1).find_child("LoadOlder*", true, false) as Button).pressed.emit()
			t.check(menu.started.get("load", "") == all[-1]["path"], "selecting an older backup also sends its canonical path")
		else:
			t.check(false, "older backup rows exist")
	menu.queue_free()
	SaveSlots.clear_launch()
	t.check(FileAccess.file_exists(SaveSlots.autosave_path(id) + ".bak")
		and not FileAccess.file_exists(SaveSlots.autosave_path(id)),
		"discovering a backup doesn't rename or delete it")
	var cf := ConfigFile.new()
	cf.load(SaveSlots.info_path(id))
	cf.set_value("world", "version", 1)   # too old for any upgrade step (SaveMigrations)
	cf.save(SaveSlots.info_path(id))
	t.check(not bool(SaveSlots.info(id)["loadable"]) and SaveSlots.latest().is_empty(),
		"a backup does not bypass the save version check")
	cf.set_value("world", "version", SaveSystem.VERSION)
	cf.set_value("world", "one_life", true)
	cf.save(SaveSlots.info_path(id))
	SaveSlots.mark_ended(id, {})
	w = SaveSlots.info(id)
	t.check(not bool(w["loadable"]) and bool(w["lookable"]) and SaveSlots.latest().is_empty(),
		"an ended one-life world with a backup can only be looked around")
	SaveSlots.delete(id)


static func _slots(t) -> void:
	t.check(SaveSlots.list().is_empty() and SaveSlots.latest().is_empty() and SaveSlots.next_name() == "World 1",
		"with no worlds the list is empty and the first new world is called World 1")
	var a := SaveSlots.create("  My Camp!  ", SaveSlots.DEFAULT_SEED)
	var b := SaveSlots.create("My camp", SaveSlots.DEFAULT_SEED)
	t.check(a["id"] == "my_camp" and b["id"] == "my_camp_2" and a["name"] == "My Camp!",
		"each world gets its own folder named after it (my_camp, then my_camp_2), and keeps its name as typed, trimmed")
	t.check(SaveSlots.save_path(a["id"]) == TEST_ROOT + "/my_camp/save.sav" and SaveSlots.autosave_path(a["id"]) == TEST_ROOT + "/my_camp/autosave.sav",
		"a world's save and autosave live in its folder")
	t.check(SaveSlots.save_path("") == SaveSystem.QUICKSAVE and SaveSlots.autosave_path("") == SaveSystem.AUTOSAVE,
		"without the start screen (no world) the old quicksave and autosave paths are kept")
	t.check(not bool(a["saved"]) and not bool(a["loadable"]) and SaveSlots.describe(a).contains("Not saved yet"),
		"a world not saved yet can't be loaded and says so")
	_touch(SaveSlots.autosave_path(a["id"]))
	SaveSlots.rotate_autosaves(a["id"])
	t.check(FileAccess.file_exists(SaveSlots.autosave_n_path(a["id"], 2)) and not FileAccess.file_exists(SaveSlots.autosave_path(a["id"])),
		"before an autosave the last one moves down to autosave_2")
	var backup := SaveSlots.autosave_path(a["id"]) + ".bak"
	_touch(backup)
	SaveSlots.rotate_autosaves(a["id"])
	t.check(not FileAccess.file_exists(backup) and FileAccess.file_exists(SaveSlots.autosave_n_path(a["id"], 2))
		and FileAccess.file_exists(SaveSlots.autosave_n_path(a["id"], 3)),
		"an interrupted autosave moves from its backup to slot two while the previous save moves to three")
	for i in SaveSlots.AUTOSAVES + 1:
		_touch(SaveSlots.autosave_path(a["id"]))
		SaveSlots.rotate_autosaves(a["id"])
	_touch(SaveSlots.autosave_path(a["id"]))
	var kept := 0
	for n in range(1, SaveSlots.AUTOSAVES + 2):
		if FileAccess.file_exists(SaveSlots.autosave_n_path(a["id"], n)):
			kept += 1
	t.check(kept == SaveSlots.AUTOSAVES and SaveSlots.saves(a["id"]).size() == SaveSlots.AUTOSAVES,
		"a world keeps its last %d autosaves, the oldest dropped (Block, question 753)" % SaveSlots.AUTOSAVES)
	SaveSlots.note_saved(a["id"], 24.0 * 3 + 10.0, 125.0)
	SaveSlots.note_saved(a["id"], 24.0 * 3 + 12.0, 3600.0)
	var a2 := SaveSlots.info(a["id"])
	t.check(bool(a2["loadable"]) and SaveSlots.newest_save(a["id"]) == SaveSlots.autosave_path(a["id"]),
		"once it has a save of this build's version it can load, from its newest save (here the autosave)")
	t.check(t._approx(float(a2["play_s"]), 3725.0) and t._approx(float(a2["hours"]), 84.0),
		"each save adds the time played and keeps the in-game date")
	var line := SaveSlots.describe(a2)
	t.check(line.contains("Day 4 (") and line.contains(SaveSlots.date_text(84.0)) and line.contains("played 1 h 2 min"),
		"the world's line reads its in-game date and time played (%s)" % line.replace("\n", " / "))
	var cf := ConfigFile.new()
	cf.load(SaveSlots.info_path(b["id"]))
	cf.set_value("world", "version", 1)   # too old for any upgrade step (SaveMigrations)
	cf.set_value("world", "played", 1)
	cf.save(SaveSlots.info_path(b["id"]))
	_touch(SaveSlots.save_path(b["id"]))
	var b2 := SaveSlots.info(b["id"])
	t.check(not bool(b2["loadable"]) and SaveSlots.describe(b2).contains("older build"),
		"a world saved by an older build can't load, and its line says why")
	t.check(SaveSlots.latest()["id"] == a["id"] and SaveSlots.list()[0]["id"] == a["id"],
		"the most recently played world comes first and is the one Continue plays")
	SaveSlots.rename(a["id"], "   ")
	t.check(SaveSlots.info(a["id"])["name"] == "World", "a world renamed to nothing is called World")
	SaveSlots.rename(a["id"], "A very long name for a world that goes on and on")
	t.check(str(SaveSlots.info(a["id"])["name"]).length() == SaveSlots.NAME_MAX, "names are cut to %d letters" % SaveSlots.NAME_MAX)
	t.check(not SaveSlots.delete("../escape") and not SaveSlots.delete(""), "Delete refuses a path outside the saves folder")
	t.check(SaveSlots.delete(b["id"]) and not DirAccess.dir_exists_absolute(SaveSlots.dir_of(b["id"])) and SaveSlots.list().size() == 1,
		"Delete removes a world's folder and its saves")


## Saves from before the start screen move into a world of their own.
static func _legacy(t) -> void:
	var q := TEST_ROOT + "/" + SaveSystem.QUICKSAVE.get_file()
	var f := FileAccess.open_compressed(q, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var({"version": SaveSystem.VERSION, "seed": 77, "hours": 50.0})
	f.close()
	var id := SaveSlots.adopt_legacy()
	var w := SaveSlots.info(id) if id != "" else {}
	t.check(id != "" and w["name"] == SaveSlots.LEGACY_NAME and int(w["seed"]) == 77 and t._approx(float(w["hours"]), 50.0)
		and bool(w["loadable"]) and not FileAccess.file_exists(q) and FileAccess.file_exists(SaveSlots.save_path(id)),
		"an old quicksave becomes the world \"%s\", with its seed and date, and loads from there" % SaveSlots.LEGACY_NAME)
	t.check(SaveSlots.adopt_legacy() == "", "and is moved only once")
	SaveSlots.delete(id)


static func _menu(t) -> void:
	var m := StartMenu.new()
	m.change_scene = false
	t.get_root().add_child(m)
	m.options.persist = false
	var shade := m.get_node_or_null("Shade") as TextureRect
	t.check(shade != null and shade.texture is GradientTexture2D
		and (shade.texture as GradientTexture2D).fill == GradientTexture2D.FILL_RADIAL,
		"the menu's shading is one smooth radial gradient, not stepped rectangles")
	# Block's campfire title picture (question 751), with the gentle pan he asked for.
	var art := m.get_node_or_null("TitleArt") as Control
	var still := m.get_node_or_null("TitleArt/Pan/Still") as TextureRect
	t.check(art != null and art.clip_contents and still != null and still.texture != null
		and ResourceLoader.exists(StartMenu.TITLE_VIDEO) and load(StartMenu.TITLE_VIDEO) is VideoStream,
		"the title picture sits behind the menu, with its looping video in the project")
	var logo := m.find_child("TitleLogo", true, false) as TextureRect
	t.check(logo != null and logo.texture != null and logo.visible, "the title is the stone and embers logo picture")
	var view := Vector2(1600, 900)
	var covers := true
	var moved := 0.0
	var first := StartMenu.pan_rect(view, 736.0 / 384.0, 0.0)
	for i in 97:
		var r := StartMenu.pan_rect(view, 736.0 / 384.0, float(i) * 0.5)
		covers = covers and r.position.x <= 0.0 and r.position.y <= 0.0 and r.end.x >= view.x and r.end.y >= view.y
		moved = maxf(moved, absf(r.position.x - first.position.x))
	var step := StartMenu.pan_rect(view, 736.0 / 384.0, 1.0).position.distance_to(first.position)
	t.check(covers and moved > 60.0 and step < 20.0,
		"the picture pans slowly side to side and always covers the window")
	var texts := []
	_button_texts(m._box, texts)
	t.check(texts.has("New game") and texts.has("Load game") and texts.has("Join a co-op game") and texts.has("Options") and texts.has("Quit"),
		"the main menu has New game, Load game, Join a co-op game, Options and Quit")
	var cont := _find_button(m._box, "Continue")
	var last := SaveSlots.latest()
	t.check(cont != null and not cont.disabled and cont.text == "Continue: %s" % last["name"],
		"Continue names the last world played")
	m.show_page("new")
	var name_edit := m._box.find_child("WorldName", true, false) as LineEdit
	t.check(name_edit != null and name_edit.text == SaveSlots.next_name(), "New game offers the next free world name")
	name_edit.text = "Spring camp"
	(m._box.find_child("Start", true, false) as Button).pressed.emit()
	var made := SaveSlots.info(str(m.started.get("world", "")))
	t.check(made.get("name", "") == "Spring camp" and str(m.started["load"]) == "" and int(m.started["seed"]) == int(made["seed"])
		and SaveSlots.launch() == m.started, "Start makes the world's folder and tells the game to begin it new")
	var seeds := {}
	for i in 5:
		seeds[SaveSlots.random_seed()] = true
	t.check(seeds.size() >= 4 and int(made["seed"]) > 0, "each new world gets a random seed (Block, question 750)")
	t.check(not (m._box.find_child("Note", true, false) as Label).text.contains("east"), "the New game page names no direction")
	t.check(NetSession.launch()["mode"] == "", "without the Host switch the game isn't hosted")
	m.show_page("new")
	var sw := m._box.find_child("Host", true, false) as CheckButton
	t.check(sw != null and not (m._box.find_child("HostDetails", true, false) as Control).visible, "New game has a Host for co-op switch, off")
	sw.button_pressed = true
	(m._box.find_child("HostName", true, false) as LineEdit).text_changed.emit("Kyle")
	t.check((m._box.find_child("HostDetails", true, false) as Control).visible and (m._box.find_child("Upnp", true, false) as Control).visible,
		"turning it on shows your name, the port and the router switch (UPnP)")
	m.show_page("main")
	m.show_page("load")
	t.check((m._box.find_child("Host", true, false) as CheckButton).button_pressed, "Load game has the same switch, still on")
	m._start({"world": made["id"], "load": "", "seed": made["seed"]})
	var hl := NetSession.launch()
	t.check(hl["mode"] == "host" and hl["name"] == "Kyle" and int(hl["port"]) == NetSession.DEFAULT_PORT,
		"with the switch on the world starts hosted for co-op (Block, question 754)")
	t.check(bool(hl.get("upnp", false)) == CoopPrefs.upnp(), "and asks the router to open the port as its switch says (question 2080)")
	m.host_on = false
	m._start({"world": made["id"], "load": "", "seed": made["seed"]})
	t.check(NetSession.launch()["mode"] == "", "and with it off again, not hosted")
	m.show_page("load")
	var rows := m._box.find_child("Worlds", true, false)
	t.check(rows != null and rows.get_child_count() == SaveSlots.list().size(), "Load game lists every world")
	var row: Node = rows.find_child(made["id"], false, false)
	t.check(row != null and (row.find_child("Load", true, false) as Button).disabled, "a world with no save yet can't be loaded")
	var played: Dictionary = SaveSlots.latest()
	var prow: Node = rows.find_child(played["id"], false, false)
	(prow.find_child("Load", true, false) as Button).pressed.emit()
	t.check(m.started["world"] == played["id"] and m.started["load"] == SaveSlots.newest_save(played["id"]),
		"Load plays a world from its newest save")
	(prow.find_child("Older", true, false) as Button).pressed.emit()
	rows = m._box.find_child("Worlds", true, false)
	prow = rows.find_child(played["id"], false, false)
	var olist: Node = prow.find_child("OlderList", true, false)
	var all := SaveSlots.saves(played["id"])
	t.check(olist != null and olist.get_child_count() == all.size() - 1, "Older saves lists the world's other saves (%d)" % (all.size() - 1))
	if olist != null and olist.get_child_count() > 0:
		(olist.get_child(olist.get_child_count() - 1).find_child("LoadOlder*", true, false) as Button).pressed.emit()
		t.check(m.started["load"] == all[-1]["path"], "and loads the one picked")
	rows = m._box.find_child("Worlds", true, false)
	row = rows.find_child(made["id"], false, false)
	(row.find_child("Rename", true, false) as Button).pressed.emit()
	rows = m._box.find_child("Worlds", true, false)
	var ed := rows.find_child("NameEdit", true, false) as LineEdit
	t.check(ed != null, "Rename turns the name into a field")
	if ed != null:
		ed.text = "Summer camp"
		ed.text_submitted.emit(ed.text)
	t.check(SaveSlots.info(made["id"])["name"] == "Summer camp", "and Enter keeps the new name")
	rows = m._box.find_child("Worlds", true, false)
	(rows.find_child(made["id"], false, false).find_child("Delete", true, false) as Button).pressed.emit()
	t.check(DirAccess.dir_exists_absolute(SaveSlots.dir_of(made["id"])), "Delete asks first: nothing is deleted on the first press")
	rows = m._box.find_child("Worlds", true, false)
	(rows.find_child(made["id"], false, false).find_child("ConfirmDelete", true, false) as Button).pressed.emit()
	t.check(not DirAccess.dir_exists_absolute(SaveSlots.dir_of(made["id"])), "the second press deletes the world")
	var nl_before := NetSession.launch()
	if Engine.has_meta("net_launch"):   # as at the start of a run: an earlier step may have joined 127.0.0.1
		Engine.remove_meta("net_launch")
	m.show_page("join")
	var jaddr := m._box.find_child("Address", true, false) as LineEdit
	t.check(jaddr != null and jaddr.text == CoopPrefs.last_address(),
		"the Join page's Host address starts with the last address joined, not this computer's 127.0.0.1 (question 2081)")
	jaddr.text = ""
	(m._box.find_child("Join", true, false) as Button).pressed.emit()
	t.check(NetSession.launch()["mode"] != "join" and (m._box.find_child("JoinAsk", true, false) as Label).text.contains("Type the host's address"),
		"Join with no address asks for the host's address instead of joining")
	jaddr.text = "192.168.1.20:7800"
	(m._box.find_child("Join", true, false) as Button).pressed.emit()
	t.check(NetSession.launch()["mode"] == "join" and SaveSlots.launch().is_empty() and NetSession.launch()["address"] == "192.168.1.20:7800",
		"Join a co-op game starts the game as a client, with no world of its own")
	NetSession.set_launch(nl_before.merged({"mode": ""}, true))
	m.show_page("options")
	t.check(m.options.visible and not m._panel.visible, "Options opens the options panel in the menu's place")
	m.options.close()
	t.check(m.page == "main" and m._panel.visible and not m.options.visible, "and Back returns to the main menu")
	m.queue_free()


static func _pause_menu(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var texts := []
	_button_texts(hud._pause, texts)
	t.check(texts.has("Save (F5)") and texts.has("Load last save (F9)") and texts.has("Main menu") and texts.has("Quit game"),
		"the Esc menu has Save, Load last save, Main menu and Quit game")
	var went := [false]
	hud.menu_pressed.connect(func(): went[0] = true)
	_find_button(hud._pause, "Main menu").pressed.emit()
	t.check(went[0], "Main menu asks main to save and go back to the start screen")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	t.check(main_src.contains("set_auto_accept_quit(false)") and main_src.contains("NOTIFICATION_WM_CLOSE_REQUEST:\n\t\t# Save"),
		"closing the window in game saves first (Block, question 752)")
	hud.set_paused(true)
	var sz := hud._pause.get_combined_minimum_size()
	t.check(absf(hud._pause.offset_left + sz.x * 0.5) <= 1.0 and absf(hud._pause.offset_top + sz.y * 0.5) <= 1.0,
		"the Esc menu is centred on the screen")
	hud.set_paused(false)
	hud.queue_free()


static func _touch(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_8(0)
	f.close()


static func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_wipe(dir + "/" + sub)
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)


static func _button_texts(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Button:
			out.append((c as Button).text)
		_button_texts(c, out)


static func _find_button(n: Node, prefix: String) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).text.begins_with(prefix):
			return c
		var b := _find_button(c, prefix)
		if b != null:
			return b
	return null
