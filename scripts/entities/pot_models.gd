class_name PotModels
extends RefCounted
## Turned (lathe) meshes for clay pots, bowls and jars (Pottery, 2026-12-17):
## a profile of [radius, height] points in metres, from the middle of the
## base out, up the outside, over the rim and down the inside to the middle
## of the floor, spun round the vertical axis. The base sits at y = 0.
## Used for pottery lying on the ground (EntityViews scatter shapes "pot",
## "bowl", "jar", and Block's question 244 batch: "lamp", "lid", "tube",
## "water_jar", "whorl", "loom_weight", and the fireclay "crucible"), pots in a firing pit or on a fire,
## the placed jar and the clay tube hive.
##
## Every clay piece is a chunky box ("voxel") model instead, after Block's
## reference sheet of 2026-12-18 (question 244's pieces; pots, bowls and
## storage jars since question 448) (`BOXES`, in centimetres: x0, y0, z0, x1,
## y1, z1 with the base at y = 0 and the middle at x = z = 0). The icon
## generator (textures/generator/pottery_icons_voxel.py) draws the same boxes,
## so keep the two in step.

const SEGMENTS := 14

const PROFILES := {
	"pot": [[0.0, 0.0], [0.06, 0.0], [0.095, 0.03], [0.118, 0.085], [0.112, 0.14], [0.085, 0.19], [0.08, 0.215],
		[0.088, 0.23], [0.078, 0.232], [0.07, 0.212], [0.076, 0.19], [0.103, 0.14], [0.108, 0.085], [0.085, 0.035], [0.0, 0.012]],
	"bowl": [[0.0, 0.0], [0.05, 0.0], [0.1, 0.025], [0.132, 0.062], [0.142, 0.09], [0.133, 0.092], [0.122, 0.066],
		[0.09, 0.032], [0.0, 0.012]],
	"jar": [[0.0, 0.0], [0.08, 0.0], [0.135, 0.05], [0.168, 0.14], [0.165, 0.24], [0.13, 0.32], [0.075, 0.36], [0.07, 0.39],
		[0.082, 0.415], [0.072, 0.42], [0.06, 0.39], [0.064, 0.36], [0.115, 0.32], [0.152, 0.24], [0.155, 0.14], [0.125, 0.05], [0.0, 0.015]],
}

