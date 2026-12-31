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
## - Manure (Q138, Block 2026-12-18: both): kept animals drop manure items
##   in their pen and the ground under them gains dung (per-block data
##   "dung"), which tilling turns into richer plot nutrients (dung_at).
## - Carried (Q139, Block: full needs, and it can escape): a live item in
##   the inventory or in placed storage keeps its needs and struggles free
##   after some hours (step_carried, step_stored); one lying on the ground
##   wriggles free at once (step_dropped).
## - Goats and sheep (Q333, Block: both, wild in the hills first): kept ones
##   that have given birth are in milk (right-click an empty container or
##   one of milk onto them, liquid "milk"); sheep moult in spring and summer
##   and E plucks raw wool.
## - Cattle: kept aurochs grow tamer with hand feeding and over generations
##   (Cattle; Block, question 333).
## - Dogs: a wolf pup fed meat or fish grows tame; a tame wolf is a dog. It
##   follows its owner or stays to guard a spot, warns of danger, goes off
##   hungry when unfed, and keeps raiders off placed storage near it
##   (Raiders); its commands, warnings, hunger and fights are in Dogs
##   (Block, question 95508, 2026-12-27).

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
	if str(Animals.spec(species).get("habitat", "")) == "water":
		return FishPonds.cfg().get("fry", {})   # pond fry (FishPonds)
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
	WildStocks.take(a, str(e["species"]), e["pos"], 1, true, pid)   # a wild young one taken (question 2210)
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
	if e.has("village"):
		return a._fail(pid, "That %s is the village's: leave it be." % Animals.name_of(e).to_lower())
	if not is_kept(e):
		if is_young(e):
			return grab(a, pid, id, e)
		return a._fail(pid, "The %s is too quick and wary to catch by hand: try a box trap, or catch its young." % Animals.name_of(e).to_lower())
	if is_dog(e):
		return Dogs.command(a, pid, id, e)   # follow or stay (Block, question 95508)
	if wool_ready(a, e) and int(e.get("led", -1)) != pid:
		return WoolPluck.stroke(a, pid, {"kind": "entity", "id": id})   # the next tuft; held, E sweeps over them (FarmHands)
	if Leading.has_halter(e):
		return Leading.command(a, pid, id, e)   # lead it or tie it up
	var item := live_item(e["species"], is_young(e))
	if item == "" or is_dog(e):
		a.feedback.emit(pid, "%s: %s." % [name_of(e), describe(e)])
		return {"ok": true, "action": "inspect"}
	var st := Quality.make_stack(item, 1)
	for k in ["fed", "health", "born_h", "tame", "bred", "coat", "birth_h", "wool_h"]:
		if e.has(k):
			st[k] = e[k]
	st["need_h"] = a.clock.hours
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
	return e.get("type", "") == "animal" and is_kept(e) and not e.has("village") and (Survival.is_food(item) or eats(e["species"]).has(item))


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
	e["manure_h"] = a.clock.hours
	e["wool_h"] = float(st.get("wool_h", a.clock.hours))
	if st.has("birth_h"):
		e["birth_h"] = float(st["birth_h"])
	if st.has("bred"):
		e["bred"] = float(st["bred"])   # its line's tameness (Cattle)
	if st.has("coat"):
		e["coat"] = int(st["coat"])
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
	var portion := float((cfg().get("portions", {}) as Dictionary).get(str(st["item"]), cfg().get("portion", 0.35)))
	var had := float(e.get("fed", 0.0))
	e["fed"] = minf(1.0, had + portion * Cattle.portion_mult(e))
	var msg := "The %s eats the %s." % [nm, ItemDefs.item_name(st["item"]).to_lower()]
	if e["species"] == "wolf" and not is_dog(e) and (cfg().get("dog", {}).get("tames_with", []) as Array).has(st["item"]):
		e["tame"] = minf(1.0, float(e.get("tame", 0.0)) + float(cfg()["dog"].get("tame_per_feed", 0.25)))
		msg += "  It is %s." % ("tame now: your dog" if is_dog(e) else "getting used to you (%d%% tame)" % roundi(100.0 * float(e["tame"])))
	msg += Cattle.on_fed(e, float(e["fed"]) - had) + Leading.on_fed(e, float(e["fed"]) - had)
	a.entities.changed(id)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "feed", "fed": e["fed"], "tame": float(e.get("tame", 0.0))}


