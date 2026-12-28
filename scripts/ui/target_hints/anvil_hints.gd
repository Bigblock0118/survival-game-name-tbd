class_name AnvilHints
extends RefCounted
## Target box lines for anvils (Anvils; Block, question 99803), and the
## right-click line for setting one down.


static func fill(_c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Iron anvil" if Anvils.item_of(e) == "iron_anvil" else "Stone anvil"
	b.info = Anvils.describe(e)
	b.acts.append(["Hold E", "Pick the anvil up", true])


## Right-click line for an anvil in hand: it goes down on top of the ground.
static func rmb_set_down(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	if not Anvils.is_kit(item):
		return null
	var pos := Anvils.place_at(c.authority, t)
	if is_nan(pos.x):
		return ["RMB", "Set the anvil down on top of the ground", false]
	return ["RMB", "Set the anvil down here", true]


## Right-click line for something held at an anvil: lay it on to forge.
static func rmb_lay(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) != Anvils.TYPE:
		return null
	if Smithing.is_piece(item):
		return ["RMB", "Lay the %s on the anvil" % Smithing.held_name(_st), true]
	if GameData.recipes_for_input(item).is_empty():
		return ["RMB", "Only work to forge goes on the anvil", false]
	return ["RMB", "Lay the %s on the anvil" % name, true]
