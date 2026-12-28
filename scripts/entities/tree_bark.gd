class_name TreeBark
extends RefCounted
## Where the bark of a pack tree is, as drawn (asked for by Block, 2026-12-21,
## question 1030): sap spouts and tap scars sit on the drawn trunk's surface
## instead of at the tree's `radius`, which the pack birch's trunk doesn't
## match at bore height (the model is one shape, widened or slimmed in steps
## by TreeGirth, leaned and turned like every pack tree). Visual only: it
## reads the entity and the model files, never the world.
##
## `profile` measures each pack model once: its trunk's centre and radius
## in bands up the trunk (model units). `surface_at` then gives the drawn
## trunk's axis and radius at a height above the tree's foot, by the girth
## step the tree is drawn with (the same push TreeGirth applies to the
## model), through the tree's own transform.

const META := "survival_tree_bark"
const TOP_META := "survival_tree_tops"
## Height of one band of the profile, model units.
const BAND := 0.25
## Bands measured (up to BAND x BANDS model units: as high as a trunk is aimed at, AimShapes).
const BANDS := 32
## Trunk points are the model's points this near the trunk's axis (as TreeGirth.trunk_of).
const NEAR_AXIS := 1.0


## The pack model entry for a standing tree drawn from one: a voxel tree
## ("tree.<species>~<n>", VoxelTrees) or an older one ("tree.<species>" in
## data/textures.json), or {} when it is built by TreeModels (no pack or no far
## view: the same test the views make).
static func pack(e: Dictionary) -> Dictionary:
	var m := BlockTextures.model(pack_key(e))
	if m.is_empty() or not m.has("impostor"):
		return {}
	return m


## The model key of a standing tree: its voxel shape, or its species' own.
static func pack_key(e: Dictionary) -> String:
	var species := str(e.get("species", ""))
	var key := VoxelTrees.model_key(species, int(e.get("id", 0)))
	return key if key != "" else "tree." + species


## Where a pack tree stands: scaled to the tree's height (by the full model,
## so the lighter one and the far view match it exactly), turned by its id
## and leaned by its recorded lean (EntityViews._tree_model_xf).
static func model_xf(e: Dictionary) -> Transform3D:
	var sc := float(e["height"]) / _top(e)
	var yaw := float(int(e["id"]) * 2654435761 % 6283) / 1000.0
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	var ld := float(e.get("lean_dir", 0.0))
	var tilt := Basis.IDENTITY
	if lean > 0.0:
		tilt = Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)
	return Transform3D(tilt * Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), e["pos"])


## How tall tree `e`'s pack model is (10 without one), kept per model file:
## asked for every tree of every tile drawn.
static func _top(e: Dictionary) -> float:
	var m := pack(e)
	if m.is_empty():
		return 10.0
	if not Engine.has_meta(TOP_META):
		Engine.set_meta(TOP_META, {})
	var tops: Dictionary = Engine.get_meta(TOP_META)
	var path := str((m["near"] as Array)[0])
	if not tops.has(path):
		var mesh := ModelMeshes.merged(path)
		if mesh == null:
			return 10.0
		tops[path] = maxf(1.0, mesh.get_aabb().end.y)
	return tops[path]


