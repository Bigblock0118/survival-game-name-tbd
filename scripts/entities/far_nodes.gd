class_name FarNodes
extends RefCounted
## Single-node views far from the camera (question 1602, memory given back as
## players explore): `EntityViews` draws logs, stumps, fire pits and traps as
## a node each, and kept one for every one in the world, so walking 2 km held
## about 5,000 of them (~135 MB) for land long out of sight. While streaming,
## one further than the view distance is parked here by its drawing tile
## instead (nothing drawn), and made when its tile comes back into range,
## a few a frame; one that leaves range is freed and parked again. The
## entities themselves are untouched, so saves and the world don't change.

## Types parked while far. Others (animals, haulers, mills, machines,
## storage...) are few and some are moved or turned every frame.
const TYPES := {"log": true, "stump": true, "fire": true, "trap": true}
const SPAWN_BUDGET_US := 1500   # time a frame spends making the nodes of parked things come into range

var parked := {}      # drawing tile (Vector2i) -> {id: true}
var tile_of_id := {}  # parked id -> its tile
var queue := {}       # ids whose tile came into range, to make a few a frame (`spawn_some`)


static func streams(e: Dictionary) -> bool:
	return TYPES.has(e.get("type", ""))


func park(id: int, k: Vector2i) -> void:
	unpark(id)
	if not parked.has(k):
		parked[k] = {}
	(parked[k] as Dictionary)[id] = true
	tile_of_id[id] = k


## Forget a parked id (removed, or made after all). True if it was parked.
func unpark(id: int) -> bool:
	queue.erase(id)
	var k = tile_of_id.get(id)
	if k == null:
		return false
	tile_of_id.erase(id)
	var d: Dictionary = parked[k]
	d.erase(id)
	if d.is_empty():
		parked.erase(k)
	return true


func is_parked(id: int) -> bool:
	return tile_of_id.has(id)


## Queue the parked things of tile k to be made.
func wake_tile(k: Vector2i) -> void:
	for id in parked.get(k, {}):
		queue[id] = true


func clear() -> void:
	parked.clear()
	tile_of_id.clear()
	queue.clear()


## Make the queued nodes for about `budget_us` (all of them when < 0),
## always at least one. `spawn` is called with each entity still parked.
func spawn_some(entities: EntityManager, budget_us: int, spawn: Callable) -> void:
	if queue.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for id in queue.keys():
		queue.erase(id)
		if not unpark(id):
			continue
		var e := entities.get_entity(id)
		if not e.is_empty():
			spawn.call(e)
		if budget_us < 0:
			LoadProgress.at(1.0)
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
