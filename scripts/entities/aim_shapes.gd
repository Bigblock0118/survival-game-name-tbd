class_name AimShapes
extends RefCounted
## The shape a thing is aimed at, hit and outlined by, following what is
## drawn (asked for by Kyle, 2026-12-28: "everything needs better hit boxes";
## docs/design/aim-shapes.md). Before, everything but logs and ground items
## had an upright box that never turned: a tree's was as wide as its foot all
## the way up, a wolf's was as wide as it is long, a deer's stopped under its
## head, and a dugout trough's lay across the trough.
##
## - Trees and stumps: rounds stacked up the drawn trunk (TreeBark.profile, the
##   girth step, the turn and the lean), so they thin with it.
## - Animals and carcasses: every part of the drawn model (AnimalModels) in its
##   rest pose, turned with the animal. Read from the model itself, so a new or
##   changed model needs nothing here.
## - Things set down: one box measured from the model, turned as it is drawn
##   (data/aim_boxes.json, written by tools/aim/write_aim_boxes.gd).
## - Plants: as wide and tall as the stage it is in (the same table).
##
## Reads only entities and models, so the player's aim and the host's blows,
## throws and shots agree (Thrust.find, Hunting._fly). Main thread only.
## EntityManager.aabb_of stays the upright box round a thing (buckets, reach).

const FILE := "res://data/aim_boxes.json"
const META := "survival_aim_shapes"
## An animal's thinnest side counts as at least this, so a minnow can be aimed at.
const ANIMAL_MIN_M := 0.16
## A trunk without a measured model (TreeModels.stem): its flared foot, and
## how thin it is by the top.
const FLARE := 1.3
const TOP_THIN := 0.3
## Rounds measured up a trunk go no higher than this share of the tree.
const TRUNK_TOP := 0.7
## Outlines of standing trunks stop here, above anything in reach.
const OUTLINE_TOP_M := 5.0
## No trunk, leaning ones too, strays further from its foot than this within reach.
const TRUNK_BROAD_M := 1.5
const SIDES := 8
## A plant's box: the measured half width counts this much (leaf tips are thin
## air), and the least and most it can be.
const PLANT_FULL := 0.75
const PLANT_R := Vector2(0.15, 0.5)
const PLANT_H := Vector2(0.2, 2.2)
const LAID_H := 0.1


# --- shared -----------------------------------------------------------------

static func _cache(key: String) -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var all: Dictionary = Engine.get_meta(META)
	if not all.has(key):
		all[key] = {}
	return all[key]


static func table(section: String) -> Dictionary:
	var t := _cache("table")
	if t.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			t.merge(parsed)
		else:
			push_error("AimShapes: cannot read %s" % FILE)
			t["_bad"] = true
	return t.get(section, {})


## Where a ray meets box `b` standing at `xf` (no scale), or null, also when it
## starts inside it.
static func box_hit(xf: Transform3D, b: AABB, origin: Vector3, dir: Vector3) -> Variant:
	var o := (origin - xf.origin) * xf.basis   # the inverse of a turn
	if b.has_point(o):
		return null
	var hit = b.intersects_ray(o, dir * xf.basis)
	return null if hit == null else xf * (hit as Vector3)


## The 8 corners of box `b` at `xf`, indexed by bits x (1), y (2), z (4).
static func box_corners(xf: Transform3D, b: AABB) -> Array:
	var out := []
	for i in 8:
		out.append(xf * (b.position + Vector3(b.size.x * (i & 1), b.size.y * ((i >> 1) & 1), b.size.z * ((i >> 2) & 1))))
	return out


# --- trunks -----------------------------------------------------------------

