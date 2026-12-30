class_name TradePanel
extends PanelContainer
## The trade window (settlements, first test version; Block, question 2263:
## a trade window listing both sides; question 2267: a balance bar for how
## fair they find the offer). E on one of a band's people opens it. Left:
## what you carry that they have a use for; right: what they hold. Click
## "+1" or "All" to put things on the mat between you, "-" to take them off;
## the bar shows how they see it, and Trade goes to the host
## (GameAuthority.request_trade), which decides. At a smith the right side
## starts with what the smith can cast or mend for you (Smithies.offers): one
## of them is put on the mat with a click, and Trade becomes Order
## (request_smith_order). The world keeps running;
## E or Esc closes.

signal finished

const ROW_FONT := 14

var authority: GameAuthority
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var person_id := -1
var _give := {}   # inventory address -> [count offered, row snapshot]
var _take := {}   # their store index -> [count asked, row snapshot]
var _work := {}   # the smith's work chosen: one of Smithies.offers, or empty
var _notice := ""
var _title: Label
var _away_btn: Button   # a visitor's (CampVisits)
var _standing: Label
var _mine: VBoxContainer
var _theirs: VBoxContainer
var _give_list: VBoxContainer
var _take_list: VBoxContainer
var _bar: ProgressBar
var _bar_fill: StyleBoxFlat
var _words: Label
var _trade_btn: Button
var _shown := ""
var _accum := 0.0


func setup(a: GameAuthority) -> void:
	authority = a
	authority.inventory_changed.connect(func(_p: int) -> void:
		if visible:
			refresh())
	MenuSkin.dress(self, Color(0.07, 0.07, 0.06, 0.94))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(880, 0)
	add_child(box)
	_title = Label.new()
	UiStyle.heading(_title)
	box.add_child(_title)
	_standing = Label.new()
	_standing.add_theme_font_size_override("font_size", 14)
	box.add_child(_standing)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	box.add_child(cols)
	_mine = _column(cols, "What you carry that they want")
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(240, 0)
	mid.add_theme_constant_override("separation", 6)
	cols.add_child(mid)
	_give_list = _list(mid, "You give")
	_take_list = _list(mid, "You get")
	_theirs = _column(cols, "What they have")
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 18)
	_bar_fill = StyleBoxFlat.new()
	_bar.add_theme_stylebox_override("fill", _bar_fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.13, 0.1, 0.9)
	_bar.add_theme_stylebox_override("background", bg)
	box.add_child(_bar)
	var marks := Label.new()
	marks.text = "they want more                                fair                                you give more"
	marks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marks.add_theme_font_size_override("font_size", 11)
	marks.modulate = Color(1, 1, 1, 0.6)
	box.add_child(marks)
	_words = Label.new()
	_words.add_theme_font_size_override("font_size", 15)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_words)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	box.add_child(btns)
	_trade_btn = Button.new()
	_trade_btn.text = "Trade"
	_trade_btn.focus_mode = Control.FOCUS_NONE
	_trade_btn.pressed.connect(_do_trade)
	btns.add_child(_trade_btn)
	var clear := Button.new()
	clear.text = "Clear"
	clear.focus_mode = Control.FOCUS_NONE
	clear.pressed.connect(func() -> void:
		_clear_offer()
		refresh())
	btns.add_child(clear)
	_away_btn = Button.new()
	_away_btn.text = "Send them away"
	_away_btn.focus_mode = Control.FOCUS_NONE
	_away_btn.pressed.connect(func() -> void: authority.request_camp(pid, "send_away", person_id))
	btns.add_child(_away_btn)
	var hint := Label.new()
	KeyBinds.label(hint, "Things are worth the work in them, by quality, wear, freshness and how much they need that kind now. Giving more than you take earns their goodwill, which counts in later trades.  ·  E / Esc closes")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A wrapping label measures its height at the width it has now, which is
	# none before its first layout: one word a line, thousands of pixels tall,
	# and the window opened that tall with everything off screen (Kyle,
	# 2026-12-23: "trade window is empty"). Give it the box's width up front.
	hint.custom_minimum_size = Vector2(box.custom_minimum_size.x, 0)
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	box.add_child(hint)
	visible = false


