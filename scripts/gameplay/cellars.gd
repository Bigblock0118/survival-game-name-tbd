class_name Cellars
extends RefCounted
## Cellars (M5 PR 5; Block's criteria from question 51). There is no cellar
## block: a cellar is a closed room (Shelters.room_at) that meets the
## criteria:
## - its floor is at least depth_m below the average ground level within
##   radius_m;
## - it is fully sealed: no open gaps, no windows (shutters), at most
##   doors_max doors (shut).
## Food in storage inside keeps cooler (Storage.step): its temperature moves
## from the air's toward the deep ground's temperature (earth_c(hours), which
## follows the seasons),
## by a share that grows with how well the cellar keeps heat out (the room's
## insulation, so quality, condition and thick walls all count).
## Numbers in data/survival.json "shelter" "cellar".

const CACHE_META := "survival_cellar_cache"


static func cfg() -> Dictionary:
	return Shelters.cfg()["cellar"]


## Does the room (from Shelters.room_at, with its interior) meet the cellar
## criteria? {"ok", "depth" (m below the ground around), "share", "why": [String]}
static func check(world: VoxelWorld, room: Dictionary) -> Dictionary:
	var c := cfg()
	var why: Array[String] = []
	var lo: Vector3i = room.get("lo", Vector3i.ZERO)
	var hi: Vector3i = room.get("hi", Vector3i.ZERO)
	var depth := Shelters.ground_avg(world, (lo.x + hi.x) >> 1, (lo.z + hi.z) >> 1) - float(room.get("floor_y", 0))
	if not bool(room.get("closed", false)):
		why.append("a closed room")
	if int(room.get("openings", 0)) > 0:
		why.append("no open gaps (%d now)" % int(room["openings"]))
	if int(room.get("shutters", 0)) > 0:
		why.append("no windows (%d now)" % int(room["shutters"]))
	if int(room.get("doors", 0)) > int(c["doors_max"]):
		why.append("at most %d doors (%d now)" % [int(c["doors_max"]), int(room["doors"])])
	if depth < float(c["depth_m"]):
		why.append("its floor %s below the ground around (now %s)" % [Units.length(float(c["depth_m"]), 0), Units.length(maxf(depth, 0.0))])
	var share := lerpf(float(c["share_min"]), float(c["share_max"]), clampf(float(room.get("insulation", 0.0)), 0.0, 1.0))
	return {"ok": why.is_empty(), "depth": depth, "share": share if why.is_empty() else 0.0, "why": why}


## How far food at block b is pulled from the air temperature toward the
## ground's (0 outside a cellar). Cached per block until a block changes.
static func share_at(world: VoxelWorld, b: Vector3i) -> float:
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
	var share := 0.0
	var room := Shelters.room_at(world, b)
	if bool(room["closed"]):
		share = float(check(world, room)["share"])
	at[b] = share
	return share


## The deep ground's temperature at a game time: it follows the seasons,
## lagging behind the air (Climate.ground_c); a fixed climate (tests) keeps
## earth_c, the early-spring value from before seasons. hours < 0: the start.
## `lat`: degrees north of the start band (Climate.latitude_at), colder north;
## `cool`: degrees colder for the height (Climate.cool_at).
static func earth_c(hours := -1.0, lat := 0.0, cool := 0.0) -> float:
	if hours < 0.0 or Climate.is_fixed():
		return float(cfg()["earth_c"])
	return Climate.ground_c(hours, lat, cool)


## The temperature food at block b keeps, given the air's (at game time
## `hours`, for the ground's season).
static func temp_c(world: VoxelWorld, b: Vector3i, air_c: float, hours := -1.0, lat := 0.0, cool := 0.0) -> float:
	var share := share_at(world, b)
	return air_c if share <= 0.0 else lerpf(air_c, earth_c(hours, lat, cool), share)


## Block of an entity's feet (things set down on a floor).
static func block_of(pos: Vector3) -> Vector3i:
	return Vector3i(floori(pos.x), floori(pos.y + 0.05), floori(pos.z))


## One line for the Surroundings panel: the cellar status of a closed room,
## or what a cellar still needs.
static func status_text(world: VoxelWorld, room: Dictionary, air_c: float, hours := -1.0, lat := 0.0, cool := 0.0) -> String:
	var r := check(world, room)
	if bool(r["ok"]):
		return "Cellar: yes; food stored here keeps at about %s (outside %s)" % [
			Units.temp(lerpf(air_c, earth_c(hours, lat, cool), float(r["share"])), 0), Units.temp(air_c, 0)]
	return "Cellar: needs " + ", ".join(r["why"])
