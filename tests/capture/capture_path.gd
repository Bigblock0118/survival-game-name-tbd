extends RefCounted
## Camera paths for the trailer capture tool (tests/capture/capture_shots.gd;
## asked for by Block, 2026-12-23: "Auto-capture tool on your PC"). Pure
## maths, no game state, so the smoke test can check it without a world.
##
## A shot's camera is a list of keys, each an eye and a point to look at,
## written in the frame of a spot: `f` metres along the spot's forward
## direction, `s` metres to its right, `u` metres above the ground under that
## point. `lf`, `ls`, `lu` place the look-at point the same way. The keys are
## spaced evenly over the shot and joined with a Catmull-Rom curve, and the
## shot eases in and out so the camera never starts or stops with a jerk.

const SEASONS := {"spring": 0, "summer": 1, "autumn": 2, "winter": 3}


## 0..1 time with a gentle start and end (smootherstep). `ease_amt` 0 is
## linear, 1 full easing.
static func eased(t: float, ease_amt := 1.0) -> float:
	var c := clampf(t, 0.0, 1.0)
	var s := c * c * c * (c * (c * 6.0 - 15.0) + 10.0)
	return lerpf(c, s, clampf(ease_amt, 0.0, 1.0))


## Point on a Catmull-Rom curve through `pts` at 0..1 (evenly spaced keys;
## the ends are held). One point gives that point; two give a straight line.
static func curve(pts: Array, t: float) -> Vector3:
	var n := pts.size()
	if n == 0:
		return Vector3.ZERO
	if n == 1:
		return pts[0]
	var x := clampf(t, 0.0, 1.0) * float(n - 1)
	var i := mini(floori(x), n - 2)
	var u := x - float(i)
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, n - 1)]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


## The right-hand direction of a level forward direction.
static func side_of(fwd: Vector3) -> Vector3:
	return Vector3(-fwd.z, 0.0, fwd.x)


## A key's horizontal place in the world from its spot (origin, forward) and
## its offsets along and across. Height is added by the caller, who knows the
## ground.
static func flat_point(origin: Vector3, fwd: Vector3, along: float, across: float) -> Vector3:
	var p := origin + fwd * along + side_of(fwd) * across
	p.y = origin.y
	return p


## Keys of an orbit: `deg` degrees round the spot at radius `r`, starting
## `start_deg` from behind the spot (behind = looking along its forward),
## `steps` keys, eye `u` and look-at `lu` above the ground.
static func orbit_keys(o: Dictionary) -> Array:
	var keys: Array = []
	var r := float(o.get("r", 10.0))
	var deg := float(o.get("deg", 60.0))
	var start := deg_to_rad(float(o.get("start_deg", 0.0)))
	var steps := maxi(int(o.get("steps", 6)), 2)
	for i in steps:
		var a := start + deg_to_rad(deg) * float(i) / float(steps - 1)
		keys.append({"f": -cos(a) * r, "s": sin(a) * r, "u": float(o.get("u", 2.0)),
			"lf": float(o.get("lf", 0.0)), "ls": 0.0, "lu": float(o.get("lu", 1.0))})
	return keys


## The season index (0 spring to 3 winter) of a shot's "season", a name or a
## number; -1 when it has none.
static func season_index(v: Variant) -> int:
	if v == null:
		return -1
	if v is String:
		return int(SEASONS.get(str(v).to_lower(), -1))
	return clampi(int(v), 0, 3)


## What is wrong with one shot of the list, or "" when it can be filmed.
static func check_shot(sh: Dictionary, spots: Array) -> String:
	if str(sh.get("name", "")) == "":
		return "a shot has no name"
	var nm := str(sh["name"])
	if not spots.has(str(sh.get("spot", "spawn"))):
		return "%s: unknown spot %s" % [nm, str(sh.get("spot"))]
	if float(sh.get("seconds", 0.0)) <= 0.0:
		return "%s: seconds must be above 0" % nm
	var keys: Variant = sh.get("keys", null)
	if sh.has("orbit"):
		if not (sh["orbit"] is Dictionary):
			return "%s: orbit must be an object" % nm
	elif not (keys is Array) or (keys as Array).is_empty():
		return "%s: needs keys or an orbit" % nm
	if sh.has("season") and season_index(sh["season"]) < 0:
		return "%s: unknown season %s" % [nm, str(sh["season"])]
	if not ["ground", "spot"].has(str(sh.get("heights", "ground"))):
		return "%s: heights must be ground or spot" % nm
	var t: Variant = sh.get("time", 12.0)
	if t is String and not ["sunrise", "sunset", "noon", "midnight"].has(str(t)):
		return "%s: time must be an hour or sunrise, sunset, noon or midnight" % nm
	return ""
