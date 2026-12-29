class_name SeaPlaces
extends RefCounted
## Two places of the sea with a spot of their own (asked for by Kyle,
## 2026-12-28, since the sea "feels empty"): fishing banks far out and lagoons
## behind a pebble bar on the shore. Boulder reefs, the third he picked, are
## patches of the sea bed and live in SeaBiomes.
##
## A fishing bank is a broad rise of the open sea's floor, its middle BANK_OUT or more
## from the shore: a shoulder BANK_SHOULDER deep, which adult cod keep to,
## with a rocky knoll in its middle that comes up to KNOLL_DEPTH and grows
## kelp. Fish crowd over it (SeaPlaceLife), gannets dive on them (BankLife), and
## porpoises and grey seals come to feed.
##
## A lagoon lies just in from the mainland's shore, following it: a bar of
## pebbles BAR_M wide, then still salt water up to LAGOON_DEEP deep. It takes no
## tide and no waves, so it is warm in summer and holds young fish and swans.
##
## Each is a Vector4(x, z, radius, kind) in the list `Basins.seas_for` gives,
## its kind (BANK_W, LAGOON_W) below the shoals' and reefs', worked out from
## the seed alone. Static: worker threads call it.

const BANK_W := -3.0
const LAGOON_W := -4.0
const SALT := 9400

const BANK_R := [75.0, 115.0]        # a bank's radius
const BANK_OUT := 235.0              # its middle lies at least this far out from any shore, an island's too
const BANK_TRIES := 40               # spots looked at; the one furthest from land wins
const BANK_SHOULDER := 23.0          # the depth of its broad top (cod keep to 20 m and more, the tide counted)
const KNOLL_DEPTH := 8.0             # the depth at the top of the knoll in its middle
const KNOLL_SHARE := 0.38            # the knoll's share of the bank's radius
const TROUGH_DEPTH := 32.0           # the deep water round it, so it stands out where the sea is only a shelf
const TROUGH_TO := 1.7               # that reaches this many of its radii out
const TROUGH_SHORE := [90.0, 190.0]  # and fades out toward a shore between these distances

const LAGOON_R := [55.0, 95.0]       # half its length along the shore
const LAGOON_WIDE := 0.5             # its width at the middle, a share of that
const LAGOON_TRIES := 10
const LAGOON_SECOND := 0.45          # the chance a sea basin has a second one
const BAR_M := 13.0                  # the pebble bar between it and the sea
const BAR_HIGH := 1.0                # the bar's crest over the beach's level
const LAGOON_DEEP := 2.5
const LAGOON_SLOPE_M := 9.0          # the bed falls to that over this far from its edge
const LAGOON_RIM_M := 9.0            # the land behind comes down to it over this far
const LAGOON_RIVER_M := 14.0         # no lagoon water nearer a river, stream or pond


# --- where they lie --------------------------------------------------------

## The fishing banks and lagoons of sea basin b. Static.
static func places_of(b: Vector2i, s: int) -> PackedVector4Array:
	var got = Basins._memo_get("places", b, s)
	if got != null:
		return got
	return Basins._memo_put("places", b, s, _places_of(b, s))


