class_name GuidePanel
extends PanelContainer
## The field guide (G): chapters on the left, the page on the right. Links in
## a page open other pages; Back returns. Pattern recipes show the shape to
## keep. Typing in the search box (Ctrl+F or /) lists the matching pages best
## first, with a line of each under the mouse; Enter opens the best one, and
## the words are highlighted on the page. Pages come from GuideBook (data/guide.json plus pages generated from
## the recipes and items), so this panel only displays them.

signal closed

var _tree: Tree
var _search: LineEdit
var _found: Label
var _back: Button
var _page_title: Label
var _text: RichTextLabel
var _preview: PatternPreview
var _right: VBoxContainer   # the page column: title, text, pattern
var _page := ""
var _history: Array[String] = []
var _hits := {}   # GuideBook.find for the search box's text ("for")
## The player's journal page (Block's progression aid 4), set by main:
## returns its BBCode (Journal.page_text for the local player).
var journal_text := Callable()
const JOURNAL := "journal"
## A search result's line of matching text: how long, and its font size (base).
const SNIPPET_CHARS := 70
const SNIPPET_FONT := 13
## The guide fills most of the screen (question 3003, Block 2026-12-23): this
## share of it, with the page list taking LIST_SHARE of that (within
## LIST_MIN..LIST_MAX) and the page text kept to READ_WIDTH (times the text
## size) so lines stay easy to read; spare width goes either side of the page.
const SCREEN_SHARE := 0.85
const LIST_SHARE := 0.28
const LIST_MIN := 270.0
const LIST_MAX := 440.0
const READ_WIDTH := 760.0
const PAGE_MIN := 420.0


