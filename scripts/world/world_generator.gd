class_name WorldGenerator
extends RefCounted
## Deterministic playtest map generator (same seed -> same world).
## Temperate early-spring valley: rolling grassland/forest, a stream with sand
## and gravel bed and clay banks, a limestone outcrop with chert nodules,
## granite basement rock and a few granite erratic boulders (hammerstones).

const WATER_LEVEL := 18
const STRATA_Y := 12            # limestone above, granite below (with noise)
const STREAM_HALF_WIDTH := 2.5
const VALLEY_HALF_WIDTH := 16.0
const OUTCROP_CENTER := Vector2(176, 160)
const OUTCROP_RADIUS := 30.0

var world: VoxelWorld
var seed := 1
var _columns: Array = []   # per chunk column: Dictionary filled by its worker


func _init(w: VoxelWorld, p_seed: int) -> void:
	world = w
	seed = p_seed


static func hash3(x: int, y: int, z: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + z * 1442695041 + s * 144665) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65536.0


func _noises() -> Dictionary:
	var mk := func(freq: float, off: int, octaves: int) -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.seed = seed + off
		n.frequency = freq
		n.fractal_octaves = octaves
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		return n
	return {
		"large": mk.call(0.006, 11, 3),
		"detail": mk.call(0.035, 23, 2),
		"stream": mk.call(0.02, 37, 2),
		"clay": mk.call(0.08, 41, 1),
		"bed": mk.call(0.12, 53, 1),
		"outcrop": mk.call(0.05, 67, 2),
		"strata": mk.call(0.02, 71, 1),
		"forest": mk.call(0.012, 83, 2),
		"species": mk.call(0.02, 97, 2),
	}


## Static on purpose: worker threads must not call methods on script objects
## (see ChunkMesher's threading rule).
static func stream_center(z: float, s: int, stream: FastNoiseLite) -> float:
	return 72.0 + sin(z * 0.03 + float(s % 7)) * 14.0 + stream.get_noise_1d(z) * 8.0


static func outcrop_r(x: float, z: float, outcrop: FastNoiseLite) -> float:
	var d := Vector2(x, z).distance_to(OUTCROP_CENTER) / OUTCROP_RADIUS
	return d + outcrop.get_noise_2d(x, z) * 0.3


func run(threaded: bool) -> void:
	var t0 := Time.get_ticks_usec()
	var ncols := world.size_chunks.x * world.size_chunks.z
	_reset_columns(ncols)
	if threaded:
		var gid := WorkerThreadPool.add_group_task(_gen_chunk_column, ncols, WorkerThreads.count(), true, "worldgen")
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for i in ncols:
			_gen_chunk_column(i)
	var t1 := Time.get_ticks_usec()
	world.heightmap.resize(world.size_blocks.x * world.size_blocks.z)
	_assemble(range(ncols))
	var n := _noises()
	_place_erratics(n)
	world.generated_entities = _place_trees(n)
	world.generated_entities.append_array(_place_scatter(n, world.generated_entities))
	world.generated_entities.append_array(_place_deadfall(world.generated_entities))
	var t2 := Time.get_ticks_usec()
	world.gen_stats = {"terrain_ms": (t1 - t0) / 1000.0, "features_ms": (t2 - t1) / 1000.0,
		"entities": world.generated_entities.size()}


## Restore chosen chunk columns (index cx + cz * size_x) to generator output.
## Used when loading a save, so only edited areas are rebuilt.
func regenerate_columns(indices: Array) -> void:
	_reset_columns(world.size_chunks.x * world.size_chunks.z)
	for i in indices:
		_gen_chunk_column(i)
	_assemble(indices)
	_place_erratics(_noises())


func _reset_columns(ncols: int) -> void:
	_columns.clear()
	for i in ncols:
		_columns.append({})


func _assemble(indices: Array) -> void:
	var w := world.size_blocks.x
	for i in indices:
		var cx: int = i % world.size_chunks.x
		var cz: int = i / world.size_chunks.x
		var hs: PackedInt32Array = _columns[i]["heights"]
		for lz in 16:
			for lx in 16:
				world.heightmap[(cx * 16 + lx) + (cz * 16 + lz) * w] = hs[lx + lz * 16]


