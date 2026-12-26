class_name PotBellowsHints
extends RefCounted
## Target box lines for pot bellows (PotBellows; Block, questions 3970 to
## 3972), and the right-click line for setting them down beside a fire.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Pot bellows"
	b.info = PotBellows.describe(c.authority, e)
	if bool(e.get("lit", false)):
		b.acts.append(["Hold E", "Pump the bellows: a steady blast while you hold", true])


## Right-click line for the bellows in hand: they go down on the ground
## beside a fire or furnace, pipes to it.
static func rmb_set_down(c: HintCtx, t: Dictionary, _st: Dictionary, item: String, _name: String) -> Variant:
	if not PotBellows.is_kit(item):
		return null
	if t.get("kind", "") != "voxel" or t.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return ["RMB", "Set the pot bellows down on the ground beside a fire", false]
	var mc: Vector3i = t["micro"]
	var pos := Vector3(float(mc.x >> 1) + 0.5, float(mc.y + 1) * VoxelDefs.MICRO_SIZE, float(mc.z >> 1) + 0.5)
	if is_nan(Machines._face_fire(c.authority, pos, pos - c.pos)):
		return ["RMB", "Set the pot bellows down beside a fire or furnace (pipes to it)", false]
	return ["RMB", "Set the pot bellows down with their pipes to the fire", true]
