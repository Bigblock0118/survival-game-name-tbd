class_name BlockPrank
extends RefCounted
## The Block prank (asked for by Kyle, 2026-12-24, a friendly joke on his
## co-developer, in the style of Jimbo): with the switch on the F6 debug
## menu's Player page turned on, every player whose name has "block" in it
## (any capitals) is struck by lightning every half minute or so, and gets a
## fire lit at their feet now and then. Off by default and never saved. Any
## player can flip it (Kyle, 2026-12-24; the call is forwarded to the host, the
## last change wins); the host applies the strikes: the fire is an ordinary
## wild fire entity (FireSpread.ignite) and the strike hurts, tells and sends its bolt. A strike never
## takes health below min_health. Numbers in data/survival.json "block_prank".

# PRANK: remove before release (Kyle, 2026-12-24): this whole file; list in docs/roadmap/m6-jimbo-debuff.md
const META := "block_prank"
const TIMERS := "block_prank_timers"


static func cfg() -> Dictionary:
	return Survival.cfg("block_prank")


static func is_on(a: Object) -> bool:
	return a != null and bool(a.get_meta(META, false))


static func is_block_name(player_name: String) -> bool:
	var has := str(cfg().get("name_has", "block")).to_lower()
	return has != "" and player_name.to_lower().contains(has)


static func applies(a: GameAuthority, pid: int) -> bool:
	return is_on(a) and a.players.has(pid) and is_block_name(str(a.players[pid].get("name", "")))


## Names of the players in the game now that have "block" in them, sorted.
static func block_names(a: GameAuthority) -> PackedStringArray:
	var out := PackedStringArray()
	for pid in a.players:
		var n := str(a.players[pid].get("name", ""))
		if is_block_name(n):
			out.append(n)
	out.sort()
	return out


static func affected_text(a: GameAuthority) -> String:
	var names := block_names(a)
	if names.is_empty():
		return "Nobody in this game has \"block\" in their name."
	return "Players with \"block\" in their name: %s." % ", ".join(names)


## The switch (GameAuthority.debug_set_block_prank; on a client it goes to the host).
static func switch(a: GameAuthority, pid: int, on: bool) -> void:
	if is_on(a) == on:
		return
	a.set_meta(META, on)
	if a.has_meta(TIMERS):
		a.remove_meta(TIMERS)   # off, nothing of it is kept or counted (Block, 2026-12-28)
	a.feedback.emit(pid, "Calm Seas on." if on else "Calm Seas off.")


## Called every frame from GameAuthority.tick with real seconds.
static func step(a: GameAuthority, delta: float) -> void:
	if not is_on(a) or a.survival_frozen:
		return
	var timers: Dictionary = a.get_meta(TIMERS) if a.has_meta(TIMERS) else {}
	var c := cfg()
	for pid in a.players:
		if not applies(a, pid):
			timers.erase(pid)
			continue
		var p: Dictionary = a.players[pid]
		if not p.has("vitals") or p.has("out"):
			continue
		var t: Dictionary = timers.get(pid, {"strike": float(c["strike_s"]) * 0.2, "fire": float(c["fire_s"]) * 0.5})
		t["strike"] = float(t["strike"]) - delta
		t["fire"] = float(t["fire"]) - delta
		if float(t["strike"]) <= 0.0:
			t["strike"] = float(c["strike_s"]) * randf_range(0.7, 1.3)
			_strike(a, pid, c)
		if float(t["fire"]) <= 0.0:
			t["fire"] = float(c["fire_s"]) * randf_range(0.7, 1.3)
			_fire(a, pid)
		timers[pid] = t
	a.set_meta(TIMERS, timers)


static func _strike(a: GameAuthority, pid: int, c: Dictionary) -> void:
	var v: Dictionary = a.players[pid]["vitals"]
	var room := Survival.health(v) - float(c["min_health"])
	Survival.hurt(v, clampf(float(c["damage"]), 0.0, maxf(room, 0.0)))
	var pos: Vector3 = a.players[pid]["pos"]
	Lightning.strike(a, pos.x, pos.z, 1.0)   # the real strike on whatever stands tall there; a roll of 1 starts no extra fire
	a.prank_struck.emit(pid, pos)
	a.feedback.emit(pid, "Lightning strikes you!")


## A wild fire at the player's feet (a grass-style fire, so it burns out and goes out in rain like one).
static func _fire(a: GameAuthority, pid: int) -> void:
	var pos: Vector3 = a.players[pid]["pos"]
	var at := Vector3i(floori(pos.x), floori(pos.y), floori(pos.z))
	var cand := {"key": "prank:%d:%d" % [pid, Time.get_ticks_msec()], "kind": "grass", "at": at,
		"pos": Vector3(at.x + 0.5, pos.y, at.z + 0.5), "catch": 1.0}
	if FireSpread.ignite(a, cand) >= 0:
		a.feedback.emit(pid, "Fire breaks out at your feet!")
