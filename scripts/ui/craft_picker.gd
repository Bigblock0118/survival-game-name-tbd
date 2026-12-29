class_name CraftPicker
extends PanelContainer
## What to make from stock lying in the world (Block chose "a short list by
## the crosshair", question 780, 2026-12-19): E on a workpiece opens this panel
## beside the crosshair. The camera stays still and the outline of the
## highlighted recipe shows on the stone itself (`preview`).
## The whole choice is made on picture tiles you can click (Block, 2026-12-26:
## "the entire selection process should be done with tiles, and should be
## clickable options"): the mouse cursor is shown while the panel is open
## (main.gd), a tile highlights under the cursor and a left click takes it
## (on release, so the held button doesn't strike the piece), the wheel, WASD
## and the arrow keys move the highlight, E or Enter takes it, G opens the
## highlighted recipe's field guide page and 1-9 still change the held tool.
## A pad moves its cursor over the tiles the same way (PadInput).
## A long list opens on goal tiles first (Block, 2026-12-26, card "A: Pick a
## goal first": any one order suits only one point in progression): one tile
## per goal (Tools, Hunting and traps, ...) with how many things are ready,
## then a grid of recipe tiles inside the goal, earliest first, each with the
## picture of what it makes, marked Ready or dimmed when something is missing,
## and what the held tool starts at the top on a gold ground (Block,
## 2026-12-28). A short list, or work already started, skips the goal tiles.
## Right click, Esc or Q goes back from a goal to the goal tiles, and closes
## from them. The first goal tile, "Last: <recipe>", takes what was made from
## this stock last time straight away (Block, 2026-12-28).
## A list of more than ten has a search box (Block, 2026-12-28): click it or
## press / and type, and the tiles show what matches from every goal; Enter
## takes the highlighted one, the up and down arrows move, Esc clears it.
## Recipe tiles come from CraftInWorld.rows (ordered and marked by
## CraftChoices). The highlighted tile shows what it takes as icons with how
## many are carried, short ones in red (Block, 2026-12-25). The choice goes out
## through signals and main sends it to GameAuthority.

signal chosen(id: int, rid: String)
signal take_back(id: int)
signal guide_requested(page: String)
signal closed
## The highlighted tile changed (or the panel closed): main redraws the
## outline preview on the stone from `preview()`.
signal preview_changed

const COLS := 3               # tiles per row
const TILE_W := 112.0
const TILE_H := 104.0
const TILE_GAP := 6.0
const TILE_ICON_PX := 40.0
const TILE_NAME_PX := 12         # a tile's name, font size
const TILE_NAME_LINES := 3       # lines a tile's name may take (tile_name)
const VIEW_ROWS := 4          # rows of tiles visible at once; the grid scrolls past that
const NEED_PX := 24.0         # an icon in the "takes" strip
const LIQUID_ICON := "clay_pot"   # stands for a liquid part when none is carried
const SHORT := Color(0.9, 0.45, 0.35)   # a part not carried in full
const WIDTH := 372.0
const READY := Color(0.55, 0.82, 0.5)   # the "Ready" badge
const FIND_HINT := "Enter: take it  ·  Up and Down: move  ·  Esc: clear the search"
const LIST_HINT := "Click or E: take it  ·  Wheel or WASD: move  ·  G: field guide  ·  Right click or Esc: back"
const TILE_HINT := "Click or E: open  ·  Wheel or WASD: move  ·  Right click or Esc: close"

var authority: GameAuthority
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var wp_id := -1
var _rows: Array = []    # recipe tiles of the goal showing, or what the search finds; [] on the goal tiles
var _sel := 0
var _tiles: Array = []   # the goal tiles (CraftInWorld.goals); empty for a short list
var _on_tiles := false   # the goal tiles are showing, not a goal's recipes
var _tsel := 0
var _goal := ""          # the goal whose recipes are showing
var _press := -1         # the tile the left button went down on
var _find := ""          # letters typed in the search box
var _from_tiles := false # the goal tiles were showing when the search began
var _search: LineEdit
var _title: Label
var _scroll: ScrollContainer
var _grid: GridContainer
var _boxes: Array = []   # the StyleBoxFlat of each tile, restyled as the highlight moves
var _gilt: Array[bool] = []   # which tiles lie on a gold ground
var _needs: HBoxContainer
var _detail: Label
var _hint: Label


