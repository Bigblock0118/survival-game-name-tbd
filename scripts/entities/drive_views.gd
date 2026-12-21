class_name DriveViews
extends RefCounted
## How shafts, gear boxes, pulleys, rope belts and powered machines
## (DriveTrain, Machines) are drawn: blocky voxel parts from
## tools/items/power_art.py (assets/models/power_models.json), one shared mesh
## per part (VoxelShapes.cached), built behind the loading screen. Kept cheap
## the same way as the mills (MillViews; Block worried about frame cost,
## 2026-12-21):
## - only the moving part of a piece is a node that moves (a shaft, a cog, a
##   pulley's wheel, the cams and stamps, the drum, the jack's whirls), and
##   moving parts cast no shadow;
## - only pieces within SPIN_M of the camera move;
## - a piece's speed comes from its drive network's power (DriveTrain.nets on
##   the replicated entities, so clients see the same), worked out again
##   every RATE_S seconds, not every frame; a machine's from its own "w".
## One per EntityViews; main thread.

const FILE := "res://assets/models/power_models.json"
const META := "survival_power_models"
const SPIN_M := 64.0
const RATE_S := 0.5
## How high a stamp is lifted before it drops, metres.
const STAMP_LIFT := 0.2
## A clutch's lever leans this far (radians) either way, and its sliding
## half stands back this far from the driving half's dogs when thrown out
## (power_art.py's LEVER_TILT and COLLAR_OUT).
const LEVER_TILT := 0.24
const COLLAR_OUT := 0.2

var _pieces := {}   # id -> {"spin": [[Node3D, axis Vector3]], "stems": [Node3D], "rate": float, "phase": float, "kind": String, "type": String, "base_y": float}
var _nets := {}     # DriveTrain.nets cache for the views
var _rate_t := 0.0


static func _parts() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
		var d = JSON.parse_string(f) if f != "" else null
		Engine.set_meta(META, d if d is Dictionary else {})
	return Engine.get_meta(META)


static func has_part(key: String) -> bool:
	return _parts().has(key)


## The shared mesh of part `key` (see power_models.json), or null.
static func part_mesh(key: String) -> Mesh:
	if not has_part(key):
		return null
	return VoxelShapes.cached("power." + key, func() -> Mesh: return _build(key))


