extends RefCounted
## What a slot shows about its stack, what a carried stack lights up, right
## click while dragging, "Put matching away" and the heaviest stacks (Block,
## 2026-12-28).


static func run(t) -> void:
	_marks(t)
	_hints(t)
	_put_away(t)
	_heavy(t)
	_pickup(t)
	_screen(t)


static func _stick(condition: String, n := 1) -> Dictionary:
	return Quality.make_stack("stick", n, [{"material": "hazel", "condition": condition}])


static func _marks(t) -> void:
	t.check(SlotMarks.wood(_stick("green")) == SlotMarks.GREEN_WOOD, "a green stick is marked green")
	t.check(SlotMarks.wood(_stick("seasoned")) == "", "a dry stick is left clean")
	t.check(SlotMarks.wood(_stick("punky")) == SlotMarks.PUNKY, "a rotting stick is marked as rotting")
	t.check(SlotMarks.wood(Quality.make_stack("hafted_stone_axe")) == "", "a tool has no wood mark")

	var mould := Quality.make_stack("unfired_chisel_mould")
	t.check(SlotMarks.waiting(mould) == 1.0, "wet clay shows a full damp bar")
	mould["dry"] = 0.75
	t.check(is_equal_approx(SlotMarks.waiting(mould), 0.25), "which drains as it dries")
	mould["dry"] = 1.0
	t.check(SlotMarks.waiting(mould) < 0.0, "and is gone when bone dry")
	mould["soak"] = 0.5
	t.check(is_equal_approx(SlotMarks.waiting(mould), 0.5), "rain on it brings the bar back")
	var hide := Quality.make_stack("red_deer_hide")
	t.check(SlotMarks.waiting(hide) < 0.0, "a hide that was never soaked has no bar")
	hide["lime_h"] = float(Liming.cfg()["soak_h"]) * 0.5
	t.check(is_equal_approx(SlotMarks.waiting(hide), 0.5), "one taken out of the lime half way shows half to go")

	var pot := Quality.make_stack("clay_pot")
	t.check(SlotMarks.holds(pot).is_empty(), "an empty open pot shows nothing")
	pot["water_l"] = Liquids.capacity(pot) * 0.5
	var held := SlotMarks.holds(pot)
	t.check(is_equal_approx(held["share"], 0.5) and held["color"] == SlotMarks.WATER_BLUE and not held["lid"],
		"a half full pot of water shows a half blue bar")
	pot["unsafe"] = true
	t.check(SlotMarks.holds(pot)["color"] == SlotMarks.UNSAFE, "pond water looks murky")
	pot["lid"] = Quality.make_stack("clay_pot_lid")
	t.check(bool(SlotMarks.holds(pot)["lid"]), "and a lid shows its cap")
	var crucible := Quality.make_stack("crucible")
	crucible["cu_kg"] = 1.25
	t.check(is_equal_approx(SlotMarks.holds(crucible)["share"], 0.5) and SlotMarks.holds(crucible)["color"] == SlotMarks.COPPER,
		"copper set in a crucible fills its bar by weight")
	crucible["sn_kg"] = 0.25
	t.check(SlotMarks.holds(crucible)["color"] == SlotMarks.BRONZE, "and bronze has its own colour")


## A fresh inventory with a basket on the back.
static func _inv() -> Dictionary:
	var inv := Inventory.create()
	inv["back"][0] = Quality.make_stack("withy_pack_basket")
	return inv


static func _hints(t) -> void:
	var inv := _inv()
	inv["hotbar"][0] = _stick("seasoned", 4)
	inv["hotbar"][1] = _stick("seasoned", 4)
	inv["hotbar"][2] = _stick("seasoned", Inventory.stack_limit("stick"))
	var before := inv.duplicate(true)
	t.check(DragHints.verdict(inv, "hotbar:0", "hotbar:1") == DragHints.GOOD, "a stack it tops up lights up")
	t.check(DragHints.verdict(inv, "hotbar:0", "hotbar:2") == DragHints.NO, "a full one is dimmed")
	t.check(DragHints.verdict(inv, "hotbar:0", "back:0") == DragHints.NO, "sticks don't go on your back")
	t.check(DragHints.verdict(inv, "hotbar:0", "hotbar:3") == DragHints.NONE, "an empty slot just takes them")
	t.check(DragHints.verdict(inv, "hotbar:0", "hotbar:0") == DragHints.NONE, "the slot it came from is left alone")
	t.check(inv == before, "asking moves nothing")
	inv["hotbar"][3] = inv["back"][0]
	inv["back"][0] = null
	t.check(DragHints.verdict(inv, "hotbar:3", "back:0") == DragHints.GOOD, "an empty back lights up for a basket")