func setup(a: GameAuthority) -> void:
	authority = a
	add_theme_stylebox_override("panel", HUD.panel_style())
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	_title = Label.new()
	UiStyle.heading(_title, 16)
	box.add_child(_title)
	_search = LineEdit.new()
	_search.placeholder_text = "Search (/)"
	_search.clear_button_enabled = true
	_search.max_length = 40
	_search.focus_mode = Control.FOCUS_CLICK   # the pad's D-pad moves over the tiles, never into the box (PadInput._focus_first)
	_search.text_changed.connect(find)
	box.add_child(_search)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", int(TILE_GAP))
	_grid.add_theme_constant_override("v_separation", int(TILE_GAP))
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_grid)
	_needs = HBoxContainer.new()
	_needs.add_theme_constant_override("separation", 8)
	_needs.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_needs)
	_detail = Label.new()
	_detail.add_theme_font_size_override("font_size", 12)
	_detail.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(WIDTH, 0)
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_detail)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color(UiStyle.TEXT_DIM, 0.75))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(WIDTH, 0)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_hint)
	authority.entities.entity_removed.connect(func(id): if id == wp_id and visible: close())
	authority.entities.entity_changed.connect(func(id): if id == wp_id and visible: _refresh(false))
	visible = false


func is_open() -> bool:
	return visible


func open_on(id: int) -> void:
	wp_id = id
	_press = -1
	_goal = ""
	_find = ""
	_search.text = ""
	_search.visible = CraftInWorld.searchable(workpiece(), authority, pid)
	_tiles = CraftInWorld.goals(workpiece(), authority, pid)
	_on_tiles = not _tiles.is_empty()
	_tsel = CraftInWorld.first_tile(_tiles, workpiece(), authority, pid)
	_refresh(true)
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	if _search.has_focus():
		_search.release_focus()
	closed.emit()
	preview_changed.emit()


func workpiece() -> Dictionary:
	return authority.entities.get_entity(wp_id)


## The recipe tile picked now: its recipe id, CraftInWorld.TAKE, or "" (on a
## goal tile; the "Last" tile stands for its recipe).
func selected_id() -> String:
	if _on_tiles:
		var tile: Dictionary = _tiles[_tsel] if _tsel < _tiles.size() else {}
		return str(tile["row"]["id"]) if tile.has("row") else ""
	return str(_rows[_sel]["id"]) if _sel >= 0 and _sel < _rows.size() else ""


## The workpiece with the highlighted recipe chosen, for the outline drawn on
## the stone (player.outline_preview); {} for nothing to show.
func preview() -> Dictionary:
	if not visible:
		return {}
	var e := workpiece()
	return {} if e.is_empty() else CraftInWorld.preview(e, selected_id())


## Move the highlight by `step` tiles (the wheel, W and S by a row, A and D by one).
func move(step: int) -> void:
	var n := _tiles.size() if _on_tiles else _rows.size()
	if n == 0:
		return
	if _on_tiles:
		_tsel = clampi(_tsel + step, 0, n - 1)
	else:
		_sel = clampi(_sel + step, 0, n - 1)
	_apply_selection()


## Highlight tile `i`, as the cursor over it does.
func hover(i: int) -> void:
	var n := _tiles.size() if _on_tiles else _rows.size()
	if i < 0 or i >= n or i == (_tsel if _on_tiles else _sel):
		return
	if _on_tiles:
		_tsel = i
	else:
		_sel = i
	_apply_selection()


## Letters typed in the search box: the tiles show what they find in every
## goal; with the box empty again, what was showing before comes back.
func find(text: String) -> void:
	var was := _find.strip_edges() != ""
	_find = text
	var typed := text.strip_edges() != ""
	if typed and not was:
		_from_tiles = _on_tiles
		_on_tiles = false
	elif was and not typed:
		_on_tiles = _from_tiles and not _tiles.is_empty()
	_refresh(true)


