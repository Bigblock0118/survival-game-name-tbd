class_name OneLife
extends RefCounted
## One life: a hardcore way to play a world (asked for by Block, 2026-12-21,
## question 1062). A new world can be made "one life only": the first death
## in it ends the world. The authority keeps the state in `one_life`, saved
## with the rest of the authority state (a save from before it has none, which
## reads as an ordinary world, so the save version stays):
##   {"on": bool, "ended": {} or {"pid", "name", "cause", "hours", "lived_h"}}
## Load last save is refused while it is going (`reload_refusal`), so a
## death can't be taken back.
##
## In co-op only the player who dies is out for good, and the others play on
## (Block, question 1390). An out player keeps their place in `players` (so
## the HUD and the views still read it) with an "out" record,
## {"cause", "hours", "lived_h", "at": [x, y, z]}; nothing steps or hurts
## them, animals and raiders don't see them, the host refuses their calls and
## a client who is out can't join that world again (`join_refusal`). They can
## watch the others and leave when they like (`Spectator`; question 1700).
## The world ends when every player who has played in it, here or away, is
## out (question 1800): solo, that is the first death, as before.
## Once it has ended the host makes one last save with the end in it, marks
## the world's world.cfg (`SaveSlots.mark_ended`) and makes no more saves;
## the start screen can open it to look around but not to play (question
## 1391, `Spectator` flying freely).
## The death screen's words for an ended world and for a player who is out
## are here too (`DeathScreen` shows them).


static func is_on(a: GameAuthority) -> bool:
	return bool(a.one_life.get("on", false))


## Turn one life on or off for a world that is just being made.
static func set_on(a: GameAuthority, on: bool) -> void:
	a.one_life = {"on": on, "ended": {}}


## What ended the world: {} while it goes on.
static func ended(a: GameAuthority) -> Dictionary:
	return a.one_life.get("ended", {})


static func is_over(a: GameAuthority) -> bool:
	return is_on(a) and not ended(a).is_empty()


## A player has just died (PlayerSurvival.die, after the drop and the move
## back): in a one-life world they are out for good. When nobody is left in
## play the world ends with this death. True if it did.
static func on_death(a: GameAuthority, pid: int, cause: String, at := Vector3.ZERO) -> bool:
	if not is_on(a) or is_over(a) or not a.players.has(pid):
		return false
	var p: Dictionary = a.players[pid]
	var rec := {"cause": cause, "hours": a.clock.hours if a.clock != null else -1.0,
		"lived_h": float(p.get("last_life_h", -1.0)), "at": [at.x, at.y, at.z]}
	p["out"] = rec
	if not everyone_out(a):
		return false
	a.one_life["ended"] = rec.merged({"pid": pid, "name": str(p.get("name", ""))})
	return true


## Host, the world over: make its last save (`save`, which says whether it
## worked) and then close its folder (question 1391). Closed only once the
## save worked, so the folder never says ended over a save from before the
## end. True when there is nothing left to do.
static func close_world(a: GameAuthority, world_id: String, save: Callable) -> bool:
	if world_id == "" or bool(SaveSlots.info(world_id)["ended"]):
		return true
	if not bool(save.call()):
		return false
	SaveSlots.mark_ended(world_id, ended(a))
	return true


## Is player `pid` out of this one-life world (dead)? Cheap: only a one-life
## world's dead players carry "out". Systems that look for players near a
## spot, step their meters or let animals see them skip an out player.
static func is_out(a: GameAuthority, pid: int) -> bool:
	var p = a.players.get(pid)
	return p != null and (p as Dictionary).has("out")


## Every player who has played in this world, here or away, is out.
static func everyone_out(a: GameAuthority) -> bool:
	for pid in a.players:
		if not (a.players[pid] as Dictionary).has("out"):
			return false
	for pid in a.away:
		if not (a.away[pid] as Dictionary).has("out"):
			return false
	return true


## Players here and still in play, by id: whom an out player can watch.
static func living(a: GameAuthority) -> Array[int]:
	var out: Array[int] = []
	for pid in a.players:
		if not (a.players[pid] as Dictionary).has("out"):
			out.append(int(pid))
	out.sort()
	return out


