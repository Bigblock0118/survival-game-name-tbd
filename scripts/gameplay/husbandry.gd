class_name Husbandry
extends RefCounted
## Husbandry (M5 leftovers, first draft; Block's "Farming and husbandry"
## section and question 55: penned young wild boar and small game, tamed
## dogs, penned fowl for eggs; capture chosen by Block, 2026-12-17: both
## young caught by hand and live-catch traps). Numbers in data/animals.json
## "husbandry".
##
## - Young: some wild boar, wolves, ducks and geese spawn with young beside
##   them ("young": true, "mother": id), smaller and slower. E on a young
##   one in reach grabs it as a live item (piglet, wolf pup, duckling,
##   gosling); a boar or wolf mother turns on the player.
## - The box trap (Traps, "live": true) catches hares, grouse and young boar
##   alive: E takes the catch as a live item.
## - A live item right-clicked onto the ground lets the animal out as a kept
##   animal: an "animal" entity with "kept": true and "owner", "fed",
##   "health", "born_h", "tame". Kept animals keep their own needs, stepped
##   with curing (step):
##   * a pen: the ground it can walk on, flood-filled up to pen_max_cells
##     and bounded by pen hurdles, walls and steps; outside a closed pen an
##     animal (but a dog) runs off after escape_h hours.
##   * food: "fed" (0-1) falls by hunger_per_h; right-click a food it eats
##     onto it (each adds portion).
##   * water: water within water_m of the pen, or a filled tub or container
##     in it.
##   * shelter: a covered spot in the pen heals it faster.
##   Fed and watered it heals, else it loses health and at 0 dies (a carcass).
##   Young grow up after grow_days. Two fed adults of a kind in a pen breed
##   every breed_days while the pen has room (space_per cells each). Fed
##   fowl lay eggs (Animals.lay).
## - Dogs: a wolf pup fed meat or fish grows tame; a tame wolf is a dog. It
##   follows its owner when out of a pen, never bites, and keeps raiders off
##   placed storage near it (Raiders).

const SALT := 5521


static func cfg() -> Dictionary:
	return GameData.animals_cfg("husbandry")


static func is_kept(e: Dictionary) -> bool:
	return bool(e.get("kept", false))


static func is_dog(e: Dictionary) -> bool:
	return is_kept(e) and str(e.get("species", "")) == "wolf" and float(e.get("tame", 0.0)) >= 1.0


static func is_young(e: Dictionary) -> bool:
	return bool(e.get("young", false))


static func young_cfg(species: String) -> Dictionary:
	return (cfg().get("young", {}) as Dictionary).get(species, {})


## Model and body scale: a young one is smaller.
static func scale_of(e: Dictionary) -> float:
	if not is_young(e):
		return 1.0
	return float(young_cfg(str(e.get("species", ""))).get("size", 0.5))


## The live item for a species, young or grown ("" = none).
static func live_item(species: String, young: bool) -> String:
	if young:
		return str(young_cfg(species).get("item", ""))
	return str((cfg().get("live_items", {}) as Dictionary).get(species, ""))


## The species and youth of a live item, or {}.
static func live_of(item_id: String) -> Dictionary:
	var d: Dictionary = GameData.item(item_id).get("live", {})
	return d


static func is_live_item(item_id: String) -> bool:
	return not live_of(item_id).is_empty()


## Foods a species eats when kept.
static func eats(species: String) -> Array:
	return (cfg().get("eats", {}) as Dictionary).get(species, [])


# --- young beside their mothers -------------------------------------------------