func _searching() -> bool:
	return _find.strip_edges() != ""


## Esc, Q or right click: out of a search first, then back from a goal's
## recipes to the goal tiles; closes from the tiles, or from a list that has
## no tiles.
func back() -> void:
	if visible and (_searching() or _search.has_focus()):
		_search.release_focus()
		_search.text = ""
		find("")
		return
	if visible and not _on_tiles and not _tiles.is_empty():
		_on_tiles = true
		_refresh(false)
		return
	close()


## Take the highlighted tile (a click, E or Enter).
func take() -> void:
	var e := workpiece()
	if e.is_empty():
		close()
		return
	if _on_tiles and not (_tiles[_tsel] as Dictionary).has("row"):
		var tile: Dictionary = _tiles[_tsel]
		if str(tile["goal"]) == CraftInWorld.TAKE:
			var id := wp_id
			close()
			take_back.emit(id)
			return
		_goal = str(tile["goal"])
		_on_tiles = false
		_refresh(true)
		return
	if not _on_tiles and _rows.is_empty():
		if not _searching():
			close()
		return   # nothing found: the box stays open to type on
	var row: Dictionary = _tiles[_tsel]["row"] if _on_tiles else _rows[_sel]
	if not bool(row["ok"]):
		authority.feedback.emit(pid, str(row["why"]))
		return
	var id2 := wp_id
	close()
	if str(row["id"]) == CraftInWorld.TAKE:
		take_back.emit(id2)
	else:
		chosen.emit(id2, str(row["id"]))


func _refresh(reset: bool) -> void:
	var e := workpiece()
	if e.is_empty():
		return
	var keep := selected_id()
	if not _tiles.is_empty():
		var goal := str(_tiles[_tsel]["goal"])
		_tiles = CraftInWorld.goals(e, authority, pid)
		_on_tiles = _on_tiles and not _tiles.is_empty()
		if _tiles.is_empty():
			_goal = ""   # work has started meanwhile: the whole list
		_tsel = clampi(_tsel, 0, maxi(0, _tiles.size() - 1))
		for i in _tiles.size():
			if str(_tiles[i]["goal"]) == goal:
				_tsel = i
	_rows = []
	if not _on_tiles:
		for r in CraftInWorld.rows(e, authority, pid, _goal, _find):
			if str(r["id"]) == CraftInWorld.TAKE and not _tiles.is_empty():
				continue   # the goal tiles have it
			_rows.append(r)
	_sel = CraftInWorld.first_row(_rows)
	if not reset:
		for i in _rows.size():
			if str(_rows[i]["id"]) == keep:
				_sel = i
	var from := ItemDefs.stack_name(e["src"]).to_lower()
	if _on_tiles:
		_title.text = "Make from the %s: what for?" % from
	elif _searching():
		_title.text = "Make from the %s: %d found" % [from, _rows.size()]
	elif _goal != "" and not _tiles.is_empty():
		_title.text = "Make from the %s: %s" % [from, _goal]
	else:
		_title.text = "Make from the %s" % from
	_build()


## Rebuild the tiles (the list changed), then highlight the picked one.
func _build() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_boxes.clear()
	_gilt.clear()
	var e := workpiece()
	var n := _tiles.size() if _on_tiles else _rows.size()
	for i in n:
		if _on_tiles:
			var t: Dictionary = _tiles[i]
			var tex: Texture2D = null
			if not e.is_empty():
				tex = BlockTextures.icon(ItemDefs.look_id(e["src"])) if str(t["goal"]) == CraftInWorld.TAKE else output_icon(e, str(t["out"]))
			var dim := str(t["goal"]) != CraftInWorld.TAKE and int(t["ready"]) == 0
			var pinned := t.has("row")
			_grid.add_child(_tile_box(i, tex, str(t["label"]), "" if pinned and not dim else str(t["sub"]), dim, pinned and not dim, pinned))
		else:
			var row: Dictionary = _rows[i]
			var tex2: Texture2D = null
			if not e.is_empty():
				var id := str(row["id"])
				tex2 = icon_for(e, id)
			var sub := str(row["tag"])
			if bool(row["current"]):
				sub = (sub + " (chosen)").strip_edges()
			var dim2 := not bool(row["ok"]) or bool(row.get("greyed", false))
			_grid.add_child(_tile_box(i, tex2, str(row["label"]), sub, dim2, bool(row.get("ready", false)), bool(row.get("by_tool", false))))
	var lines := ceili(float(n) / COLS)
	var scrolls := lines > VIEW_ROWS
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if scrolls else ScrollContainer.SCROLL_MODE_DISABLED
	var rows_shown := mini(lines, VIEW_ROWS)
	_scroll.custom_minimum_size = Vector2(COLS * TILE_W + (COLS - 1) * TILE_GAP + (14.0 if scrolls else 0.0),
		rows_shown * TILE_H + maxi(0, rows_shown - 1) * TILE_GAP)
	_apply_selection()


