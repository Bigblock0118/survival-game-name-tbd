extends RefCounted
## The inventory stays on the screen (its bottom ran off when an item with
## long details was hovered, and in windows under about 1000 pixels high):
## what can't show is scrolled.


static func run(t) -> void:
	var scroll := FitScroll.new()
	var tall := Control.new()
	tall.custom_minimum_size = Vector2(900, 1200)
	scroll.body.add_child(tall)
	t.get_root().add_child(scroll)
	scroll.fit(Vector2(1000, 800))
	var bar := scroll.get_v_scroll_bar().get_combined_minimum_size().x
	t.check(scroll.custom_minimum_size == Vector2(900 + bar, 800),
		"what is too tall gets the room there is, and a bar beside it (%s)" % str(scroll.custom_minimum_size))
	scroll.fit(Vector2(1000, 1300))
	t.check(scroll.custom_minimum_size == Vector2(900, 1200), "what fits takes its own size (%s)" % str(scroll.custom_minimum_size))
	scroll.fit(Vector2(10, 10))
	t.check(scroll.custom_minimum_size == FitScroll.LEAST, "a tiny window still leaves something to look at")
	scroll.free()

	# The real screen, in a window the size the game opens at.
	var window: Vector2i = t.get_root().size
	t.get_root().size = Vector2i(1600, 900)
	var p := InventoryPanel.new()
	p.persist_goals = false
	p.goals = ProgressGoals.new()
	t.get_root().add_child(p)
	p.setup(t.authority, null)
	var inv: Dictionary = t.authority.inventory(1)
	var held: Variant = inv["hotbar"][0]
	inv["hotbar"][0] = Quality.make_stack("hafted_stone_axe")
	p.open()
	var screen: Vector2 = p.get_viewport_rect().size
	var end := p.position + p.get_combined_minimum_size()
	t.check(p.position.y >= 0.0 and end.y <= screen.y, "the inventory opens inside the screen (%s on %s)" % [str(end), str(screen)])
	# Your figure top left, the words over your slots in the middle, the hotbar
	# last, and the details on the right (Block, 2026-12-28).
	var slots: Node = p._hotbar_row.get_parent()
	var main_col: Node = p._glance.get_parent()
	var cols: Node = main_col.get_parent()
	t.check(slots.get_child(slots.get_child_count() - 1) == p._hotbar_row
		and main_col.get_child(main_col.get_child_count() - 1) == slots.get_parent()
		and main_col.get_child(0) == p._glance,
		"the words are on top and the hotbar is last")
	t.check(cols.get_child(0) == p._you.get_parent() and cols.get_child(1) == main_col and p._you.get_index() == 1,
		"your figure is at the top left and your slots are in the middle")
	t.check(p._drop.custom_minimum_size.x >= 1.5 * p._hotbar_row.get_child(0).custom_minimum_size.x
		and p._drop.custom_minimum_size.x == p._drop.custom_minimum_size.y,
		"the drop area is a square, at least one and a half slots a side")
	t.check((p._drop.get_child(0) as Label).text == "Drop item", "and says Drop item")
	var words: String = p._glance.words()
	t.check(words.contains("time: 08:00") or words.contains("Day "), "the top bar shows the day and time")
	t.check(words.contains("temperature: Feels ") and words.contains("you need "), "and the temperature with what you need")
	var body: String = p._vitals.words()
	for w in ["Health ", "Body ", "Water ", " kcal", "Awake ", "Wet ", "Breath ", "Nutrition:", "%  ·  "]:
		t.check(body.contains(w), "the exact figures include %s" % w.strip_edges())
	t.check(p._load.text.contains(" / "), "the load shows the most you can carry")
	t.check(p.surroundings_text().contains("Structure: "), "all of it is still there in words")
	var closed: String = p._shelter.text
	p._shelter_btn.pressed.emit()
	t.check(p._shelter.text.length() > closed.length(), "All shelter needs lists more")
	p._shelter_btn.pressed.emit()
	var at := p.position
	p._on_hover("hotbar:0")
	p._fit()
	end = p.position + p.get_combined_minimum_size()
	t.check(end.y <= screen.y and p.position == at,
		"hovering a tool doesn't push it off the screen or move it (%s)" % str(end))
	var short: String = p._details.text
	t.check(p._numbers_btn.visible and short.contains("Made from:") and not short.contains("Weighted mean"),
		"a tool's details leave the working-out behind a button")
	p._numbers_btn.pressed.emit()
	t.check(p._details.text.contains("Weighted mean") and p._details.text.length() > short.length(),
		"the button shows the exact figures")
	p._numbers_btn.pressed.emit()
	# A smaller window draws it smaller, so the hotbar stays in sight (it was
	# cut off at 1280×720).
	t.get_root().size = Vector2i(1280, 720)
	p._place()
	screen = p.get_viewport_rect().size
	end = p.position + p.get_combined_minimum_size() * p.scale
	t.check(p.position.x >= 0.0 and p.position.y >= 0.0 and end.x <= screen.x and end.y <= screen.y,
		"a smaller window keeps it on the screen (%s on %s)" % [str(end), str(screen)])
	var need: Vector2 = p._scroll.body.get_combined_minimum_size()
	var shown: Vector2 = p._scroll.custom_minimum_size
	t.check(p.scale.x < 1.0 and need.x <= shown.x and need.y <= shown.y,
		"and all of it shows without scrolling (%s of %s at %.2f)" % [str(shown), str(need), p.scale.x])
	# Too small to read any smaller: the rest is there to scroll to.
	t.get_root().size = Vector2i(800, 600)
	p._place()
	screen = p.get_viewport_rect().size
	end = p.position + p.get_combined_minimum_size() * p.scale
	need = p._scroll.body.get_combined_minimum_size()
	t.check(is_equal_approx(p.scale.x, PanelFit.LEAST) and end.x <= screen.x and end.y <= screen.y
		and need.x > p._scroll.custom_minimum_size.x and need.y > p._scroll.custom_minimum_size.y,
		"a tiny window stops shrinking it and scrolls (%.2f)" % p.scale.x)
	inv["hotbar"][0] = held
	_big_packs(t, p)
	_drag_off(t, p)
	p.close()
	p.free()
	t.get_root().size = window


