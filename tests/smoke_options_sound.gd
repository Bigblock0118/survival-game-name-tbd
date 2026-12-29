extends RefCounted
## Smoke checks for the options menu and ambient sound (playtest notes
## 2026-12-17, item 5). Kept in their own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test. Never
## writes the player's settings file (persist = false throughout).


static func run(t) -> void:
	print("-- options menu and ambient sound")
	var saved: Dictionary = (GameSettings._values() as Dictionary).duplicate()
	var was_imperial := Units.imperial()
	var was_scale := UiScale.value()
	_settings(t)
	_menu(t)
	_audio(t)
	_ambience(t)
	# Put the player's settings back as they were.
	Engine.set_meta(GameSettings.META, saved)
	Units.set_imperial(was_imperial, false)
	UiScale.set_value(was_scale, false)
	UiScale.apply(t.get_root())
	GameSettings.apply_audio()


static func _settings(t) -> void:
	GameSettings.reset(false)
	t.check(GameSettings.get_value("graphics", "preset") == 1 and GameSettings.preset_name() == "Medium"
		and int(GameSettings.get_value("graphics", "view_m")) == 160, "options start at their defaults (Medium graphics, 160 m view)")
	GameSettings.set_value("graphics", "view_m", 1000, false)
	t.check(int(GameSettings.get_value("graphics", "view_m")) == 400, "a value is held to its range (view distance at most 400 m)")
	GameSettings.set_value("graphics", "view_m", 203, false)
	t.check(int(GameSettings.get_value("graphics", "view_m")) == 208, "a slider value snaps to its step (16 m)")
	t.check(GameSettings.preset_name() == "Custom", "changing a graphics value by hand makes the preset Custom")
	GameSettings.use_preset(2, false)
	t.check(GameSettings.preset_name() == "High" and int(GameSettings.get_value("graphics", "view_m")) == 300
		and bool(GameSettings.get_value("graphics", "ssao")) and int(GameSettings.get_value("graphics", "msaa")) == 4,
		"choosing the High preset sets every graphics value it holds")
	GameSettings.set_value("graphics", "msaa", 3, false)
	t.check(int(GameSettings.get_value("graphics", "msaa")) == 2, "an unknown choice falls back to the default (2x anti-aliasing)")
	Units.set_imperial(false, false)
	t.check(GameSettings.value_text("graphics", "view_m") == Units.length(300.0, 0) and GameSettings.value_text("sound", "master") == "80%"
		and GameSettings.value_text("gameplay", "autosave_min") == "Every 5 min", "option values read in the player's units and words")
	# Upscaling (FSR 1.0 beside Render scale): bilinear by default, in no preset, so choosing it never makes the preset Custom.
	GameSettings.reset(false)
	t.check(String(GameSettings.get_value("graphics", "scaling_mode")) == "bilinear"
		and GameSettings.scaling_mode_for("bilinear") == Viewport.SCALING_3D_MODE_BILINEAR
		and GameSettings.scaling_mode_for("fsr") == Viewport.SCALING_3D_MODE_FSR
		and GameSettings.scaling_mode_for("junk") == Viewport.SCALING_3D_MODE_BILINEAR,
		"upscaling defaults to bilinear and maps onto the viewport's scaling modes")
	var in_preset := false
	for pr in GameSettings.PRESETS:
		in_preset = in_preset or pr.has("scaling_mode")
	t.check(not in_preset, "no graphics preset sets the upscaling mode (only a player's choice does)")
	GameSettings.set_value("graphics", "scaling_mode", "fsr", false)
	t.check(String(GameSettings.get_value("graphics", "scaling_mode")) == "fsr" and GameSettings.preset_name() == "Medium"
		and GameSettings.value_text("graphics", "scaling_mode") == "FSR",
		"choosing FSR keeps the preset and reads as FSR")
	GameSettings.set_value("graphics", "scaling_mode", "fsr2", false)
	t.check(String(GameSettings.get_value("graphics", "scaling_mode")) == "bilinear", "an unknown upscaling choice falls back to bilinear")
	GameSettings.reset(false)
	GameSettings.set_value("accessibility", "mouse_sens", 150, false)
	GameSettings.set_value("accessibility", "message_s", 200, false)
	GameSettings.set_value("gameplay", "autosave_min", 0, false)
	t.check(t._approx(GameSettings.mouse_scale(), 1.5) and t._approx(GameSettings.message_mult(), 2.0) and GameSettings.autosave_s() == 0.0,
		"mouse sensitivity, message time and autosave (off) are read from the options")
	GameSettings.set_value("gameplay", "autosave_min", 10, false)
	t.check(t._approx(GameSettings.autosave_s(), 600.0), "autosave every 10 minutes is 600 s")
	GameSettings.set_value("nope", "nothing", 3, false)
	t.check(GameSettings.get_value("nope", "nothing") == null, "an unknown option is ignored")
	GameSettings.reset(false)
	t.check(GameSettings.preset_name() == "Medium" and t._approx(GameSettings.mouse_scale(), 1.0), "Reset puts every option back to its default")


