class_name FarLand
extends RefCounted
## Memory given back as players explore, step 6 (Block, question 91008,
## 2026-12-26: "land far behind every player is let go and taken back on
## return, so memory stays flat on long trips"). Steps 3 and 4 packed far
## column data (`VoxelWorld.pack_far`) and let far untouched entities go
## (`FarEntities`), but what they kept still grew about 100 MB for every
## 1,000 blocks of a straight trip: the seed's copy of every let-go entity
## (`world.generated_entities`, which saves compare against and the entities
## come back from), the packed column data, and the placement caches of
## columns beside regions never made (`WorldGenerator._tree_cache`,
## `_clump_cache`).
##
## A region far from every player is stowed whole, a little each frame: those
## three are written to a file of its own in the user folder (`DIR`, one
## folder per running game, emptied when the world is made again and when
## the game next starts) and freed. What is left in memory is a placeholder
## per thing: a let-go entity's slot in `world.generated_entities` holds its
## id (an int, not its dictionary), a column's data and a column's cached
## trees and clumps hold `STOWED`. A region is taken back whole before a
## player comes near (`BACK_M`, further out than FarEntities takes its
## entities back), and at once whenever anything reads a placeholder
## (`VoxelWorld.column`, the placement caches), so nothing reads it
## differently: everything comes back exactly as it went.
##
## Only what is exactly as the seed made it is stowed: an entity a player
## changed stays in the manager (FarEntities keeps it), a column a player
## changed is filled and keeps its chunks (`pack_far` packs only columns not
## filled), so a save never needs a file back. Nothing here is saved: a load
## or a world made again takes back what it needs (`take_all_back`, `take_back`).
## Co-op: the host stows by every player's position, like FarEntities; a
## joined client stows its land's data too, by every player it knows of, but
## lets no entity go, so it has no seed copies to stow (question 93001 (b),
## `ReplicaAuthority._make_land_ahead`).

const META := "far_land"
## Regions further than keep_m + STOW_M from every player are stowed, and
## taken back within keep_m + BACK_M (before FarEntities.RELOAD_M, so the
## entities' copy is back when they join again).
const STOW_M := 512.0
const BACK_M := 384.0
const BUDGET_US := 1000   # time a frame spends stowing
const BATCH := 256        # let-go entities packed together
const STOWED := 0         # a column's data or cache stowed with its region
const DIR := "user://far_land"
const SWEPT := "far_land_swept"   # Engine meta: old games' folders removed this run


static func _state(world: VoxelWorld) -> Dictionary:
	if not world.has_meta(META):
		world.set_meta(META, {"dir": "", "regions": {}, "mem": {}, "job": {}, "back": {}, "n": 0})
	var st: Dictionary = world.get_meta(META)
	if int(st["n"]) > world.generated_entities.size():
		# The world was made again under us (`generate` clears first; this is
		# a guard): nothing stowed belongs to it.
		clear(world)
		st = world.get_meta(META)
	return st


## Forget every stowed region and delete its files (the world is made again
## or goes away). Their placeholders went with the world's own data.
static func clear(world: VoxelWorld) -> void:
	if world.has_meta(META):
		var dir: String = world.get_meta(META)["dir"]
		if dir != "":
			_remove_dir(dir)
	world.set_meta(META, {"dir": "", "regions": {}, "mem": {}, "job": {}, "back": {}, "n": 0})


## True if region r is stowed now (or not all back yet).
static func is_stowed(world: VoxelWorld, r: Vector2i) -> bool:
	if not world.has_meta(META):
		return false
	var st: Dictionary = world.get_meta(META)
	return (st["regions"] as Dictionary).has(r) or (st["back"] as Dictionary).has(r)


## The regions stowed now.
static func regions(world: VoxelWorld) -> Array:
	if not world.has_meta(META):
		return []
	return (world.get_meta(META)["regions"] as Dictionary).keys()


## True while a region is being stowed.
static func busy(world: VoxelWorld) -> bool:
	return world.has_meta(META) and not (world.get_meta(META)["job"] as Dictionary).is_empty()


## True while a region coming back still has entities' seed copies to unpack.
static func coming_back(world: VoxelWorld) -> bool:
	return world.has_meta(META) and not (world.get_meta(META)["back"] as Dictionary).is_empty()


## Every few seconds (the authority's region checks, after FarEntities.check):
## take back the stowed regions a player came near, and start stowing one far
## from every player.
static func check(world: VoxelWorld, points: Array) -> void:
	if points.is_empty() or world.gen == null:
		return
	var st := _state(world)
	for r in (st["regions"] as Dictionary).keys():
		if FarEntities._min_dist(r, points) <= world.keep_m + BACK_M:
			_begin_back(world, st, r)   # a little each frame (`step`): unpacking a region's entities took about 4 ms
	var job: Dictionary = st["job"]
	if not job.is_empty():
		if FarEntities._min_dist(job["r"], points) <= world.keep_m + BACK_M:
			take_back(world, job["r"])   # turned round
		return
	var joining := FarEntities._joining_regions(world)
	var fe: Dictionary = world.get_meta(FarEntities.META) if world.has_meta(FarEntities.META) else {}
	var fe_work: Dictionary = fe.get("work", {})
	var building = world.gen.job_region()
	for r in world.gen.built_regions():
		if (st["regions"] as Dictionary).has(r) or (st["back"] as Dictionary).has(r) or joining.has(r):
			continue
		if not fe_work.is_empty() and fe_work["r"] == r:
			continue   # its entities are being let go: stowed after
		if building != null and ((r as Vector2i) - (building as Vector2i)).abs().x <= 1 and ((r as Vector2i) - (building as Vector2i)).abs().y <= 1:
			continue   # the region being made reads its neighbours' caches
		if FarEntities._min_dist(r, points) > world.keep_m + STOW_M:
			_start(world, st, r)
			return


