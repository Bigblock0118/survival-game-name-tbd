class_name HudThought
extends Label
## What the character thinks (I, standing stones, the sky): warm slanted words
## with a soft shadow and no box, centred above the hotbar, apart from the
## messages (Block, 2026-12-28). `HUD` places it.

const MAX_W := 520.0
const INK := Color(0.96, 0.88, 0.68)
const SHOW_S := 7.0
const FADE_IN_S := 0.25
const FADE_OUT_S := 0.7

var _left := 0.0
var _age := 0.0


func _init() -> void:
	name = "HudThought"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slanted := FontVariation.new()
	slanted.base_font = UiStyle.heading_font(false)
	slanted.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
	add_theme_font_override("font", slanted)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", INK)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	add_theme_constant_override("outline_size", 5)
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	add_theme_constant_override("shadow_offset_y", 2)
	visible = false


func show_thought(words: String) -> void:
	if not visible or words != text:
		_age = 0.0
		modulate.a = 0.0
	text = words
	_left = SHOW_S * GameSettings.message_mult()
	visible = words != ""
	if visible:
		HUD.fit_label(self, MAX_W)
		size = get_combined_minimum_size()


func step(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	_age += delta
	if _left <= 0.0:
		visible = false
		return
	modulate.a = clampf(_age / FADE_IN_S, 0.0, 1.0) * clampf(_left / FADE_OUT_S, 0.0, 1.0)
