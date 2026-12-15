class_name SpawnPanel
extends PanelContainer
## The "Items" page of the debug menu (F6): build any item from chosen part
## materials and conditions, with an optional process modifier, see its
## quality breakdown live, and put it in the inventory. Also gives the old
## test kit (a new game starts with nothing since Milestone 2).

## The F6 warmth stand-in steps, in °C added to the air.
const WARMTH_STEPS := [0.0, 5.0, 10.0, 20.0]

var authority: GameAuthority
var pid := 1
var _item: OptionButton
var _parts_box: VBoxContainer
var _count: SpinBox
var _mod: SpinBox
var _preview: Label
var _warm: OptionButton
var _item_ids: Array = []
var _part_opts: Array = []   # [material OptionButton, condition OptionButton, role, materials list]


func setup(a: GameAuthority) -> void:
	authority = a
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # the debug menu draws the frame
	custom_minimum_size = Vector2(900, 400)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	cols.add_child(left)
	var title := Label.new()
	title.text = "Build any item from the materials and conditions you choose."
	left.add_child(title)
	_item = OptionButton.new()
	_item_ids = GameData.items().keys()
	for id in _item_ids:
		_item.add_item("%s  [%s]" % [GameData.item(id)["name"], id])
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
		authority.feedback.emit(pid, "Test kit added (anything that didn't fit is at your feet)."))
	left.add_child(kit)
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
	_preview.custom_minimum_size = Vector2(440, 0)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cols.add_child(_preview)
	_rebuild_parts()


func _rebuild_parts() -> void:
	for c in _parts_box.get_children():
		c.queue_free()
	_part_opts.clear()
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
	var st := _stack()
	var n := authority.debug_give_stack(pid, st)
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