## A trunk as {"xf": where its frame stands, "rings": [[y0, y1, x, z, r], ...]}:
## upright rounds in that frame, foot to top.
static func trunk(e: Dictionary) -> Dictionary:
	var r := float(e["radius"])
	var h := float(e["height"])
	if e["type"] == "stump":
		return {"xf": Transform3D(Basis.IDENTITY, e["pos"]), "rings": [[0.0, h * 0.5, 0.0, 0.0, r * 1.15], [h * 0.5, h, 0.0, 0.0, r * 1.05]]}
	var m := TreeBark.pack(e)
	if m.is_empty():
		return {"xf": Transform3D(_lean(e), e["pos"]), "rings": _stem_rings(r, h)}
	var near := str((m["near"] as Array)[0])
	var xf := TreeBark.model_xf(e)
	var sc := xf.basis.get_scale().y
	var girth := TreeGirth.parts_of(TreeGirth.path_for(near, near, m.get("girth", []), r, sc))
	var key := "%s|%s" % [near, girth]
	var kept := _cache("trunks")
	if not kept.has(key):
		kept[key] = _model_rings(near, girth, TRUNK_TOP * h / sc)
	return {"xf": xf, "rings": kept[key]}


static func _lean(e: Dictionary) -> Basis:
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	if lean <= 0.0:
		return Basis.IDENTITY
	var ld := float(e.get("lean_dir", 0.0))
	return Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)


static func _stem_rings(r: float, h: float) -> Array:
	var out := []
	var foot := r * 2.2
	out.append([0.0, foot * 0.5, 0.0, 0.0, r * lerpf(FLARE, 1.0, 0.25)])
	out.append([foot * 0.5, foot, 0.0, 0.0, r * lerpf(FLARE, 1.0, 0.75)])
	var y := foot
	while y < h * TRUNK_TOP:
		var y1 := y + 0.5
		out.append([y, y1, 0.0, 0.0, r * lerpf(1.0, TOP_THIN, clampf((y + 0.25) / h, 0.0, 1.0))])
		y = y1
	return out


## The rounds of the model at `path` in its own units, its trunk pushed out by
## the `girth` step as it is drawn. A trunk only thins upward: limbs and leaves
## near the axis higher up don't widen it.
static func _model_rings(path: String, girth: Array, top: float) -> Array:
	var out := []
	var axis: Dictionary = TreeGirth.trunk_of(path)
	var bands := TreeBark.profile(path)
	var least := INF
	for i in bands.size():
		var b: Dictionary = bands[i]
		var c: Vector2 = b["c"]
		var r := float(b["r"])
		if r <= 0.0:
			r = float(axis["r"])
		var y := (float(i) + 0.5) * TreeBark.BAND
		if girth.size() == 3:
			var p := TreeGirth.push(Vector3((axis["c"] as Vector2).x + r, y, (axis["c"] as Vector2).y), axis["c"], axis["r"], girth[0], girth[1], girth[2])
			r = p.x - (axis["c"] as Vector2).x
		if r > least:
			c = Vector2(out[-1][2], out[-1][3])
		least = minf(least, r)
		r = least
		out.append([y - TreeBark.BAND * 0.5, y + TreeBark.BAND * 0.5, c.x, c.y, r])
	var end := bands.size() * TreeBark.BAND
	if not out.is_empty() and top > end:   # past what is measured it goes on, thinner
		out.append([end, top, out[-1][2], out[-1][3], float(out[-1][4]) * 0.75])
	return out


