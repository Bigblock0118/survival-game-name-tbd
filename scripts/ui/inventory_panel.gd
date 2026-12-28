class_name InventoryPanel
extends PanelContainer
## Inventory screen (Tab). The world keeps running while it is open.
##   Drag a slot onto another: move, merge or swap. Ctrl+drag: move one.
##   Shift+click: send the stack between hotbar and basket.
##   Right-click: split the stack in half into a free slot.
##   Drag onto "Drop on the ground" to drop it. Hover for the details.
##   Opened from placed storage (E on a basket or box), it also shows the
##   storage's slot grid on top ("store:N"); shift-click moves stacks between
##   the storage and what you carry.
## Every change goes through GameAuthority requests.

var authority: GameAuthority
var player: Player
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var hovered := ""
var _slots := {}            # addr -> ItemSlot
var _back: ItemSlot
var _set_back_down: Button
var _back_placement: Label
var _basket_tip_seen := false
var _pack_grid: GridContainer
var _pack_title: Label
var _pouch_grid: GridContainer   # slots of the pouches on the belt (Block, Q45)
var _pouch_title: Label
var _hotbar_row: HBoxContainer
var _load: Label
var _hint: Label             # the how-to line under the title (InventoryPad swaps it for the pad's)
var _scroll: FitScroll       # everything under that line, scrolled when the screen is too small
var _drop: DropZone
## Size of the reading text (Surroundings, goals, item details).
const INFO_FONT := 14
## Room left round the panel at the screen's edges.
const MARGIN := 8.0

var _title: Label             # the hovered item's name, over its details
var _details: Label
## Uses and field guide links under the details (ItemUses; asked for by Block,
## 2026-12-18). A click on a link asks main to open the guide on that page.
var _uses: RichTextLabel
var _uses_iid := "?"        # the item _uses was built for (rebuilt only on change)
signal guide_requested(page: String)
## Close every panel and go back to play (sitting down in a canoe).
signal play_requested()
var _store_box: VBoxContainer
var _store_title: Label
var _store_grid: GridContainer
var _store_item := ""
var _shown_store := -1
var _store_refresh_pending := false
var _take: Button
var _hitch: Button
var _cut: Button
var _lift_off: Button   # "Lift it off": a basket or box riding on a hauler or boat (Lifting)
var _board: Button   # "Get in" a dugout canoe (Canoes; Block, question 3531)
var _you: EquipmentView
## Weather, temperature, date, season, region and structure status
## (Surroundings; Block's shelter decisions, "Player feedback").
var _surround: Label
var _shelter: Label           # the structure you are in and your camp, beside it
var _surround_t := 0.0
var goals: ProgressGoals    # set by main: the local player's early goals
var goals_open := true      # the goals list unfolded (kept in user://settings.cfg)
var persist_goals := true   # tests set false so the settings file is left alone
var _goals_btn: Button
var _goals: Label


