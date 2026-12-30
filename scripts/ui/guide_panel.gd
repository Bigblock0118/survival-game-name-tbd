class_name GuidePanel
extends PanelContainer
## The field guide (G): chapters on the left, the page on the right. Links in
## a page open other pages; Back returns. Pattern recipes show the shape to
## keep. Typing in the search box (Ctrl+F or /) lists the matching pages best
## first, with a line of each under the mouse; Enter opens the best one, and
## the words are highlighted on the page. Pages come from GuideBook (data/guide.json plus pages generated from
## the recipes and items), so this panel only displays them.

signal closed
## Esc in the search box: the box keeps the key, so the guide asks main to close it (playtest finding 22).
signal close_requested

var _tree: Tree
var _search: LineEdit
var _found: Label
var _back: Button
var _page_title: Label
var _text: RichTextLabel
var _block_picture: TextureRect
var _preview: PatternPreview
var _right: VBoxContainer   # the page column: title, text, pattern
# Moving around (question 3004, Block 2026-12-23): Forward beside Back, the
# chapter over the title, Previous and Next pages in reading order, "On this
# page" links to a long page's sections.
var _fwd: Button
var _forward: Array[String] = []
var _crumb: Label
var _prev_btn: Button
var _next_btn: Button
var _sections: Array[int] = []   # paragraph of each "On this page" section, as shown
var _full := false               # the page's long lists opened ("and N more" clicked)
var _page := ""
var _history: Array[String] = []
var _quiet := false   # the list is being folded or selected by code: a selection it moves opens nothing
var _tabs: TabBar
var _tech_panel: TechTreePanel   # the drawn tech tree, shown in place of the page text
var _tech_seen := false   # the tree was shown since the guide opened
var _tech_list := false          # the tech tree page shows its list instead of the drawing
var _wide := false               # the page column is as wide as it gets (the drawn tree)
var _refit_waiting := false      # a second fit_screen is due next frame (_refit_next_frame)
var _left: VBoxContainer         # the tabs and the page list, out of the way of the drawn tree
var _nav: HBoxContainer          # the previous and next page buttons
var _tab := "guides"   # the tab whose chapters the list shows (GuideBook.tabs)
var _hits := {}   # GuideBook.find for the search box's text ("for")
## The player's journal page (Block's progression aid 4), set by main:
## returns its BBCode (Journal.page_text for the local player).
var journal_text := Callable()
## What has been opened and not looked at yet (UnlockNotes.unread, shared), and
## what to call when some is looked at: a small dot until then (Block,
## 2026-12-28, question 4122).
var unread := {}
var _filled_unread := []   # what was unread when the list was last filled
var _dot: Texture2D
var on_seen := Callable()
const JOURNAL := "journal"
## The player's tech tree page (Kyle, 2026-12-24), set by main: returns its
## BBCode (TechTree.page_text for the local player).
var tech_text := Callable()
## What the player has for the drawn tech tree (Block, 2026-12-26), set by
## main: {"known": {item id: true}, "made": {item id: true}}. Without it the
## page is the text list above.
var tech_state := Callable()
const TECH := "tech_tree"
const TECH_LIST_LINK := "tech:tree"
## A search result's line of matching text: how long, and its font size (base).
const SNIPPET_CHARS := 70
const INDEX_BUDGET_US := 1500   # time a frame gives the search index while it is built (`_process`)
const SNIPPET_FONT := 13
## The guide fills most of the screen (question 3003, Block 2026-12-23): this
## share of it, with the page list taking LIST_SHARE of that (within
## LIST_MIN..LIST_MAX) and the page text kept to READ_WIDTH (times the text
## size) so lines stay easy to read; spare width goes either side of the page.
const SCREEN_SHARE := 0.85
const LIST_SHARE := 0.28
const LIST_MIN := 270.0
const LIST_MAX := 440.0
const READ_WIDTH := 680.0   # about 90 characters a line at the base text size (was 760, Block 2026-12-25: easier to read)
const PAGE_MIN := 420.0
## "On this page" links appear on a page with this many bold-headed sections or more.
const SECTIONS_MIN := 3
const SECTION_CHARS := 28
## Easier reading (Block, 2026-12-25): extra space between the page's lines,
## and a section heading's size.
const LINE_GAP := 4
const HEADING_SIZE := 18
const PARA_MAX := 320       # a paragraph longer than this (letters) is cut into short ones
const PARA_AIM := 200       # each at least this long, ending at a sentence
const PARA_MIN_LEFT := 90   # never leaving a scrap shorter than this at the end
const BULLET := "  •  "   # how GuideBook's generated tables start a line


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
	title.text = "Field guide"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_font_override("font", UiStyle.heading_font())
	title.add_theme_color_override("font_color", UiStyle.INK_HEAD)
	top.add_child(title)
	var hint := Label.new()
	KeyBinds.label(hint, "G or Esc closes  ·  Ctrl+F or / searches  ·  click a link to follow it")
	hint.add_theme_color_override("font_color", UiStyle.INK_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	_back = Button.new()
	_back.text = "< Back"
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(go_back)
	_back.tooltip_text = "Alt+Left or the mouse's back button"
	top.add_child(_back)
	_fwd = Button.new()
	_fwd.text = "Forward >"
	_fwd.focus_mode = Control.FOCUS_NONE
	_fwd.pressed.connect(go_forward)
	_fwd.tooltip_text = "Alt+Right or the mouse's forward button"
	_fwd.disabled = true
	top.add_child(_fwd)
	_search = LineEdit.new()
	_search.placeholder_text = "Search (e.g. bark, axe, retting)"
	_search.custom_minimum_size = Vector2(260, 0)
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t): _on_search_changed())
	_search.text_submitted.connect(func(_t): open_first_result())
	_search.gui_input.connect(_on_search_key)
	top.add_child(_search)
	_found = Label.new()
	_found.add_theme_color_override("font_color", UiStyle.INK_DIM)
	_found.visible = false
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	# The list and the page take the guide's whole height below the top row:
	# without this the row kept its minimum height, a strip at the top of a
	# big window that cut pictures off (Block's playtest, ultrawide, 2026-12-24).
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	_left = left
	# Tabs over the list (Block, 2026-12-25: "We need 3-4 chapter tabs, such as
	# guides, mechanics, blocks and items"), each showing its own chapters.
	_tabs = TabBar.new()
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.clip_tabs = false
	for t in GuideBook.tabs():
		_tabs.add_tab(str(t["title"]))
		_tabs.set_tab_tooltip(_tabs.tab_count - 1, str(t.get("about", "")))
	_tabs.tab_changed.connect(_on_tab_changed)
	left.add_child(_tabs)
	left.add_child(_found)
	left.add_child(_tree)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	right.custom_minimum_size = Vector2(PAGE_MIN, 0)
	cols.add_child(right)
	_right = right
	_crumb = Label.new()
	_crumb.add_theme_color_override("font_color", UiStyle.INK_DIM)
	right.add_child(_crumb)
	_page_title = Label.new()
	_page_title.add_theme_font_size_override("font_size", 22)
	_page_title.add_theme_font_override("font", UiStyle.heading_font())
	_page_title.add_theme_color_override("font_color", UiStyle.INK_HEAD)
	right.add_child(_page_title)
	_block_picture = TextureRect.new()
	_block_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_block_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_block_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_block_picture.custom_minimum_size.y = GuideBlockPicture.SIZE
	_block_picture.hide()
	right.add_child(_block_picture)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(0, 260)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("default_color", UiStyle.INK)
	_text.meta_underlined = true
	_text.add_theme_constant_override("line_separation", LINE_GAP)
	_text.meta_clicked.connect(func(meta): follow(str(meta)))
	right.add_child(_text)
	_tech_panel = TechTreePanel.new()
	_tech_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tech_panel.visible = false
	right.add_child(_tech_panel)
	_tech_panel.setup()
	# the tree's one Filter menu stands beside the search box
	_tech_panel.filter_button.visible = false
	top.add_child(_tech_panel.filter_button)
	_tech_panel.open_page.connect(func(pg: String) -> void: open_page(pg))
	_tech_panel.list_requested.connect(func() -> void:
		_tech_list = true
		_show_text())
	_preview = PatternPreview.new()
	right.add_child(_preview)
	var nav := HBoxContainer.new()
	right.add_child(nav)
	_nav = nav
	_prev_btn = Button.new()
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.clip_text = true
	_prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prev_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_prev_btn.pressed.connect(func(): step_page(-1))
	nav.add_child(_prev_btn)
	_next_btn = Button.new()
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.clip_text = true
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_btn.pressed.connect(func(): step_page(1))
	nav.add_child(_next_btn)
	_update_nav()
	visible = false
	_fill_tree()