func _gen_chunk_column(i: int) -> void:
	var n := _noises()
	var sx := world.size_chunks.x
	var cx := i % sx
	var cz := i / sx
	var layer := sx * world.size_chunks.z
	var cols: Array[ChunkData] = []
	for cy in world.size_chunks.y:
		cols.append(world.chunks[cx + cz * sx + cy * layer])
	var heights := PackedInt32Array()
	heights.resize(256)
	var bufs: Array[PackedByteArray] = []
	var non_air := PackedInt32Array()
	var opaque := PackedInt32Array()
	non_air.resize(cols.size())
	opaque.resize(cols.size())
	for c in cols:
		var fresh := PackedByteArray()
		fresh.resize(VoxelDefs.CHUNK_VOLUME)
		bufs.append(fresh)
	var large: FastNoiseLite = n["large"]
	var detail: FastNoiseLite = n["detail"]
	var clayn: FastNoiseLite = n["clay"]
	var bedn: FastNoiseLite = n["bed"]
	var strata: FastNoiseLite = n["strata"]
	var streamn: FastNoiseLite = n["stream"]
	var outn: FastNoiseLite = n["outcrop"]
	var sd := seed
	var max_y := world.size_blocks.y
	var solid := PackedByteArray(VoxelDefs.SOLID)   # thread-local copy (see ChunkMesher)
	for lz in 16:
		var z := cz * 16 + lz
		var sc := stream_center(z, sd, streamn)
		for lx in 16:
			var x := cx * 16 + lx
			var fh := 26.0 + large.get_noise_2d(x, z) * 7.0 + detail.get_noise_2d(x, z) * 2.0
			fh = maxf(fh, WATER_LEVEL + 2.0)
			var dist := absf(float(x) - sc)
			var surface := VoxelDefs.GRASS
			var sub := VoxelDefs.DIRT
			var soil := 3 + int(detail.get_noise_2d(x + 500, z) * 1.5)
			var water_top := -1
			# Limestone outcrop (bare rock in the middle, thin soil at the rim).
			var r := outcrop_r(x, z, outn)
			if r < 1.0:
				fh += (1.0 - r) * (1.0 - r) * 14.0
				if r < 0.8:
					soil = 0
				else:
					soil = 1
			# Stream valley and channel.
			if dist < VALLEY_HALF_WIDTH:
				var t := smoothstep(STREAM_HALF_WIDTH, VALLEY_HALF_WIDTH, dist)
				fh = lerpf(WATER_LEVEL + 1.0, fh, t)
			var h := int(round(fh))
			if dist < STREAM_HALF_WIDTH:
				h = WATER_LEVEL - 1 - (1 if dist < 1.2 else 0)
				water_top = WATER_LEVEL
				surface = VoxelDefs.SAND if bedn.get_noise_2d(x, z) > 0.0 else VoxelDefs.GRAVEL
				sub = surface
				soil = 2
			elif dist < 6.0 and clayn.get_noise_2d(x, z) > -0.25:
				surface = VoxelDefs.CLAY
				sub = VoxelDefs.CLAY
				soil = 3
			heights[lx + lz * 16] = h
			var strata_y := STRATA_Y + int(strata.get_noise_2d(x, z) * 3.0)
			var top := maxi(h, water_top)
			for y in range(0, mini(top + 1, max_y)):
				var m: int
				if y == 0:
					m = VoxelDefs.BEDROCK
				elif y > h:
					m = VoxelDefs.WATER
				elif y > h - soil:
					m = surface if y == h else sub
				elif y >= strata_y:
					m = VoxelDefs.CHERT if hash3(x, y, z, sd) < 0.035 else VoxelDefs.LIMESTONE
				else:
					m = VoxelDefs.GRANITE
				var cy := y >> 4
				bufs[cy][lx + lz * 16 + (y & 15) * 256] = m
				non_air[cy] += 1
				if solid[m] == 1:
					opaque[cy] += 1
	for k in cols.size():
		cols[k].blocks = bufs[k]
		cols[k].micro = {}
		cols[k].version += 1
		cols[k].non_air = non_air[k]
		cols[k].opaque_full = opaque[k]
	(_columns[i] as Dictionary)["heights"] = heights


