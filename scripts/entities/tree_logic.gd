class_name TreeLogic
extends RefCounted
## Trees are entities (not voxels). Felling is technique-based:
##  - Each chop cuts the side of the trunk facing you (8 sides).
##  - A notch is the first side cut to 30% of the required work.
##  - A clean fell = notch on the side you want it to fall, then a back cut
##    from the opposite side. The tree drops toward the notch (+-5 deg).
##  - Back cut from the wrong side, or no back cut: it goes roughly toward the
##    deepest cut (which is where you were standing). No notch at all: it
##    follows its natural lean. Each tree has a small random lean.
## Randomness is seeded from the tree id, so a co-op host gets the same result.

const SPECIES := {
	"oak": {"name": "Oak", "wood": "hardwood", "bark": Color(0.33, 0.27, 0.21), "conifer": false},
	"birch": {"name": "Birch", "wood": "hardwood", "bark": Color(0.85, 0.83, 0.78), "conifer": false},
	"pine": {"name": "Pine", "wood": "softwood", "bark": Color(0.45, 0.31, 0.22), "conifer": true},
	"spruce": {"name": "Spruce", "wood": "softwood", "bark": Color(0.36, 0.28, 0.23), "conifer": true},
	# M4.1 bow woods (question 26, Block: add species when an item needs them).
	"elm": {"name": "Elm", "wood": "hardwood", "bark": Color(0.36, 0.31, 0.26), "conifer": false},
	"yew": {"name": "Yew", "wood": "softwood", "bark": Color(0.5, 0.31, 0.24), "conifer": true},
	# The southern wildwood's trees (Block's biome list, number 5; questions 1561 and 1756).
	"beech": {"name": "Beech", "wood": "hardwood", "bark": Color(0.54, 0.55, 0.52), "conifer": false},
	"linden": {"name": "Linden", "wood": "hardwood", "bark": Color(0.33, 0.29, 0.24), "conifer": false},
	# The rest of the wildwood's trees (asked for by Kyle, 2026-12-23; questions 3302 and 3303).
	"ash": {"name": "Ash", "wood": "hardwood", "bark": Color(0.44, 0.43, 0.39), "conifer": false},
	"maple": {"name": "Maple", "wood": "hardwood", "bark": Color(0.41, 0.37, 0.31), "conifer": false},
	"hornbeam": {"name": "Hornbeam", "wood": "hardwood", "bark": Color(0.36, 0.37, 0.35), "conifer": false},
	"crab_apple": {"name": "Crab apple", "wood": "hardwood", "bark": Color(0.38, 0.32, 0.27), "conifer": false},
	"wild_cherry": {"name": "Wild cherry", "wood": "hardwood", "bark": Color(0.45, 0.27, 0.22), "conifer": false},
	# The floodplain's carr (Block's biome list, number 6): a wood that lasts under water.
	"alder": {"name": "Alder", "wood": "hardwood", "bark": Color(0.27, 0.25, 0.23), "conifer": false},
	# The taiga's deciduous conifer (Block's biome list, number 4): sheds its needles in autumn.
	"larch": {"name": "Larch", "wood": "softwood", "bark": Color(0.42, 0.29, 0.23), "conifer": true},
}
const SIDES := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]   # +x = east, -z = north
const NOTCH_SHARE := 0.3
const BACK_SHARE := 0.25


static func make_tree(species: String, pos: Vector3, height: float, radius: float,
		lean_dir := 0.0, lean_deg := 0.0) -> Dictionary:
	return {"type": "tree", "species": species, "pos": pos, "height": height,
		"radius": radius, "chops": 0, "required": int(ceil(8.0 + radius * 60.0)),
		"cuts": [0, 0, 0, 0, 0, 0, 0, 0], "notch": -1, "lean_dir": lean_dir, "lean": lean_deg}


static func side_of(tree_pos: Vector3, from_pos: Vector3) -> int:
	var a := atan2(from_pos.z - tree_pos.z, from_pos.x - tree_pos.x)
	return posmod(int(round(a / (TAU / 8.0))), 8)


