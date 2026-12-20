class_name GeneratedEntities
extends RefCounted
## World generation phase 1: the bigger map has thousands of generated trees,
## plants, sticks and stones. They are rebuilt from the seed like untouched
## chunks, so a save keeps only the generated ones the player changed or
## removed, plus everything else (felled logs, fires, dropped items...).
##
## The generator places its entities chunk column by chunk column (world
## generation phase 2, step 3) and gives each an id from its column and its
## place in the column's list (`id_for`), at or above GEN_BASE, so ids never
## change when columns come and go and never meet the ids the manager hands
## out (1, 2, ...). It keeps a pristine copy in `world.generated_entities`;
## the manager gets deep copies.

const GEN_BASE := 1 << 52
const PER_COLUMN := 1 << 16


## The id of the k-th generated entity of chunk column cc.
static func id_for(cc: Vector2i, k: int) -> int:
	var key := ((cc.x + 32768) << 16) | (cc.y + 32768)
	return GEN_BASE + key * PER_COLUMN + k


static func is_generated_id(id: int) -> bool:
	return id >= GEN_BASE


const PENDING := "gen_pending"   # world meta: saved changes to regions not made yet


## Fill a fresh manager with copies of the generated entities (same ids).
static func spawn_all(world: VoxelWorld, entities: EntityManager) -> void:
	world.set_meta(PENDING, {"removed": {}, "changed": {}})
	world.set_meta(QUEUE, [])   # `_copies` has every region made so far
	entities.replace_all(_copies(world), 1)


const QUEUE := "gen_join"   # world meta: regions whose entities are still joining, [{"list", "i"}]
const JOIN_BUDGET_US := 1500   # time a frame spends taking a background region's entities in


## A region was made while playing (VoxelWorld.region_built): add copies of
## its entities, minus the ones a loaded save removed and with the ones it
## changed, which were kept waiting for this region. `slowly` (a region made
## in the background, far from every player; the frame hitches pass,
## 2026-12-19: adding a region's thousands of entities in one frame held it
## ~100 ms): they join over the next frames instead (`join_some`, from the
## authority's tick). A region made at once, and a save, take in whatever is
## still joining first (`join_all`), so the order regions join in is kept.
static func add_region(world: VoxelWorld, entities: EntityManager, list: Array, slowly := false) -> void:
	if slowly:
		var q: Array = world.get_meta(QUEUE, [])
		q.append({"list": list, "i": 0})
		world.set_meta(QUEUE, q)
		return
	join_all(world, entities)
	_join(world, entities, list, 0, list.size())


## How many generated entities of regions made in the background are still
## to join the world.
static func joining(world: VoxelWorld) -> int:
	var n := 0
	for job in world.get_meta(QUEUE, []):
		n += (job["list"] as Array).size() - int(job["i"])
	return n


## Take in entities of regions made in the background for about
## `budget_us` of this frame.
static func join_some(world: VoxelWorld, entities: EntityManager, budget_us := JOIN_BUDGET_US) -> void:
	var q: Array = world.get_meta(QUEUE, [])
	if q.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not q.is_empty():
		var job: Dictionary = q[0]
		var list: Array = job["list"]
		var i: int = job["i"]
		var to := mini(i + 64, list.size())
		_join(world, entities, list, i, to)
		job["i"] = to
		if to >= list.size():
			q.pop_front()
		if Time.get_ticks_usec() - t0 >= budget_us:
			break


## Take in everything still joining, now (a save, a region made at once).
static func join_all(world: VoxelWorld, entities: EntityManager) -> void:
	var q: Array = world.get_meta(QUEUE, [])
	while not q.is_empty():
		var job: Dictionary = q.pop_front()
		var list: Array = job["list"]
		_join(world, entities, list, int(job["i"]), list.size())


static func _join(world: VoxelWorld, entities: EntityManager, list: Array, from: int, to: int) -> void:
	var pend: Dictionary = world.get_meta(PENDING, {"removed": {}, "changed": {}})
	var removed: Dictionary = pend["removed"]
	var changed: Dictionary = pend["changed"]
	var out: Array = []
	for k in range(from, to):
		var e: Dictionary = list[k]
		var id := int(e["id"])
		if removed.has(id):
			removed.erase(id)
			continue
		if changed.has(id):
			out.append(changed[id])
			changed.erase(id)
			continue
		out.append(e.duplicate(true))
	entities.add_generated(out)


## Save data: generated entities only where they differ from the pristine
## copy, plus saved changes still waiting for a region not made yet.
static func to_save(world: VoxelWorld, entities: EntityManager) -> Dictionary:
	join_all(world, entities)   # entities still joining would read as removed
	var removed := PackedInt64Array()
	var list := []
	var live := entities.entities
	var gen: Array = world.generated_entities
	for k in _differing(gen, live):
		var cur = live.get(gen[k]["id"])
		if cur == null:
			removed.append(int(gen[k]["id"]))
		else:
			list.append(cur)
	var pend: Dictionary = world.get_meta(PENDING, {"removed": {}, "changed": {}})
	for id in pend["removed"]:
		removed.append(int(id))
	for id in pend["changed"]:
		list.append(pend["changed"][id])
	# Everything else, in id order (only these few are sorted: sorting every
	# id took a tenth of a second of each save on a walked-over map).
	var ids: Array = []
	for id in live:
		if id < GEN_BASE:
			ids.append(id)
	ids.sort()
	for id in ids:
		list.append(live[id])
	return {"removed": removed, "list": list, "next_id": entities.next_id}


