class_name MapPanel
extends PanelContainer
## The map screen (M): the map in hand, or else the one in the map slot,
## drawn large by MapCanvas. Pages turn by hand (buttons, or [ and ]), and a
## page can be named. A map not held as a live minimap shows where you were
## when you last marked it (hold R). Click a spot to mark a named sign there
## (a camp, water, a cave...; MapSigns), click a sign to change or scrape it
## off, right-click a sign to scrape it off (asked for by Block, 2026-12-20).
## The mouse wheel zooms and a drag moves round the page (pages became 4
## times as wide: Block, 2026-12-23, questions 2800 and 2801).
## Every change goes through the authority.

var authority: GameAuthority
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var addr := ""
var _canvas: MapCanvas
var _title: Label
var _info: Label
var _pages: HBoxContainer
var _page_label: Label
var _name: LineEdit
var _accum := 0.0
var _sign_row: VBoxContainer
var _sign_title: Label
var _sign_name: LineEdit
var _sign_buttons := {}
var _sign_ok: Button
var _sign_off: Button
var _sign_show: CheckBox
var _icon := "camp"
var _spot = null   # world spot (Vector2) a new sign goes on, or null
var _editing := -1   # index of the sign being changed, or -1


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
	_canvas.interactive = true
	_canvas.pixel = MapCanvas.look_pixel(false)
	_canvas.pressed.connect(_on_map_pressed)
	box.add_child(_canvas)
	_build_sign_row(box)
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
	KeyBinds.label(hint, "Hold R with the map in hand to mark it (Shift+R touches it up)  ·  click the map to mark a sign  ·  wheel zooms, drag moves  ·  F puts a bark or slab map in the map slot  ·  [ ] turn pages  ·  M / Esc closes")
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	box.add_child(hint)
	visible = false


## The sign editor under the map: pick a sign, name it, mark it.
func _build_sign_row(box: VBoxContainer) -> void:
	_sign_row = VBoxContainer.new()
	_sign_row.add_theme_constant_override("separation", 4)
	box.add_child(_sign_row)
	_sign_title = Label.new()
	_sign_title.add_theme_font_size_override("font_size", 13)
	_sign_row.add_child(_sign_title)
	var icons := HFlowContainer.new()
	icons.custom_minimum_size = Vector2(520, 0)
	_sign_row.add_child(icons)
	var group := ButtonGroup.new()
	var ink: Color = MapCanvas.INK[2]
	var surf := MapSurface.surf_color(2)
	for sid in MapSigns.ids():
		if MapSigns.auto_only(str(sid)):
			continue   # only the map marks these itself (where you fell)
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.icon = MapSigns.texture(str(sid), 2, ink, ink.lerp(surf, 0.3), surf)
		b.tooltip_text = MapSigns.sign_name(str(sid))
		b.pressed.connect(func(): _icon = str(sid))
		icons.add_child(b)
		_sign_buttons[str(sid)] = b
	_sign_show = CheckBox.new()
	_sign_show.text = "Show the way to it (with the map in your map slot)"
	_sign_show.focus_mode = Control.FOCUS_NONE
	_sign_row.add_child(_sign_show)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_sign_row.add_child(row)
	_sign_name = LineEdit.new()
	_sign_name.placeholder_text = "Name it (optional)"
	_sign_name.custom_minimum_size = Vector2(260, 0)
	_sign_name.max_length = 24
	_sign_name.text_submitted.connect(func(_t): _mark_sign())
	row.add_child(_sign_name)
	_sign_ok = Button.new()
	_sign_ok.focus_mode = Control.FOCUS_NONE
	_sign_ok.pressed.connect(_mark_sign)
	row.add_child(_sign_ok)
	_sign_off = Button.new()
	_sign_off.text = "Scrape it off"
	_sign_off.focus_mode = Control.FOCUS_NONE
	_sign_off.pressed.connect(func(): _scrape(_editing))
	row.add_child(_sign_off)
	_pick_icon(_icon)
	_show_sign_row()


func _pick_icon(id: String) -> void:
	_icon = id
	if _sign_buttons.has(id):
		(_sign_buttons[id] as Button).button_pressed = true


## A click on the page: on a sign picks it to change (right click scrapes
## it off); elsewhere sets where a new sign goes.
func _on_map_pressed(world: Vector2, shown_i: int, button: int) -> void:
	var signs: Array = _canvas.view.get("signs", [])
	if shown_i >= 0 and shown_i < signs.size():
		var sg: Dictionary = signs[shown_i]
		if button == MOUSE_BUTTON_RIGHT:
			_scrape(int(sg["i"]))
			return
		_editing = int(sg["i"])
		_spot = Vector2(float(sg["x"]), float(sg["z"]))
		_pick_icon(str(sg["icon"]))
		_sign_name.text = str(sg.get("name", ""))
		_sign_show.button_pressed = bool(sg.get("show", false))
		_canvas.selected = shown_i
	elif button == MOUSE_BUTTON_LEFT:
		if _editing >= 0:
			_sign_show.button_pressed = false
		_editing = -1
		_spot = world
		_canvas.selected = -1
	_canvas.pending = _spot if _editing < 0 else null
	_canvas.show_view(_canvas.view)
	_show_sign_row()