static func name_of(e: Dictionary) -> String:
	if is_dog(e):
		return "Dog"
	if Cattle.is_cattle(e):
		return Cattle.name_of(e)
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


## While a curing cell is stepped (`pen_pass_begin` .. `pen_pass_end`, from
## `Gathering.cure_cell`), each pen is worked out once and shared by every
## kept animal in it (the efficiency audit, Block, question 1600: a flood fill
## cost about 17 ms, and every animal of a pen paid it in the same frame).
## A block edit during the pass starts the memo again.
const PEN_PASS_META := "pen_pass"


static func pen_pass_begin(a: GameAuthority) -> void:
	a.set_meta(PEN_PASS_META, {"edits": a.world.edit_count, "by_cell": {}})


static func pen_pass_end(a: GameAuthority) -> void:
	if a.has_meta(PEN_PASS_META):
		a.remove_meta(PEN_PASS_META)


## The pen around p: {"closed", "cells" (Vector2i list), "inside" (the same
## cells as Dictionary keys), "water", "cover", "ys" (ground height by cell)}.
## Flood fill of walkable columns from p, up to pen_max_cells. Read only: in a
## curing pass the same Dictionary goes to every animal of the pen.
static func pen_of(a: GameAuthority, p: Vector3) -> Dictionary:
	var c := cfg()
	var cap := int(c.get("pen_max_cells", 400))
	var start := Vector2i(floori(p.x), floori(p.z))
	var memo: Dictionary = a.get_meta(PEN_PASS_META) if a.has_meta(PEN_PASS_META) else {}
	if not memo.is_empty():
		if int(memo["edits"]) != a.world.edit_count:
			memo["edits"] = a.world.edit_count
			memo["by_cell"] = {}
		var hit: Dictionary = (memo["by_cell"] as Dictionary).get(start, {})
		if not hit.is_empty():
			return hit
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
	var inside := {}
	for k in cells:
		inside[k] = true
	var out := {"closed": closed, "cells": cells, "inside": inside, "water": water, "cover": cover, "ys": ys}
	if not memo.is_empty():
		# Every cell the fill reached is in the same pen (or the same too-big
		# open stretch, where only "closed" is read), so any animal standing
		# on one of them gets this answer.
		for k in cells:
			memo["by_cell"][k] = out
	return out


# --- needs, growth, breeding (with curing) ---------------------------------------

## Step a kept animal's needs to now in whole game hours. Returns true when
## it changed (or died, or ran off).
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if e.has("village"):
		return false   # the villagers feed and water their own (Villages)
	var c := cfg()
	var h := a.clock.hours - float(e.get("need_h", a.clock.hours))
	if h < 1.0:
		return false
	e["need_h"] = a.clock.hours
	var fish := FishPonds.is_fish(e)
	var pen := FishPonds.pond_of(a, e["pos"]) if fish else pen_of(a, e["pos"])
	var dog := is_dog(e)
	if fish and bool(pen["closed"]):
		e["fed"] = 1.0   # a pond fish finds its own food
	# Manure and dung for the hours it was kept (Q138).
	if not fish:
		_drop_manure(a, e)
		_add_dung(a, e, h)
	# Run off when not penned (a dog stays with you).
	if not bool(pen["closed"]) and not dog and not Leading.tied(e):
		e["loose_h"] = float(e.get("loose_h", 0.0)) + h
		if float(e["loose_h"]) >= float(c.get("escape_h", 6.0)):
			e.erase("kept")
			e["state"] = "idle"
			a.feedback.emit(int(e.get("owner", 1)), ("Your %s swam off: the water it was in runs out of the pond." if fish
				else "Your %s got out and ran off: pen it in with pen hurdles all round.") % Animals.name_of(e).to_lower())
			a.entities.changed(id)
			return true
	else:
		e["loose_h"] = 0.0
	var fed := 0.0
	if dog:
		# A dog's own hunger: empty, it finds its own scraps (no health lost)
		# and in time leaves for good (Dogs, question 95508).
		if Dogs.step_needs(a, id, e, h):
			return true
		fed = float(e["fed"])
	else:
		fed = maxf(0.0, float(e.get("fed", 0.0)) - float(c.get("hunger_per_h", 0.02)) * h)
		e["fed"] = fed
	var watered := bool(pen["water"]) or dog
	var hp := float(e.get("health", 80.0))
	if dog and fed <= 0.0:
		pass   # off finding food: neither mending nor starving
	elif fed > 0.0 and watered:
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
	_make_milk(a, e, h)
	WoolPluck.step(a, e)
	# Growing up.
	if is_young(e):
		var gd := float(young_cfg(e["species"]).get("grow_days", 6.0))
		if a.clock.hours - float(e.get("born_h", a.clock.hours)) >= gd * 24.0:
			e.erase("young")
			e["hp"] = float(Animals.spec(e["species"])["hp"])
	# Breeding.
	if not is_young(e) and not dog and fed >= 0.5 and bool(pen["closed"]) \
			and (not fish or (FishPonds.breeds(e["species"]) and FishPonds.spawning(a, e["species"]))):
		_breed(a, id, e, pen)
	a.entities.changed(id)
	return true