func _column(parent: Control, heading: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(300, 0)
	col.add_theme_constant_override("separation", 4)
	parent.add_child(col)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 15)
	col.add_child(h)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	return rows


func _list(parent: Control, heading: String) -> VBoxContainer:
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 15)
	parent.add_child(h)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size = Vector2(240, 140)
	rows.add_theme_constant_override("separation", 2)
	parent.add_child(rows)
	return rows


func open_on(id: int) -> void:
	person_id = id
	_clear_offer()
	visible = true
	refresh()
	if not visible:
		return
	_fit()
	_fit.call_deferred()   # again once laid out, in case anything else wraps


## Shrink to what it holds and sit in the middle of the window.
func _fit() -> void:
	if not visible:
		return
	size = Vector2.ZERO
	size = get_combined_minimum_size()
	position = ((get_viewport_rect().size - size) * 0.5).round()


func close() -> void:
	visible = false
	person_id = -1


func _record() -> Dictionary:
	return Settlements.record_of_person(authority, authority.entities.get_entity(person_id))


## Both sides and the bar, rebuilt when what either holds changes. Closes when
## the person has gone or you have walked away.
func refresh() -> void:
	var e := authority.entities.get_entity(person_id)
	var rec := _record()
	var visitor := CampVisits.is_visitor(e)
	if not Settlements.trades(e) or rec.is_empty() or (visitor and (e["visit"] as Dictionary).has("leaving")) or not authority.players.has(pid) \
			or (authority.players[pid]["pos"] as Vector3).distance_to(Settlements.pos_at(e, authority.clock.hours)) > float(Settlements.cfg("people").get("reach_m", 3.5)) + 2.5:
		finished.emit()
		return
	var inv := authority.inventory(pid)
	var stores: Array = rec.get("stores", []) if not visitor else []   # nothing with them
	if not _choices_current(inv, stores):
		_clear_offer("The trade goods changed. Choose your offer again.")
	_title.text = "%s, %s  ·  %s" % [str(e.get("name", "")), str(e.get("role", "")), str(rec.get("name", ""))]
	_standing.text = Settlements.standing_words(rec, pid)
	_away_btn.visible = visitor
	if visitor:
		_standing.text = CampVisits.asks(e)
	elif CampNeeds.kind(rec) != "":
		_standing.text += "  " + CampNeeds.words(rec)
	if Smithies.is_smith(e):
		_standing.text = (_standing.text + "  " + Smithies.order_words(rec, pid, authority.clock.hours)).strip_edges()
	var key := JSON.stringify([Inventory.stacks(inv).size(), _inv_key(inv), stores, _give, _take, _work, Smithies.order_of(rec, pid).is_empty()], "", true, true)
	if key != _shown:
		_shown = key
		_rebuild(inv, stores, rec)
	_show_balance(inv, stores, rec)


static func _inv_key(inv: Dictionary) -> Array:
	var out: Array = []
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null:
			out.append([addr, Storage.selection_key(st)])
	return out


## The entire offer is one choice: never silently turn a fair exchange into
## a different exchange or a gift when one side changes.
func _choices_current(inv: Dictionary, stores: Array) -> bool:
	for addr in _give:
		var st = Inventory.get_slot(inv, addr)
		var chosen: Array = _give[addr]
		if st == null or not Inventory.area_of(addr) in Settlements.TRADE_AREAS or Storage.selection_key(st) != chosen[1] or int(chosen[0]) > int(st["count"]):
			return false
	for i in _take:
		var chosen: Array = _take[i]
		if int(i) < 0 or int(i) >= stores.size() or Storage.selection_key(stores[int(i)]) != chosen[1] or int(chosen[0]) > int(stores[int(i)]["count"]):
			return false
	return _work.is_empty() or _work_now(inv)


## Can the smith still do the chosen work: the tool is where it was, or the
## copper is still there beside the goods offered?
func _work_now(inv: Dictionary) -> bool:
	for o in Smithies.offers(_left_of(inv)):
		if o["kind"] == _work["kind"] and o["what"] == _work["what"] and o["key"] == _work["key"]:
			return bool(o["ok"])
	return false