static func _start(world: VoxelWorld, st: Dictionary, r: Vector2i) -> void:
	var ks := PackedInt64Array()
	if world.has_meta(FarEntities.META):
		var recs: Dictionary = world.get_meta(FarEntities.META)["recs"]
		if recs.has(r):
			ks = (recs[r] as PackedInt64Array).duplicate()
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	var cols: Array[Vector2i] = []
	for dz in per:
		for dx in per:
			cols.append(Vector2i(r.x * per + dx, r.y * per + dz))
	st["job"] = {"r": r, "ks": ks, "i": 0, "cols": cols, "c": 0,
		"rec": {"ents": [], "cols": {}, "trees": {}, "clumps": {}}}


## Stow the region being stowed for about `budget_us` (below 0: all of it
## now, for tests).
static func step(world: VoxelWorld, budget_us := BUDGET_US) -> void:
	if not world.has_meta(META):
		return
	var st: Dictionary = world.get_meta(META)
	var job: Dictionary = st["job"]
	if job.is_empty():
		_step_back(world, st, Time.get_ticks_usec(), budget_us)
		return
	var t0 := Time.get_ticks_usec()
	if not _step_back(world, st, t0, budget_us):
		return
	var rec: Dictionary = job["rec"]
	var gen: Array = world.generated_entities
	var ks: PackedInt64Array = job["ks"]
	var i: int = job["i"]
	# The let-go entities' seed copies, BATCH at a time.
	while i < ks.size():
		var to := mini(i + BATCH, ks.size())
		var part := ks.slice(i, to)
		var list: Array = []
		for k in part:
			var e = gen[k]
			list.append(e)
			gen[k] = int((e as Dictionary)["id"])
		var raw := var_to_bytes(list)
		(rec["ents"] as Array).append([part, raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)])
		i = to
		job["i"] = i
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			return
	# Each column's packed data and cached trees and clumps.
	var cols: Array[Vector2i] = job["cols"]
	var c: int = job["c"]
	var g := world.gen
	while c < cols.size():
		var cc: Vector2i = cols[c]
		c += 1
		var v = world.columns.get(cc)
		if v is PackedByteArray:
			rec["cols"][cc] = v
			world.columns[cc] = STOWED   # an existing key: fill workers may be reading the dictionary
			world.packed_columns -= 1
			world.stowed_columns += 1
			world.drop_pending_chunks_later(cc)
		var tc = g._tree_cache.get(cc)
		if tc is Array or tc is PackedByteArray:
			rec["trees"][cc] = tc if tc is PackedByteArray else _pack(tc)
			g._tree_cache[cc] = STOWED
		var kc = g._clump_cache.get(cc)
		if kc is Dictionary or kc is PackedByteArray:
			rec["clumps"][cc] = kc if kc is PackedByteArray else _pack(kc)
			g._clump_cache[cc] = STOWED
		job["c"] = c
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			return
	_put(st, job["r"], var_to_bytes(rec))
	st["regions"][job["r"]] = true
	st["n"] = gen.size()
	st["job"] = {}


## Take region r back now if it is stowed (or being stowed): its entities'
## seed copies, column data and caches are put back as they were.
static func take_back(world: VoxelWorld, r: Vector2i) -> void:
	if not world.has_meta(META):
		return
	var st: Dictionary = world.get_meta(META)
	var job: Dictionary = st["job"]
	if not job.is_empty() and job["r"] == r:
		st["job"] = {}
		_apply(world, job["rec"])
		return
	if (st["regions"] as Dictionary).has(r):
		_begin_back(world, st, r)
	var b = (st["back"] as Dictionary).get(r)
	if b != null:
		_unpack_ents(world, b, -1, 0)
		st["back"].erase(r)


## Region r's file read and its column data and caches put back (cheap);
## its entities' seed copies are unpacked by `step` or `take_back`.
static func _begin_back(world: VoxelWorld, st: Dictionary, r: Vector2i) -> void:
	st["regions"].erase(r)
	var bytes := _take(st, r)
	if bytes.is_empty():
		push_error("FarLand: region %s's stowed land is missing" % r)
		return
	var rec: Dictionary = bytes_to_var(bytes)
	var ents: Array = rec["ents"]
	rec["ents"] = []
	_apply(world, rec)
	if not ents.is_empty():
		st["back"][r] = {"ents": ents, "i": 0}


