class_name HotSprings
extends RefCounted
## Hot springs and steaming ground in the volcanic fields (Block, 2026-12-27:
## the third of six additions from the missing blocks and terrain report;
## docs/design/hot-springs.md). Every volcanic field (Geology.vent_of) has one
## group on its flank, laid out from the seed alone like a salt spring:
##   - a warm pool, a pond the generator carves, its water hot all year,
##     ringed by pale `sinter_crust` ground so it can be told from afar;
##   - two to four steam vents, patches of yellow `sulphur_crust` ground that
##     burn whoever stands on them (Block, question 98301 (a)).
## The pool is safe to soak in (it warms you instead of chilling you), never
## freezes and melts the snow off its ring; its water is not for drinking.
## Steam over the pool and the vents is drawn by SteamViews.
##
## A group is a PackedFloat32Array: [pool x, pool z, pool radius, water
## level, water degrees C, then x, z, radius, ground height for each vent].
## Laid out per region on the main thread and cached on the generator
## (`_net_hot`); WorldGenerator._ponds_of adds the pool and the column fill
## reads the cache for the ground, so nothing runs while playing but lookups.

const POOL_R := [2.8, 4.2]         # the pool's radius, metres
const TEMP_C := [38.0, 42.0]       # the pool's water, degrees C
const VENTS := [2, 4]              # steam vents round a pool
const VENT_R := [1.5, 2.5]         # a vent patch's radius, metres
const BURN_SHARE := 0.8            # the burning part of a patch, share of its radius
const SINTER_M := 4.0              # sinter crust round the pool, metres from its edge
const SINTER_WOBBLE := 1.4         # how far the crust's edge wanders, metres
const SULPHUR_WOBBLE := 0.9        # how far a vent patch's edge wanders, metres
const RAGGED_M := 0.9              # column by column, how far an edge is pushed in or out (grain), metres
const WARM_M := 6.0                # snow melts and ice never forms this far from the pool's edge
const POOL_DEPTH := [0.12, 0.38]   # how deep into the field (Geology.volcanic) the pool may lie
const VENT_DEPTH := [0.2, 0.5]     # and the vents (soil stays whole there: Geology.THIN_FROM)
const ATTEMPTS := 48
const CHANNEL_CLEAR := 20.0        # metres from a river or stream's centre line
const VENT_APART := 12.0           # metres between vents
const VENT_FROM_POOL := 9.0        # metres from the pool's edge to a vent
const SALT := 231                  # hash salt for this layer
const HEAD := 5                    # numbers before the vents
const STRIDE := 4                  # numbers for each vent
const NO_VENT := Vector2(INF, INF)


## The hot spring group of region r, or empty when it has none (no volcanic
## field, or no spot fit). Main thread; cached on the generator.
static func of_region(gen: WorldGenerator, r: Vector2i) -> PackedFloat32Array:
	if gen._net_hot.has(r):
		return gen._net_hot[r]
	gen._net_hold()   # column workers may be reading the cache (cached)
	var out := PackedFloat32Array()
	gen._net_hot[r] = out
	if not gen.region_in_map(r):
		return out
	var field := Geology.vent_of(r.x, r.y, gen.seed)
	if field.is_empty():
		return out
	out = _place(gen, r, field)
	gen._net_hot[r] = out
	return out