static func _places_of(b: Vector2i, s: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	if not Basins.is_sea(b, s):
		return out
	var l := Basins.lake(b, s)
	# One bank a basin, on the spot furthest from any land of those tried.
	var isles := Basins.islands_of(b, s)
	var best := Vector2.ZERO
	var best_out := BANK_OUT
	for t in BANK_TRIES:
		var a := WorldGenerator.hash3(b.x + t * 7, SALT, b.y, s) * TAU
		var from_mid := (l.z - Basins.SEA_WOBBLE - BANK_OUT) * sqrt(WorldGenerator.hash3(b.x + t * 7, SALT + 2, b.y, s))
		var at := Vector2(l.x, l.y) + Vector2(cos(a), sin(a)) * from_mid
		var out_m := l.z - Basins.SEA_WOBBLE - from_mid
		for isle in isles:
			out_m = minf(out_m, at.distance_to(Vector2(isle.x, isle.y)) - isle.z * (1.0 + Basins.ISLE_WOBBLE))
		if out_m > best_out:
			best_out = out_m
			best = at
	if best != Vector2.ZERO:
		out.append(Vector4(best.x, best.y, lerpf(float(BANK_R[0]), float(BANK_R[1]), WorldGenerator.hash3(b.x, SALT + 1, b.y, s)), BANK_W))
	# A lagoon or two on sandy stretches of its shore, off the shoals and
	# skerries.
	var others := Basins.shoals_of(b, s).duplicate()   # its own copy: the list is kept (Basins._memo_get)
	others.append_array(Basins.skerries_of(b, s))
	var want := 2 if WorldGenerator.hash3(b.x, SALT + 3, b.y, s) < LAGOON_SECOND else 1
	var sheets := Basins._sheets(Rect2(Basins.cell_min(b), Vector2.ONE * Basins.CELL), s)
	# Toward the land beside it: the open sea's other bearings have no shore.
	var land := Basins._land_sides(b, s)
	for t in LAGOON_TRIES if not land.is_empty() else 0:
		if want <= 0:
			break
		var a := land[t % land.size()] + (WorldGenerator.hash3(b.x + t * 11, SALT + 4, b.y, s) - 0.5) * 1.2
		var shore := Basins._shore_on(l, Vector2(cos(a), sin(a)), s, sheets)
		if shore.x == INF:
			continue
		var r := lerpf(float(LAGOON_R[0]), float(LAGOON_R[1]), WorldGenerator.hash3(b.x + t * 11, SALT + 5, b.y, s))
		var ok := true
		var along := Vector2(-sin(a), cos(a))
		for k in range(-1, 2):
			var q := shore + along * r * 0.6 * k
			ok = ok and TidePools.rocky(q.x, q.y, s) < TidePools.ROCKY_FROM - 0.05
		for o in others:
			ok = ok and shore.distance_to(Vector2(o.x, o.y)) > r + o.z + 20.0
		for o in out:
			ok = ok and (o.w != LAGOON_W or shore.distance_to(Vector2(o.x, o.y)) > r + o.z + 60.0)
		if ok:
			out.append(Vector4(shore.x, shore.y, r, LAGOON_W))
			want -= 1
	return out


## The place of `kind` (BANK_W or LAGOON_W) nearest `from` (x, z), or
## Vector4(INF, INF, 0, 0) with none within `reach` basins (the F6 panel, tests).
static func nearest(s: int, from: Vector2, kind: float, reach := 5) -> Vector4:
	var b0 := Basins.cell_of(from.x, from.y)
	var best := Vector4(INF, INF, 0.0, 0.0)
	var best_d := INF
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			for c in places_of(b0 + Vector2i(dx, dz), s):
				var d := from.distance_to(Vector2(c.x, c.y))
				if c.w == kind and d < best_d:
					best_d = d
					best = c
	return best


## The nearest "bank", "boulders" or "lagoon" from `from`: a spot over the
## knoll, over a deep part of a reef, or on the crest of the pebble bar;
## Vector2(INF, INF) with none in reach.
static func nearest_named(world: VoxelWorld, kind: String, from: Vector2) -> Vector2:
	var s := world.world_seed
	if kind == "bank":
		var b := nearest(s, from, BANK_W)
		return Vector2(b.x, b.y)
	if kind == "lagoon":
		var l := nearest(s, from, LAGOON_W)
		if l.x == INF:
			return Vector2.INF
		var in_dir := Vector2.ZERO
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16.0)
			in_dir += d * Basins.sea_dist_at(l.x + d.x * 8.0, l.y + d.y * 8.0, s)
		return Vector2(l.x, l.y) + in_dir.normalized() * 6.0
	# Boulder reefs: rings out from `from`, or from the shore nearest it on
	# land, by the patches alone first, since the shore's distance is slower
	# to work out.
	if Basins.sea_dist_at(from.x, from.y, s) > 0.0:
		from = Sea.nearest_shore(world, from)
		if from.x == INF:
			return Vector2.INF
	var well_out := float(SeaBiomes.BOULDER_OUT[0]) + 1.0
	var r := 0.0
	while r < 4000.0:
		var n := maxi(1, int(r * 0.3))
		for k in n:
			var p := from + Vector2.from_angle(k * TAU / n) * r
			if SeaBiomes.in_boulders(p.x, p.y, well_out, s) and bank_at(world, p.x, p.y).z <= 0.0:
				var out_m := -Basins.sea_dist_at(p.x, p.y, s)
				var broad := true   # well inside one, not on a scrap of rock
				for d in 4:
					var q := p + Vector2.from_angle(d * PI * 0.5) * 9.0
					broad = broad and SeaBiomes.in_boulders(q.x, q.y, out_m - 12.0, s) and SeaBiomes.in_boulders(q.x, q.y, out_m + 12.0, s)
				if broad:
					return p
		r += 20.0
	return Vector2.INF


