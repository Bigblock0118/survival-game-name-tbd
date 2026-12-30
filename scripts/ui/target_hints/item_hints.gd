class_name ItemHints
extends RefCounted
## Target box lines for things lying on the ground, and the right-click lines for
## eating, easing with a remedy (both held), burnishing and placing the held item.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var st := GameAuthority.entity_stack(e)
	b.title = Inventory.label(st)
	b.info = MaterialAdvice.stock_line(st)   # what this stone or stick is best for (Block, question 3131)
	var sheaf := Sheaves.words(st)
	if sheaf != "":
		b.info = sheaf[0].to_upper() + sheaf.substr(1)   # how far a sheaf stood out has dried
	var wact := Firewood.action_for(tool, st["item"])
	if wact != "":
		var outs := Firewood.outputs(tool, c.tool_q, wact, st["item"])
		var verb := "Split it" if wact == "split" or Firewood.can_split(tool) else "Shave it"
		b.acts.append(["Hold LMB", "%s into %s (%d/%d)" % [verb, Firewood.outputs_text(outs), int(e.get("split_work", 0)),
			Firewood.swings_needed(tool, wact)], true])
	elif st["item"] == "billet":
		b.acts.append(["Hold LMB", "Splitting into firewood needs an axe", false])
	elif Firewood.kindles(st["item"]):
		b.acts.append(["Hold LMB", "Kindling needs an axe or a sharp flake", false])
	# E when right click works on it with what is in hand (RightClick.works_on).
	var take_key := "E" if RightClick.works_on(c.authority, c.pid, c.held(), c.target) else "RMB"
	if int(st["count"]) > 1:   # one at a time; hold E takes the pile (Block, 2026-12-20)
		b.acts.append([take_key, "Pick up one (%s)" % Units.mass(Inventory.unit_weight(str(st["item"]))), true])
		var per_stack := mini(int(st["count"]), Inventory.stack_limit(str(st["item"])))
		if per_stack > 1:   # Shift+E: one inventory stack's worth (Block, question 1160)
			b.acts.append(["Shift+E", "Pick up a stack (%d, %s)" % [per_stack, Units.mass(Inventory.unit_weight(str(st["item"])) * per_stack)], true])
	else:
		b.acts.append([take_key, "Pick up (%s)" % Units.mass(Inventory.stack_weight(st)), true])


## Hold right click: eat the held food, or use a remedy (EatHold; Block,
## 2026-12-28). [] when it is neither.
static func eat_row(c: HintCtx, st: Dictionary) -> Array:
	if not EatHold.edible(c.authority, c.pid, st):
		return []
	var item := str(st["item"])
	var name := ItemDefs.item_name(item).to_lower()
	if Survival.is_food(item):
		var why := Survival.refuse_eat(c.authority.vitals(c.pid), item)
		return ["Hold RMB", "Eat the %s (%d kcal)" % [name, int(Salting.meal(st, Survival.food_of(item)).get("kcal", 0))] if why == "" else why, why == ""]
	var rwhy := Remedies.refusal(c.authority.vitals(c.pid), item)
	return ["Hold RMB", "Use the %s" % name if rwhy == "" else rwhy, rwhy == ""]


## The food or remedy in hand: a tap lays it down where it can be crafted
## with, otherwise holding eats it. Null when it is neither.
static func rmb_eat(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	var row := eat_row(c, st)
	if row.is_empty():
		return null
	var lay: Variant = WorkpieceHints.rmb(c, t, st, item, name)
	if lay is Array and not (lay as Array).is_empty() and bool(lay[2]):
		return lay
	return row


## Throw the held spear, harpoon or throwing stick wherever it is aimed (Kyle,
## 2026-12-26: the harpoon showed "Throw" only over an animal, so it wasn't
## clear how to use it). Animals have their own line (AnimalHints). Null when
## the held item isn't thrown.
static func rmb_throw(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if not Hunting.can_throw(item):
		return null
	if t.get("kind", "") == "entity" and str(c.entities.get_entity(int(t.get("id", -1))).get("type", "")) == "animal":
		return null
	if HarpoonLines.is_line_tool(item):
		if HarpoonLines.holding(c.authority, c.pid):
			return ["RMB", "Hold to haul in the line", true]
		return ["RMB", "Throw the harpoon (on its %s line)" % Units.length(HarpoonLines.line_m(item)), true]
	return ["RMB", "Throw the %s" % name, true]


## Place the held item on the ground it is aimed at. Null when it can't be placed.
static func rmb_place(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if t.get("kind", "") == "voxel" and ItemDefs.placeable(item):
		# A building block says what it is for (round 3 of simpler building: "hard to know what you need").
		var tip := str(GameData.item(item).get("place_hint", ""))
		return ["RMB", "Place the %s (%s)" % [name, tip] if tip != "" else "Place the %s" % name, true]
	return null
