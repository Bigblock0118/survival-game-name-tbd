class_name Dogs
extends RefCounted
## Dogs, step one (Block, question 95508, 2026-12-27: "a and be for dogs",
## options (a) and (b) together; docs/design/husbandry.md "Dogs"). A wolf pup
## fed meat or fish grows into a dog (Husbandry); this helper gives the grown
## dog its commands, its warnings, its hunger and its fighting. Numbers in
## data/animals.json "husbandry" "dog".
##
## - Two modes on the dog ("dog_mode"): "follow" (the default) keeps it at its
##   owner's heel; "stay" keeps it at the spot it was told ("stay_at"), where
##   it guards the camp: raiders keep off stores near it (Husbandry.dog_near).
##   E on your own dog switches the mode. The co-op gestures call it from
##   further off: "Come here" (beckon) brings every dog of yours within
##   call_m running to follow you, "Stop" makes them stay where they stand.
## - Warnings: every look_s seconds the dog looks for wild wolves, bears, boar,
##   lynx and raiders (warns) within warn_m, further than a player notices
##   them. On one it hasn't warned of lately it stops and faces it, growling
##   (state "growl", heard through AnimalSounds as its charge sound), and its
##   owner, within hear_m, reads "Your dog growls to the north-east: it smells
##   a wolf."
## - Hunger: a dog's food falls by hunger_per_h. With nothing left it goes off
##   to find its own: it no longer follows, guards or warns, and doesn't come
##   when called, but doesn't starve (it finds scraps). After leave_h hours
##   hungry it leaves for good. Feeding it brings it back at once.
## - Fighting (Block, question 95509 (a), 2026-12-27: only to defend you or
##   the camp; it can be hurt and can die): "fights" is "defend" (it goes for an animal
##   hunting or charging its owner within defend_m, or one hunting or charging
##   within guard_m of the spot it guards), "never" (it only warns) or "any"
##   (anything in warns within warn_m). It bites every bite_s for its own
##   kind's bite_damage x bite_mult; the foe bites back for its bite_damage x
##   hurt_mult off the dog's health; a dog at 0 health dies (a carcass).
##   It breaks off when the foe runs or gets further than chase_m from what it
##   defends.
##
## Everything runs on the host (Husbandry.step_move from Animals.step, and
## Husbandry.step with curing); commands come through request_interact and
## request_emote, which clients already forward. The state is kept on the
## dog's own entity, so nothing new is saved elsewhere.

const MODE_FOLLOW := "follow"
const MODE_STAY := "stay"


static func cfg() -> Dictionary:
	return Husbandry.cfg().get("dog", {})


static func _h(seconds: float) -> float:
	return seconds * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func mode(e: Dictionary) -> String:
	return MODE_STAY if str(e.get("dog_mode", MODE_FOLLOW)) == MODE_STAY else MODE_FOLLOW


## Out of food: off finding its own, no following, guarding or warning.
static func hungry(e: Dictionary) -> bool:
	return Husbandry.is_dog(e) and float(e.get("fed", 0.0)) <= 0.0


## A dog that guards, warns and comes when called (fed).
static func on_duty(e: Dictionary) -> bool:
	return Husbandry.is_dog(e) and not hungry(e)


static func owner_of(e: Dictionary) -> int:
	return int(e.get("owner", 1))


## How the dog fights: "defend" (Block, question 95509 (a)), "never" or "any".
static func fights() -> String:
	var f := str(cfg().get("fights", "defend"))
	return f if f in ["defend", "never", "any"] else "defend"


# --- commands ------------------------------------------------------------------