static func _put_away(t) -> void:
	var inv := _inv()
	inv["store"] = [_stick("seasoned", 2), Quality.make_stack("hafted_stone_axe"), null, null]
	inv["hotbar"][0] = Quality.make_stack("hafted_stone_axe")
	inv["hotbar"][1] = _stick("seasoned", 3)
	inv["hotbar"][2] = Quality.make_stack("flint_nodule") if not GameData.item("flint_nodule").is_empty() else Quality.make_stack("chert_nodule")
	Inventory.pack(inv)[0] = _stick("green", 2)
	var got := PutAway.addresses(inv)
	t.check(got == ["hotbar:1", "pack:0"], "every carried stick goes, the axe and the stone stay (%s)" % str(got))
	t.check(inv["hotbar"][1] != null, "finding them moves nothing")
	inv["store"] = [null, null]
	t.check(PutAway.addresses(inv).is_empty(), "an empty box matches nothing")


static func _heavy(t) -> void:
	var inv := _inv()
	inv["hotbar"][0] = _stick("seasoned", 2)          # 0.8 kg
	inv["hotbar"][1] = _stick("seasoned", 20)         # 8 kg
	Inventory.pack(inv)[0] = Quality.make_stack("red_deer_hide")   # 4 kg
	var top := LoadCulprits.heaviest(inv)
	t.check(top == ["hotbar:1", "pack:0", "back:0"], "the heaviest stacks, heaviest first, the basket by itself (%s)" % str(top))
	t.check(LoadCulprits.tag("hotbar:1", inv["hotbar"][1]) == Units.mass(8.0), "a heavy stack says its weight")
	t.check(LoadCulprits.tag("hotbar:0", inv["hotbar"][0]) == "", "a light one doesn't")


static func _pickup(t) -> void:
	var inv := _inv()
	Inventory.add(inv, _stick("seasoned", 3))
	t.check(inv["hotbar"][0] != null, "with a basket on, the hotbar still fills first until you say otherwise")
	inv = _inv()
	BagRules.set_first(inv, true)
	Inventory.add(inv, _stick("seasoned", 3))
	t.check(inv["hotbar"][0] == null and Inventory.pack(inv)[0] != null, "switched on, sticks go in the basket")
	Inventory.add(inv, Quality.make_stack("hafted_stone_axe"))
	t.check(inv["hotbar"][0] != null and str(inv["hotbar"][0]["item"]) == "hafted_stone_axe", "a tool still goes to the hotbar")
	Inventory.add(inv, Quality.make_stack("clay_pot"))
	t.check(inv["hotbar"][1] != null and str(inv["hotbar"][1]["item"]) == "clay_pot", "and so does a pot")

	inv = _inv()
	t.check(BagRules.set_item(inv, "stick", true) == "", "sticks can be kept for the basket")
	var full := Inventory.stack_limit("stick")
	inv["hotbar"][0] = _stick("seasoned", full - 2)
	Inventory.add(inv, _stick("seasoned", 5))
	t.check(int(inv["hotbar"][0]["count"]) == full, "the stack in the hotbar is filled first")
	t.check(inv["hotbar"][1] == null and int(Inventory.pack(inv)[0]["count"]) == 3,
		"and the rest goes in the basket, though the hotbar has room")
	BagRules.set_item(inv, "stick", false)
	t.check(BagRules.items(inv).is_empty() and not BagRules.wants_bag(inv, "stick"), "taken off the list, they don't")
	var bare := Inventory.create()
	BagRules.set_first(bare, true)
	Inventory.add(bare, _stick("seasoned", 3))
	t.check(bare["hotbar"][0] != null, "with no basket the switch does nothing")
	BagRules.set_item(inv, "stick", true)
	var fresh := Inventory.create()
	BagRules.carry_over(inv, fresh)
	t.check(BagRules.items(fresh) == ["stick"], "the choice is kept through death")