## The trunk of the model file at `path`, band by band: an array of
## {"c": Vector2 centre, "r": radius} (r 0 where the band has no trunk), cached.
static func profile(path: String) -> Array:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var cache: Dictionary = Engine.get_meta(META)
	if cache.has(path):
		return cache[path]
	var axis := TreeGirth.trunk_of(path)
	var c0: Vector2 = axis["c"]
	var bins: Array = []
	for i in BANDS:
		bins.append([])   # plain arrays: a PackedVector2Array in an Array is copied on every cast
	var mesh := ModelMeshes.merged(path)
	if mesh != null:
		for s in mesh.get_surface_count():
			if VoxelTrees.is_voxel(path) and (mesh as ArrayMesh).surface_get_name(s) != "trunk":
				continue
			for v in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var b := floori(v.y / BAND)
				if b < 0 or b >= BANDS:
					continue
				var p := Vector2(v.x, v.z)
				if p.distance_to(c0) < NEAR_AXIS:
					(bins[b] as Array).append(p)
	var out: Array = []
	for b in BANDS:
		var pts: Array = bins[b]
		var item := {"c": c0, "r": 0.0, "filled": true}
		if pts.size() >= 8:
			var c := Vector2.ZERO
			for p: Vector2 in pts:
				c += p
			c /= float(pts.size())
			var ds: Array[float] = []
			for p: Vector2 in pts:
				ds.append(p.distance_to(c))
			ds.sort()
			item = {"c": c, "r": ds[int(ds.size() * 0.8)], "filled": false}
		out.append(item)
	# The model's trunk has a ring of points only every few tenths of a unit,
	# so a band between two rings has none: take it from the rings either side.
	for b in BANDS:
		if not bool(out[b]["filled"]):
			continue
		var lo := b - 1
		while lo >= 0 and bool(out[lo]["filled"]):
			lo -= 1
		var hi := b + 1
		while hi < BANDS and bool(out[hi]["filled"]):
			hi += 1
		if lo >= 0 and hi < BANDS:
			var f := float(b - lo) / float(hi - lo)
			out[b] = {"c": (out[lo]["c"] as Vector2).lerp(out[hi]["c"], f), "r": lerpf(float(out[lo]["r"]), float(out[hi]["r"]), f), "filled": true}
		elif lo >= 0:
			out[b] = {"c": out[lo]["c"], "r": out[lo]["r"], "filled": true}
		elif hi < BANDS:
			out[b] = {"c": out[hi]["c"], "r": out[hi]["r"], "filled": true}
	cache[path] = out
	return out


## The drawn trunk of tree `e` at `h` metres above its foot: {"axis": Vector3
## (world, on the trunk's axis at that height), "r": radius in metres}, or {}
## when the tree isn't drawn from a pack model (use SapTaps.bore_pos then).
static func surface_at(e: Dictionary, h: float) -> Dictionary:
	var m := pack(e)
	if m.is_empty():
		return {}
	var near := str((m["near"] as Array)[0])
	var xf := model_xf(e)
	var sc := xf.basis.get_scale().y
	if sc <= 0.0:
		return {}
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	var ym := h / (sc * cos(lean))
	var band := floori(ym / BAND)
	if band < 0 or band >= BANDS:
		return {}
	var prof := profile(near)
	var here: Dictionary = prof[band]
	var r_loc := float(here["r"])
	if r_loc <= 0.0:
		return {}
	var c_loc: Vector2 = here["c"]
	# The girth step the tree is drawn with: the trunk is pushed out (or in)
	# by (k - 1) r of the model's trunk, fading out up the trunk and away from it.
	var girth: Array = m.get("girth", [])
	var r := r_loc
	if girth.size() >= 2:
		var k: float = TreeGirth.STEPS[TreeGirth.step_for(near, float(e.get("radius", 0.3)), sc)]
		var tr := TreeGirth.trunk_of(near)
		var rt: float = tr["r"]
		if rt > 0.0 and not is_equal_approx(k, 1.0):
			var w := (1.0 - smoothstep(float(girth[0]), float(girth[1]), ym)) \
				* (1.0 - smoothstep(rt * 1.5, rt * 3.5, r_loc)) * minf(1.0, r_loc / rt)
			r = r_loc + (k - 1.0) * rt * w
	return {"axis": xf * Vector3(c_loc.x, ym, c_loc.y), "r": r * sc}


## A point on the drawn bark at bore height, `ang` radians round from south
## (as SapTaps.bore_pos, which it falls back to for a tree built by TreeModels).
static func bore_pos(e: Dictionary, ang: float) -> Vector3:
	var h := float(SapTaps.cfg().get("height_m", 1.0))
	var s := surface_at(e, h)
	if s.is_empty():
		return SapTaps.bore_pos(e, ang)
	var ax: Vector3 = s["axis"]
	var r: float = s["r"]
	return Vector3(ax.x + sin(ang) * r, (e["pos"] as Vector3).y + h, ax.z + cos(ang) * r)