func _surface(x: int, z: int) -> int:
	return world.heightmap[x + z * world.size_blocks.x]


func _place_erratics(n: Dictionary) -> void:
	var cell := 40
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	for gz in d / cell:
		for gx in w / cell:
			if hash3(gx, 1, gz, seed) > 0.6:
				continue
			var x := gx * cell + 4 + int(hash3(gx, 2, gz, seed) * (cell - 8))
			var z := gz * cell + 4 + int(hash3(gx, 3, gz, seed) * (cell - 8))
			if absf(x - stream_center(z, seed, n["stream"])) < 5.0:
				continue
			var base := _surface(x, z)
			var tall := 1 + int(hash3(gx, 4, gz, seed) * 2.0)
			for dz in 2:
				for dx in 2:
					var b := mini(_surface(x + dx, z + dz), base)
					for y in range(b + 1, base + tall + 1):
						world.set_block(x + dx, y, z + dz, VoxelDefs.GRANITE)
	# Generator output is not a player edit.
	for c in world.chunks:
		c.modified = false


func _place_trees(n: Dictionary) -> Array:
	var out: Array = []
	var cell := 5
	var forest: FastNoiseLite = n["forest"]
	var species_n: FastNoiseLite = n["species"]
	var w := world.size_blocks.x
	var d := world.size_blocks.z
	for gz in d / cell:
		for gx in w / cell:
			var x := gx * cell + int(hash3(gx, 10, gz, seed) * cell)
			var z := gz * cell + int(hash3(gx, 11, gz, seed) * cell)
			if x < 2 or z < 2 or x > w - 3 or z > d - 3:
				continue
			var y := _surface(x, z)
			if world.get_block(x, y, z) != VoxelDefs.GRASS or world.get_block(x, y + 1, z) != VoxelDefs.AIR:
				continue
			if absf(x - stream_center(z, seed, n["stream"])) < 7.0 or outcrop_r(x, z, n["outcrop"]) < 1.05:
				continue
			var p := clampf(0.35 + forest.get_noise_2d(x, z) * 0.6, 0.0, 0.85)
			if hash3(gx, 12, gz, seed) > p:
				continue
			var hs := hash3(gx, 13, gz, seed)
			var sp: String
			var height: float
			if species_n.get_noise_2d(x, z) + (y - 26) * 0.03 > 0.05:
				sp = "pine" if hs < 0.5 else "spruce"
				height = 11.0 + hash3(gx, 14, gz, seed) * 6.0
			else:
				sp = "oak" if hs < 0.55 else "birch"
				height = 9.0 + hash3(gx, 14, gz, seed) * 5.0
			var radius := 0.14 + hash3(gx, 15, gz, seed) * 0.16
			var lean_dir := hash3(gx, 16, gz, seed) * TAU
			var lean := hash3(gx, 17, gz, seed) * 8.0
			out.append(TreeLogic.make_tree(sp, Vector3(x + 0.5, y + 1, z + 0.5), height, radius, lean_dir, lean))
	return out