## Unpack the seed copies of regions coming back for about `budget_us`
## (from `t0`). True when none are left.
static func _step_back(world: VoxelWorld, st: Dictionary, t0: int, budget_us: int) -> bool:
	var back: Dictionary = st["back"]
	while not back.is_empty():
		var r = back.keys()[0]
		if not _unpack_ents(world, back[r], budget_us, t0):
			return false
		back.erase(r)
	return true


## Put back the seed copies of a region coming back, part by part, for
## about `budget_us` from `t0` (all when below 0). True when all are back.
static func _unpack_ents(world: VoxelWorld, b: Dictionary, budget_us: int, t0: int) -> bool:
	var ents: Array = b["ents"]
	var i: int = b["i"]
	while i < ents.size():
		_apply(world, {"ents": [ents[i]], "cols": {}, "trees": {}, "clumps": {}})
		i += 1
		b["i"] = i
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			return i >= ents.size()
	return true


## Take every stowed region back now (a world filled again from its copies).
static func take_all_back(world: VoxelWorld) -> void:
	if not world.has_meta(META):
		return
	var st: Dictionary = world.get_meta(META)
	var job: Dictionary = st["job"]
	if not job.is_empty():
		take_back(world, job["r"])
	for r in (st["regions"] as Dictionary).keys():
		take_back(world, r)
	for r in (st["back"] as Dictionary).keys():
		take_back(world, r)


## The region of the generated entity at index k is taken back if its seed
## copy is stowed (an int in its slot).
static func ensure_entity(world: VoxelWorld, k: int) -> void:
	if world.generated_entities[k] is int:
		take_back(world, FarEntities.region_of_id(int(world.generated_entities[k])))


static func _apply(world: VoxelWorld, rec: Dictionary) -> void:
	var gen: Array = world.generated_entities
	for part in rec["ents"]:
		var ks: PackedInt64Array = part[0]
		var list: Array = bytes_to_var((part[2] as PackedByteArray).decompress(int(part[1]), FileAccess.COMPRESSION_ZSTD))
		for j in ks.size():
			gen[ks[j]] = list[j]
	for cc in rec["cols"]:
		if world.columns.get(cc) is int:   # not dropped meanwhile
			world.columns[cc] = rec["cols"][cc]
			world.packed_columns += 1
			world.stowed_columns -= 1
	var g := world.gen
	if g == null:
		return
	# Put back packed: unpacked by whatever reads them (`cached`).
	for cc in rec["trees"]:
		if g._tree_cache.get(cc) is int:   # not dropped as settled meanwhile
			g._tree_cache[cc] = rec["trees"][cc]
	for cc in rec["clumps"]:
		if g._clump_cache.get(cc) is int:
			g._clump_cache[cc] = rec["clumps"][cc]


## A placement cache's entry for column cc as it was (`WorldGenerator._tree_cache`,
## `_clump_cache`): taken back with its region when stowed, unpacked when
## packed. Null where there is none.
static func cached(gen: WorldGenerator, cache: Dictionary, cc: Vector2i) -> Variant:
	var v = cache.get(cc)
	if v is int:
		take_back(gen.world, WorldGenerator.region_of_column(cc))
		v = cache.get(cc)
	if v is PackedByteArray:
		v = _unpack(v)
		cache[cc] = v
	return v


static func _pack(v: Variant) -> PackedByteArray:
	var raw := var_to_bytes(v)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


static func _unpack(p: PackedByteArray) -> Variant:
	return bytes_to_var(p.slice(4).decompress(p.decode_u32(0), FileAccess.COMPRESSION_ZSTD))


## Write a region's record to its file (kept in memory if the folder can't
## be written).
static func _put(st: Dictionary, r: Vector2i, bytes: PackedByteArray) -> void:
	var dir := _dir(st)
	if dir != "":
		var f := FileAccess.open(_path(dir, r), FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()
			return
	st["mem"][r] = bytes


static func _take(st: Dictionary, r: Vector2i) -> PackedByteArray:
	if (st["mem"] as Dictionary).has(r):
		var b: PackedByteArray = st["mem"][r]
		st["mem"].erase(r)
		return b
	var dir: String = st["dir"]
	if dir == "":
		return PackedByteArray()
	var path := _path(dir, r)
	var bytes := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	return bytes


static func _path(dir: String, r: Vector2i) -> String:
	return "%s/r_%d_%d.bin" % [dir, r.x, r.y]


## This world's folder, made the first time a region is stowed: one per
## running game and world, so two games on one machine (co-op tried on one
## PC) never share one.
static func _dir(st: Dictionary) -> String:
	if st["dir"] != "":
		return st["dir"]
	if not Engine.has_meta(SWEPT):
		Engine.set_meta(SWEPT, true)
		_sweep_old()
	var dir := "%s/%d_%d" % [DIR, OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ""
	st["dir"] = dir
	return dir


## Folders left by games that are no longer running (one that crashed or was
## closed while land was stowed).
static func _sweep_old() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	for name in d.get_directories():
		var pid := int(name.get_slice("_", 0))
		if pid != OS.get_process_id() and not OS.is_process_running(pid):
			_remove_dir("%s/%s" % [DIR, name])


static func _remove_dir(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)