## Called when a wild animal spawns: maybe a litter beside it.
static func spawn_young(a: GameAuthority, mother_id: int, mother: Dictionary) -> void:
	var yc := young_cfg(mother["species"])
	if yc.is_empty():
		return
	var h := int(a.clock.hours * 60.0)
	if WorldGenerator.hash3(mother_id, h, 1, SALT) >= float(yc.get("chance", 0.0)):
		return
	var cr: Array = yc.get("count", [1, 2])
	var n := int(cr[0]) + int(WorldGenerator.hash3(mother_id, h, 2, SALT) * float(int(cr[1]) - int(cr[0]) + 1))
	var mp: Vector3 = mother["pos"]
	for i in mini(n, int(cr[1])):
		var ang := TAU * float(i) / float(maxi(n, 1))
		var p = Animals.land_spot(a, mp.x + cos(ang) * 0.8, mp.z + sin(ang) * 0.8, mp.y)
		if Animals.spec(mother["species"]).get("habitat", "") == "water" or p == null:
			p = mp
		var y := Animals.make(mother["species"], p)
		y["young"] = true
		y["mother"] = mother_id
		y["hp"] = float(y["hp"]) * 0.3
		a.entities.add(y)


## Young keep close to their mother; returns the goal to walk to, or null.
static func follow_mother(a: GameAuthority, e: Dictionary) -> Variant:
	var m := a.entities.get_entity(int(e.get("mother", -1)))
	if m.is_empty():
		e.erase("mother")
		return null
	var mp: Vector3 = m["pos"]
	if (mp - (e["pos"] as Vector3)).length() > 1.5:
		return mp
	return null


## E on a young wild animal: grab it. Its mother may turn on you.
static func grab(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var item := live_item(e["species"], true)
	if item == "":
		return a._fail(pid, "")
	var st := Quality.make_stack(item, 1)
	st["born_h"] = float(e.get("born_h", a.clock.hours - 24.0))
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, a._room_for(pid, item))
	var m := a.entities.get_entity(int(e.get("mother", -1)))
	a.entities.remove(id)
	var msg := "You grab the %s. Let it out in a pen (right-click the ground inside it)." % ItemDefs.item_name(item).to_lower()
	if not m.is_empty():
		var ms := Animals.spec(m["species"])
		if bool(ms.get("charge", false)):
			m["state"] = "charge"
			msg += "  Its mother squeals and charges!"
		elif m["species"] == "wolf":
			m["state"] = "hunt"
			m["target"] = pid
			msg += "  Its mother snarls and comes for you!"
		a.entities.changed(int(m["id"]))
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "grab", "item": item}


## E on an animal: grab a wild young one, pick up a kept one small enough to
## carry (as its live item, keeping its needs), or read a kept one.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not is_kept(e):
		if is_young(e):
			return grab(a, pid, id, e)
		return a._fail(pid, "The %s is too quick and wary to catch by hand: try a box trap, or catch its young." % Animals.name_of(e).to_lower())
	var item := live_item(e["species"], is_young(e))
	if item == "" or is_dog(e):
		a.feedback.emit(pid, "%s: %s." % [name_of(e), describe(e)])
		return {"ok": true, "action": "inspect"}
	var st := Quality.make_stack(item, 1)
	for k in ["fed", "health", "born_h", "tame"]:
		if e.has(k):
			st[k] = e[k]
	if a.give_stack(pid, st) <= 0:
		return a._fail(pid, a._room_for(pid, item))
	a.entities.remove(id)
	a.feedback.emit(pid, "You pick up the %s." % name_of(e).to_lower())
	return {"ok": true, "action": "pick_up_kept", "item": item}


## The catch of a live trap (box trap), taken with E: a live item.
static func take_live(a: GameAuthority, pid: int, species: String, young: bool) -> Dictionary:
	var item := live_item(species, young)
	if item == "":
		return {}
	var st := Quality.make_stack(item, 1)
	st["born_h"] = a.clock.hours - (24.0 if young else 24.0 * 30.0)
	if a.give_stack(pid, st) <= 0:
		return {"ok": false, "reason": a._room_for(pid, item)}
	return {"ok": true, "item": item}


