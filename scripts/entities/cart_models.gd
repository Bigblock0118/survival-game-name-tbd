class_name CartModels
## How an ox cart is drawn (Draft, `docs/design/draft-animals.md`): its bed
## with two shafts forward (+Z), its axle, and the wheels put on so far, from
## assets/models/cart_models.json (tools/items/cart_art.py). The wheels are
## their own nodes ("wheel_l", "wheel_r"), so a view can roll them.

const FILE := "res://assets/models/cart_models.json"
const META := "survival_cart_models"
## cart_art.py's WHEEL_R and WHEEL_X, metres.
const WHEEL_R := 0.55
const WHEEL_X := 0.72
const FLOOR_Y := 0.75
## How far it tips forward until its shafts rest on the ground, radians.
const REST_TILT := 0.35


static func _parts() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
		var d = JSON.parse_string(f) if f != "" else null
		Engine.set_meta(META, d if d is Dictionary else {})
	return Engine.get_meta(META)


## The shared mesh of part `key` ("cart.bed", "cart.axle", "cart.wheel").
static func part(key: String) -> MeshInstance3D:
	return VoxelShapes.cached_node(key, _build.bind(key))


static func _build(key: String) -> Mesh:
	var d: Dictionary = _parts().get(key, {})
	var oa: Array = d.get("o", [0, 0, 0])
	var tone := {}
	for c in d.get("c", []):
		tone[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = VoxelItems.seen(Color8(int(c[3]), int(c[4]), int(c[5])))
	return VoxelItems.grid_mesh(tone, float(d.get("v", 0.05)), Vector3(float(oa[0]), float(oa[1]), float(oa[2])), false, "", true, 0.0, ModelWear.USED)


## The cart with `wheels` (0 to 2) on, everything under a "body" node: level
## between the ox's shafts (`hitched`), resting on its shafts' ends without
## one, tipped onto its axle's end with one wheel, flat on the ground with none.
static func build(wheels: int, hitched: bool) -> Node3D:
	var root := CartRoll.new()
	var body := Node3D.new()
	body.name = "body"
	root.add_child(body)
	body.add_child(part("cart.bed"))
	var ax := part("cart.axle")
	ax.position.y = WHEEL_R
	body.add_child(ax)
	for n in clampi(wheels, 0, 2):
		var w := part("cart.wheel")
		w.name = "wheel_r" if n == 0 else "wheel_l"
		w.position = Vector3(WHEEL_X if n == 0 else -WHEEL_X, WHEEL_R, 0)
		if n == 1:
			w.rotation.y = PI
		body.add_child(w)
		root.wheels.append(w)
	if wheels <= 0:
		body.position.y = -(WHEEL_R - 0.1)
	elif wheels == 1:
		body.rotation.z = 0.38
		body.position.y = -0.27
	elif not hitched:
		body.rotation.x = REST_TILT   # about the axle, not the ground under it
		body.position = Vector3(0, WHEEL_R, 0) - body.basis * Vector3(0, WHEEL_R, 0)
	return root


## Cart entity `e` as placed: its wheels, its load as a covered heap, and the
## baskets and boxes set on it two by two.
static func node(e: Dictionary) -> Node3D:
	var root := build(Carts.wheels_of(e).size(), e.has("ox"))
	var body := root.get_node("body") as Node3D
	var top := FLOOR_Y + 0.05
	if Storage.used(e) > 0:
		var heap := VoxelShapes.cached_node("hauler.heap", HaulerMeshes._heap_mesh)
		heap.position = Vector3(0, top, 0)
		heap.scale = Vector3(1.25, 0.9, 1.45)
		body.add_child(heap)
		top += 0.26
	var cargo := Lifting.cargo_of(e)
	for i in cargo.size():
		var m := LiftViews.model((cargo[i] as Dictionary)["item"])
		m.scale = Vector3.ONE * 0.75
		m.position = Vector3(-0.25 if i % 2 == 0 else 0.25, top, 0.42 if i < 2 else -0.42)
		body.add_child(m)
	return root