## The real screen: carrying lights slots up, a right click puts one down
## without ending the drag, and the load line shows what weighs most.
static func _screen(t) -> void:
	var window: Vector2i = t.get_root().size
	t.get_root().size = Vector2i(1920, 1080)
	var p := InventoryPanel.new()
	p.persist_goals = false
	p.goals = ProgressGoals.new()
	t.get_root().add_child(p)
	p.setup(t.authority, null)
	var inv: Dictionary = t.authority.inventory(1)
	var kept: Array = [inv["hotbar"][0], inv["hotbar"][1]]
	inv["hotbar"][0] = _stick("seasoned", 6)
	inv["hotbar"][1] = null
	p.open()
	p.refresh()
	_lay_out(p)
	var a := p._slots["hotbar:0"] as ItemSlot
	var b := p._slots["hotbar:1"] as ItemSlot
	var from := a.get_global_rect().get_center()
	var to := b.get_global_rect().get_center()
	_button(t, MOUSE_BUTTON_LEFT, true, from, MOUSE_BUTTON_MASK_LEFT)
	_move(t, from + Vector2(30, 0))
	_move(t, to)
	t.check((p._slots["back:0"] as ItemSlot).drag_hint == DragHints.NO, "while dragging sticks, the back slot dims")
	_button(t, MOUSE_BUTTON_RIGHT, true, to, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)
	_button(t, MOUSE_BUTTON_RIGHT, false, to, MOUSE_BUTTON_MASK_LEFT)
	t.check(t.get_root().gui_is_dragging() and inv["hotbar"][1] != null and int(inv["hotbar"][1]["count"]) == 1
		and int(inv["hotbar"][0]["count"]) == 5, "a right click puts one down and the drag goes on")
	_button(t, MOUSE_BUTTON_RIGHT, true, to, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)
	_button(t, MOUSE_BUTTON_RIGHT, false, to, MOUSE_BUTTON_MASK_LEFT)
	t.check(int(inv["hotbar"][1]["count"]) == 2, "and again")
	_button(t, MOUSE_BUTTON_LEFT, false, to, 0)
	t.check(inv["hotbar"][0] == null and int(inv["hotbar"][1]["count"]) == 6, "letting go moves the rest")
	t.check((p._slots["back:0"] as ItemSlot).drag_hint == DragHints.NONE, "and the lights go out")

	inv["hotbar"][1] = _stick("seasoned", 20)
	p.refresh()
	p._load.mouse_entered.emit()
	t.check(b.heavy and b.heavy_tag == Units.mass(8.0), "pointing at the load lights the heaviest stack and weighs it")
	p._load.mouse_exited.emit()
	t.check(not b.heavy and b.heavy_tag == "", "until you look away")

	var back: Variant = inv["back"][0]
	inv["back"][0] = Quality.make_stack("withy_pack_basket")
	p.refresh()
	_lay_out(p)
	var wide := p.get_combined_minimum_size().x
	inv["bag_items"] = ["stick", "cordage", "birch_bark", "raspberries", "chert_nodule", "flint", "grass", "limestone_rubble"]
	p.refresh()
	_lay_out(p)
	t.check(p._bag_row.chips.size() == 8 and p.get_combined_minimum_size().x <= wide, "eight kept kinds wrap instead of widening the screen")
	inv.erase("bag_items")
	p.refresh()
	p._bag_row.first.button_pressed = true
	t.check(p._bag_row.visible and BagRules.first(inv), "the switch beside the basket sets basket first")
	p._bag_row.add._drop_data(Vector2.ZERO, {"slot_from": "hotbar:1"})
	t.check(BagRules.items(inv) == ["stick"] and p._bag_row.chips.size() == 1, "a dragged stack adds its kind")
	p._bag_row.chips[0].pressed.emit()
	t.check(BagRules.items(inv).is_empty() and p._bag_row.chips.size() == 0, "and its picture takes it off")
	inv["back"][0] = back
	inv.erase("bag_first")
	inv.erase("bag_items")
	p.close()
	p.free()
	inv["hotbar"][0] = kept[0]
	inv["hotbar"][1] = kept[1]
	t.get_root().size = window


static func _button(t, index: MouseButton, pressed: bool, at: Vector2, mask: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = at
	e.button_mask = mask
	t.get_root().push_input(e, true)


static func _move(t, at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.relative = Vector2(30, 0)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	t.get_root().push_input(e, true)


static func _lay_out(n: Node) -> void:
	if n is Container:
		n.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for c in n.get_children():
		_lay_out(c)
