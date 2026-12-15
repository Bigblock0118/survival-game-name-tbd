class_name CraftPanel
extends PanelContainer
## Workpiece screen (E on a workpiece). Choose what to make; for pattern
## recipes, click (or hold the mouse on) cells along the edge to knock or
## carve them away until only the outline is left. 1-6 changes the held tool.
## Steps recipes are worked in the world (hold LMB on the workpiece), so
## choosing one closes the panel. Every change goes through GameAuthority.

signal finished
signal guide_requested(page: String)

var authority: GameAuthority
var pid := 1
var wp_id := -1
var _title: Label
var _recipes: VBoxContainer
var _grid: CraftGrid
var _info: Label
var _take: Button
var _cooldown := 0.0


func setup(a: GameAuthority) -> void:
	authority = a
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.94)))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	outer.add_child(_title)
	var hint := Label.new()
	hint.text = "Click cells on the edge to remove them (hold to keep going)  ·  Keep the outline  ·  1-6 changes the held tool  ·  E / Esc closes"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	outer.add_child(hint)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	outer.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(240, 0)
	cols.add_child(left)
	var cap := Label.new()
	cap.text = "Make"
	left.add_child(cap)
	_recipes = VBoxContainer.new()
	left.add_child(_recipes)
	_take = Button.new()
	_take.pressed.connect(_on_take)
	left.add_child(_take)
	var guide := Button.new()
	guide.text = "Field guide for this (G)"
	guide.tooltip_text = "How this recipe works, what it needs and what it leads to."
	guide.pressed.connect(func(): guide_requested.emit(guide_page()))
	left.add_child(guide)
	_grid = CraftGrid.new()
	_grid.panel = self
	cols.add_child(_grid)
	_info = Label.new()
	_info.custom_minimum_size = Vector2(300, 0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cols.add_child(_info)
	authority.entities.entity_changed.connect(func(id): if id == wp_id and visible: refresh())
	authority.entities.entity_removed.connect(func(id): if id == wp_id and visible: finished.emit())
	authority.inventory_changed.connect(func(_p): if visible: refresh())
	visible = false


func open_on(id: int) -> void:
	wp_id = id
	_cooldown = 0.0
	refresh()
	visible = true
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()


func open() -> void:
	open_on(wp_id)


func close() -> void:
	visible = false
	_grid.held = false


## The guide page for what's on the bench: the chosen recipe, or the stock.
func guide_page() -> String:
	var e := workpiece()
	if e.is_empty():
		return ""
	var rid: String = e.get("recipe", "")
	return "recipe:" + rid if rid != "" else "item:" + str(e["src"]["item"])


func workpiece() -> Dictionary:
	return authority.entities.get_entity(wp_id)


func refresh() -> void:
	var e := workpiece()
	if e.is_empty():
		return
	_title.text = "Workpiece: %s" % ItemDefs.item_name(e["src"]["item"])
	for c in _recipes.get_children():
		c.queue_free()
	var started := Crafting.started(e)
	for rid in GameData.recipes_for_input(e["src"]["item"]):
		var r := GameData.recipe(rid)
		var b := Button.new()
		b.text = ("> " if e["recipe"] == rid else "   ") + r["name"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = started and e["recipe"] != rid
		b.tooltip_text = "%s  ·  %s" % ["knapping/carving grid" if r["kind"] == "pattern" else r.get("verb", "steps"), Crafting.tool_word(r)]
		b.pressed.connect(_on_choose.bind(rid))
		_recipes.add_child(b)
	_take.text = "Abandon it" if started else "Pick it back up"
	_grid.visible = Crafting.recipe_of(e).get("kind", "") == "pattern"
	_grid.update_size(e)
	_grid.queue_redraw()
	var lines := Crafting.describe(e)
	var ht := authority.held_tool(pid)
	var r2 := Crafting.recipe_of(e)
	lines.append("")
	lines.append("Holding: %s" % ToolDefs.label(ht[0]))
	if r2.is_empty():
		lines.append("Choose what to make from the list on the left.")
	else:
		if Crafting.tool_ok(r2, ht[0]):
			lines.append("%.2f s per %s" % [Crafting.strike_seconds(r2, ht[0], ht[1]), "strike" if r2["kind"] == "pattern" else "swing"])
		else:
			lines.append("Select %s on the hotbar (1-6)." % Crafting.tool_word(r2))
		if r2["kind"] == "steps":
			lines.append("Close this and hold LMB on the workpiece to work it.")
		else:
			var body := authority.craft_mods(pid)
			var preview := Crafting.output_stack(e, {}, ht[0], ht[1], body)
			lines.append("If finished now: %s" % Inventory.label(preview))
			if not body.is_empty():
				lines.append("Your state (%s) costs x%.2f quality. Rest, eat, drink and warm up to work better." % [
					authority.body_summary(pid), float(body[0])])
	_info.text = "\n".join(lines)


func _on_choose(rid: String) -> void:
	var res := authority.request_craft_choose(pid, wp_id, rid)
	if res.get("ok", false) and GameData.recipe(rid)["kind"] == "steps":
		finished.emit()
		return
	refresh()
	size = get_combined_minimum_size()


func _on_take() -> void:
	authority.request_craft_take_back(pid, wp_id)


func _process(delta: float) -> void:
	if not visible:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if _grid.held and _cooldown <= 0.0 and _grid.hover >= 0:
		strike(_grid.hover)


func strike(cell: int) -> void:
	var e := workpiece()
	if e.is_empty() or _cooldown > 0.0:
		return
	if Crafting.refuse_strike(e, cell) != "":
		return
	var r := Crafting.recipe_of(e)
	var ht := authority.held_tool(pid)
	var res := authority.request_craft_strike(pid, wp_id, cell)
	if res.get("reason", "") == "rate":
		_cooldown = 0.05
		return
	_cooldown = Crafting.strike_seconds(r, ht[0], ht[1]) if res.get("ok", false) else 0.4


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var inv := authority.inventory(pid)
	if event.keycode >= KEY_1 and event.keycode - KEY_1 < Inventory.hotbar_size(inv):
		authority.request_select(pid, event.keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_E:
		finished.emit()
		get_viewport().set_input_as_handled()


## The grid itself: present cells in the stock's colour, the outline to keep
## marked, cells that must go shaded, removed cells empty.
class CraftGrid extends Control:
	const CELL := 34
	var panel: CraftPanel
	var hover := -1
	var held := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func update_size(e: Dictionary) -> void:
		custom_minimum_size = Vector2(maxi(1, int(e.get("w", 1))) * CELL, maxi(1, int(e.get("h", 1))) * CELL)

	func _cell_at(p: Vector2) -> int:
		var e := panel.workpiece()
		if e.is_empty() or int(e.get("w", 0)) == 0:
			return -1
		var x := int(p.x / CELL)
		var y := int(p.y / CELL)
		if x < 0 or y < 0 or x >= int(e["w"]) or y >= int(e["h"]):
			return -1
		return y * int(e["w"]) + x

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var h := _cell_at(event.position)
			if h != hover:
				hover = h
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			held = event.pressed
			if event.pressed:
				hover = _cell_at(event.position)
				panel.strike(hover)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			hover = -1
			held = false
			queue_redraw()

	func _draw() -> void:
		var e := panel.workpiece()
		var r := Crafting.recipe_of(e)
		if e.is_empty() or r.is_empty() or r["kind"] != "pattern":
			return
		var col := EntityViews.item_color(e["src"])
		var w := int(e["w"])
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.03, 0.6))
		for y in int(e["h"]):
			for x in w:
				var rect := Rect2(x * CELL + 1, y * CELL + 1, CELL - 2, CELL - 2)
				var c := Crafting.cell(e, x, y)
				var keep := Crafting.outline(r, x, y) == "#"
				if c == "#":
					var fill := col if keep else col.darkened(0.45)
					draw_rect(rect, fill)
					if not keep:
						draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), Color(0.9, 0.3, 0.2, 0.7), 2.0)
						draw_line(Vector2(rect.end.x - 6, rect.position.y + 6), Vector2(rect.position.x + 6, rect.end.y - 6), Color(0.9, 0.3, 0.2, 0.7), 2.0)
				elif keep:
					draw_rect(rect, Color(0.9, 0.2, 0.15, 0.35))   # a mistake: outline lost
				if keep:
					draw_rect(rect, Color(1, 0.92, 0.55, 0.9), false, 2.0)
				if y * w + x == hover and c == "#":
					var ok := Crafting.on_edge(e, x, y)
					draw_rect(rect.grow(1), Color(1, 1, 1, 0.95) if ok else Color(1, 1, 1, 0.25), false, 2.0)