## Put the manager at the seed's entities plus the saved changes. Changes to
## generated entities of regions not made yet wait in the world's meta until
## their region is made (`add_region`).
##
## The manager already holds this world's entities (from `spawn_all`, an
## earlier load and the regions made since), so only the ones that differ
## from the save are touched (the 2026-12-19 bug test, asked for by Kyle:
## rebuilding all 220,000 of a walked-over map and every view of them held a
## load for 4.4 s of its 4.6 s). `rebuild` makes them all again instead, for
## a manager that holds another world's entities (the world was just made
## again from another seed or span); both leave the same entities.
static func from_save(world: VoxelWorld, entities: EntityManager, data: Dictionary, rebuild := false) -> bool:
	if rebuild:
		return _rebuild(world, entities, data)
	join_all(world, entities)
	var live := entities.entities
	var gone := {}
	for id in (data["removed"] as PackedInt64Array):
		gone[id] = true
	var changed := {}
	var others: Array = []
	for e in data["list"]:
		if is_generated_id(int(e["id"])):
			changed[int(e["id"])] = e
		else:
			others.append(e)
	# Everything the manager made itself goes unless the save has it as it is.
	var keep := {}
	for e in others:
		var cur = live.get(int(e["id"]))
		if cur != null and cur == e:
			keep[int(e["id"])] = true
	var drop: Array = []
	for id in live:
		if id < GEN_BASE and not keep.has(id):
			drop.append(id)
	for id in drop:
		entities.remove(id)
	# Generated entities: back to the seed's, but for the save's changes.
	var back: Array = []
	var gen: Array = world.generated_entities
	var expect := gen.size()
	for k in _differing(gen, live, gone, changed):
		var pristine: Dictionary = gen[k]
		var id: int = pristine["id"]
		var cur = live.get(id)
		if gone.has(id):
			gone.erase(id)
			expect -= 1
			if cur != null:
				entities.remove(id)
			continue
		var want: Dictionary = pristine
		if changed.has(id):
			want = changed[id]
			changed.erase(id)
		if cur == null:
			if want == pristine:
				back.append(want.duplicate(true))
			else:
				entities.put(want.duplicate(true))
		elif cur != want:
			entities.put(want.duplicate(true))
	entities.add_generated(back)
	entities.next_id = int(data["next_id"])
	for e in others:
		expect += 1
		if not keep.has(int(e["id"])):
			entities.put((e as Dictionary).duplicate(true))
		entities.next_id = maxi(entities.next_id, int(e["id"]) + 1)
	if live.size() != expect:
		return _rebuild(world, entities, data)   # it held something that isn't this world's
	# What is left is for regions not made yet.
	world.set_meta(PENDING, {"removed": gone, "changed": changed})
	entities.adds_removes += 1
	entities.entities_reloaded.emit()
	return true


## Which generated entities (indices into `gen`, in order) aren't in `live`
## as the seed made them: gone or changed. With `also` dictionaries of ids
## (a save's removed and changed ones), those entities count too. The
## comparing is shared between the worker threads while this one waits (a
## walked-over map has 220,000 to compare: 0.5 s of every save on one thread);
## the workers only read `gen`, `live` and `also`, like the chunk fill's.
static func _differing(gen: Array, live: Dictionary, also_a := {}, also_b := {}) -> PackedInt64Array:
	var parts := WorkerThreads.count()
	if parts <= 1 or gen.size() < 4096:
		return _differing_part(gen, live, also_a, also_b, 0, gen.size())
	var found: Array = []
	found.resize(parts)
	var n := gen.size()
	var gid := WorkerThreadPool.add_group_task(func(i: int) -> void:
		found[i] = _differing_part(gen, live, also_a, also_b, n * i / parts, n * (i + 1) / parts),
		parts, parts, true, "entity_diff")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	var out := PackedInt64Array()
	for f in found:
		out.append_array(f)
	return out


static func _differing_part(gen: Array, live: Dictionary, also_a: Dictionary, also_b: Dictionary, from: int, to: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	var plain := also_a.is_empty() and also_b.is_empty()
	for k in range(from, to):
		var p: Dictionary = gen[k]
		var cur = live.get(p["id"])
		if cur == null or cur != p or (not plain and (also_a.has(p["id"]) or also_b.has(p["id"]))):
			out.append(k)
	return out


## `from_save` from nothing: every entity made again, and `entities_reset`.
static func _rebuild(world: VoxelWorld, entities: EntityManager, data: Dictionary) -> bool:
	var by_id := {}
	for e in world.generated_entities:
		by_id[int(e["id"])] = e   # `replace_all` copies them
	var pend := {"removed": {}, "changed": {}}
	for id in (data["removed"] as PackedInt64Array):
		if by_id.has(id):
			by_id.erase(id)
		else:
			pend["removed"][id] = true
	for e in data["list"]:
		var id := int(e["id"])
		if is_generated_id(id) and not by_id.has(id):
			pend["changed"][id] = e
		else:
			by_id[id] = e
	world.set_meta(PENDING, pend)
	world.set_meta(QUEUE, [])   # every region made so far is in here
	var ids := by_id.keys()
	ids.sort()
	var list := []
	for id in ids:
		list.append(by_id[id])
	entities.replace_all(list, int(data["next_id"]))
	return true


static func _copies(world: VoxelWorld) -> Array:
	var out := []
	for e in world.generated_entities:
		out.append((e as Dictionary).duplicate(true))
	return out