func setup(a: GameAuthority, p: Player) -> void:
	authority = a
	player = p
	authority.inventory_changed.connect(_on_inventory_changed)
	authority.entities.entity_changed.connect(_on_store_changed)
	authority.entities.entity_removed.connect(_on_store_changed)
	add_theme_stylebox_override("panel", HUD.panel_style(Color(0.07, 0.07, 0.06, 0.92)))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)
	var title := Label.new()
	title.text = "Inventory"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_font_override("font", UiStyle.heading_font())
	outer.add_child(title)
	_hint = Label.new()
	var hint := _hint
	hint.text = "Drag to move  ·  Ctrl+drag moves one  ·  Shift+click: hotbar <-> basket (or <-> open storage), clothing on and off  ·  Right-click splits  ·  Tab / Esc closes"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	outer.add_child(hint)
	KeyBinds.label(hint, hint.text)   # the keys the player put them on
	# The title and the hint stay put; the rest scrolls if it can't all show.
	_scroll = FitScroll.new()
	outer.add_child(_scroll)
	var body := _scroll.body
	body.add_theme_constant_override("separation", 10)
	body.minimum_size_changed.connect(func() -> void: _fit.call_deferred())
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	body.add_child(cols)
	# The details stand the whole height on the right; everything else is beside them.
	var main_col := VBoxContainer.new()
	main_col.add_theme_constant_override("separation", 10)
	cols.add_child(main_col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	main_col.add_child(top)
	# You: the body with the wear slots beside it (EquipmentView).
	var you_col := VBoxContainer.new()
	you_col.add_child(_caption("Worn"))
	_you = EquipmentView.new()
	_you.build(_new_slot)
	you_col.add_child(_you)
	# Surroundings and goals run wide under your gear (Block, after the M6
	# playtest: the narrow column was hard to read), beside the details, so a
	# long description doesn't push them off the screen.
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 22)
	var sur_col := VBoxContainer.new()
	sur_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sur_col.size_flags_stretch_ratio = 0.8
	info.add_child(sur_col)
	sur_col.add_child(_caption("Surroundings"))
	_surround = Label.new()
	_surround.add_theme_font_size_override("font_size", INFO_FONT)
	_surround.add_theme_constant_override("line_spacing", 2)
	_surround.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A starting width, or the first measure wraps a word a line and comes out
	# thousands of pixels tall (the screen opened off centre).
	_surround.custom_minimum_size.x = 320
	_surround.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sur_col.add_child(_surround)
	var shelter_col := VBoxContainer.new()
	shelter_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelter_col.size_flags_stretch_ratio = 1.4
	info.add_child(shelter_col)
	shelter_col.add_child(_caption("Shelter and camp"))
	_shelter = Label.new()
	_shelter.add_theme_font_size_override("font_size", INFO_FONT)
	_shelter.add_theme_constant_override("line_spacing", 2)
	_shelter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shelter.custom_minimum_size.x = 420
	shelter_col.add_child(_shelter)
	var goal_col := VBoxContainer.new()
	goal_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_col.size_flags_stretch_ratio = 0.8
	info.add_child(goal_col)
	# Current goals (ProgressGoals; Block, M6 playtest): folds away on its header.
	_goals_btn = Button.new()
	_goals_btn.flat = true
	_goals_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_goals_btn.add_theme_font_size_override("font_size", 14)
	_goals_btn.pressed.connect(func():
		goals_open = not goals_open
		_save_goals_open()
		refresh_goals())
	goal_col.add_child(_goals_btn)
	_goals = Label.new()
	_goals.add_theme_font_size_override("font_size", INFO_FONT)
	_goals.add_theme_constant_override("line_spacing", 2)
	_goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goals.custom_minimum_size.x = 240
	_goals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_col.add_child(_goals)
	var cf := ConfigFile.new()
	if cf.load(Units.SETTINGS_PATH) == OK:
		goals_open = bool(cf.get_value(ProgressHints.SECTION, "goals_open", true))
	refresh_goals()
	top.add_child(you_col)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	top.add_child(left)
	# Open storage (a placed basket or box): its slot grid on top.
	_store_box = VBoxContainer.new()
	_store_box.add_theme_constant_override("separation", 4)
	left.add_child(_store_box)
	var store_head := HBoxContainer.new()
	store_head.add_theme_constant_override("separation", 12)
	_store_box.add_child(store_head)
	_store_title = _caption("")
	store_head.add_child(_store_title)
	_take = Button.new()
	var take := _take
	take.text = "Pick it up"
	take.focus_mode = Control.FOCUS_NONE
	take.pressed.connect(_on_take_up)
	store_head.add_child(take)
	_hitch = Button.new()
	_hitch.text = "Hitch up"
	_hitch.focus_mode = Control.FOCUS_NONE
	_hitch.pressed.connect(_on_hitch)
	store_head.add_child(_hitch)
	_cut = Button.new()
	_cut.text = "Cut loose"
	_cut.tooltip_text = "Cut the lashed log loose: it rolls off beside the hauler."
	_cut.focus_mode = Control.FOCUS_NONE
	_cut.pressed.connect(_on_cut_loose)
	store_head.add_child(_cut)
	_lift_off = Button.new()
	_lift_off.text = "Lift it off"
	_lift_off.tooltip_text = "Lift the basket or box riding on it back into both hands."
	_lift_off.focus_mode = Control.FOCUS_NONE
	_lift_off.pressed.connect(_on_lift_off)
	store_head.add_child(_lift_off)
	_board = Button.new()
	_board.text = "Get in"
	KeyBinds.tooltip(_board, "Sit in the canoe and paddle it: W and S paddle, A and D turn, Space gets out.")
	_board.focus_mode = Control.FOCUS_NONE
	_board.pressed.connect(_on_board)
	store_head.add_child(_board)
	_store_grid = GridContainer.new()
	_store_grid.add_theme_constant_override("h_separation", 4)
	_store_grid.add_theme_constant_override("v_separation", 4)
	_store_box.add_child(_store_grid)
	_store_box.add_child(HSeparator.new())
	_store_box.visible = false
	# Back + basket.
	var back_row := HBoxContainer.new()
	back_row.add_theme_constant_override("separation", 12)
	left.add_child(back_row)
	var back_col := VBoxContainer.new()
	back_row.add_child(back_col)
	back_col.add_child(_caption("Back"))
	_back = _new_slot("back:0")
	back_col.add_child(_back)
	_set_back_down = Button.new()
	_set_back_down.text = "Set it down"
	_set_back_down.tooltip_text = "Aim at clear ground before opening inventory. Place your back container there with everything inside."
	_set_back_down.focus_mode = Control.FOCUS_NONE
	_set_back_down.pressed.connect(_on_set_back_down)
	back_col.add_child(_set_back_down)
	_back_placement = Label.new()
	_back_placement.add_theme_font_size_override("font_size", 12)
	_back_placement.custom_minimum_size.x = 108
	_back_placement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	back_col.add_child(_back_placement)
	var off_col := VBoxContainer.new()
	back_row.add_child(off_col)
	var off_cap := _caption("")
	KeyBinds.label(off_cap, "Off-hand (F)")
	off_col.add_child(off_cap)
	off_col.add_child(_new_slot("offhand:0"))
	# The map slot (Block, 2026-12-22): a bark or slab map here is the
	# minimap and stays with you when you die.
	var map_col := VBoxContainer.new()
	back_row.add_child(map_col)
	map_col.add_child(_caption("Map"))
	var map_slot := _new_slot(Inventory.MAP_SLOT)
	map_slot.tooltip_text = "Map slot: a birch bark or wooden slab map here marks itself as you walk and shows as a minimap. It stays with you when you die."
	map_col.add_child(map_slot)
	var pack_col := VBoxContainer.new()
	back_row.add_child(pack_col)
	_pack_title = _caption("Basket")
	pack_col.add_child(_pack_title)
	_pack_grid = GridContainer.new()
	_pack_grid.columns = 6
	_pack_grid.add_theme_constant_override("h_separation", 4)
	_pack_grid.add_theme_constant_override("v_separation", 4)
	pack_col.add_child(_pack_grid)
	_pouch_title = _caption("Belt pouches")
	pack_col.add_child(_pouch_title)
	_pouch_grid = GridContainer.new()
	_pouch_grid.columns = 6
	_pouch_grid.add_theme_constant_override("h_separation", 4)
	_pouch_grid.add_theme_constant_override("v_separation", 4)
	pack_col.add_child(_pouch_grid)
	# Hotbar.
	left.add_child(_caption("Hotbar (1-8 to hold)"))
	_hotbar_row = HBoxContainer.new()
	_hotbar_row.add_theme_constant_override("separation", 4)
	left.add_child(_hotbar_row)
	var inv := authority.inventory(pid)
	for i in Inventory.hotbar_size(inv):
		_hotbar_row.add_child(_new_slot("hotbar:%d" % i, str(i + 1)))
	_load = Label.new()
	_load.add_theme_font_size_override("font_size", 13)
	left.add_child(_load)
	_drop = DropZone.new()
	_drop.panel = self
	left.add_child(_drop)
	# Details.
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", HUD.panel_style(Color(0, 0, 0, 0.3)))
	dp.custom_minimum_size = Vector2(380, 300)
	cols.add_child(dp)
	_details = Label.new()
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size = Vector2(380, 0)
	_details.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_details.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_details.add_theme_font_size_override("font_size", INFO_FONT)
	_details.add_theme_constant_override("line_spacing", 2)
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 8)
	dp.add_child(dbox)
	_title = Label.new()
	_title.add_theme_font_override("font", UiStyle.heading_font())
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", UiStyle.ACCENT)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(380, 0)
	_title.visible = false
	dbox.add_child(_title)
	dbox.add_child(_details)
	_uses = RichTextLabel.new()
	_uses.bbcode_enabled = true
	_uses.fit_content = true
	_uses.scroll_active = false
	_uses.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_uses.custom_minimum_size = Vector2(380, 0)
	_uses.add_theme_font_size_override("normal_font_size", INFO_FONT)
	_uses.add_theme_font_size_override("bold_font_size", INFO_FONT)
	_uses.add_theme_color_override("default_color", UiStyle.TEXT)
	_uses.meta_underlined = true
	_uses.meta_clicked.connect(func(meta): guide_requested.emit(str(meta)))
	dbox.add_child(_uses)
	main_col.add_child(HSeparator.new())
	main_col.add_child(info)
	visible = false
	add_child(InventoryPad.new(self))   # picking up and moving stacks with a pad


