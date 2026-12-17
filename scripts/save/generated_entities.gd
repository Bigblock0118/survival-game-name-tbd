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


## Fill a fresh manager with copies of the generated entities (same ids).
static func spawn_all(world: VoxelWorld, entities: EntityManager) -> void:
	entities.replace_all(_copies(world), 1)


## Save data: generated entities only where they differ from the pristine copy.
static func to_save(world: VoxelWorld, entities: EntityManager) -> Dictionary:
	var n := world.generated_entities.size()
	var removed := PackedInt64Array()
	var list := []
	for pristine in world.generated_entities:
		var id := int(pristine["id"])
		if not entities.entities.has(id):
			removed.append(id)
		elif entities.entities[id] != pristine:
			list.append(entities.entities[id])
	var ids := entities.entities.keys()
	ids.sort()
	for id in ids:
		if not is_generated_id(int(id)):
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
	for id in (data["removed"] as PackedInt64Array):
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
