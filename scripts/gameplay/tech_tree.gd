class_name TechTree
extends RefCounted
## The tech tree page of the field guide (asked for by Kyle, 2026-12-24: "a
## tech tree that opens up with the new things you pick up; it unlocks the
## thing it can be used to craft"). Each thing a player has had in their
## hands opens the branches it leads to: every recipe that uses it shows up
## in the tree, and a recipe is unlocked once the player has come across
## everything it needs. What the player hasn't come across yet shows as
## "???". Crafting itself is not locked, and every other guide page stays
## open (Block, question 8): the tree only reveals.
##
## State: players[pid]["known"] = {item id: true}, written by the authority
## whenever something lands in the player's inventory (`give_stack`), so it
## is saved with the player and reaches co-op clients with the player's
## state like the journal. What the journal noted as made or found, and what
## the player carries now, also count, so a world saved before this keeps
## what it already has. Texts are in data/discovery.json "tech_tree".

const MAX_KNOWN := 2000


static func cfg() -> Dictionary:
	return GameData.discovery().get("tech_tree", {})


## Note that player pid has had item_id (authority side).
static func learn(a: GameAuthority, pid: int, item_id: String) -> void:
	if item_id == "" or not a.players.has(pid):
		return
	var p: Dictionary = a.players[pid]
	if not p.has("known"):
		p["known"] = {}
	var k: Dictionary = p["known"]
	if k.size() < MAX_KNOWN:
		k[item_id] = true


## Everything player pid has come across: {item id: true}.
static func known(a: GameAuthority, pid: int) -> Dictionary:
	var out := {}
	var p: Dictionary = a.players.get(pid, {})
	for id in p.get("known", {}):
		out[str(id)] = true
	for en in Journal.entries(a, pid):
		var key := str(en["k"])
		if key.begins_with("made:") or key.begins_with("found:"):
			out[key.get_slice(":", 1)] = true
	if p.has("inventory"):
		for st in Inventory.stacks(a.inventory(pid)):
			out[str(st["item"])] = true
	return out


## Everything the journal notes as made: {item id: true} (the drawn tree's
## "made" boxes).
static func made_set(a: GameAuthority, pid: int) -> Dictionary:
	var out := {}
	for en in Journal.entries(a, pid):
		var key := str(en["k"])
		if key.begins_with("made:"):
			out[key.get_slice(":", 1)] = true
	return out


static func made(a: GameAuthority, pid: int, item_id: String) -> bool:
	return Journal.has(a, pid, "made:" + item_id)


# --- the recipe graph (read-only, from data; cached) ----------------------------

## {"needs": {rid: [item ids]}, "uses": {item id: [rid]}, "db": the data it
## was built from}. Repairs are left out: they lead nowhere new.
static func graph() -> Dictionary:
	var meta := "tech_tree_graph"
	var db := GameData._db()
	if Engine.has_meta(meta):
		var cached: Dictionary = Engine.get_meta(meta)
		if is_same(cached["db"], db):
			return cached
	var needs := {}
	var uses := {}
	var rs := GameData.recipes()
	for rid in rs:
		var r: Dictionary = rs[rid]
		if str(rid).begins_with("_") or r.get("kind", "") == "repair" or str(r.get("output", "")) == "":
			continue
		var list: Array[String] = []
		var inp := str(r.get("input", ""))
		if inp != "":
			list.append(inp)
		for k in Crafting.all_uses(r):
			if not list.has(str(k)):
				list.append(str(k))
		needs[rid] = list
		for id in list:
			if not uses.has(id):
				uses[id] = []
			(uses[id] as Array).append(rid)
	var g := {"needs": needs, "uses": uses, "db": db}
	Engine.set_meta(meta, g)
	return g