func _caption(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UiStyle.heading_font())
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiStyle.ACCENT)
	return l


func _new_slot(addr: String, hint := "") -> ItemSlot:
	var s := ItemSlot.new().setup(addr, true, hint)
	s.slot_dropped.connect(_on_dropped)
	s.slot_clicked.connect(_on_clicked)
	s.slot_hovered.connect(_on_hover)
	_slots[addr] = s
	return s


func _on_inventory_changed(id: int) -> void:
	if id == pid:
		_basket_tip()
	# Another player may have changed the store we are looking at.
	if visible:
		refresh()


## Storage changes can arrive without a player inventory delta (another
## player put something in it, or took the container away).
func _on_store_changed(id: int) -> void:
	if visible and id == _shown_store and not _store_refresh_pending:
		_store_refresh_pending = true
		_refresh_changed_store.call_deferred()


func _refresh_changed_store() -> void:
	_store_refresh_pending = false
	if visible and authority.players.has(pid):
		refresh()


func _basket_tip() -> void:
	if _basket_tip_seen or not is_instance_valid(player) or not authority.players.has(pid):
		return
	var st = Inventory.get_slot(authority.inventory(pid), "back:0")
	if st != null and Storage.is_placeable(str(st["item"])):
		_basket_tip_seen = true
		authority.feedback.emit(pid, "Your back container can be camp storage: aim at clear ground, open Tab and press Set it down.")


