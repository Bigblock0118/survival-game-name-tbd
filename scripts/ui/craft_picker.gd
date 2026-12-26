class_name CraftPicker
extends PanelContainer
## What to make from stock lying in the world (Block chose "a short list by
## the crosshair", question 780, 2026-12-19): E on a workpiece opens this list
## beside the crosshair. The mouse stays captured and the camera still;
## scroll or move the mouse up and down to pick, and the outline of the
## highlighted recipe shows on the stone itself (`preview`). Left click or E
## takes it, G opens its field guide page, right click or Esc closes. 1-9
## still change the held tool. Rows come from CraftInWorld.rows (ordered,
## grouped and narrowed by CraftChoices); headings are skipped, and "Show N
## more" lists what the held tool doesn't start. The choice goes out through
## signals and main sends it to GameAuthority.
## Each row shows the icon of what it makes, and the highlighted one shows
## what it takes as icons with how many are carried, short ones in red
## (Block, 2026-12-25: "the crafting choices should be visual and in order
## of when it can be made"; the order is CraftChoices', from CraftOrder).

## A long list opens on goal tiles first (Block, 2026-12-26, card "A: Pick a
## goal first": the pick list "needs a more user friendly way to pick what to
## craft", since any one order suits only one point in progression): one tile
## per goal (Tools, Hunting and traps, ...) with how many things are ready,
## then the short list inside the goal, earliest first. A short list, or work
## already started, skips the tiles. Esc, Q or right click goes back from a
## goal's list to the tiles, and closes from the tiles.

signal chosen(id: int, rid: String)
signal take_back(id: int)
signal guide_requested(page: String)
signal closed
## The highlighted row changed (or the list closed): main redraws the outline
## preview on the stone from `preview()`.
signal preview_changed

const SHOW_ROWS := 9          # rows visible at once; the list scrolls past that
const ROW_PX := 26.0          # mouse travel per row
const WIDTH := 360.0
const ICON_PX := 28.0         # a row's icon of what it makes
const NEED_PX := 24.0         # an icon in the "takes" strip
const SHORT := Color(0.9, 0.45, 0.35)   # a part not carried in full
const LIST_HINT := "Scroll or move the mouse: pick  ·  Left click or E: take it  ·  G: field guide  ·  Right click or Esc: close"
const TILE_HINT := "Scroll or move the mouse: choose  ·  Left click or E: open  ·  Right click or Esc: close"
const COLS := 3               # goal tiles per row
const TILE_W := 112.0
const TILE_H := 92.0
const TILE_ICON_PX := 40.0
const TILE_PX_X := 70.0       # mouse travel per tile sideways
const TILE_PX_Y := 60.0       # ... and per row of tiles

var authority: GameAuthority
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var wp_id := -1
var _rows: Array = []
var _sel := 0
var _show_all := false   # "Show N more" taken: list what the held tool doesn't start too
var _travel := 0.0
var _travel_x := 0.0
var _tiles: Array = []   # the goal tiles (CraftInWorld.goals); empty for a short list
var _on_tiles := false   # the tiles are showing, not a goal's list
var _tsel := 0
var _goal := ""          # the goal whose list is showing
var _grid: GridContainer
var _lmb_down := false
var _title: Label
var _list: VBoxContainer
var _needs: HBoxContainer
var _detail: Label
var _hint: Label


func setup(a: GameAuthority) -> void:
	authority = a
	add_theme_stylebox_override("panel", HUD.panel_style())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", UiStyle.TEXT)
	box.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	box.add_child(_list)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_grid)
	_needs = HBoxContainer.new()
	_needs.add_theme_constant_override("separation", 8)
	_needs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_needs)
	_detail = Label.new()
	_detail.add_theme_font_size_override("font_size", 12)
	_detail.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_child(_detail)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color(UiStyle.TEXT_DIM, 0.75))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(WIDTH, 0)
	_hint.text = LIST_HINT
	box.add_child(_hint)
	authority.entities.entity_removed.connect(func(id): if id == wp_id and visible: close())
	authority.entities.entity_changed.connect(func(id): if id == wp_id and visible: _refresh(false))
	visible = false


func is_open() -> bool:
	return visible