static func side_angle(s: int) -> float:
	return s * TAU / 8.0


static func side_distance(a: int, b: int) -> int:
	var d := absi(a - b) % 8
	return mini(d, 8 - d)


static func notch_needed(tree: Dictionary) -> int:
	return int(ceil(int(tree["required"]) * NOTCH_SHARE))


static func back_cut(tree: Dictionary) -> int:
	var n: int = tree["notch"]
	if n < 0:
		return 0
	var total := 0
	for s in 8:
		if side_distance(s, n) >= 3:
			total += int(tree["cuts"][s])
	return total


## Register one chop from `from_pos`. Returns the side that was cut.
static func chop(tree: Dictionary, from_pos: Vector3) -> int:
	var s := side_of(tree["pos"], from_pos)
	tree["cuts"][s] = int(tree["cuts"][s]) + 1
	tree["chops"] = int(tree["chops"]) + 1
	if int(tree["notch"]) < 0 and int(tree["cuts"][s]) >= notch_needed(tree):
		tree["notch"] = s
	return s


## Fall direction and how well it went: [Vector3 dir, String quality].
static func fall_direction(tree: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tree.get("id", 0)) * 7349 + int(tree["chops"])
	var lean_dir: float = tree["lean_dir"]
	var lean_w: float = clampf(float(tree["lean"]) / 8.0, 0.0, 1.0)
	var n: int = tree["notch"]
	var base: float
	var spread: float      # random scatter, degrees
	var max_pull: float    # how far the lean can drag it, degrees
	var quality: String
	if n >= 0:
		base = side_angle(n)
		var back := back_cut(tree)
		if back >= int(ceil(int(tree["required"]) * BACK_SHARE)):
			quality = "clean"
			spread = 5.0
			max_pull = 3.0
		elif back > 0:
			quality = "rough"
			spread = 25.0
			max_pull = 12.0
		else:
			quality = "one-sided"
			spread = 35.0
			max_pull = 20.0
	else:
		quality = "uncontrolled"
		spread = 60.0
		max_pull = 0.0
		if float(tree["lean"]) >= 2.0:
			base = lean_dir
		else:
			var best := 0
			for s in 8:
				if int(tree["cuts"][s]) > int(tree["cuts"][best]):
					best = s
			base = side_angle(best)
	var pull := clampf(angle_difference(base, lean_dir), -deg_to_rad(max_pull), deg_to_rad(max_pull)) * lean_w
	var ang := base + pull + deg_to_rad(rng.randf_range(-spread, spread))
	return [Vector3(cos(ang), 0.0, sin(ang)), quality]


## Returns [stump, log] dictionaries for a tree falling along `dir`.
static func fell(tree: Dictionary, dir: Vector3) -> Array:
	var base: Vector3 = tree["pos"]
	var r: float = tree["radius"]
	var length: float = snappedf(float(tree["height"]) * 0.7, 0.25)
	var stump := {"type": "stump", "species": tree["species"], "pos": base, "radius": r, "height": 0.4}
	var lg := {"type": "log", "species": tree["species"], "condition": "green",
		"pos": base + Vector3(0, 0.4, 0), "dir": dir.normalized(), "length": length, "radius": r * 0.92}
	return [stump, lg]


static func log_aabb(e: Dictionary) -> AABB:
	var start: Vector3 = e["pos"]
	var end: Vector3 = start + (e["dir"] as Vector3) * float(e["length"])
	var r: float = e["radius"]
	var lo := Vector3(minf(start.x, end.x) - r, start.y - r, minf(start.z, end.z) - r)
	var hi := Vector3(maxf(start.x, end.x) + r, start.y + r, maxf(start.z, end.z) + r)
	return AABB(lo, hi - lo)