## Rows for the player's own pages: main connects them after setup() has filled
## the list, so it is filled again.
func list_own_pages() -> void:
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
	_filled_unread = unread.keys()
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
	if _tab == "guides":
		var ci0 := _tree.create_item(root)
		ci0.set_text(0, "Contents")
		ci0.set_metadata(0, GuideBook.CONTENTS)
		ci0.set_custom_color(0, UiStyle.INK_HEAD)
		if _page == GuideBook.CONTENTS:
			ci0.select(0)
	if journal_text.is_valid() and _tab == "guides":
		var ji := _tree.create_item(root)
		ji.set_text(0, "Your journal")
		ji.set_metadata(0, JOURNAL)
		ji.set_custom_color(0, Color(UiStyle.INK_LINK))
		if _page == JOURNAL:
			ji.select(0)
	if tech_text.is_valid() and _tab == "guides":
		var ti := _tree.create_item(root)
		ti.set_text(0, "Your tech tree")
		ti.set_metadata(0, TECH)
		ti.set_custom_color(0, Color(UiStyle.INK_LINK))
		if not unread.is_empty():
			ti.set_icon(0, unread_dot())
		if _page == TECH:
			ti.select(0)
	var here := GuideBook.chapter_of(_page)
	for ch in GuideBook.chapters():
		if str(ch.get("tab", "guides")) != _tab:
			continue
		var pages: Array = ch["pages"]
		var shown := pages
		var ci := _tree.create_item(root)
		ci.set_text(0, ch["title"])
		ci.set_custom_color(0, UiStyle.INK_HEAD)
		if ch.has("id"):
			# A written chapter's heading opens its contents page (Block, 2026-12-25).
			ci.set_metadata(0, GuideBook.contents_page(ch["id"]))
			ci.set_tooltip_text(0, str(ch.get("about", "")))
			if _page == GuideBook.contents_page(ch["id"]):
				ci.select(0)
		else:
			ci.set_selectable(0, false)
		# Every chapter is folded but the one being read, so the list is a
		# short table of chapters (Block, 2026-12-25: "easier to read").
		ci.collapsed = ch["title"] != here
		if ch.has("folders"):
			# Generated chapters come in folders (question 3005), folded.
			for f in ch["folders"]:
				var fi := _tree.create_item(ci)
				fi.set_text(0, "%s (%d)" % [f["title"], (f["pages"] as Array).size()])
				fi.set_selectable(0, false)
				fi.set_custom_color(0, UiStyle.INK_HEAD)
				fi.collapsed = true
				for p in f["pages"]:
					_page_item(fi, p)
					if unread.has(_page_output(p)):
						fi.set_icon(0, unread_dot())
						ci.set_icon(0, unread_dot())
			continue
		for p in shown:
			_page_item(ci, p)