static func _breed(a: GameAuthority, id: int, e: Dictionary, pen: Dictionary) -> void:
	var c := cfg()
	var every := float((c.get("breed_days", {}) as Dictionary).get(e["species"], 0.0)) * 24.0
	if FishPonds.is_fish(e):
		every = float((FishPonds.cfg().get("breed_days", {}) as Dictionary).get(e["species"], 0.0)) * 24.0
	if every <= 0.0 or a.clock.hours < float(e.get("bred_h", e.get("born_h", 0.0))) + every:
		return
	var cells: Array = pen["cells"]
	var inside: Dictionary = pen["inside"]
	var mates: Array = []
	var crowd := 0
	for o in a.entities.typed_shared("animal"):
		if not is_kept(o) or int(o["id"]) == id:
			continue
		var k := Vector2i(floori((o["pos"] as Vector3).x), floori((o["pos"] as Vector3).z))
		if not inside.has(k):
			continue
		crowd += 1
		if o["species"] == e["species"] and not is_young(o) and float(o.get("fed", 0.0)) >= 0.5:
			mates.append(o)
	if mates.is_empty() or (crowd + 2) * int(pen.get("space_per", Cattle.space_per(e, int(c.get("space_per", 4))))) > cells.size():
		return
	e["bred_h"] = a.clock.hours
	e["birth_h"] = a.clock.hours   # in milk from now (goats and sheep, Q333)
	var y := Animals.make(e["species"], e["pos"])
	y["kept"] = true
	y["owner"] = int(e.get("owner", 1))
	y["young"] = true
	y["fed"] = 0.6
	y["health"] = 80.0
	y["born_h"] = a.clock.hours
	y["need_h"] = a.clock.hours
	y["hp"] = float(y["hp"]) * 0.3
	var line := Cattle.on_born(y, e, mates)
	a.entities.add(y)
	if FishPonds.is_fish(e):
		e.erase("birth_h")
		a.feedback.emit(int(e.get("owner", 1)), "Young %s fry are growing in your pond." % Animals.name_of(e).to_lower())
		return
	a.feedback.emit(int(e.get("owner", 1)), ("A young %s was born in your pen." % Animals.name_of(e).to_lower()) if line == "" else line)


## Whether a kept fowl is fed and well enough to lay.
static func can_lay(e: Dictionary) -> bool:
	return not is_kept(e) or (not is_young(e) and float(e.get("fed", 0.0)) >= float(cfg().get("lay_fed", 0.3)) and float(e.get("health", 0.0)) >= 50.0)


# --- movement of kept animals (each frame, from Animals.step) ---------------------

