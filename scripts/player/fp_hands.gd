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
## fur (PlayerModel.fur_look by the mitts' material), else bare skin.
static func look_of(inv: Dictionary) -> Array:
	var worn: Array = inv.get("worn", [])
	var i := Inventory.WORN_SLOTS.find("gloves")
	if i >= 0 and i < worn.size() and worn[i] is Dictionary and str(worn[i].get("item", "")) == "fur_mitts":
		var mats := Clothing.worn_materials(inv)
		return PlayerModel.fur_look(str(mats.get("gloves", "")), PlayerModel.FUR_HARE)
	return PlayerModel.SKIN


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
	PlayerModel._strap(root, right + wrist_off, elbow, w, w, m)
	if lay["left"] != null:
		var left: Vector3 = lay["left"]
		_fist(root, left, fist, tilt, m)
		PlayerModel._strap(root, left + Vector3(-wrist_off.x, wrist_off.y, wrist_off.z), lay["left_elbow"], w, w, m)
	for mi in root.get_children():
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A fist: a box leaning with the shaft, and a thumb wrapped over the grip.
static func _fist(parent: Node3D, at: Vector3, sz: Vector3, tilt: float, m: Material) -> void:
	var rot := Vector3(deg_to_rad(tilt), 0, 0)   # radians, as PlayerModel._box takes
	PlayerModel._box(parent, at, sz, m, rot)
	var thumb := Basis.from_euler(rot) * Vector3(-sz.x * 0.45, sz.y * 0.2, -sz.z * 0.35)
	PlayerModel._box(parent, at + thumb, sz * Vector3(0.35, 0.45, 0.45), m, rot)
