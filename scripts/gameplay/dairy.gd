class_name Dairy
extends RefCounted
## Milk souring into curds and cheese (Block, question 420 (a): milk sours
## over a day or two into soured milk, and curds and cheese are the way to
## keep it; first draft, questions 2050 to 2059). Static helpers, called from
## the authority's curing pass, the boiling loops and request_place.
##
## Broth uses the same temperature-dependent keeping pass (Block, Q450).
## A liquid with a "dairy" block in data/survival.json hydration "liquids"
## ages in the stack's "dairy_h": game hours counted at the spoilage
## reference temperature (Spoilage.temp_mult, so warmth speeds it and cold
## slows it, and frozen milk all but stops). At "turns_h" it turns into
## "turns_into": milk into soured milk, soured milk, curds and whey or whey
## into milk gone off. Souring is the milk's own bacteria, so a lid doesn't
## stop it (unlike mead's souring, which needs the air); the cool of a pit,
## a cellar or a cave does (Block's rule: food keeps by temperature and
## where it is stored).
##
## Heated to the boil (in a pot on a fire or with hot stones; the boiling
## loops call `on_heated` through UnsafeWater.on_boil) fresh milk starts its
## age again, and soured milk splits into "curdles_into" (curds and whey).
## A cloth or a grass basket (the juicing strainers) right-clicked onto a
## set-down vessel, or a pot on a fire, holding curds and whey strains it:
## "strains" gives `per_l` fresh curds a litre (times the strainer's share)
## and leaves `whey_share` of the litres as whey. Curds press into young
## cheese (recipe young_cheese), which ages into hard cheese on a drying
## rack or smokes beside a fire (items.json dries_into, smokes_into).

const AGE_KEY := "dairy_h"


static func def_of(kind: String) -> Dictionary:
	return (Liquids.defs().get(kind, {}) as Dictionary).get("dairy", {})


## Does this container hold a liquid that ages (milk, whey or broth)?
static func ages(st: Dictionary) -> bool:
	var k := Liquids.kind(st)
	return k != "" and float(def_of(k).get("turns_h", 0.0)) > 0.0


## How far the liquid has gone toward turning, 0..1.
static func share(st: Dictionary) -> float:
	var d := def_of(Liquids.kind(st))
	var lim := float(d.get("turns_h", 0.0))
	if lim <= 0.0:
		return 0.0
	return clampf(float(st.get(AGE_KEY, 0.0)) / lim, 0.0, 1.0)


## Age one container by `hours` at spoilage rate `mult`. Returns true when
## its liquid turned into the next kind.
static func advance(st: Dictionary, hours: float, mult: float) -> bool:
	if hours <= 0.0 or not ages(st):
		return false
	var d := def_of(Liquids.kind(st))
	var age := float(st.get(AGE_KEY, 0.0)) + hours * mult
	if age < float(d["turns_h"]):
		st[AGE_KEY] = age
		return false
	_turn(st, str(d["turns_into"]))
	return true


## The liquid becomes `into`, same litres, starting its own age at 0.
static func _turn(st: Dictionary, into: String) -> void:
	var l := Liquids.amount(st)
	var unsafe := bool(st.get("unsafe", false))
	Liquids.empty(st)
	Liquids.add(st, into, l)
	if unsafe:
		st["unsafe"] = true


## Step `stacks` by `hours` ending at `now_h`, feeling `air_c.call(t)` °C.
## Returns true when any liquid turned or its visible keeping tag changed.
static func _step(stacks: Array, hours: float, now_h: float, air_c: Callable) -> bool:
	var slices := maxi(1, ceili(hours / Spoilage.STEP_H))
	var dt := hours / slices
	var turned := false
	var tags := []
	for st in stacks:
		tags.append(tag(st))
	for i in slices:
		var m := Spoilage.temp_mult(float(air_c.call(now_h - hours + (i + 0.5) * dt)))
		for st in stacks:
			if advance(st, dt, m):
				turned = true
	if turned:
		return true
	for i in stacks.size():
		if tag(stacks[i]) != tags[i]:
			return true
	return false


