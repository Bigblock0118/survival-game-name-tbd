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
	for pristine in world.generated_entities:
		var id := int(pristine["id"])
		if not entities.entities.has(id):
			removed.append(id)
		elif entities.entities[id] != pristine:
			list.append(entities.entities[id])
	var pend: Dictionary = world.get_meta(PENDING, {"removed": {}, "changed": {}})
	for id in pend["removed"]:
		removed.append(int(id))
	for id in pend["changed"]:
		list.append(pend["changed"][id])
	var ids := entities.entities.keys()
	ids.sort()
	for id in ids:
		if not is_generated_id(int(id)):
			list.append(entities.entities[id])
	return {"removed": removed, "list": list, "next_id": entities.next_id}


## Rebuild the manager from the seed's entities plus the saved changes.
## Changes to generated entities of regions not made yet wait in the
## world's meta until their region is made (`add_region`).
static func from_save(world: VoxelWorld, entities: EntityManager, data: Dictionary) -> bool:
	var by_id := {}
	for e in _copies(world):
		by_id[int(e["id"])] = e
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
	world.set_meta(QUEUE, [])   # `_copies` had every region made so far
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
