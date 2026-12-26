class_name Jimbo
extends RefCounted
## The Jimbo debuff (asked for by Block, 2026-12-23, as a joke for playtests):
## with the switch on the F6 debug menu's Player page turned on, every player
## whose name has "jimbo" in it (any capitals) is held back hard. They walk and
## sprint slower, every swing of work takes longer, their strikes, throws and
## shots hurt animals less, they get hungry faster and they feel colder.
##
## Off by default; saved with the world (Block, question 2901), so a world
## saved with it on loads with it on, and a save from before loads with it
## off. In co-op only
## the host can switch it (ReplicaAuthority refuses it on a client), and clients
## get the host's switch through NetSync's shared state ("debug") and the
## welcome snapshot, so a client's own walking and swing pacing follow it while
## the host applies the rest. It never touches inventories or health, and it
## can't kill anyone by itself: hunger and cold only move faster.
## Numbers are in data/survival.json "jimbo" (validated by `validate`).

const META := "jimbo_debuff"
const KEYS := ["name_has", "walk_mult", "work_time_mult", "strike_mult", "hunger_mult", "colder_c"]


static func cfg() -> Dictionary:
	return Survival.cfg("jimbo")


## True when the host has switched the debuff on (on a client: the host's switch).
static func is_on(a: Object) -> bool:
	return a != null and bool(a.get_meta(META, false))


static func set_on(a: Object, on: bool) -> void:
	a.set_meta(META, on)


## What the save keeps: the switch ("jimbo" in the authority's save).
static func to_save(a: Object) -> bool:
	return is_on(a)


## Loads the switch from a save; a save from before it was saved (no "jimbo"
## key, null here) loads with it off.
static func from_save(a: Object, v) -> void:
	set_on(a, v is bool and bool(v))


## True when a player name has "jimbo" in it, any capitals.
static func is_jimbo_name(player_name: String) -> bool:
	var has := str(cfg().get("name_has", "jimbo")).to_lower()
	return has != "" and player_name.to_lower().contains(has)


## True when the debuff is on and player `pid` has a Jimbo name.
static func applies(a: GameAuthority, pid: int) -> bool:
	if not is_on(a) or not a.players.has(pid):
		return false
	return is_jimbo_name(str(a.players[pid].get("name", "")))


static func _mult(a: GameAuthority, pid: int, key: String) -> float:
	return float(cfg()[key]) if applies(a, pid) else 1.0


## Walking, sprinting, swimming and climbing speed (GameAuthority.speed_factor).
static func walk_mult(a: GameAuthority, pid: int) -> float:
	return _mult(a, pid, "walk_mult")


## How much longer each swing of work takes (GameAuthority.swing_seconds and
## the host's swing-rate check, so the client paces itself and the host agrees).
static func work_mult(a: GameAuthority, pid: int) -> float:
	return _mult(a, pid, "work_time_mult")


## Damage of a strike, throw or shot that hits an animal (Hunting._hit).
static func strike_mult(a: GameAuthority, pid: int) -> float:
	return _mult(a, pid, "strike_mult")


## How much faster food energy burns (PlayerSurvival.step_all, Survival.step's "burn_mult").
static func hunger_mult(a: GameAuthority, pid: int) -> float:
	return _mult(a, pid, "hunger_mult")


## Degrees colder the player feels (added to their warmth in PlayerSurvival.step_all).
static func colder_c(a: GameAuthority, pid: int) -> float:
	return float(cfg()["colder_c"]) if applies(a, pid) else 0.0


## Names of the players in the game now that have "jimbo" in them, sorted.
static func jimbo_names(a: GameAuthority) -> PackedStringArray:
	var out := PackedStringArray()
	for pid in a.players:
		var n := str(a.players[pid].get("name", ""))
		if is_jimbo_name(n):
			out.append(n)
	out.sort()
	return out


## What the debuff does, in plain words with percentages (the debug menu).
static func effects_text() -> String:
	var c := cfg()
	return "walks and sprints %d%% slower, takes %d%% longer over every swing of work, " % [
		_pct(1.0 - float(c["walk_mult"])), _pct(float(c["work_time_mult"]) - 1.0)] \
		+ "hurts animals %d%% less with strikes, throws and shots, gets hungry %d%% faster and feels %s colder" % [
		_pct(1.0 - float(c["strike_mult"])), _pct(float(c["hunger_mult"]) - 1.0), Units.temp_diff(float(c["colder_c"]), 0)]


static func _pct(f: float) -> int:
	return roundi(f * 100.0)


## Who it holds back now, for the debug menu.
static func affected_text(a: GameAuthority) -> String:
	var names := jimbo_names(a)
	if names.is_empty():
		return "Nobody in this game has \"jimbo\" in their name."
	return "Players with \"jimbo\" in their name: %s." % ", ".join(names)


## The host's switch (GameAuthority.debug_set_jimbo): tells whoever switched
## it, and each Jimbo in the game, what changed.
static func switch(a: GameAuthority, pid: int, on: bool) -> void:
	if is_on(a) == on:
		return
	set_on(a, on)
	if on:
		a.feedback.emit(pid, "Jimbo debuff on: anyone with \"jimbo\" in their name %s." % effects_text())
	else:
		a.feedback.emit(pid, "Jimbo debuff off.")
	for jp in a.players:
		if jp == pid or not is_jimbo_name(str(a.players[jp].get("name", ""))):
			continue
		a.feedback.emit(jp, "You feel heavy and clumsy: the Jimbo debuff is on." if on else "You feel like yourself again: the Jimbo debuff is off.")


## GameData's check of data/survival.json "jimbo": every number keeps the
## player able to move, work and hit (no zero or negative multipliers).
static func validate(sv: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = sv.get("jimbo", {})
	for k in KEYS:
		if not c.has(k):
			errors.append("survival.json jimbo: missing '%s'" % k)
			return
	if str(c["name_has"]).strip_edges() == "":
		errors.append("survival.json jimbo: name_has must not be empty")
	for k in ["walk_mult", "strike_mult"]:
		if float(c[k]) <= 0.0 or float(c[k]) > 1.0:
			errors.append("survival.json jimbo: %s must be above 0 and at most 1" % k)
	for k in ["work_time_mult", "hunger_mult"]:
		if float(c[k]) < 1.0 or float(c[k]) > 5.0:
			errors.append("survival.json jimbo: %s must be from 1 to 5" % k)
	if float(c["colder_c"]) < 0.0 or float(c["colder_c"]) > 20.0:
		errors.append("survival.json jimbo: colder_c must be from 0 to 20")
