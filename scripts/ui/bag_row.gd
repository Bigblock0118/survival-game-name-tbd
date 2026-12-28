class_name BagRow
extends HBoxContainer
## Beside the basket's title on the Tab screen (BagRules): the switch that fills
## the basket first, and the kinds always kept for it. Drag a stack onto "Add
## item" (or put one down on it with a controller) to add its kind; press a
## kind's picture to take it off.

const ICON := 22

var panel: InventoryPanel
var first: CheckButton
var add: AddButton
var chips: HBoxContainer
var _shown: Array = []


func _init(p: InventoryPanel = null) -> void:
	panel = p
	add_theme_constant_override("separation", 8)
	first = CheckButton.new()
	first.text = "Gathered things go here first"
	first.tooltip_text = "Materials and food fill this before empty hotbar slots. Tools and pots still go to the hotbar."
	first.focus_mode = Control.FOCUS_NONE
	first.add_theme_font_size_override("font_size", 13)
	first.toggled.connect(_on_first)
	add_child(first)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	add_child(chips)
	add = AddButton.new()
	add.row = self
	add.text = "+ Add item"
	add.tooltip_text = "Drag a stack here: once your stacks of that item are full, more goes in the basket, not an empty hotbar slot."
	add.focus_mode = Control.FOCUS_NONE
	add.add_theme_font_size_override("font_size", 13)
	add_child(add)


## Show what the player has chosen; nothing to show with no basket on.
func show_for(inv: Dictionary) -> void:
	visible = not Inventory.pack(inv).is_empty()
	first.set_pressed_no_signal(BagRules.first(inv))
	var items := BagRules.items(inv)
	if items == _shown:
		return
	_shown = items.duplicate()
	for c in chips.get_children():
		chips.remove_child(c)
		c.queue_free()
	for id: String in _shown:
		var chip := Button.new()
		var icon := BlockTextures.icon(id)
		if icon != null:
			chip.icon = icon
			chip.add_theme_constant_override("icon_max_width", ICON)
		else:
			chip.text = ItemDefs.item_name(id)
		chip.tooltip_text = "%s is kept for the basket. Press to stop." % ItemDefs.item_name(id)
		chip.focus_mode = Control.FOCUS_NONE
		chip.set_meta("item", id)
		chip.pressed.connect(_on_chip.bind(id))
		chips.add_child(chip)


## Add the kind of the stack at `from` to the filter.
func keep(from: String) -> void:
	var st: Variant = Inventory.get_slot(panel.authority.inventory_view(panel.pid), from)
	if st != null:
		panel.authority.request_bag_item(panel.pid, str(st["item"]), true)
		panel.refresh()


func _on_first(on: bool) -> void:
	panel.authority.request_bag_first(panel.pid, on)
	panel.refresh()


func _on_chip(item_id: String) -> void:
	panel.authority.request_bag_item(panel.pid, item_id, false)
	panel.refresh()


class AddButton extends Button:
	var row: BagRow

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and (data as Dictionary).has("slot_from")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		row.keep(str(data["slot_from"]))