## Where `pid` died, as their out record keeps it (Vector3.INF if unknown).
static func died_at(rec: Dictionary) -> Vector3:
	var at = rec.get("at")
	if typeof(at) == TYPE_ARRAY and (at as Array).size() == 3:
		return Vector3(float(at[0]), float(at[1]), float(at[2]))
	return Vector3.INF


## Host: why a co-op player of this name can't join, or "" when they can.
## An out player can't come back into a one-life world (question 1700), under
## another name either: `key` is the joiner's player key (JoinGuard), and the
## host kept the out player's with their character (Block, 2026-12-28).
static func join_refusal(a: GameAuthority, player_name: String, key := "") -> String:
	if not is_on(a):
		return ""
	if is_over(a):
		return "This one-life world has ended."
	var h := JoinGuard.hash_key(key) if key != "" else ""
	for d in [a.players, a.away]:
		for pid in d:
			if not (d[pid] as Dictionary).has("out"):
				continue
			if str(d[pid].get("name", "")) == player_name or (h != "" and str(d[pid].get(JoinGuard.KEY_HASH, "")) == h):
				return "You died in this one-life world, so you can't come back into it."
	return ""


## Host: a call from an out player is refused with this ("" when it may run).
static func request_refusal(a: GameAuthority, pid: int) -> String:
	if is_out(a, pid):
		return "out"
	return ""


## An old ended world's save (from before the end was saved with it) knows
## nothing of the end: take it from the world's world.cfg (SaveSlots.info).
static func end_from_info(a: GameAuthority, w: Dictionary) -> void:
	if is_over(a) or not bool(w.get("ended", false)):
		return
	a.one_life = {"on": true, "ended": {"pid": -1, "name": str(w.get("ended_who", "")),
		"cause": str(w.get("ended_cause", "")), "hours": float(w.get("ended_hours", -1.0)), "lived_h": -1.0}}


## Why Load last save is refused, or "" when it may go ahead.
static func reload_refusal(a: GameAuthority) -> String:
	if is_on(a):
		return "This world is one life only: you can't go back to an earlier save."
	return ""


static func to_save(a: GameAuthority) -> Dictionary:
	return a.one_life.duplicate(true)


static func from_save(a: GameAuthority, d) -> void:
	a.one_life = (d as Dictionary).duplicate(true) if typeof(d) == TYPE_DICTIONARY else {}


## The world's state as a co-op client mirrors it (NetSync "one_life").
static func mirror(a: GameAuthority, d) -> void:
	from_save(a, d)


## The death screen's words for a player who is out while the others play on
## (question 1700): `host` when it is the host, whose leaving closes the
## world for the others.
static func out_texts(info: Dictionary, cause_text: String, host: bool) -> Dictionary:
	var lines: Array[String] = []
	var lived := float(info.get("lived_h", -1.0))
	if lived >= 0.0:
		lines.append(DeathScreen.lived_text(lived))
	lines.append("This world is one life only: you're out of it for good. The others play on, and you can watch them.")
	if host:
		lines.append("You're the host: if you leave, the world closes for them too, until you host it again.")
	return {"title": "You died", "cause": "Of %s." % cause_text, "body": "\n".join(lines), "tip": ""}


## The death screen's words for a world that has just ended: `info` is the
## record in `ended` plus "mine" (true when it is the local player who died).
static func end_texts(info: Dictionary, cause_text: String) -> Dictionary:
	var lines: Array[String] = []
	var lived := float(info.get("lived_h", -1.0))
	if bool(info.get("mine", true)):
		if lived >= 0.0:
			lines.append(DeathScreen.lived_text(lived))
		lines.append("This world was one life only, and it has ended. It can't be played again, but you can look around it.")
		return {"title": "You died", "cause": "Of %s." % cause_text, "body": "\n".join(lines)}
	var who := str(info.get("name", ""))
	if who == "":
		who = "A player"
	lines.append("This world was one life only, and it has ended. It can't be played again, but you can look around it.")
	return {"title": "The world has ended", "cause": "%s died of %s." % [who, cause_text], "body": "\n".join(lines)}
