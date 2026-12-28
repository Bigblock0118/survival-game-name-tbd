class_name UnlockNotes
extends RefCounted
## One tips line the first time a recipe unlocks (asked for by Block,
## 2026-12-28, question 4122: "One tips line, at most a minute"). Tracks each
## player's unlocked set by pid (never a literal 1) and emits at most one
## "Unlocked: <output> (field guide)" line per COOLDOWN_S real seconds.
## Caches a lightweight signature of known items, journal entries and carried
## stacks so TechTree.known() / TechTree.unlocked() only runs when finds change.

const COOLDOWN_S := 60.0

var scans := 0   # incremented only when TechTree.known / TechTree.unlocked runs
var _players := {}   # pid -> per-player tracking dict


## Poll player pid at real clock time now_s (seconds). Returns the formatted
## tips line to pass to HUD.tip, or "" when nothing should show.
## When hints_on is false, returns "" without dropping queued lines or advancing
## the cooldown clock.
func poll(a: GameAuthority, pid: int, now_s: float, hints_on := true) -> String:
	if not a.players.has(pid):
		return ""
	var s := _state(pid)
	var p: Dictionary = a.players[pid]
	var sig := _signature(a, pid, p)
	if not bool(s["primed"]):
		s["primed"] = true
		s["sig"] = sig
		_prime(a, pid, s)
		return ""
	if sig != s["sig"]:
		s["sig"] = sig
		_scan_new(a, pid, s)
	if not hints_on:
		return ""
	var queue: Array = s["queue"]
	if queue.is_empty():
		return ""
	if bool(s["shown_any"]) and now_s - float(s["last_shown"]) < COOLDOWN_S:
		return ""
	s["shown_any"] = true
	s["last_shown"] = now_s
	return str(queue.pop_front())


func _state(pid: int) -> Dictionary:
	if not _players.has(pid):
		_players[pid] = {
			"primed": false,
			"sig": [],
			"seen_rids": {},
			"seen_outputs": {},
			"queue": [],
			"shown_any": false,
			"last_shown": 0.0,
		}
	return _players[pid]


func _prime(a: GameAuthority, pid: int, s: Dictionary) -> void:
	scans += 1
	var seen_rids: Dictionary = s["seen_rids"]
	var seen_outputs: Dictionary = s["seen_outputs"]
	for rid in TechTree.unlocked(TechTree.known(a, pid)):
		seen_rids[rid] = true
		var oid := str(GameData.recipe(rid).get("output", ""))
		if oid != "":
			seen_outputs[oid] = true


func _scan_new(a: GameAuthority, pid: int, s: Dictionary) -> void:
	scans += 1
	var seen_rids: Dictionary = s["seen_rids"]
	var seen_outputs: Dictionary = s["seen_outputs"]
	var fresh: Array[String] = []
	for rid in TechTree.unlocked(TechTree.known(a, pid)):
		if seen_rids.has(rid):
			continue
		seen_rids[rid] = true
		var oid := str(GameData.recipe(rid).get("output", ""))
		if oid == "" or seen_outputs.has(oid):
			continue
		seen_outputs[oid] = true
		fresh.append("Unlocked: %s (field guide)" % ItemDefs.item_name(oid).to_lower())
	fresh.sort()
	(s["queue"] as Array).append_array(fresh)


## Lightweight signature of a player's finds: known size, journal length, and
## carried stack count + rolling hash of item ids.
static func _signature(a: GameAuthority, pid: int, p: Dictionary) -> Array:
	var known_sz: int = (p.get("known", {}) as Dictionary).size()
	var journal_sz: int = Journal.entries(a, pid).size()
	var inv_n := 0
	var inv_h := 0
	if p.has("inv") or p.has("inventory"):
		for pair in Inventory.stacks(a.inventory(pid)):
			var st: Dictionary = pair[1]
			inv_n += 1
			inv_h = inv_h * 31 + str(st.get("item", "")).hash()
	return [known_sz, journal_sz, inv_n, inv_h]
