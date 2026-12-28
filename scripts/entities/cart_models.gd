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
const FLOOR_Y := 0.8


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
	return VoxelItems.grid_mesh(tone, float(d.get("v", 0.05)), Vector3(float(oa[0]), float(oa[1]), float(oa[2])))


## The cart with `wheels` (0 to 2) on. With one or none it rests on its axle
## on that side, the bed low.
static func build(wheels: int) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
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
	if wheels <= 0:
		body.position.y = -(WHEEL_R - 0.1)
	elif wheels == 1:
		body.rotation.z = 0.38
		body.position.y = -0.27
	return root
