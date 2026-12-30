class_name TreeGirth
extends RefCounted
## Thick and thin trunks for pack tree models (asked for by Kyle, 2026-12-18).
## A pack tree model is one shape scaled to the tree's height, so without
## this every birch would show the same trunk whatever its `radius` (which
## sets the chops, the stump and the timber, ROADMAP question 91). Each
## model gets a few widened or slimmed copies, made once and cached by
## ModelMeshes under a path with a "#girth=" suffix, and a tree is drawn,
## cut and felled with the copy nearest its own radius.
##
## Only the trunk changes: points near the trunk's axis are pushed out (or
## in) by the difference in radius, fading out with distance from the axis
## and above the model's `girth` heights in data/textures.json
## ([full_below_m, none_above_m], model units), so the crown keeps its shape.
## The baked far view stays as it is.
##
## Drawn trees share one mesh per model: pack_tree.gdshader pushes the trunk
## out by the same sum (push() below) from the drawing's `girth_k` and the
## material's axis (shader_params). Only the moved points of each copy are
## kept, on the CPU (positions), for the cut and the fall; a whole mesh per
## step on the graphics card cost about 93 MB of video memory (the video
## memory pass, 2026-12-21).

const STEPS := [0.7, 0.85, 1.0, 1.2, 1.45, 1.75]
const META := "survival_tree_girth"
const POS_META := "survival_tree_girth_pos"


## The trunk of the model's merged mesh between 0.6 and 2.0 model units up:
## {"c": Vector2 centre, "r": radius}. Cached per mesh path.
static func trunk_of(path: String) -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var cache: Dictionary = Engine.get_meta(META)
	if cache.has(path):
		return cache[path]
	var out := {"c": Vector2.ZERO, "r": 0.0}
	if VoxelTrees.is_voxel(path):
		var tr: Array = (VoxelTrees.info(path).get("model", {}) as Dictionary).get("trunk", [0.0, 0.0, 0.0])
		out = {"c": Vector2(tr[0], tr[1]), "r": float(tr[2])}
		cache[path] = out
		return out
	var mesh := ModelMeshes.merged(path)
	if mesh != null:
		var pts := PackedVector2Array()
		for s in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if v.y > 0.6 and v.y < 2.0 and Vector2(v.x, v.z).length() < 1.0:
					pts.append(Vector2(v.x, v.z))
		if pts.size() >= 8:
			var c := Vector2.ZERO
			for p in pts:
				c += p
			c /= float(pts.size())
			var ds: Array[float] = []
			for p in pts:
				ds.append(p.distance_to(c))
			ds.sort()
			out = {"c": c, "r": ds[int(ds.size() * 0.8)]}
	cache[path] = out
	return out


## The step of STEPS nearest `radius` (metres) for a model drawn at scale
## `sc`; the 1.0 step means the model as it is.
static func step_for(path: String, radius: float, sc: float) -> int:
	var tr: float = trunk_of(path)["r"]
	if tr <= 0.0 or sc <= 0.0:
		return STEPS.find(1.0)
	var want := radius / (tr * sc)
	var best := 0
	for i in STEPS.size():
		if absf(float(STEPS[i]) - want) < absf(float(STEPS[best]) - want):
			best = i
	return best


## The model path to draw a tree with: `path` itself at the 1.0 step or
## without girth heights, else its widened copy's path. The step is read
## from `ref` (the full model), so the lighter model it hands over to
## matches it.
static func path_for(path: String, ref: String, girth: Array, radius: float, sc: float) -> String:
	if girth.size() < 2:
		return path
	var k: float = STEPS[step_for(ref, radius, sc)]
	if is_equal_approx(k, 1.0):
		return path
	return "%s#girth=%s,%s,%s" % [path, k, girth[0], girth[1]]