func _page_item(parent: TreeItem, p: String) -> void:
	var it := _tree.create_item(parent)
	it.set_text(0, GuideBook.title(p) + ("  (planned)" if GuideBook.planned(p) else ""))
	it.set_metadata(0, p)
	if GuideBook.planned(p):
		it.set_custom_color(0, UiStyle.INK_DIM)
	if unread.has(_page_output(p)):
		it.set_icon(0, unread_dot())
	if p == _page:
		it.select(0)


## The item a "recipe:ID" or "item:ID" page is about, "" for any other page.
static func _page_output(page: String) -> String:
	if page.begins_with("item:"):
		return page.substr(5)
	if page.begins_with("recipe:"):
		return str(GameData.recipe(page.substr(7)).get("output", ""))
	return ""


## The unread dot: a small amber disc, drawn once per panel (not kept in
## Engine metadata, which outlives the renderer).
func unread_dot() -> Texture2D:
	if _dot != null:
		return _dot
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	for y in 10:
		for x in 10:
			var a := clampf(4.5 - Vector2(x - 4.5, y - 4.5).length(), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.95, 0.62, 0.16, a))
	_dot = ImageTexture.create_from_image(img)
	return _dot


## Look at what is unread: the drawn tree takes each box as it is picked, and
## leaving the guide after seeing the tree takes all of them.
func _mark_seen(ids: Array) -> void:
	if unread.is_empty() or not on_seen.is_valid():
		return
	var had := unread.size()
	on_seen.call(ids)
	if unread.size() != had:
		_fill_tree()


