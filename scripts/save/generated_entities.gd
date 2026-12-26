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
	return GEN_BASE + column_key(cc) * PER_COLUMN + k


static func is_generated_id(id: int) -> bool:
	return id >= GEN_BASE


## The key of chunk column cc, as `id_for` puts it in its ids.
static func column_key(cc: Vector2i) -> int:
	return ((cc.x + 32768) << 16) | (cc.y + 32768)


## The column key of a generated entity's id (`id_for`).
static func column_of(id: int) -> int:
	return (id - GEN_BASE) >> 16


const PENDING := "gen_pending"   # world meta: saved changes to regions not made yet


## Fill a fresh manager with copies of the generated entities (same ids).
static func spawn_all(world: VoxelWorld, entities: EntityManager) -> void:
	FarLand.take_all_back(world)   # every seed copy in place before they are copied
	world.set_meta(PENDING, {"removed": {}, "changed": {}})
	world.set_meta(QUEUE, [])   # `_copies` has every region made so far
	FarEntities.clear(world)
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


## Co-op client: the host removed generated entity `id`. When its region
## isn't made here yet, or a region's entities are still joining, the
## removal is remembered with the saved changes waiting for their regions
## (`PENDING`), so the seed's copy doesn't appear when the land is made
## (`_join`). True when it was remembered.
static func note_removed(world: VoxelWorld, id: int) -> bool:
	var key := column_of(id)
	var cc := Vector2i((key >> 16) - 32768, (key & 0xFFFF) - 32768)
	if world.region_ready(cc) and joining(world) == 0:
		return false   # its land is all in: taking the entity out is enough
	var pend: Dictionary = world.get_meta(PENDING, {"removed": {}, "changed": {}})
	(pend["removed"] as Dictionary)[id] = true
	(pend["changed"] as Dictionary).erase(id)
	world.set_meta(PENDING, pend)
	return true


## Save data: generated entities only where they differ from the pristine
## copy, plus saved changes still waiting for a region not made yet.
##
## Entities of a background region still joining (`join_some`) aren't
## removed, only not in yet: they are left out rather than taken in now
## (the efficiency audit, 2026-12-21: taking a region in held an autosave
## ~75 ms). With `a` (`quick`, the autosave) only the chunk columns where
## anything can have changed are compared: every cell the curing pass has
## ever stepped (`a.cell_cured`, all the land within reach of a player so
## far, where the game's systems run), the columns the manager saw changed,
## moved or removed (`entities.gen_touched`) and the columns of the changes
## a loaded save held (decided by Block, question 1600: comparing all of a
## walked-over map's generated entities held each autosave ~60 ms). Without
## it (a save the player asks for, a test) every one is compared.
static func to_save(world: VoxelWorld, entities: EntityManager, a: GameAuthority = null) -> Dictionary:
	var waiting := _still_joining(world)
	var removed := PackedInt64Array()
	var list := []
	var live := entities.entities
	var gen: Array = world.generated_entities
	var idx := PackedInt64Array()   # quick: where each compared one is in world.generated_entities
	var quick := a != null and not world.generated_cols.is_empty()
	if quick:
		idx = _indices_to_compare(world, entities, a)
		var sub: Array = []
		sub.resize(idx.size())
		for i in idx.size():
			sub[i] = gen[idx[i]]
		gen = sub
	for k in _differing(gen, live):
		var id := int(gen[k]["id"])
		var cur = live.get(id)
		if cur == null:
			# Not in yet (`join_some`) or let go far away (FarEntities): not removed.
			if not waiting.has(id) and not FarEntities.is_let_go(world, idx[k] if quick else k):
				removed.append(id)
		else:
			list.append(cur)
	var pend: Dictionary = world.get_meta(PENDING, {"removed": {}, "changed": {}})
	for id in pend["removed"]:
		removed.append(int(id))
	for id in pend["changed"]:
		list.append(pend["changed"][id])
	# Everything else, in id order (only these few are sorted: sorting every
	# id took a tenth of a second of each save on a walked-over map).
	var ids: Array = entities.all_made_ids()
	ids.sort()
	for id in ids:
		list.append(live[id])
	return {"removed": removed, "list": list, "next_id": entities.next_id}


