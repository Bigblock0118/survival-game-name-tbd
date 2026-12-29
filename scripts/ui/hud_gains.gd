class_name HudGains
extends VBoxContainer
## Pickups and craft outputs as small lines with no box, over the messages:
## a picture and "+2 Chert stone" (Block, 2026-12-28). Worked out from what the
## player carries, so every way of getting a thing shows the same way. Moving
## things between your own slots changes no count and shows nothing.

const SHOW_S := 2.5
const FADE_IN_S := 0.12
const MAX_LINES := 4
const ICON := 18
const LOOK_EVERY := 0.15   # seconds between counts of what is carried

var _inv: Dictionary = {}
var _have := {}      # look id -> count
var _lines := []     # [row, seconds left, key, count, label, name, age]
var _counted := false   # false: the next count is only remembered (a new world, a load, a join)
var _wait := 0.0


func _init() -> void:
	name = "HudGains"
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Forget what was carried: a load or a join is not a pickup.
func reset() -> void:
	_counted = false
	_inv = {}


## The player's inventory, as `HUD.set_inventory` gets it.
func watch(inv: Dictionary) -> void:
	_inv = inv
	if not _counted:
		count_now()


func count_now() -> void:
	if _inv.is_empty():
		return
	var now := {}
	var one := {}   # key -> a stack of it
	for pair in Inventory.stacks(_inv):
		var st: Dictionary = pair[1]
		var key := ItemDefs.look_id(st)
		now[key] = int(now.get(key, 0)) + int(st.get("count", 1))
		one[key] = st
	if _counted:
		for key: String in now:
			var more := int(now[key]) - int(_have.get(key, 0))
			if more > 0:
				add(key, ItemDefs.stack_name(one[key]), more)
	_have = now
	_counted = true


## One line; more of the same while it shows adds to it.
func add(key: String, what: String, count: int) -> void:
	for l in _lines:
		if l[2] == key:
			l[1] = SHOW_S * GameSettings.message_mult()
			l[3] = int(l[3]) + count
			(l[4] as Label).text = "+%d %s" % [int(l[3]), l[5]]
			return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var pic := HudMeters._picture(row, BlockTextures.icon(key), ICON)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var label := HudMeters._label(row, 14, true)
	label.text = "+%d %s" % [count, what]
	row.modulate.a = 0.0
	_lines.append([row, SHOW_S * GameSettings.message_mult(), key, count, label, what, 0.0])
	while _lines.size() > MAX_LINES:
		_drop(0)


func step(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		count_now()
	var i := 0
	while i < _lines.size():
		var l: Array = _lines[i]
		l[1] = float(l[1]) - delta
		l[6] = float(l[6]) + delta
		if float(l[1]) <= 0.0:
			_drop(i)
			continue
		(l[0] as Control).modulate.a = clampf(float(l[6]) / FADE_IN_S, 0.0, 1.0) * clampf(float(l[1]) / 0.6, 0.0, 1.0)
		i += 1


func _drop(i: int) -> void:
	var row := _lines[i][0] as Control
	remove_child(row)
	row.queue_free()
	_lines.remove_at(i)


## The lines showing, for tests.
func words() -> PackedStringArray:
	var out := PackedStringArray()
	for l in _lines:
		out.append((l[4] as Label).text)
	return out
