class_name CraftPanel
extends PanelContainer
## Workpiece screen (E on a workpiece). Choose what to make; for pattern
## recipes, place the outline (move, turn, flip) before the first strike, then
## click (or hold the mouse on) cells along the edge to knock or carve them
## away until only the outline is left. Flaws and per-cell risk are drawn on
## the grid, and the quality the piece would have now is broken down beside
## it. 1-6 changes the held tool. Steps and repair recipes are worked in the
## world (hold LMB on the workpiece), so choosing one closes the panel.
## Every change goes through GameAuthority.

signal finished
signal guide_requested(page: String)

const RISK_AMBER := 0.05   # chance a strike costs part of the outline
const RISK_RED := 0.20
const ORIENT_BUTTONS := [["left", "Left", "Move the outline one cell left"], ["right", "Right", "Move the outline one cell right"],
	["up", "Up", "Move the outline one cell up"], ["down", "Down", "Move the outline one cell down"],
	["turn", "Turn", "Turn the outline a quarter turn"], ["flip", "Flip", "Mirror the outline left to right"],
	["flip_v", "Flip vert.", "Mirror the outline top to bottom"]]

var authority: GameAuthority
var pid := 1
var wp_id := -1
var _title: Label
var _recipes: VBoxContainer
var _place_row: HBoxContainer
var _place_btns := {}
var _grid: CraftGrid
var _cell_info: Label
var _legend: Label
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
	hint.text = "Place the outline first (buttons above the grid)  ·  Click cells on the edge to remove them (hold to keep going)  ·  Keep the outline  ·  1-6 changes the held tool  ·  E / Esc closes"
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
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	cols.add_child(mid)
	_place_row = HBoxContainer.new()
	_place_row.add_theme_constant_override("separation", 4)
	mid.add_child(_place_row)
	var pl := Label.new()
	pl.text = "Outline:"
	_place_row.add_child(pl)
	for b in ORIENT_BUTTONS:
		var btn := Button.new()
		btn.text = b[1]
		btn.tooltip_text = b[2] + " (only before the first strike)."
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(_on_orient.bind(b[0]))
		_place_row.add_child(btn)
		_place_btns[b[0]] = btn
	_grid = CraftGrid.new()
	_grid.panel = self
	mid.add_child(_grid)
	_cell_info = Label.new()
	_cell_info.add_theme_font_size_override("font_size", 12)
	_cell_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cell_info.custom_minimum_size = Vector2(260, 34)
	mid.add_child(_cell_info)
	_legend = Label.new()
	_legend.text = "Gold border: the outline to keep.  Dark cracks: flaws.\nAmber / red tint: a fracture there could cost part of the outline."
	_legend.add_theme_font_size_override("font_size", 11)
	_legend.modulate = Color(1, 1, 1, 0.6)
	mid.add_child(_legend)
	_info = Label.new()
	_info.custom_minimum_size = Vector2(320, 0)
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


## Skill level for the work on the bench (the recipe's kind).
func skill() -> float:
	return authority.skill_level(pid, Skills.kind_of(Crafting.recipe_of(workpiece())))


