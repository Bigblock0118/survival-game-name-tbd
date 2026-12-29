class_name MillViews
extends RefCounted
## How waterwheel mills and windmills (Mills) are drawn: blocky voxel parts
## from tools/items/mill_art.py (assets/models/mill_models.json), one shared
## mesh per part, and a wheel or sails that turn as fast as the power at
## them (Block worried about frame cost, 2026-12-21):
## - Each part is one mesh with one material, built once and shared by every
##   mill (VoxelShapes.cached), so a mill is three or four draw calls.
## - Only the turning part moves, turned by the graphics card (SpinParts),
##   no mesh rebuilt and no node moved each frame. Turning parts cast no
##   shadows (a moving shadow redraws the shadow map); the still house, post
##   and body do.
## - A power change from the authority (e["w"], every few seconds at most)
##   only sets the speed: the node is kept (EntityViews asks `update` first).
## One per EntityViews; main thread.

const FILE := "res://assets/models/mill_models.json"
## The big water mill's overshot wheel (tools/items/water_mill_art.py; OvershotViews).
const FILES_PARTS := ["res://assets/models/mill_models_overshot.json"]
const META := "survival_mill_models"
## How fast a windmill's body swings round to a new wind, radians a second.
const SWING_RAD_S := 0.6

var _mills := {}   # id -> {"spin": SpinParts state, "rate": float, "dir": float, "buck": Node3D or null, "yaw": float, "kind": String}
var _epoch := 0.0   # SpinParts.epoch() the turning parts are anchored to


static func _parts() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
		var d = JSON.parse_string(f) if f != "" else null
		var out: Dictionary = d if d is Dictionary else {}
		for fp: String in FILES_PARTS:
			var f2 := FileAccess.get_file_as_string(fp) if FileAccess.file_exists(fp) else ""
			var d2 = JSON.parse_string(f2) if f2 != "" else null
			if d2 is Dictionary:
				for k in d2:
					if not String(k).begins_with("_"):
						out[k] = d2[k]
		Engine.set_meta(META, out)
	return Engine.get_meta(META)


static func has_part(key: String) -> bool:
	return _parts().has(key)


## The shared mesh of part `key` ("water.house", "water.wheel", "wind.trestle",
## "wind.buck", "wind.sails"), in the tone VoxelShapes gives placed pieces;
## null when the file lacks it.
static func part_mesh(key: String) -> Mesh:
	if not has_part(key):
		return null
	return VoxelShapes.cached("mill." + key, func() -> Mesh: return _build(key))


static func _build(key: String) -> Mesh:
	var d: Dictionary = _parts()[key]
	var v := float(d.get("v", 0.1))
	var oa: Array = d.get("o", [0, 0, 0])
	var tone := {}
	for c in d.get("c", []):
		var col := Color8(int(c[3]), int(c[4]), int(c[5]))
		tone[Vector3i(int(c[0]), int(c[1]), int(c[2]))] = VoxelItems.seen(col)
	return VoxelItems.grid_mesh(tone, v, Vector3(float(oa[0]), float(oa[1]), float(oa[2])), false, "", true, 0.0, ModelWear.USED)


## Build every part ahead, behind the loading screen (EntityViews.prewarm_models).
static func prewarm() -> void:
	for key in _parts():
		if not String(key).begins_with("_"):
			part_mesh(String(key))


static func part_node(key: String, shadow: bool) -> MeshInstance3D:
	return _part_node(key, shadow)