## Milk, soured milk and whey in carried containers, set-down vessels, pots
## on fires and placed storage (from the authority's curing pass).
static func step_all(a: GameAuthority, hours: float, placed := true) -> void:
	if hours <= 0.0:
		return
	var now := a.clock.hours
	for pid in a.players:
		var held := []
		for st in CarriedStacks.all(a.inventory(pid)):
			if FoodLiquids.cool(a, st, a.players[pid]["pos"], hours, pid):
				a.inventory_changed.emit(pid)
			if ages(st):
				held.append(st)
		if held.is_empty():
			continue
		var lat := Climate.latitude_at(a.world, a.players[pid]["pos"])   # the air where the carrier is
		var cool := Climate.cool_at(a.world, a.players[pid]["pos"])
		var warm := PlayerSurvival.warmth_c(a, pid)
		var kinds := _kinds(held)
		if _step(held, hours, now, func(t: float) -> float: return Survival.air_c(t, lat, cool) + warm):
			a.inventory_changed.emit(pid)
			var line := _turned_text(kinds, held)
			if line != "":
				a.feedback.emit(pid, line)
	if placed:
		for v in a.entities.typed("vessel"):
			if Liquids.kind(v["stack"]) == FoodLiquids.BROTH and HotStones.boiling(v):
				continue   # already boiling; do not age the broth
			if FoodLiquids.cool(a, v["stack"], v["pos"], hours) or ages(v["stack"]) and step_at(a, [v["stack"]], v["pos"], hours, now):
				a.entities.changed(int(v["id"]))
	for f in a.entities.typed("fire"):
		if f.has("pot") and Liquids.kind(f["pot"]["stack"]) == FoodLiquids.BROTH and Boiling.boiling(f) and str(f["stage"]) in Fires.WORKING:
			continue   # still at the boil
		if f.has("pot") and (FoodLiquids.cool(a, f["pot"]["stack"], f["pos"], hours) or ages(f["pot"]["stack"]) and step_at(a, [f["pot"]["stack"]], f["pos"], hours, now)):
			a.entities.changed(int(f["id"]))
	if placed:
		for e in a.entities.typed("storage"):
			var inside := []
			for st in Storage.contents(e):
				if st is Dictionary and FoodLiquids.cool(a, st, e["pos"], hours):
					a.entities.changed(int(e["id"]))
				if st is Dictionary and ages(st):
					inside.append(st)
			if inside.is_empty():
				continue
			if step_stored(a, e, inside, hours, now):
				a.entities.changed(int(e["id"]))


static func step_stored(a: GameAuthority, e: Dictionary, inside: Array, hours: float, now: float) -> bool:
	var place := Storage.keep_place(a, e)
	return _step(inside, hours, now, func(t: float) -> float: return Storage.keep_air_c(place, t))


## A set-down container at `pos`: the air there plus any fire's warmth.
static func step_at(a: GameAuthority, stacks: Array, pos: Vector3, hours: float, now: float) -> bool:
	var lat := Climate.latitude_at(a.world, pos)
	var cool := Climate.cool_at(a.world, pos)
	var warm := Fires.warmth_near(a.entities, pos)
	return _step(stacks, hours, now, func(t: float) -> float: return Survival.air_c(t, lat, cool) + warm)


static func _kinds(stacks: Array) -> Array:
	var out := []
	for st in stacks:
		out.append(Liquids.kind(st))
	return out


static func _turned_text(before: Array, stacks: Array) -> String:
	for i in stacks.size():
		var now_kind := Liquids.kind(stacks[i])
		if now_kind == before[i]:
			continue
		if now_kind == "soured_milk":
			return "The milk you carry has soured and thickened. Warm it to the boil and it splits into curds and whey."
		return "The %s you carry has gone off: pour it out." % Liquids.name_of({"water_l": 1.0, "liquid": before[i]})
	return ""


## A short note for a container's line: how its contents are keeping.
static func tag(st: Dictionary) -> String:
	if not ages(st):
		return ""
	var s := share(st)
	if Liquids.kind(st) == "milk":
		return " (fresh)" if s < 0.5 else " (turning sour)"
	if Liquids.kind(st) == FoodLiquids.BROTH:
		return " (fresh)" if s < 0.75 else " (turning sour: boil again soon)"
	if s >= 0.75:
		return " (going off)"
	return ""


# --- heating ----------------------------------------------------------------------------

