class_name InventoryPanel
extends PanelContainer
## Inventory screen (Tab). The world keeps running while it is open.
##   Drag a slot onto another: move, merge or swap. Ctrl+drag: move one.
##   Shift+click: send the stack between hotbar and basket.
##   Right-click: split the stack in half into a free slot.
##   Drag onto the "Drop item" square, or off the screen, to drop it.
##   While a stack is carried, slots that would refuse it dim and the ones made
##   for it light up (DragHints); right-click puts one down and keeps the rest.
##   Hover for the details; hover the load to see what weighs most.
##   Opened from placed storage (E on a basket or box), it also shows the
##   storage's slot grid on top ("store:N"); shift-click moves stacks between
##   the storage and what you carry, and "Put matching away" sends all you carry
##   of what it already holds (PutAway).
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
var _bag_row: BagRow          # the basket-first switch and filter
var _pouch_grid: GridContainer   # slots of the pouches on the belt (Block, Q45)
var _pouch_title: Label
var _hotbar_row: HBoxContainer
var _load: Button            # the load line; pointing at it shows the heaviest stacks
var _hint: Label             # the how-to line under the title (InventoryPad swaps it for the pad's)
var _scroll: FitScroll       # everything under that line, scrolled when the screen is too small
var _pack_scroll: FitScroll  # the basket and pouches, when they are more than fit
var _store_scroll: FitScroll # the open box's slots, the same
var _main_col: VBoxContainer
var _drop: DropZone
## Size of the reading text (Surroundings, goals, item details).
const INFO_FONT := 14
## Room left round the panel at the screen's edges.
const MARGIN := 8.0
## The slots you carry things in are bigger than the worn ones: they are what
## the screen is for (Block, 2026-12-28).
const CARRY_SLOT := 76.0
## ...drawn smaller when packs, pouches or an open box stack up more than
## two rows of them, so the hotbar stays on the screen.
const SMALL_SLOT := 62.0
## A pack or box bigger than the room left scrolls in its own list, never
## showing less than this, so later packs of any size need no new layout
## (Block, 2026-12-28).
const LEAST_LIST := 140.0
## The "Drop item" square, between 1.5 and 2 slots a side.
const DROP_SIDE := 128.0
## The figure's column.
const SIDE_WIDTH := 350.0

