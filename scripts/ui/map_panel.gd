class_name MapPanel
extends PanelContainer
## The map screen (M): the map in hand, or else the one in the off-hand,
## drawn large by MapCanvas. Pages turn by hand (buttons, or [ and ]), and a
## page can be named. A map not held as a live minimap shows where you were
## when you last marked it (hold R). Every change goes through the authority.

var authority: GameAuthority
var pid := 1
var addr := ""
var _canvas: MapCanvas
var _title: Label
var _info: Label
var _pages: HBoxContainer
var _page_label: Label
var _name: LineEdit
var _accum := 0.0


func setup(a: GameAuthority) -> void:
	authority = a
	authority.inventory_changed.connect(func(_id): if visible: refresh())
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.94)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	box.add_child(_title)
	_canvas = MapCanvas.new()
	_canvas.custom_minimum_size = Vector2(520, 520)
	box.add_child(_canvas)
	_pages = HBoxContainer.new()
	_pages.add_theme_constant_override("separation", 8)
	box.add_child(_pages)
	var prev := Button.new()
	prev.text = "< Page"
	prev.focus_mode = Control.FOCUS_NONE
	prev.pressed.connect(func(): turn(-1))
	_pages.add_child(prev)
	_page_label = Label.new()
	_pages.add_child(_page_label)
	var nxt := Button.new()
	nxt.text = "Page >"
	nxt.focus_mode = Control.FOCUS_NONE
	nxt.pressed.connect(func(): turn(1))
	_pages.add_child(nxt)
	var name_row := HBoxContainer.new()
	box.add_child(name_row)
	_name = LineEdit.new()
	_name.placeholder_text = "Name this page (optional)"
	_name.custom_minimum_size = Vector2(300, 0)
	_name.max_length = 32
	_name.text_submitted.connect(func(t): _set_name(t))
	name_row.add_child(_name)
	var save := Button.new()
	save.text = "Name it"
	save.focus_mode = Control.FOCUS_NONE
	save.pressed.connect(func(): _set_name(_name.text))
	name_row.add_child(save)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 13)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(520, 0)
	box.add_child(_info)
	var hint := Label.new()
	hint.text = "Hold R with the map in hand to mark it (Shift+R touches it up)  ·  F holds it in the off-hand  ·  [ ] turn pages  ·  M / Esc closes"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	box.add_child(hint)
	visible = false


## Open on the map Maps.viewed_addr picks. False when no map is held.
func open() -> bool:
	addr = Maps.viewed_addr(authority.inventory(pid))
	if addr == "":
		return false
	refresh()
	visible = true
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()
	return true


func close() -> void:
	visible = false
	if _name.has_focus():
		_name.release_focus()


func turn(delta: int) -> void:
	if addr != "":
		authority.request_map_page(pid, addr, delta)
		refresh()


func _set_name(t: String) -> void:
	if addr != "":
		authority.request_map_name(pid, addr, t)
		_name.release_focus()
		refresh()


func refresh() -> void:
	var v := Maps.view(authority, pid, addr)
	if v.is_empty():
		close()
		return
	_canvas.show_view(v)
	var st = Inventory.get_slot(authority.inventory(pid), addr)
	_title.text = "%s%s" % [Inventory.label(st), "  (off-hand)" if addr == Hands.OFFHAND else ""]
	_pages.visible = int(v["pages"]) > 1
	_page_label.text = "Page %d of %d" % [int(v["page"]) + 1, int(v["pages"])]
	if not _name.has_focus():
		_name.text = str(v["name"])
	var lines := PackedStringArray()
	lines.append("This page covers %s on a side, in %d × %d squares of %s." % [Units.length(float(v["side"]), 0), int(v["n"]), int(v["n"]), Units.length(float(v["side"]) / int(v["n"]), 0)])
	if bool(v["anchored"]):
		lines.append("%d of %d squares marked%s." % [int(v["known"]), int(v["n"]) * int(v["n"]),
			(", %d faded away" % int(v["faded"])) if int(v["faded"]) > 0 else ""])
		for ar in v["arrows"]:
			if int(ar["pid"]) == pid:
				lines.append("Your arrow: %s." % ("live, held in the off-hand" if bool(ar["now"]) else "where you were %s ago (hold R to mark where you are now)" % Fires.game_time(float(ar["age_h"]))))
	var recs: Array = v["records"]
	var shows := PackedStringArray()
	for r in recs:
		shows.append({"water": "water", "rock": "bare rock", "hills": "hills", "forest": "forest", "marks": "your fires, storage and traps", "trails": "worn trails"}[r])
	lines.append("Shows " + ", ".join(shows) + ".")
	if float(v.get("wear", 0.0)) > 0.01:
		lines.append("Worn with age: quality %d of the %d it was made at. Hold Shift+R with it in hand to touch it up." % [roundi(float(v["q"])), roundi(float(v["q_made"]))])
	_info.text = "\n".join(lines)


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum >= 0.25:
		_accum = 0.0
		if addr == Hands.OFFHAND:
			refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo or _name.has_focus():
		return
	if event.keycode == KEY_BRACKETLEFT:
		turn(-1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_BRACKETRIGHT:
		turn(1)
		get_viewport().set_input_as_handled()