## Where a ray first meets a fallen log, treated as the cylinder it is drawn
## as (its axis from pos along dir, flat ends), or null. The log's AABB is
## only a broad bound: a log lying across the axes filled a square several
## metres wide, so it was hit from far off its trunk (M6 playtest bug).
## Returns null when the ray starts inside the log, as raycast skips those.
static func log_ray_hit(e: Dictionary, origin: Vector3, dir: Vector3) -> Variant:
	var a: Vector3 = e["pos"]
	var length: float = e["length"]
	var u: Vector3 = (e["dir"] as Vector3).normalized()
	var r: float = e["radius"]
	var w := origin - a
	var ws := w.dot(u)
	var ds := dir.dot(u)
	var wp := w - u * ws
	var dp := dir - u * ds
	if wp.length_squared() <= r * r and ws >= 0.0 and ws <= length:
		return null
	var best := INF
	var qa := dp.length_squared()
	if qa > 1e-9:
		var qb := 2.0 * wp.dot(dp)
		var qc := wp.length_squared() - r * r
		var disc := qb * qb - 4.0 * qa * qc
		if disc >= 0.0:
			var t := (-qb - sqrt(disc)) / (2.0 * qa)
			var s := ws + t * ds
			if t >= 0.0 and s >= 0.0 and s <= length:
				best = t
	if absf(ds) > 1e-9:
		for cap in [0.0, length]:
			var t: float = (float(cap) - ws) / ds
			if t >= 0.0 and t < best and (wp + dp * t).length_squared() <= r * r:
				best = t
	if best == INF:
		return null
	return origin + dir * best


## The point of a fallen log's axis (widened by its radius) nearest to p:
## for reach checks.
static func log_closest(e: Dictionary, p: Vector3) -> Vector3:
	var a: Vector3 = e["pos"]
	var u: Vector3 = (e["dir"] as Vector3).normalized()
	var s := clampf((p - a).dot(u), 0.0, float(e["length"]))
	var c := a + u * s
	var off := p - c
	var r: float = e["radius"]
	if off.length() > r:
		off = off.normalized() * r
	return c + off


## The 8 corners of the box a fallen log fills along its own axis (for the
## aim highlight).
static func log_corners(e: Dictionary) -> Array:
	var a: Vector3 = e["pos"]
	var u: Vector3 = (e["dir"] as Vector3).normalized()
	var side := u.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(u).normalized()
	var r: float = e["radius"]
	var l: float = e["length"]
	var out := []
	for i in 8:
		out.append(a + u * (l * (i & 1)) + side * (r * (((i >> 1) & 1) * 2 - 1)) + up * (r * (((i >> 2) & 1) * 2 - 1)))
	return out


## One-line felling status for the HUD, from the viewer's position.
static func cut_status(tree: Dictionary, viewer: Vector3) -> String:
	var here := side_of(tree["pos"], viewer)
	var n: int = tree["notch"]
	var line := "cut %d/%d, you are on the %s side" % [tree["chops"], tree["required"], SIDES[here]]
	if n < 0:
		return line + "  -  notch: cut %d more on the side it should fall toward" % (notch_needed(tree) - int(tree["cuts"][here]))
	var need := int(ceil(int(tree["required"]) * BACK_SHARE))
	if side_distance(here, n) >= 3:
		return line + "  -  notch faces %s, back cut %d/%d" % [SIDES[n], back_cut(tree), need]
	return line + "  -  notch faces %s; back-cut from the %s side" % [SIDES[n], SIDES[(n + 4) % 8]]


static func describe(e: Dictionary) -> String:
	var sp: Dictionary = SPECIES[e["species"]]
	match e["type"]:
		"tree":
			var n: int = e["notch"]
			return "%s tree (%s) - %s tall, trunk %s, leans %.0f deg. Chopped %d/%d. %s" % [sp["name"], sp["wood"],
				Units.length(float(e["height"])), Units.small(float(e["radius"]) * 200.0), e["lean"], e["chops"], e["required"],
				("Notch faces %s." % SIDES[n]) if n >= 0 else "No notch yet."]
		"log":
			var cond: String = GameData.condition("wood", str(e.get("condition", "green"))).get("name", str(e.get("condition", "green")))
			return "%s log (%s) - %s. %s long, %s across." % [sp["name"], sp["wood"],
				cond, Units.length(float(e["length"]), 2), Units.small(float(e["radius"]) * 200.0)]
		"stump":
			return "%s stump" % sp["name"]
	return ""
