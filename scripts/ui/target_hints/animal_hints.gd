class_name AnimalHints
extends RefCounted
## Target box lines for animals, traps and carcasses (hunting, husbandry, butchery).


static func animal(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	b.title = Animals.describe(c.authority, e)
	if e.has("village"):
		b.info = "The village's: leave it be"
	elif Husbandry.is_kept(e):
		b.title = Husbandry.name_of(e)
		b.info = Husbandry.describe(e, c.pid)
		var mood := HerdCalm.words(c.authority, e)
		if mood != "":
			b.info += ". " + mood
		var kh = Inventory.held(c.authority.inventory(c.pid))
		var khi: String = str(kh["item"]) if kh != null else ""
		var foods: Array[String] = []
		for f in Husbandry.eats(e["species"]).slice(0, 3):
			foods.append(ItemDefs.item_name(str(f)).to_lower())
		b.acts.append(["RMB", "Feed it (%s...)" % ", ".join(foods), Husbandry.eats(e["species"]).has(khi)])
		if float(e.get("milk_l", 0.0)) >= 0.05 and Cattle.stands_for_milking(e):
			b.acts.append(["Hold RMB", "Milk it into a vessel: squeeze, let go at the mark, go on", Husbandry.wants_milk(c.authority, khi, c.target)])
		if Husbandry.is_dog(e):
			if int(e.get("owner", 1)) == c.pid:
				var stay := Dogs.mode(e) == Dogs.MODE_STAY
				b.acts.append(["E", "Call it to follow you" if stay else "Tell it to stay and guard here", not Dogs.hungry(e)])
		elif Husbandry.wool_ready(c.authority, e) and int(e.get("led", -1)) != c.pid:
			b.acts.append(["Hold E", "Sweep over its loose wool to pluck it", not HerdCalm.wary(c.authority, e)])
		elif Leading.has_halter(e):
			b.acts.append(["E", "Tie it up here" if int(e.get("led", -1)) == c.pid else "Lead it", true])
			if khi == Leading.YOKE and Cattle.is_line(e) and not Leading.has_yoke(e):
				b.acts.append(["RMB", "Put the yoke on it", Leading.refusal(e, khi) == ""])
			elif khi == Packs.SADDLE and Cattle.is_line(e) and not Packs.has_saddle(e):
				b.acts.append(["RMB", "Put the pack saddle on it", Leading.refusal(e, khi) == ""])
		elif khi == Leading.HALTER and Leading.can_lead(e):
			b.acts.append(["RMB", "Put the halter on it", Leading.refusal(e, khi) == ""])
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
		b.info = ButcheryCuts.words(e)
		b.acts.append(["Hold LMB", str(cur.get("verb", "Butcher")), true])
	else:
		b.acts.append(["Hold LMB", "Butcher it with a sharp flake, stone knife, scraper or hand axe", false])
