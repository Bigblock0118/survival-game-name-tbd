class_name SaltSprings
extends RefCounted
## Salt springs (Block chose salt, 2026-12-22; the Vintage Story and
## TerraFirmaCraft comparison's first copper-bridge suggestion, question
## 331). Brine rises from salt held in the bedded rock where a fault breaks
## it, so a spring sits on its region's fault (Geology.fault_of), over
## sandstone, shale or limestone and never in a volcanic field: about one
## region in CHANCE has one. It is a small still pool (a pond the generator
## carves like any other) ringed by ground crusted white with salt (the
## `salt_crust` block, CRUST_M wide), so it can be told from afar.
##
## Water drawn or drunk there is brine (`brine_at`): too salty to drink, and
## boiled down in a clay pot it leaves salt (Salt). Laid out per region from
## the seed alone, on the main thread, and cached on the generator
## (`_net_salt`); WorldGenerator._ponds_of adds the pool and the column fill
## reads the cache for the crust, so nothing runs while playing.

const CHANCE := 0.5                # regions with a spring, away from the first map
const RADIUS := [1.8, 2.8]         # the brine pool's radius, metres
const CRUST_M := 3.0               # salt crust round the pool, metres from its edge
const CRUST_WOBBLE := 1.2          # how far the crust's edge wanders, metres
const ALONG := 0.6                 # share of the fault's reach the spring may sit along
const ACROSS_M := 4.0              # how far off the fault plane, metres
const ATTEMPTS := 8
const MIN_BEDS := 2.0              # metres of bedded rock under the ground at least
const CHANNEL_CLEAR := 26.0        # metres from a river or stream's centre line
const POND_CLEAR := 14.0           # metres between the pool's edge and another pool
const SALT := 211                  # hash salt for this layer


## The salt spring of region r: [x, z, radius, water level], or empty when
## it has none. Main thread; cached on the generator.
static func of_region(gen: WorldGenerator, r: Vector2i) -> PackedFloat32Array:
	if gen._net_salt.has(r):
		return gen._net_salt[r]
	var out := PackedFloat32Array()
	gen._net_salt[r] = out
	if not gen.region_in_map(r) or not _has_spring(gen, r):
		return out
	out = _place(gen, r)
	gen._net_salt[r] = out
	return out


## Does region r get a spring? Never the start's region; in the first map
## exactly one of the three regions round it (the first, in hash order, where
## one fits); elsewhere CHANCE of regions.
static func _has_spring(gen: WorldGenerator, r: Vector2i) -> bool:
	if r == Vector2i.ZERO:
		return false
	if WorldGenerator.in_first_map(r):
		var cands: Array = []
		for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if WorldGenerator.in_first_map(c) and gen.region_in_map(c):
				cands.append(c)
		cands.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
			return WorldGenerator.hash3(p.x, SALT, p.y, gen.seed) < WorldGenerator.hash3(q.x, SALT, q.y, gen.seed))
		for c in cands:
			if c == r:
				return true
			if not _place(gen, c).is_empty():
				return false   # an earlier region in the order has it
		return false
	return WorldGenerator.hash3(r.x, SALT, r.y, gen.seed) < CHANCE


## Where on region r's fault the spring rises: the first of ATTEMPTS spots
## along it on level ground over bedded rock, clear of water and outcrops.
static func _place(gen: WorldGenerator, r: Vector2i) -> PackedFloat32Array:
	var n := gen._net_noises()
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var hills: FastNoiseLite = n["hills"]
	var ridge: FastNoiseLite = n["ridge"]
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	var outcrop: FastNoiseLite = n["outcrop"]
	var geo := Geology.noises(gen.seed)
	var f := Geology.fault_of(r.x, r.y, gen.seed)
	var dir := Vector2(f[2], f[3])
	var across := Vector2(-dir.y, dir.x)
	var near_oc := gen._outcrops_near(r)
	var rect := Rect2(r.x * WorldGenerator.REGION, r.y * WorldGenerator.REGION, WorldGenerator.REGION, WorldGenerator.REGION).grow(-24.0)
	for k in ATTEMPTS:
		var h := r.x * 7919 + r.y * 104729 + k
		var t := (WorldGenerator.hash3(h, SALT + 1, 0, gen.seed) * 2.0 - 1.0) * ALONG * Geology.FAULT_REACH
		var off := (WorldGenerator.hash3(h, SALT + 2, 0, gen.seed) * 2.0 - 1.0) * ACROSS_M
		var p := Vector2(f[0], f[1]) + dir * t + across * off
		var rad: float = RADIUS[0] + WorldGenerator.hash3(h, SALT + 3, 0, gen.seed) * (float(RADIUS[1]) - float(RADIUS[0]))
		if not rect.has_point(p) or not gen.world.in_map_xz(floori(p.x), floori(p.y)):
			continue
		if WorldGenerator.hill_mask(p.x, p.y, hills) > 0.35:
			continue
		if WorldGenerator.outcrop_r(p.x, p.y, outcrop, near_oc) < 1.6:
			continue
		if Geology.volcanic(p.x, p.y, gen.seed, geo[0]) > 0.0:
			continue
		if gen._channel_dist(p.x, p.y, river, stream) < rad + CHANNEL_CLEAR or gen._lake_dist(p.x, p.y) < rad + CHANNEL_CLEAR:
			continue
		var fh := WorldGenerator.natural_height(p.x, p.y, large, detail, hills, ridge, Basins.tilt_at(p.x, p.y, gen.seed))
		var col := Geology.column(floori(p.x), floori(p.y), gen.seed, geo[0], geo[1])
		if fh - col.x < MIN_BEDS:
			continue   # granite comes up to the ground here: no salt beds below
		if _clashes(gen, r, p, rad):
			continue
		return PackedFloat32Array([p.x, p.y, rad, float(int(floor(fh)) - 1)])
	return PackedFloat32Array()