var _dragging := {}           # the drag data of a slot of ours being dragged
var _let_go_off := false      # its button came up outside the panel
var _hint_from := ""          # the slot a stack is carried from (mouse or pad)
var _hint_count := -1
var _heavy_shown := false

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
var _put_away: Button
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
var _glance: GlanceBar        # time, season, weather, wind, temperature, shelter
var _vitals: VitalsSheet      # your body in exact figures
var _surround: RichTextLabel  # what is acting on you now
var _shelter: Label           # what would make this shelter better, and your camp
var _shelter_btn: Button
var shelter_open := false     # every shelter need listed
var _numbers_btn: Button
var numbers_open := false     # the working-out of the hovered item's quality
var _surround_full := ""      # the whole report in words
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
	outer.add_child(UiStyle.title("Inventory"))
	_hint = Label.new()
	var hint := _hint
	hint.text = "Drag: move, join, or drop off screen  ·  Ctrl+drag: just one  ·  Shift+click: send across, or put on  ·  Right-click: split, or put one down while dragging  ·  Tab / Esc closes"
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
	# Three columns (Block, 2026-12-28): your figure at the top left, what you
	# carry in the middle with the words above it and the hotbar at the bottom,
	# and the hovered item's details down the right.
	var you_col := VBoxContainer.new()
	you_col.add_theme_constant_override("separation", 8)
	cols.add_child(you_col)
	you_col.add_child(_caption("Worn"))
	# You: the body with the wear slots beside it (EquipmentView).
	_you = EquipmentView.new()
	_you.build(_new_slot)
	you_col.add_child(_you)
	you_col.add_child(HSeparator.new())
	you_col.add_child(_caption("Shelter and camp"))
	_shelter = Label.new()
	_shelter.add_theme_font_size_override("font_size", INFO_FONT)
	_shelter.add_theme_constant_override("line_spacing", 2)
	_shelter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shelter.custom_minimum_size.x = SIDE_WIDTH
	you_col.add_child(_shelter)
	_shelter_btn = _fold_button(func() -> void:
		shelter_open = not shelter_open
		refresh_surroundings())
	you_col.add_child(_shelter_btn)
	# Current goals (ProgressGoals; Block, M6 playtest): folds away on its header.
	_goals_btn = _fold_button(func() -> void:
		goals_open = not goals_open
		_save_goals_open()
		refresh_goals())
	you_col.add_child(_goals_btn)
	_goals = Label.new()
	_goals.add_theme_font_size_override("font_size", INFO_FONT)
	_goals.add_theme_constant_override("line_spacing", 2)
	_goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goals.custom_minimum_size.x = SIDE_WIDTH
	you_col.add_child(_goals)
	var cf := ConfigFile.new()
	if cf.load(Units.SETTINGS_PATH) == OK:
		goals_open = bool(cf.get_value(ProgressHints.SECTION, "goals_open", true))
	refresh_goals()
	var main_col := VBoxContainer.new()
	main_col.add_theme_constant_override("separation", 6)
	cols.add_child(main_col)
	_main_col = main_col
	_glance = GlanceBar.new()
	main_col.add_child(_glance)
	_vitals = VitalsSheet.new()
	main_col.add_child(_vitals)
	_surround = RichTextLabel.new()
	_surround.bbcode_enabled = true
	_surround.fit_content = true
	_surround.scroll_active = false
	_surround.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surround.add_theme_font_size_override("normal_font_size", INFO_FONT)
	_surround.add_theme_color_override("default_color", UiStyle.TEXT)
	_surround.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A starting width, or the first measure wraps a word a line and comes out
	# thousands of pixels tall (the screen opened off centre).
	_surround.custom_minimum_size.x = 660
	main_col.add_child(_surround)
	# Your slots, framed, in the middle of what is left, the hotbar last of all.
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.add_child(space)
	var bag := PanelContainer.new()
	bag.add_theme_stylebox_override("panel", HUD.panel_style(Color(0, 0, 0, 0.3)))
	bag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	main_col.add_child(bag)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	bag.add_child(left)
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
	_put_away = Button.new()
	_put_away.text = "Put matching away"
	_put_away.tooltip_text = "Everything you carry that this already holds goes into it. Tools stay with you."
	_put_away.focus_mode = Control.FOCUS_NONE
	_put_away.pressed.connect(_on_put_away)
	store_head.add_child(_put_away)
	_store_grid = GridContainer.new()
	_store_grid.add_theme_constant_override("h_separation", 4)
	_store_grid.add_theme_constant_override("v_separation", 4)
	_store_scroll = _list()
	_store_box.add_child(_store_scroll)
	_store_scroll.body.add_child(_store_grid)
	_store_box.add_child(HSeparator.new())
	_store_box.visible = false
	# Back, off-hand and map, with the square to drop things on at the right.
	var back_row := HBoxContainer.new()
	back_row.add_theme_constant_override("separation", 12)
	left.add_child(back_row)
	var back_col := VBoxContainer.new()
	back_row.add_child(back_col)
	back_col.add_child(_caption("Back"))
	var back_line := HBoxContainer.new()
	back_line.add_theme_constant_override("separation", 8)
	back_col.add_child(back_line)
	_back = _new_slot("back:0", "", CARRY_SLOT)
	back_line.add_child(_back)
	var set_col := VBoxContainer.new()
	back_line.add_child(set_col)
	_set_back_down = Button.new()
	_set_back_down.text = "Set it down"
	_set_back_down.tooltip_text = "Aim at clear ground before opening inventory. Place your back container there with everything inside."
	_set_back_down.focus_mode = Control.FOCUS_NONE
	_set_back_down.pressed.connect(_on_set_back_down)
	set_col.add_child(_set_back_down)
	_back_placement = Label.new()
	_back_placement.add_theme_font_size_override("font_size", 12)
	_back_placement.custom_minimum_size.x = 130
	_back_placement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	set_col.add_child(_back_placement)
	var off_col := VBoxContainer.new()
	back_row.add_child(off_col)
	var off_cap := _caption("")
	KeyBinds.label(off_cap, "Off-hand (F)")
	off_col.add_child(off_cap)
	off_col.add_child(_new_slot("offhand:0", "", CARRY_SLOT))
	# The map slot (Block, 2026-12-22): a bark or slab map here is the
	# minimap and stays with you when you die.
	var map_col := VBoxContainer.new()
	back_row.add_child(map_col)
	map_col.add_child(_caption("Map"))
	var map_slot := _new_slot(Inventory.MAP_SLOT, "", CARRY_SLOT)
	map_slot.tooltip_text = "Map slot: a birch bark or wooden slab map here marks itself as you walk and shows as a minimap. It stays with you when you die."
	map_col.add_child(map_slot)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_row.add_child(gap)
	_drop = DropZone.new()
	_drop.panel = self
	_drop.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	back_row.add_child(_drop)
	# The basket and pouches sit directly above the hotbar, column over column.
	_pack_scroll = _list()
	left.add_child(_pack_scroll)
	var pack_col := _pack_scroll.body
	# The kept kinds wrap once laid out, which makes this list taller.
	pack_col.minimum_size_changed.connect(func() -> void: _fit.call_deferred())
	var pack_head := HBoxContainer.new()
	pack_head.add_theme_constant_override("separation", 16)
	pack_col.add_child(pack_head)
	_pack_title = _caption("Basket")
	pack_head.add_child(_pack_title)
	_bag_row = BagRow.new(self)
	pack_head.add_child(_bag_row)
	_pack_grid = GridContainer.new()
	_pack_grid.columns = 8
	_pack_grid.add_theme_constant_override("h_separation", 4)
	_pack_grid.add_theme_constant_override("v_separation", 4)
	pack_col.add_child(_pack_grid)
	_pouch_title = _caption("Belt pouches")
	pack_col.add_child(_pouch_title)
	_pouch_grid = GridContainer.new()
	_pouch_grid.columns = 8
	_pouch_grid.add_theme_constant_override("h_separation", 4)
	_pouch_grid.add_theme_constant_override("v_separation", 4)
	pack_col.add_child(_pouch_grid)
	# Hotbar, with what you carry altogether.
	var bar_head := HBoxContainer.new()
	bar_head.add_theme_constant_override("separation", 6)
	left.add_child(bar_head)
	var bar_cap := _caption("Hotbar (1-8 to hold)")
	bar_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_head.add_child(bar_cap)
	_load = Button.new()
	_load.flat = true
	_load.focus_mode = Control.FOCUS_NONE
	_load.icon = GlanceIcons.icon("load")
	_load.add_theme_constant_override("icon_max_width", 20)
	_load.add_theme_font_size_override("font_size", INFO_FONT)
	_load.mouse_entered.connect(show_heavy.bind(true))
	_load.mouse_exited.connect(show_heavy.bind(false))
	bar_head.add_child(_load)
	_hotbar_row = HBoxContainer.new()
	_hotbar_row.add_theme_constant_override("separation", 4)
	left.add_child(_hotbar_row)
	var inv := authority.inventory(pid)
	for i in Inventory.hotbar_size(inv):
		_hotbar_row.add_child(_new_slot("hotbar:%d" % i, str(i + 1), CARRY_SLOT))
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
	_numbers_btn = _fold_button(func() -> void:
		numbers_open = not numbers_open
		_show_details())
	_numbers_btn.visible = false
	dbox.add_child(_numbers_btn)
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
	visible = false
	add_child(InventoryPad.new(self))   # picking up and moving stacks with a pad


