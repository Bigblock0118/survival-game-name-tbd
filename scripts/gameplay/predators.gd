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
##
## Scavenging (Block, question 430): with no prey about, a predator may walk
## to a carcass or meat lying on the ground that no player is near, like a
## raider, and eat some of it: state "scavenge" (with "food", the target's
## id, and "scav_h"), then "feed". Numbers in data/animals.json "scavenge".

const SALT := 7741


static func cfg(species: String) -> Dictionary:
	return (GameData.animals_cfg("predators").get(species, {}) as Dictionary)


static func is_predator(species: String) -> bool:
	return not cfg(species).is_empty()


static func hunting(e: Dictionary) -> bool:
	return str(e.get("state", "")) in ["stalk", "chase", "feed", "scavenge"]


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
		"scavenge":
			return _go_scavenge(a, e, c, dt)
	if a.clock.hours < float(e.get("hunt_rest_h", -1.0)) or a.clock.hours < float(e.get("prey_pick_h", -1.0)):
		return false
	e["prey_pick_h"] = a.clock.hours + _h(1.0)
	var prey := pick_prey(a, e, c)
	if prey.is_empty():
		return start_scavenge(a, e, dt)
	e["prey"] = int(prey["id"])
	e["state"] = "stalk"
	return _pursue(a, e, c, dt)


## The prey it goes for: the nearest weighted by its prey list (a wounded one
## counts as nearer), within sense_m. Young animals are left alone, and kept
## ones too but by a hungry winter wolf (`kept_weight`).
static func pick_prey(a: GameAuthority, e: Dictionary, c: Dictionary) -> Dictionary:
	var wants: Dictionary = c.get("prey", {})
	var pos: Vector3 = e["pos"]
	var best := {}
	var best_score := INF
	for o in a.entities.near(pos, float(c.get("sense_m", 25.0)), "animal"):
		var kept := Husbandry.is_kept(o)
		if Husbandry.is_young(o) or (not kept and not wants.has(o["species"])):
			continue
		var w := kept_weight(a, e, o) if kept else float(wants[o["species"]])
		if w <= 0.0:
			continue
		var d := (o["pos"] as Vector3).distance_to(pos) / w
		if Wounds.bleeding(o):
			d *= 0.5
		if d < best_score:
			best_score = d
			best = o
	return best


## How strongly a kept animal draws this hunter (0: left alone). Hungry
## winter wolves go for them (Kyle, 2026-12-28), but not for a dog, nor where
## a dog is on duty or a fire burns; a closed pen keeps them out.
static func kept_weight(a: GameAuthority, e: Dictionary, o: Dictionary) -> float:
	var w: Variant = Animals.at_season(e["species"], "kept_prey", a.clock.hours)
	if w == null or o["species"] == e["species"] or FishPonds.is_fish(o) or Husbandry.dog_near(a, o["pos"]) \
			or Fires.light_within(a.entities, o["pos"], float(Animals.at_season(e["species"], "kept_fire_m", a.clock.hours))):
		return 0.0
	return float(w)


## Will this rush end in a kill? Rolled once from the two ids and the hour.
static func roll_catch(a: GameAuthority, e: Dictionary, prey: Dictionary, c: Dictionary) -> bool:
	var p := float((c.get("catch", {}) as Dictionary).get(prey["species"], 0.2))
	var kept_p: Variant = Animals.at_season(e["species"], "kept_catch", a.clock.hours) if Husbandry.is_kept(prey) else null
	if kept_p != null:
		p = float(kept_p)   # it has nowhere to run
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
	# The prey keeps running from it (a kept one mills about where it is).
	if not Husbandry.is_kept(prey):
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
	if Husbandry.is_kept(prey):
		return
	var hours := Animals.scare_hours(prey)
	var was: bool = prey["state"] == "flee"
	Animals.scare(a, prey, e["pos"], hours)
	if not was:
		AnimalGroups.alarm(a, prey, e["pos"], hours)


## The predator gives up (rest_h before it hunts again).
static func _stop(a: GameAuthority, e: Dictionary, rest_h: float) -> void:
	for k in ["prey", "chase_h", "will_catch", "feed_until_h", "food", "scav_h"]:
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
	if Husbandry.is_kept(prey):
		var owner := int(prey.get("owner", 1))
		if a.players.has(owner):
			a.feedback.emit(owner, "A %s has killed your %s. Winter wolves are hungry: keep animals in a closed pen, with a dog or a fire." % [Animals.name_of(e).to_lower(), Husbandry.name_of(prey).to_lower()])
	a.entities.remove(int(prey["id"]))
	var cid := a.entities.add(carc)
	for k in ["prey", "chase_h", "will_catch"]:
		e.erase(k)
	e["state"] = "feed"
	e["feed_until_h"] = a.clock.hours + float(c.get("feed_h", 1.0))
	e["goal"] = e["pos"]
	return cid