static func _trunk_hit(e: Dictionary, origin: Vector3, dir: Vector3) -> Variant:
	var t := trunk(e)
	var inv := (t["xf"] as Transform3D).affine_inverse()
	var o := inv * origin
	var d := inv.basis * dir   # not a unit vector: `s` stays in world metres
	var a := d.x * d.x + d.z * d.z
	var best := INF
	for ring: Array in t["rings"]:
		var ox := o.x - float(ring[2])
		var oz := o.z - float(ring[3])
		var r := float(ring[4])
		var c := ox * ox + oz * oz - r * r
		if c <= 0.0 and o.y >= float(ring[0]) and o.y <= float(ring[1]):
			return null   # the eye is in the trunk
		if a > 1e-9:
			var b := ox * d.x + oz * d.z
			var disc := b * b - a * c
			if disc < 0.0:
				continue
			var s := (-b - sqrt(disc)) / a
			var y := o.y + d.y * s
			if s >= 0.0 and s < best and y >= float(ring[0]) and y <= float(ring[1]):
				best = s
		if absf(d.y) > 1e-9:   # its flat top (or underside)
			var s := (float(ring[1] if d.y < 0.0 else ring[0]) - o.y) / d.y
			if s >= 0.0 and s < best and Vector2(ox + d.x * s, oz + d.z * s).length_squared() <= r * r:
				best = s
	return null if best == INF else origin + dir * best


## Pairs of points for the lines round a trunk: up its sides and round its ends.
static func _trunk_lines(e: Dictionary, grow: float) -> PackedVector3Array:
	var t := trunk(e)
	var xf: Transform3D = t["xf"]
	var sc := xf.basis.get_scale().y
	var pts := PackedVector3Array()
	var last := PackedVector3Array()
	var rings: Array = t["rings"]
	var shown := []
	for ring: Array in rings:
		if shown.is_empty() or float(ring[1]) * sc <= OUTLINE_TOP_M:
			shown.append(ring)
	for i in shown.size() + 1:
		# Between two rounds the line passes halfway, so it slopes with the bark.
		var lo: Array = shown[maxi(0, i - 1)]
		var hi: Array = shown[mini(i, shown.size() - 1)]
		var y := float(hi[0]) if i < shown.size() else float(lo[1])
		var r := ((float(lo[4]) + float(hi[4])) * 0.5 + grow / sc) / cos(PI / SIDES)
		var c := Vector2(float(lo[2]) + float(hi[2]), float(lo[3]) + float(hi[3])) * 0.5
		var now := PackedVector3Array()
		for k in SIDES:
			var ang := TAU * (float(k) + 0.5) / SIDES
			now.append(xf * Vector3(c.x + cos(ang) * r, y, c.y + sin(ang) * r))
		if i == 0 or i == shown.size():
			for k in SIDES:
				pts.append(now[k])
				pts.append(now[(k + 1) % SIDES])
		if i > 0:
			for k in range(0, SIDES, 2):
				pts.append(last[k])
				pts.append(now[k])
		last = now
	return pts


## The solid boxes of a trunk or stump for the mover: three crossed boxes, as
## round as eight sides, as thick as the trunk at chest height all the way up.
## They don't thin upward: a ledge every half metre could be climbed.
static func solid(e: Dictionary) -> Array[AABB]:
	var t := trunk(e)
	var xf: Transform3D = t["xf"]
	var h := float(e["height"])
	var r := float(e["radius"])
	var at: Vector3 = e["pos"]
	if e["type"] == "tree":
		var sc := xf.basis.get_scale().y
		for ring: Array in t["rings"]:
			if float(ring[1]) * sc >= 1.0:
				at = xf * Vector3(float(ring[2]), float(ring[0]), float(ring[3]))
				r = clampf(float(ring[4]) * sc, r * 0.6, r * 1.5)
				break
	var out: Array[AABB] = []
	for k: Vector2 in [Vector2(1.0, 0.41), Vector2(0.41, 1.0), Vector2(0.71, 0.71)]:
		out.append(AABB(Vector3(at.x - r * k.x, (e["pos"] as Vector3).y, at.z - r * k.y), Vector3(2.0 * r * k.x, h, 2.0 * r * k.y)))
	return out


# --- animals ----------------------------------------------------------------

