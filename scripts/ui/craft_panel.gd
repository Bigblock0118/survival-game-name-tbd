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
## A strike, cut, assembly step or crossing went through: main plays the
## held tool's motion behind the panel (ActionMotions; Block, question 177).
signal worked(motion: String, seconds: float)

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
var _recipe_scroll: ScrollContainer
var _place_row: HBoxContainer
var _place_btns := {}
var _grid: CraftGrid
var _cell_info: Label
var _legend: Label
var _info: Label
var _take: Button
var _filter: LineEdit
var _show_all := false   # list every recipe, not just what the held tool starts
var _cooldown := 0.0


const LEGEND_PATTERN := "Dashed gold line: the outline to keep; shaded stock outside it comes off.  Dark cracks: flaws.\nAmber / red tint: a fracture there could cost part of the outline."
const LEGEND_WEAVE := "Left click: weft over the crossing.  Right click: under.  Work the lit row.\nFaint marks show the pattern; red: a wrong crossing."
const LEGEND_COIL := "Build from the base up.  Left click a cell in the lit row: lay that coil out to it.  Right click: smooth it into the coil below.\nDashed line: the wall's outline.  Red: an uneven coil.  A dark line: a weak seam, still to smooth in."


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
	hint.text = "Place the outline first (buttons above the grid)  ·  Click cells on the edge to remove them (hold to keep going), here or on the piece itself after closing  ·  Keep the outline  ·  1-6 changes the held tool  ·  E / Esc closes"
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
	# A few letters filter a long list (CraftChoices; Block, 2026-12-19).
	_filter = LineEdit.new()
	_filter.placeholder_text = "Type to filter..."
	_filter.clear_button_enabled = true
	_filter.add_theme_font_size_override("font_size", 12)
	_filter.text_changed.connect(func(_t): _fill_list(); _fit())
	left.add_child(_filter)
	# A stick has 20-odd recipes: the list scrolls when the panel would
	# otherwise be taller than the window (Kyle, 2026-12-18; see _fit()).
	_recipe_scroll = ScrollContainer.new()
	_recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(_recipe_scroll)
	_recipes = VBoxContainer.new()
	_recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_scroll.add_child(_recipes)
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
	_legend.text = LEGEND_PATTERN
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
	_show_all = false
	_filter.text = ""
	refresh()
	visible = true
	_fit()


const FIT_MARGIN := 16.0
const MIN_LIST_H := 120.0


## Size the panel to its content and centre it, but never taller than the
## window: the recipe list gives up height and scrolls instead, so the grid
## and the title stay on screen.
func _fit() -> void:
	var vp := get_viewport_rect().size
	var list_h := _recipes.get_combined_minimum_size().y
	_recipe_scroll.custom_minimum_size.y = list_h
	var excess := get_combined_minimum_size().y - (vp.y - 2.0 * FIT_MARGIN)
	if excess > 0.0:
		_recipe_scroll.custom_minimum_size.y = maxf(MIN_LIST_H, list_h - excess)
	reset_size()
	position = ((vp - size) * 0.5).round()
	position.y = maxf(position.y, FIT_MARGIN) if size.y <= vp.y else 0.0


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
	_fill_list()
	var started := Crafting.started(e)
	_take.text = "Abandon it" if started else "Pick it back up"
	var r2 := Crafting.recipe_of(e)
	var weave := Weaving.is_weave(r2)
	var coil := Coiling.is_coil(r2)
	var pattern: bool = r2.get("kind", "") == "pattern" or weave or coil
	_grid.visible = pattern
	_cell_info.visible = pattern
	_legend.visible = pattern
	_legend.text = LEGEND_COIL if coil else (LEGEND_WEAVE if weave else LEGEND_PATTERN)
	_place_row.visible = pattern and not weave and not coil and not started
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
		lines.append("%.2f s per %s" % [Crafting.strike_seconds(work, ht[0], ht[1]), "coil" if coil else ("crossing" if weave else ("strike" if pattern else "swing"))])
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


