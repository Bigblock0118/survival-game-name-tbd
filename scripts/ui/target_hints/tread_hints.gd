class_name TreadHints
extends RefCounted
## Target box lines for the treadwheel (Treadwheels) and its right-click line.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var ml := Treadwheels.describe(c.authority, e)
	b.title = ml[0]
	b.info = "  ·  ".join(ml.slice(1))
	var walker := int(e.get("walker", -1))
	if walker == c.pid:
		b.acts.append(["Space", "Step out", true])
	elif walker >= 0:
		b.acts.append(["E", "Someone is walking it", false])
	else:
		b.acts.append(["E", "Step in and walk it", true])
		b.acts.append(["Hold E", "Pick it up", true])


## Right-click a held treadwheel onto the ground.
static func rmb(_c: HintCtx, t: Dictionary, _st: Dictionary, item: String, name: String) -> Variant:
	if not Treadwheels.is_tread_item(item):
		return null
	return ["RMB", "Set the %s down here" % name, t.get("kind", "") == "voxel"]
