class_name SeaWaves
extends RefCounted
## Waves on the deep sea (asked for by Kyle, 2026-12-23: "bigger waves in
## storms in the deep seas", "keep in mind we have to add boats later";
## first draft). Numbers in data/climate.json "waves".
##
## The sea's surface is a sum of a few wave trains, each a sine running one
## fixed way across the map at the speed deep water gives its length. How
## high each stands follows the wind: the trains running with the wind take
## the height, which grows from a low swell in calm weather to a storm sea
## when Weather's wind is strong, and follows the wind of the last hours, as
## a sea takes time to rise and to lie down. Waves stand full height only
## over deep water and fade to nothing toward the shore; fresh water has
## none.
##
## Like the tide and the weather it is stateless: worked out from the game
## clock, the seed and the place, so nothing is saved, co-op players see the
## same sea, and game code can ask how high the water stands at any spot
## (`height`: swimming and breath read it, and boats will ride it). The
## water shader draws the same sum from the same numbers (`to_shader`).
## Off in a fixed climate (tests), like the tide.

## Wave trains (the water shader's arrays are this long).
const N := 8
## Real seconds in a game hour: the waves run at their real speed.
const SECONDS_PER_HOUR := GameClock.REAL_SECONDS_PER_DAY / 24.0
## The sea state is worked out once per square of this size (metres; the
## weather moves across the map) and per BUCKET_H game hours.
const CELL_M := 512.0
const BUCKET_H := 0.005
const GRAVITY := 9.81


static func cfg() -> Dictionary:
	return GameData.climate("waves")


## The trains' fixed shape: {"kx", "kz" (radians a metre along x and z),
## "omega" (radians a real second), "len" (metres)}, each N long. Their
## ways are spread evenly round the compass, so whichever way the wind
## blows a few of them run with it.
static func trains() -> Dictionary:
	var lens: Array = cfg()["lengths_m"]
	var kx := PackedFloat32Array()
	var kz := PackedFloat32Array()
	var om := PackedFloat32Array()
	var ln := PackedFloat32Array()
	for i in N:
		var l := float(lens[i % lens.size()])
		var k := TAU / l
		var ang := TAU * (i + 0.37) / N
		kx.append(cos(ang) * k)
		kz.append(sin(ang) * k)
		om.append(sqrt(GRAVITY * k))   # deep water: longer waves run faster
		ln.append(l)
	return {"kx": kx, "kz": kz, "omega": om, "len": ln}


## How high the biggest crests stand over still deep water (metres) at wind
## `strength` (Weather's 0-1 wind).
static func total_m(strength: float) -> float:
	var c := cfg()
	var calm := float(c["calm_m"])
	return calm + (float(c["storm_m"]) - calm) * pow(clampf(strength, 0.0, 1.0), float(c["curve"]))


## Each train's height (metres, N long) for wind `strength` blowing toward
## `dir`: the trains running with the wind share total_m, the longer ones
## taking more, and those across or against it lie flat.
static func amps(tr: Dictionary, strength: float, dir: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N)
	var spread := float(cfg()["spread"])
	var kx: PackedFloat32Array = tr["kx"]
	var kz: PackedFloat32Array = tr["kz"]
	var ln: PackedFloat32Array = tr["len"]
	var sum := 0.0
	for i in N:
		var along := (kx[i] * dir.x + kz[i] * dir.y) * ln[i] / TAU
		out[i] = pow(maxf(along, 0.0), spread) * ln[i]
		sum += out[i]
	var total := total_m(strength)
	for i in N:
		out[i] = out[i] * total / sum if sum > 0.0 else 0.0
	return out


## The wind the sea answers to at a place and game time: the mean of the
## wind now and over the last "build_h" game hours (0-1), and the way it
## blows now.
static func wind_for(hours: float, x: float, z: float) -> Dictionary:
	var where := {"x": x, "z": z, "hill": 0.0, "lat": WorldGenerator.latitude_deg(z), "cool": 0.0}
	var build := float(cfg()["build_h"])
	var now := Wind.at(hours, where)
	var s := 0.5 * float(now["strength"]) \
		+ 0.3 * float(Weather.at(hours - build * 0.5, where)["wind"]) \
		+ 0.2 * float(Weather.at(hours - build, where)["wind"])
	return {"strength": s, "dir": now["dir"]}