## Ids of background regions' entities that haven't joined the manager yet.
static func _still_joining(world: VoxelWorld) -> Dictionary:
	var out := {}
	for job in world.get_meta(QUEUE, []):
		var list: Array = job["list"]
		for k in range(int(job["i"]), list.size()):
			out[int(list[k]["id"])] = true
	return out


## Indices into world.generated_entities, ascending, of the generated
## entities a quick save compares (see `to_save`).
static func _indices_to_compare(world: VoxelWorld, entities: EntityManager, a: GameAuthority) -> PackedInt64Array:
	var cols := entities.gen_touched.duplicate()
	var per := int(ActiveArea.CELL) >> 4   # chunk columns across a cell
	var cells: Array = a.cell_cured.keys()
	cells.append_array(ActiveArea.cells(a))   # near a player, before its first curing pass
	for cell in cells:
		var c: Vector2i = cell
		for dz in per:
			for dx in per:
				cols[column_key(Vector2i(c.x * per + dx, c.y * per + dz))] = true
	var out := PackedInt64Array()
	for c in cols:
		var r = world.generated_cols.get(c)
		if r == null:
			continue
		var from: int = (r as Vector2i).x
		for i in range(from, from + (r as Vector2i).y):
			out.append(i)
	out.sort()
	return out


## The columns of a save's changes to generated entities, so later quick
## saves keep comparing them (`to_save`).
static func _touch_saved(entities: EntityManager, data: Dictionary) -> void:
	for id in (data["removed"] as PackedInt64Array):
		entities.gen_touched[column_of(int(id))] = true
	for e in data["list"]:
		if is_generated_id(int(e["id"])):
			entities.gen_touched[column_of(int(e["id"]))] = true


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
	# Far regions stay let go (taking every one back held a long trip's whole
	# land in memory again after each load; question 91008): only those
	# holding a change the save makes come back, to be compared like the rest.
	var hit := {}
	for id in (data["removed"] as PackedInt64Array):
		if is_generated_id(int(id)):
			hit[FarEntities.region_of_id(int(id))] = true
	for e in data["list"]:
		if is_generated_id(int(e["id"])):
			hit[FarEntities.region_of_id(int(e["id"]))] = true
	FarEntities.take_back_regions(world, entities, hit.keys())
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
	var expect := gen.size() - FarEntities.let_go(world)   # the ones let go stay away, as the seed made them
	for k in _differing(gen, live, gone, changed):
		var pristine: Dictionary = gen[k]
		var id: int = pristine["id"]
		var cur = live.get(id)
		if cur == null and FarEntities.is_let_go(world, k):
			continue   # let go far away, and unchanged in the save (its region holds none of its changes)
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
	_touch_saved(entities, data)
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
		var pv = gen[k]
		if pv is int:
			continue   # let go and its seed copy stowed (FarLand): as the seed made it, and away
		var p: Dictionary = pv
		var cur = live.get(p["id"])
		if cur == null or cur != p or (not plain and (also_a.has(p["id"]) or also_b.has(p["id"]))):
			out.append(k)
	return out


## `from_save` from nothing: every entity made again, and `entities_reset`.
static func _rebuild(world: VoxelWorld, entities: EntityManager, data: Dictionary) -> bool:
	FarLand.take_all_back(world)   # every seed copy in place: the manager is filled from them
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
	FarEntities.clear(world)
	var ids := by_id.keys()
	ids.sort()
	var list := []
	for id in ids:
		list.append(by_id[id])
	entities.replace_all(list, int(data["next_id"]))
	_touch_saved(entities, data)
	return true


static func _copies(world: VoxelWorld) -> Array:
	FarLand.take_all_back(world)
	var out := []
	for e in world.generated_entities:
		out.append((e as Dictionary).duplicate(true))
	return out