func _on_set_back_down() -> void:
	if not is_instance_valid(player):
		return   # An inventory can be inspected without a world camera.
	# The aim stays in the world while Tab is open. The same request already
	# forwards to the host; only the source address is different.
	var res := authority.request_place(pid, "back:0", player.target.duplicate())
	if not res.get("ok", false) and not res.get("pending", false):
		_back_placement.text = str(res.get("reason", "Cannot set it down here."))
	refresh()


func open() -> void:
	_basket_tip()
	refresh()
	refresh_goals()   # filled before it shows, not a second later with old goals (playtest finding 25)
	_surround_t = 0.0
	visible = true
	_scroll.scroll_vertical = 0
	_scroll.scroll_horizontal = 0
	_place()
	if not get_viewport().size_changed.is_connected(_place):
		get_viewport().size_changed.connect(_place)


## Sized to the window and centred, but never past the top or left edge (the
## title was cut off).
func _place() -> void:
	if not visible:
		return
	position = Vector2(MARGIN, MARGIN)
	_fit()
	position = ((get_viewport_rect().size - size) * 0.5).round().max(position)


## No taller or wider than the screen from where the panel stands: what
## doesn't fit is scrolled. It doesn't move, so slots stay under the mouse.
func _fit() -> void:
	if not visible or not is_inside_tree():
		return
	var room := get_viewport_rect().size - Vector2(MARGIN, MARGIN) - position
	var around := get_theme_stylebox("panel").get_minimum_size()
	around.y = get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_scroll.fit(room - around)
	size = get_combined_minimum_size()