func refresh() -> void:
	var e := workpiece()
	if e.is_empty():
		return
	_title.text = "Workpiece: %s" % ItemDefs.item_name(e["src"]["item"])
	for c in _recipes.get_children():
		c.queue_free()
	var started := Crafting.started(e)
	var worn := Durability.fraction(e["src"]) < 0.999
	for rid in GameData.recipes_for_input(e["src"]["item"]):
		var r := GameData.recipe(rid)
		var b := Button.new()
		b.text = ("> " if e["recipe"] == rid else "   ") + r["name"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = (started and e["recipe"] != rid) or (r["kind"] == "repair" and not worn)
		var first: Dictionary = r if r["kind"] == "pattern" else Crafting.stages(r)[0]
		b.tooltip_text = "%s  ·  %s" % ["knapping/carving grid" if r["kind"] == "pattern" else "%d steps, first: %s" % [
			Crafting.stages(r).size(), str(first["verb"]).to_lower()], Crafting.tool_word(first)]
		if r["kind"] == "repair" and not worn:
			b.tooltip_text = "Still sharp: nothing to re-edge yet."
		b.pressed.connect(_on_choose.bind(rid))
		_recipes.add_child(b)
	_take.text = "Abandon it" if started else "Pick it back up"
	var r2 := Crafting.recipe_of(e)
	var pattern: bool = r2.get("kind", "") == "pattern"
	_grid.visible = pattern
	_cell_info.visible = pattern
	_legend.visible = pattern
	_place_row.visible = pattern and not started
	if _place_row.visible:
		for op in _place_btns:
			(_place_btns[op] as Button).disabled = not Crafting.can_orient(e, op)
	_grid.update_size(e)
	_grid.queue_redraw()
	_update_cell_info()
	var lines := Crafting.describe(e)
	var ht := authority.held_tool(pid)
	lines.append("")
	lines.append("Holding: %s" % ToolDefs.label(ht[0]))
	if r2.is_empty():
		lines.append("Choose what to make from the list on the left.")
		_info.text = "\n".join(lines)
		return
	var work: Dictionary = r2 if pattern else Crafting.current_stage(e)
	if Crafting.tool_ok(work, ht[0]):
		lines.append("%.2f s per %s" % [Crafting.strike_seconds(work, ht[0], ht[1]), "strike" if pattern else "swing"])
	else:
		lines.append("Select %s on the hotbar (1-6)." % Crafting.tool_word(work))
	var kind := Skills.kind_of(r2)
	lines.append("Skill: " + Skills.summary(kind, skill()))
	var body := authority.craft_mods(pid)
	if not pattern:
		lines.append("Close this and hold LMB on the workpiece to work it.")
	else:
		lines.append("")
		lines.append_array(quality_lines(e, ht, body))
	if not body.is_empty():
		lines.append("Your state (%s) costs x%.2f quality. Rest, eat, drink and warm up to work better." % [
			authority.body_summary(pid), float(body[0])])
	_info.text = "\n".join(lines)


## "If finished now" with what pushes the quality up or down.
func quality_lines(e: Dictionary, ht: Array, body: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var pv := Crafting.preview(e, ht[0], ht[1], body, skill())
	if pv.is_empty():
		return out
	out.append("If finished now: %s" % Inventory.label(pv["stack"]))
	out.append("   From the stock: %d" % roundi(float(pv["base"])))
	for l in pv.get("lines", []):
		if absf(float(l[1]) - 1.0) >= 0.005:
			out.append("   %s: x%.2f" % [l[0], float(l[1])])
	out.append("   All together: x%.2f%s" % [float(pv["mod"]), "" if not pv["limited"] else
		", held at the stage's limit of %d" % int(pv["ceiling"])])
	return out


## Hover text: what a strike on this cell risks.
func _update_cell_info() -> void:
	var e := workpiece()
	var i := _grid.hover
	if e.is_empty() or not _grid.visible:
		return
	if i < 0 or i >= (e.get("grid", "") as String).length():
		_cell_info.text = "Hover over a cell to see what striking it risks."
		return
	var w := int(e["w"])
	var bits := PackedStringArray()
	if Crafting.is_flaw(e, i):
		bits.append("A flaw" + (" inside the outline: it lowers the quality if it stays." if Crafting.outline(e, i % w, i / w) == "#" else "."))
	var why := Crafting.refuse_strike(e, i)
	if why != "":
		bits.append(why)
		_cell_info.text = " ".join(bits)
		return
	var ht := authority.held_tool(pid)
	var rk := Crafting.strike_risk(e, i, ht[1], skill())
	if rk["mistake"]:
		bits.append("Part of the outline: striking it is a mistake.")
	if float(rk["fracture"]) > 0.0:
		bits.append("Fracture chance %d%%; %d%% that it takes part of the outline." % [roundi(100.0 * float(rk["fracture"])), roundi(100.0 * float(rk["outline"]))])
	elif not rk["mistake"]:
		bits.append("Safe to remove.")
	_cell_info.text = " ".join(bits)


func _on_choose(rid: String) -> void:
	var res := authority.request_craft_choose(pid, wp_id, rid)
	if res.get("ok", false) and Crafting.is_steps(GameData.recipe(rid)):
		finished.emit()
		return
	refresh()
	size = get_combined_minimum_size()


func _on_orient(op: String) -> void:
	authority.request_craft_orient(pid, wp_id, op)
	refresh()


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
## marked, cells that must go shaded and tinted by risk, flaws drawn as
## cracks, removed cells empty.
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

	func _set_hover(h: int) -> void:
		if h != hover:
			hover = h
			queue_redraw()
			panel._update_cell_info()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			_set_hover(_cell_at(event.position))
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			held = event.pressed
			if event.pressed:
				_set_hover(_cell_at(event.position))
				panel.strike(hover)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			held = false
			_set_hover(-1)

	func _draw() -> void:
		var e := panel.workpiece()
		var r := Crafting.recipe_of(e)
		if e.is_empty() or r.is_empty() or r["kind"] != "pattern":
			return
		var col := EntityViews.item_color(e["src"])
		var w := int(e["w"])
		var tool_q: float = panel.authority.held_tool(panel.pid)[1]
		var lv := panel.skill()
		var flaws := Crafting.flaws_present(e)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.03, 0.6))
		for y in int(e["h"]):
			for x in w:
				var i := y * w + x
				var rect := Rect2(x * CELL + 1, y * CELL + 1, CELL - 2, CELL - 2)
				var c := Crafting.cell(e, x, y)
				var keep := Crafting.outline(e, x, y) == "#"
				if c == "#":
					var fill := col if keep else col.darkened(0.45)
					draw_rect(rect, fill)
					if not keep:
						if Crafting.on_edge(e, x, y):
							var risk := float(Crafting.strike_risk(e, i, tool_q, lv)["outline"])
							if risk >= CraftPanel.RISK_RED:
								draw_rect(rect, Color(1.0, 0.12, 0.08, 0.45))
							elif risk >= CraftPanel.RISK_AMBER:
								draw_rect(rect, Color(1.0, 0.62, 0.1, 0.35))
						draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), Color(0.9, 0.3, 0.2, 0.7), 2.0)
						draw_line(Vector2(rect.end.x - 6, rect.position.y + 6), Vector2(rect.position.x + 6, rect.end.y - 6), Color(0.9, 0.3, 0.2, 0.7), 2.0)
					if flaws.has(i):
						_draw_flaw(rect)
				elif keep:
					draw_rect(rect, Color(0.9, 0.2, 0.15, 0.35))   # a mistake: outline lost
				if keep:
					draw_rect(rect, Color(1, 0.92, 0.55, 0.9), false, 2.0)
				if i == hover and c == "#":
					var ok := Crafting.on_edge(e, x, y)
					draw_rect(rect.grow(1), Color(1, 1, 1, 0.95) if ok else Color(1, 1, 1, 0.25), false, 2.0)

	## A dark crack across the cell, so flaws read at a glance.
	func _draw_flaw(rect: Rect2) -> void:
		var k := Color(0.06, 0.05, 0.04, 0.95)
		var p := rect.position
		var s := rect.size
		var pts := PackedVector2Array([p + Vector2(s.x * 0.2, s.y * 0.15), p + Vector2(s.x * 0.45, s.y * 0.42),
			p + Vector2(s.x * 0.38, s.y * 0.6), p + Vector2(s.x * 0.75, s.y * 0.88)])
		draw_polyline(pts, k, 3.0)
		draw_line(p + Vector2(s.x * 0.45, s.y * 0.42), p + Vector2(s.x * 0.8, s.y * 0.3), k, 2.0)