## A flat text button that shows or folds away more words.
func _fold_button(pressed: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", INFO_FONT)
	b.pressed.connect(pressed)
	return b


func _caption(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UiStyle.heading_font())
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiStyle.ACCENT)
	return l


func _new_slot(addr: String, hint := "", side := ItemSlot.SIZE) -> ItemSlot:
	var s := ItemSlot.new().setup(addr, true, hint)
	s.set_side(side)
	s.slot_dropped.connect(_on_let_go)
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
	if not visible:
		UiSounds.play(self, "ui_bag")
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
	var k := PanelFit.factor(get_viewport_rect().size - Vector2(MARGIN, MARGIN) * 2.0)
	scale = Vector2(k, k)
	_fit()
	position = ((get_viewport_rect().size - size * k) * 0.5).round().max(position)


## No taller or wider than the screen from where the panel stands: what
## doesn't fit is scrolled. It doesn't move, so slots stay under the mouse.
func _fit() -> void:
	if not visible or not is_inside_tree():
		return
	var room := (get_viewport_rect().size - Vector2(MARGIN, MARGIN) - position) / scale.x
	var around := get_theme_stylebox("panel").get_minimum_size()
	around.y = get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_fit_lists(room.y - around.y)
	_scroll.fit(room - around)
	size = get_combined_minimum_size()