## The recipe's needs player pid hasn't come across yet.
static func missing(rid: String, kn: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id in graph()["needs"].get(rid, []):
		if not kn.has(id):
			out.append(str(id))
	return out


## Recipes that one of the known things opens (shown in the tree).
static func revealed(kn: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	var uses: Dictionary = graph()["uses"]
	for id in kn:
		for rid in uses.get(id, []):
			if not seen.has(rid):
				seen[rid] = true
				out.append(str(rid))
	return out


## Unlocked recipes: everything they need has been come across.
static func unlocked(kn: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for rid in revealed(kn):
		if missing(rid, kn).is_empty():
			out.append(rid)
	return out


# --- the page (read-only; the guide panel, on host and clients) -----------------

static func _name(id: String) -> String:
	return ItemDefs.item_name(id)


static func _recipe_link(rid: String) -> String:
	return GuideBook.link("recipe:" + rid, _name(str(GameData.recipe(rid).get("output", ""))))


## What a recipe needs: known names, then "???" for each one not come across.
static func _needs_text(rid: String, kn: Dictionary) -> String:
	var parts := PackedStringArray()
	var hidden := 0
	for id in graph()["needs"].get(rid, []):
		if kn.has(id):
			parts.append(_name(str(id)).to_lower())
		else:
			hidden += 1
	for i in hidden:
		parts.append("???")
	return ", ".join(parts)


## The tech tree page as BBCode.
static func page_text(a: GameAuthority, pid: int) -> String:
	var c := cfg()
	var kn := known(a, pid)
	var out := "[i]%s[/i]\n\n" % str(c.get("intro", ""))
	var shown := revealed(kn)
	var open := unlocked(kn)
	out += str(c.get("count", "%d things found, %d of %d recipes unlocked.")) % [kn.size(), open.size(), graph()["needs"].size()]
	if kn.is_empty():
		return out + "\n\n" + str(c.get("empty", ""))
	# Unlocked and not made yet: what the player can go and make now.
	var ready := PackedStringArray()
	var made_list := PackedStringArray()
	var done_out := {}
	for rid in open:
		var oid := str(GameData.recipe(rid).get("output", ""))
		if done_out.has(oid):
			continue
		done_out[oid] = true
		var line := "• %s  [color=#8a7a5a]← %s[/color]" % [_recipe_link(rid), _needs_text(rid, kn)]
		if made(a, pid, oid):
			made_list.append(line)
		else:
			ready.append(line)
	if not ready.is_empty():
		out += "\n\n[b]%s[/b]\n%s" % [str(c.get("ready", "Unlocked")), "\n".join(ready)]
	# The branches: each thing found, newest first, and what it opens.
	var order: Array[String] = []
	var j := Journal.entries(a, pid)
	for i in range(j.size() - 1, -1, -1):
		var key := str(j[i]["k"])
		if key.begins_with("made:") or key.begins_with("found:"):
			var id := key.get_slice(":", 1)
			if not order.has(id):
				order.append(id)
	var rest: Array[String] = []
	for id in kn:
		if not order.has(str(id)):
			rest.append(str(id))
	rest.sort_custom(func(x, y): return _name(x) < _name(y))
	order.append_array(rest)
	var uses: Dictionary = graph()["uses"]
	var branches := PackedStringArray()
	for id in order:
		var leads := PackedStringArray()
		var outs := {}
		for rid in uses.get(id, []):
			var oid := str(GameData.recipe(rid).get("output", ""))
			if outs.has(oid):
				continue
			outs[oid] = true
			var miss := missing(rid, kn).size()
			if miss == 0:
				leads.append(_recipe_link(rid))
			else:
				leads.append("%s [color=#8a7a5a](%s)[/color]" % [_recipe_link(rid), str(c.get("needs_more", "needs %d more")) % miss])
		if leads.is_empty():
			continue
		branches.append("• [b]%s[/b] → %s" % [_name(id), ", ".join(leads)])
	if not branches.is_empty():
		out += "\n\n[b]%s[/b]\n%s" % [str(c.get("branches", "Branches")), "\n".join(branches)]
	if not made_list.is_empty():
		out += "\n\n[b]%s[/b]\n%s" % [str(c.get("made", "Made")), "\n".join(made_list)]
	var hidden: int = (graph()["needs"] as Dictionary).size() - shown.size()
	if hidden > 0:
		out += "\n\n[i]%s[/i]" % (str(c.get("hidden", "%d more recipes not found yet.")) % hidden)
	return out
