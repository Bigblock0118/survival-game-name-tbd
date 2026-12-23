class_name SeaweedDroop
extends RefCounted
## Seaweed the tide has left droops onto the sand (Kyle, 2026-12-23: "maybe
## instead of flipping it we can make this model droop"). Its near model is
## bent, not turned: each frond falls outward from the holdfast in its own
## direction, the higher part of it further, so the plant slumps open over
## the bed like stranded wrack. The bent meshes are made from the plant's
## own model, one for each of LEVELS steps of Sea.plant_lean, and drawn
## through a model path with SUFFIX (EntityViews keeps one MultiMesh per
## path, so each is built once). Far sprites still lean (Sea.lean_basis).

const SUFFIX := "#droop"
const LEVELS := 4
## Below this distance from the stem (metres) a point falls outward less,
## so the stem spreads smoothly instead of tearing.
const STEM_R := 0.08


## The model path drawn for model path `mp` leaning by `lean` (0 to 1).
static func path(mp: String, lean: float) -> String:
	var lv := ceili(clampf(lean, 0.0, 1.0) * LEVELS)
	return mp if lv <= 0 else "%s%s%d" % [mp, SUFFIX, lv]


## [the model's own path, its droop step 0 to LEVELS] of a drawn path.
static func split(p: String) -> Array:
	var i := p.rfind(SUFFIX)
	if i < 0:
		return [p, 0]
	return [p.substr(0, i), int(p.substr(i + SUFFIX.length()))]


## `src` drooped by `lean` (0 standing, 1 slumped flat), its foot at y = 0.
## Only triangle surfaces are kept, with their materials.
static func droop(src: Mesh, lean: float) -> ArrayMesh:
	if src == null:
		return null
	var out := ArrayMesh.new()
	var top := maxf(src.get_aabb().end.y, 0.01)
	for si in src.get_surface_count():
		if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] = bend(v[i], top, lean)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := src.surface_get_material(si)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Where point p of a plant `top` metres tall lies when it droops by `lean`:
## it falls outward from the stem by an angle that grows up the plant.
static func bend(p: Vector3, top: float, lean: float) -> Vector3:
	var h := maxf(p.y, 0.0)
	if h <= 0.0 or lean <= 0.0:
		return p
	var t := clampf(h / top, 0.0, 1.0)
	var a := lean * 1.5 * (0.55 + 0.45 * t)
	var r := Vector2(p.x, p.z)
	var out := r / maxf(r.length(), STEM_R)
	var fall := out * h * sin(a)
	return Vector3(p.x + fall.x, h * cos(a), p.z + fall.y)