## The sea state round (x, z) at a game time: trains() plus "amp" (each
## train's height now), "total" (their sum) and "strength". Kept per
## CELL_M square for BUCKET_H game hours on the world (`wave_cache`), so
## asking every frame costs a dictionary read. Main thread.
static func state(world: VoxelWorld, x: float, z: float, hours: float) -> Dictionary:
	var cell := Vector2i(floori(x / CELL_M), floori(z / CELL_M))
	var bucket := floori(hours / BUCKET_H)
	var hit = world.wave_cache.get(cell)
	if hit != null and int(hit["bucket"]) == bucket and int(hit["override"]) == Climate.weather_override().hash():
		return hit
	var st := trains()
	var w := wind_for(hours, (cell.x + 0.5) * CELL_M, (cell.y + 0.5) * CELL_M)
	var a := amps(st, float(w["strength"]), w["dir"])
	var total := 0.0
	for v in a:
		total += v
	st["amp"] = a
	st["total"] = total
	st["dir"] = w["dir"]
	st["strength"] = float(w["strength"])
	st["bucket"] = bucket
	st["override"] = Climate.weather_override().hash()
	if world.wave_cache.size() > 64:
		world.wave_cache.clear()
	world.wave_cache[cell] = st
	return st


## Each train's phase at a game time (radians, wrapped, N long).
static func phases(st: Dictionary, hours: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N)
	var om: PackedFloat32Array = st["omega"]
	var t := hours * SECONDS_PER_HOUR
	for i in N:
		out[i] = fposmod(om[i] * t, TAU)
	return out


## The trains' sum at (x, z) at a game time, over deep water (metres above
## or below the still surface).
static func open_height(st: Dictionary, x: float, z: float, hours: float) -> float:
	var kx: PackedFloat32Array = st["kx"]
	var kz: PackedFloat32Array = st["kz"]
	var om: PackedFloat32Array = st["omega"]
	var a: PackedFloat32Array = st["amp"]
	var t := hours * SECONDS_PER_HOUR
	var h := 0.0
	for i in N:
		if a[i] > 0.0:
			h += a[i] * sin(kx[i] * x + kz[i] * z - fposmod(om[i] * t, TAU))
	return h


## The share of the waves that water `depth` blocks deep carries: none in
## the shallows, all of them over deep water (the shader's wave_deep).
static func deep_share(depth: float) -> float:
	var c := cfg()
	return smoothstep(float(c["deep_from_m"]), float(c["deep_full_m"]), depth)


## Waves die down over a stretch of water before anything shallow, not just
## where the bed rises: off a steep beach or bank a whole storm wave stood a
## block from the sand and was cut off there in a row of spikes (Kyle,
## 2026-12-26: "broken water"). The bed is looked at in squares of this many
## metres (four to a chunk column's side).
const CALM_CELL := 4


## The waves' share at (x, z): by the water's depth there, and by how far
## it is from shallow water (`open_share`). The water shader takes the same
## product, from the mesh's depth and the renderer's map of open_share.
static func share_at(world: VoxelWorld, x: float, z: float) -> float:
	var share := deep_share(sea_depth(world, x, z))
	return share * open_share(world, x, z) if share > 0.0 else 0.0


## How much of the waves the shallows round (x, z) leave (0 to 1), read
## smoothly between the middles of the CALM_CELL squares.
static func open_share(world: VoxelWorld, x: float, z: float) -> float:
	var gx := x / CALM_CELL - 0.5
	var gz := z / CALM_CELL - 0.5
	var c := Vector2i(floori(gx), floori(gz))
	return lerpf(
		lerpf(_open_cell(world, c), _open_cell(world, c + Vector2i(1, 0)), gx - c.x),
		lerpf(_open_cell(world, c + Vector2i(0, 1)), _open_cell(world, c + Vector2i(1, 1)), gx - c.x), gz - c.y)


