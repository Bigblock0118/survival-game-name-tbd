extends RefCounted
## The simpler HUD (Block, 2026-12-28): meters top left, the date and time box
## bottom left, food as a percentage and only urgent chips.


static func run(t) -> void:
	print("-- HUD layout: meters top left, date box bottom left, food as a percentage")
	var was := Units.imperial()
	Units.set_imperial(false, false)
	var v := Survival.new_vitals()
	var need := Survival.comfort_c(v)
	var max_kcal := float(Survival.cfg("nutrition")["max_kcal"])
	var vp := SubViewport.new()   # the test run's own window is tiny
	vp.size = Vector2i(1600, 900)
	t.get_root().add_child(vp)
	var hud := HUD.new()
	vp.add_child(hud)
	v["kcal"] = max_kcal * 0.22
	v["stomach"] = 0.0
	hud.set_vitals(v, need, need, {})
	var meters: HudMeters = hud._vitals_panel
	var food: String = (meters.rows["Food"][2] as Label).text
	t.check(food == "22%", "food shows as a percentage, not kcal (%s)" % food)
	t.check(not (meters.rows["Breath"][3] as Control).visible, "breath only shows while it is short")
	var low := v.duplicate(true)
	low["breath"] = 40.0
	hud.set_vitals(low, need, need, {})
	t.check((meters.rows["Breath"][3] as Control).visible, "and then it does")

	var badges := [["Smoky", HudStatus.BAD, "a"], ["Fire +8 °C", HudStatus.WARM, "b"], ["Low fat", HudStatus.WARN, "c"],
		["Losing heat", HudStatus.COLD, "d"], ["Food poisoning", HudStatus.BAD, "e"]]
	hud.set_status(badges)
	var names := HudMeters.urgent(badges).map(func(b): return str(b[0]))
	t.check(names == ["Smoky", "Losing heat", "Food poisoning"] and hud.status_count() == 3,
		"only urgent badges show on the HUD (%s)" % str(names))

	hud.set_clock("Day 3  07:40", 7.66)
	hud.set_sky({"name": "Light rain", "precip": 0.2, "kind": "rain", "storm": false, "cloud": 0.9}, 55.66)
	var date: HudDateBox = hud._clock_panel
	t.check(date.time_text() == "07:40" and date.sky_text() == "Light rain" and date.season_text() == "Spring",
		"the date box has the time, the sky and the season (%s, %s, %s)" % [date.time_text(), date.sky_text(), date.season_text()])
	hud.set_vitals(v, need + 1.0, need + 1.0, {})
	t.check(date.temp_text() == Units.temp(need + 1.0, 0), "and how warm the air feels (%s)" % date.temp_text())
	hud.set_structure({"name": "Partial shelter", "class": "partial"})
	t.check(hud.structure_text() == "Partial shelter", "and the shelter you stand in")
	hud.set_load(5.9, 1.0, true, 185.0)
	t.check(hud._load_label.text == Units.mass(5.9, 0), "the load is just the weight while light (%s)" % hud._load_label.text)
	hud.set_load(120.0, 0.8, false, 185.0)
	t.check(hud._load_label.text.ends_with("no sprint"), "and says what a heavy one does (%s)" % hud._load_label.text)

	hud._process(0.0)
	hud._process(0.0)
	var vs: Vector2 = hud._root.get_viewport_rect().size
	var m: Rect2 = meters.get_rect()
	var d: Rect2 = date.get_rect()
	t.check(m.position.y < 20.0 and m.position.x < vs.x * 0.5, "the meters sit top left (%s)" % str(m))
	t.check(d.position.x < vs.x * 0.5 and d.position.y > m.end.y and d.end.y <= vs.y - 11.0,
		"the date box sits bottom left, under the meters (%s of %s)" % [str(d), str(vs)])
	t.check(not d.intersects(hud._hotbar_plate.get_rect()), "clear of the hotbar (%s, %s)" % [str(d), str(hud._hotbar_plate.get_rect())])
	t.check(hud._msg_box.get_rect().end.y <= d.position.y, "messages sit above it")
	# The minimap: compass, heading and block coordinates.
	t.check(HudMinimap.heading(0.0) == "north" and HudMinimap.heading(PI * 0.5) == "west" and HudMinimap.heading(PI) == "south"
		and HudMinimap.heading(-PI * 0.5) == "east", "a yaw reads as the way you face")
	t.check(KeyBinds.code("coords") == KEY_N and not bool(GameSettings.OPTIONS.filter(func(o): return o[1] == "coordinates")[0][2]),
		"block coordinates are on N and off by default")
	var mm: HudMinimap = hud._minimap
	hud.set_minimap({})
	hud.set_coords(Vector3(10.6, 97.2, -3.5), false)
	t.check(not mm.visible and mm.coords_text() == "", "no map and no coordinates: nothing top right")
	hud.set_coords(Vector3(10.6, 97.2, -3.5), true)
	t.check(mm.visible and not hud.minimap_visible() and mm.coords_text() == "X 10    Y 97    Z -4",
		"coordinates show without a map (%s)" % mm.coords_text())
	hud.set_coords(Vector3.ZERO, false)
	# Narrower windows: the date box stays beside the hotbar (Block, 2026-12-29).
	hud.set_inventory(Inventory.create())   # the real row: eight slots and the line about the held item
	for size in [Vector2i(1280, 720), Vector2i(1152, 720)]:
		vp.size = size
		hud._process(0.0)
		hud._process(0.0)
		var box := date.get_rect()
		var plate: Rect2 = hud._hotbar_plate.get_rect()
		t.check(box.end.x <= plate.position.x and box.end.y >= size.y - 13.0 and plate.end.x <= size.x,
			"beside the hotbar at %d wide (%s, %s)" % [size.x, str(box), str(plate)])
	# The message about what you hold is apart, above the item boxes' plate
	# (Block, 2026-12-29), and the off-hand is left of the slots, the basket right.
	var plate_now: Rect2 = hud._hotbar_plate.get_rect()
	var note: Rect2 = hud._held_box.get_rect()
	t.check(note.end.y <= plate_now.position.y and not note.intersects(date.get_rect()) and note.size.x > 0.0,
		"the held message is its own box above the hotbar (%s, %s)" % [str(note), str(plate_now)])
	var order: Array = hud._bottom.get_children()
	t.check(order.find(hud._offhand_slot.get_parent()) < order.find(hud._hotbar)
		and order.find(hud._hotbar) < order.find(hud._basket_slot.get_parent()),
		"the off-hand stands left of the numbered slots and the basket right")
	# A belt adds three slots: the row shrinks a little rather than stack.
	hud._belt_box.visible = true
	for bs in hud._belt_slots:
		bs.visible = true
	vp.size = Vector2i(1280, 720)
	hud._process(0.0)
	hud._process(0.0)
	t.check(date.get_rect().end.x <= hud._hotbar_plate.get_rect().position.x and hud._hotbar_plate.get_rect().end.x <= 1280.0,
		"beside it with a belt on too (%s, %s, at %.2f)" % [str(date.get_rect()), str(hud._hotbar_plate.get_rect()), hud._bottom.scale.x])
	hud._belt_box.visible = false
	# Too narrow for that: the date box moves up out of the hotbar's way.
	vp.size = Vector2i(800, 600)
	hud._process(0.0)
	hud._process(0.0)
	t.check(not date.get_rect().intersects(hud._hotbar_plate.get_rect()),
		"and clear of it in a very narrow window (%s, %s)" % [str(date.get_rect()), str(hud._hotbar_plate.get_rect())])
	Units.set_imperial(was, false)
	vp.free()
