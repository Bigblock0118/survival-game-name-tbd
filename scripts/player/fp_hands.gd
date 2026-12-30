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
	var elbow := _v(oc.get("elbow"), Vector3(-0.13, -0.34, 0.42))
	_limb(root, root, "l", at, at, elbow, fist, float(c.get("arm_w", 0.085)), m, -1.0)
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
		# A tool held at another tilt has its own numbers in "tools".
		var tc: Dictionary = (lc.get("tools", {}) as Dictionary).get(item_id, {})
		var g := float(tc.get("grip_m", lc.get("grip_m", 0.24)))
		var a := deg_to_rad(float(tc.get("tilt", c.get("tilt", -35.0))))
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
	var w := float(c.get("arm_w", 0.085))
	var right: Vector3 = lay["right"]
	var elbow := _v(c.get("elbow"), Vector3(0.13, -0.34, 0.42))
	_limb(root, root, "r", right, right, elbow, fist, w, m, 1.0)
	if lay["left"] != null and left_free:
		var left: Vector3 = lay["left"]
		# The left fist sits in its own node, so a baked motion can move it off
		# the shaft to where the motion pack puts the left hand.
		var hl := Node3D.new()
		hl.name = "hand_l"
		hl.position = left
		hl.set_meta("rest", left)
		root.add_child(hl)
		_limb(hl, root, "l", Vector3.ZERO, left, lay["left_elbow"], fist, w, m, -1.0)
		for mi in hl.get_children():
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in root.get_children():
		if mi is GeometryInstance3D:
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A hand at the end of its forearm, the way other blocky games draw a
## first-person arm (Block, 2026-12-27: "the hand and arm should connect more
## realistically", "use othe blocky art style games as reference"): the fist
## is the forearm's end, turned with it and a little wider, so hand and arm
## read as one straight limb and a swing moves the elbow, not the wrist.
## fist_parent holds the fist (the left one's own node), arm_parent the
## forearm; at is the fist's centre in fist_parent, at_arm the same point in
## arm_parent; elbow is where the forearm runs to (arm_parent's space).
static func _limb(fist_parent: Node3D, arm_parent: Node3D, s: String, at: Vector3, at_arm: Vector3, elbow: Vector3, sz: Vector3, w: float, m: Material, side: float) -> void:
	var dir := (elbow - at_arm).normalized()
	_fist(fist_parent, s, at, sz, m, side)
	_turn_fist(fist_parent, s, -dir)
	var off := dir * sz.y * 0.5
	_arm(arm_parent, "arm_" + s, at_arm + off, elbow, w, m)
	var mi := arm_parent.get_node("arm_" + s) as Node3D
	mi.set_meta("wrist_off", off)
	mi.set_meta("hand_half", sz.y * 0.5)
	mi.set_meta("hand_at", at_arm)


## A forearm from the wrist to the elbow, named so a baked motion can turn it
## (aim) about the wrist; it keeps its rest direction and length as meta.
## Its box starts "sink_m" back inside the fist, so no end face or gap shows
## at the wrist; "wrist" and "len" stay the wrist-to-elbow line the motions aim.
static func _arm(parent: Node3D, n: String, wrist: Vector3, elbow: Vector3, w: float, m: Material) -> void:
	var dir := (elbow - wrist).normalized()
	var sink := sink_m()
	var past := past_m()
	var from := wrist - dir * sink
	var to := elbow + dir * past
	# A little thicker toward the elbow (the box's top), as on the body.
	var mi := PlayerModel.merged(parent, n, [[Vector3.ZERO, Vector3(w * 1.14, from.distance_to(to), w * 1.14), 0.84]], m)
	mi.position = (from + to) * 0.5
	mi.set_meta("wrist", wrist)
	mi.set_meta("len", wrist.distance_to(elbow))
	mi.set_meta("box_len", wrist.distance_to(elbow) + sink + past)
	mi.set_meta("past", past)
	mi.set_meta("rest_dir", dir)
	mi.transform = Transform3D(_arm_basis(dir), mi.position)


## A limb's turn: y along it, x kept as near right as it can be, so the
## forearm's side faces run on from the fist's instead of rolling.
static func _arm_basis(y: Vector3) -> Basis:
	var x := Vector3.RIGHT - y * y.dot(Vector3.RIGHT)
	if x.length() < 0.1:
		x = y.cross(Vector3.FORWARD)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## How far a forearm's box reaches back into its fist past the wrist, m.