## The recipe list (CraftChoices): what the held tool starts and can be made
## now first, headings on a long list, what's missing greyed at the bottom,
## a row to show the rest, and the typed filter.
func _fill_list() -> void:
	var e := workpiece()
	for c in _recipes.get_children():
		_recipes.remove_child(c)   # so the list's size is the new rows only
		c.queue_free()
	if e.is_empty():
		return
	var all := CraftChoices.entries(authority, pid, e)
	_filter.visible = CraftChoices.wants_filter(all)
	var vis := CraftChoices.visible_entries(all, authority.held_tool(pid)[0], _filter.text if _filter.visible else "", _show_all)
	for row in vis["rows"]:
		if row.has("heading"):
			var hl := Label.new()
			hl.text = str(row["heading"])
			hl.add_theme_font_size_override("font_size", 12)
			hl.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45, 0.9))
			hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_recipes.add_child(hl)
			continue
		_recipes.add_child(_recipe_button(e, row))
		var sub := ""
		if not bool(row["ready"]):
			sub = "Needs " + str(row["why"])
		else:
			sub = GuideBook.leads_to(str(row["rid"]))   # one quiet line of what it opens up (Block, M6 playtest)
		if sub != "":
			var ll := Label.new()
			ll.text = "      " + sub
			ll.add_theme_font_size_override("font_size", 11)
			ll.modulate = Color(1, 0.75, 0.6, 0.7) if not bool(row["ready"]) else Color(1, 1, 1, 0.55)
			ll.clip_text = true
			ll.custom_minimum_size = Vector2(240, 0)
			ll.tooltip_text = sub
			ll.mouse_filter = Control.MOUSE_FILTER_PASS
			_recipes.add_child(ll)
	if int(vis["hidden"]) > 0 or _show_all:
		var more := Button.new()
		more.flat = true
		more.alignment = HORIZONTAL_ALIGNMENT_LEFT
		more.add_theme_font_size_override("font_size", 12)
		more.text = "Show %d more (other tools)" % int(vis["hidden"]) if not _show_all else "Show only what the %s starts" % ToolDefs.label(authority.held_tool(pid)[0]).to_lower()
		more.pressed.connect(func(): _show_all = not _show_all; _fill_list(); _fit())
		_recipes.add_child(more)


func _recipe_button(e: Dictionary, row: Dictionary) -> Button:
	var rid := str(row["rid"])
	var r := GameData.recipe(rid)
	var b := Button.new()
	b.text = ("> " if bool(row["chosen"]) else "   ") + str(row["name"])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = bool(row["locked"]) or (r["kind"] == "repair" and Durability.fraction(e["src"]) >= 0.999)
	if not bool(row["ready"]):
		b.modulate = Color(1, 1, 1, 0.5)   # greyed: still choosable, to fetch what's missing as you work
	var first: Dictionary = r if r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil" else Crafting.stages(r)[0]
	b.tooltip_text = "%s  ·  %s" % ["knapping/carving grid" if r["kind"] == "pattern" else "%d steps, first: %s" % [
		Crafting.stages(r).size(), str(first["verb"]).to_lower()], Crafting.tool_word(first)]
	if r["kind"] == "weave":
		b.tooltip_text = "weaving grid: %d crossings, left click over, right click under" % Weaving.total(r)
	if r["kind"] == "coil":
		b.tooltip_text = "coil building: %d coils, left click lays each, right click smooths it in" % Coiling.total(r)
	if not bool(row["ready"]):
		b.tooltip_text += "\nNeeds " + str(row["why"])
	b.pressed.connect(_on_choose.bind(rid))
	return b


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
	if Coiling.is_coil(Crafting.recipe_of(e)):
		_cell_info.text = Coiling.hover_text(e, i) if i >= 0 else "Hover over a cell in the lit row to see the coil it would lay."
		return
	if i < 0 or i >= (e.get("grid", "") as String).length():
		_cell_info.text = "Hover over a cell to see what striking it risks."
		return
	if Weaving.is_weave(Crafting.recipe_of(e)):
		var wy := Weaving.refuse(e, i)
		_cell_info.text = wy if wy != "" else "The pattern takes the weft %s here: %s click." % [
			"over" if Weaving.target(Crafting.recipe_of(e), e, i) == "X" else "under",
			"left" if Weaving.target(Crafting.recipe_of(e), e, i) == "X" else "right"]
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
	var rk := Crafting.strike_risk(e, i, ht[1], skill(), ht[0])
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
	if not _grid.chips.is_empty():
		_grid.chips = CraftLook.step_chips(_grid.chips, delta)
		_grid.queue_redraw()
	if _grid.held and _cooldown <= 0.0 and _grid.hover >= 0 and not Weaving.is_weave(Crafting.recipe_of(workpiece())) \
			and not Coiling.is_coil(Crafting.recipe_of(workpiece())):
		strike(_grid.hover)


