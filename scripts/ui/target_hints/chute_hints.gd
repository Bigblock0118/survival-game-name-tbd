class_name ChuteHints
extends RefCounted
## Target box lines for hoppers, chutes and sorting gates (Chutes; Block,
## questions 100801 to 100804), and their right-click lines.


static func fill(_c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var lines := Chutes.describe(e)
	b.title = lines[0]
	b.info = lines[1] if lines.size() > 1 else ""
	match Chutes.kind_of(e):
		"hopper":
			b.acts.append(["E", "Take a stack back out, or the empty hopper", true])
		"gate":
			if str(e.get("sort", "")) != "":
				b.acts.append(["E", "Take the peg off: let everything through", true])
			else:
				b.acts.append(["Hold E", "Pick the sorting gate up", true])
		_:
			b.acts.append(["Hold E", "Pick the chute up", true])


## Right-click line for something held at a hopper, chute or gate.
static func rmb_use(c: HintCtx, t: Dictionary, _st: Dictionary, _item: String, name: String) -> Variant:
	if c.entity_type(t) != Chutes.TYPE:
		return null
	var e := c.entities.get_entity(t["id"])
	match Chutes.kind_of(e):
		"hopper":
			return ["RMB", "Tip the %s into the hopper" % name, true]
		"gate":
			return ["RMB", "Let only the %s run straight on" % name, true]
	return ["RMB", "Drop the %s into the chute" % name, true]


## Right-click line for a hopper, chute or gate in hand: it goes down on top
## of the ground, things leaving it the way you face.
static func rmb_set_down(_c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	if not Chutes.is_kit(item):
		return null
	if is_nan(Chutes.place_at(t).x):
		return ["RMB", "Set the %s down on top of the ground" % name, false]
	return ["RMB", "Set the %s down facing away from you" % name, true]