## The tech tree boxes holding something unread (TechTreePanel.unread).
func _unread_boxes() -> Dictionary:
	var of: Dictionary = TechGraph.graph().get("of", {})
	var out := {}
	for id in unread:
		if of.has(id):
			out[of[id]] = true
	return out


func _on_box_seen(box: Variant) -> void:
	_mark_seen(TechGraph.graph()["nodes"].get(box, {}).get("members", [box]))


## Show the list of one tab's chapters ("guides", "mechanics", "blocks", "items"),
## as a page opened elsewhere does for its own tab. A search's results stay.
func show_tab(id: String) -> void:
	var i := -1
	var all := GuideBook.tabs()
	for k in all.size():
		if str(all[k]["id"]) == id:
			i = k
	if i < 0 or (id == _tab and _tabs.current_tab == i):
		return
	_tab = id
	_quiet = true
	_tabs.current_tab = i
	_quiet = false
	if not searching():
		_fill_tree()


func current_tab() -> String:
	return _tab


## A tab clicked: its chapters, folded but the one being read; a search is cleared.
func _on_tab_changed(i: int) -> void:
	if _quiet:
		return
	var all := GuideBook.tabs()
	if i < 0 or i >= all.size():
		return
	_tab = str(all[i]["id"])
	if searching():
		_search.text = ""
		_hits = {}
	_fill_tree()
	if GuideBook.tab_of(_page) == _tab:
		_select_in_tree(_page)
	elif _tree.get_root() != null and _tree.get_root().get_first_child() != null:
		_tree.scroll_to_item(_tree.get_root().get_first_child())


func _on_tree_selected() -> void:
	if _quiet:
		return
	var it := _tree.get_selected()
	if it != null and it.get_metadata(0) != null:
		var p := str(it.get_metadata(0))
		if p != _page:
			open_page(p)


## Show a page ("entry:ID", "recipe:ID" or "item:ID").
func open_page(page: String, remember := true) -> void:
	if visible and page != _page and (_special(page) or GuideBook.exists(page)):
		UiSounds.play(self, "ui_page")
	if _special(page):
		if remember and _page != "" and _page != page:
			_history.append(_page)
			_forward.clear()
		_page = page
		_full = false
		_page_title.text = "Your journal" if page == JOURNAL else "Your tech tree"
		_show_text()
		_text.scroll_to_line(0)
		_preview.show_pattern({}, "")
		_update_nav()
		show_tab("guides")
		_select_in_tree(page)
		return
	if not GuideBook.exists(page):
		return
	if unread.has(_page_output(page)):
		_mark_seen([_page_output(page)])
	if remember and _page != "" and _page != page:
		_history.append(_page)
		_forward.clear()
	if page != _page:
		_full = false
	_page = page
	_page_title.text = GuideBook.title(page)
	_show_text()
	_text.scroll_to_line(0)
	var pat := GuideBook.pattern(page)
	_preview.show_pattern(pat, GameData.recipe(page.get_slice(":", 1)).get("input", "") if not pat.is_empty() else "")
	_update_nav()
	show_tab(GuideBook.tab_of(page))
	_select_in_tree(page)


