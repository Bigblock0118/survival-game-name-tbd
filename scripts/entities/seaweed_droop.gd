class_name SeaweedDroop
extends RefCounted
## Seaweed goes no higher than the water holds it (Kyle, 2026-12-23: "maybe
## instead of flipping it we can make this model droop", and 2026-12-24:
## "the plants should stay at the top of the water not past it"). Its near
## model is bent, not turned: below the water's surface it stands as it
## grows, and every part that would reach above it lies along the surface,
## outward from the holdfast in its own direction, as a kelp canopy floats.
## Out of the water the surface is the bed, so the whole plant slumps open
## on the sand. The bent meshes are made from the plant's own model, one for
## each of LEVELS steps of the share of its height the water holds up, and
## drawn through a model path with SUFFIX (EntityViews keeps one MultiMesh
## per path, so each is built once, and only for plants near the camera).
## Far sprites tip as a whole instead (Sea.lean_basis).

const SUFFIX := "#droop"
const LEVELS := 8
## Below this distance from the stem (metres) a point lies outward less,
## so the stem spreads smoothly instead of tearing.
const STEM_R := 0.08
## How steeply the part over the surface sinks as it lies outward along it:
## below 0, so a canopy hangs just under the water instead of doming up
## through it (Kyle, 2026-12-25: "the plant is not flat with the water";
## it rose by 0.05 of what lay over, a hand or more on a tall kelp).
const LIFT := -0.03
## The lowest a laid frond goes, over its foot (model units, metres at
## scale 1): just on top of the bed, so it shows on dry sand.
const ON_BED := 0.03


## The model path drawn for model path `mp` when the water holds up only
## `share` of its height (0 out of the water, 1 or more all of it). The step
## is rounded down, so the bent plant never reaches above the water.
static func path(mp: String, share: float) -> String:
	if share >= 1.0:
		return mp
	return "%s%s%d" % [mp, SUFFIX, clampi(floori(maxf(share, 0.0) * LEVELS), 0, LEVELS - 1)]


## [the model's own path, its step 0 to LEVELS - 1 or -1 for none].
static func split(p: String) -> Array:
	var i := p.rfind(SUFFIX)
	if i < 0:
		return [p, -1]
	return [p.substr(0, i), int(p.substr(i + SUFFIX.length()))]


## The share of its height a model at step `step` stands up to.
static func share_of(step: int) -> float:
	return float(step) / LEVELS


## `src` (its foot at y = 0) bent to stand no higher than `share` of its
## height. Only triangle surfaces are kept, with their materials.
static func droop(src: Mesh, share: float) -> ArrayMesh:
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
			v[i] = bend(v[i], top * share)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := src.surface_get_material(si)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Where point p of a plant lies when it can stand only `surface` high (in
## the model's own units): unchanged below it; above it, laid outward from
## the stem along the surface by as much as it rose over it.
static func bend(p: Vector3, surface: float) -> Vector3:
	var over := p.y - surface
	if over <= 0.0:
		return p
	var r := Vector2(p.x, p.z)
	var out := r / maxf(r.length(), STEM_R)
	var lay := out * over
	# Never below its own foot: out of the water the surface is the bed, and
	# a frond sinking as it went out lay under the sand, unseen (Kyle,
	# 2026-12-28: "i want them to lay just on top of the sand").
	return Vector3(p.x + lay.x, maxf(surface + over * LIFT, ON_BED), p.z + lay.y)
