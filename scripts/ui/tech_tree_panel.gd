class_name TechTreePanel
extends VBoxContainer
## The field guide's drawn tech tree page (asked for by Block, 2026-12-26;
## chapter pages, 2026-12-28): leather tabs for an overview of the turning
## points and one page per age (`TechTreeView`), across the whole book, and,
## once a box is picked, a card beside it with the next steps to it, what it
## needs and what it opens. The Show choices are one "Filter" menu, which the
## guide puts beside its search box (`filter_button`).
## Only reveals: nothing is locked (Kyle's design, Block's question 8).
##
## `refresh` takes what the player has: {"known": {item id: true}, "made":
## {item id: true}} (`TechTree.known` and `TechTree.made_set`), so the page
## reads the same on the host and on a co-op client.

signal open_page(page: String)
signal list_requested

## Boxes with something newly unlocked ({box id: true}), drawn with a dot;
## `on_seen` is called with the box id when one is picked. Both are filled by
## the unlock notes and work empty.
var unread: Dictionary = {}
var on_seen := Callable()

const STEPS := 3   # next steps named at once
const CARD_W := 320.0
const ICON_PX := 22     # pictures in the card's lists
const OPENS_MAX := 10   # names listed under Opens; the rest are counted
const MENU_NEXT := 100   # the Filter menu's ids: the Show choices,
const MENU_ENDS := 200   # finished goods,
const MENU_ALL_ON := 201   # every segment on
const MENU_LIST := 202   # and the list view; segments are their index
const MODES := [TechGraph.MODE_NEXT, TechGraph.MODE_FOUND, TechGraph.MODE_ALL]

var filter_button: MenuButton   # the guide puts it beside its search box
var _view: TechTreeView
var _info: RichTextLabel
var _head: RichTextLabel
var _card: PanelContainer
var _card_icon: TextureRect
var _card_name: Label
var _card_state: Label
var _tabs := {}   # page id -> Button
var parts_button: Button
var _tab := ""   # the page shown, "" until one is chosen
var _asked := ""   # a box asked for by name, drawn whatever the filter says
var _seg_ids: Array[String] = []
var _seg_names: Array[String] = []
var _pin_button: Button
var _snap := {}
var _states := {}
var _pending_fit := true
var _done_open := false   # the card's finished steps are listed out
var _card_nid := ""


func setup() -> void:
	add_theme_constant_override("separation", 6)
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 4)
	bar.add_theme_constant_override("v_separation", 4)
	add_child(bar)
	var contents := _button("‹ " + TechGraph.label("contents"))
	contents.pressed.connect(func() -> void: open_page.emit(GuideBook.CONTENTS))
	bar.add_child(contents)
	bar.add_child(_gap(14))
	var group := ButtonGroup.new()
	for id: String in TechPages.ids():
		var tab := _tab_button(TechGraph.label("overview") if id == TechPages.OVERVIEW else TechGraph.era_tab(id))
		tab.button_group = group
		tab.pressed.connect(show_tab.bind(id))
		bar.add_child(tab)
		_tabs[id] = tab
	# straight down to the building parts under a long page
	bar.add_child(_gap(14))
	parts_button = _button(TechGraph.label("building_jump"))
	parts_button.pressed.connect(func() -> void: _view.show_parts())
	parts_button.visible = false
	bar.add_child(parts_button)
	_head = _rich(false)
	add_child(_head)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	_view = TechTreeView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.custom_minimum_size = Vector2(320, 240)
	_view.picked.connect(_show_info)
	_view.jump.connect(go_to)
	_view.resized.connect(_on_view_resized)
	body.add_child(_view)
	_build_card(body)
	_build_filter()


## One "Filter" menu for what is drawn: the Show choice, finished goods, the
## segments and the list view.
func _build_filter() -> void:
	filter_button = MenuButton.new()
	filter_button.text = TechGraph.label("filter") + "  ▾"
	filter_button.flat = false
	filter_button.focus_mode = Control.FOCUS_NONE
	var pop := filter_button.get_popup()
	pop.hide_on_checkable_item_selection = false
	for i in MODES.size():
		pop.add_radio_check_item(TechGraph.label("mode_" + str(MODES[i])), MENU_NEXT + i)
		pop.set_item_checked(pop.get_item_index(MENU_NEXT + i), TechPrefs.mode() == MODES[i])
	pop.add_separator()
	pop.add_check_item(TechGraph.label("ends"), MENU_ENDS)
	pop.set_item_checked(pop.get_item_index(MENU_ENDS), TechPrefs.ends())
	pop.add_separator()
	var off := TechPrefs.off()
	for seg in TechGraph.graph()["segments"]:
		pop.add_check_item(str(seg["name"]), _seg_ids.size())
		pop.set_item_checked(pop.get_item_index(_seg_ids.size()), not off.has(str(seg["id"])))
		_seg_ids.append(str(seg["id"]))
		_seg_names.append(str(seg["name"]))
	pop.add_item(TechGraph.label("all_on"), MENU_ALL_ON)
	pop.add_separator()
	pop.add_item(TechGraph.label("list"), MENU_LIST)
	pop.id_pressed.connect(_on_menu)


