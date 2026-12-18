class_name Predators
extends RefCounted
## Predators hunting prey (animal AI pass D; Block chose D, F and G together,
## question 220). Wolves and foxes ("predators" in data/animals.json) look for
## prey near them, stalk it at a walk, then rush. The prey bolts, setting off
## its herd. Whether the rush ends in a kill is rolled once as it starts
## (from the ids and the hour, so co-op hosts agree), and the chase speed
## follows from it, so a hunt that fails is seen to fail: the prey outruns
## it. A kill leaves the prey's carcass, partly eaten, where the predator
## feeds for a while; a player can drive it off and scavenge the rest.
##
## States on the predator: "stalk" and "chase" (with "prey", the target's id,
## "chase_h" the rush's start and "will_catch"), "feed" (until "feed_until_h")
## and "hunt_rest_h" (no new hunt before it).

const SALT := 7741


static func cfg(species: String) -> Dictionary:
	return (GameData.animals_cfg("predators").get(species, {}) as Dictionary)


static func is_predator(species: String) -> bool:
	return not cfg(species).is_empty()


static func hunting(e: Dictionary) -> bool:
	return str(e.get("state", "")) in ["stalk", "chase", "feed"]


static func _h(seconds: float) -> float:
	return seconds * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## Step a predator that isn't busy with a player. True while it is hunting,
## feeding or picked prey this step; false leaves it to its normal step.
static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var c := cfg(e["species"])
	if c.is_empty() or Husbandry.is_kept(e) or Husbandry.is_young(e):
		return false
	match str(e.get("state", "")):
		"feed":
			if a.clock.hours < float(e.get("feed_until_h", 0.0)):
				return true
			_stop(a, e, float(c.get("rest_h", 6.0)))
			return false
		"stalk", "chase":
			return _pursue(a, e, c, dt)
	if a.clock.hours < float(e.get("hunt_rest_h", -1.0)) or a.clock.hours < float(e.get("prey_pick_h", -1.0)):
		return false
	e["prey_pick_h"] = a.clock.hours + _h(1.0)
	var prey := pick_prey(a, e, c)
	if prey.is_empty():
		return false
	e["prey"] = int(prey["id"])
	e["state"] = "stalk"
	return _pursue(a, e, c, dt)


## The prey it goes for: the nearest weighted by its prey list (a wounded one
## counts as nearer), within sense_m. Kept and young animals are left alone.
static func pick_prey(a: GameAuthority, e: Dictionary, c: Dictionary) -> Dictionary:
	var wants: Dictionary = c.get("prey", {})
	var pos: Vector3 = e["pos"]
	var best := {}
	var best_score := INF
	for o in a.entities.near(pos, float(c.get("sense_m", 25.0)), "animal"):
		if not wants.has(o["species"]) or Husbandry.is_kept(o) or Husbandry.is_young(o):
			continue
		var w := float(wants[o["species"]])
		if w <= 0.0:
			continue
		var d := (o["pos"] as Vector3).distance_to(pos) / w
		if Wounds.bleeding(o):
			d *= 0.5
		if d < best_score:
			best_score = d
			best = o
	return best


## Will this rush end in a kill? Rolled once from the two ids and the hour.
static func roll_catch(a: GameAuthority, e: Dictionary, prey: Dictionary, c: Dictionary) -> bool:
	var p := float((c.get("catch", {}) as Dictionary).get(prey["species"], 0.2))
	p += (1.0 - Wounds.speed_mult(prey)) * 0.8   # a wounded one is easier
	p += AnimalStamina.spent(prey) * float(AnimalStamina.cfg().get("tired_catch", 0.5))   # and a tired one
	return WorldGenerator.hash3(int(e.get("id", 0)), int(prey.get("id", 0)), int(a.clock.hours), SALT) < p


static func _pursue(a: GameAuthority, e: Dictionary, c: Dictionary, dt: float) -> bool:
	var prey := a.entities.get_entity(int(e.get("prey", -1)))
	if prey.is_empty() or prey.get("type", "") != "animal":
		_stop(a, e, 0.0)
		return false
	var s := Animals.spec(e["species"])
	var pos: Vector3 = e["pos"]
	var pp: Vector3 = prey["pos"]
	var d := Vector2(pp.x - pos.x, pp.z - pos.z).length()
	if str(e["state"]) == "stalk":
		if d > float(c.get("sense_m", 25.0)) * 1.3:
			_stop(a, e, 0.0)
			return false
		var noticed := d <= float(Animals.spec(prey["species"]).get("flee_m", 5.0)) * float(c.get("notice_mult", 0.35)) * AnimalBeds.lie_mult(prey)
		if d <= float(c.get("rush_m", 6.0)) or noticed or str(prey.get("state", "")) == "flee":
			_rush(a, e, prey, c)
		else:
			e["goal"] = pp
			if not Animals._move(a, e, float(s["walk"]), dt):
				_stop(a, e, float(c.get("rest_h", 6.0)) * 0.25)
				return false
			return true
	# Chasing.
	if bool(e.get("will_catch", false)) and d <= float(c.get("kill_m", 1.0)):
		kill(a, e, prey, c)
		return true
	if a.clock.hours - float(e.get("chase_h", 0.0)) > _h(float(c.get("chase_s", 6.0))):
		_stop(a, e, float(c.get("rest_h", 6.0)) * 0.25)   # outrun: a miss
		return false
	# The prey keeps running from it.
	prey["threat"] = pos
	prey["scared_h"] = maxf(float(prey.get("scared_h", 0.0)), a.clock.hours + _h(3.0))
	var prey_run := float(Animals.spec(prey["species"]).get("run", 5.0)) * Wounds.speed_mult(prey) * AnimalStamina.speed_mult(prey)
	var mult := float(c.get("catch_speed", 1.3)) if bool(e.get("will_catch", false)) else float(c.get("miss_speed", 0.85))
	e["goal"] = pp
	Animals._move(a, e, prey_run * mult, dt)
	return true


static func _rush(a: GameAuthority, e: Dictionary, prey: Dictionary, c: Dictionary) -> void:
	e["state"] = "chase"
	e["chase_h"] = a.clock.hours
	e["will_catch"] = roll_catch(a, e, prey, c)
	var hours := Animals.scare_hours(prey)
	var was: bool = prey["state"] == "flee"
	Animals.scare(a, prey, e["pos"], hours)
	if not was:
		AnimalGroups.alarm(a, prey, e["pos"], hours)


## The predator gives up (rest_h before it hunts again).
static func _stop(a: GameAuthority, e: Dictionary, rest_h: float) -> void:
	for k in ["prey", "chase_h", "will_catch", "feed_until_h"]:
		e.erase(k)
	e["state"] = "idle"
	e["until_h"] = a.clock.hours
	if rest_h > 0.0:
		e["hunt_rest_h"] = a.clock.hours + rest_h


## The kill: the prey becomes a partly eaten carcass, the predator feeds.
## Returns the carcass's id.
static func kill(a: GameAuthority, e: Dictionary, prey: Dictionary, c: Dictionary) -> int:
	var carc := Butchery.make(prey)
	var eats := clampf(float(c.get("eats", 0.5)), 0.0, 0.95)
	carc["yield"] = float(carc.get("yield", 1.0)) * (1.0 - eats)
	carc["killed_by"] = str(e["species"])
	a.entities.remove(int(prey["id"]))
	var cid := a.entities.add(carc)
	for k in ["prey", "chase_h", "will_catch"]:
		e.erase(k)
	e["state"] = "feed"
	e["feed_until_h"] = a.clock.hours + float(c.get("feed_h", 1.0))
	e["goal"] = e["pos"]
	return cid
