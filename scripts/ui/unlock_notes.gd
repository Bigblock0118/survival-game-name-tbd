class_name UnlockNotes
extends RefCounted
## What a new find opens (Block, 2026-12-28, question 4122): one grouped tips
## line the moment something is first picked up, "Clay found — opens pottery,
## bricks & kiln work (G)", and a small unread dot on the newly opened tech
## tree boxes and guide pages until they are looked at. It replaces the
## "Unlocked: ..." lines that used to drip out one a minute.
##
## Read-only like ProgressHints: it tracks each player by pid (never a literal
## 1) and needs no request_*. A lightweight signature of known items, journal
## entries and carried stacks keeps TechTree.known() from running every frame.
## The dots are what this screen has not looked at yet, so they are kept in
## user://settings.cfg per world, not in the save.

const SECTION := "unread_unlocks"
const NAMED := 3   # outputs or finds named before "and N more"

var scans := 0   # incremented only when TechTree.known runs
var persist := true   # tests pass false so the settings file is left alone
var unread := {}   # item id -> true: opened and not looked at (guide_panel shares it)
var world := ""   # the world's id the dots are kept under ("" keeps nothing)
var _players := {}   # pid -> per-player tracking dict


func _init(load_settings := true) -> void:
	persist = load_settings


## A world opens: its dots, as they were left.
func start(world_id: String) -> void:
	world = world_id
	unread.clear()
	_players.clear()
	if not persist or world == "":
		return
	var cf := ConfigFile.new()
	if cf.load(Units.SETTINGS_PATH) == OK:
		for id in cf.get_value(SECTION, world, []):
			unread[str(id)] = true


## Player pid's finds; returns the line to show now, or "". While hints_on is
## false nothing is returned and what opened waits, to be told in one line.
func poll(a: GameAuthority, pid: int, hints_on := true) -> String:
	if not a.players.has(pid):
		return ""
	var s := _state(pid)
	var sig := _signature(a, pid, a.players[pid])
	if not bool(s["primed"]):
		# A loaded or joined game tells nothing of what it already has.
		s["primed"] = true
		s["sig"] = sig
		_scan(a, pid, s)
		(s["finds"] as Array).clear()
		(s["opened"] as Array).clear()
		return ""
	if sig != s["sig"]:
		s["sig"] = sig
		var before: int = (s["opened"] as Array).size()
		_scan(a, pid, s)
		if (s["opened"] as Array).size() > before:
			for oid in (s["opened"] as Array).slice(before):
				unread[oid] = true
			save()
	var opened: Array = s["opened"]
	if not hints_on or opened.is_empty():
		if opened.is_empty():
			(s["finds"] as Array).clear()
		return ""
	var line := line_for(s["finds"], opened)
	(s["finds"] as Array).clear()
	opened.clear()
	return line


## The line for the finds `finds` (item ids) that opened `opened` (output ids).
static func line_for(finds: Array, opened: Array) -> String:
	var phrases: Dictionary = GameData.discovery().get("unlock_lines", {})
	var what := ""
	if finds.size() == 1 and phrases.has(finds[0]):
		what = str(phrases[finds[0]])
	else:
		what = _listed(opened)
	if finds.is_empty():
		return "New in your tech tree — %s (G)" % what
	return "%s found — opens %s (G)" % [_listed(finds, 2), what]


## "clay pot, clay bowl, lamp and 4 more".
static func _listed(ids: Array, named := NAMED) -> String:
	var names := PackedStringArray()
	for id in ids:
		var n := ItemDefs.item_name(str(id))
		if not names.has(n):
			names.append(n)
	if names.size() > named:
		return "%s and %d more" % [", ".join(names.slice(0, named)), names.size() - named]
	if names.size() == 1:
		return names[0]
	return "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


## An item's guide page or tech tree box was looked at.
func seen(item_ids: Array) -> void:
	var changed := false
	for id in item_ids:
		changed = unread.erase(str(id)) or changed
	if changed:
		save()


func save() -> void:
	if not persist or world == "":
		return
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	cf.set_value(SECTION, world, unread.keys())
	cf.save(Units.SETTINGS_PATH)


func _state(pid: int) -> Dictionary:
	if not _players.has(pid):
		_players[pid] = {
			"primed": false,
			"sig": [],
			"items": {},     # finds already taken in
			"shown": {},     # outputs the tree has shown
			"ready": {},     # outputs that could be made
			"finds": [],     # new finds not yet told
			"opened": [],    # newly opened outputs not yet told
		}
	return _players[pid]


## Take in what is known now: new finds, and the outputs newly shown in the
## tree or newly makeable, the makeable ones first.
func _scan(a: GameAuthority, pid: int, s: Dictionary) -> void:
	scans += 1
	var kn := TechTree.known(a, pid)
	var uses: Dictionary = TechTree.graph()["uses"]
	var items: Dictionary = s["items"]
	var finds: Array[String] = []
	for id in kn:
		if not items.has(id):
			items[id] = true
			if uses.has(id):
				finds.append(str(id))
	finds.sort()
	var ready := _fresh_outputs(TechTree.unlocked(kn), s["ready"])
	var shown := _fresh_outputs(TechTree.revealed(kn), s["shown"])
	var opened: Array = s["opened"]
	for oid in ready + shown:
		if not opened.has(oid):
			opened.append(oid)
	if not finds.is_empty():
		(s["finds"] as Array).append_array(finds)


static func _fresh_outputs(rids: Array[String], done: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for rid in rids:
		var oid := str(GameData.recipe(rid).get("output", ""))
		if oid != "" and not done.has(oid):
			done[oid] = true
			out.append(oid)
	out.sort()
	return out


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