## Does right-clicking this item at the target feed a kept animal?
static func wants_feed(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return e.get("type", "") == "animal" and is_kept(e) and (Survival.is_food(item) or eats(e["species"]).has(item))


# --- letting out and feeding ---------------------------------------------------

## Right-click a live item onto the ground: the animal is let out, kept.
static func let_out(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Let it out onto the ground: right-click the top of a block.")
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	var lv := live_of(st["item"])
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var e := Animals.make(str(lv["species"]), pos)
	e["kept"] = true
	e["owner"] = pid
	e["fed"] = float(st.get("fed", 0.6))
	e["health"] = float(st.get("health", 80.0))
	e["born_h"] = float(st.get("born_h", a.clock.hours - 24.0))
	e["tame"] = float(st.get("tame", 0.0))
	e["need_h"] = a.clock.hours
	if bool(lv.get("young", false)):
		e["young"] = true
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e)
	var pen := pen_of(a, pos)
	var where := "inside a closed pen" if bool(pen["closed"]) else "but there's no closed pen here: it will run off unless you fence it in with pen hurdles"
	a.feedback.emit(pid, "You let the %s out, %s." % [Animals.name_of(e).to_lower(), where])
	return {"ok": true, "action": "let_out", "id": id, "penned": bool(pen["closed"])}


## Right-click food onto a kept animal.
static func feed(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	var nm := name_of(e).to_lower()
	if st == null or not eats(e["species"]).has(st["item"]):
		return a._fail(pid, "The %s won't eat that." % nm)
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if float(e.get("fed", 0.0)) >= 0.95:
		return a._fail(pid, "The %s isn't hungry." % nm)
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	e["fed"] = minf(1.0, float(e.get("fed", 0.0)) + float(cfg().get("portion", 0.35)))
	var msg := "The %s eats the %s." % [nm, ItemDefs.item_name(st["item"]).to_lower()]
	if e["species"] == "wolf" and not is_dog(e) and (cfg().get("dog", {}).get("tames_with", []) as Array).has(st["item"]):
		e["tame"] = minf(1.0, float(e.get("tame", 0.0)) + float(cfg()["dog"].get("tame_per_feed", 0.25)))
		msg += "  It is %s." % ("tame now: your dog" if is_dog(e) else "getting used to you (%d%% tame)" % roundi(100.0 * float(e["tame"])))
	a.entities.changed(id)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "feed", "fed": e["fed"], "tame": float(e.get("tame", 0.0))}


static func name_of(e: Dictionary) -> String:
	if is_dog(e):
		return "Dog"
	var n := Animals.name_of(e)
	return ("Young " + n.to_lower()) if is_young(e) else n


# --- pens -------------------------------------------------------------------

## Is the block at p a barrier to a kept animal: a pen hurdle or drive fence,
## or a wall piece (a shape that seals)?
static func barrier(a: GameAuthority, p: Vector3) -> bool:
	if Animals.fenced_off(a, "boar", p):
		return true
	var s := a.world.get_block(floori(p.x), floori(p.y + 0.1), floori(p.z))
	return VoxelDefs.is_shape(s) and VoxelDefs.seals(s)


## The pen around p: {"closed", "cells" (Vector2i list), "water", "cover"}.
## Flood fill of walkable columns from p, up to pen_max_cells.
static func pen_of(a: GameAuthority, p: Vector3) -> Dictionary:
	var c := cfg()
	var cap := int(c.get("pen_max_cells", 400))
	var start := Vector2i(floori(p.x), floori(p.z))
	var ys := {start: p.y}
	var queue: Array[Vector2i] = [start]
	var cells: Array[Vector2i] = []
	var closed := true
	while not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		cells.append(k)
		if cells.size() > cap:
			closed = false
			break
		var y := float(ys[k])
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = k + d
			if ys.has(n):
				continue
			var q = Animals.land_spot(a, n.x + 0.5, n.y + 0.5, y)
			if q == null or barrier(a, q):
				continue
			ys[n] = (q as Vector3).y
			queue.append(n)
	var water := false
	var cover := false
	if closed:
		var wm := float(c.get("water_m", 1.5))
		for k in cells:
			var y := float(ys[k])
			if not water and Animals.water_m(a, k.x + 0.5, k.y + 0.5) <= wm:
				water = true
			if not cover:
				for dy in range(1, 4):
					var s := a.world.get_block(k.x, floori(y) + dy, k.y)
					if VoxelDefs.covers(s):
						cover = true
						break
		if not water:
			for k in cells:
				for v in a.entities.near(Vector3(k.x + 0.5, float(ys[k]), k.y + 0.5), 0.8, "vessel"):
					if WaterContainers.water_l(v["stack"]) > 0.05:
						water = true
						break
				if water:
					break
	return {"closed": closed, "cells": cells, "water": water, "cover": cover}


# --- needs, growth, breeding (with curing) ---------------------------------------

## Step a kept animal's needs to now in whole game hours. Returns true when
## it changed (or died, or ran off).
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	var c := cfg()
	var h := a.clock.hours - float(e.get("need_h", a.clock.hours))
	if h < 1.0:
		return false
	e["need_h"] = a.clock.hours
	var pen := pen_of(a, e["pos"])
	var dog := is_dog(e)
	# Run off when not penned (a dog stays with you).
	if not bool(pen["closed"]) and not dog:
		e["loose_h"] = float(e.get("loose_h", 0.0)) + h
		if float(e["loose_h"]) >= float(c.get("escape_h", 6.0)):
			e.erase("kept")
			e["state"] = "idle"
			a.feedback.emit(int(e.get("owner", 1)), "Your %s got out and ran off: pen it in with pen hurdles all round." % Animals.name_of(e).to_lower())
			a.entities.changed(id)
			return true
	else:
		e["loose_h"] = 0.0
	var fed := maxf(0.0, float(e.get("fed", 0.0)) - float(c.get("hunger_per_h", 0.02)) * h)
	e["fed"] = fed
	var watered := bool(pen["water"]) or dog
	var hp := float(e.get("health", 80.0))
	if fed > 0.0 and watered:
		hp += float(c.get("health_gain_h", 0.5)) * h * (float(c.get("cover_mult", 2.0)) if bool(pen["cover"]) else 1.0)
	else:
		hp -= float(c.get("health_loss_h", 1.0)) * h * (2.0 if fed <= 0.0 and not watered else 1.0)
	e["health"] = clampf(hp, 0.0, 100.0)
	if float(e["health"]) <= 0.0:
		var nm := name_of(e).to_lower()
		var carcass := Butchery.make(e)
		a.entities.remove(id)
		a.entities.add(carcass)
		a.feedback.emit(int(e.get("owner", 1)), "Your %s died of %s." % [nm, "hunger and thirst" if fed <= 0.0 and not watered else ("hunger" if fed <= 0.0 else "thirst")])
		return true
	# Growing up.
	if is_young(e):
		var gd := float(young_cfg(e["species"]).get("grow_days", 6.0))
		if a.clock.hours - float(e.get("born_h", a.clock.hours)) >= gd * 24.0:
			e.erase("young")
			e["hp"] = float(Animals.spec(e["species"])["hp"])
	# Breeding.
	if not is_young(e) and not dog and fed >= 0.5 and bool(pen["closed"]):
		_breed(a, id, e, pen)
	a.entities.changed(id)
	return true


static func _breed(a: GameAuthority, id: int, e: Dictionary, pen: Dictionary) -> void:
	var c := cfg()
	var every := float((c.get("breed_days", {}) as Dictionary).get(e["species"], 0.0)) * 24.0
	if every <= 0.0 or a.clock.hours < float(e.get("bred_h", e.get("born_h", 0.0))) + every:
		return
	var cells: Array = pen["cells"]
	var mates := 0
	var crowd := 0
	for o in a.entities.typed("animal"):
		if not is_kept(o) or int(o["id"]) == id:
			continue
		var k := Vector2i(floori((o["pos"] as Vector3).x), floori((o["pos"] as Vector3).z))
		if not cells.has(k):
			continue
		crowd += 1
		if o["species"] == e["species"] and not is_young(o) and float(o.get("fed", 0.0)) >= 0.5:
			mates += 1
	if mates < 1 or (crowd + 2) * int(c.get("space_per", 4)) > cells.size():
		return
	e["bred_h"] = a.clock.hours
	var y := Animals.make(e["species"], e["pos"])
	y["kept"] = true
	y["owner"] = int(e.get("owner", 1))
	y["young"] = true
	y["fed"] = 0.6
	y["health"] = 80.0
	y["born_h"] = a.clock.hours
	y["need_h"] = a.clock.hours
	y["hp"] = float(y["hp"]) * 0.3
	a.entities.add(y)
	a.feedback.emit(int(e.get("owner", 1)), "A young %s was born in your pen." % Animals.name_of(e).to_lower())


## Whether a kept fowl is fed and well enough to lay.
static func can_lay(e: Dictionary) -> bool:
	return not is_kept(e) or (not is_young(e) and float(e.get("fed", 0.0)) >= float(cfg().get("lay_fed", 0.3)) and float(e.get("health", 0.0)) >= 50.0)


# --- movement of kept animals (each frame, from Animals.step) ---------------------

## A kept animal's walk: it doesn't run from its keeper; a dog out of a pen
## follows its owner. Returns true when this step handled it.
static func step_move(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if not is_kept(e):
		return false
	var s := Animals.spec(e["species"])
	var walk := float(s["walk"]) * (0.6 if is_young(e) else 1.0)
	if is_dog(e):
		var owner: Dictionary = a.players.get(int(e.get("owner", 1)), {})
		if not owner.is_empty():
			var op: Vector3 = owner["pos"]
			var d := Vector2(op.x - (e["pos"] as Vector3).x, op.z - (e["pos"] as Vector3).z).length()
			if d > float(cfg().get("dog", {}).get("follow_m", 4.0)) and d < 40.0:
				e["goal"] = op
				e["state"] = "walk"
				Animals._move(a, e, float(s["run"]) * 0.5 if d > 10.0 else walk * 1.5, dt)
				return true
	match str(e.get("state", "idle")):
		"walk":
			var g: Vector3 = e["goal"]
			if not Animals._move(a, e, walk, dt) or Vector2((e["pos"] as Vector3).x, (e["pos"] as Vector3).z).distance_to(Vector2(g.x, g.z)) < 0.3:
				e["state"] = "idle"
				e["until_h"] = a.clock.hours + 0.05 + Animals._rand(e, a, SALT) * 0.2
		_:
			e["state"] = "idle"
			if a.clock.hours >= float(e.get("until_h", 0.0)):
				var ang := Animals._rand(e, a, SALT + 1) * TAU
				var dist := 1.0 + Animals._rand(e, a, SALT + 2) * 3.0
				e["goal"] = (e["pos"] as Vector3) + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
				e["state"] = "walk"
	return true


## Does a dog keep raiders off storage at p?
static func dog_near(a: GameAuthority, p: Vector3) -> bool:
	var r := float(cfg().get("dog", {}).get("guard_m", 12.0))
	for e in a.entities.near(p, r, "animal"):
		if is_dog(e):
			return true
	return false


## The target panel's line for a kept animal.
static func describe(e: Dictionary) -> String:
	var s := "Fed %d%%, health %d%%" % [roundi(100.0 * float(e.get("fed", 0.0))), roundi(float(e.get("health", 0.0)))]
	if e["species"] == "wolf" and not is_dog(e):
		s += ", %d%% tame" % roundi(100.0 * float(e.get("tame", 0.0)))
	if float(e.get("loose_h", 0.0)) > 0.0:
		s += ". Not penned: it will run off"
	return s