static func _menu(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	hud.options.persist = false
	var pause_texts := []
	_button_texts(hud._pause, pause_texts)
	t.check(pause_texts.has("Options...") and not pause_texts.any(func(x): return String(x).begins_with("HUD size") or String(x).begins_with("Units")),
		"the Esc menu has Options... and the units and HUD size buttons moved into it")
	hud.set_paused(true)
	hud.open_options()
	t.check(hud.options_open() and not hud._pause.visible, "Options... opens the options panel in the pause menu's place")
	var op := hud.options
	var vs := op.get_viewport_rect().size
	var mid := op.position + op.size * op.scale * 0.5   # drawn smaller when too big for the screen
	t.check(absf(mid.x - vs.x * 0.5) <= 1.0 and absf(mid.y - vs.y * 0.5) <= 1.0, "the options panel is centred on the screen")
	var tab_names := []
	for c in op._tabs.get_children():
		tab_names.append(String(c.name))
	t.check(tab_names == ["Graphics", "Sound", "Accessibility", "Gameplay", "Keys"], "it has graphics, sound, accessibility, gameplay and keys tabs")
	var seen := []
	op.changed.connect(func(s, k): seen.append("%s/%s" % [s, k]))
	(op.control("sound", "ambient") as HSlider).value = 35
	t.check(int(GameSettings.get_value("sound", "ambient")) == 35 and seen.has("sound/ambient"), "the ambient slider sets the ambient volume and tells main")
	# Wind has its own slider and bus, carrying the wind and leaf beds (asked for by Kyle, 2026-12-24).
	(op.control("sound", "wind") as HSlider).value = 25
	GameSettings.apply_audio()
	var wi := AudioServer.get_bus_index(GameSettings.BUS_WIND)
	t.check(op.control("sound", "wind") is HSlider and int(GameSettings.get_value("sound", "wind")) == 25 and seen.has("sound/wind")
		and wi >= 0 and t._approx(AudioServer.get_bus_volume_db(wi), GameSettings.volume_db(25.0)),
		"the wind slider sets the wind bus's own volume")
	(op.control("sound", "wind") as HSlider).value = 100
	GameSettings.apply_audio()
	# Animals have their own slider and bus (decided by Kyle, question 791).
	(op.control("sound", "animals") as HSlider).value = 20
	GameSettings.apply_audio()
	var ai := AudioServer.get_bus_index(GameSettings.BUS_ANIMALS)
	t.check(op.control("sound", "animals") is HSlider and int(GameSettings.get_value("sound", "animals")) == 20 and seen.has("sound/animals")
		and ai >= 0 and t._approx(AudioServer.get_bus_volume_db(ai), GameSettings.volume_db(20.0))
		and t._approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(GameSettings.BUS_AMBIENT)), GameSettings.volume_db(35.0)),
		"the animals slider sets the animal sounds' own volume, apart from the ambient one")
	(op.control("sound", "animals") as HSlider).value = 0
	GameSettings.apply_audio()
	t.check(AudioServer.get_bus_volume_db(ai) <= -79.0 and AudioServer.get_bus_send(ai) == &"Master", "at 0 the animals are silent; their bus feeds the master volume")
	(op.control("accessibility", "invert_y") as CheckButton).button_pressed = true
	t.check(GameSettings.invert_y(), "the invert-Y switch inverts mouse look")
	var ob := op.control("graphics", "preset") as OptionButton
	# Graphics changes wait for Apply or leaving the menu (asked for by Kyle,
	# 2026-12-22), so a slider drag rebuilds the world once.
	var before := GameSettings.preset_name()
	var n_seen := seen.size()
	ob.select(0)
	ob.item_selected.emit(0)
	t.check(GameSettings.preset_name() == before and GameSettings.preset_name(true) == "Low" and seen.size() == n_seen
		and op.has_pending() and not op._apply.disabled and op._note.visible,
		"choosing a preset only stages it: the menu shows Low, nothing is applied yet and Apply lights up")
	for v in [176, 208, 240]:
		(op.control("graphics", "view_m") as HSlider).value = v
	t.check(ob.get_item_text(ob.selected) == "Custom" and int(GameSettings.shown_value("graphics", "view_m")) == 240
		and int(GameSettings.get_value("graphics", "view_m")) != 240 and seen.size() == n_seen,
		"moving a graphics slider shows Custom and its value, still without applying anything")
	(op.control("sound", "music") as HSlider).value = 15
	t.check(int(GameSettings.get_value("sound", "music")) == 15 and seen.has("sound/music"), "a sound slider still changes at once while graphics wait")
	op._apply.pressed.emit()
	var g_signals := seen.slice(n_seen).filter(func(x): return String(x).begins_with("graphics/"))
	t.check(GameSettings.preset_name() == "Custom" and int(GameSettings.get_value("graphics", "view_m")) == 240 and g_signals.size() == 1
		and not op.has_pending() and op._apply.disabled and not op._note.visible and int(GameSettings.get_value("sound", "music")) == 15,
		"Apply puts the graphics changes in effect with one change for main, keeping the sound change")
	ob.select(1)
	ob.item_selected.emit(1)
	op.close()
	t.check(GameSettings.preset_name() == "Medium" and not op.has_pending(), "leaving Options applies graphics changes still waiting")
	op.open()
	var imp := Units.imperial()
	op._units.pressed.emit()
	t.check(Units.imperial() != imp and op._units.text == Units.setting_name(), "the Units button (now under Accessibility) switches units")
	var sc := UiScale.value()
	op._hud_size.pressed.emit()
	t.check(not t._approx(UiScale.value(), sc) and op._hud_size.text == UiScale.setting_name(), "the HUD size button (now under Accessibility) changes the HUD size")
	hud.set_captions("Wind, Birdsong")
	t.check(hud.captions_text() == "Sounds: Wind, Birdsong", "sound captions show on the HUD")
	hud.set_captions("")
	t.check(hud.captions_text() == "", "and hide when there's nothing to caption")
	op.reset_all()
	t.check(int(GameSettings.get_value("sound", "ambient")) == 70 and not GameSettings.invert_y(), "Reset to defaults resets the menu's values")
	op.close()
	t.check(not hud.options_open() and hud._pause.visible, "Back returns to the pause menu")
	hud.set_paused(false)
	hud.queue_free()


