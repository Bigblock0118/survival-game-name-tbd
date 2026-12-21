class_name PressHints
extends RefCounted
## Target box lines for the hand-cranked juice press (JuicePress), and the
## right-click lines for filling its basket, drawing the juice off and
## setting it down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Juice press"
	b.info = JuicePress.describe(e)
	if JuicePress.loaded(e) > 0:
		var full := Liquids.amount(e.get("trough", {})) >= JuicePress.trough_l() - 0.0001
		if not JuicePress.ready(e):
			b.acts.append(["RMB", "Add more to the basket: a pressing takes %d" % Juicing.takes(str(e["load"]["item"])), true])
		else:
			b.acts.append(["Hold LMB", "Turn the crank" if not full else "The trough is full: draw the juice off", not full])
	var np := 0
	for it in (e.get("pulp", {}) as Dictionary):
		np += int(e["pulp"][it])
	var line := "Pick up the press"
	if np > 0:
		line = "Take the pulp out"
	elif JuicePress.loaded(e) > 0:
		line = "Take what's in the basket back"
	elif Liquids.amount(e.get("trough", {})) > 0.0001:
		line = "Draw the juice off before picking it up"
	b.acts.append(["E", line, np > 0 or JuicePress.loaded(e) > 0 or Liquids.amount(e.get("trough", {})) <= 0.0001])


## Right-click mash or a container onto a press, or set a held press down.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == JuicePress.TYPE:
		var e := c.entities.get_entity(t["id"])
		if WaterContainers.holds_water(item):
			return ["RMB", "Draw the juice off into the %s" % name, Liquids.amount(e.get("trough", {})) > 0.0001 and Liquids.room(st) > 0.0001]
		var why := JuicePress.refuse_load(e, item)
		if why == "":
			return ["RMB", "Tip the %s into the press basket" % name, true]
		return ["RMB", why, false]
	if JuicePress.is_press_item(item):
		return ["RMB", "Set the press down here", t.get("kind", "") == "voxel"]
	return null
