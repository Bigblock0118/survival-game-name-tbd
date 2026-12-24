class_name TideWatch
extends RefCounted
## A warning when the tide turns (asked for by Kyle, 2026-12-24, question
## 4703): a player near the sea is told when the ebb ends and the sea starts
## coming back in, and warned the more if they stand on ground the high tide
## covers, such as a bared flat or a sandbank out to an islet.
##
## Runs each curing pass (GameAuthority._cure_pass, on the host); what each
## player last saw the tide doing is kept in the authority's meta, never
## saved (a load or a join starts watching afresh). Off in a fixed climate.

const META := "tide_watch"
## How near the sea's shore (metres inland; any distance out at sea) a
## player is told.
const NEAR_M := 120.0
## How far ahead (game hours) the tide's way is read.
const AHEAD_H := 0.1


## "rising", "falling" or "" (turning) at game time `hours`.
static func way(hours: float) -> String:
	var now := Sea.tide_m(hours)
	var soon := Sea.tide_m(hours + AHEAD_H)
	if soon > now + 0.0005:
		return "rising"
	if soon < now - 0.0005:
		return "falling"
	return ""


## The words for a player at `pos` when the tide turns to come in, or "".
static func turn_text(world: VoxelWorld, pos: Vector3) -> String:
	var d := Sea.shore_dist(world, pos.x, pos.z)
	if d == INF or d > NEAR_M:
		return ""
	if d < 0.0:   # out past the high-water line: a bared flat or bank, or wading
		return "The tide has turned and is coming in. You are standing on ground the sea covers at high water: get back to the shore."
	return "The tide has turned: the sea is coming back in."


static func step(a: GameAuthority) -> void:
	if a.clock == null or a.world == null or Climate.is_fixed():
		return
	var seen: Dictionary = a.get_meta(META) if a.has_meta(META) else {}
	var w := way(a.clock.hours)
	for pid in a.players:
		var was := str(seen.get(pid, ""))
		if w != "":
			seen[pid] = w
		if was == "falling" and w == "rising":
			var text := turn_text(a.world, a.players[pid]["pos"])
			if text != "":
				a.feedback.emit(pid, text)
	a.set_meta(META, seen)