## Move the highlight (no rebuild: a tile under the cursor must stay put):
## restyle the tiles, show what the highlighted one takes, say what it is,
## scroll it into view and redraw the outline preview.
func _apply_selection() -> void:
	var cur := _tsel if _on_tiles else _sel
	for i in _boxes.size():
		_style_box(_boxes[i], i == cur, _gilt[i])
	var e := workpiece()
	if _on_tiles:
		_draw_goal_detail(e)
	else:
		_draw_needs(e)
		if _rows.is_empty() and _searching():
			_detail.text = "Nothing made from this is called that."
		else:
			_detail.text = "" if e.is_empty() or _rows.is_empty() else "\n".join(CraftInWorld.row_detail(e, _rows[_sel]))
		var out := "back" if not _tiles.is_empty() else "close"
		_say_keys(LIST_HINT.replace("Esc: back", "Esc: " + out), "take it", out)
	if _search.has_focus() or _searching():
		_say_keys(FIND_HINT, "take it", "clear the search")
	reset_size()
	_place()
	_show_tile.call_deferred(cur)
	preview_changed.emit()


## Scroll tile `i` into view once the layout has settled; the tiles may have
## been rebuilt or the panel closed since it was asked for.
func _show_tile(i: int) -> void:
	if not visible or i < 0 or i >= _grid.get_child_count():
		return
	var tile := _grid.get_child(i) as Control
	if tile != null and _scroll.is_ancestor_of(tile):
		_scroll.ensure_control_visible(tile)


func _draw_goal_detail(e: Dictionary) -> void:
	_draw_needs(e)
	var tile: Dictionary = _tiles[_tsel]
	var names: Array = tile["names"]
	if str(tile["goal"]) == CraftInWorld.TAKE:
		_detail.text = "\n".join(CraftInWorld.row_detail(e, {"id": CraftInWorld.TAKE})) if Smithing.worked(e) else "Put the stock back in your hands." if not Crafting.started(e) else "Give back what was put in, or lose the work."
	elif tile.has("row"):
		_detail.text = "\n".join(CraftInWorld.row_detail(e, tile["row"]))
	elif names.is_empty():
		_detail.text = "Nothing here can be made yet: open it to see what each needs."
	else:
		_detail.text = "Ready now: %s%s" % [", ".join(names), " ..." if int(tile["ready"]) > names.size() else ""]
	_say_keys(TILE_HINT, "open", "close")


## The keys line; with the pad in use, its buttons as they work in a panel.
func _say_keys(keys: String, take_it: String, out: String) -> void:
	if not PadPrompts.active():
		_hint.text = KeyBinds.words(keys)
		return
	_hint.text = "%s: %s  ·  D-pad or left stick: move  ·  %s: field guide  ·  %s: %s" % [
		PadPrompts.name_of("a"), take_it, PadPrompts.name_of("back"), PadPrompts.name_of("b"), out]


## The icon of what row `id` makes from this piece, in the stock's stone or
## metal (a flint hand axe from flint); for the take-back row the stock's
## own. Never a gap for a recipe: a made thing without its own picture falls
## back to its plain one, then the stock's.
static func icon_for(e: Dictionary, id: String) -> Texture2D:
	if e.is_empty() or id == "":
		return null
	var src: Dictionary = e["src"]
	if id == CraftInWorld.TAKE:
		return BlockTextures.icon(ItemDefs.look_id(src))
	return output_icon(e, str(GameData.recipe(id).get("output", "")))