# --- fishing banks ----------------------------------------------------------

## How far up a bank (x, z) is: x 0 at its foot to 1 on its shoulder, y 0 at
## the knoll's foot to 1 at its top, z how much of the trough round it lies
## here. Zero away from every bank.
static func bank_lift(seas: PackedVector4Array, x: float, z: float) -> Vector3:
	for c in seas:
		if c.w != BANK_W:
			continue
		var d := Vector2(x, z).distance_to(Vector2(c.x, c.y)) / c.z
		if d >= TROUGH_TO:
			continue
		var th := atan2(z - c.y, x - c.x)
		d *= 1.0 + 0.14 * sin(3.0 * th + c.x) + 0.08 * sin(7.0 * th + c.y)   # ragged edges
		return Vector3(1.0 - smoothstep(0.62, 1.0, d), 1.0 - smoothstep(0.08, KNOLL_SHARE, d), 1.0 - smoothstep(1.15, TROUGH_TO, d))
	return Vector3.ZERO


## The depth of water over a bank `lift` (`bank_lift`) up and in the trough
## round it, where the sea's own floor lies `deep` down, `out_m` from the
## shore, with ridges a metre or two high.
static func bank_depth(deep: float, lift: Vector3, out_m: float, x: float, z: float) -> float:
	var trough := lift.z * smoothstep(float(TROUGH_SHORE[0]), float(TROUGH_SHORE[1]), out_m)
	var floor_m := maxf(deep, lerpf(deep, TROUGH_DEPTH, trough))
	if lift.x <= 0.0:
		return floor_m
	var ridge := sin(x * 0.11 + 1.7 * sin(z * 0.07)) * sin(z * 0.13 + 1.3 * sin(x * 0.05))
	return minf(floor_m, lerpf(lerpf(floor_m, BANK_SHOULDER + maxf(0.0, ridge), lift.x), KNOLL_DEPTH + (1.0 + ridge) * 1.5, lift.y))


## Is the bed bare rock here: the knoll, with gullies of gravel in it?
static func knoll_rock(lift: Vector3, x: float, z: float, sd: int) -> bool:
	return lift.y > 0.15 and SeaBiomes.zone(x, z, 14.0, SALT + 9, sd) > 0.36


## The bank over whose shoulder or knoll (x, z) lies, or Vector4.ZERO.
static func bank_at(world: VoxelWorld, x: float, z: float) -> Vector4:
	if world == null:
		return Vector4.ZERO
	for c in places_of(Basins.cell_of(x, z), world.world_seed):
		if c.w == BANK_W and Vector2(x, z).distance_to(Vector2(c.x, c.y)) < c.z:
			return c
	return Vector4.ZERO


# --- lagoons ----------------------------------------------------------------

## Does a lagoon reach into rect?
static func any_lagoon(seas: PackedVector4Array, rect: Rect2) -> bool:
	for c in seas:
		if c.w == LAGOON_W and rect.grow(c.z).has_point(Vector2(c.x, c.y)):
			return true
	return false