## The player's own pages (journal, tech tree), shown from main's callables.
func _special(page: String) -> bool:
	return (page == JOURNAL and journal_text.is_valid()) or (page == TECH and tech_text.is_valid())


## A link in the page: another page, a section of this one ("sec:N"), or the
## rest of its long lists (GuideBook.MORE).
func follow(meta: String) -> void:
	if meta == TECH_LIST_LINK:
		_tech_list = false
		_show_text()
		return
	if meta == GuideBook.MORE:
		_full = true
		var at := _text.get_v_scroll_bar().value
		_show_text()
		if is_inside_tree():
			await get_tree().process_frame
			_text.get_v_scroll_bar().value = at
		return
	if meta.begins_with("sec:"):
		var k := int(meta.get_slice(":", 1))
		if k >= 0 and k < _sections.size():
			_text.scroll_to_paragraph(_sections[k])
		return
	open_page(meta)


func _show_block_picture() -> void:
	_block_picture.texture = GuideBlockPicture.for_page(_page) if visible else null
	_block_picture.visible = _block_picture.texture != null
	# Keep the minimum column height unchanged on short displays.
	_text.custom_minimum_size.y = 260 - GuideBlockPicture.SIZE if _block_picture.visible else 260


func _show_text() -> void:
	_show_block_picture()
	_sections.clear()
	var tree_on := _page == TECH and tech_text.is_valid() and tech_state.is_valid() and not _tech_list
	_text.visible = not tree_on
	_tech_panel.visible = tree_on
	_tech_panel.filter_button.visible = tree_on
	# The drawn tree takes the whole book (Block, 2026-12-28: it "needs a lot
	# more polishing"): the page list comes back for a search, or with Contents.
	var list_on := not tree_on or searching()
	var relay := list_on != _left.visible
	_left.visible = list_on
	_crumb.visible = not tree_on
	_nav.visible = not tree_on
	_page_title.visible = not tree_on
	if tree_on != _wide or relay:
		_wide = tree_on
		if visible:
			fit_screen()
			_refit_next_frame()
	if tree_on:
		_tech_seen = true
		# A tree without the dot hook ignores these.
		_tech_panel.set("unread", _unread_boxes())
		_tech_panel.set("on_seen", _on_box_seen)
		_tech_panel.refresh(tech_state.call())
		return
	if _page == JOURNAL and journal_text.is_valid():
		_text.text = str(journal_text.call())
		return
	if _page == TECH and tech_text.is_valid():
		var body_t := str(tech_text.call())
		if tech_state.is_valid():
			body_t = "[url=%s]%s[/url]\n\n%s" % [TECH_LIST_LINK, TechGraph.label("tree"), body_t]
		_text.text = body_t
		return
	var body := GuideBook.text(_page, _full)
	# keys as the pad's buttons while it is in use
	if PadPrompts.active() or not _page in KeyBinds.PAD_PAGES:
		body = PadPrompts.words(body)
	body = _with_contents(body, PadPrompts.words(GuideBook.summary(_page)))
	_text.text = GuideBook.highlight(body, str(_found_now()["query"])) if searching() else body