## The picture of item `out` made from this piece (see `icon_for`).
static func output_icon(e: Dictionary, out: String) -> Texture2D:
	var src: Dictionary = e["src"]
	var tex: Texture2D = null
	if out != "":
		tex = BlockTextures.icon(StoneLooks.key_for(out, ItemDefs.stone_of(src)))
		if tex == null:
			tex = BlockTextures.icon(out)
	return tex if tex != null else BlockTextures.icon(ItemDefs.look_id(src))


func _style_box(sb: StyleBoxFlat, sel: bool, gilt := false) -> void:
	sb.bg_color = Color(UiStyle.ACCENT, 0.22) if sel else (Color(UiStyle.ACCENT, 0.09) if gilt else Color(0.0, 0.0, 0.0, 0.28))
	sb.border_color = UiStyle.ACCENT if sel else Color(UiStyle.ACCENT, 0.5 if gilt else 0.22)



## One tile: the picture, the name and a small line under it, with a green
## "Ready" when everything for it is carried. `gilt`: on a gold ground (the
## held tool starts it, or it is the last pick). The cursor over it highlights
## it, a left click taken on release takes it.
func _tile_box(i: int, tex: Texture2D, name_text: String, sub: String, dim: bool, ready := false, gilt := false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(TILE_W, TILE_H)
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(4)
	_style_box(sb, false, gilt)
	pc.add_theme_stylebox_override("panel", sb)
	_boxes.append(sb)
	_gilt.append(gilt)
	pc.mouse_entered.connect(hover.bind(i))
	pc.gui_input.connect(_tile_input.bind(i))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	v.add_child(_icon_rect(tex, TILE_ICON_PX, dim))
	var font := get_theme_font("font", "Label")
	var short := CraftPicker.tile_name(name_text, font, TILE_NAME_PX, TILE_W - 14.0, TILE_NAME_LINES)
	if short != name_text:
		pc.tooltip_text = name_text
	var l := _plain_label(short, Color(UiStyle.TEXT, 0.5) if dim else UiStyle.TEXT, TILE_NAME_PX)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = TILE_NAME_LINES
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(TILE_W - 14.0, 0)   # without a width the wrapped name is one letter wide and tall
	v.add_child(l)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 5)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.custom_minimum_size = Vector2(TILE_W - 14.0, 0)
	v.add_child(foot)
	if ready:
		foot.add_child(_plain_label("Ready", READY, 11))
	if sub != "" or not ready:
		var sl := _plain_label(sub, UiStyle.TEXT_DIM, 11)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.clip_text = true
		sl.custom_minimum_size = Vector2(minf(TILE_W - 14.0 - (40.0 if ready else 0.0), sl.get_theme_font("font").get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 2.0), 0)
		foot.add_child(sl)
	return pc


## A tile's name, shortened to fit its TILE_NAME_LINES lines: a long note in
## brackets is left off ("Stone sickle (three flakes glued in a haft)" shows
## as "Stone sickle"), and the whole name goes in the tile's tooltip. Before,
## the name was cut off mid-note on the third line (build 15's picture tour on
## Kyle's card, 2026-12-26). Kept whole when it fits; a name too long even
## without its note ends in "…" (the label's overrun).
static func tile_name(t: String, font: Font, px: int, width: float, lines: int) -> String:
	if font == null or CraftPicker._lines_of(t, font, px, width) <= lines:
		return t
	var cut := t.find(" (")
	if cut > 0:
		return t.substr(0, cut)
	return t


static func _lines_of(t: String, font: Font, px: int, width: float) -> int:
	var h := font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, width, px).y
	return roundi(h / maxf(1.0, font.get_height(px)))


func _tile_input(event: InputEvent, i: int) -> void:
	if not (event is InputEventMouseButton) or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	if (event as InputEventMouseButton).pressed:
		_press = i
	elif _press == i:
		# Taken on release, so the held button doesn't strike the piece the
		# moment the panel closes.
		_press = -1
		hover(i)
		take()
	accept_event()