## The card beside the tree: the picked box's picture, name and state, then
## the text about it.
func _build_card(into: Control) -> void:
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(CARD_W, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.945, 0.893, 0.757)
	sb.border_color = TechTreeView.CANVAS_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	_card.add_theme_stylebox_override("panel", sb)
	_card.visible = false
	into.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_card.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	_card_icon = TextureRect.new()
	_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_card_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card_icon.custom_minimum_size = Vector2(52, 52)
	top.add_child(_card_icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	_card_name = _heading("")
	_card_name.add_theme_font_size_override("font_size", 18)
	_card_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(_card_name)
	_card_state = Label.new()
	_card_state.add_theme_font_override("font", UiStyle.font(true))
	_card_state.add_theme_font_size_override("font_size", 13)
	_card_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(_card_state)
	var close := _button("×")
	close.custom_minimum_size = Vector2(30, 30)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(func() -> void: _view.select(""))
	top.add_child(close)
	_pin_button = _button("")
	_pin_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pin_button.pressed.connect(_on_pin)
	col.add_child(_pin_button)
	col.add_child(HSeparator.new())
	_info = _rich(true)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_info)


func _button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	return b


## A leather tab: dark until it is the page shown, then edged in gold.
func _tab_button(t: String) -> Button:
	var b := _button(t)
	b.toggle_mode = true
	b.add_theme_font_override("font", UiStyle.font(true))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var on: bool = str(state).ends_with("pressed")
		var sb := UiStyle.art_box("slot_selected" if on else ("slot_hover" if state == "hover" else "slot_normal"), Vector4(14, 5, 14, 5))
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", UiStyle.TEXT)
	b.add_theme_color_override("font_hover_color", UiStyle.TEXT)
	b.add_theme_color_override("font_pressed_color", UiStyle.ACCENT)
	b.add_theme_color_override("font_hover_pressed_color", UiStyle.ACCENT)
	return b


