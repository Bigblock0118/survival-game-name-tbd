class_name PoleLatheHints
extends RefCounted
## Target box lines for pole lathes (PoleLathes; docs/design/lathes.md), and
## the right-click lines for setting one down and for laying stock on it.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Pole lathe"
	b.info = PoleLathes.describe(e)
	if not PoleLathes.work_on(c.authority, int(e["id"])).is_empty():
		b.acts.append(["E", "Open the work on it", true])
		b.acts.append(["Hold E", "Take the work off before picking it up", false])
		return
	b.acts.append(["Hold E", "Pick the lathe up", true])


## Right-click line for a lathe in hand: it goes down on top of the ground.
static func rmb_set_down(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	if not PoleLathes.is_kit(item):
		return null
	var at := PoleLathes.place_at(c.authority, c.pid, t)
	if at.is_empty():
		return ["RMB", "Set the lathe down on top of the ground", false]
	var why := PoleLathes.room_refusal(c.authority, at[0], float(at[1]))
	if why != "":
		return ["RMB", why, false]
	return ["RMB", "Set the lathe down here", true]


## Right-click line for something held at a pole lathe: lay it between the centres.
static func rmb_lay(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) != PoleLathes.TYPE:
		return null
	if not PoleLathes.turned(item):
		return ["RMB", "Only raw timber, sticks, poles and planks are turned on the lathe", false]
	if not PoleLathes.work_on(c.authority, int(t["id"])).is_empty():
		return ["RMB", "There's already work on this lathe", false]
	return ["RMB", "Lay the %s between the centres" % name, true]
