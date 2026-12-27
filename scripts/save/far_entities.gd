class_name FarEntities
extends RefCounted
## Memory given back as players explore, step 4 (Block, question 1602,
## 2026-12-21): the generated trees, plants, items and fallen logs of a region
## far from every player that nobody has changed are let go from the
## EntityManager (a 512 m region holds about 7,500 of them, ~25 MB with their
## index entries), and taken back from the seed's copy
## (`world.generated_entities`) before a player comes near again.
##
## Nothing is made again from the seed: the copy the generator kept is what
## they were, and a region's build isn't repeatable (camps, beaver dams,
## carvings and caves would run again). Only entities exactly as the seed made
## them go (a changed one stays, so does one removed while away); they come
## back through the same join queue as a background region's
## (`GeneratedEntities.add_region`), so views, co-op and saves see them as
## they did. Far regions are outside every active area, so nothing steps them
## while they are gone: the curing pass catches their cells up when a player
## returns, as it does for land the player walked away from.
##
## A save leaves them out (they aren't removed: `is_let_go`), and a load takes
## every one back first (`take_all_back`). Only the host or a game alone lets
## them go (`GameAuthority.far_entities`, set by main; tests turn it on
## where they ask).

const META := "gen_far"
## Regions further than keep_m + this from every player let their untouched
## entities go, and take them back within keep_m + RELOAD_M (well before the
## view or an active area reaches them).
const UNLOAD_M := 384.0
const RELOAD_M := 256.0
const BUDGET_US := 1000   # time a frame spends letting a region go
## Types that go. Ones a system steps wherever they are (fires every game
## minute, camps' storage and traps) stay.
const TYPES := {"tree": true, "plant": true, "item": true, "log": true}


## {"recs": {region: PackedInt64Array of indices into
## world.generated_entities let go, ascending}, "flags": PackedByteArray (1 =
## let go, by index), "work": {} or the region being let go, "n": baseline size}
static func _state(world: VoxelWorld) -> Dictionary:
	if not world.has_meta(META):
		clear(world)
	var st: Dictionary = world.get_meta(META)
	if int(st["n"]) > world.generated_entities.size():
		clear(world)   # the world was made again
		st = world.get_meta(META)
	return st


## Forget every region let go (the manager was filled again from the seed).
static func clear(world: VoxelWorld) -> void:
	world.set_meta(META, {"recs": {}, "flags": PackedByteArray(), "work": {}, "n": 0})


## How many generated entities are let go now.
static func let_go(world: VoxelWorld) -> int:
	if not world.has_meta(META):
		return 0
	var n := 0
	for r in (world.get_meta(META)["recs"] as Dictionary).values():
		n += (r as PackedInt64Array).size()
	return n


## Regions with entities let go.
static func regions(world: VoxelWorld) -> Array:
	if not world.has_meta(META):
		return []
	return (world.get_meta(META)["recs"] as Dictionary).keys()


## True if the generated entity at index k of world.generated_entities is let
## go (absent from the manager, but not removed). Cheap: a save asks it of
## every generated entity it doesn't find.
static func is_let_go(world: VoxelWorld, k: int) -> bool:
	if not world.has_meta(META):
		return false
	var flags: PackedByteArray = world.get_meta(META)["flags"]
	return k < flags.size() and flags[k] == 1


## Every 5 s or so (the authority's region checks): take back the regions a
## player came near, and start letting go one far from every player.
static func check(world: VoxelWorld, entities: EntityManager, points: Array) -> void:
	if points.is_empty():
		return
	var st := _state(world)
	var recs: Dictionary = st["recs"]
	var now := false
	for r in recs.keys():
		var d := _min_dist(r, points)
		if d <= world.keep_m + RELOAD_M:
			_take_back(world, entities, r)
			now = now or d <= world.keep_m   # a player is there already (respawned, teleported)
	if now:
		GeneratedEntities.join_all(world, entities)
	if not (st["work"] as Dictionary).is_empty():
		return
	var joining := _joining_regions(world)
	for r in world.gen.built_regions():
		if recs.has(r) or joining.has(r):
			continue
		if _min_dist(r, points) > world.keep_m + UNLOAD_M:
			_start(world, st, r)
			return


## A player appears at `pos` (a respawn at a camp far away): regions let go
## round them come back, the ones they stand in at once, without waiting for
## the next `check`.
static func arrive(world: VoxelWorld, entities: EntityManager, pos: Vector3) -> void:
	if not world.has_meta(META):
		return
	var now := false
	for r in (world.get_meta(META)["recs"] as Dictionary).keys():
		var d := _min_dist(r, [pos])
		if d <= world.keep_m + RELOAD_M:
			_take_back(world, entities, r)
			now = now or d <= world.keep_m
	if now:
		GeneratedEntities.join_all(world, entities)