## The pack's and the open box's lists get the height the middle column has
## left over; if both want more, they share it. `tall` is the body's room.
func _fit_lists(tall: float) -> void:
	var boxed := _store_box.visible
	var used := _pack_scroll.get_combined_minimum_size().y
	if boxed:
		used += _store_scroll.get_combined_minimum_size().y
	var spare := tall - (_main_col.get_combined_minimum_size().y - used)
	var pack := _pack_scroll.body.get_combined_minimum_size().y
	var box := _store_scroll.body.get_combined_minimum_size().y if boxed else 0.0
	var pack_room := pack
	var box_room := box
	if pack + box > spare:
		if pack <= spare * 0.5:
			box_room = spare - pack
		elif box <= spare * 0.5:
			pack_room = spare - box
		else:
			pack_room = spare * 0.5
			box_room = spare * 0.5
	for pair: Array in [[_pack_scroll, pack_room], [_store_scroll, box_room]]:
		var list: FitScroll = pair[0]
		list.fit(Vector2(10000.0, floorf(pair[1])))


## A list that scrolls on its own inside the panel.
func _list() -> FitScroll:
	var list := FitScroll.new()
	list.least = Vector2(0, LEAST_LIST)
	return list


## Scroll every list round `c` so it shows, and return how far that moved it.
func reveal(c: Control) -> Vector2:
	var moved := _pack_scroll.reveal(c) + _store_scroll.reveal(c)
	# The outer scroll can't look inside a list: it shows the list itself.
	for list: FitScroll in [_pack_scroll, _store_scroll]:
		if list.is_ancestor_of(c):
			return moved + _scroll.reveal(list)
	return moved + _scroll.reveal(c)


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
			_pack_grid.add_child(_new_slot("pack:%d" % i, "", CARRY_SLOT))
	_pack_title.text = "Basket (%d slots)" % n if n > 0 else "No basket worn: put one on the Back slot"
	_bag_row.show_for(inv)
	# Pouch slots depend on the pouches hanging on the belt.
	var pn := Belt.pouch_slots(inv).size()
	if _pouch_grid.get_child_count() != pn:
		for c in _pouch_grid.get_children():
			_slots.erase((c as ItemSlot).addr)
			c.free()
		for i in pn:
			_pouch_grid.add_child(_new_slot("pouch:%d" % i, "", CARRY_SLOT))
	_pouch_title.text = "Belt pouches (%d slots, small items)" % pn
	_pouch_title.visible = pn > 0
	_pouch_grid.visible = pn > 0
	# A box or basket that is open takes the place of the words above.
	for c: Control in [_glance, _vitals, _surround]:
		c.visible = not _store_box.visible
	_pack_grid.columns = 8 if n <= 16 else 10
	_pouch_grid.columns = 8 if pn <= 16 else 10
	var rows := ceili(n / float(_pack_grid.columns)) + ceili(pn / float(_pouch_grid.columns))
	if _store_box.visible:
		rows += ceili(_store_grid.get_child_count() / float(_store_grid.columns))
	var side := CARRY_SLOT if rows <= 2 else SMALL_SLOT
	for addr: String in _slots:
		if not (addr.begins_with("worn:") or addr.begins_with("belt:")):
			(_slots[addr] as ItemSlot).set_side(side)
	var square := DROP_SIDE if rows <= 2 else SMALL_SLOT * 1.75
	_drop.custom_minimum_size = Vector2(square, square)
	_you.refresh(inv, authority.body_of(pid), EquipmentView.totals_text(authority.vitals(pid), Inventory.worn_stacks(inv)), authority.look_of(pid))
	_you.set_wet(WetLook.share(authority.vitals(pid)))
	refresh_surroundings()
	var sel := Inventory.selected_addr(inv)
	_shown_store = Storage.open_id(authority, pid)
	for addr in _slots:
		var slot: ItemSlot = _slots[addr]
		slot.store_id = _shown_store
		slot.show_stack(Inventory.get_slot(inv, addr), addr == sel)
	_follow_drag()
	if _hint_from != "":
		show_hints(_hint_from, _hint_count)
	if _heavy_shown:
		show_heavy(true)
	var w := authority.carry_kg(pid)
	_load.text = HUD.load_text(w, authority.load_speed_factor(pid), authority.can_sprint_load(pid), authority.heavy_kg())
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
				_store_grid.add_child(_new_slot("store:%d" % i, "", CARRY_SLOT))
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


