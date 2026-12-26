class_name DizzyView
extends CanvasLayer
## Dizzy from fly agaric (Block, question 2027: "the view sways and blurs a
## little while it lasts", on top of the sickness). Only a view of the local
## player's own vitals (FoodPoisoning.sway, from a phase with `sway` in
## data/survival.json "poisoning"), so it works the same on a co-op client,
## whose vitals arrive from the host: the camera rolls and nods slowly
## (Player.set_sway) and the world under the HUD is softened by a blur and a
## faint drifting second image (dizzy_view.gdshader). Nothing is drawn, and
## nothing is read, while the player isn't dizzy.

const SHADER := preload("res://scripts/ui/dizzy_view.gdshader")
const ROLL_DEG := 3.0    # how far the view rolls at full strength
const NOD_DEG := 1.2     # how far it nods up and down
const DRIFT := 0.012     # how far the second image strays, a share of the screen
const EASE_S := 2.0      # seconds for the look to follow a change of strength

var authority: GameAuthority
var player: Player
var pid := 1
var amount := 0.0   # 0..1, as shown now (eased toward the vitals' value)
var _t := 0.0
var _rect: ColorRect
var _mat: ShaderMaterial


func _init() -> void:
	name = "DizzyView"
	layer = 1   # over the world, under the HUD (layer 10), so its text stays sharp
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


func setup(a: GameAuthority, p: Player, local_pid: int) -> void:
	authority = a
	player = p
	pid = local_pid


## The sway (pitch, roll) in radians at strength `k` and time `t` seconds:
## two slow waves that never quite repeat.
static func sway_at(k: float, t: float) -> Vector2:
	if k <= 0.0:
		return Vector2.ZERO
	var roll := sin(t * 0.7) * 0.7 + sin(t * 1.13 + 1.7) * 0.3
	var nod := sin(t * 0.53 + 0.4) * 0.6 + sin(t * 0.91 + 2.3) * 0.4
	return Vector2(deg_to_rad(NOD_DEG) * nod * k, deg_to_rad(ROLL_DEG) * roll * k)


func _process(delta: float) -> void:
	if player != null:
		pid = player.player_id   # a co-op client's id comes after the world is built
	if authority == null or not authority.players.has(pid):
		return
	var v := authority.vitals(pid)
	var want := 0.0 if bool(v.get("asleep", false)) else FoodPoisoning.sway(v)
	if want <= 0.0 and amount <= 0.0:
		return
	amount = move_toward(amount, want, delta / EASE_S)
	_t += delta
	if player != null:
		player.set_sway(sway_at(amount, _t))
	_rect.visible = amount > 0.001
	_mat.set_shader_parameter("amount", amount)
	_mat.set_shader_parameter("drift", Vector2(cos(_t * 0.6), sin(_t * 0.83)) * DRIFT)
