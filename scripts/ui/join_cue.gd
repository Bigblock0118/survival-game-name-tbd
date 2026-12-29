class_name JoinCue
extends Control
## A quiet line under the crosshair, only when nothing else is shown there: the
## part in hand joins with one in the pack, and R does it (Block, 2026-12-28;
## docs/design/craft-cues.md). With a crosshair box up, InteractionHints puts
## the same line in the box instead.

const EVERY_S := 0.25
const BELOW := 36.0    # px under the middle of the screen
const ALPHA := 0.9
const OUTLINE := 5     # px of dark edge, so the line reads against leaves and sky

var hud: HUD
var authority: GameAuthority
var player: Player
var _t := 0.0
var _words := ""
var _row: Control


func setup(p_hud: HUD, p_authority: GameAuthority, p_player: Player) -> void:
	hud = p_hud
	authority = p_authority
	player = p_player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = ALPHA


## The line to show, "" for none.
func words() -> String:
	if not ProgressHints.on() or not player.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED \
			or hud.target_shown() or player.hand_join.working() or authority.vitals(player.player_id).get("asleep", false):
		return ""
	return str(JoinPartner.find(authority, player.player_id).get("words", ""))


func _process(delta: float) -> void:
	_t -= delta
	if hud == null or _t > 0.0:
		return
	_t = EVERY_S
	var now := words()
	var key := now + str(PadPrompts.active()) + PadPrompts.style() + str(KeyBinds.stamp())
	if now != "" and key != _words:
		_words = key
		if _row != null:
			_row.queue_free()
		_row = hud._action_row("Hold R", now, true)
		for c in _row.find_children("*", "Label", true, false):
			(c as Label).add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			(c as Label).add_theme_constant_override("outline_size", OUTLINE)
		add_child(_row)
	visible = now != ""
	if visible:
		var vs := get_viewport_rect().size
		_row.size = _row.get_combined_minimum_size()
		_row.position = Vector2(roundf((vs.x - _row.size.x) * 0.5), roundf(vs.y * 0.5 + BELOW))