## Lay a page out to read easily (Block, 2026-12-25): its summary line first,
## a paragraph that opens with a bold lead ending in "." or ":" shown as a
## heading on its own line, and an "On this page" line of links to the page's
## sections (paragraphs that open with a bold heading) at its top when it has
## SECTIONS_MIN or more. Notes the paragraph each section is shown at.
func _with_contents(body: String, about := "") -> String:
	var lines := body.split("\n")
	var names := PackedStringArray()
	var at: Array[int] = []
	var out := PackedStringArray()
	var tags := RegEx.new()
	tags.compile("\\[[^\\]]*\\]")
	for i in lines.size():
		var ln := lines[i]
		if not ln.begins_with("[b]") or not ln.contains("[/b]"):
			out.append_array(_short_paragraphs(ln))
			continue
		var lead := ln.substr(3, ln.find("[/b]") - 3)
		var name := tags.sub(lead, "", true).strip_edges().trim_suffix(":").trim_suffix(".").strip_edges()
		if name == "":
			out.append_array(_short_paragraphs(ln))
			continue
		names.append(name if name.length() <= SECTION_CHARS else name.left(SECTION_CHARS - 1) + "…")
		at.append(out.size())
		var stripped := lead.strip_edges()
		if (stripped.ends_with(".") or stripped.ends_with(":")) and not lead.contains("[") and lead.length() <= 60:
			out.append(_heading(name))
			var rest := ln.substr(ln.find("[/b]") + 4).strip_edges()
			if rest != "":
				out.append_array(_short_paragraphs(rest))
		else:
			out.append_array(_short_paragraphs(ln))
	var head := PackedStringArray()
	if about != "":
		head.append("[i][color=%s]%s[/color][/i]" % [UiStyle.INK_DIM.to_html(false), about])
		head.append("")
	if names.size() >= SECTIONS_MIN:
		var links := PackedStringArray()
		for k in names.size():
			links.append("[color=%s][url=sec:%d]%s[/url][/color]" % [UiStyle.INK_LINK, k, names[k]])
		head.append("[i]On this page:[/i] %s" % "  ·  ".join(links))
		head.append("")
		for k in names.size():
			_sections.append(at[k] + head.size())
	head.append_array(_bullet_lists(out))
	return "\n".join(head)


## A long paragraph cut into short ones of a few sentences each, with a
## blank line between (Block, 2026-12-25: "less massive blocks of text").
## Cuts only between sentences, outside any BBCode tag pair; tables,
## lists and pictures stay whole.
static func _short_paragraphs(ln: String) -> PackedStringArray:
	var out := PackedStringArray([ln])
	if ln.length() <= PARA_MAX or ln.begins_with("[ul]") or ln.begins_with("[table") or ln.begins_with("[center]") or ln.contains("[cell]"):
		return out
	var cuts: Array[int] = []
	var depth := 0
	var i := 0
	while i < ln.length() - 2:
		var c := ln[i]
		if c == "[":
			var close := ln.find("]", i)
			if close < 0:
				break
			var tag := ln.substr(i + 1, close - i - 1)
			if tag.begins_with("/"):
				depth -= 1
			elif not tag.begins_with("img"):
				depth += 1
			i = close + 1
			continue
		if depth == 0 and (c == "." or c == "?" or c == "!") and ln[i + 1] == " ":
			var nx := ln[i + 2]
			if nx == nx.to_upper() and nx != nx.to_lower() or nx == "[":
				cuts.append(i + 1)
		i += 1
	out.clear()
	var start := 0
	for at in cuts:
		if at - start >= PARA_AIM and ln.length() - at >= PARA_MIN_LEFT:
			if not out.is_empty():
				out.append("")
			out.append(ln.substr(start, at - start).strip_edges())
			start = at
	if not out.is_empty():
		out.append("")
	out.append(ln.substr(start).strip_edges())
	return out