## Metres in from the edge of a lagoon's water at (x, z), below 0 outside
## it (-INF far from any), `sdist` in from the shore (Basins.sea_dist).
static func lagoon_in(seas: PackedVector4Array, x: float, z: float, sdist: float, sd: int) -> float:
	if sdist < 0.0 or sdist > BAR_M + float(LAGOON_R[1]) * LAGOON_WIDE + LAGOON_RIM_M:
		return -INF
	var best := -INF
	for c in seas:
		if c.w != LAGOON_W:
			continue
		var q := Vector2(x, z).distance_to(Vector2(c.x, c.y)) / c.z
		if q >= 1.0:
			continue
		if TidePools.rocky(x, z, sd) > TidePools.ROCKY_FROM - 0.02:
			continue   # a rock shelf or a sea cliff ends it
		var wide := c.z * LAGOON_WIDE * sqrt(1.0 - q * q) * (0.9 + 0.1 * sin(x * 0.13 + z * 0.09))
		best = maxf(best, minf(sdist - BAR_M, BAR_M + wide - sdist))
	return best


## The depth of a lagoon `in_m` metres in from its edge.
static func lagoon_depth(in_m: float) -> float:
	if in_m <= WorldGenerator.SHALLOW_RING:
		return WorldGenerator.SHALLOW_DEPTH
	return lerpf(1.0, LAGOON_DEEP, smoothstep(0.0, LAGOON_SLOPE_M, in_m))


## Is (x, z) on the pebble bar between a lagoon and the sea?
static func on_bar(seas: PackedVector4Array, x: float, z: float, sdist: float, sd: int) -> bool:
	if sdist < 0.0 or sdist >= BAR_M:
		return false
	for c in seas:
		if c.w == LAGOON_W and Vector2(x, z).distance_to(Vector2(c.x, c.y)) < c.z:
			return TidePools.rocky(x, z, sd) <= TidePools.ROCKY_FROM - 0.02
	return false


## The bar's height over the beach's level, `sdist` in from the shore: down
## to the water on both sides, its crest nearer the sea.
static func bar_rise(sdist: float) -> float:
	return -WorldGenerator.BANK_DIP + (BAR_HIGH + WorldGenerator.BANK_DIP) * smoothstep(0.0, 5.0, sdist) * (1.0 - smoothstep(8.0, BAR_M, sdist))


## Is (x, z) a lagoon's water in `world`?
static func in_lagoon(world: VoxelWorld, x: float, z: float) -> bool:
	if world == null:
		return false
	# Most askers are nowhere near one: no list of seas made for them.
	var seas := near_lagoons(world.world_seed, x, z)
	if seas.is_empty() or world.water_surface(floori(x), floori(z)) != Basins.SEA_LEVEL:
		return false
	return Deltas.at(world, x, z) < Deltas.MUDDY and lagoon_in(seas, x, z, Basins.sea_dist_at(x, z, world.world_seed), world.world_seed) >= 0.0


## Is a water plant's bed `at` in a lagoon, while the world is being made?
static func in_lagoon_water(s: int, at: Vector3) -> bool:
	if absf(at.y - Basins.SEA_LEVEL) > 2.0:
		return false
	var seas := near_lagoons(s, at.x, at.z)
	return not seas.is_empty() and lagoon_in(seas, at.x, at.z, Basins.sea_dist_at(at.x, at.z, s), s) >= 0.0


## The lagoons whose circle holds (x, z) (at most one or two), or none.
static func near_lagoons(s: int, x: float, z: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	var b0 := Basins.cell_of(x, z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for c in places_of(b0 + Vector2i(dx, dz), s):
				if c.w == LAGOON_W and Vector2(x, z).distance_squared_to(Vector2(c.x, c.y)) < c.z * c.z:
					out.append(c)
	return out


# --- what lives there ---------------------------------------------------------

## The sea place at (x, z) as data/animals.json "sea_places" "crowd" names it: "bank",
## "boulders" or "".
static func name_at(world: VoxelWorld, x: float, z: float) -> String:
	if world == null:
		return ""
	if bank_at(world, x, z).z > 0.0:
		return "bank"
	if SeaBiomes.in_boulders(x, z, -Basins.sea_dist_at(x, z, world.world_seed), world.world_seed):
		return "boulders"
	return ""