## E on a dog: its owner switches it between following and staying; anyone
## else reads it.
static func command(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if owner_of(e) != pid:
		a.feedback.emit(pid, "Dog: %s. It isn't yours: it only answers its owner." % Husbandry.describe(e))
		return {"ok": true, "action": "inspect"}
	if hungry(e):
		a.feedback.emit(pid, "Your dog won't listen: it's hungry and looking for food. Feed it meat or fish.")
		return {"ok": true, "action": "inspect"}
	if mode(e) == MODE_FOLLOW:
		_stay(e)
		a.feedback.emit(pid, "Your dog lies down to guard this spot: it keeps raiders off stores near it and growls at danger. Press E on it, or beckon it (B, Come here), to call it back.")
	else:
		_follow(a, e)
		a.feedback.emit(pid, "Your dog gets up and follows you.")
	a.entities.changed(id)
	return {"ok": true, "action": "dog_" + mode(e), "mode": mode(e)}


static func _stay(e: Dictionary) -> void:
	e["dog_mode"] = MODE_STAY
	e["stay_at"] = e["pos"]
	e["state"] = "idle"


static func _follow(a: GameAuthority, e: Dictionary) -> void:
	e["dog_mode"] = MODE_FOLLOW
	e.erase("stay_at")
	e["state"] = "idle"
	e["called_h"] = a.clock.hours


## A gesture (request_emote) reaches the player's own dogs within call_m:
## "beckon" calls them to follow, "stop" makes them stay where they are.
## Returns how many dogs answered.
static func on_emote(a: GameAuthority, pid: int, emote: String) -> int:
	if emote != "beckon" and emote != "stop":
		return 0
	if not a.players.has(pid):
		return 0
	var pp: Vector3 = a.players[pid]["pos"]
	var n := 0
	var hungry_n := 0
	for e in a.entities.within_xz(pp, float(cfg().get("call_m", 60.0)), ["animal"]):
		if not Husbandry.is_dog(e) or owner_of(e) != pid:
			continue
		if hungry(e):
			hungry_n += 1
			continue
		if emote == "beckon":
			_follow(a, e)
		else:
			_stay(e)
		a.entities.changed(int(e["id"]))
		n += 1
	if n > 0:
		a.feedback.emit(pid, ("Your dog comes running." if n == 1 else "Your dogs come running.") if emote == "beckon"
			else ("Your dog stays where it is, on guard." if n == 1 else "Your dogs stay where they are, on guard."))
	elif hungry_n > 0:
		a.feedback.emit(pid, "Your dog doesn't come: it's off finding food. Feed it meat or fish.")
	return n


# --- needs (hourly, from Husbandry.step) -----------------------------------------

## A dog's hunger for `h` hours: its food falls by hunger_per_h; empty, it
## counts hungry hours and after leave_h leaves for good (removed; true).
static func step_needs(a: GameAuthority, id: int, e: Dictionary, h: float) -> bool:
	var c := cfg()
	var fed := maxf(0.0, float(e.get("fed", 0.0)) - float(c.get("hunger_per_h", 0.015)) * h)
	e["fed"] = fed
	if fed > 0.0:
		e.erase("hungry_h")
		e.erase("hungry_told")
		return false
	e["hungry_h"] = float(e.get("hungry_h", 0.0)) + h
	if float(e["hungry_h"]) >= float(c.get("leave_h", 48.0)):
		a.entities.remove(id)
		a.feedback.emit(owner_of(e), "Your dog has gone for good: it went hungry too long and went back to the wild.")
		return true
	if not bool(e.get("hungry_told", false)):
		e["hungry_told"] = true
		a.feedback.emit(owner_of(e), "Your dog is hungry and has gone off to find food. Feed it meat or fish, or it will leave for good.")
	return false


# --- each frame (from Husbandry.step_move) ---------------------------------------

## Step a grown dog: fight, growl, follow, stay or forage. True when it moved
## or stood this step (the kept wander is skipped); false leaves it to the
## kept animals' wander (a hungry dog foraging).
static func step_move(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if hungry(e):
		if str(e.get("state", "")) in ["growl", "fight"]:
			e["state"] = "idle"
		return false
	var s := Animals.spec(e["species"])
	if _step_fight(a, e, s, dt):
		return true
	_look(a, e)
	if str(e.get("state", "")) == "growl":
		if a.clock.hours < float(e.get("growl_until_h", 0.0)):
			var foe := a.entities.get_entity(int(e.get("warn_id", -1)))
			if not foe.is_empty():
				var fp: Vector3 = foe["pos"]
				e["yaw"] = atan2(fp.x - (e["pos"] as Vector3).x, fp.z - (e["pos"] as Vector3).z)
			return true
		e["state"] = "idle"
	var walk := float(s["walk"])
	if mode(e) == MODE_STAY:
		var home: Vector3 = e.get("stay_at", e["pos"])
		var d := Vector2(home.x - (e["pos"] as Vector3).x, home.z - (e["pos"] as Vector3).z).length()
		if d > float(cfg().get("stay_m", 3.0)):
			e["goal"] = home
			e["state"] = "walk"
			if not Animals._move(a, e, walk * 1.5, dt):
				e["stay_at"] = e["pos"]   # can't get back there: guard here
			return true
		return false   # it potters about the spot (the kept wander keeps near it)
	var owner: Dictionary = a.players.get(owner_of(e), {})
	if owner.is_empty() or OneLife.is_out(a, owner_of(e)):
		return false
	var op: Vector3 = owner["pos"]
	var od := Vector2(op.x - (e["pos"] as Vector3).x, op.z - (e["pos"] as Vector3).z).length()
	var reach := float(cfg().get("lose_m", 40.0))
	if a.clock.hours < float(e.get("called_h", -1.0)) + _h(float(cfg().get("call_s", 30.0))):
		reach = float(cfg().get("call_m", 60.0))   # just called: it comes from further off
	if od > float(cfg().get("follow_m", 4.0)) and od < reach:
		e["goal"] = op
		e["state"] = "walk"
		Animals._move(a, e, float(s["run"]) * 0.5 if od > 10.0 else walk * 1.5, dt)
		return true
	return false


## Every look_s seconds: a wild threat within warn_m it hasn't warned of in
## rewarn_s makes it stop, face it and growl, and tells its owner.
static func _look(a: GameAuthority, e: Dictionary) -> void:
	var c := cfg()
	if a.clock.hours < float(e.get("look_h", -1.0)):
		return
	e["look_h"] = a.clock.hours + _h(float(c.get("look_s", 1.0)))
	var foe := nearest_threat(a, e, float(c.get("warn_m", 30.0)))
	if foe.is_empty():
		return
	var fid := int(foe["id"])
	if fid == int(e.get("warn_id", -1)) and a.clock.hours < float(e.get("warn_h", -INF)) + _h(float(c.get("rewarn_s", 60.0))):
		return
	e["warn_id"] = fid
	e["warn_h"] = a.clock.hours
	e["state"] = "growl"
	e["growl_until_h"] = a.clock.hours + _h(float(c.get("growl_s", 4.0)))
	var fp: Vector3 = foe["pos"]
	var pos: Vector3 = e["pos"]
	e["yaw"] = atan2(fp.x - pos.x, fp.z - pos.z)
	a.entities.changed(int(e.get("id", -1)))
	var pid := owner_of(e)
	if a.players.has(pid) and not OneLife.is_out(a, pid) \
			and (a.players[pid]["pos"] as Vector3).distance_to(pos) <= float(c.get("hear_m", 80.0)):
		var where := "at camp" if mode(e) == MODE_STAY else ""
		a.feedback.emit(pid, "Your dog%s growls to the %s: it smells %s." % [
			(" " + where) if where != "" else "", ProgressHints.direction_word(pos, Vector2(fp.x, fp.z)),
			_a_name(foe)])


static func _a_name(foe: Dictionary) -> String:
	var n := Animals.name_of(foe).to_lower()
	return ("an " if n.substr(0, 1) in ["a", "e", "i", "o", "u"] else "a ") + n


## Is this animal one the dog warns of: wild, grown, of a kind in warns (or a
## raider of stores or hives)?
static func is_threat(o: Dictionary) -> bool:
	if Husbandry.is_kept(o) or Husbandry.is_young(o) or str(o.get("type", "animal")) != "animal":
		return false
	var sp := str(o.get("species", ""))
	if (cfg().get("warns", []) as Array).has(sp):
		return true
	return (GameData.animals_cfg("raiders").get("species", {}) as Dictionary).has(sp) or HiveRaiders.is_raider(sp)


## The nearest threat within m of the dog (by ground distance), or {}.
static func nearest_threat(a: GameAuthority, e: Dictionary, m: float) -> Dictionary:
	var pos: Vector3 = e["pos"]
	var best := {}
	var bd := INF
	for o in a.entities.within_xz(pos, m, ["animal"]):
		if int(o["id"]) == int(e.get("id", -1)) or not is_threat(o):
			continue
		if str(o.get("state", "")) in ["leave", "flee"]:
			continue   # already going: nothing to warn of
		var d := Vector2((o["pos"] as Vector3).x - pos.x, (o["pos"] as Vector3).z - pos.z).length()
		if d < bd:
			bd = d
			best = o
	return best


## The spot the dog defends: its owner when following, the camp spot when
## staying ({} when there is nothing to defend).
static func _defends(a: GameAuthority, e: Dictionary) -> Variant:
	if mode(e) == MODE_STAY:
		return e.get("stay_at", e["pos"])
	var pid := owner_of(e)
	if not a.players.has(pid) or OneLife.is_out(a, pid):
		return null
	return a.players[pid]["pos"]


## A foe it would fight now, by the "fights" rule, or {}.
static func pick_foe(a: GameAuthority, e: Dictionary) -> Dictionary:
	var rule := fights()
	if rule == "never":
		return {}
	var c := cfg()
	if rule == "any":
		return nearest_threat(a, e, float(c.get("warn_m", 30.0)))
	var at = _defends(a, e)
	if at == null:
		return {}
	var m := float(c.get("guard_m", 12.0)) if mode(e) == MODE_STAY else float(c.get("defend_m", 10.0))
	var best := {}
	var bd := INF
	for o in a.entities.within_xz(at, m, ["animal"]):
		if not is_threat(o) or not (str(o.get("state", "")) in ["hunt", "charge"]):
			continue
		var d := (o["pos"] as Vector3).distance_to(at)
		if d < bd:
			bd = d
			best = o
	return best


## The fight: run at the foe, bite every bite_s, take its bites back. True
## while fighting.
static func _step_fight(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> bool:
	var c := cfg()
	var foe := a.entities.get_entity(int(e.get("foe", -1)))
	if foe.is_empty() or foe.get("type", "") != "animal" or str(foe.get("state", "")) in ["flee", "leave"]:
		if e.has("foe"):
			e.erase("foe")
			e["state"] = "idle"
			a.entities.changed(int(e.get("id", -1)))
		foe = {}
	if foe.is_empty():
		if a.clock.hours < float(e.get("foe_pick_h", -1.0)):
			return false
		e["foe_pick_h"] = a.clock.hours + _h(float(c.get("look_s", 1.0)) * 0.5)
		foe = pick_foe(a, e)
		if foe.is_empty():
			return false
		e["foe"] = int(foe["id"])
		e["state"] = "fight"
		a.entities.changed(int(e.get("id", -1)))
	var at = _defends(a, e)
	var fp: Vector3 = foe["pos"]
	if at != null and fights() != "any" and (fp as Vector3).distance_to(at) > float(c.get("chase_m", 20.0)):
		e.erase("foe")
		e["state"] = "idle"
		return false   # far enough off: back to what it guards
	var pos: Vector3 = e["pos"]
	var d := Vector2(fp.x - pos.x, fp.z - pos.z).length()
	var bite_m := float(s.get("bite_m", 1.3))
	if d > bite_m:
		e["goal"] = fp
		Animals._move(a, e, float(s["run"]), dt)
		return true
	e["yaw"] = atan2(fp.x - pos.x, fp.z - pos.z)
	if a.clock.hours - float(e.get("bite_h", -INF)) < Animals.bite_hours(s):
		return true
	e["bite_h"] = a.clock.hours
	bite(a, e, foe)
	return true


## One exchange of bites: the dog's on the foe, then the foe's on the dog.
static func bite(a: GameAuthority, e: Dictionary, foe: Dictionary) -> void:
	var c := cfg()
	var s := Animals.spec(e["species"])
	var pid := owner_of(e)
	var fid := int(foe["id"])
	var fname := Animals.name_of(foe).to_lower()
	if Animals.hurt(a, foe, float(s.get("bite_damage", 9.0)) * float(c.get("bite_mult", 1.0)), -1):
		var carc := Butchery.make(foe)
		carc["killed_by"] = "dog"
		a.entities.remove(fid)
		a.entities.add(carc)
		WildStocks.take(a, str(foe["species"]), foe["pos"], 1, false, pid)
		e.erase("foe")
		e["state"] = "idle"
		a.feedback.emit(pid, "Your dog killed the %s." % fname)
		a.entities.changed(int(e.get("id", -1)))
		return
	a.entities.changed(fid)
	var fs := Animals.spec(foe["species"])
	var back := float(fs.get("bite_damage", 0.0)) * float(c.get("hurt_mult", 0.5))
	if back <= 0.0:
		return
	e["health"] = maxf(0.0, float(e.get("health", 80.0)) - back)
	e["hits"] = int(e.get("hits", 0)) + 1   # heard as its yelp (AnimalSounds)
	a.entities.changed(int(e.get("id", -1)))
	if float(e["health"]) <= 0.0:
		var carcass := Butchery.make(e)
		a.entities.remove(int(e["id"]))
		a.entities.add(carcass)
		a.feedback.emit(pid, "Your dog was killed fighting the %s." % fname)
	elif float(e["health"]) < float(c.get("warn_hurt", 40.0)) and not bool(e.get("hurt_told", false)):
		e["hurt_told"] = true
		a.feedback.emit(pid, "Your dog is badly hurt by the %s (health %d)." % [fname, roundi(float(e["health"]))])


## The target box's line for a dog: what it is doing.
static func describe(e: Dictionary) -> String:
	if hungry(e):
		return "hungry, off finding food"
	match str(e.get("state", "")):
		"fight":
			return "fighting"
		"growl":
			return "growling at something"
	return "guarding this spot" if mode(e) == MODE_STAY else "following"
