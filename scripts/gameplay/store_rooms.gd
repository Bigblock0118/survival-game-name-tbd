class_name StoreRooms
extends RefCounted
## Store rooms (asked for by Kyle, 2026-12-24: "add store rooms and stuff to
## keep food longer"; first draft). There is no store-room block, as with
## cellars: a store room is a closed room (Shelters.room_at) with no open gaps
## and no fire burning in it. Food in placed storage inside keeps better in
## three ways, the way an unheated store hut, a sunken store or a dug-in
## hillside store did:
## - the room evens out the day: its air is pulled from the hour's toward the
##   day's mean by even_share times its insulation, so a store keeps the
##   night's cool through a warm afternoon (thick earth and sod walls most);
## - a floor sunk below the ground around pulls it toward the deep ground's
##   temperature by sunk_share of a cellar's share, growing with the depth up
##   to the cellar's depth_m (a full cellar is still better, Cellars);
## - foxes and wolves can't get in through shut walls and doors: raiders get
##   in raid_mult as often (cellars too, being sealed the same way).
## A fire in the room makes it a heated room, not a store room.
## Numbers in data/survival.json "shelter" "store_room".

const CACHE_META := "survival_store_room_cache"


static func cfg() -> Dictionary:
	return Shelters.cfg()["store_room"]


## What the room around block b does for stored food, before fires:
## {"kind": "cellar", "store" or "", "earth": share toward the deep ground,
##  "even": share toward the day's mean, "raid": raiders' chance mult,
##  "depth": m below the ground around, "interior", "why": [String]}.
## Cached for every block of the room until a block changes.
static func room_info(world: VoxelWorld, b: Vector3i) -> Dictionary:
	var none := {"kind": "", "earth": 0.0, "even": 0.0, "raid": 1.0, "depth": 0.0, "interior": {}, "why": [], "closed": false}
	if world == null:
		return none
	var key := [world.get_instance_id(), world.edit_count]
	var cache: Dictionary = Engine.get_meta(CACHE_META, {})
	if cache.get("key", []) != key:
		cache = {"key": key, "at": {}}
		Engine.set_meta(CACHE_META, cache)
	var at: Dictionary = cache["at"]
	if at.has(b):
		return at[b]
	var room := Shelters.room_at(world, b)
	var info := judge(world, room)
	var interior: Dictionary = room.get("interior", {})
	info["interior"] = interior
	for p in interior:   # one flood answers for every block of the room
		at[p] = info
	at[b] = info
	return info


## Judge a room from Shelters.room_at (the cellar first).
static func judge(world: VoxelWorld, room: Dictionary) -> Dictionary:
	var c := cfg()
	var out := {"kind": "", "earth": 0.0, "even": 0.0, "raid": 1.0, "depth": 0.0, "why": [], "closed": bool(room.get("closed", false))}
	if not bool(room.get("closed", false)):
		out["why"] = ["a closed room"]
		return out
	var cel := Cellars.check(world, room)
	out["depth"] = float(cel["depth"])
	var ins := clampf(float(room.get("insulation", 0.0)), 0.0, 1.0)
	out["insulation"] = ins
	out["area"] = int(room.get("area", 1))
	if bool(cel["ok"]):
		out["kind"] = "cellar"
		out["earth"] = float(cel["share"])
		out["raid"] = float(c["raid_mult"])
		return out
	var why: Array[String] = []
	if int(room.get("openings", 0)) > 0:
		why.append("no open gaps (%d now)" % int(room["openings"]))
	if not why.is_empty():
		out["why"] = why
		return out
	var cc := Cellars.cfg()
	var cellar_share := lerpf(float(cc["share_min"]), float(cc["share_max"]), ins)
	var sunk := clampf(float(cel["depth"]) / maxf(0.01, float(cc["depth_m"])), 0.0, 1.0)
	out["kind"] = "store"
	out["earth"] = cellar_share * sunk * float(c["sunk_share"])
	out["even"] = clampf(float(c["even_share"]) * ins, 0.0, 1.0)
	out["raid"] = float(c["raid_mult"])
	return out


## Is the spot `p` inside a closed room (a store room, a cellar or a shut
## hut)? Wild animals never spawn, gather or bed down there (Kyle,
## 2026-12-24: "make sure the animals dont just spawn in the store room").
## Open ground answers at once; under a roof the room is flooded (cached).
static func indoors(world: VoxelWorld, p: Vector3) -> bool:
	if world == null:
		return false
	var b := Cellars.block_of(p)
	if not _built_near(world, b):
		return false   # nobody has built here: no room to be inside (cheap, no flood)
	if not Shelters.roofed(world, b, int(Shelters.cfg()["ceiling_max_m"])):
		return false
	return bool(room_info(world, b).get("closed", false))


## Has a player changed any chunk a room round block b could reach (room_max_m
## across, ceiling_max_m up)? Rooms are built, so in land as the generator left
## it a spot under a thick canopy never floods a room. Reads the chunk
## dictionary only (no chunk is made or filled).
static func _built_near(world: VoxelWorld, b: Vector3i) -> bool:
	var sc := Shelters.cfg()
	var n := VoxelDefs.CHUNK
	var rx := ceili(float(sc["room_max_m"]) / float(n))
	var ry := ceili(float(sc["ceiling_max_m"]) / float(n))
	var c := Vector3i(floori(float(b.x) / n), floori(float(b.y) / n), floori(float(b.z) / n))
	for dx in range(-rx, rx + 1):
		for dz in range(-rx, rx + 1):
			for dy in range(-ry, ry + 1):
				var ch = world.chunks.get(c + Vector3i(dx, dy, dz))
				if ch != null and (ch as ChunkData).modified:
					return true
	return false