## Open on placed storage (E on it): its grid shows above your own.
func open_store() -> void:
	open()


func close() -> void:
	visible = false
	hovered = ""
	authority.request_store_close(pid)


func _on_hitch() -> void:
	authority.request_hitch(pid)
	refresh()


func _on_board() -> void:
	var r := authority.request_board(pid, true)
	if r.get("ok", false):
		play_requested.emit()
		return
	refresh()


func _on_cut_loose() -> void:
	authority.request_cut_loose(pid)
	refresh()


func _on_lift_off() -> void:
	authority.request_lift_cargo(pid)
	refresh()


func _on_take_up() -> void:
	authority.request_store_take_up(pid)
	refresh()


func refresh() -> void:
	var inv := authority.inventory_view(pid)
	_refresh_store(inv)
	var worn = Inventory.get_slot(inv, "back:0")
	var can_place: bool = is_instance_valid(player) and worn != null and Storage.is_placeable(str(worn["item"]))
	_set_back_down.visible = can_place
	_back_placement.visible = can_place
	if can_place:
		var why := Storage.placement_refusal(authority, pid, str(worn["item"]), player.target)
		_back_placement.text = "Places at your aim" if why == "" else why
		_set_back_down.tooltip_text = "Place your back container at your aim with everything inside." if why == "" else why
	# Basket slots depend on what is worn.
	var n := Inventory.pack(inv).size()
	var have := _pack_grid.get_child_count()
	if have != n:
		for c in _pack_grid.get_children():
			_slots.erase((c as ItemSlot).addr)
			c.free()
		for i in n:
			_pack_grid.add_child(_new_slot("pack:%d" % i))
	_pack_title.text = "Basket (%d slots)" % n if n > 0 else "No basket worn: put one on the Back slot"
	# Pouch slots depend on the pouches hanging on the belt.
	var pn := Belt.pouch_slots(inv).size()
	if _pouch_grid.get_child_count() != pn:
		for c in _pouch_grid.get_children():
			_slots.erase((c as ItemSlot).addr)
			c.free()
		for i in pn:
			_pouch_grid.add_child(_new_slot("pouch:%d" % i))
	_pouch_title.text = "Belt pouches (%d slots, small items)" % pn
	_pouch_title.visible = pn > 0
	_pouch_grid.visible = pn > 0
	_you.refresh(inv, authority.body_of(pid), EquipmentView.totals_text(authority.vitals(pid), Inventory.worn_stacks(inv)), authority.look_of(pid))
	_you.set_wet(WetLook.share(authority.vitals(pid)))
	refresh_surroundings()
	var sel := Inventory.selected_addr(inv)
	_shown_store = Storage.open_id(authority, pid)
	for addr in _slots:
		var slot: ItemSlot = _slots[addr]
		slot.store_id = _shown_store
		slot.show_stack(Inventory.get_slot(inv, addr), addr == sel)
	var w := authority.carry_kg(pid)
	_load.text = "Load %s   speed %s%s" % [Units.mass(w), Percent.of(authority.speed_factor(pid)),
		"" if authority.can_sprint(pid) else "   (too heavy to sprint)"]
	_show_details()
	_fit()


