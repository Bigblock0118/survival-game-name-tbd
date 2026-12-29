class_name Thoughts
extends RefCounted
## Inspect thoughts (asked for by Block, 2026-12-17): pressing I (Block,
## question 141) at a thing, or at nothing with an item in hand, or hovering
## an item in the inventory,
## lets the character remark on it in their own words ("This edge would bite
## into a haft if it were bound tight."). A remark shows only once the other
## parts it involves are carried, so it reads as the character noticing, not a
## recipe list. Thoughts live in data/discovery.json "thoughts".
##
## Read-only, like ProgressHints: it looks at the local player's inventory and
## the target, never changes anything, so it needs no request_* and every
## co-op player gets their own remarks.

const SUBJECT_ENTITIES := ["tree", "log", "stump", "plant", "fire", "carcass"]

## The thought settings (data/discovery.json "settings").
static func settings() -> Dictionary:
	return GameData.discovery().get("settings", {})


## What a target is, as thought subjects, most specific first: an item
## ("item:ID"; a knapping stone also by its rock, "stone:granite"), a tree or log
## of a species ("tree:birch", then "tree"), a wild plant ("plant:cattail"), a
## block type ("block:clay", then the block it is a form of), "fire", "carcass",
## a swimming fish ("fish:trout", then "fish") or "water". Nothing aimed at: the held item.
static func subjects(authority: GameAuthority, pid: int, target: Dictionary) -> Array[String]:
	var out: Array[String] = []
	match str(target.get("kind", "")):
		"entity":
			var e := authority.entities.get_entity(int(target.get("id", -1)))
			var t := str(e.get("type", ""))
			if t == "item":
				out.append_array(item_subjects(str(e.get("item", "")), e))
			elif t in SUBJECT_ENTITIES:
				if e.has("species"):
					out.append("%s:%s" % [t, str(e["species"])])
				out.append(t)
			elif t == "animal" and FishPonds.is_fish(e):
				# A swimming fish (Block, question 85701): "fish:trout", then
				# "fish". Land animals still have no thoughts.
				out.append("fish:" + str(e.get("species", "")))
				out.append("fish")
		"voxel":
			var block := BlockRegistry.type_name(int(target.get("material", 0)))
			out.append("block:" + block)
			# Rubble, half blocks and loose earth are the same rock or soil.
			var base := base_block(block)
			if base != block:
				out.append("block:" + base)
		"water":
			out.append("water")
		"":
			var held = Inventory.held(authority.inventory(pid))
			if held != null:
				out.append_array(item_subjects(str(held["item"]), held))
	return out


## The subjects an item gives: itself, and before that its rock for the knapping
## stone, the one item for every stone. A rock too soft to work is only its rock,
## so the knapping thoughts never call a limestone cobble flakeable.
static func item_subjects(item_id: String, stack: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if item_id == "chert_nodule":
		var rock := ItemDefs.stone_of(stack)
		if rock != "":
			out.append("stone:" + rock)
			if (GameData.recipe("strike_hammerstone").get("soft", []) as Array).has(rock):
				return out
	out.append("item:" + item_id)
	return out


## "granite_rubble", "granite_half" and "loose_dirt" are granite and dirt.
static func base_block(block: String) -> String:
	var base := block.trim_prefix("loose_").trim_suffix("_rubble").trim_suffix("_half").trim_suffix("_bed")
	return base if not BlockRegistry.states_of_type(base).is_empty() else block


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
	var th := pick(subjects(authority, pid, target), have)
	# A place hunted or fished hard shows in what the character notices
	# (WildStocks, Block, question 2210).
	var thin := WildStocks.remark(authority, pid, target)
	if thin != "":
		th = th.duplicate()
		th["text"] = thin if not th.has("text") else "%s  %s" % [str(th["text"]), thin]
	return th


## The remark for an item id (an inventory slot being looked at).
static func remark_item(authority: GameAuthority, pid: int, item_id: String, stack := {}) -> Dictionary:
	return pick(item_subjects(item_id, stack), ProgressHints.carried(authority.inventory(pid)))


## The text as the HUD shows it: the character's own words, in quotes.
static func quoted(th: Dictionary) -> String:
	return "" if th.is_empty() else "\u201c%s\u201d" % str(th["text"])


## What the character thinks when nothing fits what they carry.
static func nothing_text() -> String:
	return "\u201c%s\u201d" % str(settings().get("nothing", "Nothing comes to mind yet."))