## What a step to the next square, and to one across a corner, may add to
## the waves' share (the slant is sqrt(2) of it): all of it over
## "calm_reach_m" (climate.json).
static func calm_step() -> float:
	return CALM_CELL / float(cfg()["calm_reach_m"])


## Square c's share: no more than any square round it carries by its own bed
## (`bed_shares`) plus the steps between them. Kept on the world.
static func _open_cell(world: VoxelWorld, c: Vector2i) -> float:
	var hit = world.wave_open.get(c)
	if hit != null:
		return hit
	var step := calm_step()
	var n := ceili(1.0 / step)
	var out := 1.0
	var whole := true
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var far := step * (maxi(absi(dx), absi(dz)) + (sqrt(2.0) - 1.0) * mini(absi(dx), absi(dz)))
			if far >= out:
				continue
			var q := c + Vector2i(dx, dz)
			var bed := bed_shares(world, Vector2i(q.x >> 2, q.y >> 2))
			if bed.is_empty():
				whole = false
				continue
			out = minf(out, bed[(q.x & 3) + (q.y & 3) * 4] + far)
	out = eased(out)
	if whole:   # else land there isn't made yet: ask again next time
		if world.wave_open.size() > 8192:
			world.wave_open.clear()
		world.wave_open[c] = out
	return out


## deep_share over the shallowest block column of each of chunk column cc's
## 16 squares (0 on land and in water off the sea's height), or empty where
## its land isn't made. Never changes, so it is kept on the world.
static func bed_shares(world: VoxelWorld, cc: Vector2i) -> PackedFloat32Array:
	var hit = world.wave_beds.get(cc)
	if hit != null:
		return hit
	var col = world.column(cc)
	if col == null:
		return PackedFloat32Array()
	var hs: PackedInt32Array = col[0]
	var ts: PackedInt32Array = col[4]
	var out := PackedFloat32Array()
	out.resize(16)
	for sq in 16:
		var at := (sq & 3) * CALM_CELL + (sq >> 2) * CALM_CELL * 16
		var least := ChunkMesher.WATER_DEEP
		for j in 16:
			var i := at + (j & 3) + (j >> 2) * 16
			least = mini(least, Basins.SEA_LEVEL - hs[i] if ts[i] == Basins.SEA_LEVEL else 0)
			if least <= 0:
				break
		out[sq] = deep_share(maxi(least, 0))
	if world.wave_beds.size() > 16384:
		world.wave_beds.clear()
	world.wave_beds[cc] = out
	return out


## The share a square ends with, from its shortest way to the shallows:
## it leaves them and reaches the open sea gently.
static func eased(v: float) -> float:
	return smoothstep(0.0, 1.0, v)


## One row (0 to 2 * w - 1: down the map, then back up) of spreading the
## calm over a w x w map of bed_shares, in place: after them all each square
## holds what `_open_cell` gives it once `eased`.
static func spread_calm(map: PackedFloat32Array, w: int, row: int) -> void:
	var step := calm_step()
	var slant := step * sqrt(2.0)
	var back := row >= w
	var z := 2 * w - 1 - row if back else row
	var up := (z + 1 if back else z - 1) * w
	var side := 1 if back else -1
	for i in w:
		var x := w - 1 - i if back else i
		var k := x + z * w
		var v := map[k]
		if i > 0:
			v = minf(v, map[k + side] + step)
		if row != 0 and row != w:
			v = minf(v, map[up + x] + step)
			if x > 0:
				v = minf(v, map[up + x - 1] + slant)
			if x < w - 1:
				v = minf(v, map[up + x + 1] + slant)
		map[k] = v


## The sea's depth in blocks at (x, z) as the water mesh carries it (the
## mean of the four columns meeting at each block corner, at most
## ChunkMesher.WATER_DEEP, taken between the corners), from the generator's
## column data; 0 on land, in fresh water and where no column is loaded.
static func sea_depth(world: VoxelWorld, x: float, z: float) -> float:
	var bx := floori(x)
	var bz := floori(z)
	var c := _corner_depths(world, bx, bz)
	var fx := x - bx
	return lerpf(lerpf(c.x, c.y, fx), lerpf(c.z, c.w, fx), z - bz)


