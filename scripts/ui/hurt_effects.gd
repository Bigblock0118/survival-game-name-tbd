class_name HurtEffects
extends Control
## Getting hurt (asked for by Kyle, 2026-12-20; first draft): what you see and
## hear when your health drops. Only a view: it watches the local player's
## health (`step`, every frame from main) and never changes it, so it works the
## same for a co-op client, whose health arrives from the host.
## - A hit (health lost faster than `leak_per_s`, adding up to `min_drop`):
##   the screen rim flashes red, scaled by the health lost; `hurt` is emitted
##   so the player's view flinches and a thud plays.
## - Low health (below `low_health`): a dark red rim that beats with a
##   heartbeat, faster and stronger the lower it gets; `heartbeat` is emitted
##   on each beat.
## Numbers: data/survival.json "hurt_look".

signal hurt(lost: float)
signal heartbeat(strength: float)

const SHADER := preload("res://scripts/ui/hurt_effects.gdshader")

var flash := 0.0      # 0..1, the hit flash now
var low := 0.0        # 0..1, the low-health rim now (pulse included)
var _last_h := -1.0   # health seen last frame (-1: not seen yet)
var _pending := 0.0   # health lost lately, not yet shown as a hit
var _beat_t := 0.0    # seconds since the last heartbeat
var _mat: ShaderMaterial


func _init() -> void:
	name = "HurtEffects"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	r.material = _mat
	add_child(r)
	visible = false


static func cfg() -> Dictionary:
	return GameData.survival_cfg("hurt_look")


## How strong the flash is for a hit of `lost` health (0..1).
static func flash_for(lost: float) -> float:
	var c := cfg()
	return clampf(float(c["flash_min"]) + float(c["flash_per_health"]) * lost, 0.0, 1.0)


## How far the view flinches for a hit of `lost` health, in degrees.
static func kick_deg(lost: float) -> float:
	var c := cfg()
	return minf(float(c["kick_max_deg"]), float(c["kick_deg_per_health"]) * lost)


## How bad low health is: 0 at or above `low_health`, 1 at 0 health.
static func low_share(health: float) -> float:
	var lh := float(cfg()["low_health"])
	if health >= lh or lh <= 0.0:
		return 0.0
	return clampf(1.0 - health / lh, 0.0, 1.0)


## Seconds between heartbeats at this health.
static func beat_s(health: float) -> float:
	var c := cfg()
	return lerpf(float(c["beat_slow_s"]), float(c["beat_fast_s"]), low_share(health))


## Every frame, with the local player's health. `asleep`: harm while sleeping
## (time runs fast) shows no hits. Health that goes up (healing, respawning,
## loading) only moves the mark.
func step(health: float, asleep: bool, delta: float) -> void:
	var c := cfg()
	if _last_h < 0.0 or health >= _last_h or asleep:
		if asleep:
			_pending = 0.0
		_last_h = health
	else:
		_pending += _last_h - health
		_last_h = health
	_pending = maxf(0.0, _pending - float(c["leak_per_s"]) * delta)
	if _pending >= float(c["min_drop"]):
		flash = maxf(flash, flash_for(_pending))
		hurt.emit(_pending)
		_pending = 0.0
	flash = maxf(0.0, flash - delta / maxf(0.01, float(c["fade_s"])))
	# Low health: a beat now and then, the rim swelling with it.
	var share := low_share(health) if health > 0.0 else 0.0
	low = 0.0
	if share > 0.0:
		_beat_t += delta
		var period := beat_s(health)
		if _beat_t >= period:
			_beat_t = 0.0
			heartbeat.emit(share)
		var pulse := exp(-_beat_t * 6.0)   # sharp at the beat, easing off
		low = float(c["low_max"]) * share * (0.55 + 0.45 * pulse)
	else:
		_beat_t = 0.0
	visible = flash > 0.001 or low > 0.001
	if visible:
		_mat.set_shader_parameter("flash", flash)
		_mat.set_shader_parameter("low", low)


## Forget the health seen (a new world, a respawn), so the jump shows nothing.
func reset() -> void:
	_last_h = -1.0
	_pending = 0.0
	flash = 0.0
	low = 0.0
	visible = false
