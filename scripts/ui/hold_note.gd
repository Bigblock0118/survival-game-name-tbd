class_name HoldNote
extends Label
## A small line above the crosshair while something is latched on by "Toggle
## hold actions" (HoldToggle), so it is clear why the hands keep going and how
## to stop them.

var player: Player


func _init() -> void:
	name = "HoldNote"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = -72.0
	offset_bottom = -52.0
	add_theme_font_size_override("font_size", 14)
	add_theme_color_override("font_color", UiStyle.ACCENT)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_theme_constant_override("outline_size", 4)
	visible = false


func _process(_delta: float) -> void:
	var line := "" if player == null else player.holds.note()
	visible = line != ""
	if visible:
		text = PadPrompts.words(line)