func open_on(id: int) -> void:
	wp_id = id
	_travel = 0.0
	_travel_x = 0.0
	_lmb_down = false
	_show_all = false
	_goal = ""
	_tiles = CraftInWorld.goals(workpiece(), authority, pid)
	_on_tiles = not _tiles.is_empty()
	_tsel = CraftInWorld.first_tile(_tiles, workpiece(), authority, pid)
	_refresh(true)
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
	preview_changed.emit()


func workpiece() -> Dictionary:
	return authority.entities.get_entity(wp_id)


## The row picked now: its recipe id, CraftInWorld.TAKE, or "".
func selected_id() -> String:
	if _on_tiles:
		return ""
	return str(_rows[_sel]["id"]) if _sel >= 0 and _sel < _rows.size() else ""


## The workpiece with the highlighted recipe chosen, for the outline drawn on
## the stone (player.outline_preview); {} for nothing to show.
func preview() -> Dictionary:
	if not visible:
		return {}
	var e := workpiece()
	return {} if e.is_empty() else CraftInWorld.preview(e, selected_id())


func move(step: int) -> void:
	if _on_tiles:
		_tsel = clampi(_tsel + step, 0, _tiles.size() - 1)
		_redraw()
		return
	if _rows.is_empty():
		return
	var to := clampi(_sel + step, 0, _rows.size() - 1)
	var dir := 1 if step >= 0 else -1
	while to >= 0 and to < _rows.size() and bool(_rows[to].get("heading", false)):
		to += dir   # headings are only labels
	if to < 0 or to >= _rows.size():
		to = _sel
	_sel = to
	_redraw()


## Back from a goal's list to the goal tiles; closes from the tiles, or from
## a list that has no tiles (Esc, Q or right click).
func back() -> void:
	if visible and not _on_tiles and not _tiles.is_empty():
		_on_tiles = true
		_show_all = false
		_refresh(false)
		return
	close()


## Take the highlighted row (left click release or E).
func take() -> void:
	var e := workpiece()
	if _on_tiles:
		if e.is_empty():
			close()
			return
		var tile: Dictionary = _tiles[_tsel]
		if str(tile["goal"]) == CraftInWorld.TAKE:
			var id := wp_id
			close()
			take_back.emit(id)
			return
		_goal = str(tile["goal"])
		_on_tiles = false
		_show_all = false
		_refresh(true)
		return
	if e.is_empty() or _rows.is_empty():
		close()
		return
	var row: Dictionary = _rows[_sel]
	if str(row["id"]) == CraftInWorld.MORE:
		_show_all = not _show_all
		_refresh(false)
		return
	if not bool(row["ok"]):
		authority.feedback.emit(pid, str(row["why"]))
		return
	var id := wp_id
	close()
	if str(row["id"]) == CraftInWorld.TAKE:
		take_back.emit(id)
	else:
		chosen.emit(id, str(row["id"]))


func _refresh(reset: bool) -> void:
	var e := workpiece()
	if e.is_empty():
		return
	var keep := selected_id()
	if not _tiles.is_empty():
		var goal := str(_tiles[_tsel]["goal"])
		_tiles = CraftInWorld.goals(e, authority, pid)
		_on_tiles = _on_tiles and not _tiles.is_empty()
		_tsel = clampi(_tsel, 0, maxi(0, _tiles.size() - 1))
		for i in _tiles.size():
			if str(_tiles[i]["goal"]) == goal:
				_tsel = i
	_rows = [] if _on_tiles else CraftInWorld.rows(e, authority, pid, _show_all, _goal)
	_sel = CraftInWorld.first_row(_rows)
	if not reset:
		for i in _rows.size():
			if str(_rows[i]["id"]) == keep:
				_sel = i
	var from := ItemDefs.stack_name(e["src"]).to_lower()
	if _on_tiles:
		_title.text = "Make from the %s: what for?" % from
	elif _goal != "" and not _tiles.is_empty():
		_title.text = "Make from the %s: %s" % [from, _goal]
	else:
		_title.text = "Make from the %s" % from
	_redraw()