## What you carry less the goods on the mat: they can't pay twice.
func _left_of(inv: Dictionary) -> Dictionary:
	var left: Dictionary = inv.duplicate(true)
	for addr in _give:
		Inventory.remove(left, str(addr), _chosen_count(_give, addr))
	return left


func _clear_offer(notice := "") -> void:
	_give.clear()
	_take.clear()
	_work = {}
	_notice = notice
	_shown = "?"


static func _chosen_count(choices: Dictionary, row: Variant) -> int:
	return int(choices.get(row, [0, ""])[0])


## The row key is captured when the button is drawn, not when it is clicked.
func _choose(choices: Dictionary, row: Variant, key: String, count: int) -> void:
	if choices.has(row) and choices[row][1] != key:
		_clear_offer("The trade goods changed. Choose your offer again.")
	else:
		_notice = ""
		choices[row] = [_chosen_count(choices, row) + count, key]
	refresh()


func _rebuild(inv: Dictionary, stores: Array, rec: Dictionary) -> void:
	for list in [_mine, _theirs, _give_list, _take_list]:
		for c in (list as Control).get_children():
			# A pressed button can be in this row; do not free it mid-signal.
			(list as Control).remove_child(c)
			c.queue_free()
	var h := authority.clock.hours
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st == null or Settlements.unit_worth(st) <= 0.0 or not Inventory.area_of(addr) in Settlements.TRADE_AREAS:
			continue
		var left := int(st["count"]) - _chosen_count(_give, addr)
		if left <= 0:
			continue
		var nd := Settlements.need(rec, Settlements.kind_of_stack(st), h)
		var note := "they need this" if nd >= 1.2 else ("they have plenty" if nd < 0.6 else "")
		if StackState.filled(st):
			note = "empty it first"   # they'd trade for the vessel alone (Settlements.given)
		elif TradeWorth.note(st) != "":
			note = TradeWorth.note(st) if note == "" else "%s; %s" % [note, TradeWorth.note(st)]
		var key := Storage.selection_key(st)
		_row(_mine, st, left, note, func(n: int) -> void: _choose(_give, addr, key, n))
	if Smithies.is_smith(authority.entities.get_entity(person_id)):
		_smith_rows(inv, rec)
	for i in stores.size():
		var st: Dictionary = stores[i]
		var left := int(st["count"]) - _chosen_count(_take, i)
		if left <= 0:
			continue
		var key := Storage.selection_key(st)
		_row(_theirs, st, left, TradeWorth.note(st), func(n: int) -> void:
			_work = {}
			_choose(_take, i, key, n))
	if _mine.get_child_count() == 0:
		_note(_mine, "Nothing you carry is of use to them.")
	if _theirs.get_child_count() == 0:
		_note(_theirs, "They have nothing with them. What you give is a gift." if CampVisits.is_visitor(authority.entities.get_entity(person_id)) else "They have nothing left to trade this season.")
	for addr in _give:
		var st = Inventory.get_slot(inv, addr)
		if st != null:
			_back_row(_give_list, st, _chosen_count(_give, addr), func() -> void:
				_give.erase(addr)
				refresh())
	if not _work.is_empty():
		_back_row(_take_list, _work["st"], 1, func() -> void:
			_work = {}
			refresh())
	for i in _take:
		_back_row(_take_list, stores[int(i)], _chosen_count(_take, i), func() -> void:
			_take.erase(i)
			refresh())


## The smith's work: what could be mended of yours, then what can be cast.
## Goods and work are bargained for apart, so choosing one clears the other.
func _smith_rows(inv: Dictionary, rec: Dictionary) -> void:
	if not Smithies.order_of(rec, pid).is_empty():
		_note(_theirs, Smithies.order_words(rec, pid, authority.clock.hours) + " One piece at a time.")
		return
	_note(_theirs, "Ask for a piece, put goods on the mat to pay for the work, then press Order.")
	for o in Smithies.offers(_left_of(inv)):
		if not _work.is_empty() and o["kind"] == _work["kind"] and o["what"] == _work["what"] and o["key"] == _work["key"]:
			continue
		var text := "%s: %s\n%s" % ["Mend" if o["kind"] == "mend" else "Cast", ItemDefs.stack_name(o["st"]), o["note"]]
		_work_row(o["st"], text, bool(o["ok"]), func() -> void:
			_take.clear()
			_notice = ""
			_work = o
			refresh())