## Box models (centimetres): the question 244 pieces, and since Block's
## question 448 the older pot, bowl and storage jar too (PROFILES stays for
## turned shapes that have no boxes, such as the panning dish).
const BOXES := {
	# A cooking pot: foot, round belly in steps, shoulder and an open neck.
	"pot": [[-6.5, 0, -6.5, 6.5, 1.5, 6.5], [-9.5, 1.5, -9.5, 9.5, 4, 9.5], [-11.5, 4, -11.5, 11.5, 15, 11.5],
		[-9.5, 15, -9.5, 9.5, 19, 9.5], [-8.5, 19, -8.5, 8.5, 23, -7], [-8.5, 19, 7, 8.5, 23, 8.5],
		[-8.5, 19, -7, -7, 23, 7], [7, 19, -7, 8.5, 23, 7]],
	# A wide open bowl: a thick floor and walls stepping out to the rim.
	"bowl": [[-6, 0, -6, 6, 1.5, 6], [-10.5, 1.5, -10.5, 10.5, 3, 10.5],
		[-12, 3, -12, 12, 6, -10.5], [-12, 3, 10.5, 12, 6, 12], [-12, 3, -10.5, -10.5, 6, 10.5], [10.5, 3, -10.5, 12, 6, 10.5],
		[-14, 6, -14, 14, 9, -12.5], [-14, 6, 12.5, 14, 9, 14], [-14, 6, -12.5, -12.5, 9, 12.5], [12.5, 6, -12.5, 14, 9, 12.5]],
	# A big storage jar: foot, wide belly, stepped shoulder and a short neck.
	"jar": [[-10, 0, -10, 10, 2, 10], [-14, 2, -14, 14, 7, 14], [-16.5, 7, -16.5, 16.5, 27, 16.5],
		[-13, 27, -13, 13, 32, 13], [-9, 32, -9, 9, 36, 9], [-7.5, 36, -7.5, 7.5, 42, -6], [-7.5, 36, 6, 7.5, 42, 7.5],
		[-7.5, 36, -6, -6, 42, 6], [6, 36, -6, 7.5, 42, 6]],
	# The soaking jar (Block, question 3534 (b)): squat and wide, about 46 cm
	# tall, its wide mouth a pot lid closes; the floor inside the mouth at 39 cm.
	"soaking_jar": [[-13, 0, -13, 13, 2, 13], [-18, 2, -18, 18, 8, 18], [-21.5, 8, -21.5, 21.5, 30, 21.5],
		[-18, 30, -18, 18, 36, 18], [-14, 36, -14, 14, 39, 14],
		[-12, 39, -12, 12, 46, -9.5], [-12, 39, 9.5, 12, 46, 12], [-12, 39, -9.5, -9.5, 46, 9.5], [9.5, 39, -9.5, 12, 46, 9.5]],
	# A square dish on a low foot with a lug for the wick.
	"lamp": [[-6, 0, -6, 6, 1, 6], [-9, 1, -9, 9, 2, 9], [-9, 2, -9, 9, 5, -7.5], [-9, 2, 7.5, 9, 5, 9],
		[-9, 2, -7.5, -7.5, 5, 7.5], [7.5, 2, -7.5, 9, 5, 7.5], [9, 3, -1.5, 12, 5, 1.5]],
	# A flat slab with a knob.
	"lid": [[-11, 0, -11, 11, 2, 11], [-2.5, 2, -2.5, 2.5, 6, 2.5]],
	# Foot, belly, shoulder, an open neck and two lugs.
	"water_jar": [[-8, 0, -8, 8, 2, 8], [-11, 2, -11, 11, 6, 11], [-13, 6, -13, 13, 24, 13], [-9, 24, -9, 9, 29, 9],
		[-5.5, 29, -5.5, 5.5, 40, -3.5], [-5.5, 29, 3.5, 5.5, 40, 5.5], [-5.5, 29, -3.5, -3.5, 40, 3.5], [3.5, 29, -3.5, 5.5, 40, 3.5],
		[13, 17, -2, 16, 23, 2], [-16, 17, -2, -13, 23, 2]],
	# A square tube standing on its closed end (EntityViews lays it down).
	"tube": [[-11.5, 0, -11.5, 11.5, 1.2, 11.5], [-11.5, 1.2, -11.5, 11.5, 45, -9.5], [-11.5, 1.2, 9.5, 11.5, 45, 11.5],
		[-11.5, 1.2, -9.5, -9.5, 45, 9.5], [9.5, 1.2, -9.5, 11.5, 45, 9.5]],
	# A flat square ring.
	"whorl": [[-3.5, 0, -3.5, 3.5, 1.6, -0.8], [-3.5, 0, 0.8, 3.5, 1.6, 3.5], [-3.5, 0, -0.8, -0.8, 1.6, 0.8], [0.8, 0, -0.8, 3.5, 1.6, 0.8]],
	# A fireclay crucible (Block, question 244): a small thick-walled cup with a
	# heavy floor and a pouring lip on one side.
	"crucible": [[-4, 0, -4, 4, 1.5, 4], [-5.5, 1.5, -5.5, 5.5, 3.2, 5.5], [-5.5, 3.2, -5.5, 5.5, 8, -3.7], [-5.5, 3.2, 3.7, 5.5, 8, 5.5],
		[-5.5, 3.2, -3.7, -3.7, 8, 3.7], [3.7, 3.2, -3.7, 5.5, 8, -1.2], [3.7, 3.2, 1.2, 5.5, 8, 3.7], [3.7, 3.2, -1.2, 5.5, 6.6, 1.2],
		[5.5, 5.4, -1.8, 7.5, 6.6, 1.8]],
	# The large fireclay crucible (Block, question 3460): deeper and wider, with
	# the pouring lip on +x and lugs on the other three sides to grip it by.
	"large_crucible": [[-5.5, 0, -5.5, 5.5, 2, 5.5], [-7.5, 2, -7.5, 7.5, 4, 7.5], [-7.5, 4, -7.5, 7.5, 12, -5.3], [-7.5, 4, 5.3, 7.5, 12, 7.5],
		[-7.5, 4, -5.3, -5.3, 12, 5.3], [5.3, 4, -5.3, 7.5, 12, -1.5], [5.3, 4, 1.5, 7.5, 12, 5.3], [5.3, 4, -1.5, 7.5, 10, 1.5],
		[7.5, 8.4, -2.2, 10, 10, 2.2], [-9.5, 7, -1.5, -7.5, 9, 1.5], [-1.5, 7, -9.5, 1.5, 9, -7.5], [-1.5, 7, 7.5, 1.5, 9, 9.5]],
	# A fireclay brick (Block, question 633): a plain block, a shallow frog pressed in its top.
	"brick": [[-11, 0, -5.5, 11, 5, 5.5], [-11, 5, -5.5, 11, 6.5, -3], [-11, 5, 3, 11, 6.5, 5.5], [-11, 5, -3, -7, 6.5, 3], [7, 5, -3, 11, 6.5, 3]],
	# A block with a square hole through it.
	"loom_weight": [[-6, 0, -6, 6, 4, 6], [-6, 8, -6, 6, 12, 6], [-6, 4, -6, -2, 8, 6], [2, 4, -6, 6, 8, 6]],
}

