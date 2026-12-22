class_name PlaceClues
extends RefCounted
## The place outline before you can afford a piece (asked for by Block,
## 2026-12-17; part of his progression aid 5, world clues). Holding something
## that goes into a building piece (withies for a wattle panel, bark for a
## bark wall panel) while aiming at the ground shows the piece's outline
## there, grey with a red edge, and says what is still missing. Once you
## carry all of it there is no outline: you can make the piece. Read-only
## (the Player draws it); texts in data/discovery.json "clues".


## What recipe `rid` takes from the inventory in all: its input and every
## part and extra, by item id.
static func needs(rid: String) -> Dictionary:
	var r := GameData.recipe(rid)
	var out := {}
	var inp := str(r.get("input", ""))
	if inp != "":
		out[inp] = 1
	var uses := Crafting.all_uses(r)
	for k in uses:
		out[k] = int(out.get(k, 0)) + int(uses[k])
	return out


## Recipes for building pieces (outputs that place a shape) that take `held`.
static func pieces_for(held: String) -> Array[String]:
	var out: Array[String] = []
	if held == "" or ItemDefs.places_shape(held) >= 0:
		return out
	for rid in GameData.recipes():
		var r := GameData.recipe(rid)
		if r.get("kind", "") == "repair":
			continue
		var oid := str(r.get("output", ""))
		if oid == "" or ItemDefs.places_shape(oid) < 0:
			continue
		if needs(rid).has(held):
			out.append(rid)
	return out


## For the held item: {"rid", "output", "missing": {item: count}, "text"} for
## the piece it goes into that is nearest to made (fewest things missing)
## and that the inventory can't yet make, or {}. A piece already affordable
## means no outline at all: you can make it.
static func plan(inv: Dictionary, held: String) -> Dictionary:
	var best := {}
	var best_n := 1 << 30
	for rid in pieces_for(held):
		var need := needs(rid)
		var missing := {}
		for k in need:
			var have := Inventory.count_item(inv, k)
			if have < int(need[k]):
				missing[k] = int(need[k]) - have
		if missing.is_empty():
			return {}
		var n := 0
		for k in missing:
			n += int(missing[k])
		if n < best_n:
			best_n = n
			var oid := str(GameData.recipe(rid)["output"])
			best = {"rid": rid, "output": oid, "missing": missing, "text": text(oid, need, missing, int(GameData.recipe(rid).get("count", 1)))}
	return best


static func _list(d: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in d:
		var nm := ItemDefs.item_name(k).to_lower()
		if int(d[k]) > 1 and not nm.ends_with("s"):
			nm += "s"
		parts.append("%d %s" % [int(d[k]), nm])
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]


## "A bark wall panel needs 4 birch bark and 3 poles. Still to find: 1 birch bark."
## A recipe that makes several says so: "4 wattle panels take 48 willow
## rods and 12 poles." (question 2103: one weave makes four panels).
static func text(oid: String, need: Dictionary, missing: Dictionary, count := 1) -> String:
	var c: Dictionary = GameData.discovery().get("clues", {})
	var nm := ItemDefs.item_name(oid)
	var head := str(c.get("needs", "%s needs %s.")) % [nm, _list(need)]
	if count > 1:
		var many := nm.to_lower()
		if not many.ends_with("s"):
			many += "s"
		head = str(c.get("needs_many", "%d %s take %s.")) % [count, many, _list(need)]
	return head + " " + (str(c.get("missing", "Still to find: %s.")) % _list(missing))
