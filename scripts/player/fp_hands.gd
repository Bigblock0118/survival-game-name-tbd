class_name FpHands
extends RefCounted
## Your own hands in first person (asked for by Block, question 175): the
## right fist and forearm round the held tool's grip, the left hand up the
## shaft for two-handed tools, both edges of a held map. Built as boxes in
## the PlayerModel style, as children of ActionFeedback's tool pivot, so they
## move with every action motion. Bare skin, or worn fur mitts in their fur.
## Numbers in data/motions.json "fp_hands". Visual only: reads no game state
## beyond the inventory it is given.


static func cfg() -> Dictionary:
	return GameData.motions().get("fp_hands", {})


static func _v(a, dflt: Vector3) -> Vector3:
	if a is Array and (a as Array).size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return dflt


## The look the hands are drawn in for inventory inv: worn fur mitts in their
## fur (PlayerModel.fur_look by the mitts' material), else bare skin (skin:
## the player's own, PlayerLook.skin_look).
static func look_of(inv: Dictionary, skin: Array = PlayerModel.SKIN) -> Array:
	var worn: Array = inv.get("worn", [])
	var i := Inventory.WORN_SLOTS.find("gloves")
	if i >= 0 and i < worn.size() and worn[i] is Dictionary and str(worn[i].get("item", "")) == "fur_mitts":
		var mats := Clothing.worn_materials(inv)
		return PlayerModel.painted_look(PlayerModel.fur_look(str(mats.get("gloves", "")), PlayerModel.FUR_HARE), str(worn[i].get("tint", "")))
	return skin


## Which hands show for item_id: "right" always; "left" for two-handed tools
## and maps. Returns {"right": Vector3 fist centre, "left": Vector3 or null,
## "left_elbow": Vector3}.
static func layout(item_id: String) -> Dictionary:
	var c := cfg()
	var right := _v(c.get("at"), Vector3.ZERO)
	var left = null
	var lc: Dictionary = c.get("left", {})
	var left_elbow := _v(lc.get("elbow"), Vector3(-0.34, -0.3, 0.26))
	if MapModels.has_model(item_id):
		var mc: Dictionary = c.get("maps", {})
		right = _v(mc.get("right"), right)
		if Hands.two_handed(item_id):
			left = _v(mc.get("left"), -right)
			left_elbow = _v(mc.get("left_elbow"), left_elbow)
	elif item_id == ToolDefs.HAND or not HeldModels.has_model(item_id):
		right = _v(c.get("loose"), right)
	elif Hands.two_handed(item_id):
		# Up the shaft: the tool's frame is tilted forward by `tilt` about x.
		var g := float(lc.get("grip_m", 0.24))
		var a := deg_to_rad(float(c.get("tilt", -35.0)))
		left = right + Vector3(0, g * cos(a), g * sin(a))
	return {"right": right, "left": left, "left_elbow": left_elbow}


