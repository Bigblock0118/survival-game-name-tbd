class_name SnowTrails
extends RefCounted
## Trails pressed into deep snow (Kyle, 2026-12-28: "maybe we should leave a
## trail in the snow"; first draft). Walking through snow at least "from_cm"
## deep presses a path into it, a couple of 25 cm cells wide; every time the
## same path is walked again it goes deeper, up to "most" of the snow. New
## snow falling and the snow that drifts in fill it again, and a thaw takes it
## with the snow. Players and land animals leave them, light animals hardly
## any ("sink"). The snow layer near the camera is drawn with the path in it
## (SnowTrailViews) and footprints lie at its bottom (FootprintViews). A path
## slows a walker only by the snow left in it (`walk_ease`; Kyle, question
## 109702).
##
## GameAuthority.trails "snow": Vector2i column -> [the pressed cells (4 by 4,
## bit x + 4 z), how far they lie below the snow round them in cm, the game
## hour that was so, the height of the ground]. Nothing ticks: `groove` works
## out how much has filled in since. Set and dropped through `Trails.put` and
## `Trails.drop`, so co-op clients get it by place with the rest. Numbers in
## data/climate.json "snow_trail". `press` and `fade` run on the host only
## (from `Trails`).

const MASK := 0
const GROOVE := 1
const HOUR := 2
const Y := 3

const CELLS := 4             # a column's cells along a side
const CELL_M := 0.25
const STRIDE_M := 0.2        # a longer move is pressed in steps of this
const AHEAD_M := 0.55        # past the snow a walker's own feet have just pressed
const STEP_M := 1.05         # a path this much higher or lower ahead still counts
const GONE_CM := 0.5         # a path shallower than this has filled in
const FADE_CHECKS := 500     # columns `fade` looks at in one call


static func cfg() -> Dictionary:
	return GameData.climate("snow_trail")


## Every trodden column, oldest first.
static func all(a: GameAuthority) -> Dictionary:
	return a.trails.get("snow", {})


## The path cells a walker's feet press on column k when standing at (x, z).
static func cells_under(k: Vector2i, x: float, z: float, r: float) -> int:
	var mask := 0
	for cz in CELLS:
		for cx in CELLS:
			var dx := k.x + (cx + 0.5) * CELL_M - x
			var dz := k.y + (cz + 0.5) * CELL_M - z
			if dx * dx + dz * dz <= r * r:
				mask |= 1 << (cx + cz * CELLS)
	return mask


## The cell of its column that (x, z) lies in, as a mask.
static func cell_bit(x: float, z: float) -> int:
	return 1 << (floori(fposmod(x, 1.0) / CELL_M) + floori(fposmod(z, 1.0) / CELL_M) * CELLS)


## `walker` went from `from` to `to` (feet positions): press the snow along
## the way. Called at every move, so it leaves at once unless the walker came
## onto another cell.
static func press(a: GameAuthority, walker: String, from: Vector3, to: Vector3) -> void:
	if Climate.is_fixed() or a.clock == null:
		return
	if floori(from.x / CELL_M) == floori(to.x / CELL_M) and floori(from.z / CELL_M) == floori(to.z / CELL_M):
		return
	var kind := Footprints.kind(walker)
	if kind.is_empty():
		return
	var c := cfg()
	var w := a.world
	if Snow.lying_cm(w, to, a.clock.hours) < float(c["from_cm"]) or absf(w.ground_height_at(to.x, to.z, to.y + 0.3) - to.y) > 0.1:
		return   # thin snow takes only prints; in the air or swimming
	var sink := float((c["sink"] as Dictionary).get(walker, 1.0))
	var r := clampf(float(kind["size_m"]) * 0.5, CELL_M * 0.6, float(c["width_m"]) * 0.5)
	var steps := maxi(1, ceili(Vector2(to.x - from.x, to.z - from.z).length() / STRIDE_M))
	var was := Vector2i(floori(from.x), floori(from.z))
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		var k := Vector2i(floori(p.x), floori(p.z))
		for dz in range(floori(p.z - r) - k.y, floori(p.z + r) - k.y + 1):
			for dx in range(floori(p.x - r) - k.x, floori(p.x + r) - k.x + 1):
				var n := k + Vector2i(dx, dz)
				var mask := cells_under(n, p.x, p.z, r)
				if n == k:
					mask |= cell_bit(p.x, p.z)
				if mask != 0:
					_press_column(a, n, mask, to.y, sink, k != was and n == k, cell_bit(p.x, p.z))
		was = k


## Press `mask` of column k. `entered`: the walker has just come onto it, and
## goes deeper if the cell under them (`at`) was trodden already.
static func _press_column(a: GameAuthority, k: Vector2i, mask: int, feet_y: float, sink: float, entered: bool, at: int) -> void:
	var w := a.world
	var y := w.ground_height_at(k.x + 0.5, k.y + 0.5, feet_y + 0.6)
	if absf(y - feet_y) > 0.6:
		return   # the top of a bank beside the path, or its foot
	var depth := Snow.lying_cm(w, Vector3(k.x + 0.5, y, k.y + 0.5), a.clock.hours)
	var c := cfg()
	if depth < float(c["from_cm"]):
		return
	var old: Array = all(a).get(k, [])
	var before := 0.0
	var had := 0
	if not old.is_empty():
		before = groove(a, k, old)
		if before > 0.0 and absf(float(old[Y]) - y) < 0.1:
			had = int(old[MASK])
		else:
			before = 0.0
	var deep := maxf(before, depth * float(c["first"]) * sink)
	if entered and (had & at) != 0:
		deep = maxf(deep, before + depth * float(c["again"]) * sink)
	deep = minf(deep, depth * float(c["most"]))
	if (had | mask) == had and deep - before < 0.05:
		return   # nothing new
	Trails.drop(a, "snow", k)
	while all(a).size() >= int(c["max"]):
		Trails.drop(a, "snow", all(a).keys()[0])
	Trails.put(a, "snow", k, [had | mask, deep, a.clock.hours, y])