func _show_sign_row() -> void:
	var v: Dictionary = _canvas.view
	var anchored := bool(v.get("anchored", false))
	_sign_row.visible = anchored
	if not anchored:
		return
	var count := (v.get("signs", []) as Array).size()
	var cap := int(v.get("sign_cap", 0))
	if _spot == null:
		_sign_title.text = "Signs: %d of %d on this page. Click a spot on the map to mark a sign there, or a sign to change it." % [count, cap]
	elif _editing >= 0:
		_sign_title.text = "Change this sign, or scrape it off:"
	else:
		_sign_title.text = "A new sign at the cross (%d of %d on this page):" % [count, cap]
	_sign_ok.text = "Change it" if _editing >= 0 else "Mark it"
	_sign_ok.disabled = _spot == null
	_sign_off.visible = _editing >= 0
	_sign_show.visible = Maps.is_live(str(v.get("item", "")))


func _mark_sign() -> void:
	if addr == "" or _spot == null:
		return
	var p: Vector2 = _spot
	var r := authority.request_map_sign(pid, addr, _editing, p.x, p.y, _icon, _sign_name.text, _sign_show.button_pressed)
	if r.get("ok", false):
		_clear_sign()
	_sign_name.release_focus()
	refresh()


func _scrape(i: int) -> void:
	if addr == "" or i < 0:
		return
	authority.request_map_unsign(pid, addr, i)
	_clear_sign()
	refresh()


func _clear_sign() -> void:
	_spot = null
	_editing = -1
	_sign_name.text = ""
	_sign_show.button_pressed = false
	_canvas.selected = -1
	_canvas.pending = null


## Open on the map Maps.viewed_addr picks. False when no map is held.
func open() -> bool:
	addr = Maps.viewed_addr(authority.inventory(pid))
	if addr == "":
		return false
	_clear_sign()
	_canvas.reset_window()
	refresh()
	visible = true
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()
	return true


func close() -> void:
	visible = false
	if _name.has_focus():
		_name.release_focus()
	if _sign_name.has_focus():
		_sign_name.release_focus()


func turn(delta: int) -> void:
	if addr != "":
		authority.request_map_page(pid, addr, delta)
		_canvas.reset_window()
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
	if int(v.get("page", 0)) != int(_canvas.view.get("page", -1)):
		_canvas.reset_window()   # a self-paging map turned to the page you walked onto
	_canvas.show_view(v)
	_show_sign_row()
	var st = Inventory.get_slot(authority.inventory(pid), addr)
	_title.text = "%s%s" % [Inventory.label(st), "  (map slot)" if addr == Inventory.MAP_SLOT else ""]
	var cap := Maps.auto_cap(str(v["item"]))
	_pages.visible = int(v["pages"]) > 1 or cap > 1
	_page_label.text = "Page %d of %d%s" % [int(v["page"]) + 1, int(v["pages"]), (" (room for %d)" % cap) if cap > 1 else ""]
	if not _name.has_focus():
		_name.text = str(v["name"])
	var lines := PackedStringArray()
	lines.append("This page covers %s on a side, in %d × %d squares of %s." % [Units.length(float(v["side"]), 0), int(v["n"]), int(v["n"]), Units.length(float(v["side"]) / int(v["n"]), 0)])
	if bool(v["anchored"]):
		lines.append("%d of %d squares marked%s." % [int(v["known"]), int(v["n"]) * int(v["n"]),
			(", %d faded away" % int(v["faded"])) if int(v["faded"]) > 0 else ""])
		for ar in v["arrows"]:
			if int(ar["pid"]) == pid:
				lines.append("Your arrow: %s." % ("live, from your map slot" if bool(ar["now"]) else "where you were %s ago (hold R to mark where you are now)" % Fires.game_time(float(ar["age_h"]))))
	var recs: Array = v["records"]
	var shows := PackedStringArray()
	for r in recs:
		shows.append({"water": "water", "rock": "bare rock", "hills": "hills", "forest": "forest", "marks": "your fires, storage and traps", "trails": "worn trails"}[r])
	lines.append("Shows " + ", ".join(shows) + ".")
	if float(v.get("wear", 0.0)) > 0.01:
		lines.append("Worn with age: quality %d of the %d it was made at. Hold Shift+R (with it in hand or in your map slot) to touch it up." % [roundi(float(v["q"])), roundi(float(v["q_made"]))])
	_info.text = "\n".join(lines)


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum >= 0.25:
		_accum = 0.0
		if addr == Inventory.MAP_SLOT:
			refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo or _name.has_focus() or _sign_name.has_focus():
		return
	if event.keycode == KEY_BRACKETLEFT:
		turn(-1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_BRACKETRIGHT:
		turn(1)
		get_viewport().set_input_as_handled()