static func _button_texts(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Button:
			out.append((c as Button).text)
		_button_texts(c, out)


static func _audio(t) -> void:
	GameSettings.reset(false)
	GameSettings.apply_audio()
	var fx := AudioServer.get_bus_index(GameSettings.BUS_EFFECTS)
	var amb := AudioServer.get_bus_index(GameSettings.BUS_AMBIENT)
	t.check(fx > 0 and amb > 0, "the Effects and Ambient sound buses are made at startup")
	t.check(t._approx(AudioServer.get_bus_volume_db(amb), linear_to_db(0.7), 0.05) and t._approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.8), 0.05),
		"bus volumes follow the master and ambient settings")
	GameSettings.set_value("sound", "effects", 0, false)
	GameSettings.apply_audio()
	t.check(AudioServer.get_bus_volume_db(fx) <= -79.0, "an effects volume of 0 silences the effects bus")
	GameSettings.apply_audio(false)
	t.check(AudioServer.is_bus_mute(0), "the game mutes in the background (on by default)")
	GameSettings.apply_audio(true)
	t.check(not AudioServer.is_bus_mute(0), "and unmutes when it has the focus again")
	GameSettings.apply_audio()
	var fb := ActionFeedback.new()
	var cam := Camera3D.new()
	t.get_root().add_child(cam)
	t.get_root().add_child(fb)
	fb.setup(cam)
	t.check(fb._players[0].bus == GameSettings.BUS_EFFECTS, "swing and hit sounds play on the Effects bus")
	fb.queue_free()
	cam.queue_free()


