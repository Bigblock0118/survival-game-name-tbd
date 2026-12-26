class_name BodyBuild
extends RefCounted
## What height and build do in play (Block chose small effects, question
## 3203, and the numbers as listed, 2026-12-23): each height step from
## average reaches and sees from 4% higher or lower and gets hungry 2%
## faster or slower; a stocky build carries 8% more before a load slows it
## and gets hungry 5% faster, a slim one the reverse. Numbers in
## data/classes.json "body". Read from the player's chosen look
## (PlayerLook), so a player with no look chosen yet is average.

const AVERAGE_STEP := 2   # PlayerLook.HEIGHTS index of "Average"


static func _cfg() -> Dictionary:
	return Classes.cfg().get("body", {})


static func _look(a: GameAuthority, pid: int) -> Dictionary:
	if a == null or not a.players.has(pid):
		return {}
	return (a.players[pid] as Dictionary).get("look", {})


## Height steps from average: -2 (short) to 2 (tall).
static func steps(a: GameAuthority, pid: int) -> int:
	return clampi(int(_look(a, pid).get("height", AVERAGE_STEP)), 0, PlayerLook.HEIGHTS.size() - 1) - AVERAGE_STEP


static func build(a: GameAuthority, pid: int) -> String:
	var b := str(_look(a, pid).get("build", "average"))
	return b if b in PlayerLook.BUILDS else "average"


## Reach and eye height, times the usual.
static func reach_mult(a: GameAuthority, pid: int) -> float:
	return 1.0 + float(_cfg().get("reach_per_step", 0.0)) * steps(a, pid)


static func hunger_mult(a: GameAuthority, pid: int) -> float:
	var b: Dictionary = (_cfg().get("builds", {}) as Dictionary).get(build(a, pid), {})
	return (1.0 + float(_cfg().get("hunger_per_step", 0.0)) * steps(a, pid)) * float(b.get("hunger", 1.0))


## The load carried before slowing, times the usual.
static func carry_mult(a: GameAuthority, pid: int) -> float:
	var b: Dictionary = (_cfg().get("builds", {}) as Dictionary).get(build(a, pid), {})
	return float(b.get("carry", 1.0))


static func reach_m(a: GameAuthority, pid: int) -> float:
	return ToolDefs.reach_m() * reach_mult(a, pid)


## Lines for the creator: what the picked height and build do in play.
static func lines(height_i: int, build_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var st := clampi(height_i, 0, PlayerLook.HEIGHTS.size() - 1) - AVERAGE_STEP
	if st != 0:
		var r := roundi(absf(float(_cfg().get("reach_per_step", 0.0)) * st) * 100.0)
		var h := roundi(absf(float(_cfg().get("hunger_per_step", 0.0)) * st) * 100.0)
		out.append("%s reach and see from %d%% %s, get hungry %d%% %s" % ["Taller:" if st > 0 else "Shorter:", r, "higher" if st > 0 else "lower",
			h, "faster" if st > 0 else "slower"])
	var b: Dictionary = (_cfg().get("builds", {}) as Dictionary).get(build_id, {})
	if not b.is_empty():
		var c := roundi(absf(float(b.get("carry", 1.0)) - 1.0) * 100.0)
		var hb := roundi(absf(float(b.get("hunger", 1.0)) - 1.0) * 100.0)
		var more := float(b.get("carry", 1.0)) > 1.0
		out.append("%s carry %d%% %s before slowing, get hungry %d%% %s" % [PlayerLook.BUILD_NAMES.get(build_id, build_id) + ":", c,
			"more" if more else "less", hb, "faster" if float(b.get("hunger", 1.0)) > 1.0 else "slower"])
	return out
