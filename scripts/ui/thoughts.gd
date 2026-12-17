class_name Thoughts
extends RefCounted
## Inspect thoughts (asked for by Block, 2026-12-17): pressing E on a thing,
## or on nothing with an item in hand, or hovering an item in the inventory,
## lets the character remark on it in their own words ("This edge would bite
## into a haft if it were bound tight."). A remark shows only once the other
## parts it involves are carried, so it reads as the character noticing, not a
## recipe list. Thoughts live in data/discovery.json "thoughts".
##
## Read-only, like ProgressHints: it looks at the local player's inventory and
## the target, never changes anything, so it needs no request_* and every
## co-op player gets their own remarks.

const SUBJECT_ENTITIES := ["tree", "log", "stump", "plant", "fire", "carcass"]

var _last := {}      # thought id -> Time.get_ticks_msec() when last shown


## The thought settings (data/discovery.json "settings").
static func settings() -> Dictionary:
	return GameData.discovery().get("settings", {})


## What a target is, as thought subjects, most specific first: an item
## ("item:ID"), a tree or log of a species ("tree:birch", then "tree"), a wild
## plant ("plant:cattail"), a block type ("block:clay"), "fire", "carcass" or
## "water". Nothing aimed at: the held item.
static func subjects(authority: GameAuthority, pid: int, target: Dictionary) -> Array[String]:
	var out: Array[String] = []
	match str(target.get("kind", "")):
		"entity":
			var e := authority.entities.get_entity(int(target.get("id", -1)))
			var t := str(e.get("type", ""))
			if t == "item":
				out.append("item:" + str(e.get("item", "")))
			elif t in SUBJECT_ENTITIES:
				if e.has("species"):
					out.append("%s:%s" % [t, str(e["species"])])
				out.append(t)
		"voxel":
			out.append("block:" + BlockRegistry.type_name(int(target.get("material", 0))))
		"water":
			out.append("water")
		"":
			var held = Inventory.held(authority.inventory(pid))
			if held != null:
				out.append("item:" + str(held["item"]))
	return out


## True when one carried item fills the group: an item id, or "action:NAME"
## for a carried tool that has that tool action.
static func _group_met(group: Array, have: Dictionary) -> bool:
	for g in group:
		var s := str(g)
		if s.begins_with("action:"):
			var act := s.substr(7)
			for id in have:
				if ToolDefs.tool_data(str(id)).has(act):
					return true
		elif have.has(s):
			return true
	return false


## The thought for these subjects with what is carried ({} when none fits).
## The one with the most "with" groups wins; ties go to the more specific
## subject, then to the order in the data file.
static func pick(subs: Array, have: Dictionary) -> Dictionary:
	var best := {}
	var best_n := -1
	for s in subs:
		for th in GameData.discovery().get("thoughts", []):
			if not (th["on"] as Array).has(s):
				continue
			var groups: Array = th.get("with", [])
			if groups.size() <= best_n:
				continue
			var ok := true
			for g in groups:
				if not _group_met(g, have):
					ok = false
					break
			if ok:
				best = th
				best_n = groups.size()
	return best


## The remark for `target` for player `pid`, as shown text ("" when none).
static func remark(authority: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var have := ProgressHints.carried(authority.inventory(pid))
	return pick(subjects(authority, pid, target), have)


## The remark for an item id (an inventory slot being looked at).
static func remark_item(authority: GameAuthority, pid: int, item_id: String) -> Dictionary:
	return pick(["item:" + item_id], ProgressHints.carried(authority.inventory(pid)))


## The text as the HUD shows it: the character's own words, in quotes.
static func quoted(th: Dictionary) -> String:
	return "" if th.is_empty() else "\u201c%s\u201d" % str(th["text"])


## A thought to show on E now, or {}. `aside`: E also did something else
## (picked up, gathered), so a thought shown in the last `repeat_s` seconds
## stays quiet; a plain inspect always shows it.
func on_inspect(authority: GameAuthority, pid: int, target: Dictionary, aside: bool, now_ms := -1) -> Dictionary:
	var th := remark(authority, pid, target)
	if th.is_empty():
		return {}
	var now := Time.get_ticks_msec() if now_ms < 0 else now_ms
	var id := str(th["id"])
	if aside and _last.has(id) and now - int(_last[id]) < int(float(settings().get("repeat_s", 45.0)) * 1000.0):
		return {}
	_last[id] = now
	return th