## sea_depth at the four corners of block column (bx, bz): (x, z), (x + 1, z),
## (x, z + 1), (x + 1, z + 1). The generated sea never changes, so what is
## worked out is kept on the world (`wave_depths`): every swimmer, boat and
## fish asks each frame, and Sea.at alone costs tens of microseconds.
static func _corner_depths(world: VoxelWorld, bx: int, bz: int) -> Vector4:
	var key := Vector2i(bx, bz)
	var hit = world.wave_depths.get(key)
	if hit != null:
		return hit
	var out := Vector4.ZERO
	# Fresh water can lie at the sea's height too: only the sea has waves.
	if world.water_surface(bx, bz) == Basins.SEA_LEVEL and Sea.at(world, bx, bz):
		var d := PackedFloat32Array()
		d.resize(9)
		for j in 3:
			for i in 3:
				var cx := bx - 1 + i
				var cz := bz - 1 + j
				if world.water_surface(cx, cz) == Basins.SEA_LEVEL:
					d[i + j * 3] = clampf(float(Basins.SEA_LEVEL - world.gen_height(cx, cz)), 0.0, float(ChunkMesher.WATER_DEEP))
		out = Vector4(d[0] + d[1] + d[3] + d[4], d[1] + d[2] + d[4] + d[5],
			d[3] + d[4] + d[6] + d[7], d[4] + d[5] + d[7] + d[8]) * 0.25
	for i in 4:
		if world.column(Vector2i((bx - 1 + (i & 1) * 2) >> 4, (bz - 1 + (i >> 1) * 2) >> 4)) == null:
			return out   # a neighbour isn't loaded yet: ask again next time
	if world.wave_depths.size() > 4096:
		world.wave_depths.clear()
	world.wave_depths[key] = out
	return out


## How far the waves lift or drop the water's surface at (x, z) now (metres
## off the still surface, which the tide moves: Sea.surface_shift). 0 on
## land, in fresh water, in the shallows and in a fixed climate; cheap
## there. What swimming and breath read, and what a boat will ride.
static func height(world: VoxelWorld, x: float, z: float) -> float:
	if world == null or world.wave_hours < 0.0:
		return 0.0
	var share := share_at(world, x, z)
	if share <= 0.0:
		return 0.0
	return share * open_height(state(world, x, z, world.wave_hours), x, z, world.wave_hours)


## Engine metadata: the world whose waves carry sea animals (`lift_of`), set
## by Sea.refresh each frame, so an animal's box (Animals.aabb_of, which has
## no world to ask) and its drawn body read the same sea.
const WORLD_META := "sea_waves_world"
## Seas whose biggest crests stand lower than this leave the animals still.
const CARRY_FROM_M := 0.3
## A swimmer this deep under the still surface or deeper isn't moved.
const CARRY_DEPTH_M := 6.0


## How far (metres) the waves lift or drop sea animal `e` from where it is
## kept: with the whole wave at the surface, less the deeper it swims, so no
## storm trough leaves a fish hanging in the air (Kyle's bigger waves,
## 2026-12-26). 0 for land and fresh water animals and ones that live on the
## bed, in a calm sea and in a fixed climate. What draws it and what aims at
## it or hits it both add this; the place it is kept never changes.
static func lift_of(e: Dictionary) -> float:
	if not Engine.has_meta(WORLD_META):
		return 0.0
	var s := Animals.spec(str(e["species"]))
	if str(s.get("habitat", "")) != "water" or str(s.get("waters", "fresh")) in ["fresh", "lagoon"] or bool(s.get("bottom", false)):
		return 0.0
	var ref = Engine.get_meta(WORLD_META)
	var world: VoxelWorld = (ref as WeakRef).get_ref()
	if world == null or world.wave_hours < 0.0:
		return 0.0
	var p: Vector3 = e["pos"]
	var st := state(world, p.x, p.z, world.wave_hours)
	if float(st["total"]) < CARRY_FROM_M:
		return 0.0
	var still := Basins.SEA_LEVEL + 1.0 + world.tide_m + StormSurge.lift_m(world, p.x, p.z)
	var share := clampf(1.0 - (still - p.y) / CARRY_DEPTH_M, 0.0, 1.0)
	if share <= 0.0:
		return 0.0
	var depth := sea_depth(world, p.x, p.z)
	var deep := share_at(world, p.x, p.z)
	if deep <= 0.0:
		return 0.0
	var lift := share * deep * open_height(st, p.x, p.z, world.wave_hours)
	var bed := Basins.SEA_LEVEL + 1.0 - depth
	return maxf(lift, minf(0.0, bed + 0.2 - p.y))   # never into the bed


