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


## How big an item without a held model is drawn in a hand (its voxel item
## model's longest side, m).
static func item_size() -> float:
	return float(cfg().get("item_m", 0.13))


## How long a long thin item without a held model (a haft, a pole) is drawn
## in a hand, and how far it is turned up toward the eye otherwise (degrees).
static func long_size() -> float:
	return float(cfg().get("long_m", 0.34))


static func face_deg() -> float:
	return float(cfg().get("face_deg", 50.0))


## A held item without a held model, in a hand (HeldModels.in_hand).
static func item_model(item_id: String) -> Node3D:
	return HeldModels.in_hand(item_id, item_size(), long_size(), float(cfg().get("tilt", -35.0)), face_deg())


## The numbers for bringing both hands together to join parts in them
## (data/motions.json "fp_join").
static func join_cfg() -> Dictionary:
	return GameData.motions().get("fp_join", {})


## A left fist and forearm under the off-hand's model (parent), holding what
## the off-hand holds: the right hand's grip mirrored (fp_hands "off").
static func build_off(parent: Node3D, look: Array, mat: Callable) -> Node3D:
	var c := cfg()
	var oc: Dictionary = c.get("off", {})
	var root := Node3D.new()
	root.name = "FpHandsOff"
	parent.add_child(root)
	var m: Material = mat.call(look)
	var fist := _v(c.get("fist"), Vector3(0.09, 0.1, 0.085))
	var at := _v(oc.get("at"), Vector3(0.0, -0.06, 0.02))
	var wo := _v(c.get("wrist"), Vector3(0.012, -0.055, 0.05)) - _v(c.get("at"), Vector3.ZERO)
	var elbow := _v(oc.get("elbow"), Vector3(-0.13, -0.34, 0.42))
	_fist(root, at, fist, float(c.get("tilt", -35.0)), m, -1.0)
	_arm(root, "arm_l", at + Vector3(-wo.x, wo.y, wo.z), elbow, float(c.get("arm_w", 0.085)), m)
	for mi in root.get_children():
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## How much of the tool pivot's move the elbows follow during a motion
## (0 = elbows stay put, 1 = they move with the hand); they never turn with it.
static func shoulder_follow() -> float:
	return clampf(float(cfg().get("shoulder_follow", 0.5)), 0.0, 1.0)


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
## left_free: false while the off-hand holds something, so a two-handed
## tool's left hand isn't drawn on its shaft as well.
static func build(parent: Node3D, item_id: String, look: Array, mat: Callable, left_free := true) -> Node3D:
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
	if lay["left"] != null and left_free:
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
## Its box starts "sink_m" back inside the fist, so no end face or gap shows
## at the wrist from any side (Block, 2026-12-27: gaps circled on the promo
## stills); "wrist" and "len" stay the wrist-to-elbow line the motions aim.
static func _arm(parent: Node3D, n: String, wrist: Vector3, elbow: Vector3, w: float, m: Material) -> void:
	var dir := (elbow - wrist).normalized()
	var sink := sink_m()
	var mi := PlayerModel._strap(parent, wrist - dir * sink, elbow, w, w, m)
	mi.name = n
	mi.set_meta("wrist", wrist)
	mi.set_meta("len", wrist.distance_to(elbow))
	mi.set_meta("box_len", wrist.distance_to(elbow) + sink)
	mi.set_meta("rest_dir", dir)
	mi.transform = Transform3D(_arm_basis(dir), mi.position)
	# The wrist: a short block turned halfway between the fist and the
	# forearm, so the bend steps down in two small turns instead of one
	# sharp corner (Block, 2026-12-27: "smoothed out more").
	var wb := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var wsz := _v(cfg().get("wrist_box"), Vector3(0.98, 0.05, 0.98))
	bm.size = Vector3(w * wsz.x, wsz.y, w * wsz.z)
	wb.mesh = bm
	wb.material_override = m
	wb.name = n.replace("arm", "wrist")
	parent.add_child(wb)
	_place_wrist(wb, wrist, dir)


