class_name SeineHints
extends RefCounted
## Target box lines for a beach seine (Seines) and the right-click line for
## setting one out.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Beach seine"
	b.info = Seines.describe(e)
	if Seines.held_end(e, c.pid) != "":
		b.acts.append(["E", "Drive your staff in here (stake your end)", true])
	else:
		var free := int(e["ha"]) == Seines.FREE or int(e["hb"]) == Seines.FREE
		b.acts.append(["E", "Take up the free end" if free else "Both ends are held", free])
	b.acts.append(["Hold E", "Roll the seine up", true])


## Right-click the held seine onto the ground: stake an end and pay it out.
static func rmb_set_down(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	if not Seines.is_seine(item):
		return null
	return ["RMB", "Drive one staff in here and pay the seine out", t.get("kind", "") == "voxel"]
