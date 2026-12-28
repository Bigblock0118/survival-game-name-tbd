class_name TechTreePanel
extends VBoxContainer
## The field guide's drawn tech tree page (asked for by Block, 2026-12-26;
## rebuilt as the trunk tree with a way-there line, 2026-12-28): a bar of
## choices on top (Show, segments, zoom), the drawn tree below it
## (`TechTreeView`) across the whole book, and, once a box is picked, a card
## beside it with the way to it in the order to do it, what it needs and what
## it opens.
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

const WAY_FULL := 12
const CARD_W := 340.0
const ICON_PX := 22     # pictures in the card's lists
const OPENS_MAX := 10   # names listed under Opens; the rest are counted

var _view: TechTreeView
var _info: RichTextLabel
var _head: RichTextLabel
var _card: PanelContainer
var _card_icon: TextureRect
var _card_name: Label
var _card_state: Label
var _mode_boxes := {}   # mode -> Button
var _seg_menu: MenuButton
var _seg_ids: Array[String] = []
var _seg_names: Array[String] = []
var _ends_box: Button
var _pin_button: Button
var _snap := {}
var _states := {}
var _quiet := false
var _pending_fit := true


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
	for m in [TechGraph.MODE_NEXT, TechGraph.MODE_FOUND, TechGraph.MODE_ALL]:
		var cb := _toggle(TechGraph.label("mode_" + str(m)))
		cb.button_group = group
		cb.toggled.connect(_on_mode.bind(str(m)))
		bar.add_child(cb)
		_mode_boxes[m] = cb
	bar.add_child(_gap(14))
	_ends_box = _toggle(TechGraph.label("ends"))
	_ends_box.tooltip_text = TechGraph.label("ends_tip")
	_ends_box.toggled.connect(_on_ends)
	bar.add_child(_ends_box)
	_seg_menu = MenuButton.new()
	_seg_menu.flat = false
	_seg_menu.focus_mode = Control.FOCUS_NONE
	bar.add_child(_seg_menu)
	var pop := _seg_menu.get_popup()
	pop.hide_on_checkable_item_selection = false
	for s in TechGraph.graph()["segments"]:
		pop.add_check_item(str(s["name"]), _seg_ids.size())
		pop.set_item_checked(_seg_ids.size(), true)
		_seg_ids.append(str(s["id"]))
		_seg_names.append(str(s["name"]))
	pop.add_separator()
	pop.add_item(TechGraph.label("all_on"), _seg_ids.size())
	pop.id_pressed.connect(_on_segment)
	bar.add_child(_gap(14))
	for z in [["−", 0.8], ["+", 1.25]]:
		var zb := _button(str(z[0]))
		zb.custom_minimum_size = Vector2(34, 0)
		zb.pressed.connect(func() -> void: _view.zoom_by(float(z[1])))
		bar.add_child(zb)
	var fit_b := _button(TechGraph.label("fit"))
	fit_b.pressed.connect(func() -> void: _view.fit())
	bar.add_child(fit_b)
	var list_b := _button(TechGraph.label("list"))
	list_b.pressed.connect(func() -> void: list_requested.emit())
	bar.add_child(list_b)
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
	_view.resized.connect(_on_view_resized)
	body.add_child(_view)
	_build_card(body)
	_mode_boxes[TechPrefs.mode()].set_pressed_no_signal(true)
	_ends_box.set_pressed_no_signal(TechPrefs.ends())
	var off := TechPrefs.off()
	for i in _seg_ids.size():
		pop.set_item_checked(i, not off.has(_seg_ids[i]))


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


## A button that stays down: flat until it is on, like the guide's tabs.
func _toggle(t: String) -> Button:
	var b := _button(t)
	b.toggle_mode = true
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = 10
	flat.content_margin_right = 10
	flat.content_margin_top = 3
	flat.content_margin_bottom = 3
	b.add_theme_stylebox_override("normal", flat)
	b.add_theme_stylebox_override("hover", UiStyle.art_box("index_hover", Vector4(10, 3, 10, 3)))
	b.add_theme_stylebox_override("pressed", UiStyle.art_box("tab_selected", Vector4(10, 3, 10, 3)))
	b.add_theme_stylebox_override("hover_pressed", UiStyle.art_box("tab_selected", Vector4(10, 3, 10, 3)))
	b.add_theme_color_override("font_color", UiStyle.INK_DIM)
	b.add_theme_color_override("font_hover_color", UiStyle.INK_HEAD)
	b.add_theme_color_override("font_pressed_color", UiStyle.INK_HEAD)
	b.add_theme_color_override("font_hover_pressed_color", UiStyle.INK_HEAD)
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


func _rebuild(refit: bool) -> void:
	var g := TechGraph.graph()
	var kn: Dictionary = _snap.get("known", {})
	var made: Dictionary = _snap.get("made", {})
	_states = TechGraph.states(g, kn, made)
	var mode := TechPrefs.mode()
	var vis := TechGraph.visible(g, _states, mode, TechPrefs.off(), TechPrefs.ends())
	var lay := TechGraph.layout(g, vis)
	_view.unread = unread
	_view.pinned = TechPin.pinned(_seed())
	_view.set_data(g, _states, vis, lay, mode != TechGraph.MODE_ALL)
	_update_counts(g, mode)
	_update_head(g, kn)
	_show_info(_view.selected)
	if refit:
		_pending_fit = true
		_fit_if_sized()


func _fit_if_sized() -> void:
	if _pending_fit and _view.size.x > 40.0 and _view.size.y > 40.0:
		_pending_fit = false
		# Open where the player's own project goes on, else by the next box in reach.
		var g := TechGraph.graph()
		var own := TechPin.next_boxes(g, _snap.get("known", {}), TechPin.pinned(_seed()))
		_view.frame(own[0] if not own.is_empty() else TechGraph.next_try(g, _states))