## How fast the waves lift the surface at (x, z) now (metres a real second,
## below 0 while it falls). 0 where `height` is 0. A swimmer is carried up
## and down with it: a storm sea rises faster than anyone swims.
static func rise_mps(world: VoxelWorld, x: float, z: float) -> float:
	if world == null or world.wave_hours < 0.0:
		return 0.0
	var share := share_at(world, x, z)
	if share <= 0.0:
		return 0.0
	var st := state(world, x, z, world.wave_hours)
	var kx: PackedFloat32Array = st["kx"]
	var kz: PackedFloat32Array = st["kz"]
	var om: PackedFloat32Array = st["omega"]
	var a: PackedFloat32Array = st["amp"]
	var t := world.wave_hours * SECONDS_PER_HOUR
	var v := 0.0
	for i in N:
		if a[i] > 0.0:
			v -= a[i] * om[i] * cos(kx[i] * x + kz[i] * z - fposmod(om[i] * t, TAU))
	return v * share


## The slope of the waves at (x, z) now: how much the surface rises per
## metre east (x) and south (z). Zero where `height` is 0. What tilts a
## boat, and what rolls one lying across the waves (Canoes).
static func slope(world: VoxelWorld, x: float, z: float) -> Vector2:
	if world == null or world.wave_hours < 0.0:
		return Vector2.ZERO
	var share := share_at(world, x, z)
	if share <= 0.0:
		return Vector2.ZERO
	var st := state(world, x, z, world.wave_hours)
	var kx: PackedFloat32Array = st["kx"]
	var kz: PackedFloat32Array = st["kz"]
	var om: PackedFloat32Array = st["omega"]
	var a: PackedFloat32Array = st["amp"]
	var t := world.wave_hours * SECONDS_PER_HOUR
	var out := Vector2.ZERO
	for i in N:
		if a[i] > 0.0:
			var c := a[i] * cos(kx[i] * x + kz[i] * z - fposmod(om[i] * t, TAU))
			out += Vector2(kx[i], kz[i]) * c
	return out * share


## How high the biggest crests can stand at (x, z) now (metres; 0 where
## `height` is 0): for anything that must know how rough the sea is there.
static func roughness(world: VoxelWorld, x: float, z: float) -> float:
	if world == null or world.wave_hours < 0.0:
		return 0.0
	var share := share_at(world, x, z)
	return share * float(state(world, x, z, world.wave_hours)["total"]) if share > 0.0 else 0.0


## Give the water shader the sea round the camera (each frame, SnowView).
static func to_shader(mat: ShaderMaterial, world: VoxelWorld, cam: Vector3, hours: float) -> void:
	if world == null or Climate.is_fixed():
		mat.set_shader_parameter("wave_total", 0.0)
		return
	var c := cfg()
	var st := state(world, cam.x, cam.z, hours)
	mat.set_shader_parameter("wave_kx", st["kx"])
	mat.set_shader_parameter("wave_kz", st["kz"])
	mat.set_shader_parameter("wave_amp", st["amp"])
	mat.set_shader_parameter("wave_phase", phases(st, hours))
	mat.set_shader_parameter("wave_total", float(st["total"]))
	mat.set_shader_parameter("wave_deep", Vector2(float(c["deep_from_m"]), float(c["deep_full_m"])))
	mat.set_shader_parameter("wave_caps", clampf((float(st["total"]) - float(c["caps_from_m"])) / maxf(0.01, float(c["caps_full_m"]) - float(c["caps_from_m"])), 0.0, 1.0))