func setup() -> void:
	theme = UiStyle.paper_theme()
	# Block's art: a leather binding around a parchment page.
	add_theme_stylebox_override("panel", UiStyle.binding())
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiStyle.page())
	add_child(sheet)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	sheet.add_child(outer)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	outer.add_child(top)
	var book := TextureRect.new()
	book.texture = UiStyle.icon("field_guide")
	book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	book.custom_minimum_size = Vector2(26, 26)
	top.add_child(book)
	var title := Label.new()
	title.text = "Field Guide"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_font_override("font", UiStyle.heading_font())
	title.add_theme_color_override("font_color", UiStyle.INK_HEAD)
	top.add_child(title)
	var hint := Label.new()
	hint.text = "G or Esc closes  ·  Ctrl+F or / searches  ·  click a link to follow it"
	hint.add_theme_color_override("font_color", UiStyle.INK_DIM)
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
	_search.text_changed.connect(func(_t): _on_search_changed())
	_search.text_submitted.connect(func(_t): open_first_result())
	top.add_child(_search)
	_found = Label.new()
	_found.add_theme_color_override("font_color", UiStyle.INK_DIM)
	_found.visible = false
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	outer.add_child(cols)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.custom_minimum_size = Vector2(LIST_MIN, 300)
	_tree.focus_mode = Control.FOCUS_NONE
	_tree.item_selected.connect(_on_tree_selected)
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	left.add_child(_found)
	left.add_child(_tree)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	right.custom_minimum_size = Vector2(PAGE_MIN, 0)
	cols.add_child(right)
	_right = right
	_page_title = Label.new()
	_page_title.add_theme_font_size_override("font_size", 22)
	_page_title.add_theme_font_override("font", UiStyle.heading_font())
	_page_title.add_theme_color_override("font_color", UiStyle.INK_HEAD)
	right.add_child(_page_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(0, 260)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("default_color", UiStyle.INK)
	_text.meta_underlined = true
	_text.meta_clicked.connect(func(meta): open_page(str(meta)))
	right.add_child(_text)
	_preview = PatternPreview.new()
	right.add_child(_preview)
	visible = false
	_fill_tree()


func _on_search_changed() -> void:
	_fill_tree()
	if _page != "":
		_show_text()


## The pages matching the search, in the order shown (every page when it's empty).
func results() -> Array[String]:
	var out: Array[String] = []
	for g in _found_now()["groups"]:
		out.append_array(g[1])
	return out


## The search's groups and the words searched for (GuideBook.find), worked out
## once per change of the search box.
func _found_now() -> Dictionary:
	if _hits.is_empty() or _hits.get("for", "") != _search.text:
		_hits = GuideBook.find(_search.text)
		_hits["for"] = _search.text
	return _hits


func searching() -> bool:
	return _search.text.strip_edges() != ""


## Enter in the search box: open the best match.
func open_first_result() -> void:
	var hits := results()
	if searching() and not hits.is_empty():
		open_page(hits[0])


## Search from code (tests): type `q` into the box.
func search_for(q: String) -> void:
	_search.text = q
	_on_search_changed()


## Rebuild the page list. With a search: one flat list of the matching pages,
## best first, each with its chapter and a line of text as its tooltip.
## Without: the chapters in reading order.
func _fill_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	_found.visible = searching()
	if searching():
		# Grouped results (question 3000): best match, guide pages, items,
		# recipes; under each result the line its words were found in.
		var fd := _found_now()
		var hits := results()
		var head := "No page matches" if hits.is_empty() else ("1 page matches (Enter opens it)" if hits.size() == 1 else "%d pages match (Enter opens the first)" % hits.size())
		if bool(fd["fixed"]):
			head = "Showing results for \"%s\"\n%s" % [fd["query"], head]
		_found.text = head
		for g in fd["groups"]:
			var gi := _tree.create_item(root)
			gi.set_text(0, "%s (%d)" % [g[0], (g[1] as Array).size()])
			gi.set_selectable(0, false)
			gi.set_custom_color(0, UiStyle.INK_HEAD)
			for p in g[1]:
				var it := _tree.create_item(gi)
				# Under Best match an item and its recipe can share a name: say which is the recipe.
				var tag := "  (recipe)" if g[0] == GuideBook.BEST_GROUP and p.begins_with("recipe:") else ""
				it.set_text(0, GuideBook.title(p) + tag + ("  (planned)" if GuideBook.planned(p) else ""))
				it.set_metadata(0, p)
				it.set_tooltip_text(0, GuideBook.chapter_of(p))
				if GuideBook.planned(p):
					it.set_custom_color(0, UiStyle.INK_DIM)
				if p == _page:
					it.select(0)
				var snip := GuideBook.snippet(p, str(fd["query"]), SNIPPET_CHARS)
				if snip != "":
					var si := _tree.create_item(gi)
					si.set_text(0, "    " + snip)
					si.set_selectable(0, false)
					si.set_custom_color(0, UiStyle.INK_DIM)
					si.set_custom_font_size(0, TextSize.px(SNIPPET_FONT))
		return
	if journal_text.is_valid():
		var ji := _tree.create_item(root)
		ji.set_text(0, "Your journal")
		ji.set_metadata(0, JOURNAL)
		ji.set_custom_color(0, Color(0.95, 0.86, 0.62))
		if _page == JOURNAL:
			ji.select(0)
	for ch in GuideBook.chapters():
		var pages: Array = ch["pages"]
		var shown := pages
		var ci := _tree.create_item(root)
		ci.set_text(0, ch["title"])
		ci.set_selectable(0, false)
		ci.set_custom_color(0, UiStyle.INK_HEAD)
		# The generated chapters are long: fold them unless searching.
		ci.collapsed = ch["title"] == GuideBook.RECIPES_CHAPTER or ch["title"] == GuideBook.ITEMS_CHAPTER
		for p in shown:
			var it := _tree.create_item(ci)
			it.set_text(0, GuideBook.title(p) + ("  (planned)" if GuideBook.planned(p) else ""))
			it.set_metadata(0, p)
			if GuideBook.planned(p):
				it.set_custom_color(0, UiStyle.INK_DIM)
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
	if page == JOURNAL and journal_text.is_valid():
		if remember and _page != "" and _page != page:
			_history.append(_page)
		_page = page
		_page_title.text = "Your journal"
		_show_text()
		_text.scroll_to_line(0)
		_preview.show_pattern({}, "")
		_back.disabled = _history.is_empty()
		_select_in_tree(page)
		return
	if not GuideBook.exists(page):
		return
	if remember and _page != "" and _page != page:
		_history.append(_page)
	_page = page
	_page_title.text = GuideBook.title(page)
	_show_text()
	_text.scroll_to_line(0)
	var pat := GuideBook.pattern(page)
	_preview.show_pattern(pat, GameData.recipe(page.get_slice(":", 1)).get("input", "") if not pat.is_empty() else "")
	_back.disabled = _history.is_empty()
	_select_in_tree(page)


func _show_text() -> void:
	if _page == JOURNAL and journal_text.is_valid():
		_text.text = str(journal_text.call())
		return
	_text.text = GuideBook.highlight(GuideBook.text(_page), str(_found_now()["query"])) if searching() else GuideBook.text(_page)


## The page's text as shown (BBCode), for tests.
func shown_text() -> String:
	return _text.text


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
	fit_screen()


func _ready() -> void:
	get_viewport().size_changed.connect(_on_screen_resized)


func _on_screen_resized() -> void:
	if visible:
		fit_screen()


## Size the guide to most of the screen and centre it (question 3003).
func fit_screen() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var want := (vp * SCREEN_SHARE).floor()
	var list_w := clampf(want.x * LIST_SHARE, LIST_MIN, LIST_MAX)
	_tree.custom_minimum_size.x = list_w
	var room := want.x - list_w - 90.0   # the binding, page margins and column gap
	_right.custom_minimum_size.x = maxf(PAGE_MIN, minf(room, READ_WIDTH * TextSize.factor()))
	size = Vector2.ZERO
	var least := get_combined_minimum_size()
	size = Vector2(maxf(want.x, least.x), maxf(want.y, least.y))
	position = ((vp - size) * 0.5).round()


func open() -> void:
	open_on("")


## Ctrl+F or / jumps to the search box while the guide is open.
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	if (k.keycode == KEY_F and k.ctrl_pressed) or k.keycode == KEY_SLASH:
		_search.grab_focus()
		_search.select_all()
		get_viewport().set_input_as_handled()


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
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiStyle.INK_DIM)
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
					draw_rect(rect, UiStyle.INK, false, 2.0)
				else:
					draw_line(rect.position + Vector2(5, 5), rect.end - Vector2(5, 5), Color(0.6, 0.2, 0.12, 0.8), 2.0)
					draw_line(Vector2(rect.end.x - 5, rect.position.y + 5), Vector2(rect.position.x + 5, rect.end.y - 5), Color(0.6, 0.2, 0.12, 0.8), 2.0)