func _on_view_resized() -> void:
	if _pending_fit:
		_fit_if_sized()
	elif _view.selected != "":
		_view.keep_in_view(_view.selected)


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
	var pop := _seg_menu.get_popup()
	for i in _seg_ids.size():
		pop.set_item_text(i, "%s (%d)" % [_seg_names[i], int(count.get(_seg_ids[i], 0))])
	_seg_menu.text = TechGraph.label("segments_n") % [_seg_ids.size() - TechPrefs.off().size(), _seg_ids.size()] + "  ▾"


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


func _on_mode(on: bool, mode: String) -> void:
	if not on or _quiet:
		return
	TechPrefs.set_mode(mode)
	_rebuild(true)


func _on_ends(on: bool) -> void:
	TechPrefs.set_ends(on)
	_rebuild(true)


func _on_segment(id: int) -> void:
	if _quiet:
		return
	var pop := _seg_menu.get_popup()
	if id >= _seg_ids.size():
		_on_all_on()
		return
	var at := pop.get_item_index(id)
	pop.set_item_checked(at, not pop.is_item_checked(at))
	var off := {}
	for i in _seg_ids.size():
		if not pop.is_item_checked(i):
			off[_seg_ids[i]] = true
	TechPrefs.set_off(off)
	_rebuild(true)


func _on_all_on() -> void:
	var pop := _seg_menu.get_popup()
	for i in _seg_ids.size():
		pop.set_item_checked(i, true)
	TechPrefs.set_off({})
	_rebuild(true)


func _on_meta(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("node:"):
		var nid := m.substr(5)
		if _view.vis.has(nid):
			_view.select(nid)
			_view.focus_on(nid)
	elif m.begins_with("page:"):
		open_page.emit(m.substr(5))


func _ref(nid: String, g: Dictionary) -> String:
	var n: Dictionary = g["nodes"][nid]
	if not _view.vis.has(nid) and _view.mask_far:
		var s := str((_states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR))
		if s == TechGraph.FAR:
			return TechGraph.label("unknown")
	var mark := ""
	match str((_states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR)):
		TechGraph.MADE, TechGraph.HAVE:
			mark = "✓ "
	if _view.vis.has(nid):
		return "%s[url=node:%s]%s[/url]" % [mark, nid, n["name"]]
	return mark + str(n["name"])


## A box's picture in the card's lists (nothing for a box still unknown).
func _picture(nid: String) -> void:
	if not _view.vis.has(nid) and _view.mask_far and _state_of(nid) == TechGraph.FAR:
		return
	var tex := BlockTextures.icon(str(TechGraph.graph()["nodes"][nid]["icon"]))
	if tex != null:
		_info.add_image(tex, ICON_PX, ICON_PX)
		_info.append_text(" ")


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
	if str(n.get("about", "")) != "":
		_info.append_text(str(n["about"]) + "\n")
	var way := TechGraph.way_to(g, nid)
	if way.size() > 1:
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


## The steps to a box, one a line: what is done is ticked, the first step that
## is not done and whose own needs are is the one to do now, steps still
## unknown are counted together, and what is found in the world comes last.
func _way_list(g: Dictionary, way: Array[String]) -> void:
	var nodes: Dictionary = g["nodes"]
	var done := {}
	for x in way:
		var sx := _state_of(x)
		if sx == TechGraph.MADE or sx == TechGraph.HAVE or bool(nodes[x]["leaf"]):
			done[x] = true
	var now := ""
	for x in way:
		if done.has(x):
			continue
		var ready := true
		for p in nodes[x]["main"]:
			if not done.has(p):
				ready = false
		if ready:
			now = x
			break
	_title(TechGraph.label("way"))
	# A long way (iron is some forty steps) folds what is done into one line,
	# so what is left to do is what shows.
	var steps := way.filter(func(x: String) -> bool: return not bool(nodes[x]["leaf"]))
	var fold := steps.size() > WAY_FULL
	var number := 0
	var unknown := 0
	var folded := 0
	var found: Array = []
	for x in way:
		if bool(nodes[x]["leaf"]):
			if _ref(x, g) != TechGraph.label("unknown"):
				found.append(x)
			continue
		number += 1
		if fold and done.has(x) and x != way[way.size() - 1]:
			_unknown_steps(unknown)
			unknown = 0
			folded += 1
			continue
		_done_steps(folded)
		folded = 0
		if x != now and _ref(x, g) == TechGraph.label("unknown"):
			unknown += 1
			continue
		_unknown_steps(unknown)
		unknown = 0
		if x == now:
			_info.append_text("[bgcolor=#f2d277]")
		_info.append_text("%d  " % number)
		_picture(x)
		var line := _ref(x, g)
		if x == now:
			line += "  [b]%s[/b][/bgcolor]" % TechGraph.label("do_now")
		_info.append_text(line + "\n")
	_done_steps(folded)
	_unknown_steps(unknown)
	if not found.is_empty():
		_info.append_text("[color=#6b5640]%s:[/color]\n" % TechGraph.label("found_on_way"))
		_list(found)


func _done_steps(count: int) -> void:
	if count == 1:
		_info.append_text("[color=#5c6b3a]%s[/color]\n" % TechGraph.label("step_done"))
	elif count > 1:
		_info.append_text("[color=#5c6b3a]%s[/color]\n" % (TechGraph.label("steps_done") % count))


func _unknown_steps(count: int) -> void:
	if count == 1:
		_info.append_text("[color=#8a7a5a]     %s[/color]\n" % TechGraph.label("step_unknown"))
	elif count > 1:
		_info.append_text("[color=#8a7a5a]     %s[/color]\n" % (TechGraph.label("steps_unknown") % count))