func _draw_needs(e: Dictionary) -> void:
	for c in _needs.get_children():
		_needs.remove_child(c)
		c.queue_free()
	var rid := selected_id()
	var list := [] if e.is_empty() or rid == "" or rid == CraftInWorld.TAKE else RecipeRequirements.parts(authority, pid, rid)
	_needs.visible = not list.is_empty()
	if list.is_empty():
		return
	_needs.add_child(_plain_label("Takes:", UiStyle.TEXT_DIM, 12))
	for n in list:
		var short := int(n["have"]) < int(n["need"])
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP   # so its tooltip shows
		cell.tooltip_text = RecipeRequirements.part_name(n) + ("" if int(n["near"]) <= 0 else ", %d from the pile beside you" % int(n["near"]))
		cell.add_child(_icon_rect(_need_icon(n), NEED_PX, short))
		var l := _plain_label("%d/%d" % [mini(int(n["have"]), int(n["need"])), int(n["need"])], SHORT if short else UiStyle.TEXT, 12)
		cell.add_child(l)
		_needs.add_child(cell)


## A part's picture; a liquid's is the container it is carried in, or a clay jar.
func _need_icon(n: Dictionary) -> Texture2D:
	if not bool(n["liquid"]):
		return BlockTextures.icon(str(n["item"]))
	var from := LiquidUses.holders(authority, pid, str(n["item"]))
	return BlockTextures.icon(str(from[0]["item"]) if not from.is_empty() else LIQUID_ICON)


func _icon_rect(tex: Texture2D, px: float, dim: bool) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # the icons are pixel art
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		r.modulate = Color(1, 1, 1, 0.45)
	return r


func _plain_label(t: String, col: Color, fs: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Beside the crosshair, to its right, so the piece itself stays in view.
func _place() -> void:
	var vp := get_viewport_rect().size
	size = get_combined_minimum_size()
	var x := minf(vp.x * 0.5 + maxf(60.0, vp.x * 0.12), vp.x - size.x - 8.0)
	position = Vector2(roundf(maxf(8.0, x)), roundf(clampf(vp.y * 0.5 - size.y * 0.5, 8.0, maxf(8.0, vp.y - size.y - 8.0))))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and not KeyBinds.is_press(event):   # an extra mouse button can be a key
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			move(-1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			move(1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			back()
		else:
			return   # a left click goes on to the tile under the cursor
		get_viewport().set_input_as_handled()
	elif KeyBinds.is_press(event) and _search.has_focus():
		match KeyBinds.event_code(event):   # every other key is a letter for the box
			KEY_ESCAPE:
				back()
			KEY_ENTER, KEY_KP_ENTER:
				take()
			KEY_UP:
				move(-COLS)
			KEY_DOWN:
				move(COLS)
			_:
				return
		get_viewport().set_input_as_handled()
	elif KeyBinds.is_press(event):
		var k := KeyBinds.event_code(event)   # the arrows, Enter, / and Esc stay as they are
		var act := KeyBinds.action(event)
		var slot := KeyBinds.hotbar_slot(event)
		var inv := authority.inventory(pid)
		if act == "use" or k == KEY_ENTER or k == KEY_KP_ENTER:
			take()
		elif k == KEY_ESCAPE or act == "drop":
			back()
		elif k == KEY_SLASH and _search.visible:
			_search.edit()   # takes the focus too
			_apply_selection()
		elif k == KEY_UP or act == "forward":
			move(-COLS)
		elif k == KEY_DOWN or act == "back":
			move(COLS)
		elif k == KEY_LEFT or act == "left":
			move(-1)
		elif k == KEY_RIGHT or act == "right":
			move(1)
		elif act == "guide" and (not _on_tiles or selected_id() != ""):
			var e := workpiece()
			if not e.is_empty():
				var page := CraftInWorld.guide_page(e, selected_id())
				close()
				guide_requested.emit(page)
		elif slot >= 0 and slot < Inventory.hotbar_size(inv):
			authority.request_select(pid, slot)
			_refresh(false)   # the held tool brings its own work to the top
		else:
			return
		get_viewport().set_input_as_handled()
