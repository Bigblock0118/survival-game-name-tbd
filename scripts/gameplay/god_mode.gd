class_name GodMode
extends RefCounted
## God mode (asked for by Kyle, 2026-12-24; F6 debug menu, Player page): a
## playtest switch per player. While it is on, nothing hurts that player
## (`Survival.hurt` skips the harm: falls, fire, bites, stings, poison, cave-ins,
## smoke) and every meter is held full, so they can't starve, thirst, freeze,
## drown or tire. Off by default and never saved (`GameAuthority.to_save` drops
## the mark), so every world starts with it off. In co-op each player switches
## their own (`ReplicaAuthority.debug_set_god` forwards it to the host) when
## the host lets joined players use the debug tools (`ClientDebug`).
## It never gives items.

const META := "god_players"
const KEY := "god"   # the transient mark on a player's vitals Survival.hurt reads


static func is_on(a: Object, pid: int) -> bool:
	return a != null and (a.get_meta(META, {}) as Dictionary).has(pid)


## What the F6 checkbox shows for a player: the host's switch, or on a co-op
## client (which never gets the host's metadata) the player's own god mark,
## which reaches clients with the rest of the player's vitals.
static func shown_on(a: Object, pid: int) -> bool:
	if is_on(a, pid):
		return true
	if a == null or not (a.get("players") is Dictionary) or not a.players.has(pid):
		return false
	var v: Dictionary = a.players[pid].get("vitals", {})
	return v.has(KEY)


static func switch(a: GameAuthority, pid: int, on: bool) -> void:
	var d: Dictionary = a.get_meta(META, {})
	if on:
		d[pid] = true
	else:
		d.erase(pid)
	a.set_meta(META, d)
	if a.players.has(pid):
		var v: Dictionary = a.players[pid]["vitals"]
		if on:
			v[KEY] = true
			keep(a, pid)
		else:
			v.erase(KEY)
	a.feedback.emit(pid, "God mode on: nothing hurts you and your meters stay full." if on else "God mode off.")


## The player leaves the game: it is off when they come back, as in every
## world that starts.
static func forget(a: GameAuthority, pid: int) -> void:
	if a.has_meta(META):
		(a.get_meta(META) as Dictionary).erase(pid)
	((a.players.get(pid, {}) as Dictionary).get("vitals", {}) as Dictionary).erase(KEY)


## `players` (copies, for a save) with the mark taken off each.
static func without(players: Dictionary) -> Dictionary:
	for p in players.values():
		((p as Dictionary).get("vitals", {}) as Dictionary).erase(KEY)
	return players


## Hold every meter full (called each survival step before the meters run).
static func keep(a: GameAuthority, pid: int) -> void:
	if not a.players.has(pid):
		return
	var v: Dictionary = a.players[pid]["vitals"]
	var fresh := Survival.new_vitals()
	v[KEY] = true
	v["health"] = 100.0
	v["water"] = 100.0
	v["kcal"] = maxf(float(v["kcal"]), float(fresh["kcal"]) * 1.0)
	v["core"] = float(fresh["core"])
	v["wet"] = 0.0
	v["awake"] = 0.0
	v["breath"] = 100.0
	v["zero_water_h"] = 0.0
	v["starving_h"] = 0.0
	v["drowning_h"] = 0.0
	Frostbite.clear(v)
	var groups: Dictionary = v["groups"]
	for g in groups:
		groups[g] = maxf(float(groups[g]), float((fresh["groups"] as Dictionary)[g]))


## Keep every god-mode player topped up (PlayerSurvival.step_all).
static func keep_all(a: GameAuthority) -> void:
	for pid in (a.get_meta(META, {}) as Dictionary).keys():
		keep(a, int(pid))
