class_name PotModels
extends RefCounted
## Turned (lathe) meshes for clay pots, bowls and jars (Pottery, 2026-12-17):
## a profile of [radius, height] points in metres, from the middle of the
## base out, up the outside, over the rim and down the inside to the middle
## of the floor, spun round the vertical axis. The base sits at y = 0.
## Used for pottery lying on the ground (EntityViews scatter shapes "pot",
## "bowl", "jar", and Block's question 244 batch: "lamp", "lid", "tube",
## "water_jar", "whorl", "loom_weight"), pots in a firing pit or on a fire,
## the placed jar and the clay tube hive. A ring (whorl, loom weight) starts
## off the axis and ends where it began, so its hole is walled.

const SEGMENTS := 14

const PROFILES := {
	"pot": [[0.0, 0.0], [0.06, 0.0], [0.095, 0.03], [0.118, 0.085], [0.112, 0.14], [0.085, 0.19], [0.08, 0.215],
		[0.088, 0.23], [0.078, 0.232], [0.07, 0.212], [0.076, 0.19], [0.103, 0.14], [0.108, 0.085], [0.085, 0.035], [0.0, 0.012]],
	"bowl": [[0.0, 0.0], [0.05, 0.0], [0.1, 0.025], [0.132, 0.062], [0.142, 0.09], [0.133, 0.092], [0.122, 0.066],
		[0.09, 0.032], [0.0, 0.012]],
	"jar": [[0.0, 0.0], [0.08, 0.0], [0.135, 0.05], [0.168, 0.14], [0.165, 0.24], [0.13, 0.32], [0.075, 0.36], [0.07, 0.39],
		[0.082, 0.415], [0.072, 0.42], [0.06, 0.39], [0.064, 0.36], [0.115, 0.32], [0.152, 0.24], [0.155, 0.14], [0.125, 0.05], [0.0, 0.015]],
	"lamp": [[0.0, 0.0], [0.04, 0.0], [0.075, 0.012], [0.095, 0.035], [0.1, 0.045], [0.092, 0.046], [0.085, 0.034], [0.065, 0.018], [0.0, 0.012]],
	"lid": [[0.0, 0.0], [0.11, 0.0], [0.115, 0.012], [0.1, 0.02], [0.03, 0.028], [0.022, 0.05], [0.028, 0.058], [0.0, 0.06]],
	"water_jar": [[0.0, 0.0], [0.07, 0.0], [0.12, 0.04], [0.15, 0.12], [0.14, 0.2], [0.09, 0.26], [0.05, 0.3], [0.048, 0.36], [0.062, 0.38],
		[0.052, 0.382], [0.04, 0.36], [0.042, 0.3], [0.08, 0.26], [0.13, 0.2], [0.14, 0.12], [0.11, 0.045], [0.0, 0.012]],
	"tube": [[0.0, 0.0], [0.11, 0.0], [0.115, 0.22], [0.11, 0.45], [0.095, 0.45], [0.1, 0.22], [0.095, 0.012], [0.0, 0.012]],
	"whorl": [[0.006, 0.0], [0.03, 0.0], [0.035, 0.008], [0.03, 0.016], [0.006, 0.016], [0.006, 0.0]],
	"loom_weight": [[0.02, 0.0], [0.06, 0.0], [0.075, 0.03], [0.06, 0.06], [0.02, 0.06], [0.02, 0.0]],
}

## Scatter shapes drawn with these meshes (EntityViews).
const SHAPES := ["pot", "bowl", "jar", "lamp", "lid", "water_jar", "tube", "whorl", "loom_weight"]


static func has_shape(shape: String) -> bool:
	return PROFILES.has(shape)


static var _meshes := {}


## One mesh per shape, built on first use (a static cache: never Engine
## metadata, which outlives the renderer).
static func mesh(shape: String) -> ArrayMesh:
	if not _meshes.has(shape):
		_meshes[shape] = build(PROFILES.get(shape, PROFILES["pot"]))
	return _meshes[shape]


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
