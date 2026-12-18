class_name Emotes
extends RefCounted
## Co-op emotes (asked for by Block, 2026-12-18; first draft): gestures other
## players see on your body (wave, come here, yes, look there, cheer, stop,
## no, shrug). The list and its motions live in data/motions.json ("emotes",
## "emote_*" motions). Hold B for the wheel (EmoteWheel); the pick goes through
## GameAuthority.request_emote so the host checks it and NetSession.ACTIONS
## carries it to the others like any other visible action, and RemotePlayers
## plays its motion with "<name> waves" under the player's name tag.
##
## Nothing is saved and no world state changes: the only thing kept is when
## each player last emoted (real time, in the authority's meta), to stop a
## held key from flooding the network.

const META := "emote_ms"


## Every emote in wheel order: [{"id", "name", "says", "motion"}].
static func all() -> Array:
	return GameData.motions().get("emotes", [])


static func ids() -> Array:
	var out := []
	for e in all():
		out.append(str((e as Dictionary)["id"]))
	return out


## The emote with this id, or {}.
static func find(id: String) -> Dictionary:
	for e in all():
		if str((e as Dictionary).get("id", "")) == id:
			return e
	return {}


static func motion_of(id: String) -> String:
	return str(find(id).get("motion", ""))


## What others read after the player's name while it plays ("waves").
static func says(id: String) -> String:
	return str(find(id).get("says", ""))


## How long the emote plays, in seconds (its motion's max_s).
static func seconds(id: String) -> float:
	var m := motion_of(id)
	return ActionMotions.duration(m, 99.0) if m != "" else 0.0


## The least time between two emotes from one player (seconds).
static func gap_s() -> float:
	return float(GameData.motions().get("emote_gap_s", 0.5))


## The authority's side of request_emote: a known emote, an awake player,
## not faster than gap_s apart. {"ok", "action": "emote", "emote"} or a refusal.
static func request(a: GameAuthority, pid: int, id: String) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	if find(id).is_empty():
		return {"ok": false, "reason": "Unknown emote."}
	if bool(a.vitals(pid).get("asleep", false)):
		return {"ok": false, "reason": "asleep"}
	var last: Dictionary = a.get_meta(META, {})
	var now: int = a.now_ms.call()
	if last.has(pid) and now - int(last[pid]) < int(gap_s() * 1000.0):
		return {"ok": false, "reason": "rate"}
	last[pid] = now
	a.set_meta(META, last)
	return {"ok": true, "action": "emote", "emote": id}


## data/motions.json checks for the emote list (GameData).
static func validate(mo: Dictionary, errors: Array[String]) -> void:
	var list = mo.get("emotes", [])
	if not (list is Array) or (list as Array).is_empty():
		errors.append("motions.json: no emotes")
		return
	var seen := {}
	var motions: Dictionary = mo.get("motions", {})
	for e in list:
		if not (e is Dictionary):
			errors.append("motions.json: an emote is not an object")
			continue
		var id := str((e as Dictionary).get("id", ""))
		if id == "" or seen.has(id):
			errors.append("motions.json: emote id '%s' is empty or repeated" % id)
		seen[id] = true
		for k in ["name", "says", "motion"]:
			if str((e as Dictionary).get(k, "")) == "":
				errors.append("motions.json: emote '%s' has no %s" % [id, k])
		if not motions.has(str((e as Dictionary).get("motion", ""))):
			errors.append("motions.json: emote '%s' names unknown motion '%s'" % [id, str((e as Dictionary).get("motion", ""))])
	if (list as Array).size() > 9:
		errors.append("motions.json: at most 9 emotes fit the wheel and its number keys")
