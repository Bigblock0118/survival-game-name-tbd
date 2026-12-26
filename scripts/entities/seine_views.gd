class_name SeineViews
extends RefCounted
## How a beach seine (Seines) is drawn: a staff at each end and the net
## between them in pieces along a curve, its floats on the water and its
## mesh hanging down to the sinkers. With the ends close together the net
## bows out behind them (it is a fixed length); it trails the way it last
## moved. Moving ends only move the pieces (restyle). Look only.

const PIECES := 40


static func mesh_hook(_ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	mi.mesh = null
	for k in ["a", "b"]:
		var s := MeshInstance3D.new()
		s.name = "staff_" + k
		s.mesh = FishFrameVoxels.seine_staff(false)
		root.add_child(s)
	for i in PIECES:
		var p := MeshInstance3D.new()
		p.name = "net_%d" % i
		p.mesh = FishFrameVoxels.seine_piece()
		root.add_child(p)
	_place(root, e)
	return FishFrameVoxels.seine_piece().surface_get_material(0)


static func restyle(ev: EntityViews, e: Dictionary) -> bool:
	var root := ev._nodes.get(int(e.get("id", -1))) as Node3D
	if root == null or root.get_node_or_null("net_0") == null:
		return false
	root.position = e["pos"]
	_place(root, e)
	return true


## The float line's points from end a to end b, in world space.
static func curve(e: Dictionary) -> PackedVector3Array:
	var na: Vector3 = e["a"]
	var nb: Vector3 = e["b"]
	var surf := float(e.get("surf", -1.0))
	var ya := na.y + 0.9
	var yb := nb.y + 0.9
	var d := Vector2(nb.x - na.x, nb.z - na.z)
	var span := d.length()
	var length := Seines.length_m()
	# A fixed length of net between ends span apart bows out by about this
	# much (an arc's sag for its length and chord).
	var sag := sqrt(maxf(0.0, 3.0 * span * (length - span) / 8.0)) if span > 0.1 else length * 0.3
	sag = minf(sag, length * 0.5)
	var n := Vector2(-d.y, d.x).normalized() if span > 0.1 else Vector2(1, 0)
	var bow: Vector2 = e.get("bow", Vector2.ZERO)
	if bow.length() > 0.1 and n.dot(bow) > 0.0:
		n = -n   # it trails behind the way the ends are going
	var out := PackedVector3Array()
	for i in PIECES + 1:
		var t := float(i) / PIECES
		var p := na.lerp(nb, t)
		var off := n * sag * 4.0 * t * (1.0 - t)
		p.x += off.x
		p.z += off.y
		p.y = lerpf(ya, yb, t)
		if surf > 0.0:
			p.y = lerpf(p.y, surf + 0.02, minf(1.0, 8.0 * t * (1.0 - t)))   # the floats ride on the water
		out.append(p)
	return out


static func _place(root: Node3D, e: Dictionary) -> void:
	var o: Vector3 = e["pos"]
	var pts := curve(e)
	for k in ["a", "b"]:
		var s := root.get_node_or_null("staff_" + k) as Node3D
		if s != null:
			s.position = (pts[0] if k == "a" else pts[PIECES]) - o
	for i in PIECES:
		var p := root.get_node_or_null("net_%d" % i) as Node3D
		if p == null:
			continue
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var dd := p1 - p0
		p.position = p0 - o
		p.rotation = Vector3(0.0, -atan2(dd.z, dd.x), 0.0)
		p.scale = Vector3(maxf(Vector2(dd.x, dd.z).length(), 0.01) / FishFrameVoxels.SEG, 1.0, 1.0)
