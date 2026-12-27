class_name LiftViews
extends RefCounted
## How a basket, box or jar carried in both hands looks (Lifting; Block,
## question 95505 (a)): low in front of your own camera, at chest height in
## front of another player's body in co-op, and sitting on the bed of a
## hauler or boat it rides on. It is the container's own placed look (the
## pack model from Block's sheet 16, or the clay jar), no new art. Visual
## only: reads the lifted entity or the hauler's cargo it is given.

const NODE := "lifted"
## Where it sits in front of your own camera (camera space: -Z ahead).
const FIRST_PERSON := Vector3(0.0, -0.62, -0.78)
## Where it sits on another player's body (their model faces +Z).
const ON_BODY := Vector3(0.0, 0.82, 0.42)


## The container's look for item `item_id` (stack `st` for its colour),
## its base at the node's origin.
static func model(st: Dictionary) -> Node3D:
	var item := str(st.get("item", ""))
	var m := BlockTextures.model("item." + item)
	if not m.is_empty():
		var inst := ModelMeshes.instance(str((m["near"] as Array)[0]))
		if inst != null:
			return inst
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var cd := Storage.cdef(item)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = EntityViews.item_color(st)
	if PotModels.has_shape(str(cd.get("shape", ""))):
		mi.mesh = PotModels.mesh(str(cd["shape"]))   # a clay storage jar
	else:
		var md: Array = cd.get("model", [0.25, 0.4])
		var b := BoxMesh.new()
		b.size = Vector3(float(md[0]) * 2.0, float(md[1]), float(md[0]) * 1.4)
		mi.mesh = b
		mi.position.y = float(md[1]) * 0.5
	mi.material_override = mat
	root.add_child(mi)
	return root


## Keep `parent`'s carried look in step with `ent` (a lifted entity, or {}
## for none) at `at` in parent space: built when the item changes, removed
## when nothing is carried.
static func sync(parent: Node3D, ent: Dictionary, at: Vector3) -> void:
	if parent == null:
		return
	var old := parent.get_node_or_null(NODE) as Node3D
	var item := "" if ent.is_empty() else str((ent.get("item", {}) as Dictionary).get("item", ""))
	if old != null and str(old.get_meta("item", "")) == item:
		return
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	if item == "":
		return
	var holder := Node3D.new()
	holder.name = NODE
	holder.set_meta("item", item)
	holder.position = at
	var m := model(ent["item"])
	m.scale = Vector3.ONE * 0.85
	holder.add_child(m)
	parent.add_child(holder)


## The containers riding on hauler or boat entity `e`, on its bed in a
## row along it (Lifting.cargo_of), under its view's root.
static func add_cargo(root: Node3D, e: Dictionary) -> void:
	var cargo := Lifting.cargo_of(e)
	if cargo.is_empty():
		return
	var bed := 0.3 if not Canoes.is_canoe(e) else 0.15
	for i in cargo.size():
		var m := model((cargo[i] as Dictionary)["item"])
		m.position = Vector3(0.0, bed, 0.35 - 0.7 * float(i))
		m.scale = Vector3.ONE * 0.8
		root.add_child(m)