## A kept animal's walk: it doesn't run from its keeper; a dog out of a pen
## follows its owner. Returns true when this step handled it.
static func step_move(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if not is_kept(e) or FishPonds.is_fish(e):
		return false   # a kept fish swims like a wild one (it can't leave its pond)
	var s := Animals.spec(e["species"])
	var walk := float(s["walk"]) * (0.6 if is_young(e) else 1.0)
	if is_dog(e) and Dogs.step_move(a, e, dt):
		return true   # follows, stays, growls or fights (Dogs)
	if HerdCalm.standing(a, e):
		e["state"] = "idle"
		return true   # hands on it: being milked or plucked
	if Leading.step_move(a, e, dt):
		return true   # led on its halter, or back to where it is tied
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
		if Dogs.on_duty(e):
			return true   # a hungry dog is off finding food (Dogs)
	return false


## The target panel's line for a kept animal.
static func describe(e: Dictionary, pid := -1) -> String:
	var s := "Fed %d%%, health %d%%" % [roundi(100.0 * float(e.get("fed", 0.0))), roundi(float(e.get("health", 0.0)))]
	if e["species"] == "wolf" and not is_dog(e):
		s += ", %d%% tame" % roundi(100.0 * float(e.get("tame", 0.0)))
	s += Cattle.describe(e)
	if is_dog(e):
		s += ", " + Dogs.describe(e)
	s += Leading.describe(pid, e)
	if float(e.get("milk_l", 0.0)) >= 0.05:
		s += ", %s of milk waiting" % Units.volume(float(e["milk_l"]))
	elif in_milk(a_hours(e), e):
		s += ", in milk"
	if float(e.get("loose_h", 0.0)) > 0.0:
		s += ". Not penned: it will run off"
	return s


# --- manure and pen ground (Q138) -----------------------------------------------

## The manure section of the husbandry numbers.
static func manure_cfg() -> Dictionary:
	return cfg().get("manure", {})


## Drop manure where the animal stands, once every manure_h[species] hours
## (at most two at once after a long absence; none while a pile of pile_cap
## already lies near).
static func _drop_manure(a: GameAuthority, e: Dictionary) -> void:
	var mc := manure_cfg()
	var every := float((mc.get("manure_h", {}) as Dictionary).get(e["species"], 0.0))
	if every <= 0.0:
		return
	if is_young(e):
		every *= 2.0
	var last := float(e.get("manure_h", a.clock.hours))
	if not e.has("manure_h"):
		e["manure_h"] = last
	var n := int(floor((a.clock.hours - last) / every))
	if n <= 0:
		return
	e["manure_h"] = last + float(n) * every
	var pos: Vector3 = e["pos"]
	var lying := 0
	for it in a.entities.near(pos, float(mc.get("pile_m", 3.0)), "item"):
		if str(it.get("item", "")) == "manure":
			lying += 1
	for i in mini(n, 2):
		if lying >= int(mc.get("pile_cap", 8)):
			return
		a._spawn_item(Quality.make_stack("manure", 1), pos + Vector3(0.15 * float(i), 0.0, 0.0))
		lying += 1


## The ground block an animal stands on.
static func ground_under(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x), floori(p.y - 0.05), floori(p.z))


## Grass or dirt under a kept animal gains dung an hour (capped).
static func _add_dung(a: GameAuthority, e: Dictionary, h: float) -> void:
	var b := ground_under(e["pos"])
	var w := a.world
	if not Farming.tillable(w.ground_block(b.x, b.y, b.z)):
		return
	var mc := manure_cfg()
	var add := float(mc.get("dung_per_h", 0.002)) * h * (0.5 if is_young(e) else 1.0)
	var now := minf(float(mc.get("dung_max", 0.4)), dung_at(a, b) + add)
	w.set_block_data(b, "dung", now, a.clock.hours)


## Dung built up in the ground block b by penned animals (0 when none).
static func dung_at(a: GameAuthority, b: Vector3i) -> float:
	var got := a.world.get_block_data(b, "dung")
	if got.is_empty():
		return 0.0
	return float(got[0])


# --- milk and wool (Q333) ---------------------------------------------------------

static func milk_cfg() -> Dictionary:
	return cfg().get("milk", {})


static func a_hours(e: Dictionary) -> float:
	return float(e.get("need_h", 0.0))


## Has this kept adult given birth recently enough to be in milk?
static func in_milk(hours: float, e: Dictionary) -> bool:
	var mc := milk_cfg()
	if not (mc.get("l_per_day", {}) as Dictionary).has(str(e.get("species", ""))) or is_young(e) or not e.has("birth_h"):
		return false
	return hours - float(e["birth_h"]) <= float(mc.get("after_birth_days", 90.0)) * 24.0


