extends RefCounted
## The inventory never scrolls (Block, 2026-12-28): all of it is on the screen,
## at full size when it fits and drawn smaller when it doesn't. Before, its
## bottom ran off, then it scrolled.


static func run(t) -> void:
	t.check(PanelFit.factor(Vector2(800, 600), Vector2(1000, 800)) == 1.0, "what fits is drawn full size")
	t.check(is_equal_approx(PanelFit.factor(Vector2(1600, 900), Vector2(800, 900)), 0.5)
		and is_equal_approx(PanelFit.factor(Vector2(1600, 900), Vector2(1600, 450)), 0.5),
		"what is too wide or too tall is drawn smaller until it fits")
	var box := ShrinkBox.new()
	var tall := Control.new()
	tall.custom_minimum_size = Vector2(380, 1200)
	box.body.add_child(tall)
	t.get_root().add_child(box)
	box.size = Vector2(380, 600)
	_lay_out(box)
	t.check(box.get_combined_minimum_size().y == 0.0 and is_equal_approx(box.body.scale.y, 0.5),
		"the details take no height of their own, and longer ones are drawn smaller (%.2f)" % box.body.scale.y)
	box.free()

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
	_lay_out(p)
	p._place()
	_on_screen(t, p, "at 1600x900")
	t.check(p.find_children("*", "ScrollContainer", true, false).is_empty(), "nothing in it can scroll")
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
	var was := p.size
	p._on_hover("hotbar:0")
	_lay_out(p)
	p._fit()
	t.check(p.position == at and p.size == was, "hovering a tool doesn't move or resize anything (%s, was %s)" % [str(p.size), str(was)])
	var short: String = p._details.text
	t.check(p._numbers_btn.visible and short.contains("Made from:") and not short.contains("Weighted mean"),
		"a tool's details leave the working-out behind a button")
	p._numbers_btn.pressed.emit()
	t.check(p._details.text.contains("Weighted mean") and p._details.text.length() > short.length(),
		"the button shows the exact figures")
	p._numbers_btn.pressed.emit()
	# Every window size shows all of it, hovering a tool and with more asked for.
	p._shelter_btn.pressed.emit()
	p._numbers_btn.pressed.emit()
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1366, 768), Vector2i(1280, 720), Vector2i(800, 600)]:
		t.get_root().size = size
		_lay_out(p)
		p._place()
		_on_screen(t, p, "at %dx%d" % [size.x, size.y])
	p._numbers_btn.pressed.emit()
	p._shelter_btn.pressed.emit()
	# Bigger text is the player's choice: it still all shows.
	var text := int(GameSettings.get_value("accessibility", "text_size"))
	GameSettings.set_value("accessibility", "text_size", 150, false)
	TextSize.apply(p)
	t.get_root().size = Vector2i(1600, 900)
	p.refresh()
	_lay_out(p)
	p._place()
	_on_screen(t, p, "with 150% text")
	GameSettings.set_value("accessibility", "text_size", text, false)
	TextSize.apply(p)
	p.refresh()
	inv["hotbar"][0] = held
	_big_packs(t, p)
	_drag_off(t, p)
	p.close()
	p.free()
	t.get_root().size = window


## The biggest pack with a pouch on every loop (Block, 2026-12-28): it all
## shows on a 1600x900 screen.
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
	_lay_out(p)
	p._place()
	t.check(p._pack_grid.get_child_count() == 12 and p._pouch_grid.get_child_count() == 12,
		"the pack frame and three leather pouches show 24 slots")
	_on_screen(t, p, "with them all")
	t.check((p._hotbar_row.get_child(0) as ItemSlot).slot_px == InventoryPanel.SMALL_SLOT, "drawn smaller")
	# A pack far bigger than any today (Block, 2026-12-28: later ones are
	# planned): every slot still shows.
	(inv["back"][0]["contents"] as Array).resize(80)
	p.refresh()
	_lay_out(p)
	p._place()
	t.check(p._pack_grid.get_child_count() == 80, "an 80 slot pack shows every slot")
	_on_screen(t, p, "with an 80 slot pack")
	var pad: InventoryPad = null
	for c in p.get_children():
		if c is InventoryPad:
			pad = c
	t.check(pad != null, "the panel has its controller cursor")
	var at_slot: Vector2 = (p._slots["pack:0"] as Control).get_global_rect().get_center()
	for n in 12:
		at_slot = pad.pad_move(Vector2.DOWN, at_slot)
		if pad.target_at(at_slot) == p._slots["pack:70"]:
			break
	t.check(pad.target_at(at_slot) == p._slots["pack:70"], "the D-pad walks down to the pack's last row")
	inv["back"][0] = back
	inv["worn"] = worn
	p.refresh()
	t.check((p._hotbar_row.get_child(0) as ItemSlot).slot_px == InventoryPanel.CARRY_SLOT, "and full size again without them")


## The whole panel, as drawn, is on the screen.
static func _on_screen(t, p: InventoryPanel, when: String) -> void:
	var screen: Vector2 = p.get_viewport_rect().size
	var need := p.get_combined_minimum_size()
	var end := p.position + need * p.scale
	t.check(p.position.x >= 0.0 and p.position.y >= 0.0 and end.x <= screen.x + 0.5 and end.y <= screen.y + 0.5,
		"all of it is on the screen %s (%s at %.2f on %s)" % [when, str(need), p.scale.x, str(screen)])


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
