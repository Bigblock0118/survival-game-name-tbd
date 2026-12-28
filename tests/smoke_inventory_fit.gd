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
	var at := p.position
	p._on_hover("hotbar:0")
	p._fit()
	end = p.position + p.get_combined_minimum_size()
	t.check(end.y <= screen.y and p.position == at,
		"hovering a tool doesn't push it off the screen or move it (%s)" % str(end))
	# A smaller window: it stays inside, and the rest is there to scroll to.
	t.get_root().size = Vector2i(1280, 720)
	p._place()
	screen = p.get_viewport_rect().size
	end = p.position + p.get_combined_minimum_size()
	t.check(p.position.x >= 0.0 and p.position.y >= 0.0 and end.x <= screen.x and end.y <= screen.y,
		"a smaller window keeps it on the screen (%s on %s)" % [str(end), str(screen)])
	var need: Vector2 = p._scroll.body.get_combined_minimum_size()
	t.check(need.x > p._scroll.custom_minimum_size.x and need.y > p._scroll.custom_minimum_size.y,
		"and what doesn't show is there to scroll to")
	inv["hotbar"][0] = held
	p.close()
	p.free()
	t.get_root().size = window