## The parts of animal or carcass `e` in its own frame (nose along +z), at its
## full size: {"parts": [[Transform3D (a turn and a place), AABB], ...],
## "bound": AABB round them all, "reach": metres from its middle to the
## furthest corner, "pad"}. Kept per species, age and butchery step.
static func animal(e: Dictionary) -> Dictionary:
	var dead := str(e["type"]) == "carcass"
	var steps := Butchery.steps(e).size() if dead else 0
	var key := "%s|%s|%s" % [e["species"], Husbandry.is_young(e), "%d/%d" % [int(e.get("step", 0)), steps] if dead else ""]
	var kept := _cache("animals")
	if kept.has(key):
		return kept[key]
	var parts := []
	var model := AnimalModels.build(e, steps)
	if model != null:
		if dead:
			model.scale = Vector3.ONE   # scaled with the live ones, by scale_of
		_gather(model, Transform3D.IDENTITY, parts)
		model.free()
	if parts.is_empty():   # no model: its size, turned
		var s: Array = Animals.spec(e["species"]).get("size", [0.4, 0.3, 0.2])
		var y := maxf(0.12, float(s[1]) * (0.5 if dead else 1.0))
		parts.append([Transform3D.IDENTITY, AABB(Vector3(-float(s[2]) * 0.5, 0.0, -float(s[0]) * 0.5), Vector3(float(s[2]), y, float(s[0])))])
	var bound := AABB()
	for i in parts.size():
		var b: AABB = (parts[i][0] as Transform3D) * (parts[i][1] as AABB)
		bound = b if i == 0 else bound.merge(b)
	var out := {"parts": parts, "bound": bound, "pad": maxf(0.0, (ANIMAL_MIN_M - bound.size[bound.size.min_axis_index()]) * 0.5),
		"reach": maxf(bound.position.length(), bound.end.length()) + bound.size.length() * 0.5}
	kept[key] = out
	return out


## Every species' shape, behind the loading screen (EntityViews.prewarm_models):
## up to a millisecond each the first time.
static func prewarm() -> void:
	for sp: String in Animals.cfg("species"):
		animal({"type": "animal", "species": sp, "id": 1})


static func _gather(n: Node, xf: Transform3D, out: Array) -> void:
	for c in n.get_children():
		if not c is Node3D or not (c as Node3D).visible:
			continue
		var cx := xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var b := (c as MeshInstance3D).mesh.get_aabb()
			var s := cx.basis.get_scale().abs()
			var turn := cx.basis.orthonormalized()
			out.append([Transform3D(turn, cx * b.get_center()), AABB(-b.size * s * 0.5, b.size * s)])
		_gather(c, cx, out)


## Where animal or carcass `e` stands as drawn (riding the waves, sunk down
## when it has bedded down), turned.
static func animal_xf(e: Dictionary) -> Transform3D:
	var at: Vector3 = e["pos"]
	if e["type"] == "animal":
		at.y += SeaWaves.lift_of(e)
		if str(e.get("state", "")) == "bed":
			at.y -= Animals.size_of(e).y * 0.35   # EntityViews' lie_drop
	return Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), at)


## Where a ray first meets animal or carcass `e`, or null; every part `grow`
## metres bigger on each side (the aim slack of blows and shots).
static func animal_hit(e: Dictionary, origin: Vector3, dir: Vector3, grow := 0.0) -> Variant:
	var a := animal(e)
	var sc := Husbandry.scale_of(e)
	var far := float(a["reach"]) * sc + grow + ANIMAL_MIN_M
	var v := (e["pos"] as Vector3) - origin
	var along := v.dot(dir)
	var lift := 0.0 if e["type"] == "carcass" else absf(SeaWaves.lift_of(e))
	if along < -far - lift or v.length_squared() - along * along > (far + lift) * (far + lift):
		return null
	var xf := animal_xf(e)
	# In its own frame at full size.
	var o := ((origin - xf.origin) * xf.basis) / sc
	var d := dir * xf.basis
	var g := grow / sc + float(a["pad"])
	if not (a["bound"] as AABB).grow(g).has_point(o) and (a["bound"] as AABB).grow(g).intersects_ray(o, d) == null:
		return null
	var best := INF
	var at := Vector3.ZERO
	for p: Array in a["parts"]:
		var pxf: Transform3D = p[0]
		var box := (p[1] as AABB).grow(g)
		var po := (o - pxf.origin) * pxf.basis
		var hit = po if box.has_point(po) else box.intersects_ray(po, d * pxf.basis)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_squared_to(po)
		if dist < best:
			best = dist
			at = pxf * (hit as Vector3)
	return null if best == INF else xf * (at * sc)