## Scatter shapes drawn with these meshes (EntityViews).
const SHAPES := ["pot", "bowl", "jar", "soaking_jar", "lamp", "lid", "water_jar", "tube", "whorl", "loom_weight", "crucible", "brick"]


static func has_shape(shape: String) -> bool:
	return PROFILES.has(shape) or BOXES.has(shape)


static var _meshes := {}


## One mesh per shape, built on first use (a static cache: never Engine
## metadata, which outlives the renderer).
static func mesh(shape: String) -> ArrayMesh:
	if not _meshes.has(shape):
		if BOXES.has(shape):
			_meshes[shape] = build_boxes(BOXES[shape])
		else:
			_meshes[shape] = build(PROFILES.get(shape, PROFILES["pot"]))
	return _meshes[shape]


## One mesh of flat-shaded boxes (centimetres, as in `BOXES`), UVs projected
## along each face's axis like the lathe's (4 per metre).
static func build_boxes(boxes: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for b in boxes:
		var lo := Vector3(float(b[0]), float(b[1]), float(b[2])) * 0.01
		var hi := Vector3(float(b[3]), float(b[4]), float(b[5])) * 0.01
		for axis in 3:
			for side in 2:
				var n := Vector3.ZERO
				n[axis] = 1.0 if side == 1 else -1.0
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				var c: Array[Vector3] = []
				for k in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var p := Vector3.ZERO
					p[axis] = hi[axis] if side == 1 else lo[axis]
					p[u] = hi[u] if k[0] == 1 else lo[u]
					p[v] = hi[v] if k[1] == 1 else lo[v]
					c.append(p)
				if (c[1] - c[0]).cross(c[2] - c[0]).dot(n) > 0.0:
					c.reverse()   # Godot's front faces wind clockwise seen from outside
				var base := verts.size()
				for p in c:
					verts.append(p)
					norms.append(n)
					uvs.append(Vector2(p[u], p[v]) * 4.0)
				idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func build(profile: Array) -> ArrayMesh:
	var n := profile.size()
	# Smooth normals in the profile plane from the neighbouring points.
	var nrm2: Array[Vector2] = []
	var vlen: Array[float] = [0.0]
	for i in n:
		var a: Vector2 = _pt(profile[maxi(i - 1, 0)])
		var b: Vector2 = _pt(profile[mini(i + 1, n - 1)])
		var t := (b - a).normalized()
		nrm2.append(Vector2(t.y, -t.x))
		if i > 0:
			vlen.append(vlen[i - 1] + _pt(profile[i]).distance_to(_pt(profile[i - 1])))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for s in SEGMENTS + 1:
		var ang := TAU * float(s) / SEGMENTS
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		for i in n:
			var p: Vector2 = _pt(profile[i])
			verts.append(dir * p.x + Vector3(0, p.y, 0))
			norms.append((dir * nrm2[i].x + Vector3(0, nrm2[i].y, 0)).normalized())
			uvs.append(Vector2(float(s) / SEGMENTS * 3.0, vlen[i] * 4.0))
	for s in SEGMENTS:
		for i in n - 1:
			var a0 := s * n + i
			var b0 := (s + 1) * n + i
			idx.append_array([a0, b0, a0 + 1, b0, b0 + 1, a0 + 1])   # clockwise seen from outside
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _pt(p) -> Vector2:
	return Vector2(float(p[0]), float(p[1]))
