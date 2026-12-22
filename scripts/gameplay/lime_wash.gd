class_name LimeWash
extends RefCounted
## Limewashed rooms (Block, 2026-12-22; question 2032): limewash brushed onto
## plastered walls (WallFinishes: plastered_wall -> limewashed_wall,
## plastered_log_wall -> limewashed_log_wall) dries white, and a closed room
## walled and roofed mostly in it is clean: food stored there spoils a little
## slower and raiders seldom get in, as in old dairies and cellars.
## Shelters.room_at counts the limewashed share of a room's walls ("washed");
## `clean_at` reads it for a block, cached until a block changes (like
## Cellars.share_at). Numbers in data/survival.json "shelter" "limewash".

const CACHE_META := "survival_limewash_cache"
const PREFIX := "limewashed_"


static func cfg() -> Dictionary:
	return Shelters.cfg()["limewash"]


static func is_washed(s: int) -> bool:
	return s > 0 and BlockRegistry.type_name(s).begins_with(PREFIX)


## 0 to 1: how clean a closed room is, from the share of its walls limewashed.
static func clean_of(room: Dictionary) -> float:
	if not bool(room.get("closed", false)):
		return 0.0
	var c := cfg()
	var lo := float(c["min_share"])
	var hi := float(c["full_share"])
	return clampf((float(room.get("washed", 0.0)) - lo) / maxf(0.01, hi - lo), 0.0, 1.0)


## How clean the room round block b is (0 outside a closed room). Cached per
## block until a block changes.
static func clean_at(world: VoxelWorld, b: Vector3i) -> float:
	if world == null:
		return 0.0
	var key := [world.get_instance_id(), world.edit_count]
	var cache: Dictionary = Engine.get_meta(CACHE_META, {})
	if cache.get("key", []) != key:
		cache = {"key": key, "at": {}}
		Engine.set_meta(CACHE_META, cache)
	var at: Dictionary = cache["at"]
	if at.has(b):
		return float(at[b])
	var v := clean_of(Shelters.room_at(world, b))
	at[b] = v
	return v


## Food spoil multiplier for storage at pos (1 outside a clean room).
static func spoil_mult(world: VoxelWorld, pos: Vector3) -> float:
	var cl := clean_at(world, Cellars.block_of(pos))
	return 1.0 - float(cfg()["spoil_cut"]) * cl


## Raider chance multiplier for storage at pos (1 outside a clean room).
static func raid_mult(world: VoxelWorld, pos: Vector3) -> float:
	var cl := clean_at(world, Cellars.block_of(pos))
	return lerpf(1.0, float(cfg()["raid_mult"]), cl)


## One line for the Surroundings panel ("" when no wall is limewashed).
static func status_text(room: Dictionary) -> String:
	var w := float(room.get("washed", 0.0))
	if w <= 0.0:
		return ""
	var cl := clean_of(room)
	if cl >= 0.999:
		return "Limewashed: clean, food keeps better and pests stay out."
	if cl > 0.0:
		return "Partly limewashed (%d%% of the walls): limewash more for a clean room." % roundi(w * 100.0)
	return "A little limewash (%d%% of the walls): a clean room needs more." % roundi(w * 100.0)