static func scav_cfg() -> Dictionary:
	return GameData.animals_cfg("scavenge")


## Is this carcass or ground item food a scavenger would go for, left where
## no player is near and no burning fire guards it?
static func scavengeable(a: GameAuthority, f: Dictionary) -> bool:
	var sc := scav_cfg()
	match str(f.get("type", "")):
		"carcass":
			if float(f.get("yield", 1.0)) < float(sc.get("min_yield", 0.15)):
				return false
		"item":
			if not (sc.get("items", []) as Array).has(str(f.get("item", ""))) or int(f.get("count", 0)) <= 0:
				return false
		_:
			return false
	var pos: Vector3 = f["pos"]
	for pid in a.players:
		if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(pos) < float(sc.get("player_m", 12.0)):
			return false
	if Fires.light_within(a.entities, pos, float(sc.get("fire_m", 8.0))):
		return false
	return not Husbandry.dog_near(a, pos)


## The nearest food to scavenge within look_m, or {}.
static func pick_food(a: GameAuthority, e: Dictionary) -> Dictionary:
	var sc := scav_cfg()
	var pos: Vector3 = e["pos"]
	var look := float(sc.get("look_m", 30.0))
	var best := {}
	var best_d := INF
	for t in ["carcass", "item"]:
		for f in a.entities.near(pos, look, t):
			var d := (f["pos"] as Vector3).distance_to(pos)
			if d < best_d and scavengeable(a, f):
				best_d = d
				best = f
	return best


## With no prey about: roll whether to go for food left lying (chance per
## pick), and head for it. True when it set off.
static func start_scavenge(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var sc := scav_cfg()
	if sc.is_empty():
		return false
	var roll := WorldGenerator.hash3(int(e.get("id", 0)), int(a.clock.hours * 600.0), 3, SALT)
	var hungry: Variant = Animals.at_season(e["species"], "scavenge", a.clock.hours)
	if roll >= (float(sc.get("chance", 0.5)) if hungry == null else float(hungry)):
		return false
	var f := pick_food(a, e)
	if f.is_empty():
		return false
	e["food"] = int(f["id"])
	e["scav_h"] = a.clock.hours
	e["state"] = "scavenge"
	return _go_scavenge(a, e, cfg(e["species"]), dt)


static func _go_scavenge(a: GameAuthority, e: Dictionary, c: Dictionary, dt: float) -> bool:
	var sc := scav_cfg()
	var f := a.entities.get_entity(int(e.get("food", -1)))
	if f.is_empty() or not scavengeable(a, f) \
			or a.clock.hours - float(e.get("scav_h", 0.0)) > _h(float(sc.get("give_up_s", 40.0))):
		_stop(a, e, float(c.get("rest_h", 6.0)) * 0.25)
		return false
	var fp: Vector3 = f["pos"]
	var pos: Vector3 = e["pos"]
	if Vector2(fp.x - pos.x, fp.z - pos.z).length() <= float(sc.get("reach_m", 1.0)):
		eat_at(a, e, f, c)
		return true
	e["goal"] = Vector3(fp.x, pos.y, fp.z)
	if not Animals._move(a, e, float(Animals.spec(e["species"])["walk"]), dt):
		_stop(a, e, float(c.get("rest_h", 6.0)) * 0.25)
		return false
	return true


## It eats some of the food where it lies: a share of a carcass's yield, or a
## few portions of meat or fish, then feeds there a while.
static func eat_at(a: GameAuthority, e: Dictionary, f: Dictionary, c: Dictionary) -> void:
	var sc := scav_cfg()
	var fid := int(f["id"])
	if str(f["type"]) == "carcass":
		f["yield"] = float(f.get("yield", 1.0)) * (1.0 - clampf(float(sc.get("carcass_eats", 0.25)), 0.0, 0.95))
		f["scavenged_by"] = str(e["species"])
		a.entities.changed(fid)
	else:
		var tr: Array = sc.get("take", [1, 2])
		var want := int(tr[0]) + int(WorldGenerator.hash3(int(e.get("id", 0)), fid, int(a.clock.hours), SALT) * float(int(tr[1]) - int(tr[0]) + 1))
		var left := int(f["count"]) - mini(want, int(tr[1]))
		if left <= 0:
			a.entities.remove(fid)
		else:
			f["count"] = left
			a.entities.changed(fid)
	for k in ["food", "scav_h"]:
		e.erase(k)
	e["state"] = "feed"
	e["feed_until_h"] = a.clock.hours + float(c.get("feed_h", 1.0)) * float(sc.get("feed_share", 0.5))
	e["goal"] = e["pos"]
