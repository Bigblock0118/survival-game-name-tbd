class_name ItemHints
extends RefCounted
## Target box lines for things lying on the ground, and the right-click lines for
## eating, easing with a remedy and placing the held item.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var tool := c.tool
	var st := GameAuthority.entity_stack(e)
	b.title = Inventory.label(st)
	b.info = MaterialAdvice.stock_line(st)   # what this stone or stick is best for (Block, question 3131)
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
	if int(st["count"]) > 1:   # one at a time; hold E takes the pile (Block, 2026-12-20)
		b.acts.append(["RMB", "Pick up one (%s)" % Units.mass(Inventory.unit_weight(str(st["item"]))), true])
		var per_stack := mini(int(st["count"]), Inventory.stack_limit(str(st["item"])))
		if per_stack > 1:   # Shift+E: one inventory stack's worth (Block, question 1160)
			b.acts.append(["Shift+E", "Pick up a stack (%d, %s)" % [per_stack, Units.mass(Inventory.unit_weight(str(st["item"])) * per_stack)], true])
	else:
		b.acts.append(["RMB", "Pick up (%s)" % Units.mass(Inventory.stack_weight(st)), true])


## Eat the held food, or use a remedy. Null when it is neither.
static func rmb_eat(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Remedies.is_remedy(item) and not Survival.is_food(item) and Remedies.wants(c.authority.vitals(c.pid), item):
		var rwhy := Remedies.refusal(c.authority.vitals(c.pid), item)
		return ["RMB", "Use the %s" % name if rwhy == "" else rwhy, rwhy == ""]
	if Survival.is_food(item):
		var why := Survival.refuse_eat(c.authority.vitals(c.pid), item)
		return ["RMB", "Eat the %s (%d kcal)" % [name, int(Salting.meal(st, Survival.food_of(item)).get("kcal", 0))] if why == "" else why, why == ""]
	return null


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
