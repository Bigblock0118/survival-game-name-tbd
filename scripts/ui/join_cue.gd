class_name JoinCue
extends Node
## The part in hand joins with one in the pack, and R does it (Block,
## 2026-12-28; docs/design/craft-cues.md). While no crosshair box is up it
## hands the line to the craft key strip (HUD.set_join_cue); with a box up,
## InteractionHints puts the same line among the box's craft keys.

const EVERY_S := 0.25

var hud: HUD
var authority: GameAuthority
var player: Player
var _t := 0.0


func setup(p_hud: HUD, p_authority: GameAuthority, p_player: Player) -> void:
	hud = p_hud
	authority = p_authority
	player = p_player


## The line to show, "" for none.
func words() -> String:
	if not ProgressHints.on() or not player.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED \
			or hud.target_shown() or player.hand_join.working() or authority.vitals(player.player_id).get("asleep", false):
		return ""
	return JoinPartner.cue(authority, player.player_id)


func _process(delta: float) -> void:
	_t -= delta
	if hud == null or _t > 0.0:
		return
	_t = EVERY_S
	hud.set_join_cue(words())