func _work_row(st: Dictionary, text: String, ok: bool, pick: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_theirs.add_child(row)
	var icon := ItemSlot.new().setup("trade", false)
	icon.show_stack(st)
	row.add_child(icon)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", ROW_FONT)
	row.add_child(l)
	var b := Button.new()
	b.text = "Ask"
	b.disabled = not ok
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(pick)
	row.add_child(b)


## A row on one side: icon, "3 Dried fish" and its note, +1 and All.
func _row(list: VBoxContainer, st: Dictionary, left: int, note: String, add: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	list.add_child(row)
	var icon := ItemSlot.new().setup("trade", false)
	icon.show_stack(st)
	row.add_child(icon)
	var l := Label.new()
	l.text = "%d %s%s" % [left, ItemDefs.stack_name(st), ("\n" + note) if note != "" else ""]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", ROW_FONT)
	row.add_child(l)
	for n in [1, left]:
		var b := Button.new()
		b.text = "+1" if n == 1 else "All"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(add.bind(n))
		row.add_child(b)
		if left == 1:
			break


## A row on the mat: "2 Dried fish" and "-" to take it back off.
func _back_row(list: VBoxContainer, st: Dictionary, n: int, back: Callable) -> void:
	var row := HBoxContainer.new()
	list.add_child(row)
	var l := Label.new()
	l.text = "%d %s" % [n, ItemDefs.stack_name(st)]
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", ROW_FONT)
	row.add_child(l)
	var b := Button.new()
	b.text = "-"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(back)
	row.add_child(b)


func _note(list: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", ROW_FONT)
	l.modulate = Color(1, 1, 1, 0.65)
	list.add_child(l)


## The offer as stacks, for Settlements.balance.
func offer(inv: Dictionary, stores: Array) -> Array:
	var give: Array = []
	var take: Array = []
	for addr in _give:
		var st = Inventory.get_slot(inv, addr)
		if st != null:
			give.append(Inventory.piece_of(st, _chosen_count(_give, addr)))
	for i in _take:
		take.append(Inventory.piece_of(stores[int(i)], _chosen_count(_take, i)))
	return [give, take]


## The bar: half way is fair; fuller, they think you give more.
func _show_balance(inv: Dictionary, stores: Array, rec: Dictionary) -> void:
	var o := offer(inv, stores)
	var b := Settlements.balance(rec, pid, o[0], o[1], authority.clock.hours, float(_work.get("work_h", 0.0)))
	var empty: bool = (o[0] as Array).is_empty() and (o[1] as Array).is_empty() and _work.is_empty()
	_bar.value = 0.5 if empty else clampf(float(b["ratio"]) * 0.5, 0.0, 1.0)
	_bar_fill.bg_color = Color(0.45, 0.62, 0.3) if b["ok"] else Color(0.7, 0.32, 0.22)
	_words.text = _notice if _notice != "" else ("Put things on either side to see what they think." if empty else str(b["words"]))
	_trade_btn.disabled = empty or not b["ok"]
	_trade_btn.text = "Trade" if _work.is_empty() else "Order"


func _do_trade() -> void:
	# Recheck before dispatch, including changes since the last half-second refresh.
	refresh()
	if not visible or (_give.is_empty() and _take.is_empty() and _work.is_empty()) or _trade_btn.disabled:
		return
	var give: Array = []
	var take: Array = []
	for addr in _give:
		give.append([str(addr), _chosen_count(_give, addr), _give[addr][1]])
	for i in _take:
		take.append([int(i), _chosen_count(_take, i), _take[i][1]])
	var res := authority.request_trade(pid, person_id, give, take) if _work.is_empty() \
		else authority.request_smith_order(pid, person_id, str(_work["kind"]), str(_work["what"]), str(_work["key"]), give)
	if res.get("ok", false):
		_clear_offer()
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and KeyBinds.is_press(event) and KeyBinds.hit(event, "use"):
		finished.emit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum >= 0.5:   # the season, their goods and other players change things
		_accum = 0.0
		refresh()
