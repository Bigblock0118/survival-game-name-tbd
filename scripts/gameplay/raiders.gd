class_name Raiders
extends RefCounted
## Raiders of stored food (M4.1 batch 5, first draft; decided by Block:
## "once wildlife arrives, animals raid stored food. Raised caches out of
## reach and sealed or covered pits protect it; open storage near camp draws
## animals"). Each whole game hour, placed storage that holds food may be
## raided by a raider species that is active then: it takes a few portions.
## The container's raid_mult (sealed_raid_mult once sealed; a pit's lining)
## scales the chance; a hung cache is out of reach (0). A burning fire close
## by keeps most animals off, and nothing raids with a player standing near.
## Rolls are seeded by the storage id and the hour, so co-op hosts agree.
## Numbers in data/animals.json "raiders".
##
## Food left lying on the ground (Block, 2026-12-21, question 971) is the
## first thing raiders and scavengers take: it is as open as an unsealed
## basket (an item entity rolls each game hour like a store, `step_ground`),
## and when a raid would hit a store while unguarded food lies on the ground
## within `ground_first_m` of it, the raider takes that instead and the store
## is spared (`ground_food_near`). Runs on the host only, like every step.

const SALT := 6113


static func cfg() -> Dictionary:
	return GameData.animals_cfg("raiders")


## How exposed this storage is (1 = an open basket; 0 = out of reach).
static func raid_mult(e: Dictionary) -> float:
	if Storage.is_pit(e):
		return float(GameData.item(e["pit"])["pit_lining"].get("raid_mult", 1.0))
	var st: Dictionary = e["item"]
	var c := Storage.cdef(st["item"])
	if bool(st.get("sealed", false)) and c.has("sealed_raid_mult"):
		return float(c["sealed_raid_mult"])
	return float(c.get("raid_mult", 1.0))


static func food_portions(e: Dictionary) -> int:
	var n := 0
	for c in Storage.contents(e):
		if c != null and Survival.is_food(c["item"]):
			n += int(c["count"])
	return n


## Chance per game hour that a raider gets in, before which species.
static func hour_chance(a: GameAuthority, e: Dictionary) -> float:
	var c := cfg()
	var p := float(c["base_chance"]) * raid_mult(e)
	if p <= 0.0 or food_portions(e) == 0:
		return 0.0
	var pos: Vector3 = e["pos"]
	if Fires.light_within(a.entities, pos, float(c["fire_m"])):
		p *= float(c["fire_mult"])
	if a.world != null:
		p *= LimeWash.raid_mult(a.world, pos)   # pests keep out of a limewashed room
	p *= StoreRooms.raid_mult(a, pos)   # shut walls and doors keep foxes and wolves out (Kyle, 2026-12-24)
	return p


## Roll each whole game hour since the last roll. True if something was taken.
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if not e.has("raid_h"):
		e["raid_h"] = a.clock.hours
		return false
	var c := cfg()
	var raided := false
	var guard := 0
	while a.clock.hours - float(e["raid_h"]) >= 1.0 and guard < 24 * 30:
		guard += 1
		e["raid_h"] = float(e["raid_h"]) + 1.0
		var hour := int(floor(float(e["raid_h"])))
		var near_player := false
		for pid in a.players:
			if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) < float(c["player_m"]):
				near_player = true
		if near_player:
			continue
		if Husbandry.dog_near(a, e["pos"]):
			continue   # a dog keeps raiders off (Husbandry)
		var base := hour_chance(a, e)
		if base <= 0.0:
			continue
		var sp := raider_for(id, hour, base, a, e["pos"])
		if sp == "":
			continue
		var ground := ground_food_near(a, e["pos"])
		if not ground.is_empty():
			take_ground(a, ground, sp, hour)   # the food on the ground goes first (question 971)
			continue
		_take(e, sp, hour, id)
		raided = true
	return raided