static func _build(key: String) -> Mesh:
	var d: Dictionary = _parts()[key]
	var v := float(d.get("v", 0.1))
	var oa: Array = d.get("o", [0, 0, 0])
	var tone := {}
	for c in d.get("c", []):
		var col := Color8(int(c[3]), int(c[4]), int(c[5]))
		tone[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = VoxelItems.seen(col)
	return VoxelItems.grid_mesh(tone, v, Vector3(float(oa[0]), float(oa[1]), float(oa[2])))


static func prewarm() -> void:
	for key in _parts():
		if not String(key).begins_with("_"):
			part_mesh(String(key))


## Where a moving part's pivot sits on its piece.
static func pivot(key: String) -> Vector3:
	var p: Array = (_parts().get("_pivots", {}) as Dictionary).get(key, [0, 0, 0])
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


static func _node(key: String, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = part_mesh(key)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _mover(key: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = key.replace(".", "_")
	n.position = at
	n.add_child(_node(key, false))
	return n


## How fast moving parts turn, radians a second, at `w` watts.
static func rate_of_w(w: float) -> float:
	if w <= 0.0:
		return 0.0
	var c := Mills.cfg()
	var lo := float(c.get("min_spin_rad_s", 0.35))
	var hi := float(c.get("spin_rad_s", 2.2)) * 2.0   # shafts are geared up from the wheel
	return lo + (hi - lo) * sqrt(clampf(w / maxf(1.0, float(c.get("max_w", 2500.0))), 0.0, 1.0))


## Draw piece or machine `e` under `root` (placed at e["pos"]).
func build(e: Dictionary, root: Node3D) -> void:
	var id := int(e["id"])
	var rec := {"spin": [], "stems": [], "rate": 0.0, "phase": 0.0, "kind": str(e.get("kind", "")), "type": str(e["type"])}
	var frame := Node3D.new()
	frame.name = "frame"
	root.add_child(frame)
	if DriveTrain.is_drive(e):
		if str(e.get("axis", "x")) == "z":
			frame.rotation.y = -PI * 0.5   # local X along world Z
		match str(e.get("kind", "")):
			"gear":
				frame.add_child(_node("gear.frame", true))
				var cog := _mover("gear.cog", pivot("gear.cog"))
				frame.add_child(cog)
				rec["spin"].append([cog, Vector3.UP])
			"clutch":
				# Thrown in, the sliding half's dogs sit between the driving
				# half's; thrown out, the lever pulls it back and a gap opens
				# between them (a throw redraws the piece).
				var thrown := DriveTrain.engaged(e)
				frame.add_child(_node("clutch.frame", true))
				var halves := _mover("clutch.rod", pivot("clutch.rod"))
				frame.add_child(halves)
				rec["spin"].append([halves, Vector3.RIGHT])
				var collar := _mover("clutch.collar", pivot("clutch.collar") + (Vector3.ZERO if thrown else Vector3(COLLAR_OUT, 0, 0)))
				frame.add_child(collar)
				rec["spin"].append([collar, Vector3.RIGHT])
				var lever := Node3D.new()
				lever.name = "lever"
				lever.position = pivot("clutch.lever")
				lever.rotation.z = LEVER_TILT if thrown else -LEVER_TILT
				lever.add_child(_node("clutch.lever", true))
				frame.add_child(lever)
			"pulley":
				frame.add_child(_node("bearings", true))
				var wheel := _mover("pulley.wheel", pivot("pulley.wheel"))
				frame.add_child(wheel)
				rec["spin"].append([wheel, Vector3.RIGHT])
				if e.has("belt_stack") and e.has("belt_to"):
					_belt(root, e)
			_:
				frame.add_child(_node("bearings", true))
				var rod := _mover("shaft", pivot("shaft"))
				frame.add_child(rod)
				rec["spin"].append([rod, Vector3.RIGHT])
	else:
		frame.rotation.y = float(e.get("yaw", 0.0)) if str(e.get("kind", "")) == "rope_walk" else (-PI * 0.5 if str(e.get("axis", "x")) == "z" else 0.0)
		match str(e.get("kind", "")):
			"stamp_mill":
				frame.add_child(_node("stamp.frame", true))
				var cams := _mover("stamp.cams", pivot("stamp.cams"))
				frame.add_child(cams)
				rec["spin"].append([cams, Vector3.RIGHT])
				for x in [-0.3, 0.0, 0.3]:
					var st := _mover("stamp.stem", pivot("stamp.stem") + Vector3(x, 0, 0))
					frame.add_child(st)
					rec["stems"].append(st)
				rec["base_y"] = pivot("stamp.stem").y
			"thresher":
				frame.add_child(_node("thresher.case", true))
				var drum := _mover("thresher.drum", pivot("thresher.drum"))
				frame.add_child(drum)
				rec["spin"].append([drum, Vector3.RIGHT])
			"rope_walk":
				frame.add_child(_node("jack.frame", true))
				var wh := _mover("jack.whirls", pivot("jack.whirls"))
				frame.add_child(wh)
				rec["spin"].append([wh, Vector3.BACK])
				var walk := float(e.get("walk", 0.0))
				if walk > 0.0 and not (e.get("load", {}) as Dictionary).is_empty():
					# Strands walked out along the walk while it lays, and the top at their end.
					var lay := minf(walk, float(Machines.lays_at_once(walk)) * float(Machines.cfg("rope_walk").get("rope_m", 4.0)))
					for dx in [-0.05, 0.0, 0.05]:
						var r := _node("rope", true)
						r.position = pivot("jack.whirls") + Vector3(dx, 0, 0.35)
						r.scale = Vector3(1, 1, maxf(0.1, lay - 0.35))
						frame.add_child(r)
					var top := _node("walk.top", true)
					top.position = Vector3(0, 0, lay)
					frame.add_child(top)
		rec["rate"] = rate_of_w(float(e.get("w", 0.0)))
	_pieces[id] = rec
	_rate_t = RATE_S   # work the speeds out again next frame


## The rope belt from a pulley's wheel to the other's: two strands, top and
## bottom of the wheels, one shared rope mesh stretched to length.
func _belt(root: Node3D, e: Dictionary) -> void:
	var here := DriveTrain.belt_wheel(e)
	var there: Vector3 = e["belt_to"]
	var r := 0.3
	for dy in [r, -r]:
		var a := here + Vector3(0, dy, 0)
		var b := there + Vector3(0, dy, 0)
		var len := a.distance_to(b)
		if len < 0.01:
			continue
		var n := _node("rope", true)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var basis := Basis.looking_at(-(b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
		n.transform = Transform3D(basis.scaled(Vector3(1, 1, len)), a - (e["pos"] as Vector3))
		root.add_child(n)


## A changed piece whose node is still right (a machine's power moved): take
## the new speed and keep the node. False when it needs drawing again.
func update(e: Dictionary) -> bool:
	var id := int(e["id"])
	if not _pieces.has(id) or Machines.is_machine(e) and str(e.get("kind", "")) == "rope_walk":
		return false   # a rope walk's strands come and go with its load
	if DriveTrain.is_drive(e):
		return false   # a belt tied or taken off: drawn again
	(_pieces[id] as Dictionary)["rate"] = rate_of_w(float(e.get("w", 0.0)))
	return true


func forget(id: int) -> void:
	_pieces.erase(id)


func clear() -> void:
	_pieces.clear()
	_nets.clear()


func is_empty() -> bool:
	return _pieces.is_empty()


## A shaft's, gear's or machine's look, for EntityViews through the registry
## (Systems, question 1603): built by the EntityViews' own DriveViews.
static func mesh_for(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	(ev.system_view(DriveViews) as DriveViews).build(e, root)
	return null


## A changed machine: true when only its speed changed (update).
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	return (ev.system_view(DriveViews) as DriveViews).update(e)


## Turn the moving parts near the camera; every RATE_S work out each shaft's
## speed from its network's power.
func process(delta: float, ents: EntityManager, cam_pos: Vector3, has_cam: bool) -> void:
	_rate_t += delta
	if _rate_t >= RATE_S and ents != null:
		_rate_t = 0.0
		var n := DriveTrain.nets(ents, _nets)
		for id in _pieces:
			var rec: Dictionary = _pieces[id]
			if rec["type"] != DriveTrain.TYPE or not (n["net_of"] as Dictionary).has(id):
				continue
			var net: Dictionary = (n["nets"] as Array)[int(n["net_of"][id])]
			rec["rate"] = rate_of_w(DriveTrain.power_now(ents, net) if not (net["sources"] as Array).is_empty() else 0.0)
	for id in _pieces:
		var rec: Dictionary = _pieces[id]
		var rate := float(rec["rate"])
		if rate <= 0.0:
			continue
		var spins: Array = rec["spin"]
		if spins.is_empty() or not is_instance_valid(spins[0][0]):
			continue
		var first := spins[0][0] as Node3D
		if has_cam and first.global_position.distance_squared_to(cam_pos) > SPIN_M * SPIN_M:
			continue
		for s in spins:
			(s[0] as Node3D).rotate_object_local(s[1], rate * delta)
		var stems: Array = rec["stems"]
		if not stems.is_empty():
			rec["phase"] = fmod(float(rec["phase"]) + rate * delta, TAU)
			for k in stems.size():
				# Each cam lifts its stamp through part of a half turn, then lets it drop.
				var ph := fmod(float(rec["phase"]) * 2.0 + float(k) * TAU / 3.0, TAU)
				var lift := STAMP_LIFT * (ph / (TAU * 0.8)) if ph < TAU * 0.8 else 0.0
				(stems[k] as Node3D).position.y = float(rec.get("base_y", 0.0)) + lift
