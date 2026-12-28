class_name TechTreePanel
extends HBoxContainer
## The field guide's drawn tech tree page (asked for by Block, 2026-12-26;
## rebuilt as the trunk tree with a way-there line, 2026-12-28): the choices on
## the left (Show, segments, zoom), the drawn tree in the middle
## (`TechTreeView`) and, under it, the way to the picked box in the order to do
## it, what it needs and what it opens.
## Only reveals: nothing is locked (Kyle's design, Block's question 8).
##
## `refresh` takes what the player has: {"known": {item id: true}, "made":
## {item id: true}} (`TechTree.known` and `TechTree.made_set`), so the page
## reads the same on the host and on a co-op client.

signal open_page(page: String)
signal list_requested

const LEFT_W := 214.0
const INFO_H := 150.0
const OPENS_MAX := 10   # names listed under Opens; the rest are counted

var _view: TechTreeView
var _info: RichTextLabel
var _head: RichTextLabel
var _mode_boxes := {}   # mode -> CheckBox
var _seg_boxes := {}    # segment id -> CheckBox
var _ends_box: CheckBox
var _snap := {}
var _states := {}
var _quiet := false
var _pending_fit := true


func setup() -> void:
	add_theme_constant_override("separation", 12)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.custom_minimum_size = Vector2(LEFT_W, 0)
	add_child(left)
	left.add_child(_heading(TechGraph.label("show")))
	var group := ButtonGroup.new()
	for m in [TechGraph.MODE_NEXT, TechGraph.MODE_FOUND, TechGraph.MODE_ALL]:
		var cb := CheckBox.new()
		cb.text = TechGraph.label("mode_" + str(m))
		cb.button_group = group
		cb.focus_mode = Control.FOCUS_NONE
		cb.toggled.connect(_on_mode.bind(str(m)))
		left.add_child(cb)
		_mode_boxes[m] = cb
	_ends_box = CheckBox.new()
	_ends_box.text = TechGraph.label("ends")
	_ends_box.tooltip_text = TechGraph.label("ends_tip")
	_ends_box.focus_mode = Control.FOCUS_NONE
	_ends_box.toggled.connect(_on_ends)
	left.add_child(_ends_box)
	left.add_child(_heading(TechGraph.label("segments")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var segs := VBoxContainer.new()
	segs.add_theme_constant_override("separation", 2)
	segs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(segs)
	for s in TechGraph.graph()["segments"]:
		var sb := CheckBox.new()
		sb.focus_mode = Control.FOCUS_NONE
		sb.button_pressed = true
		sb.toggled.connect(_on_segment)
		segs.add_child(sb)
		_seg_boxes[str(s["id"])] = sb
	var all_on := Button.new()
	all_on.text = TechGraph.label("all_on")
	all_on.focus_mode = Control.FOCUS_NONE
	all_on.pressed.connect(_on_all_on)
	left.add_child(all_on)
	var zr := HBoxContainer.new()
	left.add_child(zr)
	for z in [["+", 1.25], ["-", 0.8]]:
		var zb := Button.new()
		zb.text = str(z[0])
		zb.focus_mode = Control.FOCUS_NONE
		zb.custom_minimum_size = Vector2(36, 0)
		zb.pressed.connect(func() -> void: _view.zoom_by(float(z[1])))
		zr.add_child(zb)
	var fit_b := Button.new()
	fit_b.text = TechGraph.label("fit")
	fit_b.focus_mode = Control.FOCUS_NONE
	fit_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fit_b.pressed.connect(func() -> void: _view.fit())
	zr.add_child(fit_b)
	var list_b := Button.new()
	list_b.text = TechGraph.label("list")
	list_b.focus_mode = Control.FOCUS_NONE
	list_b.clip_text = true
	list_b.pressed.connect(func() -> void: list_requested.emit())
	left.add_child(list_b)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	_head = _rich(false)
	right.add_child(_head)
	_view = TechTreeView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.custom_minimum_size = Vector2(320, 240)
	_view.picked.connect(_show_info)
	_view.resized.connect(_on_view_resized)
	right.add_child(_view)
	_info = _rich(true)
	_info.custom_minimum_size = Vector2(0, INFO_H)
	right.add_child(_info)
	_mode_boxes[TechPrefs.mode()].set_pressed_no_signal(true)
	_ends_box.set_pressed_no_signal(TechPrefs.ends())
	var off := TechPrefs.off()
	for id in _seg_boxes:
		(_seg_boxes[id] as CheckBox).set_pressed_no_signal(not off.has(id))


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
		_view.frame(TechGraph.next_try(TechGraph.graph(), _states))


func _on_view_resized() -> void:
	_fit_if_sized()


## Segment names with how many boxes each has in this Show choice.
func _update_counts(g: Dictionary, mode: String) -> void:
	var all_seg := TechGraph.visible(g, _states, mode, {}, TechPrefs.ends())
	var count := {}
	for nid in all_seg:
		var n: Dictionary = g["nodes"][nid]
		if not bool(n["leaf"]):
			count[n["seg"]] = int(count.get(n["seg"], 0)) + 1
	for s in g["segments"]:
		var cb: CheckBox = _seg_boxes[str(s["id"])]
		cb.text = "%s (%d)" % [s["name"], int(count.get(s["id"], 0))]


func _update_head(g: Dictionary, kn: Dictionary) -> void:
	var c := TechTree.cfg()
	var t := str(c.get("count", "%d things found, %d of %d recipes unlocked.")) % [kn.size(), TechTree.unlocked(kn).size(), TechTree.graph()["needs"].size()]
	var nid := TechGraph.next_try(g, _states)
	if nid == "":
		t += "  " + TechGraph.label("nothing_next")
	else:
		var n: Dictionary = g["nodes"][nid]
		var line := "[url=node:%s]%s[/url]" % [nid, n["name"]]
		var miss: Array = _states[nid]["miss"]
		if not miss.is_empty():
			line += " (needs %s)" % ", ".join(PackedStringArray(miss))
		t += "\n[b]%s[/b]" % (TechGraph.label("next_try") % line)
	_head.text = t


func _on_mode(on: bool, mode: String) -> void:
	if not on or _quiet:
		return
	TechPrefs.set_mode(mode)
	_rebuild(true)


func _on_ends(on: bool) -> void:
	TechPrefs.set_ends(on)
	_rebuild(true)


func _on_segment(_on: bool) -> void:
	if _quiet:
		return
	var off := {}
	for id in _seg_boxes:
		if not (_seg_boxes[id] as CheckBox).button_pressed:
			off[id] = true
	TechPrefs.set_off(off)
	_rebuild(true)


func _on_all_on() -> void:
	_quiet = true
	for id in _seg_boxes:
		(_seg_boxes[id] as CheckBox).set_pressed_no_signal(true)
	_quiet = false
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


## The text under the tree: the way to the picked box in the order to do it,
## what it needs and what it opens.
func _show_info(nid: String) -> void:
	var g := TechGraph.graph()
	if nid == "" or not (g["nodes"] as Dictionary).has(nid):
		_info.text = "[i]%s[/i]\n%s" % [TechGraph.label("pick"), _legend()]
		return
	var n: Dictionary = g["nodes"][nid]
	var st: Dictionary = _states.get(nid, {})
	var s := str(st.get("s", TechGraph.FAR))
	var out := "[b]%s[/b]  [color=#8a7a5a]%s[/color]" % [n["name"], TechGraph.label("state_" + s)]
	var way := TechGraph.way_to(g, nid)
	if way.size() > 1:
		out += "\n[b]%s:[/b] %s" % [TechGraph.label("way"), _way_text(g, way)]
	var needs := PackedStringArray()
	for src in n["ins"]:
		var pre := "tool: " if str(n["ins"][src]) == "tool" else ""
		needs.append(pre + _ref(str(src), g))
	needs.sort()
	if not needs.is_empty():
		out += "\n[b]%s:[/b] %s" % [TechGraph.label("needs"), ", ".join(needs)]
	if not (n["does"] as Array).is_empty():
		out += "\n[b]%s:[/b] %s" % [TechGraph.label("works_as"), ", ".join(PackedStringArray(n["does"]))]
	var miss: Array = st.get("miss", [])
	if not miss.is_empty() and s != TechGraph.FAR:
		out += "\n[color=#a8552f]%s[/color]" % ("Still needed: " + ", ".join(PackedStringArray(miss)))
	var opens := PackedStringArray()
	var hidden := 0
	for o in n["outs"]:
		var os := str((_states.get(o, {}) as Dictionary).get("s", TechGraph.FAR))
		if os == TechGraph.FAR and _view.mask_far and not _view.vis.has(o):
			hidden += 1
		else:
			opens.append(_ref(str(o), g))
	opens.sort()
	if not opens.is_empty() or hidden > 0:
		var shown := opens.slice(0, OPENS_MAX)
		var t := ", ".join(shown)
		if opens.size() > OPENS_MAX:
			t += ", " + TechGraph.label("more_goods") % (opens.size() - OPENS_MAX)
		if hidden > 0:
			t += (", " if t != "" else "") + "%d more %s" % [hidden, TechGraph.label("unknown")]
		out += "\n[b]%s:[/b] %s" % [TechGraph.label("opens"), t]
	var item := str(n["icon"])
	if not str(nid).begins_with("group:") and GuideBook.exists("item:" + item):
		out += "\n[url=page:item:%s]%s[/url]" % [item, TechGraph.label("guide_page")]
	_info.text = out


## The steps to a box as one line: "1 ✓ Hammerstone, 2 Axe haft (do this now), ...",
## then what is found in the world on the way. The first step that is not done
## and whose own needs are, is the one to do now.
func _way_text(g: Dictionary, way: Array[String]) -> String:
	var nodes: Dictionary = g["nodes"]
	var done := {}
	for x in way:
		var sx := str((_states.get(x, {}) as Dictionary).get("s", TechGraph.FAR))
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
	var parts := PackedStringArray()
	var found := PackedStringArray()
	for x in way:
		if bool(nodes[x]["leaf"]):
			found.append(_ref(x, g))
			continue
		var t := "%d %s" % [parts.size() + 1, _ref(x, g)]
		if x == now:
			t += " [color=#a8552f]([b]%s[/b])[/color]" % TechGraph.label("do_now")
		parts.append(t)
	var out := ", ".join(parts)
	if not found.is_empty():
		out += "\n[color=#8a7a5a]%s: %s[/color]" % [TechGraph.label("found_on_way"), ", ".join(found)]
	return out


func _legend() -> String:
	var eras := ""
	for rule in TechGraph.cfg().get("eras", []):
		eras += "   [color=#%s]▌[/color]%s" % [str(rule["color"]), rule["name"]]
	return "[color=#547f3d]■[/color] %s   [color=#c4941f]■[/color] %s   [color=#a95430]■[/color] %s   [color=#a89570]■[/color] %s\nStripe, by age:%s\nLines: one for each thing a box needs (a plain material such as cordage is named in the box instead). [color=#d4661a]Orange[/color] is the way back from the picked box." % [
		TechGraph.label("state_made"), TechGraph.label("state_ready"), TechGraph.label("state_short"), TechGraph.label("state_far"), eras]