static func _ambience(t) -> void:
	var errs := GameData.errors().filter(func(e): return String(e).begins_with("sound.json"))
	t.check(errs.is_empty(), "data/sound.json is valid and every sound file exists %s" % [errs])
	var wind := Ambience.load_sound("wind", true) as AudioStreamWAV
	t.check(wind != null and wind.loop_mode == AudioStreamWAV.LOOP_FORWARD and wind.get_length() >= 10.0, "the wind sound loads as a long loop")
	var all_files := 0
	for sec in ["birds", "owls"]:
		for f in Ambience.cfg(sec)["files"]:
			if Ambience.load_sound(String(f), false) != null:
				all_files += 1
	t.check(all_files == 8, "six bird calls and two owl calls load")
	t.check(FileAccess.file_exists("res://assets/sounds/ambient/SOURCES.md"), "the sound sources are written down")

	# The rules, from made-up surroundings.
	var base := {"pos": Vector3(100, 30, 100), "hour": 12.0, "day": 1.0, "structure": "none", "under": false,
		"trees": 12, "tree_pos": [], "stream_m": INF, "pond_m": INF, "fires": []}
	var lv := Ambience.levels(base)
	var hill := base.duplicate()
	hill["pos"] = Vector3(100, 60, 100)
	t.check(float(Ambience.levels(hill)["wind"]) > float(lv["wind"]) + 0.2, "the wind is louder up on a hill")
	var room := base.duplicate()
	room["structure"] = "shelter"
	t.check(float(Ambience.levels(room)["wind"]) < float(lv["wind"]) * 0.5, "a closed shelter keeps most of the wind out")
	var night := base.duplicate()
	night["hour"] = 23.0
	night["day"] = 0.0
	var nl := Ambience.levels(night)
	t.check(float(nl["birds"]) == 0.0 and float(nl["owls"]) > 0.0 and float(lv["owls"]) == 0.0, "birds sing by day, owls call at night")
	var dawn := base.duplicate()
	dawn["hour"] = 7.0
	dawn["day"] = GameClock.daylight_at(7.0)
	t.check(float(Ambience.levels(dawn)["birds"]) > float(lv["birds"]), "the dawn chorus is livelier than midday")
	var bare := base.duplicate()
	bare["trees"] = 0
	t.check(float(Ambience.levels(bare)["birds"]) < float(lv["birds"]) and float(Ambience.levels(bare)["birds"]) > 0.0,
		"fewer birds out in the open than among trees")
	var river := base.duplicate()
	river["stream_m"] = 2.0
	var far := base.duplicate()
	far["stream_m"] = 40.0
	t.check(t._approx(float(Ambience.levels(river)["stream"]), 1.0) and float(Ambience.levels(far)["stream"]) == 0.0
		and float(lv["stream"]) == 0.0, "running water is loud beside it and silent far away")
	var fall_near := base.duplicate()
	fall_near["fall_m"] = 5.0
	var fall_far := base.duplicate()
	fall_far["fall_m"] = 60.0
	var fn_lv := Ambience.levels(fall_near)
	t.check(t._approx(float(fn_lv["falls"]), 1.0) and float(Ambience.levels(fall_far)["falls"]) > 0.2 and float(lv["falls"]) == 0.0
		and Ambience.captions(fn_lv, []).has("Waterfall"), "a waterfall roars beside it and can still be heard a long way off")
	var fall_s := Ambience.load_sound("waterfall", true) as AudioStreamWAV
	t.check(fall_s != null and fall_s.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the waterfall sound loads as a loop")
	var fires := base.duplicate()
	fires["fires"] = [{"pos": Vector3(101, 30, 100), "stage": "fuel", "d": 1.0}, {"pos": Vector3(105, 30, 100), "stage": "embers", "d": 5.0},
		{"pos": Vector3(106, 30, 100), "stage": "laid", "d": 6.0}]
	var fl: Array = Ambience.levels(fires)["fires"]
	t.check(fl.size() == 2 and float(fl[0]["gain"]) > float(fl[1]["gain"]), "burning fires crackle (louder than embers); a laid fire is silent")
	var under := base.duplicate()
	under["under"] = true
	t.check(float(Ambience.levels(under)["wind"]) < float(lv["wind"]) * 0.3, "under water the wind is muffled")
	var cap := Ambience.captions(Ambience.levels(river), ["birds"])
	t.check(cap.has("Running water") and cap.has("Birdsong") and not cap.has("Owl hooting"), "captions name what can be heard")

	# Read from the real world: beside the river, then far from water.
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var spot := Vector2i(-1, -1)
	var sx := w.size_blocks.x
	for i in range(0, sx * w.size_blocks.z, 7):
		if w.flow_at(i % sx, i / sx).length() > 0.2 and w.wdist(i % sx, i / sx) <= 0.5:
			spot = Vector2i(i % sx, i / sx)
			break
	t.check(spot.x >= 0, "found running water in the world")
	var saved_pos: Vector3 = a.players[1]["pos"]
	if spot.x >= 0:
		var near := 1 if w.has_column_data() else 0
		var y := w.surface_block_y(spot.x + 3, spot.y)
		t._stand(Vector3(spot.x + 3.5, y + 1, spot.y + 0.5))
		var ctx := Ambience.context(a, 1)
		t.check(float(ctx["stream_m"]) <= 6.0 and near > 0, "beside the river the context finds running water close by (%s m)" % str(ctx["stream_m"]))
	var dry := Vector2i(-1, -1)
	for i in range(0, sx * w.size_blocks.z, 13):
		if w.wdist(i % sx, i / sx) > 60.0:
			dry = Vector2i(i % sx, i / sx)
			break
	if dry.x >= 0:
		t._stand(Vector3(dry.x + 0.5, w.surface_block_y(dry.x, dry.y) + 1, dry.y + 0.5))
		var ctx2 := Ambience.context(a, 1)
		t.check(ctx2["stream_m"] == INF and ctx2["pond_m"] == INF, "far from water there's no water sound")
		# A fire beside the player crackles; the ambience node places a loop on it.
		var fire := Fires.make_fire(Vector3(dry.x + 2.5, w.surface_block_y(dry.x + 2, dry.y) + 1, dry.y + 0.5))
		fire["stage"] = "fuel"
		var fid: int = t.entities.add(fire, true)
		var amb := Ambience.new()
		t.get_root().add_child(amb)
		amb.setup(a, 1)
		amb._process(0.5)
		t.check(amb._fires[0].playing and amb._fires[0].global_position.distance_to(fire["pos"]) < 1.0 and float(amb._target["wind"]) > 0.0,
			"the ambience node plays a crackle at the fire and sets the wind level")
		t.entities.remove(fid)
		amb._process(0.5)
		t.check(not amb._fires[0].playing, "the crackle stops when the fire is gone")
		amb.queue_free()
	t._stand(saved_pos)
