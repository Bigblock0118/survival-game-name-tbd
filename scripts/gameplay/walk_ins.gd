class_name WalkIns
extends RefCounted
## Walk-ins (animal AI pass F; Block chose D, F and G together, question 220).
## Traps and raiders already roll each game hour for animals nobody sees
## (Traps.step, Raiders.step); alongside that, a live animal near a player
## can now really walk in. When an idle animal picks where to go next, a set
## trap that would catch its kind may draw it in, and a raider species may
## head for placed storage holding food, or food left lying on the ground
## (which comes first, "raid_ground"; question 971), and a hive raider
## (HiveRaiders: the badger and the bear) for a beehive or wild nest, and a
## deer or boar at night for a crop (CropRaiders). Reaching
## it, it is caught (the trap holds it as its catch), takes a few portions and
## runs off, or raids the hive. The target is kept in the animal's "walk_in"
## ({"id", "kind": "trap"/"raid"/"raid_ground"/"hive"/"crop", "h"}).
## Numbers in data/animals.json "walk_ins".

const SALT := 7751


static func cfg() -> Dictionary:
	return GameData.animals_cfg("walk_ins")


static func _roll(a: GameAuthority, e: Dictionary, k: int) -> float:
	return WorldGenerator.hash3(int(e.get("id", 0)), int(a.clock.hours * 600.0), k, SALT)


## Called when an idle animal picks its next goal: a trap or a store to walk
## to, or null. Sets "walk_in" and returns the spot to head for.
static func pick(a: GameAuthority, e: Dictionary) -> Variant:
	if Husbandry.is_kept(e) or Husbandry.is_young(e):
		return null
	var c := cfg()
	var pos: Vector3 = e["pos"]
	var sp: String = e["species"]
	var hour := a.clock.hour_of_day()
	var look := float(c.get("look_m", 30.0))
	var k := 0
	for t in a.entities.near(pos, look, "trap"):
		k += 1
		var odds := trap_odds(a, t, sp, hour)
		if odds > 0.0 and _roll(a, e, k) < odds * float(c.get("trap_mult", 0.5)):
			return go(a, e, t, "trap")
	if HiveRaiders.is_raider(sp) and Animals.active(sp, hour):
		var hv := HiveRaiders.pick(a, e, look, func(n: int) -> float: return _roll(a, e, n))
		if not hv.is_empty():
			return go(a, e, hv, "hive")   # a badger or bear after honey (HiveRaiders)
	var weight := float((Raiders.cfg().get("species", {}) as Dictionary).get(sp, 0.0))
	if weight > 0.0 and Raiders._about(sp, hour) and not Husbandry.dog_near(a, pos):
		# Food left on the ground comes first (Block, question 971).
		for f in a.entities.near(pos, look, "item"):
			if not Raiders.ground_exposed(a, f):
				continue
			k += 1
			var gbase := Raiders.ground_chance(a, f) / maxf(0.0001, float(Raiders.cfg()["base_chance"]))
			if gbase > 0.0 and _roll(a, e, k) < float(c.get("raid_chance", 0.05)) * weight * gbase:
				return go(a, e, f, "raid_ground")
		for st in a.entities.near(pos, look, "storage"):
			k += 1
			var base := Raiders.hour_chance(a, st) / maxf(0.0001, float(Raiders.cfg()["base_chance"]))
			if base > 0.0 and _roll(a, e, k) < float(c.get("raid_chance", 0.05)) * weight * base:
				return go(a, e, st, "raid")
	var crop := CropRaiders.pick(a, e, _roll(a, e, k + 1))
	if not crop.is_empty():
		return go(a, e, crop, "crop")   # a deer or boar after the field (CropRaiders)
	return null


## The hourly catch chance this trap has for this species now (0 when it
## wouldn't catch it: full, wrong kind or place, or the animal's off hours).
static func trap_odds(a: GameAuthority, t: Dictionary, species: String, hour: float) -> float:
	if str(t.get("catch", "")) != "" or Traps.is_sprung(t):
		return 0.0
	if Traps.stranded(a, t):
		return 0.0
	var catch: Dictionary = Traps.kind_cfg(str(t.get("kind", ""))).get("catch", {})
	var odds := Traps.odds_now(t, catch)
	if not odds.has(species) or not Animals.active(species, hour) or not Traps.lives_here(a, species, t["pos"]):
		return 0.0
	return float(odds[species])


static func go(a: GameAuthority, e: Dictionary, target: Dictionary, kind: String) -> Vector3:
	e["walk_in"] = {"id": int(target["id"]), "kind": kind, "h": a.clock.hours}
	var tp: Vector3 = target["pos"]
	return Vector3(tp.x, (e["pos"] as Vector3).y, tp.z)


## Each step while walking in: arrived (caught, or the food taken), gave up,
## or still on its way. True when it moves no further now: caught in the trap,
## or standing with its head in a crop.
static func step(a: GameAuthority, e: Dictionary) -> bool:
	if not e.has("walk_in"):
		return false
	var w: Dictionary = e["walk_in"]
	var c := cfg()
	var t := a.entities.get_entity(int(w["id"]))
	if t.is_empty() or str(e.get("state", "")) != "walk" \
			or not w.has("eat_h") and a.clock.hours - float(w["h"]) > float(c.get("give_up_s", 40.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY:
		e.erase("walk_in")
		return false
	var tp: Vector3 = t["pos"]
	var pos: Vector3 = e["pos"]
	if w.has("eat_h"):
		return CropRaiders.eating(a, e, t)
	e["goal"] = Vector3(tp.x, pos.y, tp.z)
	var crop := str(w["kind"]) == "crop"
	if Vector2(tp.x - pos.x, tp.z - pos.z).length() > (CropRaiders.reach(e) if crop else float(c.get("reach_m", 0.8))):
		return false
	if crop:
		w["eat_h"] = a.clock.hours   # it lowers its head: time to scare it off
		a.entities.changed(int(e["id"]))
		return true
	e.erase("walk_in")
	if str(w["kind"]) == "trap":
		return caught(a, e, t)
	if str(w["kind"]) == "raid_ground":
		if Raiders.ground_exposed(a, t):
			Raiders.take_ground(a, t, str(e["species"]), int(floor(a.clock.hours)))
			Animals.scare(a, e, t["pos"], Animals.scare_hours(e))
		return false
	if str(w["kind"]) == "hive":
		HiveRaiders.reached(a, e, t)
		a.entities.changed(int(t["id"]))
		return false
	raid(a, e, t)
	return false


## The animal walks into the trap: the trap holds it as its catch.
static func caught(a: GameAuthority, e: Dictionary, t: Dictionary) -> bool:
	if str(t.get("catch", "")) != "" or Traps.is_sprung(t):
		return false
	Traps.caught(t, str(e["species"]), a.clock.hours)
	t["rolled_h"] = a.clock.hours
	t["walked_in"] = true
	a.entities.remove(int(e["id"]))
	a.entities.changed(int(t["id"]))
	return true


## The raider takes a few portions and runs off.
static func raid(a: GameAuthority, e: Dictionary, st: Dictionary) -> void:
	if Raiders.food_portions(st) == 0:
		return
	Raiders._take(st, str(e["species"]), int(floor(a.clock.hours)), int(st["id"]))
	a.entities.changed(int(st["id"]))
	Animals.scare(a, e, st["pos"], Animals.scare_hours(e))
