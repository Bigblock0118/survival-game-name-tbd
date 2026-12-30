class_name FeedPose
extends RefCounted
## An animal with its head down in the crop (CropRaiders; docs/design/
## crop-raiders.md): a deer lowers its neck and pulls at the leaves, a boar
## shoves its snout along the soil. Looks only, over what AnimalRig does.

const EASE := 3.0   # 1/s, going down and coming up


## Is `e` eating where it stands?
static func eating(e: Dictionary) -> bool:
	return (e.get("walk_in", {}) as Dictionary).has("eat_h") and str(e.get("state", "")) == "walk"


## Tell the rigs of node `n` whether `e` eats, when that changed.
static func tell(n: Node3D, e: Dictionary) -> void:
	var on := eating(e)
	if bool(n.get_meta("feeds", false)) == on:
		return
	n.set_meta("feeds", on)
	for ch in n.get_children():
		if ch is AnimalRig:
			(ch as AnimalRig).feeding = on


## Every frame, after the rig set its head.
static func apply(rig: AnimalRig, delta: float) -> void:
	if rig.head == null or (not rig.feeding and rig.feed <= 0.0):
		return
	if not rig.has_meta("head_at"):
		rig.set_meta("head_at", rig.head.position)
		rig.set_meta("neck", rig.head.get_parent().get_node_or_null("Neck"))
		var nk := rig.get_meta("neck") as Node3D
		rig.set_meta("neck_x", nk.rotation.x if nk != null else 0.0)
	rig.feed = move_toward(rig.feed, 1.0 if rig.feeding else 0.0, delta * EASE)
	var k := smoothstep(0.0, 1.0, rig.feed)
	var t := Time.get_ticks_msec() / 1000.0 + rig.jitter
	var rest: Vector3 = rig.get_meta("head_at")
	var neck := rig.get_meta("neck") as Node3D
	if neck != null:   # deer: the neck goes down, the head tugs
		var turn := k * (1.75 + 0.1 * sin(t * 2.3))
		neck.rotation.x = float(rig.get_meta("neck_x")) + turn
		rig.head.position = neck.position + (rest - neck.position).rotated(Vector3.RIGHT, turn)
		rig.head.rotation = rig.head.rotation.lerp(Vector3(0.75 + 0.22 * sin(t * 5.1), 0.18 * sin(t * 1.3), 0.0), k)
	else:   # boar: the snout ploughs from side to side
		rig.head.position = rest + Vector3(0.03 * sin(t * 2.6), -0.17, 0.04 + 0.03 * sin(t * 5.2)) * k
		rig.head.rotation = rig.head.rotation.lerp(Vector3(0.62 + 0.14 * sin(t * 5.2), 0.3 * sin(t * 2.6), 0.0), k)