func _redraw() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_list.visible = not _on_tiles
	_grid.visible = _on_tiles
	if _on_tiles:
		_draw_tiles()
		return
	var first := clampi(_sel - SHOW_ROWS / 2, 0, maxi(0, _rows.size() - SHOW_ROWS))
	var last := mini(_rows.size(), first + SHOW_ROWS)
	if first > 0:
		_list.add_child(_row_label("      ▲ %d more" % first, UiStyle.TEXT_DIM, 11))
	for i in range(first, last):
		var row: Dictionary = _rows[i]
		if bool(row.get("heading", false)):
			_list.add_child(_row_label("  " + str(row["label"]), Color(UiStyle.ACCENT, 0.6), 11))
			continue
		var txt := ("▶ " if i == _sel else "   ") + str(row["label"])
		if str(row["tag"]) != "":
			txt += "   · " + str(row["tag"])
		if bool(row["current"]):
			txt += "   (chosen)"
		var col := UiStyle.ACCENT if i == _sel else UiStyle.TEXT
		var dim := not bool(row["ok"]) or bool(row.get("greyed", false))
		if dim:
			col = Color(col, 0.45)
		_list.add_child(_icon_row(icon_for(workpiece(), str(row["id"])), txt, col, dim))
	if last < _rows.size():
		_list.add_child(_row_label("      ▼ %d more" % (_rows.size() - last), UiStyle.TEXT_DIM, 11))
	var e := workpiece()
	_hint.text = LIST_HINT
	_draw_needs(e)
	_detail.text = "" if e.is_empty() or _rows.is_empty() else "\n".join(CraftInWorld.row_detail(e, _rows[_sel]))
	reset_size()
	_place()
	preview_changed.emit()


## The icon of what row `id` makes from this piece, in the stock's stone or
## metal (a flint hand axe from flint); for the take-back row the stock's
## own; null for "Show N more". Never a gap for a recipe: a made thing
## without its own picture falls back to its plain one, then the stock's.
static func icon_for(e: Dictionary, id: String) -> Texture2D:
	if e.is_empty() or id == "" or id == CraftInWorld.MORE:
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


## What recipe `rid` takes besides the piece itself, with how many are
## carried: [{"item", "need", "have"}, ...] in the recipe's own order.
static func needs_for(a: GameAuthority, pid: int, rid: String) -> Array:
	var out := []
	var r := GameData.recipe(rid)
	if r.is_empty():
		return out
	var have := CraftChoices.carried(a, pid)
	var uses := Crafting.all_uses(r)
	for k in uses:
		out.append({"item": str(k), "need": int(uses[k]), "have": int(have.get(k, 0))})
	return out


## The goal tiles: the picture of what the goal makes first, its name and
## how many things are ready. The highlighted tile says what is ready.
func _draw_tiles() -> void:
	var e := workpiece()
	for i in _tiles.size():
		var t: Dictionary = _tiles[i]
		var tex: Texture2D = null
		if not e.is_empty():
			tex = BlockTextures.icon(ItemDefs.look_id(e["src"])) if str(t["goal"]) == CraftInWorld.TAKE else output_icon(e, str(t["out"]))
		var dim := str(t["goal"]) != CraftInWorld.TAKE and int(t["ready"]) == 0
		_grid.add_child(_tile_box(tex, str(t["label"]), str(t["sub"]), i == _tsel, dim))
	for c in _needs.get_children():
		_needs.remove_child(c)
		c.queue_free()
	_needs.visible = false
	var tile: Dictionary = _tiles[_tsel]
	var names: Array = tile["names"]
	if str(tile["goal"]) == CraftInWorld.TAKE:
		_detail.text = "Put the stock back in your hands." if not Crafting.started(e) else "Give back what was put in, or lose the work."
	elif names.is_empty():
		_detail.text = "Nothing here can be made yet: open it to see what each needs."
	else:
		_detail.text = "Ready now: %s%s" % [", ".join(names), " ..." if int(tile["ready"]) > names.size() else ""]
	_hint.text = TILE_HINT
	reset_size()
	_place()
	preview_changed.emit()