## The raider species (first active one that rolls) for the thing `id` at
## this game hour with this chance, or "". With `a` given, a species kept to
## some biomes (the wolverine in the north) raids only there.
static func raider_for(id: int, hour: int, base: float, a: GameAuthority = null, pos := Vector3.ZERO) -> String:
	var k := 0
	var sp_cfg: Dictionary = cfg()["species"]
	for sp in sp_cfg:
		k += 1
		if not _about(sp, float(hour)):
			continue
		if WorldGenerator.hash3(id, hour, k, SALT) < base * float(sp_cfg[sp]) * hungry_mult(sp, float(hour)) and (a == null or _lives_at(a, sp, pos)):
			return sp
	return ""


static func _lives_at(a: GameAuthority, sp: String, pos: Vector3) -> bool:
	var s := Animals.spec(sp)
	return not s.has("biome") or a.world == null or Animals.in_biome(s["biome"], Wind.biome_at(a.world, pos.x, pos.z))


# --- the trap thief (the wolverine, picked by Kyle, 2026-12-28) ---------------------

## Roll each whole game hour a dead catch has lain in a land trap: a wolverine
## in its country may have it out and carry it off. A player or a dog near, a
## fire burning close by most of the time, and emptying the trap soon all keep
## it. True when the catch is gone (and with it one from the wild stock, as if
## it had been taken out).
static func rob_trap(a: GameAuthority, id: int, e: Dictionary) -> bool:
	var tc: Dictionary = cfg().get("trap_thief", {})
	var kind := str(e["kind"])
	var kc := Traps.kind_cfg(kind)
	if tc.is_empty() or str(e["catch"]) == "" or Traps.in_water(kind) or bool(kc.get("live", false)) or Herding.pit_live(str(e["catch"])):
		return false
	if not e.has("thief_h"):
		e["thief_h"] = float(e.get("caught_h", a.clock.hours))
	var sp := str(tc["species"])
	var pos: Vector3 = e["pos"]
	if a.clock.hours - float(e["thief_h"]) < 1.0:
		return false
	var here := _lives_at(a, sp, pos) and not Husbandry.dog_near(a, pos)
	for pid in a.players:
		if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(pos) < float(cfg()["player_m"]):
			here = false
	var p := float(tc.get("per_h", 0.0))
	if here and Fires.light_within(a.entities, pos, float(cfg()["fire_m"])):
		p *= float(cfg()["fire_mult"])
	while a.clock.hours - float(e["thief_h"]) >= 1.0:
		e["thief_h"] = float(e["thief_h"]) + 1.0
		var hour := int(floor(float(e["thief_h"])))
		if not here or not _about(sp, fmod(float(hour), 24.0)) or WorldGenerator.hash3(id, hour, 103, SALT) >= p:
			continue
		WildStocks.take(a, str(e["catch"]), pos, Traps.catch_count(id, e))
		e["stolen"] = {"by": sp, "h": float(hour), "what": str(e["catch"])}
		e["catch"] = ""
		e.erase("thief_h")
		e["rolled_h"] = a.clock.hours
		return true
	return false


## What a robbed trap's line adds, or "".
static func robbed(e: Dictionary) -> String:
	var r: Dictionary = e.get("stolen", {})
	if r.is_empty():
		return ""
	return ": a %s was here first and took the %s" % [Animals.name_of({"species": r["by"]}).to_lower(), Animals.name_of({"species": r["what"]}).to_lower()]


# --- food on the ground (question 971) -------------------------------------------

## Whether `e` is food lying on the ground that a raider would go for: no
## player within player_m and no dog guarding it.
static func ground_exposed(a: GameAuthority, e: Dictionary) -> bool:
	if str(e.get("type", "")) != "item" or int(e.get("count", 0)) <= 0 or not Survival.is_food(str(e.get("item", ""))):
		return false
	var pos: Vector3 = e["pos"]
	var pm := float(cfg()["player_m"])
	for pid in a.players:
		if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(pos) < pm:
			return false
	return not Husbandry.dog_near(a, pos)


