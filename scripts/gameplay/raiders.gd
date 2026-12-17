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
	for f in a.entities.near(pos, float(c["fire_m"]), "fire"):
		if Fires.light_m(f) > 0.0:
			p *= float(c["fire_mult"])
			break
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
			if (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) < float(c["player_m"]):
				near_player = true
		if near_player:
			continue
		if Husbandry.dog_near(a, e["pos"]):
			continue   # a dog keeps raiders off (Husbandry)
		var base := hour_chance(a, e)
		if base <= 0.0:
			continue
		var k := 0
		var sp_cfg: Dictionary = c["species"]
		for sp in sp_cfg:
			k += 1
			if not _about(sp, fmod(float(hour), 24.0)):
				continue
			if WorldGenerator.hash3(id, hour, k, SALT) < base * float(sp_cfg[sp]):
				_take(e, sp, hour, id)
				raided = true
				break
	return raided


## Is this species out and about at hour-of-day h? Night animals (the wolf)
## only in their night hours. A species not built yet never raids.
static func _about(sp: String, h: float) -> bool:
	var s := Animals.spec(sp)
	if s.is_empty() or not Animals.active(sp, h):
		return false
	if bool(s.get("night", false)):
		return Animals.in_hours(h, float(s["night_from"]), float(s["night_to"]))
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