func _tile_box(tex: Texture2D, name_text: String, sub: String, sel: bool, dim: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(TILE_W, TILE_H)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiStyle.ACCENT, 0.22) if sel else Color(0.0, 0.0, 0.0, 0.28)
	sb.border_color = UiStyle.ACCENT if sel else Color(UiStyle.ACCENT, 0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	v.add_child(_icon_rect(tex, TILE_ICON_PX, dim))
	var l := _plain_label(name_text, UiStyle.ACCENT if sel else UiStyle.TEXT, 13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TILE_W - 14.0, 0)   # without a width the wrapped name is one letter wide and tall
	v.add_child(l)
	var sl := _plain_label(sub, UiStyle.TEXT_DIM, 11)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.clip_text = true
	sl.custom_minimum_size = Vector2(TILE_W - 14.0, 0)
	v.add_child(sl)
	return pc


func _draw_needs(e: Dictionary) -> void:
	for c in _needs.get_children():
		_needs.remove_child(c)
		c.queue_free()
	var rid := selected_id()
	var list := [] if e.is_empty() or rid == "" or rid == CraftInWorld.TAKE or rid == CraftInWorld.MORE else needs_for(authority, pid, rid)
	_needs.visible = not list.is_empty()
	if list.is_empty():
		return
	_needs.add_child(_plain_label("Takes:", UiStyle.TEXT_DIM, 12))
	for n in list:
		var short := int(n["have"]) < int(n["need"])
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(_icon_rect(BlockTextures.icon(str(n["item"])), NEED_PX, short))
		var l := _plain_label("%d/%d" % [mini(int(n["have"]), int(n["need"])), int(n["need"])], SHORT if short else UiStyle.TEXT, 12)
		l.tooltip_text = ItemDefs.item_name(str(n["item"]))
		cell.add_child(l)
		_needs.add_child(cell)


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


## A list row: the icon (or a gap the same size, so names line up) and its line.
func _icon_row(tex: Texture2D, t: String, col: Color, dim: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon_rect(tex, ICON_PX, dim))
	var l := _row_label(t, col, 14)
	l.custom_minimum_size = Vector2(WIDTH - ICON_PX - 6.0, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _plain_label(t: String, col: Color, fs: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _row_label(t: String, col: Color, fs: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.clip_text = true
	l.custom_minimum_size = Vector2(WIDTH, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Beside the crosshair, to its right, so the piece itself stays in view.
func _place() -> void:
	var vp := get_viewport_rect().size
	size = get_combined_minimum_size()
	position = Vector2(roundf(vp.x * 0.5 + maxf(60.0, vp.x * 0.12)), roundf(clampf(vp.y * 0.5 - size.y * 0.5, 8.0, maxf(8.0, vp.y - size.y - 8.0))))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var rel := (event as InputEventMouseMotion).relative
		if _on_tiles:
			# Tiles sit in a grid: sideways travel steps along a row, up and down by a row.
			_travel_x += rel.x
			_travel += rel.y
			var sx := int(_travel_x / TILE_PX_X)
			var sy := int(_travel / TILE_PX_Y)
			if sx != 0:
				_travel_x -= sx * TILE_PX_X
			if sy != 0:
				_travel -= sy * TILE_PX_Y
			if sx != 0 or sy != 0:
				move(sx + sy * COLS)
		else:
			_travel += rel.y
			var steps := int(_travel / ROW_PX)
			if steps != 0:
				_travel -= steps * ROW_PX
				move(steps)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			move(-1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			move(1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			# Taken on release, so the held button doesn't strike the piece
			# the moment the list closes.
			if mb.pressed:
				_lmb_down = true
			elif _lmb_down:
				take()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			back()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		var inv := authority.inventory(pid)
		if k == KEY_E or k == KEY_ENTER or k == KEY_KP_ENTER:
			take()
		elif k == KEY_ESCAPE or k == KEY_Q:
			back()
		elif k == KEY_UP or k == KEY_W:
			move(-COLS if _on_tiles else -1)
		elif k == KEY_DOWN or k == KEY_S:
			move(COLS if _on_tiles else 1)
		elif _on_tiles and (k == KEY_LEFT or k == KEY_A):
			move(-1)
		elif _on_tiles and (k == KEY_RIGHT or k == KEY_D):
			move(1)
		elif k == KEY_G and not _on_tiles:
			var e := workpiece()
			if not e.is_empty():
				var page := CraftInWorld.guide_page(e, selected_id())
				close()
				guide_requested.emit(page)
		elif k >= KEY_1 and k <= KEY_9 and k - KEY_1 < Inventory.hotbar_size(inv):
			authority.request_select(pid, k - KEY_1)
			_refresh(false)   # the held tool narrows the list
		else:
			return
		get_viewport().set_input_as_handled()
