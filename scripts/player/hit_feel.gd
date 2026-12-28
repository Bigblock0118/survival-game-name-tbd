class_name HitFeel
extends RefCounted
## What a blow feels like as it lands (Block, 2026-12-28: tool swings felt
## weightless; docs/design/action-animations.md). ActionFeedback holds a
## swing's sounds and chips until the tool arrives (the motion's "impact"),
## then on solid contact stops the tool for a moment and dips the view, which
## springs back. Numbers in data/motions.json "impact_feel", one row a motion.
## Visual and sound only: the authority has already answered.

## How long the view takes to dip and settle again.
const KICK_S := 0.3
## The spring's peak before it is scaled to 1 (exp(-18t) sin(30t)).
const _SPRING_PEAK := 0.4556

static var _whoosh_stream: AudioStreamWAV


## The row for a motion: {"stop_ms", "dip_deg", "roll_deg", "whoosh"}.
static func of(motion: String) -> Dictionary:
	var table: Dictionary = GameData.motions().get("impact_feel", {})
	return table.get(motion, table.get("default", {}))


## Whether a result's sounds and chips wait for the blow. A hand move on a
## piece changes it as the hand passes over, and a drill or grindstone has no
## blow, so those play at once, as does a held action that stopped (HeldStop:
## no motion plays for it).
static func waits(res: Dictionary) -> bool:
	return not res.get("stop", false) and not str(res.get("action", "")) in ["craft", "hand_craft", "drill", "drill_light", "grind"]


## Whether the tool met something hard enough to stop it: never on a miss.
static func solid(res: Dictionary) -> bool:
	if not res.get("ok", false) or res.get("missed", false):
		return false
	if res.has("hit"):
		return bool(res["hit"])
	var action := str(res.get("action", ""))
	if action == "forge":
		return res.has("move")
	return action in ["loosen", "break", "cut", "chop", "strike_stone", "strike", "split", "kindle", "buck", "dig_plant", "butcher"]


## The view's kick `t` seconds after the blow, as a share of its full size:
## quickly out, a small swing past rest, and still by KICK_S.
static func spring(t: float) -> float:
	if t <= 0.0 or t >= KICK_S:
		return 0.0
	return exp(-18.0 * t) * sin(30.0 * t) / _SPRING_PEAK


## A soft rush of air that swells and dies as the tool comes down.
static func whoosh() -> AudioStreamWAV:
	if _whoosh_stream != null:
		return _whoosh_stream
	var n := int(0.2 * ActionFeedback.RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var y := 0.0
	for i in n:
		var u := float(i) / n
		var swell := pow(sin(PI * u), 2.0)
		y += (0.04 + 0.12 * swell) * (rng.randf_range(-1.0, 1.0) - y)
		data.encode_s16(i * 2, int(clampf(y * swell * 3.0, -1.0, 1.0) * 30000.0))
	_whoosh_stream = AudioStreamWAV.new()
	_whoosh_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_whoosh_stream.mix_rate = ActionFeedback.RATE
	_whoosh_stream.stereo = false
	_whoosh_stream.data = data
	return _whoosh_stream
