class_name SpawnPanel
extends PanelContainer
## The "Items" page of the debug menu (F6): build any item from chosen part
## materials and conditions, with an optional process modifier, see its
## quality breakdown live, and put it in the inventory. Also gives the old
## test kit (a new game starts with nothing since Milestone 2).

## The F6 warmth stand-in steps, in °C added to the air.
const WARMTH_STEPS := [0.0, 5.0, 10.0, 20.0]

var authority: GameAuthority
var pid: int:
	get:
		return authority.ui_pid if authority != null else 0
var _item: OptionButton
var _parts_box: VBoxContainer
var _count: SpinBox
var _mod: SpinBox
var _preview: Label
var _warm: OptionButton
var _item_ids: Array = []
var _cat: OptionButton
var _search: LineEdit
var _part_opts: Array = []   # [material OptionButton, condition OptionButton, role, materials list]


func setup(a: GameAuthority) -> void:
	authority = a
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # the debug menu draws the frame
	# No fixed width: the preview drops under the form on a screen too narrow for
	# both (the F6 menu fits the screen, Block, 2026-12-28).
	custom_minimum_size = Vector2(0, 400)
	var cols := HFlowContainer.new()
	cols.add_theme_constant_override("h_separation", 16)
	cols.add_theme_constant_override("v_separation", 8)
	add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	cols.add_child(left)
	var title := Label.new()
	title.text = "Build any item from the materials and conditions you choose."
	left.add_child(title)
	# Category and search narrow the item list (M6 playtest).
	var frow := HBoxContainer.new()
	left.add_child(frow)
	_cat = OptionButton.new()
	_cat.add_item(ItemCategories.ALL)
	for c in ItemCategories.ORDER:
		_cat.add_item(c)
	_cat.item_selected.connect(func(_i): _refill_items())
	frow.add_child(_cat)
	_search = LineEdit.new()
	_search.placeholder_text = "Search items"
	_search.custom_minimum_size = Vector2(200, 0)
	_search.text_changed.connect(func(_t): _refill_items())
	frow.add_child(_search)
	_item = OptionButton.new()
	_item.item_selected.connect(func(_i): _rebuild_parts())
	left.add_child(_item)
	_parts_box = VBoxContainer.new()
	left.add_child(_parts_box)
	var row := HBoxContainer.new()
	left.add_child(row)
	var lc := Label.new()
	lc.text = "Count"
	row.add_child(lc)
	_count = SpinBox.new()
	_count.min_value = 1
	_count.max_value = 99
	row.add_child(_count)
	var lm := Label.new()
	lm.text = "  Process modifier (fatigue, surface...)"
	row.add_child(lm)
	_mod = SpinBox.new()
	_mod.min_value = 0.3
	_mod.max_value = 1.5
	_mod.step = 0.05
	_mod.value = 1.0
	_mod.value_changed.connect(func(_v): _update_preview())
	row.add_child(_mod)
	var give := Button.new()
	give.text = "Put in inventory"
	give.pressed.connect(_give)
	left.add_child(give)
	var kit := Button.new()
	kit.text = "Give test kit (six tools and a basket)"
	kit.pressed.connect(func():
		authority.give_test_kit(pid, authority.players[pid]["pos"])
		PlaytestLog.event("debug", {"gave": "test kit"})
		authority.feedback.emit(pid, "Test kit added (anything that didn't fit is at your feet)."))
	left.add_child(kit)
	var bkit := Button.new()
	bkit.text = "Give building kit (posts, panels, doors, beams, rafters, roofing)"
	bkit.pressed.connect(_give_building_kit)
	left.add_child(bkit)
	var bhint := Label.new()
	bhint.text = "Building: hold a piece, right-click a block top. Beams and rafters: right-click the start, then the end (C changes the pitch). C before placing a panel sets middle or flush."
	bhint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bhint.custom_minimum_size = Vector2(420, 0)
	bhint.add_theme_font_size_override("font_size", 12)
	bhint.modulate = Color(1, 1, 1, 0.7)
	left.add_child(bhint)
	# Survival debug (M3): until fire (M4) and shelter (M5) exist, a warmth
	# stand-in lets you test nights; it goes through the same warmth hook.
	var surv := HBoxContainer.new()
	left.add_child(surv)
	var refill := Button.new()
	refill.text = "Refill meters"
	refill.pressed.connect(func():
		authority.debug_refill(pid)
		authority.feedback.emit(pid, "Meters refilled."))
	surv.add_child(refill)
	var freeze := CheckButton.new()
	freeze.text = "Freeze meters"
	freeze.toggled.connect(func(on: bool): authority.survival_frozen = on)
	surv.add_child(freeze)
	var warm := OptionButton.new()
	for w in WARMTH_STEPS:
		warm.add_item(warmth_label(w))
	warm.item_selected.connect(func(i: int): authority.debug_warmth_c = float(WARMTH_STEPS[i]))
	surv.add_child(warm)
	_warm = warm
	_preview = Label.new()
	_preview.custom_minimum_size = Vector2(340, 0)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cols.add_child(_preview)
	_refill_items()