# --- things set down --------------------------------------------------------

## [where its box stands, turned as it is drawn; the box in that frame], or []
## for a thing whose upright box (EntityManager.aabb_of) already fits.
static func placed(e: Dictionary) -> Array:
	var p: Vector3 = e["pos"]
	match str(e["type"]):
		"vessel":
			var item := str((e.get("stack", {}) as Dictionary).get("item", ""))
			if e.has("dir") and e.has("radius") and not VesselModels.has_model(item):
				var d: Vector3 = e["dir"]   # hollowed where its log lay (PieceMeshes.trough_mesh)
				var r := float(e["radius"])
				var l := float(e.get("length", 1.0))
				return [Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), p), AABB(Vector3(-l * 0.5, 0, -r), Vector3(l, r * 1.4, 2.0 * r))]
			return _boxed("vessel." + item, 0.0, p)
		"storage":
			if Storage.is_pit(e):
				return []
			var yaw := float(e.get("yaw", 0.0))
			if Canoes.is_canoe(e):
				var half := Canoes.half_size(e)
				return [Transform3D(Basis(Vector3.UP, yaw), Canoes.place_now(e)), AABB(Vector3(-half.x, 0, -half.z), Vector3(2.0 * half.x, half.y, 2.0 * half.z))]
			if Carts.is_cart(e):
				var ch := Carts.HALF
				return [Transform3D(Basis(Vector3.UP, yaw), p), AABB(Vector3(-ch.x, 0, -ch.z), Vector3(2.0 * ch.x, ch.y, 2.0 * ch.z))]
			var rack := Storage.rack_of(e)
			if rack != "":
				var hs := RackModels.size_of(rack)
				return [Transform3D(Basis(Vector3.UP, yaw), p), AABB(Vector3(-hs.x, 0, -hs.z), Vector3(2.0 * hs.x, hs.y, 2.0 * hs.z))]
			return _boxed("storage." + str((e.get("item", {}) as Dictionary).get("item", "")), yaw if Haulers.is_hauler(e) else 0.0, p)
		"light", "beehive":
			return _boxed("%s.%s" % [e["type"], (e.get("stack", {}) as Dictionary).get("item", "")], 0.0, p)
		"trap":
			return _boxed("trap." + str(e.get("kind", "")), 0.0, p)
		"sluice":
			var f: Array = e.get("facing", [0.0, 1.0])
			return [Transform3D(Basis(Vector3.UP, atan2(float(f[0]), float(f[1]))), p), AABB(Vector3(-0.21, 0.0, -0.6), Vector3(0.42, 0.27, 1.2))]
		"remains":   # the body on its back, head along -z, its gear heaped beside it
			return [Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), p), AABB(Vector3(-0.35, 0.0, -1.8), Vector3(1.2, 0.35, 1.85))]
	return []


static func _boxed(key: String, yaw: float, p: Vector3) -> Array:
	var b = table("placed").get(key)
	if not b is Array:
		return []
	return [Transform3D(Basis(Vector3.UP, yaw), p), AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))]


# --- plants -----------------------------------------------------------------