## Lay the group out on the field's flank: the first of ATTEMPTS spots that
## fits for the pool, then the vents round it.
static func _place(gen: WorldGenerator, r: Vector2i, field: PackedFloat32Array) -> PackedFloat32Array:
	var n := gen._net_noises()
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var hills: FastNoiseLite = n["hills"]
	var ridge: FastNoiseLite = n["ridge"]
	var river: FastNoiseLite = n["river"]
	var stream: FastNoiseLite = n["stream"]
	var outcrop: FastNoiseLite = n["outcrop"]
	var mount: FastNoiseLite = n["mount"]
	var geo := Geology.noises(gen.seed)
	var near_oc := gen._outcrops_near(r)
	var rect := Rect2(r.x * WorldGenerator.REGION, r.y * WorldGenerator.REGION, WorldGenerator.REGION, WorldGenerator.REGION).grow(-24.0)
	var h0 := r.x * 7919 + r.y * 104729
	var rad: float = POOL_R[0] + WorldGenerator.hash3(h0, SALT + 3, 0, gen.seed) * (float(POOL_R[1]) - float(POOL_R[0]))
	var temp: float = TEMP_C[0] + WorldGenerator.hash3(h0, SALT + 4, 0, gen.seed) * (float(TEMP_C[1]) - float(TEMP_C[0]))
	var pool := PackedFloat32Array()
	for k in ATTEMPTS:
		var p := _spot(gen, h0 + k, field, POOL_DEPTH)
		var vt := Geology.volcanic(p.x, p.y, gen.seed, geo[0])
		if not _fits(gen, p, rad + SINTER_M, rect, vt, POOL_DEPTH, hills, outcrop, near_oc, mount, large, ridge, river, stream):
			continue
		if _clashes(gen, r, p, rad):
			continue
		var fh := _ground(gen, p, vt, large, detail, hills, ridge, mount)
		pool = PackedFloat32Array([p.x, p.y, rad, float(int(floor(fh)) - 1), temp])
		break
	if pool.is_empty():
		return pool
	var want := int(VENTS[0]) + int(floor(WorldGenerator.hash3(h0, SALT + 5, 0, gen.seed) * (int(VENTS[1]) - int(VENTS[0]) + 1)))
	var centre := Vector2(pool[0], pool[1])
	var placed: Array[Vector2] = []
	for k in ATTEMPTS * 4:
		if placed.size() >= want:
			break
		var p := _spot(gen, h0 + 1000 + k, field, VENT_DEPTH)
		var vr: float = VENT_R[0] + WorldGenerator.hash3(h0 + k, SALT + 6, 0, gen.seed) * (float(VENT_R[1]) - float(VENT_R[0]))
		if p.distance_to(centre) < rad + VENT_FROM_POOL + vr:
			continue
		var apart := true
		for q in placed:
			if q.distance_to(p) < VENT_APART:
				apart = false
		if not apart:
			continue
		var vt := Geology.volcanic(p.x, p.y, gen.seed, geo[0])
		if not _fits(gen, p, vr + 2.0, rect, vt, VENT_DEPTH, hills, outcrop, near_oc, mount, large, ridge, river, stream):
			continue
		if _clashes(gen, r, p, vr):
			continue
		placed.append(p)
		var fh := _ground(gen, p, vt, large, detail, hills, ridge, mount)
		pool.append_array(PackedFloat32Array([p.x, p.y, vr, fh]))
	return pool


## A spot on the field: a hashed bearing and a distance from the vent that
## puts it between `depth` (how deep into the field, 0 edge to 1 vent).
static func _spot(gen: WorldGenerator, h: int, field: PackedFloat32Array, depth: Array) -> Vector2:
	var a := WorldGenerator.hash3(h, SALT + 1, 0, gen.seed) * TAU
	var t: float = float(depth[0]) + WorldGenerator.hash3(h, SALT + 2, 0, gen.seed) * (float(depth[1]) - float(depth[0]))
	var d := (1.0 - t) * field[2]
	return Vector2(field[0] + cos(a) * d, field[1] + sin(a) * d)


## The ground height at p including the field's rise (WorldGenerator's own).
static func _ground(gen: WorldGenerator, p: Vector2, vt: float, large: FastNoiseLite, detail: FastNoiseLite,
		hills: FastNoiseLite, ridge: FastNoiseLite, mount: FastNoiseLite) -> float:
	var fh := WorldGenerator.natural_height(p.x, p.y, large, detail, hills, ridge, Basins.tilt_at(p.x, p.y, gen.seed), mount)
	return fh + vt * vt * WorldGenerator.VOLCANO_RISE


## Does a spot with `clear` metres round it fit: inside its region, level
## enough, on soil (not bare rock), clear of outcrops, mountains and water?
static func _fits(gen: WorldGenerator, p: Vector2, clear: float, rect: Rect2, vt: float, depth: Array,
		hills: FastNoiseLite, outcrop: FastNoiseLite, near_oc: PackedVector2Array, mount: FastNoiseLite,
		large: FastNoiseLite, ridge: FastNoiseLite, river: FastNoiseLite, stream: FastNoiseLite) -> bool:
	if not rect.has_point(p) or not gen.world.in_map_xz(floori(p.x), floori(p.y)):
		return false
	if vt < float(depth[0]) - 0.05 or vt > float(depth[1]) + 0.05:
		return false   # the field's wandering edge put it elsewhere
	if WorldGenerator.hill_mask(p.x, p.y, hills) > 0.35:
		return false
	if WorldGenerator.outcrop_r(p.x, p.y, outcrop, near_oc) < 1.6:
		return false
	if Mountains.rise(p.x, p.y, mount, large, ridge, hills) > 1.0:
		return false
	if Basins.sea_dist_at(p.x, p.y, gen.seed) < clear + Basins.SEA_COAST:
		return false   # on land only: one stood on a pillar out at sea (Kyle, 2026-12-28)
	return gen._channel_dist(p.x, p.y, river, stream) >= clear + CHANNEL_CLEAR and gen._lake_dist(p.x, p.y) >= clear + CHANNEL_CLEAR