## Runs of "  •  " lines (the generated tables) as one list, so a long line
## wraps under its own text instead of under the bullet. Keeps the line count.
static func _bullet_lists(lines: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var run := PackedStringArray()
	for ln in lines + PackedStringArray([""]):
		if ln.begins_with(BULLET):
			run.append(ln.trim_prefix(BULLET))
			continue
		if not run.is_empty():
			out.append("[ul]" + "\n".join(run) + "[/ul]")
			run.clear()
		out.append(ln)
	out.resize(out.size() - 1)
	return out


## A section heading on its own line, in the heading font.
func _heading(name: String) -> String:
	return "[font=%s][font_size=%d][color=%s]%s[/color][/font_size][/font]" % [UiStyle.FONT_HEAD, TextSize.px(HEADING_SIZE), UiStyle.INK_HEAD.to_html(false), name]


## The Back and Forward buttons, the chapter line and Previous and Next.
func _update_nav() -> void:
	_back.disabled = _history.is_empty()
	_fwd.disabled = _forward.is_empty()
	var nb: Array[String] = ["", ""]
	if not _special(_page):
		nb = GuideBook.neighbours(_page)
	_crumb.text = ""
	if _page == GuideBook.CONTENTS:
		_crumb.text = "Field guide"
	elif _page.begins_with("chapter:"):
		_crumb.text = "Chapter contents"
	elif _page != "" and not _special(_page):
		var folder := GuideBook.folder_of(_page)
		_crumb.text = GuideBook.chapter_of(_page) + ("  ›  " + folder if folder != "" else "")
	_prev_btn.text = "< " + GuideBook.title(nb[0]) if nb[0] != "" else ""
	_prev_btn.disabled = nb[0] == ""
	_next_btn.text = GuideBook.title(nb[1]) + " >" if nb[1] != "" else ""
	_next_btn.disabled = nb[1] == ""


## Previous (-1) or Next (1) page in reading order.
func step_page(dir: int) -> void:
	var nb := GuideBook.neighbours(_page)
	var to: String = nb[0] if dir < 0 else nb[1]
	if to != "":
		open_page(to)


## The page's text as shown (BBCode), for tests.
func shown_text() -> String:
	return _text.text


func _select_in_tree(page: String) -> void:
	if _tree.get_root() == null:
		return
	var it := _find_item(_tree.get_root(), page)
	if it == null:
		return
	_quiet = true
	# Its folder and chapter open first: an item selected while folded away
	# isn't drawn as selected once they open.
	var up0 := it.get_parent()
	while up0 != null:
		up0.collapsed = false
		up0 = up0.get_parent()
	it.select(0)
	if not searching():
		# Fold the other chapters, open this one (and its folder).
		var top := it
		while top.get_parent() != null and top.get_parent() != _tree.get_root():
			top = top.get_parent()
		var ch := _tree.get_root().get_first_child()
		while ch != null:
			if ch != top:
				ch.collapsed = true
			ch = ch.get_next()
		top.collapsed = false
	var up := it.get_parent()
	while up != null:
		up.collapsed = false
		up = up.get_parent()
	_quiet = false
	# The chapter's heading first, so it stays in view above the page when both fit.
	var head := it
	while head.get_parent() != null and head.get_parent() != _tree.get_root():
		head = head.get_parent()
	_tree.scroll_to_item(head)
	_tree.scroll_to_item(it)


func _find_item(under: TreeItem, page: String) -> TreeItem:
	var it := under.get_first_child()
	while it != null:
		if it.get_metadata(0) != null and str(it.get_metadata(0)) == page:
			return it
		var deeper := _find_item(it, page)
		if deeper != null:
			return deeper
		it = it.get_next()
	return null


func go_back() -> void:
	if _history.is_empty():
		return
	if _page != "":
		_forward.append(_page)
	open_page(_history.pop_back(), false)


func go_forward() -> void:
	if _forward.is_empty():
		return
	if _page != "":
		_history.append(_page)
	open_page(_forward.pop_back(), false)


## Up or Down: the page above or below the selected one in the list (search
## results too), skipping headings and folded folders.
func move_in_list(dir: int) -> void:
	var it := _tree.get_selected()
	if it == null:
		it = _tree.get_root().get_first_child() if _tree.get_root() != null else null
		if it != null and it.get_metadata(0) != null:
			open_page(str(it.get_metadata(0)))
			return
	while it != null:
		it = it.get_next_visible() if dir > 0 else it.get_prev_visible()
		if it != null and it.is_selectable(0) and it.get_metadata(0) != null:
			open_page(str(it.get_metadata(0)))
			_tree.scroll_to_item(it)
			return


func _on_search_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event.keycode == KEY_UP or event.keycode == KEY_DOWN):
		move_in_list(-1 if event.keycode == KEY_UP else 1)
		_search.accept_event()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_search.accept_event()
		close_requested.emit()


func current_page() -> String:
	return _page