static func _part_node(key: String, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = part_mesh(key)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How fast the wheel or sails turn, radians a second, at the power in e["w"].
static func rate_of(e: Dictionary) -> float:
	var u := Mills.usable_w(float(e.get("w", 0.0)))
	if u <= 0.0:
		return 0.0
	var c := Mills.cfg()
	var lo := float(c.get("min_spin_rad_s", 0.35))
	var hi := float(c.get("spin_rad_s", 2.2))
	var rate := lo + (hi - lo) * sqrt(clampf(u / maxf(1.0, float(c.get("max_w", 2500.0))), 0.0, 1.0))
	if OvershotWheels.is_overshot(e):
		# The big wheel's rim goes no faster than a small wheel's: it turns slower.
		rate *= float((c.get("water", {}) as Dictionary).get("radius_m", 1.2)) / float(OvershotWheels.cfg().get("radius_m", 2.0))
	return rate


## Draw mill `e` under `root` (placed at e["pos"]).
func build(e: Dictionary, root: Node3D) -> void:
	var id := int(e["id"])
	var yaw := float(e.get("yaw", 0.0))
	var rec := {"rate": rate_of(e), "dir": 1.0, "buck": null, "yaw": yaw, "kind": str(e.get("kind", ""))}
	if OvershotWheels.is_overshot(e):
		rec["spin"] = OvershotViews.build(e, root)
	elif str(e.get("kind", "")) == "wind":
		root.add_child(_part_node("wind.trestle", true))
		var buck := Node3D.new()
		buck.name = "buck"
		buck.rotation.y = yaw
		buck.add_child(_part_node("wind.buck", true))
		var hub: Array = (_parts().get("wind.sails", {}) as Dictionary).get("hub", [0.0, 4.2, 1.05])
		var sails := Node3D.new()
		sails.name = "sails"
		sails.position = Vector3(float(hub[0]), float(hub[1]), float(hub[2]))
		rec["spin"] = SpinParts.part("wind.sails", part_mesh("wind.sails"), Vector3.BACK)
		sails.add_child(rec["spin"]["node"])
		buck.add_child(sails)
		root.add_child(buck)
		rec["buck"] = buck
	else:
		var frame := Node3D.new()
		frame.name = "frame"
		frame.rotation.y = yaw
		frame.add_child(_part_node("water.house", true))
		var wheel := Node3D.new()
		wheel.name = "wheel"
		var hub_v: Vector3 = e.get("hub", (e["pos"] as Vector3) + Vector3(0, 0.7, 1.0))
		var rel: Vector3 = hub_v - (e["pos"] as Vector3)
		var out := Vector2(rel.x, rel.z).length()
		wheel.position = Vector3(0.0, rel.y, out)
		rec["spin"] = SpinParts.part("water.wheel", part_mesh("water.wheel"), Vector3.BACK)
		wheel.add_child(rec["spin"]["node"])
		frame.add_child(wheel)
		if out > 1.05 and has_part("water.shaft"):
			# A wheel set past a shallow edge: more axle out to it.
			var shaft := _part_node("water.shaft", true)
			shaft.position = Vector3(0.0, rel.y, 0.4)
			shaft.scale = Vector3(1.0, 1.0, maxf(0.1, out - 1.4))
			frame.add_child(shaft)
		root.add_child(frame)
		rec["dir"] = float(e.get("spin", 1))
	SpinParts.set_rate(rec["spin"], float(rec["rate"]) * float(rec["dir"]))
	_mills[id] = rec


## A changed mill whose node is still right: take its new speed and facing
## and keep the node. False when it needs drawing again.
func update(e: Dictionary) -> bool:
	var id := int(e["id"])
	if not _mills.has(id):
		return false
	var rec: Dictionary = _mills[id]
	if str(rec["kind"]) != str(e.get("kind", "")) or not is_instance_valid(rec["spin"]["node"]):
		return false
	var rate := rate_of(e)
	if not is_equal_approx(rate, float(rec["rate"])):
		rec["rate"] = rate
		SpinParts.set_rate(rec["spin"], rate * float(rec["dir"]))
	rec["yaw"] = float(e.get("yaw", 0.0))
	return true


func forget(id: int) -> void:
	_mills.erase(id)


func clear() -> void:
	_mills.clear()


func is_empty() -> bool:
	return _mills.is_empty()


## The mill's look, for EntityViews through the registry (Systems,
## question 1603): built by the EntityViews' own MillViews.
static func mesh_for(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	(ev.system_view(MillViews) as MillViews).build(e, root)
	return null


## A changed mill: true when only its speed and swing changed (update).
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	return (ev.system_view(MillViews) as MillViews).update(e)


## Swing windmills round to the wind (the graphics card turns the wheels
## and sails, from the shader clock set here first). Every system view
## takes the same arguments.
func process(delta: float, _ents: EntityManager, _cam_pos: Vector3, _has_cam: bool) -> void:
	SpinParts.tick()   # the shader clock the turning parts go by
	var ep := SpinParts.epoch()
	var rebase := ep != _epoch
	_epoch = ep
	for id in _mills:
		var rec: Dictionary = _mills[id]
		if rebase:
			SpinParts.rebase(rec["spin"])
		var buck = rec["buck"]
		if buck != null and is_instance_valid(buck):
			var b := buck as Node3D
			var to := float(rec["yaw"])
			if not is_equal_approx(b.rotation.y, to):
				var d := angle_difference(b.rotation.y, to)
				b.rotation.y += clampf(d, -SWING_RAD_S * delta, SWING_RAD_S * delta)