## Build the hands for item_id in look under parent (the tool pivot). mat
## turns a look into a Material. Returns the node holding them.
static func build(parent: Node3D, item_id: String, look: Array, mat: Callable) -> Node3D:
	var c := cfg()
	var root := Node3D.new()
	root.name = "FpHands"
	parent.add_child(root)
	var m: Material = mat.call(look)
	var lay := layout(item_id)
	var fist := _v(c.get("fist"), Vector3(0.09, 0.1, 0.085))
	var tilt := float(c.get("tilt", -35.0))
	var w := float(c.get("arm_w", 0.085))
	var right: Vector3 = lay["right"]
	var wrist_off := _v(c.get("wrist"), Vector3(0.012, -0.055, 0.05)) - _v(c.get("at"), Vector3.ZERO)
	var elbow := _v(c.get("elbow"), Vector3(0.13, -0.34, 0.42))
	_fist(root, right, fist, tilt, m)
	_arm(root, "arm_r", right + wrist_off, elbow, w, m)
	if lay["left"] != null:
		var left: Vector3 = lay["left"]
		# The left fist sits in its own node, so a baked motion can move it off
		# the shaft to where the motion pack puts the left hand.
		var hl := Node3D.new()
		hl.name = "hand_l"
		hl.position = left
		hl.set_meta("rest", left)
		root.add_child(hl)
		_fist(hl, Vector3.ZERO, fist, tilt, m)
		var lw := Vector3(-wrist_off.x, wrist_off.y, wrist_off.z)
		_arm(root, "arm_l", left + lw, lay["left_elbow"], w, m)
		(root.get_node("arm_l") as Node3D).set_meta("wrist_off", lw)
		for mi in hl.get_children():
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in root.get_children():
		if mi is GeometryInstance3D:
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A forearm from the wrist to the elbow, named so a baked motion can turn it
## (aim) about the wrist; it keeps its rest direction and length as meta.
static func _arm(parent: Node3D, n: String, wrist: Vector3, elbow: Vector3, w: float, m: Material) -> void:
	var mi := PlayerModel._strap(parent, wrist, elbow, w, w, m)
	mi.name = n
	mi.set_meta("wrist", wrist)
	mi.set_meta("len", wrist.distance_to(elbow))
	mi.set_meta("rest_dir", (elbow - wrist).normalized())


## Stretch a forearm ("r" or "l") of the hands built by build() from its
## wrist to `to` (a point in the tool pivot's space: where the motion pack
## puts that shoulder, ActionMotions.fp_arms); null puts it back at rest.
## hand (left only) moves the left fist there first; null keeps it on the shaft.
static func aim(hands: Node3D, side: String, to, hand = null) -> void:
	if hands == null:
		return
	var mi := hands.get_node_or_null("arm_" + side) as MeshInstance3D
	if mi == null:
		return
	var a: Vector3 = mi.get_meta("wrist")
	var hl := hands.get_node_or_null("hand_l") as Node3D
	if side == "l" and hl != null:
		hl.position = hl.get_meta("rest") if hand == null or to == null else hand as Vector3
		a = hl.position + (mi.get_meta("wrist_off") as Vector3)
	var rest_len := float(mi.get_meta("len"))
	var y: Vector3 = mi.get_meta("rest_dir")
	var length := rest_len
	if to != null and ((to as Vector3) - a).length() > 0.05:
		y = ((to as Vector3) - a).normalized()
		length = ((to as Vector3) - a).length()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	if x.dot(Vector3.RIGHT) < 0.0:
		x = -x
	mi.transform = Transform3D(Basis(x, y * (length / rest_len), x.cross(y)), a + y * length * 0.5)


## Elbow and left-fist positions in pivot space, from the displayed
## transforms (or the current grip's rest pose).
static func points(hands: Node3D, rest := false) -> Dictionary:
	var out := {}
	if hands == null:
		return out
	for side in ["r", "l"]:
		var arm := hands.get_node_or_null("arm_" + side) as Node3D
		if arm == null:
			continue
		var half := float(arm.get_meta("len")) * 0.5
		out["arm_" + side] = (arm.get_meta("wrist") as Vector3) + (arm.get_meta("rest_dir") as Vector3) * half * 2.0 if rest else arm.position + arm.basis.y * half
	var left := hands.get_node_or_null("hand_l") as Node3D
	if left != null:
		out["hand_l"] = left.get_meta("rest") if rest else left.position
	return out


## A fist: a box leaning with the shaft, and a thumb wrapped over the grip.
static func _fist(parent: Node3D, at: Vector3, sz: Vector3, tilt: float, m: Material) -> void:
	var rot := Vector3(deg_to_rad(tilt), 0, 0)   # radians, as PlayerModel._box takes
	PlayerModel._box(parent, at, sz, m, rot)
	var thumb := Basis.from_euler(rot) * Vector3(-sz.x * 0.45, sz.y * 0.2, -sz.z * 0.35)
	PlayerModel._box(parent, at + thumb, sz * Vector3(0.35, 0.45, 0.45), m, rot)