## Every widened or slimmed copy's path of a model (none without girth
## heights), for working their points out behind the loading screen
## (positions): a copy built when its first tree came near held that frame
## for 50 to 80 ms.
static func all_paths(path: String, girth: Array) -> Array[String]:
	var out: Array[String] = []
	if girth.size() < 2:
		return out
	for k in STEPS:
		if not is_equal_approx(float(k), 1.0):
			out.append("%s#girth=%s,%s,%s" % [path, k, girth[0], girth[1]])
	return out


## The model file a girth path was made from.
static func base_of(path: String) -> String:
	return path.get_slice("#girth=", 0)


## The step and heights a "#girth=k,y0,y1" path names: [k, y0, y1], or []
## for a path without them.
static func parts_of(path: String) -> Array:
	if not path.contains("#girth="):
		return []
	var nums := path.get_slice("#girth=", 1).split(",")
	if nums.size() < 3:
		return []
	return [float(nums[0]), float(nums[1]), float(nums[2])]


## The points of each surface of `path`'s merged mesh as drawn: a girth
## path's moved points (worked out once and kept), else the model's own.
## A voxel tree gives its low trunk alone (VoxelTrees.trunk_points): its crown
## has too many points to look through, and a cut needs none of them.
static func positions(path: String) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	if not Engine.has_meta(POS_META):
		Engine.set_meta(POS_META, {})
	var cache: Dictionary = Engine.get_meta(POS_META)
	if cache.has(path):
		out.assign(cache[path])
		return out
	if VoxelTrees.is_voxel(path):
		out.append(VoxelTrees.trunk_points(path))
		cache[path] = out
		return out
	var base := base_of(path)
	var src := ModelMeshes.merged(base)
	if src == null:
		return out
	var g := parts_of(path)
	var tr := trunk_of(base)
	var c: Vector2 = tr["c"]
	var r: float = tr["r"]
	for s in src.get_surface_count():
		var vs: PackedVector3Array = src.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		if not g.is_empty():
			for i in vs.size():
				vs[i] = push(vs[i], c, r, g[0], g[1], g[2])
		out.append(vs)
	if not g.is_empty():
		cache[path] = out
	return out


## What pack_tree.gdshader needs to push a model's trunk like push():
## "girth_axis" (centre x, centre z, radius) and "girth_y" (the heights).
## The step itself is the drawing's instance parameter `girth_k`.
static func shader_params(path: String, girth: Array) -> Dictionary:
	var tr := trunk_of(base_of(path))
	var c: Vector2 = tr["c"]
	var y := Vector2(float(girth[0]), float(girth[1])) if girth.size() >= 2 else Vector2.ZERO
	return {"girth_axis": Vector3(c.x, c.y, float(tr["r"])), "girth_y": y}


## The widened copy a "#girth=k,y0,y1" path names, from the base's merged
## mesh (called by ModelMeshes.merged, which caches it). The game draws,
## cuts and fells without it (positions and the shader); tests compare it.
static func widened(path: String) -> ArrayMesh:
	var src := ModelMeshes.merged(base_of(path))
	if src == null or parts_of(path).is_empty():
		return null
	var pts := positions(path)
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		a[Mesh.ARRAY_VERTEX] = pts[s]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, src.surface_get_material(s))
	return out


## One point of the model moved for a trunk `k` times as thick: the bark
## (about `r` from the axis at `c`) moves out by (k - 1) r, points further
## out less, none past 3.5 r, and nothing above `y1`. Pushing by a fixed
## amount rather than scaling keeps the order of points, so no faces fold.
## pack_tree.gdshader's girth_push() does the same sum; change both together.
static func push(v: Vector3, c: Vector2, r: float, k: float, y0: float, y1: float) -> Vector3:
	if v.y >= y1 or r <= 0.0:
		return v
	var off := Vector2(v.x, v.z) - c
	var d := off.length()
	if d < 0.0001 or d > r * 3.5:
		return v
	var w := (1.0 - smoothstep(y0, y1, v.y)) * (1.0 - smoothstep(r * 1.5, r * 3.5, d)) * minf(1.0, d / r)
	var p := Vector2(v.x, v.z) + off / d * (k - 1.0) * r * w
	return Vector3(p.x, v.y, p.y)