## Too near a stream's spring pool or a basin channel's head of region r.
static func _clashes(gen: WorldGenerator, r: Vector2i, p: Vector2, rad: float) -> bool:
	for st in gen._streams_of(r):
		var sp: Vector3 = st["spring"]
		if Vector2(sp.x, sp.z).distance_to(p) < rad + WorldGenerator.SPRING_RADIUS + SINTER_M + 8.0:
			return true
	for ch in gen._chans_of(r):
		var p0: Vector2 = (ch["pts"] as PackedVector2Array)[0]
		if p0.distance_to(p) < rad + WorldGenerator.SPRING_RADIUS + SINTER_M + 8.0:
			return true
	return false


## The pool as a pond for the generator's pond list: Vector4(x, z, radius,
## level), or Vector4.ZERO with radius 0 when region r has none.
static func pond_of(gen: WorldGenerator, r: Vector2i) -> Vector4:
	var s := of_region(gen, r)
	if s.is_empty():
		return Vector4.ZERO
	return Vector4(s[0], s[1], s[2], s[3] + 0.5)   # the half marks it hot (is_hot)


## Region r's group read from the cache alone (for a column fill on a worker:
## _ponds_of laid it out first).
static func cached(gen: WorldGenerator, r: Vector2i) -> PackedFloat32Array:
	return gen._net_hot.get(r, PackedFloat32Array())


## Metres from (x, z) to the pool's edge (negative inside); INF with no group.
## The edge is uneven: the same lobed shore the generator gives the water.
static func pool_dist(g: PackedFloat32Array, x: float, z: float) -> float:
	if g.size() < HEAD:
		return INF
	var d := Vector2(x + 0.5 - g[0], z + 0.5 - g[1])
	return d.length() - lobed(g[0], g[1], g[2], atan2(d.y, d.x))


## The pool's radius toward angle `a` (Block, 2026-12-27: a smooth round pool
## doesn't fit a block world): a ragged shore, up to LAKE_LOBE wider or
## narrower, from a few harmonics seeded by the pool's place. Static: the
## generator's pond_r calls it on workers.
static func lobed(cx: float, cz: float, r: float, a: float) -> float:
	var k := WorldGenerator.pond_key(Vector4(cx, cz, r, 0.0))
	var wave := 0.4 * sin(2.0 * a + float(k % 7)) + 0.3 * sin(3.0 * a + float(k % 5) * 1.3) + 0.2 * sin(5.0 * a + float(k % 11)) + 0.1 * sin(7.0 * a + float(k % 13))
	return r * (1.0 + WorldGenerator.LAKE_LOBE * wave)


## A pond tuple marks a hot pool by a half in its level (the level is read with
## int()), so pond_r knows to give it the ragged shore.
static func is_hot(p: Vector4) -> bool:
	return absf(p.w - floorf(p.w) - 0.5) < 0.01


## Is the ground at (x, z) sinter crust, `d` metres from the pool's edge?
## Its edge wanders with `wob` (a noise, -1 to 1).
static func sinter(d: float, wob: float, grain := 0.0) -> bool:
	return d >= -0.5 and d - grain * RAGGED_M < SINTER_M + wob * SINTER_WOBBLE


## A fixed pseudo-random number from -1 to 1 for block column (x, z): the grain
## that frays the edge of the crusts column by column, so they don't end in a
## clean line of block edges (Block, 2026-12-28). Static: workers call it.
static func grain(x: int, z: int) -> float:
	var h := fposmod(sin(float(x) * 12.9898 + float(z) * 78.233) * 43758.5453, 1.0)
	return h * 2.0 - 1.0


## Metres from (x, z) to the nearest vent patch's edge (negative inside);
## INF with none.
static func vent_dist(g: PackedFloat32Array, x: float, z: float) -> float:
	var best := INF
	var i := HEAD
	while i + STRIDE <= g.size():
		var d := Vector2(x + 0.5 - g[i], z + 0.5 - g[i + 1])
		# The patch is its round vent with lobes out to the sides (never less than the circle).
		best = minf(best, d.length() - maxf(g[i + 2], lobed(g[i], g[i + 1], g[i + 2], atan2(d.y, d.x))))
		i += STRIDE
	return best


## Is the ground at (x, z) sulphur crust, `d` metres from a vent patch's edge?
static func sulphur(d: float, wob: float, grain := 0.0) -> bool:
	return d - grain * RAGGED_M < SULPHUR_WOBBLE * wob


## The group whose pool, ring or vents hold block column (x, z), or empty.
## Main thread (it may lay the region out).
static func group_at(world: VoxelWorld, x: int, z: int) -> PackedFloat32Array:
	if world == null or world.gen == null:
		return PackedFloat32Array()
	var r := WorldGenerator.region_of_column(Vector2i(x >> 4, z >> 4))
	return of_region(world.gen, r)