## Weaving: one crossing over (left click) or under (right click).
func weave(cell: int, over: bool) -> void:
	var e := workpiece()
	if e.is_empty() or _cooldown > 0.0:
		return
	var r := Crafting.recipe_of(e)
	if (Coiling.refuse(e, cell, over) if Coiling.is_coil(r) else Weaving.refuse(e, cell)) != "":
		if Coiling.is_coil(r):
			_cell_info.text = Coiling.refuse(e, cell, over)
		return
	var ht := authority.held_tool(pid)
	var res := authority.request_craft_weave(pid, wp_id, cell, over)
	if res.get("reason", "") == "rate":
		_cooldown = 0.05
		return
	_cooldown = Crafting.strike_seconds(r, ht[0], ht[1]) if res.get("ok", false) else 0.4
	if res.get("ok", false):
		worked.emit(ActionMotions.pick("hands", "gather"), _cooldown)
	refresh()


func strike(cell: int) -> void:
	var e := workpiece()
	if e.is_empty() or _cooldown > 0.0:
		return
	if Weaving.is_weave(Crafting.recipe_of(e)) or Coiling.is_coil(Crafting.recipe_of(e)):
		weave(cell, true)
		return
	if Crafting.refuse_strike(e, cell) != "":
		return
	var r := Crafting.recipe_of(e)
	var ht := authority.held_tool(pid)
	var res := authority.request_craft_strike(pid, wp_id, cell)
	if res.get("reason", "") == "rate":
		_cooldown = 0.05
		return
	if res.get("ok", false):
		_grid.chips.append_array(CraftLook.make_chips(e, cell, CraftGrid.CELL))
	_cooldown = Crafting.strike_seconds(r, ht[0], ht[1]) if res.get("ok", false) else 0.4
	if res.get("ok", false) or res.get("pending", false):
		worked.emit(ActionMotions.pick(str(ht[0]), "swing"), _cooldown)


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
	var chips := []   # flying chips or shavings (CraftLook), looks only
	var _tex := {}    # stock art by kind ("stone", "wood")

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
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed \
				and (Weaving.is_weave(Crafting.recipe_of(panel.workpiece())) or Coiling.is_coil(Crafting.recipe_of(panel.workpiece()))):
			_set_hover(_cell_at(event.position))
			panel.weave(hover, false)
			accept_event()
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
		if Weaving.is_weave(r):
			_draw_weave(e, r)
			return
		if Coiling.is_coil(r):
			_draw_coil(e, r)
			return
		if e.is_empty() or r.is_empty() or r["kind"] != "pattern":
			return
		var w := int(e["w"])
		var held: Array = panel.authority.held_tool(panel.pid)
		var tool_q: float = held[1]
		var tool_id: String = held[0]
		var lv := panel.skill()
		var flaws := Crafting.flaws_present(e)
		var bg := Color(0.05, 0.045, 0.04, 0.92)
		draw_rect(Rect2(0, 0, w * CELL, int(e["h"]) * CELL), bg)
		# The stock in its own material (CraftLook), then what to do with it.
		var kind := CraftLook.kind_of(e)
		if not _tex.has(kind):
			_tex[kind] = CraftLook.texture(kind)
		CraftLook.draw_stock(self, e, CELL, bg, _tex[kind])
		for y in int(e["h"]):
			for x in w:
				var i := y * w + x
				var rect := Rect2(x * CELL, y * CELL, CELL, CELL)
				var c := Crafting.cell(e, x, y)
				var keep := Crafting.outline(e, x, y) == "#"
				if c == "#":
					if not keep:
						draw_rect(rect, Color(0, 0, 0, 0.30))   # waste: to come off
						if Crafting.on_edge(e, x, y):
							var risk := float(Crafting.strike_risk(e, i, tool_q, lv, tool_id)["outline"])
							# Risk as a lit rim, so the stock still shows.
							if risk >= CraftPanel.RISK_RED:
								draw_rect(rect.grow(-3), Color(1.0, 0.15, 0.08, 0.18))
								draw_rect(rect.grow(-3), Color(1.0, 0.2, 0.1, 0.9), false, 2.0)
							elif risk >= CraftPanel.RISK_AMBER:
								draw_rect(rect.grow(-3), Color(1.0, 0.62, 0.1, 0.14))
								draw_rect(rect.grow(-3), Color(1.0, 0.68, 0.15, 0.85), false, 2.0)
					if flaws.has(i):
						_draw_flaw(rect.grow(-1))
				elif keep:
					draw_rect(rect.grow(-1), Color(0.9, 0.2, 0.15, 0.30))   # a mistake: outline lost
		CraftLook.draw_outline(self, e, CELL)
		if hover >= 0 and hover < w * int(e["h"]):
			var hx := hover % w
			var hy := hover / w
			if Crafting.cell(e, hx, hy) == "#":
				var ok := Crafting.on_edge(e, hx, hy)
				draw_rect(Rect2(hx * CELL, hy * CELL, CELL, CELL).grow(-1), Color(1, 1, 1, 0.95) if ok else Color(1, 1, 1, 0.25), false, 2.0)
		CraftLook.draw_chips(self, chips, kind == "stone")

	## Weaving: warp stakes run down, the weft across. A woven crossing shows
	## which strand lies on top; the lit row is the one to work; the pattern
	## shows faintly where nothing is woven yet; wrong crossings are red.
	func _draw_weave(e: Dictionary, r: Dictionary) -> void:
		var col := EntityViews.item_color(e["src"])
		var w := int(e["w"])
		var row := Weaving.current_row(e)
		var woven: String = e.get("woven", "")
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.03, 0.6))
		if row >= 0:
			draw_rect(Rect2(0, row * CELL, w * CELL, CELL), Color(1, 0.92, 0.55, 0.12))
		for y in int(e["h"]):
			for x in w:
				var i := y * w + x
				var rect := Rect2(x * CELL + 1, y * CELL + 1, CELL - 2, CELL - 2)
				var c := rect.get_center()
				var warp := Rect2(c.x - 4, rect.position.y, 8, rect.size.y)
				var weft := Rect2(rect.position.x, c.y - 5, rect.size.x, 10)
				var ch := woven[i] if i < woven.length() else " "
				if ch == " ":
					draw_rect(warp, col.darkened(0.35))
					var t := Weaving.target(r, e, i)
					draw_string(ThemeDB.fallback_font, rect.position + Vector2(4, 13), "over" if t == "X" else "under",
						HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.35 if y == row else 0.15))
				else:
					var over := ch.to_upper() == "X"
					if over:
						draw_rect(warp, col.darkened(0.35))
						draw_rect(weft, col)
					else:
						draw_rect(weft, col.darkened(0.15))
						draw_rect(warp, col.darkened(0.35))
					if ch != ch.to_upper():
						draw_rect(rect, Color(0.9, 0.2, 0.15, 0.4))
				if i == hover and ch == " " and y == row:
					draw_rect(rect.grow(1), Color(1, 1, 1, 0.95), false, 2.0)

	## Coil building: the wall's outline dashed, each laid coil a rounded roll
	## of clay across the row (red cells where it is off the outline), a dark
	## line under a coil not yet smoothed in, the row to build lit, and a ghost
	## of the coil the hovered cell would lay.
	func _draw_coil(e: Dictionary, r: Dictionary) -> void:
		var col := EntityViews.item_color(e["src"])
		var w := int(e["w"])
		var h := int(e["h"])
		var mid := w / 2
		var laid: Array = e.get("laid", [])
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.045, 0.04, 0.85))
		var n := laid.size()
		if n < h:
			var ry := Coiling.row_of(e, n)
			draw_rect(Rect2(0, ry * CELL, w * CELL, CELL), Color(1, 0.92, 0.55, 0.1))
		for k in h:   # the outline, as dashed edges of each row's target
			var y := Coiling.row_of(e, k)
			var half := Coiling.target_half(r, k)
			for x in [mid - half, mid + half - 1]:
				var rect := Rect2(x * CELL + 2, y * CELL + 2, CELL - 4, CELL - 4)
				for d in 4:
					draw_line(rect.position + Vector2(d * 8, 0), rect.position + Vector2(d * 8 + 4, 0), Color(0.95, 0.8, 0.35, 0.7), 1.5)
					draw_line(rect.position + Vector2(d * 8, rect.size.y), rect.position + Vector2(d * 8 + 4, rect.size.y), Color(0.95, 0.8, 0.35, 0.7), 1.5)
		for k in n:
			var y := Coiling.row_of(e, k)
			var half := int(laid[k])
			var want := Coiling.target_half(r, k)
			var roll := Rect2((mid - half) * CELL + 2, y * CELL + 5, half * 2 * CELL - 4, CELL - 10)
			draw_rect(roll, col)
			draw_rect(Rect2(roll.position, Vector2(roll.size.x, roll.size.y * 0.35)), col.lightened(0.15))
			draw_rect(Rect2(roll.position + Vector2(0, roll.size.y * 0.75), Vector2(roll.size.x, roll.size.y * 0.25)), col.darkened(0.2))
			if half != want:
				for x in range(mini(half, want), maxi(half, want)):
					for sx in [mid + x, mid - x - 1]:
						draw_rect(Rect2(sx * CELL + 1, y * CELL + 1, CELL - 2, CELL - 2), Color(0.9, 0.2, 0.15, 0.4))
			if Coiling.needs_join(e, k):
				draw_line(Vector2(roll.position.x, y * CELL + CELL - 2), Vector2(roll.end.x, y * CELL + CELL - 2), Color(0.08, 0.05, 0.04, 0.95), 3.0)
		if hover >= 0 and n < h and Coiling.refuse(e, hover, true) == "":
			var gh := Coiling.half_at(e, hover)
			var gy := Coiling.row_of(e, n)
			draw_rect(Rect2((mid - gh) * CELL + 2, gy * CELL + 5, gh * 2 * CELL - 4, CELL - 10), Color(col, 0.45))
			draw_rect(Rect2((mid - gh) * CELL + 2, gy * CELL + 5, gh * 2 * CELL - 4, CELL - 10), Color(1, 1, 1, 0.9), false, 2.0)

	## A dark crack across the cell, so flaws read at a glance.
	func _draw_flaw(rect: Rect2) -> void:
		# A hairline crack in the stone, with a pale lip along one side.
		var k := Color(0.05, 0.04, 0.035, 0.9)
		var lip := Color(1, 1, 1, 0.22)
		var p := rect.position
		var s := rect.size
		var pts := PackedVector2Array([p + Vector2(s.x * 0.15, s.y * 0.2), p + Vector2(s.x * 0.42, s.y * 0.4),
			p + Vector2(s.x * 0.4, s.y * 0.62), p + Vector2(s.x * 0.82, s.y * 0.86)])
		var lit := PackedVector2Array()
		for q in pts:
			lit.append(q + Vector2(1, 1))
		draw_polyline(lit, lip, 1.0)
		draw_polyline(pts, k, 1.5)
		draw_line(pts[1], p + Vector2(s.x * 0.78, s.y * 0.28), k, 1.0)