## M4 fire (decided by Kyle): dead fallen logs lie in the woods, so dry
## wood (for a fire drill's hearth board and good fuel) exists on day 1.
## Fresh-felled wood is green and takes 2 game days to season. Placed after
## the scatter so the rest of the world stays as it was for the same seed.
func _place_deadfall(placed: Array) -> Array:
	var out: Array = []
	var k := 0
	for t in placed:
		if t["type"] != "tree":
			continue
		k += 1
		if hash3(k, 70, 0, seed) > 0.14:
			continue
		var tp: Vector3 = t["pos"]
		var ang := hash3(k, 71, 0, seed) * TAU
		var start := tp + Vector3(cos(ang), 0.0, sin(ang)) * (2.0 + hash3(k, 72, 0, seed) * 2.0)
		var dir_ang := hash3(k, 73, 0, seed) * TAU
		var dir := Vector3(cos(dir_ang), 0.0, sin(dir_ang))
		var length := snappedf(2.5 + hash3(k, 74, 0, seed) * 2.5, 0.25)
		var g0 := _ground(int(floor(start.x)), int(floor(start.z)), fposmod(start.x, 1.0), fposmod(start.z, 1.0))
		var end := start + dir * length
		var g1 := _ground(int(floor(end.x)), int(floor(end.z)), fposmod(end.x, 1.0), fposmod(end.z, 1.0))
		if g0 == Vector3.INF or g1 == Vector3.INF or absf(g0.y - g1.y) > 0.6:
			continue
		var radius := 0.1 + hash3(k, 75, 0, seed) * 0.08
		var species: String = t["species"]
		var cond := "punky" if hash3(k, 76, 0, seed) < 0.25 else "deadwood"
		out.append({"type": "log", "species": species, "condition": cond, "pos": Vector3(g0.x, maxf(g0.y, g1.y) + radius, g0.z),
			"dir": dir, "length": length, "radius": radius, "bark": 0})
	return out


## Ground position on top of column (x, z), or Vector3.INF if it's water or
## not open ground.
func _ground(x: int, z: int, fx := 0.5, fz := 0.5) -> Vector3:
	if x < 1 or z < 1 or x >= world.size_blocks.x - 1 or z >= world.size_blocks.z - 1:
		return Vector3.INF
	var y := _surface(x, z)
	var top := world.get_block(x, y, z)
	if top == VoxelDefs.WATER or world.get_block(x, y + 1, z) != VoxelDefs.AIR:
		return Vector3.INF
	return Vector3(x + fx, y + 1, z + fz)


static func _item(st: Dictionary, pos: Vector3) -> Dictionary:
	st["type"] = "item"
	st["pos"] = pos
	return st


