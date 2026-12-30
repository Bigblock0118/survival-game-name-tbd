class_name PoleLatheViews
extends RefCounted
## How pole lathes (PoleLathes) are drawn: the bench, poppets and post from
## tools/items/lathe_art.py (DriveViews' shared part meshes "plathe.*"),
## with the spring pole and the foot treadle as their own nodes on their
## pivots. Each stroke made on the work counts up the lathe's "strokes", and
## the treadle is seen to go down and the pole to bend after it, then both
## come back (docs/design/lathes.md). Nothing runs while no stroke plays.
## One per EntityViews; main thread.

const DOWN_S := 0.22   ## the treadle going down
const BACK_S := 0.4    ## the pole pulling it back up
const TREADLE_TURN := 0.22   ## radians the treadle turns down on its back hinge
const POLE_TURN := 0.16      ## radians the pole's tip bends down after the cord

var _pieces := {}   # id -> {"pole": Node3D, "treadle": Node3D, "strokes": int, "yaw": float, "t": float (-1 still)}


static func mesh_for(ev: EntityViews, e: Dictionary, _root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	mi.name = "plathe_frame"
	mi.mesh = DriveViews.part_mesh("plathe.frame")
	mi.rotation.y = float(e.get("yaw", 0.0))
	var pole := _part("plathe_pole", "plathe.pole")
	var treadle := _part("plathe_treadle", "plathe.treadle")
	mi.add_child(pole)
	mi.add_child(treadle)
	(ev.system_view(PoleLatheViews) as PoleLatheViews)._pieces[int(e["id"])] = {"pole": pole, "treadle": treadle, "strokes": int(e.get("strokes", 0)),
		"yaw": float(e.get("yaw", 0.0)), "t": -1.0}
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


static func _part(node_name: String, key: String) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.name = node_name
	p.mesh = DriveViews.part_mesh(key)
	p.position = DriveViews.pivot(key)
	return p


## A changed lathe: true when its node can stay (only its stroke count
## changed); a new stroke starts the treadle going down.
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	var v := ev.system_view(PoleLatheViews) as PoleLatheViews
	var id := int(e["id"])
	if not v._pieces.has(id):
		return false
	var rec: Dictionary = v._pieces[id]
	if not is_equal_approx(float(e.get("yaw", 0.0)), float(rec["yaw"])):
		return false
	var n := int(e.get("strokes", 0))
	if n != int(rec["strokes"]):
		rec["strokes"] = n
		rec["t"] = 0.0
	return true


## How far down the treadle is at `t` seconds into a stroke (0 up, 1 down), or -1 once it is over.
static func pressed(t: float) -> float:
	if t < 0.0 or t >= DOWN_S + BACK_S:
		return -1.0
	if t < DOWN_S:
		return t / DOWN_S
	return 1.0 - (t - DOWN_S) / BACK_S


func process(delta: float, _ents: EntityManager, _cam_pos: Vector3, _has_cam: bool) -> void:
	for id in _pieces:
		var rec: Dictionary = _pieces[id]
		if float(rec["t"]) < 0.0:
			continue
		rec["t"] = float(rec["t"]) + delta
		var k := pressed(float(rec["t"]))
		if k < 0.0:
			rec["t"] = -1.0
			k = 0.0
		var eased := k * k * (3.0 - 2.0 * k)
		if is_instance_valid(rec["treadle"]):
			(rec["treadle"] as Node3D).rotation.x = TREADLE_TURN * eased
		if is_instance_valid(rec["pole"]):
			(rec["pole"] as Node3D).rotation.z = POLE_TURN * eased


func forget(id: int) -> void:
	_pieces.erase(id)


func clear() -> void:
	_pieces.clear()


func is_empty() -> bool:
	return _pieces.is_empty()


static func prewarm() -> void:
	for key in ["plathe.frame", "plathe.pole", "plathe.treadle"]:
		DriveViews.part_mesh(key)
