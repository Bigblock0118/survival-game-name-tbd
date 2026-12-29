class_name HiddenHints
extends RefCounted
## Tips the player hid with H, kept in their own record so they are saved with
## the world (Block, question 136): a new world, and each player in co-op,
## starts with none, and a save from before the record loads with none.
## GameAuthority forwards `request_hide_hint` and `request_show_hints` here;
## ProgressHints reads `of` through its facts.

const KEY := "hidden_hints"   # in the player's record: hint id -> true
## The ids of ProgressHints' warning lines; first-time tips are "tip:" + their id.
const IDS := ["hand_craft", "night_back", "night_load", "night_sleep", "night_shelter_back",
	"night_shelter_load", "cold_clothes", "pelt_scrape", "pelt_tan", "pelt_smoke", "fish_keep"]


static func known(id: String) -> bool:
	if id.begins_with(FirstTips.PREFIX):
		return GameData.tips().has(id.trim_prefix(FirstTips.PREFIX))
	return IDS.has(id)


## Player `pid`'s hidden ids (id -> true); not to be changed.
static func of(a: GameAuthority, pid: int) -> Dictionary:
	return (a.players.get(pid, {}) as Dictionary).get(KEY, {})


static func hide(a: GameAuthority, pid: int, id: String) -> Dictionary:
	if not a.players.has(pid) or not known(id):
		return {"ok": false, "reason": ""}
	var p: Dictionary = a.players[pid]
	var gone: Dictionary = p.get_or_add(KEY, {})
	gone[id] = true
	return {"ok": true}


## Turning warnings and tips on again in Options shows them all.
static func show_all(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false, "reason": ""}
	(a.players[pid] as Dictionary).erase(KEY)
	return {"ok": true}
