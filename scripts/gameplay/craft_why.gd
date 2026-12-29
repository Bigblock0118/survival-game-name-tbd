class_name CraftWhy
extends RefCounted
## Why a try did nothing, said in words, for the tries that used to pass in
## silence or with a line that didn't fit (Block, 2026-12-28: "When a craft or
## placement doesn't work, say what's missing, such as 'needs cordage in your
## other hand'"): hold R when the two hands join nothing, and a right click
## with something that has no right-click use. Read only; nothing here changes
## a rule. Refusals the authority already words stay where they are.

const SHOWN := 2   # second parts named in one line, the earliest in the game first (more ran to three lines)
const GENERIC := "Select a block, crafting material or food on the hotbar (1-8) to use it."
const HANDS_EMPTY := "Hold R joins two parts, one in each hand (F moves one to your other hand)."


## Hold R when nothing joins: what the hands are missing, or "" when nothing
## was being tried (a tool on its own).
static func hands(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = Inventory.get_slot(inv, Hands.OFFHAND)
	if main == null and off == null:
		return HANDS_EMPTY
	for pair in [[main, off], [off, main]]:
		if HandAssembly.is_piece(pair[0]):
			var r := GameData.recipe(str(pair[0]["piece"]["rid"]))
			var wrong := "" if pair[1] == null else "The %s doesn't go on it. " % _name(pair[1])
			return "%s%s: %s" % [wrong, HandAssembly.piece_name(pair[0]), HandAssembly.next_words(r, pair[0])]
	for st in [off, main]:
		var waits := HandAssembly.piece_for(a, pid, st)
		if not waits.is_empty():
			return "The %s goes on the %s you carry: take that in your other hand, then hold R." % [_name(st), HandAssembly.piece_name(waits).to_lower()]
	# The hand that has something it joins with: the main hand first.
	for pair in [[main, off], [off, main]]:
		var st = pair[0]
		if st == null:
			continue
		var unready := _unprepared(a, pid, st)
		if unready != "":
			return unready
		var ways := _ways(a, pid, str(st["item"]))
		if ways.is_empty():
			continue
		var wrong := "" if pair[1] == null else "The %s doesn't join with the %s. " % [_name(pair[1]), _name(st)]
		return wrong + _needs("The " + _name(st), ways)
	if main != null and off != null:
		return "The %s and the %s don't join in your hands.%s" % [_name(main), _name(off), _lay_words(main)]
	if main == null:
		return ""
	var lay := _lay_words(main)
	return "" if lay == "" else "The %s isn't joined to anything in your hands.%s" % [_name(main), lay]


## Right click with `st` (null: an empty hand) when it has no right-click use.
static func right_click(a: GameAuthority, pid: int, st: Variant) -> String:
	if st == null:
		return GENERIC
	if EatHold.edible(a, pid, st):
		return EatHold.how(str(st["item"]))
	var name := _name(st)
	var ways := _ways(a, pid, str(st["item"]))
	if not ways.is_empty():
		return "The %s isn't placed by itself. %s Then hold R." % [name, _needs("It", ways)]
	var makes := _made_from(str(st["item"]))
	if makes != "":
		return "The %s isn't placed or used on its own: it is a part of the %s. Carry it while you work on that." % [name, makes]
	return "The %s can't be placed or used like that. Q sets it down." % name


static func _name(st: Dictionary) -> String:
	return ItemDefs.item_name(str(st["item"])).to_lower()


## "The axe haft needs the notched stone axe head in your other hand (F) to
## make the hafted stone axe.", or with several second parts, a short list.
static func _needs(subject: String, ways: Array) -> String:
	if ways.size() == 1 and (ways[0]["makes"] as Array).size() == 1:
		return "%s needs the %s in your other hand (F) to make the %s." % [subject, ways[0]["other"], ways[0]["makes"][0]]
	var bits := PackedStringArray()
	for i in mini(SHOWN, ways.size()):
		bits.append("%s (%s)" % [ways[i]["other"], ways[i]["makes"][0]])
	return "%s needs one of these in your other hand (F): %s%s." % [subject, "; ".join(bits), "; and more" if ways.size() > SHOWN else ""]


## What `item` joins with in the hands, one entry for each second part:
## [{other, makes, have, step}], the ones carried first, then the earliest in
## the game. Any one part a recipe uses starts it (HandAssembly.match_recipe),
## so only one is named: a carried one, else its first stage's.
static func _ways(a: GameAuthority, pid: int, item: String) -> Array:
	var by := {}
	var idx := HandAssembly._index()
	for stock in idx:
		for rid in idx[stock]:
			var parts: Dictionary = idx[stock][rid]
			var other := ""
			if str(stock) == item:
				other = _pick_part(a, pid, parts.keys(), item)
			elif parts.has(item):
				other = str(stock)
			if other == "":
				continue
			var step := CraftOrder.recipe_step(str(rid))
			var w: Dictionary = by.get(other, {"other": ItemDefs.item_name(other).to_lower(), "have": _carried(a, pid, other), "step": step, "all": []})
			w["step"] = mini(int(w["step"]), step)
			(w["all"] as Array).append([step, ItemDefs.item_name(str(GameData.recipe(str(rid))["output"])).to_lower()])
			by[other] = w
	var out: Array = by.values()
	for w in out:
		(w["all"] as Array).sort()
		var makes: Array = []
		for pair in w["all"]:
			if not makes.has(pair[1]):
				makes.append(pair[1])
		w["makes"] = makes
	out.sort_custom(func(x: Dictionary, y: Dictionary):
		if x["have"] != y["have"]:
			return bool(x["have"])
		if x["step"] != y["step"]:
			return int(x["step"]) < int(y["step"])
		return str(x["other"]) < str(y["other"]))
	return out


## Which of a recipe's parts to name beside its stock `item`: a carried one,
## else the first that isn't the stock's own kind, else that.
static func _pick_part(a: GameAuthority, pid: int, parts: Array, item: String) -> String:
	for p in parts:
		if str(p) != item and _carried(a, pid, str(p)):
			return str(p)
	for p in parts:
		if str(p) != item:
			return str(p)
	return "" if parts.is_empty() else str(parts[0])


static func _carried(a: GameAuthority, pid: int, item: String) -> bool:
	for pair in Inventory.stacks(a.inventory(pid)):
		if str(pair[1]["item"]) == item:
			return true
	return false


## A metal head held before it was hammered ready to haft: what to do first.
static func _unprepared(a: GameAuthority, pid: int, st: Dictionary) -> String:
	if st.has("prepared"):
		return ""
	var item := str(st["item"])
	for rid in GameData.recipes_for_input(item):
		var r := GameData.recipe(rid)
		if HandAssembly.suits(r) and HandAssembly.staged(r) and HandAssembly.hands_from(r) > 0:
			return HandAssembly.join_refusal(a, pid, r)
	return ""


## For stock worked on the ground: how to start there, else "".
static func _lay_words(st: Dictionary) -> String:
	var item := str(st["item"])
	if GameData.recipes_for_input(item).is_empty() or Crafting.repair_only(item):
		return ""
	return " To work the %s, Shift+right-click lays it down." % _name(st)


## The first thing (in making order) that has `item` as a part, or "".
static func _made_from(item: String) -> String:
	var best := ""
	var step := CraftOrder.FAR
	var rs := GameData.recipes()
	for rid in rs:
		var r: Dictionary = rs[rid]
		if str(r.get("kind", "")) != "steps" or CraftOrder.recipe_step(str(rid)) >= step:
			continue
		if HandAssembly._uses_any(r).has(item):
			step = CraftOrder.recipe_step(str(rid))
			best = ItemDefs.item_name(str(r["output"])).to_lower()
	return best