## How far (cm) the path on column k lies below the snow round it now: less
## than when it was trodden by the snow that has fallen since and by what
## drifts in, and never more than "most" of the snow left. 0 when it is gone.
static func groove(a: GameAuthority, k: Vector2i, p: Array) -> float:
	var now := a.clock.hours
	var from := float(p[HOUR])
	var g := float(p[GROOVE]) - maxf(0.0, now - from) * float(cfg()["fill_cm_per_h"])
	if g < GONE_CM or from < Snow.anchor_hour(now):
		return 0.0   # filled in, or from before last summer
	var at := _snow_near(a, Vector3(k.x + 0.5, float(p[Y]), k.y + 0.5))
	var fell: Dictionary = at["fell"]
	var slot := floori(from * 4.0)
	if not fell.has(slot):
		fell[slot] = Snow.fallen_cm(slot / 4.0, now, float(at["lat"]), float(at["cool"]))
	g = minf(g - float(fell[slot]) * float(cfg()["new_snow_fill"]), float(at["depth"]) * float(cfg()["most"]))
	return g if g >= GONE_CM else 0.0


## The snow lying round `pos` now: {"lat", "cool", "depth", "fell" (by the
## quarter hour, the snow fallen since)}, kept for each degree of latitude and
## 4 m of height until the clock's next step of a minute or so.
static func _snow_near(a: GameAuthority, pos: Vector3) -> Dictionary:
	var kept: Dictionary = a.get_meta("snow_trail_now", {})
	var slot := floori(a.clock.hours * 40.0)
	if int(kept.get("slot", -1)) != slot or bool(kept.get("fixed", false)) != Climate.is_fixed() or int(kept.get("seed", 0)) != Climate.weather_seed():
		kept = {"slot": slot, "fixed": Climate.is_fixed(), "seed": Climate.weather_seed(), "at": {}}
		a.set_meta("snow_trail_now", kept)
	var lat := Climate.latitude_at(a.world, pos)
	var key := Vector2i(roundi(lat * 10.0), floori(pos.y / 4.0))
	var at: Dictionary = kept["at"]
	if not at.has(key):
		var cool := Climate.cool_at(a.world, pos)
		at[key] = {"lat": lat, "cool": cool, "depth": Snow.depth_cm(a.clock.hours, lat, cool), "fell": {}}
	return at[key]


## How far (cm) the snow is pressed down right at `pos`: 0 off the path, or
## when its ground lies more than `reach` above or below.
static func groove_at(a: GameAuthority, pos: Vector3, reach := 0.1) -> float:
	var k := Vector2i(floori(pos.x), floori(pos.z))
	var p: Array = all(a).get(k, [])
	if p.is_empty() or (int(p[MASK]) & cell_bit(pos.x, pos.z)) == 0 or absf(float(p[Y]) - pos.y) > reach:
		return 0.0
	return groove(a, k, p)


## How much faster than through untouched snow a walker at `pos` going along
## `move` goes (1 off a path), on top of `Snow.walk_mult`: a path slows by the
## snow left in it (Kyle, question 109702). Read just ahead of the feet, since
## the snow under them is always pressed: breaking a new path stays slow.
static func walk_ease(a: GameAuthority, pos: Vector3, move: Vector3) -> float:
	var m := Vector3(move.x, 0.0, move.z)
	if a.clock == null or all(a).is_empty() or m.length_squared() < 0.0001:
		return 1.0
	var pressed := groove_at(a, pos + m.normalized() * AHEAD_M, STEP_M)
	if pressed <= 0.0:
		return 1.0
	var d := Snow.lying_cm(a.world, pos, a.clock.hours)
	return Snow.depth_mult(maxf(0.0, d - pressed)) / Snow.depth_mult(d)


## Forget the paths that have filled in (from `Trails.fade`, once a game
## hour): the next FADE_CHECKS columns each time, so a long log costs no more.
static func fade(a: GameAuthority) -> int:
	var keys := all(a).keys()
	if keys.is_empty():
		return 0
	var from := int(a.get_meta("snow_trail_next", 0))
	if from >= keys.size():
		from = 0
	var gone := 0
	for i in range(from, mini(from + FADE_CHECKS, keys.size())):
		if groove(a, keys[i], all(a)[keys[i]]) <= 0.0:
			Trails.drop(a, "snow", keys[i])
			gone += 1
	a.set_meta("snow_trail_next", from + FADE_CHECKS - gone)
	return gone


static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db["climate"] as Dictionary).get("snow_trail", {})
	for n in ["from_cm", "first", "again", "most", "width_m", "fill_cm_per_h", "new_snow_fill", "max"]:
		if float(c.get(n, 0.0)) <= 0.0:
			errors.append("climate.json snow_trail: %s must be above 0" % n)
	if float(c.get("most", 0.0)) > 1.0 or float(c.get("first", 0.0)) > float(c.get("most", 0.0)):
		errors.append("climate.json snow_trail: first must be at most 'most', and that at most 1")
	var walkers: Dictionary = (db["animals"].get("footprints", {}) as Dictionary).get("walkers", {})
	var sinks: Dictionary = c.get("sink", {})
	for wk: String in sinks:
		if not walkers.has(wk):
			errors.append("climate.json snow_trail: '%s' in sink leaves no footprints" % wk)
		elif float(sinks[wk]) < 0.0 or float(sinks[wk]) > 1.0:
			errors.append("climate.json snow_trail: sink of '%s' must be 0 to 1" % wk)