## Rebuild the storage grid when what is open changes.
func _refresh_store(inv: Dictionary) -> void:
	var store: Array = inv.get("store", [])
	var e := authority.entities.get_entity(Storage.open_id(authority, pid)) if inv.has("store") else {}
	var item := ""
	if not e.is_empty():
		item = ("pit:" + str(e["pit"])) if Storage.is_pit(e) else str(e["item"]["item"])
	if item != _store_item or _store_grid.get_child_count() != store.size():
		for c in _store_grid.get_children():
			_slots.erase((c as ItemSlot).addr)
			c.free()
		_store_item = item
		if item != "":
			_store_grid.columns = Storage.grid_of(e).x
			for i in store.size():
				_store_grid.add_child(_new_slot("store:%d" % i))
	_store_box.visible = item != ""
	if item != "":
		var g := Storage.grid_of(e)
		_store_title.text = "%s (%d x %d, %d of %d used)" % [Storage.name_of(e), g.x, g.y, Storage.used(e), store.size()]
		_take.text = "Take up the lining" if Storage.is_pit(e) else "Pick it up"
		_hitch.visible = Haulers.is_hauler(e)
		_hitch.text = "Unhitch" if int(e.get("hitched", -1)) == pid or e.has("ox") else "Hitch up"
		_cut.visible = Haulers.is_hauler(e) and e.has("log")
		_lift_off.visible = not Lifting.cargo_of(e).is_empty()
		if _lift_off.visible:
			_lift_off.text = "Lift the %s off" % Lifting.name_of(Lifting.cargo_of(e)[-1])
			_store_title.text += "  " + Lifting.cargo_line(e)
		_board.visible = Canoes.is_canoe(e)
		_take.visible = not Canoes.is_canoe(e) or bool(Canoes.cfg(e).get("carry", false))   # a hide boat can be taken up


func _on_dropped(from: String, to: String, count: int, selection: Dictionary) -> void:
	authority.request_move(pid, from, to, count, selection)
	refresh()


func _on_clicked(addr: String, button: int, shift: bool, _ctrl: bool) -> void:
	var inv := authority.inventory_view(pid)
	var slot: ItemSlot = _slots[addr]
	var st = slot.stack
	if st == null:
		return
	var chosen := {"store": slot.store_id, "target_store": slot.store_id, "from": slot.shown_key, "to": ""}
	if shift:
		authority.request_quick_move(pid, addr, chosen)
	elif button == MOUSE_BUTTON_RIGHT and int(st["count"]) > 1:
		var free := _free_slot(inv, Inventory.area_of(addr))
		if free == "":
			authority.feedback.emit(pid, "No free slot to split into.")
		else:
			chosen["target_store"] = Storage.open_id(authority, pid)
			chosen["to"] = Storage.selection_key(Inventory.get_slot(inv, free))
			authority.request_move(pid, addr, free, int(st["count"]) / 2, chosen)
	refresh()


## First empty slot, preferring the same area.
func _free_slot(inv: Dictionary, area: String) -> String:
	var order := Inventory.addresses(inv)
	order.sort_custom(func(a: String, b: String) -> bool:
		return int(Inventory.area_of(a) == area) > int(Inventory.area_of(b) == area))
	for a in order:
		if a != "back:0" and Inventory.get_slot(inv, a) == null:
			return a
	return ""


func drop_from(addr: String, count: int) -> void:
	authority.request_drop(pid, addr, count, Player.set_down_at({}, player.position, player.look_dir()))
	refresh()


func _on_hover(addr: String) -> void:
	hovered = addr
	_show_details()


## The details text with nothing hovered: kept short, since it shows every
## time the inventory opens; stack sizes and wear are in the field guide's
## carrying page (Block, question 2710).
static func empty_help() -> String:
	return "Hover over an item to see its details.\n\nQuality tiers: Poor <25, Crude 25-45, Fair 45-65, Good 65-85, Fine 85+."