## Plant `e`'s box at game hour `hours`: as wide and tall as it is drawn in the
## stage it is in, between the least that is easy to aim at and the most.
static func plant(e: Dictionary, hours: float) -> AABB:
	var sp := str(e.get("species", ""))
	var h := PlantGrowth.height(e, hours)
	var r := 0.3 * sqrt(maxf(h, 0.01) / 0.6)
	var b = table("plants").get("%s_%s" % [sp, PlantGrowth.stage(e, hours)])
	if b is Array:
		var ms := 0.92 + 0.16 * PlantGrowth.stand_hash(e, 9)   # as EntityViews draws it
		r = float(b[0]) * ms
		h = float(b[1]) * ms
	r = clampf(r * PLANT_FULL, PLANT_R.x, PLANT_R.y)
	h = clampf(h, PLANT_H.x, PLANT_H.y)
	return AABB((e["pos"] as Vector3) - Vector3(r, 0, r), Vector3(2.0 * r, h, 2.0 * r))


## A seaweed's box `b` where the water holds it up only `reach` metres
## (Sea.plant_reach): that tall, and wider by what lies out over the bed.
static func laid(b: AABB, reach: float) -> AABB:
	if reach >= b.size.y:
		return b
	var h := maxf(reach, LAID_H)
	var out := clampf(b.size.x * 0.5 + (b.size.y - h) * 0.5, PLANT_R.x, PLANT_R.y)
	var c := b.get_center()
	return AABB(Vector3(c.x - out, b.position.y, c.z - out), Vector3(2.0 * out, h, 2.0 * out))


# --- everything -------------------------------------------------------------

## Where a ray first meets entity `e` as it is drawn, or null (also when it
## starts inside it). Plants, logs, items and walking people are
## EntityManager.raycast's own.
static func ray_hit(e: Dictionary, origin: Vector3, dir: Vector3) -> Variant:
	match str(e["type"]):
		"tree":
			if not _near_line((e["pos"] as Vector3), origin, dir, TRUNK_BROAD_M + float(e["radius"])):
				return null
			return _trunk_hit(e, origin, dir)
		"stump":
			return _trunk_hit(e, origin, dir)
		"animal", "carcass":
			return animal_hit(e, origin, dir)
	if BuildSites.is_site(e):
		return BuildParts.ray_hit(e, origin, dir)   # its poles and marks, not the space between them
	var pb := placed(e)
	if not pb.is_empty():
		return box_hit(pb[0], pb[1], origin, dir)
	var box := EntityManager.aabb_of(e)
	return null if box.has_point(origin) else box.intersects_ray(origin, dir)


## Whether the line from `origin` along `dir` passes, seen from above, within
## `r` metres of `p` and not all behind.
static func _near_line(p: Vector3, origin: Vector3, dir: Vector3, r: float) -> bool:
	var v := Vector2(p.x - origin.x, p.z - origin.z)
	var d := Vector2(dir.x, dir.z)
	var l := d.length_squared()
	if v.length_squared() <= r * r:
		return true
	if l < 1e-9 or v.dot(d) < 0.0:
		return false
	var side := v.cross(d)
	return side * side <= r * r * l


## The lines of the aim outline round `e`, `grow` metres outside it, as pairs
## of points: one outline a thing (docs/design/aim-outlines.md), or empty for
## one drawn by its upright box.
static func outline(e: Dictionary, grow: float) -> PackedVector3Array:
	match str(e["type"]):
		"tree", "stump":
			return _trunk_lines(e, grow)
		"animal", "carcass":
			var a := animal(e)
			var sc := Husbandry.scale_of(e)
			var b: AABB = a["bound"]
			return _box_lines(animal_xf(e), AABB(b.position * sc, b.size * sc).grow(grow))
	var pb := placed(e)
	return PackedVector3Array() if pb.is_empty() else _box_lines(pb[0], (pb[1] as AABB).grow(grow))


static func _box_lines(xf: Transform3D, b: AABB) -> PackedVector3Array:
	var c := box_corners(xf, b)
	var out := PackedVector3Array()
	for i in 8:
		for bit: int in [1, 2, 4]:
			if i & bit == 0:
				out.append(c[i])
				out.append(c[i | bit])
	return out