## Milestone 2 gathering: fallen sticks under trees, cobbles (hammerstones)
## along the stream, chert nodules on the limestone hill, nettle patches in
## the damp valley. Deterministic from the seed.
func _place_scatter(n: Dictionary, trees: Array) -> Array:
	var out: Array = []
	var k := 0
	for t in trees:
		k += 1
		var h := hash3(k, 30, 0, seed)
		if h > 0.55:
			continue
		var tp: Vector3 = t["pos"]
		var ang := hash3(k, 31, 0, seed) * TAU
		var dist := 1.2 + hash3(k, 32, 0, seed) * 2.0
		var px := tp.x + cos(ang) * dist
		var pz := tp.z + sin(ang) * dist
		var g := _ground(int(floor(px)), int(floor(pz)), fposmod(px, 1.0), fposmod(pz, 1.0))
		if g == Vector3.INF:
			continue
		var cond := "punky" if hash3(k, 33, 0, seed) < 0.2 else "deadwood"
		out.append(_item(Gathering.stack_of("stick", t["species"], cond, 1 + int(h < 0.2)), g))
	var stream: FastNoiseLite = n["stream"]
	for z in range(4, world.size_blocks.z - 4, 5):
		for side in [-1, 1]:
			var hz := hash3(z, 40 + side, 0, seed)
			if hz > 0.7:
				continue
			var sc := stream_center(z, seed, stream)
			var x := int(round(sc + side * (3.0 + hash3(z, 42, side, seed) * 2.5)))
			var g := _ground(x, z, 0.3 + hz * 0.4, 0.5)
			if g == Vector3.INF:
				continue
			var mat := "limestone" if hash3(z, 43, side, seed) < 0.3 else "granite"
			var cond := "weathered" if hash3(z, 44, side, seed) < 0.3 else "sound"
			out.append(_item(Gathering.stack_of("hammerstone", mat, cond), g))
	var outcrop: FastNoiseLite = n["outcrop"]
	var cell := 5
	for gz in range(int(OUTCROP_CENTER.y - OUTCROP_RADIUS) / cell, int(OUTCROP_CENTER.y + OUTCROP_RADIUS) / cell + 1):
		for gx in range(int(OUTCROP_CENTER.x - OUTCROP_RADIUS) / cell, int(OUTCROP_CENTER.x + OUTCROP_RADIUS) / cell + 1):
			var x := gx * cell + int(hash3(gx, 50, gz, seed) * cell)
			var z := gz * cell + int(hash3(gx, 51, gz, seed) * cell)
			if outcrop_r(x, z, outcrop) > 0.95 or hash3(gx, 52, gz, seed) > 0.45:
				continue
			var g := _ground(x, z)
			if g == Vector3.INF:
				continue
			var hc := hash3(gx, 53, gz, seed)
			var cond := "flawed" if hc < 0.15 else ("weathered" if hc < 0.4 else "sound")
			out.append(_item(Gathering.stack_of("chert_nodule", "chert", cond), g))
	cell = 7
	var spi := 0
	var species: Array = GameData.plants_cfg("species").keys()
	species.sort()
	for sp in species:
		spi += 1
		var pd := GameData.plant(sp)
		var where: String = pd["where"]
		var dens := float(pd["density"])
		for gz in world.size_blocks.z / cell:
			for gx in world.size_blocks.x / cell:
				# Nettle keeps its old hashes, so existing worlds place it as before.
				var salt := 0 if sp == "nettle" else 100 * spi
				var x := gx * cell + int(hash3(gx, 60 + salt, gz, seed) * cell)
				var z := gz * cell + int(hash3(gx, 61 + salt, gz, seed) * cell)
				var dist := absf(x - stream_center(z, seed, stream))
				var p := dens * 0.08
				match where:
					"valley":
						if dist > 5.0 and dist < 14.0:
							p = dens
					"meadow":
						if dist >= 14.0:
							p = dens
					"stream_edge":
						p = dens if dist >= 1.3 and dist < STREAM_HALF_WIDTH - 0.2 else 0.0
					"forest", "under_oak":
						p = dens
					"outcrop_edge":
						var orr := outcrop_r(x, z, outcrop)
						p = dens if orr >= 0.95 and orr < 1.4 else 0.0
				if hash3(gx, 62 + salt, gz, seed) > p:
					continue
				if where == "stream_edge":
					var gb := _shallow_bed(x, z)
					if gb != Vector3.INF:
						out.append(Gathering.make_plant(sp, gb))
					continue
				var g := _ground(x, z)
				if g == Vector3.INF or world.get_block(x, _surface(x, z), z) != VoxelDefs.GRASS:
					continue
				if where == "forest" and trees_near(trees, g, 4.0) == 0:
					continue
				if where == "under_oak" and not oak_near(trees, g, 3.0):
					continue
				out.append(Gathering.make_plant(sp, g))
	return out


## Top of the stream bed at column (x, z) under shallow water (at most a
## block deep), or Vector3.INF.
func _shallow_bed(x: int, z: int) -> Vector3:
	if x < 1 or z < 1 or x >= world.size_blocks.x - 1 or z >= world.size_blocks.z - 1:
		return Vector3.INF
	var y := WATER_LEVEL
	var depth := 0
	while y > 0 and world.get_block(x, y, z) == VoxelDefs.WATER:
		y -= 1
		depth += 1
	if depth < 1 or depth > 1 or world.get_block(x, y, z) == VoxelDefs.AIR:
		return Vector3.INF
	return Vector3(x + 0.5, y + 1, z + 0.5)


static func oak_near(trees: Array, p: Vector3, r: float) -> bool:
	for t in trees:
		if t.get("species", "") == "oak" and Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
			return true
	return false


static func trees_near(trees: Array, p: Vector3, r: float) -> int:
	var n := 0
	for t in trees:
		if Vector2((t["pos"] as Vector3).x - p.x, (t["pos"] as Vector3).z - p.z).length() <= r:
			n += 1
	return n
