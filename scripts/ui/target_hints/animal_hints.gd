class_name AnimalHints
extends RefCounted
## Target box lines for animals, traps and carcasses (hunting, husbandry, butchery).


static func animal(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	b.title = Animals.describe(c.authority, e)
	if Husbandry.is_kept(e):
		b.title = Husbandry.name_of(e)
		b.info = Husbandry.describe(e)
		var kh = Inventory.held(c.authority.inventory(c.pid))
		var khi: String = str(kh["item"]) if kh != null else ""
		var foods: Array[String] = []
		for f in Husbandry.eats(e["species"]).slice(0, 3):
			foods.append(ItemDefs.item_name(str(f)).to_lower())
		b.acts.append(["RMB", "Feed it (%s...)" % ", ".join(foods), Husbandry.eats(e["species"]).has(khi)])
		if Husbandry.is_dog(e):
			if int(e.get("owner", 1)) == c.pid:
				var stay := Dogs.mode(e) == Dogs.MODE_STAY
				b.acts.append(["E", "Call it to follow you" if stay else "Tell it to stay and guard here", not Dogs.hungry(e)])
		elif Husbandry.live_item(e["species"], Husbandry.is_young(e)) != "":
			b.acts.append(["E", "Pick it up", true])
	elif Husbandry.is_young(e):
		b.title = "Young " + b.title.to_lower()
		b.acts.append(["E", "Grab it (its mother may turn on you)", true])
	if Thrust.can_thrust(tool):
		b.acts.append(["LMB", "Thrust the %s" % ItemDefs.item_name(tool).to_lower(), true])
	elif Hunting.can_strike(tool):
		b.acts.append(["LMB", "Strike it", true])
	else:
		b.acts.append(["LMB", "Strike it (weak: a club, throwing stick or spear hits harder)", true])
	if HarpoonLines.is_line_tool(tool) and HarpoonLines.holding(c.authority, c.pid):
		b.acts.append(["RMB", "Hold to haul in the line" if e.has("line") else "Hold to haul in the line (it's fast in another)", e.has("line")])
	elif Hunting.can_throw(tool):
		b.acts.append(["RMB", "Throw the %s" % ItemDefs.item_name(tool).to_lower(), true])


static func trap(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = Traps.describe(e)
	if Traps.stranded(c.authority, e):
		b.info = "Stranded by the low tide." if str(e["catch"]) != "" else "Stranded by the low tide: catches nothing until the sea covers it again."
	b.acts.append(["E", "Take the catch" if str(e["catch"]) != "" else "Take up the trap", true])


static func carcass(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	b.title = Butchery.describe(e)
	var cur := Butchery.current(e)
	if Butchery.can_butcher(tool):
		b.acts.append(["Hold LMB", "%s it" % str(cur.get("verb", "Butcher")), true])
	else:
		b.acts.append(["Hold LMB", "Butcher it with a sharp flake, stone knife, scraper or hand axe", false])