## Container stack `st` has come to the boil (UnsafeWater.on_boil, from the
## three boiling loops): milk starts its age again, soured milk curdles.
static func on_heated(st: Dictionary) -> void:
	var k := Liquids.kind(st)
	if k == "":
		return
	var d := def_of(k)
	if d.has("curdles_into"):
		_turn(st, str(d["curdles_into"]))
	elif bool(d.get("heat_resets", false)):
		st.erase(AGE_KEY)


# --- straining --------------------------------------------------------------------------

## The liquid stack of a vessel or of a fire's pot, or {} for anything else.
static func liquid_of(e: Dictionary) -> Dictionary:
	if e.get("type", "") == "vessel":
		return e["stack"]
	if e.get("type", "") == "fire" and e.has("pot"):
		return e["pot"]["stack"]
	return {}


static func strains_of(st: Dictionary) -> Dictionary:
	return def_of(Liquids.kind(st)).get("strains", {})


## Right-clicking `item` onto entity `e`: strain curds out of it? (A strainer
## onto a vessel or a pot holding a liquid that strains.)
static func wants(item: String, e: Dictionary) -> bool:
	if not Juicing.strainers().has(item):
		return false
	var st := liquid_of(e)
	return not st.is_empty() and not strains_of(st).is_empty()


## Why straining would be refused, or "".
static func refuse(e: Dictionary) -> String:
	var st := liquid_of(e)
	if JarLids.has_lid(st):
		return JarLids.refuse(st)
	if e.get("type", "") == "fire" and Boiling.boiling(e):
		return "Let it come off the boil first: lift the pot off or let the fire die down."
	if e.get("type", "") == "vessel" and HotStones.boiling(e):
		return "Let it come off the boil first."
	return ""


static func curds_for(st: Dictionary, strainer: String) -> int:
	var s := strains_of(st)
	return floori(Liquids.amount(st) * float(s.get("per_l", 0.0)) * float(Juicing.strainers().get(strainer, 0.0)) + 0.0001)


## Strain the curds out with the strainer in hand: curds to the inventory
## (dropped at the feet when there's no room), whey left behind.
static func strain(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var held = Inventory.get_slot(a.inventory(pid), addr)
	if held == null:
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var why := refuse(e)
	if why != "":
		return a._fail(pid, why)
	var strainer := str(held["item"])
	var st := liquid_of(e)
	var s := strains_of(st)
	var n := curds_for(st, strainer)
	if n < 1:
		return a._fail(pid, "Too little to strain: it takes about %s for a handful of curds." % Units.volume(1.0 / maxf(0.01, float(s["per_l"]) * float(Juicing.strainers()[strainer]))))
	var l := Liquids.amount(st)
	var whey_l := l * float(s.get("whey_share", 0.85))
	Liquids.empty(st)
	Liquids.add(st, str(s["whey"]), whey_l)
	Panning.give_or_drop(a, pid, str(s["item"]), n, a.players[pid]["pos"])
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You strain the curds through your %s: %d handful%s of fresh curds, and %s of whey left behind. Press four curds into a cheese." % [
		ItemDefs.item_name(strainer).to_lower(), n, "" if n == 1 else "s", Units.volume(whey_l)])
	return {"ok": true, "action": "strain_curds", "id": id, "curds": n, "whey_l": whey_l}


# --- milking ----------------------------------------------------------------------------

## Fresh milk (`got` litres) went into a container that held `had` litres of
## milk: the old milk's age is shared out over the whole.
static func on_milked(st: Dictionary, had: float, got: float) -> void:
	if not st.has(AGE_KEY) or got <= 0.0:
		return
	st[AGE_KEY] = float(st[AGE_KEY]) * had / maxf(had + got, 0.0001)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_fire() -> RmbRow:
	# Curds strained out of the pot (question 420).
	return RmbRow.make("dairy.pot",
		func(c: RmbClick) -> bool: return Dairy.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Dairy.strain(c.a, c.pid, c.id, c.e, c.addr)).at("fire")


static func rmb_vessel() -> RmbRow:
	# Curds strained out of curdled milk (question 420).
	return RmbRow.make("dairy.strain",
		func(c: RmbClick) -> bool: return Dairy.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Dairy.strain(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
