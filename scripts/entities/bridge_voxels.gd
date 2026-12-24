class_name BridgeVoxels
extends RefCounted
## A rope bridge as voxel cubes (RopeBridges; Block's voxel rule): two deck
## ropes sagging between the anchors with slats lashed across them, two
## hand ropes above tied down to the deck ropes every metre, and the ropes
## run on to the posts or trees at both ends. Built from end a at the origin
## running out along +z (the entity's yaw turns it on the node). One mesh
## per shape: length, rise, sag, slat kind and where the four anchors stand,
## all rounded to the voxel cell.

const CELL := 0.04
const ROPE := [Color8(196, 168, 112), Color8(176, 148, 96), Color8(158, 130, 84)]
const KNOT := [Color8(150, 124, 80), Color8(138, 112, 72)]
const SLATS := {
	"plank": [Color8(170, 134, 92), Color8(156, 120, 80), Color8(182, 146, 100)],
	"pole": [Color8(132, 108, 76), Color8(120, 96, 66), Color8(144, 118, 84)],
}


static func yaw_of(e: Dictionary) -> float:
	var d := RopeBridges.dir_of(e)
	return atan2(d.x, d.z)


static func mesh(e: Dictionary) -> Mesh:
	var span := RopeBridges.length_of(e)
	var a: Vector3 = e["a"]
	var b: Vector3 = e["b"]
	var d := RopeBridges.dir_of(e)
	var ex := Vector3(d.z, 0.0, -d.x)   # the node's local +x after the yaw turn
	var q := func(x: float) -> int: return roundi(x / CELL)
	# The anchors in the model's frame (end a at the origin, +z along the deck),
	# rounded to the cell so bridges of one shape share a mesh.
	var anchors := PackedVector3Array()
	var key := "bridge.%d.%d.%d.%s" % [q.call(span), q.call(b.y - a.y), q.call(float(e.get("sag", 0.0))), str(e.get("slat", "plank"))]
	for k in ["pa", "pb"]:
		for p: Vector3 in e.get(k, []):
			var l := Vector3(q.call((p - a).dot(ex)), q.call(p.y - a.y), q.call((p - a).dot(d))) * CELL
			anchors.append(l)
			key += ".%d.%d.%d" % [q.call(l.x), q.call(l.y), q.call(l.z)]
	return VoxelShapes.cached(key, _build.bind(float(q.call(span)) * CELL, float(q.call(b.y - a.y)) * CELL, float(q.call(float(e.get("sag", 0.0)))) * CELL,
		str(e.get("slat", "plank")), anchors))


static func mesh_hook(_ev: EntityViews, e: Dictionary, _root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	mi.mesh = mesh(e)
	mi.rotation.y = yaw_of(e)
	mi.position = (e["a"] as Vector3) - (e["pos"] as Vector3)   # the model starts at end a; the node stands at the middle
	return mi.mesh.surface_get_material(0) if mi.mesh != null else null


## The deck's height at z (0 to span) in the local frame.
static func _deck(z: float, span: float, rise: float, sag: float) -> float:
	var t := clampf(z / maxf(span, 0.01), 0.0, 1.0)
	return rise * t - sag * 4.0 * t * (1.0 - t)


static func _rope_line(g: VoxelShapes, pts: PackedVector3Array) -> void:
	for i in pts.size() - 1:
		g.rod(pts[i], pts[i + 1], CELL * 0.6, ROPE)


static func _build(span: float, rise: float, sag: float, slat: String, anchors: PackedVector3Array) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var half := float(RopeBridges.width()) * 0.5
	var rail := float(RopeBridges.cfg().get("rail_m", 1.0))
	var cols: Array = SLATS.get(slat, SLATS["plank"])
	var n := maxi(2, ceili(span / 0.25))
	for s in [-1.0, 1.0]:
		var x: float = half * s
		var deck := PackedVector3Array()
		var hand := PackedVector3Array()
		for i in n + 1:
			var z := span * float(i) / float(n)
			var y := _deck(z, span, rise, sag)
			deck.append(Vector3(x, y - 0.06, z))
			hand.append(Vector3(x * 1.05, y + rail + sag * 0.5 * 4.0 * (z / span) * (1.0 - z / span), z))
		_rope_line(g, deck)
		_rope_line(g, hand)
		# Ties from hand rope down to deck rope every metre.
		var m := 0.0
		while m <= span + 0.01:
			Crumb.n = 13
			var y0 := _deck(m, span, rise, sag)
			g.rod(Vector3(x, y0 - 0.06, m), Vector3(x * 1.05, y0 + rail, m), CELL * 0.4, KNOT)
			m += 1.0
		# On to the anchor on this side at each end: the deck rope low, the
		# hand rope high, lashed round the post or trunk.
		for end in [0.0, span]:
			var at := _anchor_on(anchors, s, end)
			if at == Vector3.INF:
				continue
			var y1 := _deck(end, span, rise, sag)
			var inward := Vector3(-signf(at.x) * 0.1, 0.0, 0.0)
			g.rod(Vector3(x, y1 - 0.06, end), at + inward + Vector3(0, 0.3, 0), CELL * 0.6, ROPE)
			g.rod(Vector3(x * 1.05, y1 + rail, end), at + inward + Vector3(0, rail - 0.1, 0), CELL * 0.6, ROPE)
			g.box(at + inward + Vector3(-0.03, 0.22, -0.03), at + inward + Vector3(0.03, 0.38, 0.03), KNOT)
			g.box(at + inward + Vector3(-0.03, rail - 0.18, -0.03), at + inward + Vector3(0.03, rail - 0.02, 0.03), KNOT)
	# Slats across the deck ropes, a hand's gap between them.
	var z := 0.06
	while z < span - 0.06:
		Crumb.n = 14
		var y := _deck(z, span, rise, sag)
		g.box(Vector3(-half - 0.06, y - 0.05, z - 0.08), Vector3(half + 0.06, y, z + 0.08), cols)
		z += 0.25
	return g.mesh()


## The anchor on side `s` (its local x sign) nearest the deck end at z
## `end`, or INF when there is none.
static func _anchor_on(anchors: PackedVector3Array, s: float, end: float) -> Vector3:
	var best := Vector3.INF
	for p in anchors:
		if signf(p.x) == s and absf(p.z - end) < 1.0 and (best == Vector3.INF or absf(p.z - end) < absf(best.z - end)):
			best = p
	return best