## The hot water's temperature (degrees C) at block column (x, z), or 0 when
## it isn't the pool.
static func water_c_at(world: VoxelWorld, x: int, z: int) -> float:
	var g := group_at(world, x, z)
	if g.is_empty() or pool_dist(g, x, z) > 0.5:
		return 0.0
	return g[4]


## Is (x, z) near enough a pool for snow to melt and ice never to form?
static func warm_at(world: VoxelWorld, x: float, z: float) -> bool:
	var g := group_at(world, floori(x), floori(z))
	return not g.is_empty() and pool_dist(g, x, z) < WARM_M


## The vent patch's centre whose burning part (BURN_SHARE of its radius) holds
## (x, z), as Vector2(x, z); or NO_VENT.
static func vent_burning(world: VoxelWorld, x: float, z: float) -> Vector2:
	var g := group_at(world, floori(x), floori(z))
	var i := HEAD
	while i + STRIDE <= g.size():
		var c := Vector2(g[i], g[i + 1])
		if Vector2(x, z).distance_to(c) < g[i + 2] * BURN_SHARE:
			return c
		i += STRIDE
	return NO_VENT


## Every steam source of the regions within `reach` of `at`:
## [{"pos": Vector3, "kind": "pool" or "vent", "r": metres}], for the steam
## plumes (main thread).
static func sources_near(world: VoxelWorld, at: Vector3, reach: float) -> Array:
	var out: Array = []
	if world == null or world.gen == null:
		return out
	var r0 := WorldGenerator.region_of_column(Vector2i(floori((at.x - reach) / 16.0), floori((at.z - reach) / 16.0)))
	var r1 := WorldGenerator.region_of_column(Vector2i(floori((at.x + reach) / 16.0), floori((at.z + reach) / 16.0)))
	for rz in range(r0.y, r1.y + 1):
		for rx in range(r0.x, r1.x + 1):
			var g := of_region(world.gen, Vector2i(rx, rz))
			if g.is_empty():
				continue
			var pc := Vector3(g[0], g[3] + 1.0, g[1])
			if Vector2(pc.x - at.x, pc.z - at.z).length() <= reach:
				out.append({"pos": pc, "kind": "pool", "r": g[2]})
			var i := HEAD
			while i + STRIDE <= g.size():
				var vp := Vector3(g[i], g[i + 3], g[i + 1])
				if Vector2(vp.x - at.x, vp.z - at.z).length() <= reach:
					out.append({"pos": vp, "kind": "vent", "r": g[i + 2]})
				i += STRIDE
	return out


## Burn every player standing on a steam vent for `dt` game hours (at most a
## game minute at a time, like FireBurns): health lost here kills as "burns"
## (Survival.step reads FireBurns.MARK). Changes only the players of the
## authority given, so the one-gateway rule holds (Block, question 98301 (a)).
static func hurt_players(a: GameAuthority, dt: float) -> void:
	if a.survival_frozen or a.world == null or a.world.gen == null:
		return
	dt = minf(dt, Survival.STEP_HOURS)
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		if not p.has("vitals") or p.has("out"):
			continue
		var pos: Vector3 = p["pos"]
		var c := vent_burning(a.world, pos.x, pos.z)
		var on_it := c != NO_VENT and absf(pos.y - float(a.world.gen_height(floori(pos.x), floori(pos.z)))) < float(FireBurns.cfg()["above_m"]) + 0.5
		if not on_it:
			p.erase("on_vent")
			continue
		var v: Dictionary = p["vitals"]
		var rate := float(FireBurns.cfg()["vent_per_hour"])
		Survival.hurt(v, rate * dt)
		Knockback.push_from(a, pid, Vector3(c.x, pos.y, c.y), rate * dt)   # steam throws you off the patch
		v[FireBurns.MARK] = true
		if bool(v.get("asleep", false)):
			v["asleep"] = false
		if not bool(p.get("on_vent", false)):
			a.feedback.emit(pid, "Scalding steam breaks out of the yellow ground and burns you (health %d). Step off it!" % roundi(Survival.health(v)))
		p["on_vent"] = true


## Is the water at block column (x, z) a hot spring's pool?
static func hot_water_at(world: VoxelWorld, x: int, z: int) -> bool:
	return water_c_at(world, x, z) > 0.0


## Why the pool's water can't be drunk or taken (Block, question 98303 (a):
## the pool is for soaking only, for now).
static func refuse_water() -> String:
	return "The water of the hot spring is too hot and tastes of sulphur and minerals: it isn't fit to drink or to carry away."