## A forearm's turn: y along it, x kept as near the fist's x (right) as it
## can be, so its side faces run on from the fist's instead of rolling.
static func _arm_basis(y: Vector3) -> Basis:
	var x := Vector3.RIGHT - y * y.dot(Vector3.RIGHT)
	if x.length() < 0.1:
		x = y.cross(Vector3.FORWARD)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Puts a wrist block at the wrist, turned halfway between the fist (its
## tilt) and the forearm running toward `dir`.
static func _place_wrist(wb: Node3D, wrist: Vector3, dir: Vector3) -> void:
	var fist := Quaternion(Basis.from_euler(Vector3(deg_to_rad(float(cfg().get("tilt", -35.0))), 0, 0)))
	var up := -dir
	var ab := _arm_basis(up)
	var q := fist.slerp(Quaternion(ab.orthonormalized()), 0.5)
	wb.transform = Transform3D(Basis(q), wrist - up * float(cfg().get("wrist_drop_m", 0.018)))


## How far a forearm's box reaches back into its fist past the wrist, m.
static func sink_m() -> float:
	return clampf(float(cfg().get("sink_m", 0.04)), 0.0, 0.1)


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
	var sink := float(mi.get_meta("box_len")) - rest_len
	var box := length + sink
	var b := _arm_basis(y)
	mi.transform = Transform3D(Basis(b.x, b.y * (box / (rest_len + sink)), b.z), a - y * sink + y * box * 0.5)
	var wb := hands.get_node_or_null("wrist_" + side) as Node3D
	if wb != null:
		_place_wrist(wb, a, y)


## Where a forearm ("r" or "l") of the hands built by build() starts, in the
## tool pivot's space; hand (left only, pivot space) is where the left fist
## is put, null for its rest on the shaft. null when that arm isn't drawn.
static func wrist_of(hands: Node3D, side: String, hand = null) -> Variant:
	var mi := hands.get_node_or_null("arm_" + side) as Node3D
	if mi == null:
		return null
	if side == "l" and hands.get_node_or_null("hand_l") != null:
		var hl := hands.get_node("hand_l") as Node3D
		var at: Vector3 = hl.get_meta("rest") if hand == null else hand as Vector3
		return at + (mi.get_meta("wrist_off") as Vector3)
	return mi.get_meta("wrist")


## An elbow point (in the tool root's space, root: the tool root's place
## under the camera) kept where the forearm reads as joined to the fist from
## the eye: at least fp_hands "view" "front_m" in front of the camera and
## "drop_m" below the wrist (in the same space). A baked swing that lifts the
## elbow beside the head otherwise points the forearm at the camera, where
## it shows end on as a loose block beside the fist (Block, 2026-12-27).
static func in_view(elbow: Vector3, wrist: Vector3, root: Vector3) -> Vector3:
	var vc: Dictionary = cfg().get("view", {})
	var front := float(vc.get("front_m", 0.1))
	var drop := float(vc.get("drop_m", 0.1))
	var e := elbow + root   # camera space: the tool root isn't turned
	e.z = minf(e.z, -front)
	e.y = minf(e.y, wrist.y + root.y - drop)
	return e - root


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
		var half := float(arm.get_meta("box_len")) * 0.5
		out["arm_" + side] = (arm.get_meta("wrist") as Vector3) + (arm.get_meta("rest_dir") as Vector3) * float(arm.get_meta("len")) if rest else arm.position + arm.basis.y * half
	var left := hands.get_node_or_null("hand_l") as Node3D
	if left != null:
		out["hand_l"] = left.get_meta("rest") if rest else left.position
	return out


## A fist: a box leaning with the shaft, and a thumb wrapped over the grip.
## side: 1 for the right fist (thumb on its left), -1 for the left.
static func _fist(parent: Node3D, at: Vector3, sz: Vector3, tilt: float, m: Material, side := 1.0) -> void:
	var rot := Vector3(deg_to_rad(tilt), 0, 0)   # radians, as PlayerModel._box takes
	PlayerModel._box(parent, at, sz, m, rot)
	var thumb := Basis.from_euler(rot) * Vector3(-sz.x * 0.45 * side, sz.y * 0.2, -sz.z * 0.35)
	PlayerModel._box(parent, at + thumb, sz * Vector3(0.35, 0.45, 0.45), m, rot)