static func sink_m() -> float:
	return clampf(float(cfg().get("sink_m", 0.04)), 0.0, 0.1)


## How far a forearm's box runs on past the elbow, m, so it always leaves
## the view instead of ending in a block end on screen, as other blocky
## games draw the arm.
static func past_m() -> float:
	return clampf(float(cfg().get("past_m", 0.3)), 0.0, 1.0)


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
	var at: Vector3 = mi.get_meta("hand_at")
	var fist_parent: Node3D = hands
	var hl := hands.get_node_or_null("hand_l") as Node3D
	if side == "l" and hl != null:
		hl.position = hl.get_meta("rest") if hand == null or to == null else hand as Vector3
		at = hl.position
		fist_parent = hl
	var hy := float(mi.get_meta("hand_half"))
	var rest_len := float(mi.get_meta("len"))
	var y: Vector3 = mi.get_meta("rest_dir")
	var length := rest_len
	if to != null and ((to as Vector3) - at).length() > hy + 0.05:
		# The fist turns with the forearm: the wrist sits on the line from
		# the fist's centre to the elbow.
		y = ((to as Vector3) - at).normalized()
		length = ((to as Vector3) - at).length() - hy
	var a := at + y * hy
	var past := float(mi.get_meta("past"))
	var sink := float(mi.get_meta("box_len")) - rest_len - past
	var box := length + sink + past
	var b := _arm_basis(y)
	mi.transform = Transform3D(Basis(b.x, b.y * (box / float(mi.get_meta("box_len"))), b.z), a - y * sink + y * box * 0.5)
	_turn_fist(fist_parent, side, -y)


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
		out["arm_" + side] = (arm.get_meta("wrist") as Vector3) + (arm.get_meta("rest_dir") as Vector3) * float(arm.get_meta("len")) if rest else arm.position + arm.basis.y * half - arm.basis.y.normalized() * float(arm.get_meta("past"))
	var left := hands.get_node_or_null("hand_l") as Node3D
	if left != null:
		out["hand_l"] = left.get_meta("rest") if rest else left.position
	return out


## A fist: the back of the hand with four closed fingers at its far end and
## a thumb wrapped over the grip, named so it can turn with its forearm
## (_turn_fist). It fills the box sz. side: 1 for the right fist (thumb on
## its left), -1 for the left.
static func _fist(parent: Node3D, s: String, at: Vector3, sz: Vector3, m: Material, side := 1.0) -> void:
	var boxes: Array = [
		[Vector3(0, -0.17 * sz.y, 0), Vector3(sz.x, sz.y * 0.66, sz.z), 0.9],
		[Vector3(0, 0.3 * sz.y, 0), Vector3(sz.x * 0.94, sz.y * 0.3, sz.z * 0.9), 1.0, 0.55],   # the dark between the fingers
	]
	for i in 4:
		var k := 3 - i if side > 0.0 else i   # the little finger is on the outside
		var h: float = sz.y * [0.34, 0.34, 0.325, 0.29][3 - k]
		boxes.append([Vector3((float(i) - 1.5) * sz.x * 0.25, 0.16 * sz.y + h * 0.5, 0), Vector3(sz.x * 0.225, h, sz.z), 1.0, 0.97])
	var f := PlayerModel.merged(parent, "fist_" + s, boxes, m)
	f.position = at
	f.set_meta("at", at)
	var th := PlayerModel._box(parent, at, sz * Vector3(0.35, 0.45, 0.45), m)
	th.name = "thumb_" + s
	th.set_meta("off", Vector3(-sz.x * 0.45 * side, sz.y * 0.2, -sz.z * 0.35))


## Turns a fist and its thumb so the fist's up runs along `up` (from the
## elbow through the wrist), its sides square with the forearm's.
static func _turn_fist(parent: Node3D, s: String, up: Vector3) -> void:
	var f := parent.get_node_or_null("fist_" + s) as Node3D
	var th := parent.get_node_or_null("thumb_" + s) as Node3D
	if f == null or th == null:
		return
	var b := _arm_basis(up.normalized())
	var at: Vector3 = f.get_meta("at")
	f.transform = Transform3D(b, at)
	th.transform = Transform3D(b, at + b * (th.get_meta("off") as Vector3))
