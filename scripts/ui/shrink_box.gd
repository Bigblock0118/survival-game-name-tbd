class_name ShrinkBox
extends Container
## A column of words that never makes its panel taller: it takes the height it
## is given, and draws what is longer than that smaller. The inventory's item
## details are in one, so hovering an item never moves the slots and nothing
## has to be scrolled.

var body := VBoxContainer.new()


func _init() -> void:
	add_child(body)
	body.minimum_size_changed.connect(queue_sort)


func _get_minimum_size() -> Vector2:
	return Vector2(body.get_combined_minimum_size().x, 0.0)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var tall := body.get_combined_minimum_size().y
	fit_child_in_rect(body, Rect2(0.0, 0.0, size.x, tall))
	var k := minf(1.0, size.y / maxf(1.0, tall))
	body.scale = Vector2(k, k)   # after fit_child_in_rect, which sets 1