func _gap(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _heading(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UiStyle.heading_font())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", UiStyle.INK_HEAD)
	return l


func _rich(scroll: bool) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = not scroll
	r.scroll_active = scroll
	r.meta_underlined = true
	r.add_theme_color_override("default_color", UiStyle.INK)
	r.add_theme_constant_override("line_separation", 3)
	r.meta_clicked.connect(_on_meta)
	return r


## Show what the player has (see the class comment) and redraw.
func refresh(snap: Dictionary) -> void:
	_snap = snap
	_rebuild(true)


## Show a tab's page.
func show_tab(id: String) -> void:
	_tab = id
	_asked = ""
	_rebuild(true)


## Show box `nid` on its age's page and pick it.
func go_to(nid: String) -> void:
	var g := TechGraph.graph()
	if not (g["nodes"] as Dictionary).has(nid) or (bool(g["nodes"][nid]["leaf"]) and not bool(g["nodes"][nid].get("part", false))):
		return
	_tab = str(g["nodes"][nid]["era"])
	_asked = nid
	_rebuild(true)
	if _view.has(nid):
		_view.select(nid)
		_view.keep_in_view(nid)


## The page a freshly opened tree starts on: the pinned project's next step,
## else the overview.
func _start_tab(g: Dictionary) -> String:
	var own := TechPin.next_boxes(g, _snap.get("known", {}), TechPin.pinned(_seed()))
	if not own.is_empty() and not bool(g["nodes"][own[0]]["leaf"]):
		return str(g["nodes"][own[0]]["era"])
	return TechPages.OVERVIEW


func _rebuild(refit: bool) -> void:
	var g := TechGraph.graph()
	var kn: Dictionary = _snap.get("known", {})
	var made: Dictionary = _snap.get("made", {})
	_states = TechGraph.states(g, kn, made)
	var mode := TechPrefs.mode()
	var vis := TechGraph.visible(g, _states, mode, TechPrefs.off(), TechPrefs.ends())
	# What a box one thing short names on its card is drawn beside it, and
	# so is what the asked-for box is made from.
	if _asked != "":
		vis[_asked] = true
	for nid: String in vis.keys():
		if nid == _asked or str((_states[nid] as Dictionary)["s"]) == TechGraph.SHORT:
			for p: String in g["nodes"][nid]["main"]:
				if not bool(g["nodes"][p]["leaf"]):
					vis[p] = true
	if _tab == "":
		_tab = _start_tab(g)
	(_tabs[_tab] as Button).button_pressed = true
	_view.unread = unread
	_view.pinned = TechPin.pinned(_seed())
	_view.set_data(g, _states, vis, _tab, mode != TechGraph.MODE_ALL)
	_update_counts(g, mode)
	_update_head(g, kn)
	parts_button.visible = _view.has_parts()
	_show_info(_view.selected)
	if refit:
		_pending_fit = true
		_fit_if_sized()


func _fit_if_sized() -> void:
	if _pending_fit and _view.size.x > 40.0 and _view.size.y > 40.0:
		_pending_fit = false
		# Open where the player's own project goes on.
		var own := TechPin.next_boxes(TechGraph.graph(), _snap.get("known", {}), TechPin.pinned(_seed()))
		_view.frame(own[0] if not own.is_empty() else "")


func _on_view_resized() -> void:
	if _pending_fit:
		_fit_if_sized()
	else:
		# the card opening or closing changes the room: refit, the picked box in view
		_view.frame(_view.selected)


func _seed() -> int:
	return int(_snap.get("seed", 0))


## Pin the picked box as the project, or take its pin down.
func _on_pin() -> void:
	var nid := _view.selected
	if nid == "":
		return
	TechPin.set_pin(_seed(), "" if TechPin.pinned(_seed()) == nid else nid)
	_view.pinned = TechPin.pinned(_seed())
	_view.queue_redraw()
	_update_head(TechGraph.graph(), _snap.get("known", {}))
	_show_info(nid)


## Segment names with how many boxes each has in this Show choice.
func _update_counts(g: Dictionary, mode: String) -> void:
	var all_seg := TechGraph.visible(g, _states, mode, {}, TechPrefs.ends())
	var count := {}
	for nid in all_seg:
		var n: Dictionary = g["nodes"][nid]
		if not bool(n["leaf"]):
			count[n["seg"]] = int(count.get(n["seg"], 0)) + 1
	var pop := filter_button.get_popup()
	for i in _seg_ids.size():
		pop.set_item_text(pop.get_item_index(i), "%s (%d)" % [_seg_names[i], int(count.get(_seg_ids[i], 0))])


## The line over the tree: the player's own pinned project (the page names no
## goal of its own; Block, 2026-12-28), then the counts.
func _update_head(g: Dictionary, kn: Dictionary) -> void:
	var t := TechTree.count_line(kn, TechTree.unlocked(kn).size())
	var nid := TechPin.pinned(_seed())
	var lead := TechGraph.label("pick")
	if TechGraph.next_try(g, _states) == "":
		lead = TechGraph.label("nothing_next")
	var lines := TechPin.next_lines(g, kn, nid)
	if not lines.is_empty():
		lead = "%s: [url=node:%s]%s[/url] (%s)" % [TechGraph.label("pinned"), nid, g["nodes"][nid]["name"], ", ".join(lines)]
	_head.text = "[b]%s[/b]     [color=#6b5640]%s[/color]" % [lead, t]


func _on_menu(id: int) -> void:
	var pop := filter_button.get_popup()
	var at := pop.get_item_index(id)
	if id == MENU_LIST:
		list_requested.emit()
		return
	if id >= MENU_NEXT and id < MENU_NEXT + MODES.size():
		for i in MODES.size():
			pop.set_item_checked(pop.get_item_index(MENU_NEXT + i), MENU_NEXT + i == id)
		TechPrefs.set_mode(str(MODES[id - MENU_NEXT]))
	elif id == MENU_ENDS:
		pop.set_item_checked(at, not pop.is_item_checked(at))
		TechPrefs.set_ends(pop.is_item_checked(at))
	else:
		if id == MENU_ALL_ON:
			for i in _seg_ids.size():
				pop.set_item_checked(pop.get_item_index(i), true)
		else:
			pop.set_item_checked(at, not pop.is_item_checked(at))
		var off := {}
		for i in _seg_ids.size():
			if not pop.is_item_checked(pop.get_item_index(i)):
				off[_seg_ids[i]] = true
		TechPrefs.set_off(off)
	_rebuild(true)


func _on_meta(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("node:"):
		var nid := m.substr(5)
		if _view.has(nid):
			_view.select(nid)
			_view.keep_in_view(nid)
		else:
			go_to(nid)
	elif m.begins_with("go:"):
		go_to(m.substr(3))
	elif m == "done":
		_done_open = not _done_open
		_show_info(_view.selected)
	elif m.begins_with("page:"):
		open_page.emit(m.substr(5))


func _ref(nid: String, g: Dictionary) -> String:
	var n: Dictionary = g["nodes"][nid]
	if _sealed(nid):
		return TechGraph.label("unknown")
	var mark := ""
	match str((_states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR)):
		TechGraph.MADE, TechGraph.HAVE:
			mark = "✓ "
	if _view.vis.has(nid) and not bool(n["leaf"]):
		return "%s[url=node:%s]%s[/url]" % [mark, nid, n["name"]]
	return mark + str(n["name"])


## A box's picture in the card's lists (nothing for a box still unknown).
func _picture(nid: String) -> void:
	if _sealed(nid):
		return
	var tex := BlockTextures.icon(str(TechGraph.graph()["nodes"][nid]["icon"]))
	if tex != null:
		_info.add_image(tex, ICON_PX, ICON_PX)
		_info.append_text(" ")


## Is a box's name still hidden? A sealed box on the page is, and so is a
## thing not yet found that no box on the page names.
func _sealed(nid: String) -> bool:
	if not _view.mask_far or _state_of(nid) != TechGraph.FAR or _view.named(nid):
		return false
	return not _view.vis.has(nid) or not bool(TechGraph.graph()["nodes"][nid]["leaf"])


func _state_of(nid: String) -> String:
	return str((_states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR))


func _title(t: String) -> void:
	var gap := "" if _info.get_parsed_text() == "" else "\n"
	_info.append_text(gap + "[color=#593c24][b]%s[/b][/color]\n" % t)


## One named box a line, each with its picture.
func _list(ids: Array, pre := "") -> void:
	var g := TechGraph.graph()
	for nid in ids:
		_info.append_text("  ")
		_picture(str(nid))
		_info.append_text(pre + _ref(str(nid), g) + "\n")


## The card beside the tree: the way to the picked box in the order to do it,
## what it needs and what it opens.
func _show_info(nid: String) -> void:
	var g := TechGraph.graph()
	_info.clear()
	if nid == "" or not (g["nodes"] as Dictionary).has(nid):
		_card.visible = false
		return
	_card.visible = true
	if nid != _card_nid:
		_done_open = false
		_card_nid = nid
	if unread.has(nid):
		unread.erase(nid)
		_view.queue_redraw()
		if on_seen.is_valid():
			on_seen.call(nid)
	var n: Dictionary = g["nodes"][nid]
	var st: Dictionary = _states.get(nid, {})
	var s := str(st.get("s", TechGraph.FAR))
	_card_icon.texture = BlockTextures.icon(str(n["icon"]))
	_card_name.text = str(n["name"])
	_card_state.text = str(n["ready"]) if s == TechGraph.READY and n.has("ready") else TechGraph.label("state_" + s)
	var state_col: Color = {TechGraph.MADE: TechTreeView.COL_MADE.darkened(0.2), TechGraph.READY: TechTreeView.COL_READY.darkened(0.4),
		TechGraph.SHORT: TechTreeView.COL_SHORT}.get(s, UiStyle.INK_DIM)
	_card_state.add_theme_color_override("font_color", state_col)
	var have := s == TechGraph.MADE or s == TechGraph.HAVE
	_pin_button.visible = not have or TechPin.pinned(_seed()) == nid
	_pin_button.text = TechGraph.label("unpin" if TechPin.pinned(_seed()) == nid else "pin")
	var miss: Array = st.get("miss", [])
	if not miss.is_empty() and s != TechGraph.FAR:
		_info.append_text("[color=#a8552f][b]Still needed: %s[/b][/color]\n" % ", ".join(PackedStringArray(miss)))
		for pair in TechGraph.missing_clues(g, miss):
			_info.append_text("[color=#6b5640][i]%s: %s[/i][/color]\n" % [pair[0], pair[1]])
	if not have and TechGraph.clue(nid) != "":
		_info.append_text("[color=#6b5640][i]%s[/i][/color]\n" % TechGraph.clue(nid))
	if bool(n.get("part", false)):
		var takes := TechBuilding.takes(nid)
		if takes != "":
			_info.append_text("[b]%s[/b] %s\n" % [TechGraph.label("takes"), takes])
	if str(n.get("about", "")) != "":
		_info.append_text(str(n["about"]) + "\n")
	if _tab == TechPages.OVERVIEW:
		_info.append_text("[url=go:%s]%s[/url]\n" % [nid, TechGraph.label("show_on") % TechGraph.era_tab(str(n["era"]))])
	var way := TechGraph.way_to(g, nid)
	if way.size() > 1 and not have:
		_way_list(g, way)
	var needs: Array = []
	var tools: Array = []
	for src in n["ins"]:
		(tools if str(n["ins"][src]) == "tool" else needs).append(str(src))
	needs.sort()
	tools.sort()
	# Where any one of a few things will do (copper from ore, grains or
	# nuggets), they are listed apart from what is always needed.
	var either: Array = []
	if bool(n.get("any_of", false)):
		either = needs.filter(func(src: String) -> bool: return not _every_way(g, n, src))
		needs = needs.filter(func(src: String) -> bool: return not either.has(src))
	if not needs.is_empty() or not tools.is_empty() or not either.is_empty():
		_title(TechGraph.label("needs"))
		if not either.is_empty():
			_info.append_text("  " + TechGraph.label("needs_one") + ":\n")
			_list(either, "  ")
		_list(needs)
		_list(tools, "tool: ")
	if not (n["does"] as Array).is_empty():
		_title(TechGraph.label("works_as"))
		_info.append_text("  " + ", ".join(PackedStringArray(n["does"])) + "\n")
	var opens: Array = []
	var hidden := 0
	for o in n["outs"]:
		if _state_of(str(o)) == TechGraph.FAR and _view.mask_far and not _view.vis.has(o):
			hidden += 1
		else:
			opens.append(str(o))
	opens.sort_custom(func(a: String, b: String) -> bool: return str(g["nodes"][a]["name"]) < str(g["nodes"][b]["name"]))
	if not opens.is_empty() or hidden > 0:
		_title(TechGraph.label("opens"))
		_list(opens.slice(0, OPENS_MAX))
		if opens.size() > OPENS_MAX:
			_info.append_text("  " + TechGraph.label("more_goods") % (opens.size() - OPENS_MAX) + "\n")
		if hidden > 0:
			_info.append_text("  %d more %s\n" % [hidden, TechGraph.label("unknown")])
	var page := str(n.get("page", "")) if n.has("virtual") else "item:" + str(n["icon"])
	if not str(nid).begins_with("group:") and GuideBook.exists(page):
		_info.append_text("\n[url=page:%s]%s[/url]" % [page, TechGraph.label("guide_page")])
	_info.scroll_to_line(0)


## Does every way to box n take box src?
func _every_way(g: Dictionary, n: Dictionary, src: String) -> bool:
	return (n["ways"] as Array).all(func(w: Dictionary) -> bool:
		return (w["in"] as Array).any(func(i: Variant) -> bool: return str(g["of"].get(i, "")) == src))


## The next few steps to a box, in doing order with the one to do now marked;
## what is done folds into one row that opens on a click. What is only found
## in the world is named above, under what is still needed.
func _way_list(g: Dictionary, way: Array[String]) -> void:
	var nodes: Dictionary = g["nodes"]
	var done: Array[String] = []
	var left: Array[String] = []
	var have := {}
	for x in way:
		var sx := _state_of(x)
		if sx == TechGraph.MADE or sx == TechGraph.HAVE:
			have[x] = true
			if not bool(nodes[x]["leaf"]):
				done.append(x)
		elif not bool(nodes[x]["leaf"]):
			left.append(x)
	# doable first: every part that is itself a step is done
	var ready := left.filter(func(x: String) -> bool:
		return (nodes[x]["main"] as Array).all(func(p: String) -> bool: return have.has(p) or bool(nodes[p]["leaf"])))
	var next: Array = ready.slice(0, STEPS)
	for x in left:
		if next.size() >= STEPS:
			break
		if not next.has(x) and not _sealed(x):
			next.append(x)
	if not next.is_empty():
		_title(TechGraph.label("way"))
		for i in next.size():
			var x := str(next[i])
			var now: bool = i == 0 and ready.has(x)
			_info.append_text("[bgcolor=#f2d277]" if now else "")
			_info.append_text("  ")
			_picture(x)
			var line := _ref(x, g)
			if now:
				line += "  [b]%s[/b][/bgcolor]" % TechGraph.label("do_now")
			_info.append_text(line + "\n")
		var more := left.size() - next.size()
		if more > 0:
			_info.append_text("[color=#8a7a5a]  %s[/color]\n" % (TechGraph.label("steps_more") % more))
	if not done.is_empty():
		var row := TechGraph.label("step_done") if done.size() == 1 else TechGraph.label("steps_done") % done.size()
		_info.append_text("[color=#5c6b3a][url=done]%s %s[/url][/color]\n" % [row, "▾" if _done_open else "▸"])
		if _done_open:
			_list(done)