## Too near a spring pool or lake of region r's streams and basins.
static func _clashes(gen: WorldGenerator, r: Vector2i, p: Vector2, rad: float) -> bool:
	for st in gen._streams_of(r):
		var sp: Vector3 = st["spring"]
		if Vector2(sp.x, sp.z).distance_to(p) < rad + WorldGenerator.SPRING_RADIUS + POND_CLEAR:
			return true
	for ch in gen._chans_of(r):
		var p0: Vector2 = (ch["pts"] as PackedVector2Array)[0]
		if p0.distance_to(p) < rad + WorldGenerator.SPRING_RADIUS + POND_CLEAR:
			return true
	return false


## The spring as a pond for the generator's pond list: Vector4(x, z, radius,
## level), or Vector4.ZERO with radius 0 when region r has none.
static func pond_of(gen: WorldGenerator, r: Vector2i) -> Vector4:
	var s := of_region(gen, r)
	if s.is_empty():
		return Vector4.ZERO
	return Vector4(s[0], s[1], s[2], s[3])


## The springs of the regions round r as Vector4s (for a column fill on a
## worker: reads only the cache, which _ponds_of filled first).
static func cached_near(gen: WorldGenerator, r: Vector2i) -> PackedVector4Array:
	var out := PackedVector4Array()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var s: PackedFloat32Array = gen._net_salt.get(r + Vector2i(dx, dz), PackedFloat32Array())
			if not s.is_empty():
				out.append(Vector4(s[0], s[1], s[2], s[3]))
	return out


## Metres from (x, z) to the nearest of `springs`' pool edges (INF if none);
## negative inside a pool.
static func edge_dist(springs: PackedVector4Array, x: float, z: float) -> float:
	var best := INF
	for s in springs:
		best = minf(best, Vector2(x + 0.5 - s.x, z + 0.5 - s.y).length() - s.z)
	return best


## Is the ground at (x, z) crusted with salt, `d` metres from a spring's
## pool? Its edge wanders with `wob` (a noise, -1 to 1).
static func crusted(d: float, wob: float) -> bool:
	return d >= -0.5 and d < CRUST_M + wob * CRUST_WOBBLE


## The salt spring whose pool holds block column (x, z), or empty. Main
## thread (it may lay the region out).
static func at(world: VoxelWorld, x: int, z: int) -> PackedFloat32Array:
	if world == null or world.gen == null:
		return PackedFloat32Array()
	var r := WorldGenerator.region_of_column(Vector2i(x >> 4, z >> 4))
	var s := of_region(world.gen, r)
	if s.is_empty():
		return s
	if Vector2(x + 0.5 - s[0], z + 0.5 - s[1]).length() > s[2] + 1.0:
		return PackedFloat32Array()
	return s


## Is the water at block column (x, z) brine from a salt spring?
static func brine_at(world: VoxelWorld, x: int, z: int) -> bool:
	return not at(world, x, z).is_empty()


## Every salt spring of the regions built so far, as Vector3(x, level + 1, z)
## (tests, the map, debugging).
static func known(gen: WorldGenerator) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for r in gen._net_salt:
		var s: PackedFloat32Array = gen._net_salt[r]
		if not s.is_empty():
			out.append(Vector3(s[0], s[3] + 1.0, s[1]))
	return out
