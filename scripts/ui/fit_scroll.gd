class_name FitScroll
extends ScrollContainer
## A panel's body that never runs off the screen: as big as what is in it
## while that fits the room it is given, and scrolled past that. The
## inventory uses it (its bottom was cut off when an item with long details
## was hovered, and in windows under about 1000 pixels high).

## Never shrunk below this, however small the window.
const LEAST := Vector2(320, 200)

var body := VBoxContainer.new()
var least := LEAST      # smaller for a list inside a panel (the inventory's pack)


func _init() -> void:
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(body)


## Take the body's own size, up to `room`. A scroll bar gets its own space
## beside the body, so showing one doesn't bring up the other.
func fit(room: Vector2) -> void:
	room = room.max(least)
	var want := body.get_combined_minimum_size()
	var out := want
	if want.y > room.y:
		out.x += get_v_scroll_bar().get_combined_minimum_size().x
	if want.x > room.x:
		out.y += get_h_scroll_bar().get_combined_minimum_size().y
	custom_minimum_size = out.min(room)


## Scroll so `c` shows, and return how far that moved what is in the body
## (the controller cursor follows a slot that was out of view).
func reveal(c: Control) -> Vector2:
	if not body.is_ancestor_of(c):
		return Vector2.ZERO
	var before := Vector2(scroll_horizontal, scroll_vertical)
	ensure_control_visible(c)
	return before - Vector2(scroll_horizontal, scroll_vertical)