## The biggest pack with a pouch on every loop (Block, 2026-12-28): it all
## stays on a 1600x900 screen, the slots drawn a little smaller.
static func _big_packs(t, p: InventoryPanel) -> void:
	t.get_root().size = Vector2i(1600, 900)
	var inv: Dictionary = t.authority.inventory(1)
	var back: Variant = inv["back"][0]
	var worn: Array = inv["worn"].duplicate()
	var belt: Dictionary = Quality.make_stack("leather_belt")
	var hangs := Belt.hangs_of(belt)
	for i in hangs.size():
		hangs[i] = Quality.make_stack("leather_pouch")
	inv["worn"][Inventory.WORN_SLOTS.find("belt")] = belt
	inv["back"][0] = Quality.make_stack("pack_frame")
	p.refresh()
	p._place()
	var end := p.position + p.get_combined_minimum_size()
	var need: Vector2 = p._scroll.body.get_combined_minimum_size()
	t.check(p._pack_grid.get_child_count() == 12 and p._pouch_grid.get_child_count() == 12,
		"the pack frame and three leather pouches show 24 slots")
	t.check(need.y <= p._scroll.custom_minimum_size.y and end.y <= p.get_viewport_rect().size.y,
		"and none of them has to be scrolled to (%s in %s)" % [str(need), str(p._scroll.custom_minimum_size)])
	t.check((p._hotbar_row.get_child(0) as ItemSlot).slot_px == InventoryPanel.SMALL_SLOT, "drawn smaller")
	# A pack far bigger than any today (Block, 2026-12-28: later ones are
	# planned): the pack's own list scrolls; the hotbar and the square stay.
	(inv["back"][0]["contents"] as Array).resize(80)
	p.refresh()
	p._place()
	_lay_out(p)
	end = p.position + p.get_combined_minimum_size()
	need = p._pack_scroll.body.get_combined_minimum_size()
	t.check(p._pack_grid.get_child_count() == 80 and need.y > p._pack_scroll.custom_minimum_size.y
		and end.y <= p.get_viewport_rect().size.y,
		"an 80 slot pack scrolls in its own list (%s in %s)" % [str(need), str(p._pack_scroll.custom_minimum_size)])
	t.check(p._scroll.body.get_combined_minimum_size().y <= p._scroll.custom_minimum_size.y,
		"and the rest of the screen doesn't move")
	var pad: InventoryPad = null
	for c in p.get_children():
		if c is InventoryPad:
			pad = c
	t.check(pad != null, "the panel has its controller cursor")
	var bar: Control = p._hotbar_row.get_child(0)
	t.check(pad.target_at(bar.get_global_rect().get_center()) == bar, "a slot scrolled out of sight doesn't take the hotbar's clicks")
	var at_slot: Vector2 = (p._slots["pack:0"] as Control).get_global_rect().get_center()
	for i in 12:
		at_slot = pad.pad_move(Vector2.DOWN, at_slot)
		_lay_out(p)
		if pad.target_at(at_slot) == p._slots["pack:70"]:
			break
	t.check(pad.target_at(at_slot) == p._slots["pack:70"], "the D-pad walks down to the pack's last row")
	inv["back"][0] = back
	inv["worn"] = worn
	p.refresh()
	t.check((p._hotbar_row.get_child(0) as ItemSlot).slot_px == InventoryPanel.CARRY_SLOT, "and full size again without them")


## A real drag: let go off the screen and the stack is on the ground; let go on
## the panel's own bare space, or close the screen mid-drag, and it stays.
static func _drag_off(t, p: InventoryPanel) -> void:
	t.get_root().size = Vector2i(1920, 1080)
	var inv: Dictionary = t.authority.inventory(1)
	var held: Variant = inv["hotbar"][0]
	var player := Player.new()
	var cam := Camera3D.new()   # a drop is set down in front of where you look
	t.get_root().add_child(cam)
	player.camera = cam
	player.position = t.authority.players[1]["pos"]
	p.player = player
	inv["hotbar"][0] = Quality.make_stack("stick", 3)
	p.refresh()
	p._place()
	_lay_out(p)
	_drag(t, p, p.position + Vector2(6, 6))
	t.check(inv["hotbar"][0] != null, "let go on the panel, the stack stays where it was")
	_drag(t, p, Vector2(3, p.get_viewport_rect().size.y - 3))
	t.check(inv["hotbar"][0] == null, "dragged off the screen, it is dropped")
	p.player = null
	player.free()
	cam.free()
	inv["hotbar"][0] = held


## Containers place their children a frame later; do it now, outermost first.
static func _lay_out(n: Node) -> void:
	if n is Container:
		n.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for c in n.get_children():
		_lay_out(c)


static func _drag(t, p: InventoryPanel, to: Vector2) -> void:
	var from: Vector2 = (p._slots["hotbar:0"] as Control).get_global_rect().get_center()
	var root: Window = t.get_root()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	root.push_input(press, true)
	for at in [from + Vector2(20, -20), to]:
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = at
		move.relative = Vector2(20, -20)
		root.push_input(move, true)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = to
	root.push_input(release, true)