static func _make_milk(a: GameAuthority, e: Dictionary, h: float) -> void:
	if not in_milk(a.clock.hours, e):
		return
	var mc := milk_cfg()
	if float(e.get("fed", 0.0)) < float(mc.get("min_fed", 0.5)):
		return
	var per_h := float((mc["l_per_day"] as Dictionary)[e["species"]]) / 24.0
	e["milk_l"] = minf(max_milk(e), float(e.get("milk_l", 0.0)) + per_h * h)


## Does right-clicking this item at the target mean milking a kept animal?
static func wants_milk(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity" or not WaterContainers.holds_water(item) or HotStones.is_vessel_item(item):
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return e.get("type", "") == "animal" and is_kept(e) and not e.has("village") and (milk_cfg().get("l_per_day", {}) as Dictionary).has(str(e.get("species", ""))) \
		and not is_young(e)


## Milk up to `litres` of `e` into the vessel `st` (HandMilking). What went in.
static func take_milk(a: GameAuthority, pid: int, id: int, e: Dictionary, st: Dictionary, litres: float) -> float:
	var have := float(e.get("milk_l", 0.0))
	var had := Liquids.amount(st)
	var want := have if have - litres < 0.05 else minf(have, litres)   # the last drops come with the last squeeze
	var got := Liquids.add(st, "milk", want)
	Dairy.on_milked(st, had, got)   # fresh milk shares out the old milk's age (question 420)
	e["milk_l"] = have - got
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	return got


## The most milk it carries.
static func max_milk(e: Dictionary) -> float:
	var mc := milk_cfg()
	return float((mc.get("max_l_of", {}) as Dictionary).get(e["species"], mc.get("max_l", 2.0)))


static func wool_cfg(species: String) -> Dictionary:
	return (cfg().get("wool", {}) as Dictionary).get(species, {})


## Is a kept adult sheep's fleece loose enough to pluck now?
static func wool_ready(a: GameAuthority, e: Dictionary) -> bool:
	var wc := wool_cfg(str(e.get("species", "")))
	if wc.is_empty() or not is_kept(e) or is_young(e):
		return false
	if not (wc.get("seasons", []) as Array).has(Calendar.season(a.clock.hours)):
		return false
	return a.clock.hours - float(e.get("wool_h", e.get("born_h", a.clock.hours))) >= float(wc.get("regrow_days", 60.0)) * 24.0


# --- live animals carried or stored (Q139) ---------------------------------------

## Hours this live stack holds still before it struggles free (rolled per
## animal from when it was born).
static func struggle_h(st: Dictionary) -> float:
	var r: Array = (cfg().get("carried", {}) as Dictionary).get("struggle_h", [3.0, 6.0])
	var t := WorldGenerator.hash3(int(float(st.get("born_h", 0.0)) * 7.0), int(float(st.get("need_h", 0.0))), 3, SALT)
	return lerpf(float(r[0]), float(r[1]), t)


## Step a live stack's needs to now. Returns "" (still held), "free"
## (struggled loose), "dead", or "changed".
static func step_live_stack(hours_now: float, st: Dictionary) -> String:
	if not is_live_item(str(st.get("item", ""))):
		return ""
	if not st.has("need_h"):
		st["need_h"] = hours_now
		st["held_h"] = 0.0
		return "changed"
	var h := hours_now - float(st["need_h"])
	if h < 0.25:
		return ""
	var c := cfg()
	st["need_h"] = hours_now
	st["held_h"] = float(st.get("held_h", 0.0)) + h
	var lsp := str(live_of(str(st["item"])).get("species", ""))
	if str(Animals.spec(lsp).get("habitat", "")) == "water":
		# A fish out of the water lives only a few hours (FishPonds), and never runs off.
		return "dead" if float(st["held_h"]) >= float(FishPonds.cfg().get("dies_h", 3.0)) else "changed"
	var fed := maxf(0.0, float(st.get("fed", 0.6)) - float(c.get("hunger_per_h", 0.02)) * h)
	st["fed"] = fed
	# No water while carried: it loses health, twice as fast once hungry.
	st["health"] = maxf(0.0, float(st.get("health", 80.0)) - float(c.get("health_loss_h", 1.0)) * h * (2.0 if fed <= 0.0 else 1.0))
	if float(st["health"]) <= 0.0:
		return "dead"
	if float(st["held_h"]) >= struggle_h(st):
		return "free"
	return "changed"


## The animal of a live stack, at pos: a wild one running off, or a carcass.
static func _release(a: GameAuthority, st: Dictionary, pos: Vector3, dead: bool) -> void:
	var lv := live_of(str(st["item"]))
	var e := Animals.make(str(lv["species"]), pos)
	if FishPonds.is_fish(e) and a.world.get_block(floori(pos.x), floori(pos.y), floori(pos.z)) != VoxelDefs.WATER:
		dead = true   # a fish dropped on land dies there
	if bool(lv.get("young", false)):
		e["young"] = true
		e["hp"] = float(e["hp"]) * 0.3
	if st.has("bred"):
		e["bred"] = float(st["bred"])
	if dead:
		a.entities.add(Butchery.make(e))
		return
	Animals.scare(a, e, pos + Vector3(0.5, 0, 0.5), Animals.scare_hours(e))
	a.entities.add(e)


## Step every live animal a player carries (with curing).
static func step_carried(a: GameAuthority) -> void:
	for pid in a.players:
		var inv := a.inventory(pid)
		var addrs: Array = Inventory.addresses(inv)
		addrs.append("offhand:0")
		var changed := false
		for addr in addrs:
			if str(addr).begins_with("store:"):
				continue
			var st = Inventory.get_slot(inv, addr)
			if st == null:
				continue
			var r := step_live_stack(a.clock.hours, st)
			if r == "":
				continue
			changed = true
			if r == "free" or r == "dead":
				var nm := ItemDefs.item_name(st["item"]).to_lower()
				var pos: Vector3 = a.players[pid]["pos"]
				Inventory.remove(inv, addr, 1)
				_release(a, st, pos + Vector3(0.8, 0.0, 0.0), r == "dead")
				var fish_died := r == "dead" and FishPonds.is_fish({"species": str(live_of(str(st["item"])).get("species", ""))})
				a.feedback.emit(pid, ("The %s struggles free and runs off: let a carried animal out in a pen within a few hours." % nm) if r == "free" \
					else ("The %s died out of the water: let a live fish go into a pond within a few hours." % nm) if fish_died \
					else "The %s died while you carried it: it had no water and too little food." % nm)
		if changed:
			a.inventory_changed.emit(pid)


## Step live animals left in placed storage: they struggle out too.
static func step_stored(a: GameAuthority, e: Dictionary) -> bool:
	var items: Array = Storage.contents(e)
	var changed := false
	for i in items.size():
		var st = items[i]
		if st == null:
			continue
		var r := step_live_stack(a.clock.hours, st)
		if r == "":
			continue
		changed = true
		if r == "free" or r == "dead":
			items[i] = null
			_release(a, st, (e["pos"] as Vector3) + Vector3(0.8, 0.0, 0.0), r == "dead")
	return changed


## A live item lying on the ground wriggles free at once.
static func step_dropped(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if not is_live_item(str(e.get("item", ""))):
		return false
	var st := GameAuthority.entity_stack(e)
	a.entities.remove(id)
	_release(a, st, e["pos"], false)
	return true


# --- right click (RmbTable) ----------------------------------------------


static func rmb_milk() -> RmbRow:
	# Milking itself goes by request_farm_work (HandMilking).
	return RmbRow.make("animal.milk",
		func(c: RmbClick) -> bool: return Husbandry.wants_milk(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return c.a._fail(c.pid, "Hold right click to squeeze, let go at the mark, then go on.")).at(RmbRow.ANY_ENTITY).sent()


static func rmb_feed() -> RmbRow:
	return RmbRow.make("animal.feed",
		func(c: RmbClick) -> bool: return Husbandry.wants_feed(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Husbandry.feed(c.a, c.pid, c.id, c.e, c.addr)).at(RmbRow.ANY_ENTITY).sent_when(func(c: RmbClick) -> bool: return Husbandry.wants_feed(c.a, c.item, c.target))


static func rmb_let_out() -> RmbRow:
	return RmbRow.make("animal.let_out",
		func(c: RmbClick) -> bool: return Husbandry.is_live_item(c.item),
		func(c: RmbClick) -> Dictionary: return Husbandry.let_out(c.a, c.pid, c.addr, c.target)).sent()