## A stack let go on a slot. Two parts that join go to the two hands and the
## screen closes (JoinPartner); anything else moves as usual, saying why when
## the two would join but can't yet.
func _on_let_go(from: String, to: String, count: int, selection: Dictionary) -> void:
	if not JoinPartner.pair(authority, pid, from, to).is_empty():
		var why := JoinPartner.why_not(authority, pid, from, to)
		if why == "":
			authority.request_join_parts(pid, from, to)
			play_requested.emit()
			return
		authority.feedback.emit(pid, why)
	_on_dropped(from, to, count, selection)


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
		var free := _free_slot(inv, Inventory.area_of(addr), st)
		if free == "":
			authority.feedback.emit(pid, "No free slot to split into.")
		else:
			chosen["target_store"] = Storage.open_id(authority, pid)
			chosen["to"] = Storage.selection_key(Inventory.get_slot(inv, free))
			authority.request_move(pid, addr, free, int(st["count"]) / 2, chosen)
	refresh()


## First empty slot that takes half of `st`, preferring the same area. It stays
## on its own side: what you carry isn't split into the store that is open.
static func _free_slot(inv: Dictionary, area: String, st: Dictionary) -> String:
	var half := st.duplicate()
	half["count"] = maxi(1, int(st["count"]) / 2)
	var order := Inventory.addresses(inv)
	order.sort_custom(func(a: String, b: String) -> bool:
		return int(Inventory.area_of(a) == area) > int(Inventory.area_of(b) == area))
	for a in order:
		if a != "back:0" and (Inventory.area_of(a) == "store") == (area == "store") and Inventory.get_slot(inv, a) == null and Inventory.refuse(inv, a, half) == "":
			return a
	return ""


func drop_from(addr: String, count: int) -> void:
	authority.request_drop(pid, addr, count, Player.set_down_at({}, player.position, player.look_dir()))
	refresh()