## Fill the item list from the chosen category and search text.
func _refill_items() -> void:
	var keep: String = _item_ids[_item.selected] if _item.selected >= 0 and _item.selected < _item_ids.size() else ""
	_item_ids = ItemCategories.filter(_cat.get_item_text(_cat.selected), _search.text)
	_item.clear()
	for id in _item_ids:
		_item.add_item("%s  [%s]" % [GameData.item(id)["name"], id])
	if _item_ids.is_empty():
		_item.add_item("(no items match)")
		_item.disabled = true
	else:
		_item.disabled = false
		_item.selected = maxi(0, _item_ids.find(keep))
	_rebuild_parts()


## Every building piece in a useful amount (test_kit.building in
## data/items.json); what doesn't fit is dropped at your feet.
func _give_building_kit() -> void:
	var dropped := 0
	for e in GameData.test_kit().get("building", []):
		var st := Quality.make_stack(str(e[0]), int(e[1]))
		dropped += int(st["count"]) - authority.debug_give_stack(pid, st)
	PlaytestLog.event("debug", {"gave": "building kit"})
	authority.feedback.emit(pid, "Building kit added%s." % ("" if dropped == 0 else " (%d didn't fit and are at your feet)" % dropped))


func _rebuild_parts() -> void:
	for c in _parts_box.get_children():
		c.queue_free()
	_part_opts.clear()
	if _item_ids.is_empty():
		_preview.text = ""
		return
	var d := GameData.item(_item_ids[_item.selected])
	_count.max_value = int(d.get("stack", 1)) * 6
	for p in d.get("parts", []):
		var row := HBoxContainer.new()
		_parts_box.add_child(row)
		var l := Label.new()
		l.text = "%s:" % p.get("label", GameData.role(p["role"]).get("name", p["role"]))
		l.custom_minimum_size = Vector2(90, 0)
		row.add_child(l)
		var mats := GameData.materials_for_role(p["role"])
		var mo := OptionButton.new()
		for mid in mats:
			mo.add_item(GameData.material(mid)["name"])
		mo.selected = maxi(0, mats.find(p["default"]))
		row.add_child(mo)
		var cat: String = GameData.role(p["role"])["category"]
		var conds := GameData.conditions_of(cat).keys()
		var co := OptionButton.new()
		for cid in conds:
			co.add_item(GameData.condition(cat, cid)["name"])
		co.selected = maxi(0, conds.find(p["default_condition"]))
		row.add_child(co)
		mo.item_selected.connect(func(_i): _update_preview())
		co.item_selected.connect(func(_i): _update_preview())
		_part_opts.append([mo, co, mats, conds])
	_update_preview()


func _stack() -> Dictionary:
	var choices := []
	for po in _part_opts:
		choices.append({"material": po[2][(po[0] as OptionButton).selected], "condition": po[3][(po[1] as OptionButton).selected]})
	var mods := [] if is_equal_approx(_mod.value, 1.0) else [_mod.value]
	return Quality.make_stack(_item_ids[_item.selected], int(_count.value), choices, mods)


func _update_preview() -> void:
	_preview.text = "\n".join(Quality.describe(_stack()))


func _give() -> void:
	if _item_ids.is_empty():
		return
	var st := _stack()
	var n := authority.debug_give_stack(pid, st)
	PlaytestLog.event("debug", {"item": str(st["item"]), "count": int(st["count"])})   # so the log tells F6 items from found ones
	authority.feedback.emit(pid, "Spawned %d x %s%s." % [int(st["count"]), GameData.item(st["item"])["name"],
		"" if n == int(st["count"]) else " (%d didn't fit and were dropped at your feet)" % (int(st["count"]) - n)])


## Called when the debug menu opens.
func refresh() -> void:
	_update_preview()
	if _warm != null:   # the units setting may have changed since
		for i in WARMTH_STEPS.size():
			_warm.set_item_text(i, warmth_label(WARMTH_STEPS[i]))


## "Warmth stand-in +5 °C" (or °F): the label goes through Units.
static func warmth_label(dc: float) -> String:
	return "Warmth stand-in %s" % Units.temp_diff(dc, 0, true)
