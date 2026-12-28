class_name HotPiece
extends MeshInstance3D
## A piece of metal being forged as it is drawn (SmithModels): it glows by its
## heat now, a little cooler every moment, not only when it is struck, and
## throws its own light on what is round it (Block, 2026-12-28). Look only:
## the heat is read from the piece (Smithing), never changed here.

const EVERY_S := 0.1
const LIT_C := 680.0      # it lights what is round it from this heat
const LIT_FULL_C := 1250.0
const LIGHT_M := 1.7

var piece := {}           # the workpiece, or {} when `heat_to` is called from outside
var clock: GameClock
var _t := 0.0
var _shown := -1.0
var _light: OmniLight3D


func _ready() -> void:
	set_process(not piece.is_empty())


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = EVERY_S
		heat_to(IronHeat.at_hours(piece, clock.hours if clock != null and not piece.has("in_fire") else NAN))


## Show it at `t` degrees C.
func heat_to(t: float) -> void:
	if absf(t - _shown) < 0.5:
		return
	_shown = t
	set_instance_shader_parameter("heat_c", t)
	var k := clampf((t - LIT_C) / (LIT_FULL_C - LIT_C), 0.0, 1.0)
	if k <= 0.0:
		if _light != null:
			_light.visible = false
		return
	if _light == null:
		_light = OmniLight3D.new()
		_light.omni_range = LIGHT_M
		_light.omni_attenuation = 1.4
		_light.light_specular = 0.0
		_light.shadow_enabled = false   # small and close: a shadow map for each piece isn't worth it
		_light.position = Vector3(0.0, 0.24, 0.0)
		add_child(_light)
	_light.visible = true
	_light.light_color = HeatLook.colour(t)
	_light.light_energy = 0.15 + 0.5 * k