## Chance per game hour that a raider gets at this food on the ground: as
## open as an unsealed basket (base_chance), less by a lit fire close by.
static func ground_chance(a: GameAuthority, e: Dictionary) -> float:
	var c := cfg()
	var p := float(c["base_chance"]) * float(c.get("ground_mult", 1.0))
	if Fires.light_within(a.entities, e["pos"], float(c["fire_m"])):
		p *= float(c["fire_mult"])
	return p


## The nearest unguarded food lying within ground_first_m of `pos`, or {}.
static func ground_food_near(a: GameAuthority, pos: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for f in a.entities.near(pos, float(cfg().get("ground_first_m", 12.0)), "item"):
		var d := (f["pos"] as Vector3).distance_to(pos)
		if d < best_d and ground_exposed(a, f):
			best_d = d
			best = f
	return best


## Roll each whole game hour of the `hours` just passed for food lying on the
## ground (called for every item entity as it advances; keeps no state on
## the item, the hour and its id seed the roll). True if something was taken
## (the item may be gone: check the entity).
static func step_ground(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	if hours <= 0.0 or not Survival.is_food(str(e.get("item", ""))) or not ground_exposed(a, e):
		return false
	var base := ground_chance(a, e)
	if base <= 0.0:
		return false
	var end := a.clock.hours
	var h := int(floor(end - hours)) + 1
	var last := int(floor(end))
	var taken := false
	var guard := 0
	while h <= last and guard < 24 * 30 and not a.entities.get_entity(id).is_empty():
		guard += 1
		var sp := raider_for(id, h, base, a, e["pos"])
		if sp != "":
			take_ground(a, e, sp, h)
			taken = true
		h += 1
	return taken


## The raider takes a few portions from the food on the ground; none left,
## it is gone.
static func take_ground(a: GameAuthority, f: Dictionary, sp: String, hour: int) -> int:
	var tr: Array = cfg()["take"]
	var id := int(f["id"])
	var want := mini(int(tr[0]) + int(WorldGenerator.hash3(id, hour, 98, SALT) * float(int(tr[1]) - int(tr[0]) + 1)), int(tr[1]))
	var n := mini(want, int(f["count"]))
	f["count"] = int(f["count"]) - n
	if int(f["count"]) <= 0:
		a.entities.remove(id)
	else:
		a.entities.changed(id)
	return n


## How much likelier a species raids at this game hour: wolves in winter.
static func hungry_mult(sp: String, hours: float) -> float:
	var m: Variant = Animals.at_season(sp, "raid_mult", hours)
	return 1.0 if m == null else float(m)


## Is this species out and about at game hour h? Night animals (the wolf)
## only in their night hours. A species not built yet never raids.
static func _about(sp: String, h: float) -> bool:
	var s := Animals.spec(sp)
	if s.is_empty() or not Animals.active(sp, fposmod(h, 24.0)):
		return false
	if bool(s.get("night", false)):
		return Animals.out_at(sp, h)
	return true


## The raider takes a few portions of food, the first food stacks first.
static func _take(e: Dictionary, sp: String, hour: int, id: int) -> void:
	var tr: Array = cfg()["take"]
	var want := int(tr[0]) + int(WorldGenerator.hash3(id, hour, 99, SALT) * float(int(tr[1]) - int(tr[0]) + 1))
	want = mini(want, int(tr[1]))
	var taken := 0
	var cs: Array = Storage.contents(e)
	for i in cs.size():
		var st = cs[i]
		if taken >= want or st == null or not Survival.is_food(st["item"]):
			continue
		var n := mini(want - taken, int(st["count"]))
		st["count"] = int(st["count"]) - n
		taken += n
		if int(st["count"]) <= 0:
			cs[i] = null
	e["raided"] = {"by": sp, "h": float(hour), "n": taken}


## A line for the HUD when food was taken.
static func describe(e: Dictionary) -> String:
	var r: Dictionary = e.get("raided", {})
	if r.is_empty():
		return ""
	return "Raided: a %s got in and took %d portion%s of food." % [Animals.name_of({"species": r["by"]}).to_lower(), int(r["n"]), "" if int(r["n"]) == 1 else "s"]