func _show_details() -> void:
	var st = Inventory.get_slot(authority.inventory_view(pid), hovered) if hovered != "" else null
	if st == null:
		_title.visible = false
		_details.text = empty_help()
		_set_uses("")
		return
	var lines := Quality.describe(st)
	if (st as Dictionary).has("contents"):
		for c in st["contents"]:
			if c != null:
				lines.append("  contains: " + Inventory.label(c))
	lines.append_array(Clothing.describe(st, float(authority.vitals(pid).get("wet", 0.0))))
	var cl := Cords.describe(st)   # how much a cord, twine or rope holds (question 1491)
	if cl != "":
		lines.append(cl)
	lines.append_array(MaterialAdvice.describe(st))   # how its materials rank, what it is good for
	var sl := Salting.describe(st)   # salted food fills more (question 2016)
	if sl != "":
		lines.append(sl)
	if Maps.is_map(str(st["item"])):
		lines.append(Maps.describe(st))
	elif Hands.two_handed(str(st["item"])):
		lines.append("Takes both hands: it can't go in the off-hand.")
	lines.append("Weight here: %s" % Units.mass(Inventory.stack_weight(st)))
	# What the character makes of it, with what they carry (Thoughts).
	var th := Thoughts.remark_item(authority, pid, str(st["item"]))
	if not th.is_empty():
		lines.append("")
		lines.append(Thoughts.quoted(th))
	_title.visible = not lines.is_empty()
	_title.text = lines[0] if _title.visible else ""
	_details.text = "\n".join(lines.slice(1))
	_set_uses(str(st["item"]))


## What the item is for and where the field guide covers it, with links.
func _set_uses(iid: String) -> void:
	if iid == _uses_iid:
		return
	_uses_iid = iid
	_uses.text = "" if iid == "" else "\n".join(ItemUses.describe(iid, "#" + UiStyle.ACCENT.to_html(false)))
	_uses.visible = _uses.text != ""


## Drag a slot here to drop it on the ground in front of you.
class DropZone extends PanelContainer:
	var panel: InventoryPanel

	func _init() -> void:
		custom_minimum_size = Vector2(0, 40)
		add_theme_stylebox_override("panel", HUD.panel_style(Color(0.35, 0.12, 0.08, 0.25)))
		var l := Label.new()
		l.modulate = Color(1, 1, 1, 0.7)
		l.text = "Drag here to drop on the ground"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		add_child(l)

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("slot_from")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		panel.drop_from(data["slot_from"], int(data["count"]))


func refresh_surroundings() -> void:
	# The report's first block is the day and weather; the rest is shelter and camp.
	var text := Surroundings.text(Surroundings.report(authority, pid))
	var cut := text.find("\n\n")
	var now := text.left(cut)
	# What each HUD badge means: their tooltips can't be hovered while playing.
	var acting := HudStatus.explained(HudStatus.of(authority, pid))
	if acting != "":
		now += "\n\nActing on you now:\n" + acting
	_surround.text = now
	_shelter.text = text.substr(cut + 2)


func refresh_goals() -> void:
	_goals_btn.text = ("▾ " if goals_open else "▸ ") + "Current goals"
	_goals.visible = goals_open
	_goals.text = goals.text() if goals != null else ""


func goals_text() -> String:
	return _goals.text if _goals.visible else ""


func _save_goals_open() -> void:
	if not persist_goals:
		return
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	cf.set_value(ProgressHints.SECTION, "goals_open", goals_open)
	cf.save(Units.SETTINGS_PATH)


func surroundings_text() -> String:
	return _surround.text + "\n\n" + _shelter.text


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_surround_t += delta
	if _surround_t >= 1.0:
		_surround_t = 0.0
		refresh_surroundings()
		refresh_goals()
