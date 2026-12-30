class_name MaterialCues
extends RefCounted
## What a material sounds and looks like when something is done to it (Block,
## 2026-12-28: "make material laws audible and visible"): soft stone thuds and
## throws pale dust, hard stone rings and sparks, dry wood snaps as it is laid
## and smokes darker as a drill nears flame, green wood hisses white steam, a
## place worked well on a piece sounds clean and a loose one dull, and a fired
## pot rings or thuds by how it fired. All from an authority result, so the
## player who acted, a co-op client and the others watching hear the same.
## Looks and sounds only.

const DUST := Color(0.93, 0.91, 0.85)
const STEAM := Color(0.95, 0.96, 0.97)
const SMOKE_THIN := Color(0.62, 0.6, 0.58)
const SMOKE_DARK := Color(0.13, 0.12, 0.11)
const CHAFF := Color(0.93, 0.84, 0.58)
const SPARK := Color(1.0, 0.72, 0.3)

## Words in a block's or a stone's name that make it soft or hard to strike.
const SOFT: Array[String] = ["chalk", "limestone", "shale", "sandstone", "coal", "ochre"]
const HARD: Array[String] = ["granite", "chert", "flint", "basalt", "obsidian", "quartz", "slate"]
## Tools hard enough to strike a spark off hard stone.
const SPARKING: Array[String] = ["hammerstone", "maul", "pick", "axe", "hammer", "chisel"]


## "soft", "hard" or "" for a stone named `name`.
static func feel(name: String) -> String:
	var n := name.to_lower()
	for w in SOFT:
		if n.contains(w):
			return "soft"
	for w in HARD:
		if n.contains(w):
			return "hard"
	return ""


static func sparks_with(tool_id: String) -> bool:
	if tool_id.begins_with("wooden") or tool_id.begins_with("antler"):
		return false
	for w in SPARKING:
		if tool_id.contains(w):
			return true
	return false


## A tool or a cobble struck stone of `feel`. False when the stone has none,
## so the usual sound plays.
static func struck(fb: ActionFeedback, stone_feel: String, at: Vector3, normal: Vector3, spark: bool, volume := -4.0) -> bool:
	match stone_feel:
		"soft":
			fb.play("stone_thud", at, volume)
			fb.puff(at, DUST, 5, 0.25)
			return true
		"hard":
			fb.play("stone_ring", at, volume - 3.0)
			if spark:
				fb.sparks(at, normal, SPARK, 7)
			return true
	return false


## A place worked on a piece by hand moves (HandMoves).
static func worked(fb: ActionFeedback, res: Dictionary, at: Vector3) -> void:
	if res.get("untidy", false):
		fb.play("work_loose", at, -6.0)
	elif res.get("tidy", false):
		fb.play("work_clean", at, -10.0)


## A stroke of a fire drill: thin smoke first, darker and thicker as the ember
## comes; green wood lying on the lay hisses.
static func drilled(fb: ActionFeedback, res: Dictionary, at: Vector3) -> void:
	var p := clampf(float(res.get("progress", 0.0)), 0.0, 1.0)
	var top := at + Vector3(0, 0.12, 0)
	if res.get("lit", false) or p >= 1.0:
		fb.puff(top, SMOKE_DARK, 10, 0.6)
	elif p > 0.25:
		fb.puff(top, SMOKE_THIN.lerp(SMOKE_DARK, p), 1 + roundi(3.0 * p), 0.35)
	if res.get("damp", false):
		fb.play("wet_hiss", at, -12.0)
		fb.puff(top, STEAM, 3, 0.45)


## Results that come from a right click or E: wood laid on a fire, a pot
## taken out of a kiln or a firing pit.
static func after(fb: ActionFeedback, res: Dictionary, at: Vector3) -> void:
	if not res.get("ok", false):
		return
	match str(res.get("action", "")):
		"feed", "tinder":
			if not res.has("dry"):
				return
			if res["dry"]:
				fb.play("wood_snap", at, -6.0)
			else:
				fb.play("wet_hiss", at, -9.0)
				fb.puff(at + Vector3(0, 0.2, 0), STEAM, 6, 0.5)
		"take_kiln", "take_firing":
			var sound := pot_sound(res)
			if sound != "":
				fb.play(sound, at, -3.0)


## The ring of a pot lifted out of its firing (Pottery's fire_soft and
## fire_hard), its crack, or "" when nothing fired came out.
static func pot_sound(res: Dictionary) -> String:
	var got: Array = res.get("items", [])
	match str(res.get("fired", "")):
		"cracked":
			return "pot_crack"
		"fired":
			if got.is_empty():
				return ""
			if bool((got[0] as Dictionary).get("fire_soft", false)):
				return "pot_thud"
			return "pot_ring_hard" if bool((got[0] as Dictionary).get("fire_hard", false)) else "pot_ring"
	return ""
