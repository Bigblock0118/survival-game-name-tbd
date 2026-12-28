class_name ChuteViews
extends RefCounted
## How hoppers, chutes and sorting gates (Chutes) are drawn: each its voxel
## model from tools/items/chute_art.py (VoxelItems, one shared mesh per
## kind), turned to the way things leave it; a gate shows the thing it is set
## to on its peg. When a batch slides through a chute ("slid" counted up by
## Chutes.send) a few of the things are drawn sliding down it over SLIDE_S
## (Block, question 100802 (a): batches, a few drawn moving), so a line shows
## it is working without an object per thing. A slide only adds and moves a
## few nodes under the piece's own, and nothing runs while nothing slides.
## One per EntityViews; main thread.

const SLIDE_S := 1.2
const SHOWN := 3
## Where a slide starts and ends on a chute or gate, before turning by its
## yaw (the troughs of chute_art.py: high end at -Z, low end at +Z).
const PATH := {"chute": [Vector3(0, 0.9, -0.45), Vector3(0, 0.5, 0.45)], "gate": [Vector3(0, 0.82, -0.45), Vector3(0, 0.62, 0.45)]}
const ITEM_SCALE := 0.6

var _pieces := {}   # id -> {"root": Node3D, "slid": int, "sort": String, "yaw": float}
var _slides := []   # {"id", "node", "t" (seconds, below 0 waits), "a", "b"}


static func mesh_for(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	var it := Chutes.item_of(e)
	mi.mesh = VoxelItems.mesh(it) if VoxelItems.has_model(it) else null
	mi.rotation.y = float(e.get("yaw", 0.0))
	var sort := str(e.get("sort", ""))
	if Chutes.kind_of(e) == "gate" and sort != "" and VoxelItems.has_model(sort):
		var peg := MeshInstance3D.new()
		peg.name = "peg"
		peg.mesh = VoxelItems.mesh(sort)
		peg.scale = Vector3.ONE * 0.5
		peg.position = Basis(Vector3.UP, float(e.get("yaw", 0.0))) * Vector3(-0.3, 0.72, -0.3)
		root.add_child(peg)
	(ev.system_view(ChuteViews) as ChuteViews)._pieces[int(e["id"])] = {"root": root, "slid": int(e.get("slid", 0)), "sort": sort, "yaw": float(e.get("yaw", 0.0))}
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


## A changed piece: true when its node can stay (only its contents or its
## slide count changed); a new slide starts drawing.
static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	var v := ev.system_view(ChuteViews) as ChuteViews
	var id := int(e["id"])
	if not v._pieces.has(id):
		return false
	var rec: Dictionary = v._pieces[id]
	if str(e.get("sort", "")) != str(rec["sort"]) or not is_equal_approx(float(e.get("yaw", 0.0)), float(rec["yaw"])):
		return false
	var slid := int(e.get("slid", 0))
	if slid != int(rec["slid"]):
		rec["slid"] = slid
		v._slide(id, e, rec)
	return true


func _slide(id: int, e: Dictionary, rec: Dictionary) -> void:
	var item := str(e.get("slid_item", ""))
	var path: Array = PATH.get(Chutes.kind_of(e), [])
	if path.is_empty() or not VoxelItems.has_model(item) or not is_instance_valid(rec["root"]):
		return
	var turn := Basis(Vector3.UP, float(e.get("yaw", 0.0)))
	for k in SHOWN:
		var mi := MeshInstance3D.new()
		mi.mesh = VoxelItems.mesh(item)
		mi.scale = Vector3.ONE * ITEM_SCALE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		(rec["root"] as Node3D).add_child(mi)
		_slides.append({"id": id, "node": mi, "t": -k * SLIDE_S / float(SHOWN + 1), "a": turn * (path[0] as Vector3), "b": turn * (path[1] as Vector3)})


func process(delta: float, _ents: EntityManager, _cam_pos: Vector3, _has_cam: bool) -> void:
	if _slides.is_empty():
		return
	for i in range(_slides.size() - 1, -1, -1):
		var s: Dictionary = _slides[i]
		var mi = s["node"]
		s["t"] = float(s["t"]) + delta
		if not is_instance_valid(mi) or float(s["t"]) >= SLIDE_S:
			if is_instance_valid(mi):
				(mi as Node).queue_free()
			_slides.remove_at(i)
			continue
		if float(s["t"]) < 0.0:
			continue
		(mi as MeshInstance3D).visible = true
		(mi as MeshInstance3D).position = (s["a"] as Vector3).lerp(s["b"], float(s["t"]) / SLIDE_S)


func forget(id: int) -> void:
	_pieces.erase(id)
	for i in range(_slides.size() - 1, -1, -1):
		if int(_slides[i]["id"]) == id:
			_slides.remove_at(i)


func clear() -> void:
	_pieces.clear()
	_slides.clear()


func is_empty() -> bool:
	return _pieces.is_empty() and _slides.is_empty()


static func prewarm() -> void:
	for it in Chutes.ITEMS:
		if VoxelItems.has_model(it):
			VoxelItems.mesh(it)