func open_on(page := "") -> void:
	if not visible and unread.keys() != _filled_unread:
		_fill_tree()   # found while the guide was closed: dot their rows
	var fresh := page == ""
	if page == "" and _page == "":
		page = GuideBook.CONTENTS
	if not visible:
		UiSounds.play(self, "ui_page")
	visible = true
	if page != "":
		open_page(page)
	elif _page.begins_with("block:"):
		_show_block_picture()
	if fresh:
		show_tab(GuideBook.tab_of(_page))
		_fold_all()
	fit_screen()
	_refit_next_frame()


## Every chapter folded: the guide begins with the list of chapters only
## (Block, 2026-12-25: "The left side tabs need to be expandable and begin collapsed").
func _fold_all() -> void:
	if _tree.get_root() == null or searching():
		return
	_quiet = true
	var it := _tree.get_root().get_first_child()
	while it != null:
		it.collapsed = true
		it = it.get_next()
	_quiet = false
	_tree.scroll_to_item(_tree.get_root().get_first_child())


func _ready() -> void:
	get_viewport().size_changed.connect(_on_screen_resized)


## The search index is built in the background from the start of a world, a
## few pages a frame from the frame's shared budget (FrameBudget), so the
## first search, or the first G on something aimed at, doesn't stop the game
## for 3 to 4 seconds (the bug hunt, 2026-12-24). Again after the units change.
func _process(_delta: float) -> void:
	if GuideBook.index_ready():
		return
	var t0 := Time.get_ticks_usec()
	GuideBook.index_some(FrameBudget.take(INDEX_BUDGET_US))
	FrameBudget.spend(t0)
	FrameTimes.add("field guide search index", t0)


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
	var room := want.x - (list_w if _left.visible else 0.0) - 90.0   # the binding, page margins and column gap
	_right.custom_minimum_size.x = maxf(PAGE_MIN, room if _wide else minf(room, READ_WIDTH * TextSize.factor()))
	size = Vector2.ZERO
	var least := get_combined_minimum_size()
	size = Vector2(maxf(want.x, least.x), maxf(want.y, least.y))
	position = ((vp - size) * 0.5).round()


## Fit the guide again a frame later, once its columns have their widths.
## The tech tree's heading wraps to its width, so measured before the page
## column is laid out (the guide opened straight onto the tree) it asked for
## one word a line: the guide grew about 2,800 px tall and the tree was drawn
## off screen, a blank page (build 15's picture tour on Kyle's card, 2026-12-26).
## A Control never shrinks below the size it was given, so it is measured again.
func _refit_next_frame() -> void:
	if _refit_waiting or not is_inside_tree():
		return
	_refit_waiting = true
	await get_tree().process_frame
	_refit_waiting = false
	if visible:
		fit_screen()


func open() -> void:
	open_on("")


## Ctrl+F or / jumps to the search box while the guide is open.
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed:
		return
	var k := event as InputEventKey
	if (k.keycode == KEY_UP or k.keycode == KEY_DOWN) and not k.alt_pressed:
		move_in_list(-1 if k.keycode == KEY_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if k.echo:
		return
	if (k.keycode == KEY_F and k.ctrl_pressed) or k.keycode == KEY_SLASH:
		_search.grab_focus()
		_search.select_all()
		get_viewport().set_input_as_handled()
	elif k.alt_pressed and (k.keycode == KEY_LEFT or k.keycode == KEY_RIGHT):
		if k.keycode == KEY_LEFT:
			go_back()
		else:
			go_forward()
		get_viewport().set_input_as_handled()


## The mouse's back and forward buttons.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton) or not event.pressed:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_XBUTTON1:
		go_back()
		get_viewport().set_input_as_handled()
	elif mb.button_index == MOUSE_BUTTON_XBUTTON2:
		go_forward()
		get_viewport().set_input_as_handled()


func close() -> void:
	if _tech_seen:
		_tech_seen = false
		_mark_seen(unread.keys())
	visible = false
	if _search.is_inside_tree():
		_search.release_focus()
	# The guide reopens on the full list at the last page, not on an old search (question 3004).
	if searching():
		_search.text = ""
		_on_search_changed()
	_show_block_picture()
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