## Dragging a slot off the screen drops it (Block, 2026-12-28). Only a button
## that came up out there does: a drag cancelled or closed keeps the item.
func _input(event: InputEvent) -> void:
	var m := event as InputEventMouseButton
	if m == null or _dragging.is_empty():
		return
	if m.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()   # let through, it would cancel the drag
		if m.pressed:
			var at := get_global_transform() * (make_input_local(m) as InputEventMouseButton).position
			if _drop.get_global_rect().has_point(at):
				drop_from(str(_dragging["slot_from"]), 1)
			else:
				_put_one_down(_slot_at(at))
		return
	if m.pressed or m.button_index != MOUSE_BUTTON_LEFT:
		return
	_let_go_off = not Rect2(Vector2.ZERO, size).has_point((make_input_local(m) as InputEventMouseButton).position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		var ours: bool = visible and data is Dictionary and (data as Dictionary).has("slot_from")
		_dragging = data if ours else {}
		_let_go_off = false
		if ours:
			show_hints(str(_dragging["slot_from"]), int(_dragging["count"]))
	elif what == NOTIFICATION_DRAG_END and not _dragging.is_empty():
		if visible and _let_go_off and not get_viewport().gui_is_drag_successful():
			drop_from(str(_dragging["slot_from"]), int(_dragging["count"]))
		_dragging = {}
		show_hints("")


## The slot drawn at `at`, not one scrolled out of its list.
func _slot_at(at: Vector2) -> ItemSlot:
	for addr: String in _slots:
		var slot: ItemSlot = _slots[addr]
		if not slot.is_visible_in_tree() or not slot.get_global_rect().has_point(at):
			continue
		var shown := true
		for list: FitScroll in [_pack_scroll, _store_scroll]:
			if list.is_ancestor_of(slot) and not list.get_global_rect().has_point(at):
				shown = false
		if shown:
			return slot
	return null


## Right-click while dragging: one of the carried stack goes into `to`.
func _put_one_down(to: ItemSlot) -> void:
	var from := str(_dragging.get("slot_from", ""))
	var source := _slots.get(from) as ItemSlot
	if to == null or to.addr == from or source == null or source.stack == null:
		return
	var only := int(_dragging["count"]) == 1
	_dragging["item"] = str(source.stack["item"])
	_dragging["stale"] = true
	_on_dropped(from, to.addr, 1, {"store": int(_dragging.get("store", -1)), "target_store": to.store_id,
		"from": str(_dragging.get("from_key", "")), "to": to.shown_key})
	if only and not _dragging.is_empty():
		get_viewport().gui_cancel_drag()


## The stack being dragged can change under the cursor (our own right clicks,
## spoilage, a co-op partner): end the drag if it is gone, else take its new key
## and redraw what follows the cursor.
func _follow_drag() -> void:
	if not _dragging.has("item"):
		return
	var slot := _slots.get(str(_dragging["slot_from"])) as ItemSlot
	if slot == null or slot.stack == null or str(slot.stack["item"]) != str(_dragging["item"]):
		get_viewport().gui_cancel_drag()
		return
	if bool(_dragging.get("stale", false)) and slot.shown_key != str(_dragging.get("from_key", "")):
		_dragging["from_key"] = slot.shown_key
		_dragging["stale"] = false
	var preview := _dragging.get("preview") as ItemSlot
	if is_instance_valid(preview) and int(_dragging["count"]) != 1:
		preview.show_stack(slot.stack)


## Light up what would take the stack carried from `from` ("" ends it).
func show_hints(from: String, count := -1) -> void:
	_hint_from = from
	_hint_count = count
	var inv: Dictionary = authority.inventory_view(pid) if from != "" else {}
	for addr: String in _slots:
		var verdict := DragHints.NONE if from == "" else DragHints.verdict(inv, from, addr, count)
		if from != "" and not JoinPartner.pair(authority, pid, from, addr).is_empty():
			verdict = DragHints.GOOD   # the two join
		(_slots[addr] as ItemSlot).set_drag_hint(verdict)


## Mark the heaviest stacks, and weigh the really heavy ones.
func show_heavy(on: bool) -> void:
	_heavy_shown = on
	var inv: Dictionary = authority.inventory_view(pid)
	var top: Array[String] = []
	if on:
		top = LoadCulprits.heaviest(inv)
	for addr: String in _slots:
		var tag := ""
		if on and not addr.begins_with("store:"):
			tag = LoadCulprits.tag(addr, Inventory.get_slot(inv, addr))
		(_slots[addr] as ItemSlot).set_heavy(addr in top, tag)


func _on_put_away() -> void:
	var inv := authority.inventory_view(pid)
	var addrs := PutAway.addresses(inv)
	if addrs.is_empty():
		authority.feedback.emit(pid, "Nothing you carry matches what is in here, or there is no room for it.")
	for addr in addrs:
		var slot := _slots.get(addr) as ItemSlot
		if slot != null:
			authority.request_quick_move(pid, addr, {"store": slot.store_id, "target_store": slot.store_id,
				"from": slot.shown_key, "to": ""})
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
		_numbers_btn.visible = false
		_details.text = empty_help()
		_set_uses("")
		return
	var lines := Quality.describe(st)
	if (st as Dictionary).has("contents"):
		for c in st["contents"]:
			if c != null:
				lines.append("  contains: " + Inventory.label(c))
	lines.append_array(Guard.describe(str(st["item"])))
	lines.append_array(Clothing.describe(st, float(authority.vitals(pid).get("wet", 0.0))))
	var cl := Cords.describe(st)   # how much a cord, twine or rope holds (question 1491)
	if cl != "":
		lines.append(cl)
	var ranking := MaterialAdvice.describe(st)   # how its materials rank, what it is good for
	lines.append_array(ranking)
	var sl := Salting.describe(st)   # salted food fills more (question 2016)
	if sl != "":
		lines.append(sl)
	if Maps.is_map(str(st["item"])):
		lines.append(Maps.describe(st))
	elif Hands.two_handed(str(st["item"])):
		lines.append("Takes both hands: it can't go in the off-hand.")
	if int((st as Dictionary).get("count", 1)) > 1 or (st as Dictionary).has("contents"):
		lines.append("Weight here: %s" % Units.mass(Inventory.stack_weight(st)))
	# What the character makes of it, with what they carry (Thoughts).
	var th := Thoughts.remark_item(authority, pid, str(st["item"]))
	if not th.is_empty():
		lines.append("")
		lines.append(Thoughts.quoted(th))
	var views := DetailLines.split(lines, ranking)
	_numbers_btn.visible = (views["short"] as PackedStringArray).size() < (views["full"] as PackedStringArray).size()
	_numbers_btn.text = "▾ How the quality is worked out" if numbers_open else "▸ How the quality is worked out"
	if not numbers_open:
		lines = views["short"]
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


## The square to drag a slot onto to drop it in front of you (off the screen
## does the same).
class DropZone extends PanelContainer:
	var panel: InventoryPanel

	func _init() -> void:
		custom_minimum_size = Vector2(InventoryPanel.DROP_SIDE, InventoryPanel.DROP_SIDE)
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.35, 0.12, 0.08, 0.45)
		box.border_color = Color(0.85, 0.45, 0.3, 0.8)
		box.set_border_width_all(2)
		box.set_corner_radius_all(4)
		add_theme_stylebox_override("panel", box)
		var l := Label.new()
		l.text = "Drop item"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UiStyle.heading_font())
		l.add_theme_font_size_override("font_size", 18)
		add_child(l)

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("slot_from")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		panel.drop_from(data["slot_from"], int(data["count"]))


