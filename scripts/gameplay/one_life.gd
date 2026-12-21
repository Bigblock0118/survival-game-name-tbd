class_name OneLife
extends RefCounted
## One life: a hardcore way to play a world (asked for by Block, 2026-12-21,
## question 1062). A new world can be made "one life only": the first death
## in it ends the world. The authority keeps the state in `one_life`, saved
## with the rest of the authority state (a save from before it has none, which
## reads as an ordinary world, so the save version stays):
##   {"on": bool, "ended": {} or {"pid", "name", "cause", "hours", "lived_h"}}
## Once it has ended the world can't be loaded again (`SaveSlots` marks its
## world.cfg), no more saves are made, and Load last save is refused while it
## is still going (`reload_refusal`), so a death can't be taken back.
## In co-op, any player's death ends the world for everyone.
## The death screen's words for an ended world are here too (`DeathScreen`
## shows them).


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


## A player has just died (PlayerSurvival.die): in a one-life world that ends
## it. Only the first death counts. True if this death ended the world.
static func on_death(a: GameAuthority, pid: int, cause: String) -> bool:
	if not is_on(a) or is_over(a):
		return false
	var p: Dictionary = a.players.get(pid, {})
	a.one_life["ended"] = {"pid": pid, "name": str(p.get("name", "")), "cause": cause,
		"hours": a.clock.hours if a.clock != null else -1.0, "lived_h": float(p.get("last_life_h", -1.0))}
	return true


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


## The death screen's words for a world that has just ended: `info` is the
## record in `ended` plus "mine" (true when it is the local player who died).
static func end_texts(info: Dictionary, cause_text: String) -> Dictionary:
	var lines: Array[String] = []
	var lived := float(info.get("lived_h", -1.0))
	if bool(info.get("mine", true)):
		if lived >= 0.0:
			lines.append(DeathScreen.lived_text(lived))
		lines.append("This world was one life only, and it has ended. It can't be played again.")
		return {"title": "You died", "cause": "Of %s." % cause_text, "body": "\n".join(lines)}
	var who := str(info.get("name", ""))
	if who == "":
		who = "A player"
	lines.append("This world was one life only, and it has ended. It can't be played again.")
	return {"title": "The world has ended", "cause": "%s died of %s." % [who, cause_text], "body": "\n".join(lines)}
