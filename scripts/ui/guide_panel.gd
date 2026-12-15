class_name GuidePanel
extends PanelContainer
## The field guide (G): chapters on the left, the page on the right. Links in
## a page open other pages; Back returns. Pattern recipes show the shape to
## keep. Pages come from GuideBook (data/guide.json plus pages generated from
## the recipes and items), so this panel only displays them.

signal closed

var _tree: Tree
var _search: LineEdit
var _back: Button
var _page_title: Label
var _text: RichTextLabel
var _preview: PatternPreview
var _page := ""
var _history: Array[String] = []


func setup() -> void:
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.95)))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	outer.add_child(top)
	var title := Label.new()
	title.text = "FIELD GUIDE"
	title.add_theme_font_size_override("font_size", 20)
	top.add_child(title)
	var hint := Label.new()
	hint.text = "G or Esc closes  ·  click a blue link to follow it"
	hint.modulate = Color(1, 1, 1, 0.6)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	_back = Button.new()
	_back.text = "< Back"
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(go_back)
	top.add_child(_back)
	_search = LineEdit.new()
	_search.placeholder_text = "Search (e.g. bark, axe, retting)"
	_search.custom_minimum_size = Vector2(260, 0)
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t): _fill_tree())
	top.add_child(_search)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	outer.add_child(cols)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.custom_minimum_size = Vector2(270, 560)
	_tree.focus_mode = Control.FOCUS_NONE
	_tree.item_selected.connect(_on_tree_selected)
	cols.add_child(_tree)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	_page_title = Label.new()
	_page_title.add_theme_font_size_override("font_size", 22)
	right.add_child(_page_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(640, 400)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("default_color", Color(0.92, 0.91, 0.86))
	_text.meta_underlined = true
	_text.meta_clicked.connect(func(meta): open_page(str(meta)))
	right.add_child(_text)
	_preview = PatternPreview.new()
	right.add_child(_preview)
	visible = false
	_fill_tree()


## Rebuild the chapter list, keeping only pages that match the search.
func _fill_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var hits := GuideBook.search(_search.text if _search != null else "")
	var searching := _search != null and _search.text.strip_edges() != ""
	for ch in GuideBook.chapters():
		var pages: Array = ch["pages"]
		var shown := pages.filter(func(p): return hits.has(p))
		if shown.is_empty():
			continue
		var ci := _tree.create_item(root)
		ci.set_text(0, ch["title"])
		ci.set_selectable(0, false)
		ci.set_custom_color(0, Color(0.95, 0.8, 0.45))
		# The generated chapters are long: fold them unless searching.
		ci.collapsed = not searching and (ch["title"] == GuideBook.RECIPES_CHAPTER or ch["title"] == GuideBook.ITEMS_CHAPTER)
		for p in shown:
			var it := _tree.create_item(ci)
			it.set_text(0, GuideBook.title(p) + ("  (planned)" if GuideBook.planned(p) else ""))
			it.set_metadata(0, p)
			if GuideBook.planned(p):
				it.set_custom_color(0, Color(0.75, 0.72, 0.62))
			if p == _page:
				it.select(0)


func _on_tree_selected() -> void:
	var it := _tree.get_selected()
	if it != null and it.get_metadata(0) != null:
		var p := str(it.get_metadata(0))
		if p != _page:
			open_page(p)


## Show a page ("entry:ID", "recipe:ID" or "item:ID").
func open_page(page: String, remember := true) -> void:
	if not GuideBook.exists(page):
		return
	if remember and _page != "" and _page != page:
		_history.append(_page)
	_page = page
	_page_title.text = GuideBook.title(page)
	_text.text = GuideBook.text(page)
	_text.scroll_to_line(0)
	var pat := GuideBook.pattern(page)
	_preview.show_pattern(pat, GameData.recipe(page.get_slice(":", 1)).get("input", "") if not pat.is_empty() else "")
	_back.disabled = _history.is_empty()
	_select_in_tree(page)


func _select_in_tree(page: String) -> void:
	if _tree.get_root() == null:
		return
	var ch: TreeItem = _tree.get_root().get_first_child()
	while ch != null:
		var it := ch.get_first_child()
		while it != null:
			if str(it.get_metadata(0)) == page:
				ch.collapsed = false
				if not it.is_selected(0):
					it.select(0)
				_tree.scroll_to_item(it)
				return
			it = it.get_next()
		ch = ch.get_next()


func go_back() -> void:
	if _history.is_empty():
		return
	open_page(_history.pop_back(), false)


func current_page() -> String:
	return _page


func open_on(page := "") -> void:
	if page == "" and _page == "":
		page = "entry:first_day"
	visible = true
	if page != "":
		open_page(page)
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()


func open() -> void:
	open_on("")


func close() -> void:
	visible = false
	_search.release_focus()
	closed.emit()


## The shape a pattern recipe leaves: cells to keep in the stock's colour with
## a gold outline, cells to remove darkened and crossed, as on the craft grid.
class PatternPreview extends Control:
	const CELL := 22
	var blank: Array = []
	var pattern: Array = []
	var colour := Color(0.6, 0.5, 0.4)

	func show_pattern(p: Dictionary, input_item: String) -> void:
		blank = p.get("blank", [])
		pattern = p.get("pattern", [])
		visible = not blank.is_empty()
		if input_item != "":
			colour = EntityViews.item_color(Quality.make_stack(input_item))
		var w := 0
		for row in blank:
			w = maxi(w, str(row).length())
		custom_minimum_size = Vector2(w * CELL, blank.size() * CELL + 20)
		queue_redraw()

	func _draw() -> void:
		if blank.is_empty():
			return
		draw_string(get_theme_default_font(), Vector2(0, 14), "The shape to keep (crossed cells come off):",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.7))
		for y in blank.size():
			var brow := str(blank[y])
			var prow := str(pattern[y]) if y < pattern.size() else ""
			for x in brow.length():
				if brow[x] != "#":
					continue
				var rect := Rect2(x * CELL + 1, 20 + y * CELL + 1, CELL - 2, CELL - 2)
				var keep := x < prow.length() and prow[x] == "#"
				draw_rect(rect, colour if keep else colour.darkened(0.55))
				if keep:
					draw_rect(rect, Color(1, 0.92, 0.55, 0.9), false, 2.0)
				else:
					draw_line(rect.position + Vector2(5, 5), rect.end - Vector2(5, 5), Color(0.9, 0.3, 0.2, 0.75), 2.0)
					draw_line(Vector2(rect.end.x - 5, rect.position.y + 5), Vector2(rect.position.x + 5, rect.end.y - 5), Color(0.9, 0.3, 0.2, 0.75), 2.0)