func refresh_surroundings() -> void:
	var r := Surroundings.report(authority, pid)
	var v := authority.vitals(pid)
	var worn := Inventory.worn_stacks(authority.inventory_view(pid))
	_glance.show_report(r, Survival.comfort_c(v, worn), SummerHeat.heating(v))
	_vitals.show_vitals(v)
	# What each HUD badge means: their tooltips can't be hovered while playing.
	var badges := HudStatus.of(authority, pid)
	var now := PackedStringArray()
	for b in badges:
		now.append("[color=#%s]%s[/color]  ·  %s" % [(b[1] as Color).to_html(false), str(b[0]), str(b[2])])
	if now.is_empty():
		now.append("Nothing is bothering you.")
	_surround.text = "\n".join(now)
	_shelter.text = Surroundings.shelter_text(r, shelter_open)
	_shelter_btn.text = "▾ Fewer shelter needs" if shelter_open else "▸ All shelter needs"
	_surround_full = Surroundings.text(r)
	var acting := HudStatus.explained(badges)
	if acting != "":
		_surround_full += "\n\nActing on you now:\n" + acting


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


## Where you are and what acts on you, all of it in words.
func surroundings_text() -> String:
	return _surround_full


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_surround_t += delta
	if _surround_t >= 1.0:
		_surround_t = 0.0
		refresh_surroundings()
		refresh_goals()
