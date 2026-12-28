class_name TinTroughMesh
extends RefCounted
## The look of the tinners' washing trough (TinTroughs; sketch approved by
## Block, 2026-12-28): four lengths of plank trough on pairs of posts driven
## into the stream bed, stick riffles across its floor. As found, its wood is
## grey, boards are gone (as many as `gaps`, the same ones each time) and
## gravel fills it and has banked up against its middle; each load dug out and
## each plank laid shows.

const BAYS := 4
const HIGH_MID := TinTroughs.HIGH * 0.5
## The boards that can be gone, in the order planks close them: [bay, part],
## part 0 the floor, -1 and 1 the sides.
const GONE := [[1, 0], [2, -1], [1, 1], [3, 1], [0, -1], [2, 0]]


static func build(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	var f: Array = e.get("facing", [0.0, 1.0])
	root.rotation.y = atan2(float(f[0]), float(f[1]))
	var silt := int(e.get("silt", 0))
	var gaps := int(e.get("gaps", 0))
	var full := maxi(1, int(TinTroughs.cfg().get("silt", 8)))
	var old := ev._surf("surface.wood", Color(0.42, 0.4, 0.36), Color(0.5, 0.52, 0.54))
	var fresh := ev._surf("surface.wood", Color(0.62, 0.5, 0.34), Color(0.95, 0.9, 0.82))
	var bark := ev._surf("bark.alder", Color(0.34, 0.31, 0.27), Color(0.9, 0.88, 0.85), 2.0)
	var stones := ev._surf("surface.stone", Color(0.5, 0.48, 0.44), Color(0.66, 0.66, 0.6))
	var bay := TinTroughs.LENGTH / float(BAYS)
	var w := TinTroughs.WIDTH
	var gone := {}
	for i in mini(gaps, GONE.size()):
		gone["%d,%d" % GONE[i]] = true
	var laid := {}
	for i in range(gaps, mini(int(TinTroughs.cfg().get("gaps", 4)), GONE.size())):
		laid["%d,%d" % GONE[i]] = true
	for k in BAYS:
		var z := (float(k) - float(BAYS - 1) * 0.5) * bay
		for part in [0, -1, 1]:
			var key := "%d,%d" % [k, part]
			if gone.has(key):
				continue
			var m := fresh if laid.has(key) else old
			if part == 0:
				_box(root, m, Vector3(0, 0.03, z), Vector3(w - 0.08, 0.06, bay))
			else:
				_box(root, m, Vector3(float(part) * (w * 0.5 - 0.03), HIGH_MID, z), Vector3(0.06, TinTroughs.HIGH, bay))
		if not gone.has("%d,0" % k):
			_box(root, bark, Vector3(0, 0.09, z), Vector3(w - 0.12, 0.06, 0.06))
	# Posts down to the bed, a pair at each joint.
	var legs := clampf(float(e.get("legs", 0.6)), 0.2, 2.5)
	for k in BAYS + 1:
		var z := clampf((float(k) - float(BAYS) * 0.5) * bay, -TinTroughs.LENGTH * 0.5 + 0.08, TinTroughs.LENGTH * 0.5 - 0.08)
		for side in [-1.0, 1.0]:
			_box(root, bark, Vector3(float(side) * (w * 0.5 + 0.06), (TinTroughs.HIGH + 0.06 - legs) * 0.5, z), Vector3(0.12, TinTroughs.HIGH + 0.06 + legs, 0.12))
	if silt > 0:
		# Gravel in every bay, gone from the head down as it is dug out, and a
		# bank of it against the broken middle until half is out.
		var left := float(silt) / float(full)
		for k in BAYS:
			var part := clampf(left * float(BAYS) - float(BAYS - 1 - k), 0.0, 1.0)
			if part <= 0.0:
				continue
			var h := 0.1 + 0.26 * part
			_box(root, stones, Vector3(0, 0.06 + h * 0.5, (float(k) - float(BAYS - 1) * 0.5) * bay), Vector3(w - 0.14, h, bay))
		if left > 0.5:
			_box(root, stones, Vector3(w * 0.5 + 0.3, 0.02, 0.35), Vector3(0.6, 0.36, 1.5))
			_box(root, stones, Vector3(w * 0.5 + 0.2, 0.26, 0.25), Vector3(0.4, 0.14, 0.9))
	elif Sluices.waiting(e) > 0:
		# What is waiting to wash, heaped at the head.
		var share := clampf(float(Sluices.waiting(e)) / float(maxi(1, int(TinTroughs.cfg().get("max_loads", 40)))), 0.05, 1.0)
		var ore := int(e.get("ore_loads", 0)) > 0
		var m := ev._surf("surface.stone", Color(0.42, 0.5, 0.4) if ore else Color(0.5, 0.48, 0.44), Color(0.7, 0.85, 0.72) if ore else Color(0.78, 0.75, 0.7))
		var long := bay * (0.6 + 1.6 * share)
		_box(root, m, Vector3(0, 0.12 + 0.12 * share, -TinTroughs.LENGTH * 0.5 + long * 0.5), Vector3(w - 0.14, 0.12 + 0.24 * share, long))
	if silt <= 0 and int(e.get("tin", 0)) > 0:
		# Black sand behind the riffles.
		var black := ev._surf("surface.char", Color(0.12, 0.12, 0.13), Color(0.6, 0.6, 0.65))
		for k in BAYS:
			_box(root, black, Vector3(0, 0.075, (float(k) - float(BAYS - 1) * 0.5) * bay - 0.12), Vector3(w - 0.2, 0.04, 0.16))
	return null


static func _box(root: Node3D, mat: Material, at: Vector3, size: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(size)
	m.position = at
	m.material_override = mat
	root.add_child(m)


## One box mesh a size, kept and shared (Engine metadata, as static vars can be
## set again).
static func _mesh(size: Vector3) -> BoxMesh:
	if not Engine.has_meta("tin_trough_boxes"):
		Engine.set_meta("tin_trough_boxes", {})
	var kept: Dictionary = Engine.get_meta("tin_trough_boxes")
	var key := size.snapped(Vector3.ONE * 0.001)
	if not kept.has(key):
		var b := BoxMesh.new()
		b.size = key
		kept[key] = b
	return kept[key]