## Is a fire lit (or glowing) inside this room? A heated room isn't a store.
static func heated(a: GameAuthority, info: Dictionary, pos: Vector3) -> bool:
	if a == null or a.entities == null:
		return false
	var interior: Dictionary = info.get("interior", {})
	if interior.is_empty():
		return false
	for f in Fires.fires_near(a.entities, pos, float(Shelters.cfg()["room_max_m"]), Fires.LIT):
		if interior.has(Cellars.block_of(f["pos"])):
			return true
	return false


## What the room does for food stored at `pos`, fires counted: as room_info,
## a store room with a fire in it counting for nothing ("heated": true), and
## a fire in any closed room warming the food stored in it by the degrees it
## adds to the room ("heat_c", Shelters.fire_c; Kyle, question 4300 (a)).
static func at(a: GameAuthority, pos: Vector3) -> Dictionary:
	if a == null or a.world == null:
		return {"kind": "", "earth": 0.0, "even": 0.0, "raid": 1.0, "depth": 0.0, "why": [], "heat_c": 0.0}
	var info := room_info(a.world, Cellars.block_of(pos))
	if not bool(info.get("closed", false)) or not heated(a, info, pos):
		return info
	var heat := fire_heat_c(a, info)
	if str(info["kind"]) == "store":
		return {"kind": "", "earth": 0.0, "even": 0.0, "raid": 1.0, "depth": info["depth"], "why": ["no fire burning inside"], "heated": true,
			"heat_c": heat, "closed": true, "interior": info["interior"]}
	var out := info.duplicate()
	out["heated"] = true
	out["heat_c"] = heat
	return out


## Degrees the fires in a closed room add to the food stored in it: what
## they add to the room's air for a player (Shelters.fire_c), times heat_share.
static func fire_heat_c(a: GameAuthority, info: Dictionary) -> float:
	var st := {"interior": info.get("interior", {}), "room": {"area": int(info.get("area", 1))}}
	return Shelters.fire_c(a, st, float(info.get("insulation", 0.0))) * float(cfg()["heat_share"])


## How often raiders get at food stored at `pos` (1 outside a store room or cellar).
static func raid_mult(a: GameAuthority, pos: Vector3) -> float:
	return float(at(a, pos)["raid"])


## The temperature stored food keeps in a room with these shares, from the
## air's at game hour `t`. Nothing evens out in a fixed climate (tests),
## like the shelters' evening (Shelters.even_c).
static func keep_c(air_c: float, t: float, earth: float, even: float, lat := 0.0, cool := 0.0) -> float:
	var v := air_c
	if even > 0.0 and not Climate.is_fixed():
		v = lerpf(v, Climate.day_mean_c(t, lat, cool), even)
	if earth > 0.0:
		v = lerpf(v, Cellars.earth_c(t, lat, cool), earth)
	return v


## One line for the target box of placed storage in a store room, or "".
static func storage_line(a: GameAuthority, e: Dictionary) -> String:
	if a == null or a.clock == null:
		return ""
	var r := at(a, e["pos"])
	if str(r["kind"]) != "store":
		if bool(r.get("heated", false)):
			return "A fire burns in this room: food stored here keeps %s warmer and spoils sooner." % Units.temp_diff(float(r.get("heat_c", 0.0)), 0)
		return ""
	var lat := Climate.latitude_at(a.world, e["pos"])
	var cool := Climate.cool_at(a.world, e["pos"])
	var t := a.clock.hours
	var air := Survival.air_c(t, lat, cool)
	var keep := keep_c(air, t, float(r["earth"]), float(r["even"]), lat, cool)
	return "In a store room: food keeps at about %s now (outside %s), and foxes and wolves can't get in." % [Units.temp(keep, 0), Units.temp(air, 0)]


## One line for the Surroundings panel about a closed room, or "" in a cellar
## (the cellar line covers it).
static func status_text(a: GameAuthority, room: Dictionary, interior: Dictionary, air_c: float, hours: float, lat := 0.0, cool := 0.0) -> String:
	var r := judge(a.world, room)
	if str(r["kind"]) == "cellar":
		return ""
	var why: Array = (r["why"] as Array).duplicate()
	var fire := false
	if str(r["kind"]) == "store":
		var pos := Vector3.ZERO
		for p in interior:
			pos = Vector3(p) + Vector3(0.5, 0.0, 0.5)
			break
		fire = heated(a, {"interior": interior}, pos)
		if fire:
			why.append("no fire burning inside")
	if why.is_empty():
		var keep := keep_c(air_c, hours, float(r["earth"]), float(r["even"]), lat, cool)
		var sunk := " (sunk %s into the ground)" % Units.length(float(r["depth"])) if float(r["depth"]) >= 0.5 else ""
		return "Store room: yes%s; food stored here keeps at about %s now (outside %s), safe from foxes and wolves" % [sunk, Units.temp(keep, 0), Units.temp(air_c, 0)]
	return "Store room: needs " + ", ".join(why)