## Let go of the region being let go for about `budget_us` (below 0: all of it
## now, for tests).
static func step(world: VoxelWorld, entities: EntityManager, budget_us := BUDGET_US) -> void:
	if not world.has_meta(META):
		return
	var st: Dictionary = world.get_meta(META)
	var w: Dictionary = st["work"]
	if w.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var gen: Array = world.generated_entities
	var live := entities.entities
	var ranges: Array = w["ranges"]
	var ri: int = w["ri"]
	var r: Vector2i = w["r"]
	var idx: PackedInt64Array = st["recs"][r]
	var flags: PackedByteArray = st["flags"]
	if flags.size() < gen.size():
		flags.resize(gen.size())
	# A column at a time, each let go before the clock is read: taking an
	# entity out of the manager and its views costs about three times the
	# comparing.
	while ri < ranges.size():
		var rg: Vector2i = ranges[ri]
		var ids: Array = []
		for k in range(rg.x, rg.x + rg.y):
			var e: Dictionary = gen[k]
			if not TYPES.has(e["type"]):
				continue
			var cur = live.get(e["id"])
			if cur != null and cur == e:
				idx.append(k)
				flags[k] = 1
				ids.append(int(e["id"]))
		ri += 1
		entities.unload_generated(ids)
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	st["recs"][r] = idx
	st["flags"] = flags
	st["n"] = gen.size()
	w["ri"] = ri
	if ri >= ranges.size():
		st["work"] = {}


## Take every region back now.
static func take_all_back(world: VoxelWorld, entities: EntityManager) -> void:
	if not world.has_meta(META):
		return
	FarLand.take_all_back(world)   # the seed's copies of stowed regions first
	for r in (world.get_meta(META)["recs"] as Dictionary).keys():
		_take_back(world, entities, r)
	GeneratedEntities.join_all(world, entities)


## Take these regions back if they are let go (a load whose changes reach
## them; `GeneratedEntities.from_save`).
static func take_back_regions(world: VoxelWorld, entities: EntityManager, list: Array) -> void:
	if not world.has_meta(META):
		return
	var recs: Dictionary = world.get_meta(META)["recs"]
	for r in list:
		if recs.has(r):
			_take_back(world, entities, r)


## Queue a region's entities that were let go to join again, a few each frame
## (`GeneratedEntities.join_some`); a save treats them as still joining.
static func _take_back(world: VoxelWorld, entities: EntityManager, r: Vector2i) -> void:
	FarLand.take_back(world, r)   # its seed copies, if its land is stowed
	var st := _state(world)
	var idx: PackedInt64Array = st["recs"][r]
	st["recs"].erase(r)
	var w: Dictionary = st["work"]
	if not w.is_empty() and w["r"] == r:
		st["work"] = {}
	var gen: Array = world.generated_entities
	var flags: PackedByteArray = st["flags"]
	var live := entities.entities
	var list: Array = []
	for k in idx:
		flags[k] = 0
		var e: Dictionary = gen[k]
		if not live.has(e["id"]):
			list.append(e)
	st["flags"] = flags
	if list.is_empty():
		return
	var q: Array = world.get_meta(GeneratedEntities.QUEUE, [])
	q.append({"list": list, "i": 0})
	world.set_meta(GeneratedEntities.QUEUE, q)


static func _start(world: VoxelWorld, st: Dictionary, r: Vector2i) -> void:
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	var ranges: Array = []
	for dz in per:
		for dx in per:
			var v = world.generated_cols.get(GeneratedEntities.column_key(Vector2i(r.x * per + dx, r.y * per + dz)))
			if v != null:
				ranges.append(v)
	# In baseline order, so the indices let go stay ascending.
	ranges.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	st["recs"][r] = PackedInt64Array()
	st["work"] = {"r": r, "ranges": ranges, "ri": 0}


## Regions whose entities are still joining (a background region's, or ones
## being taken back): left alone until they are in.
static func _joining_regions(world: VoxelWorld) -> Dictionary:
	var out := {}
	for job in world.get_meta(GeneratedEntities.QUEUE, []):
		var list: Array = job["list"]
		if not list.is_empty():
			out[region_of_id(int(list[0]["id"]))] = true
	return out


## The region of a generated entity's id (`GeneratedEntities.id_for`).
static func region_of_id(id: int) -> Vector2i:
	var key := GeneratedEntities.column_of(id)
	return WorldGenerator.region_of_column(Vector2i((key >> 16) - 32768, (key & 0xffff) - 32768))


## Distance on the ground from the nearest point to region r's square.
static func _min_dist(r: Vector2i, points: Array) -> float:
	var size := float(WorldGenerator.REGION)
	var x0 := r.x * size
	var z0 := r.y * size
	var best := INF
	for p in points:
		var q: Vector3 = p
		var dx := maxf(maxf(x0 - q.x, q.x - (x0 + size)), 0.0)
		var dz := maxf(maxf(z0 - q.z, q.z - (z0 + size)), 0.0)
		best = minf(best, sqrt(dx * dx + dz * dz))
	return best
