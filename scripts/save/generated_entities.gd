class_name GeneratedEntities
extends RefCounted
## World generation phase 1: the bigger map has thousands of generated trees,
## plants, sticks and stones. They are rebuilt from the seed like untouched
## chunks, so a save keeps only the generated ones the player changed or
## removed, plus everything else (felled logs, fires, dropped items...).
##
## The generator gives its entities ids 1..N in order and keeps a pristine
## copy in `world.generated_entities`; the manager gets deep copies.


## Fill a fresh manager with copies of the generated entities (same ids).
static func spawn_all(world: VoxelWorld, entities: EntityManager) -> void:
	entities.replace_all(_copies(world), world.generated_entities.size() + 1)


## Save data: generated entities only where they differ from the pristine copy.
static func to_save(world: VoxelWorld, entities: EntityManager) -> Dictionary:
	var n := world.generated_entities.size()
	var removed := PackedInt32Array()
	var list := []
	for k in n:
		var pristine: Dictionary = world.generated_entities[k]
		var id := k + 1
		if not entities.entities.has(id):
			removed.append(id)
		elif entities.entities[id] != pristine:
			list.append(entities.entities[id])
	var ids := entities.entities.keys()
	ids.sort()
	for id in ids:
		if int(id) > n:
			list.append(entities.entities[id])
	return {"generated": n, "removed": removed, "list": list, "next_id": entities.next_id}


## Rebuild the manager from the seed's entities plus the saved changes.
## Returns false if the save was made from a different generator output.
static func from_save(world: VoxelWorld, entities: EntityManager, data: Dictionary) -> bool:
	if int(data.get("generated", -1)) != world.generated_entities.size():
		return false
	var by_id := {}
	for e in _copies(world):
		by_id[int(e["id"])] = e
	for id in (data["removed"] as PackedInt32Array):
		by_id.erase(id)
	for e in data["list"]:
		by_id[int(e["id"])] = e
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
