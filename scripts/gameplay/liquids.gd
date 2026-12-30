class_name Liquids
extends RefCounted
## Liquids in containers (water carriers, asked for by Block, 2026-12-17).
## Static helpers, called through GameAuthority. A container is a stack with
## holds_water_l on its item. Its "water_l" is the litres it holds of any
## liquid (the key keeps its old name so saves still load), and "liquid"
## names the kind from data/survival.json hydration "liquids"; no key means
## water. Pond water is water with "unsafe"; honey water fermenting into
## mead is water with Bees' "brew_*" keys, which kind() reports as "mead".
##
## Pouring (decided by Block: carriers, trough and pouring):
##   right-click a set-down vessel (tub, bucket, trough, pit liner) with a
##   container: pour into it if yours holds something and it has room,
##   otherwise draw from it into yours;
##   Shift+right-click a set-down vessel: always draw from it;
##   Shift+right-click anywhere else: pour your container out on the ground.
## Two different liquids never mix: empty one first.

const WATER := "water"
const MEAD := "mead"
const BREW_KEYS := ["brew_h", "brew_kcal", "brew_combs"]
## Stack keys that hold an amount of something dissolved in the liquid and
## split with it when it is poured: birch sap's syrup content (SapTaps) and
## the food boiled out into broth (FoodLiquids) and brine's salt (Salt).
const SHARED_KEYS := ["sugar_l", "broth_kcal", "salt_g"]
## Stack keys that hold the game hour a liquid was made, mixed by litres when
## it is poured: birch sap (SapTaps) and pressed juice (Juicing) ferment by it.
const AGE_KEYS := ["sap_h", "juice_h"]


static func defs() -> Dictionary:
	return GameData.survival_cfg("hydration").get("liquids", {})


static func amount(st: Dictionary) -> float:
	return float(st.get("water_l", 0.0))


static func capacity(st: Dictionary) -> float:
	return WaterContainers.capacity(str(st.get("item", "")))


static func room(st: Dictionary) -> float:
	return maxf(0.0, capacity(st) - amount(st))


## The kind of liquid in a container, or "" when it's empty.
static func kind(st: Dictionary) -> String:
	if amount(st) <= 0.0001:
		return ""
	if st.has("brew_h") and st.get("liquid") != "meadwort":
		return MEAD
	return str(st.get("liquid", WATER))


## What the liquid is called ("water", "pond water (boil it)", ...).
static func name_of(st: Dictionary) -> String:
	var k := kind(st)
	if k == "":
		return "nothing"
	if k == WATER and bool(st.get("unsafe", false)):
		return "pond water (boil it)"
	var nm := str((defs().get(k, {}) as Dictionary).get("name", k.replace("_", " ")))
	if bool(st.get("unsafe", false)):
		return nm + " (raw: boil it)"   # raw elderberry juice (Juicing)
	return nm


static func drinkable(st: Dictionary) -> bool:
	var k := kind(st)
	return k != "" and bool((defs().get(k, {}) as Dictionary).get("drink", true))


## Can liquid from `from` go into `to`? Into an empty container, yes; into
## one holding the same kind, yes, except a brew (each brew keeps its own
## honey and start time).
static func can_mix(from: Dictionary, to: Dictionary) -> bool:
	var into := kind(to)
	if into == "":
		return true
	var k := kind(from)
	return k == into and k not in [MEAD, "meadwort"]


## Forget what a container held once it's empty.
static func empty(st: Dictionary) -> void:
	st.erase("water_l")
	st.erase("liquid")
	st.erase("unsafe")
	for k in SHARED_KEYS:
		st.erase(k)
	for k in AGE_KEYS:
		st.erase(k)   # when the sap was drawn or the juice pressed (they ferment by it)
	st.erase(Souring.AIR_KEY)   # hours open to the air (Souring)
	st.erase("fat_cool_h")
	st.erase(Dairy.AGE_KEY)   # how far milk has gone toward souring (Dairy)
	for k in BREW_KEYS:
		st.erase(k)


## Add `litres` of `liquid_kind` to a container (sap from a spout, for
## example). Returns the litres that went in (0 if it holds something else).
static func add(st: Dictionary, liquid_kind: String, litres: float) -> float:
	var k := kind(st)
	if k != "" and k != liquid_kind:
		return 0.0
	var moved := minf(litres, room(st))
	if moved <= 0.0:
		return 0.0
	st["water_l"] = amount(st) + moved
	if liquid_kind == WATER:
		st.erase("liquid")
	else:
		st["liquid"] = liquid_kind
	return moved


## Move up to `litres` (all that fits when negative) from one container into
## another. Returns the litres moved; 0 when they can't mix or there's no room.
static func transfer(from: Dictionary, to: Dictionary, litres: float = -1.0) -> float:
	if amount(from) <= 0.0001 or not can_mix(from, to):
		return 0.0
	var want := amount(from) if litres < 0.0 else minf(litres, amount(from))
	var moved := minf(want, room(to))
	if moved <= 0.0001:
		return 0.0
	var was_empty := kind(to) == ""
	var k := kind(from)
	if was_empty and k in [MEAD, "meadwort"]:
		# The brew's honey goes along: brew_kcal is per full container
		# (Bees.sip_extra), so keep its strength per litre.
		var per_l := float(from.get("brew_kcal", 0.0)) / maxf(capacity(from), 0.001)
		to["brew_h"] = from["brew_h"]
		to["brew_combs"] = float(from.get("brew_combs", 0.0))
		to["brew_kcal"] = per_l * capacity(to)
	if k != WATER and k != MEAD:
		to["liquid"] = k
	if bool(from.get("unsafe", false)):
		to["unsafe"] = true
	for age in AGE_KEYS:   # sap's or juice's age goes along, mixed by litres (SapTaps, Juicing)
		if from.has(age):
			var had := amount(to) if not was_empty else 0.0
			to[age] = (float(to.get(age, from[age])) * had + float(from[age]) * moved) / maxf(had + moved, 0.0001)
	# Hours open to the air (Souring) and milk's age (Dairy), mixed by litres; none counts as 0.
	for hk in [Souring.AIR_KEY, Dairy.AGE_KEY, "fat_cool_h"]:
		if from.has(hk) or to.has(hk):
			var had_l := amount(to) if not was_empty else 0.0
			var mixed := (float(to.get(hk, 0.0)) * had_l + float(from.get(hk, 0.0)) * moved) / maxf(had_l + moved, 0.0001)
			if mixed > 0.0:
				to[hk] = mixed
	for key in SHARED_KEYS:   # what's dissolved in it goes along, by share
		if not from.has(key):
			continue
		var part := float(from[key]) * moved / amount(from)
		var base := 0.0
		if key == "sugar_l" and kind(to) != "":
			base = amount(to)   # sap from elsewhere: count it as fresh
		to[key] = float(to.get(key, base)) + part
		from[key] = float(from[key]) - part
	to["water_l"] = amount(to) + moved
	from["water_l"] = amount(from) - moved
	if amount(from) <= 0.0001:
		empty(from)
	return moved


# --- right-clicks (from GameAuthority.request_place) -------------------------

## Right-click a set-down vessel with a container: pour in, or draw out
## (Shift, or when yours is empty or it is full).
static func use_on_vessel(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String, draw: bool) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not WaterContainers.holds_water(str(st["item"])):
		return a._fail(pid, "")
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	if JarLids.has_lid(st):
		return a._fail(pid, JarLids.refuse(st))
	var vs: Dictionary = v["stack"]
	if not draw and BerryMead.wants(st, vs):
		return BerryMead.sweeten(a, pid, id, v, st)   # honey into berry juice (Q1463)
	if not draw and Bees.honey_brewable(st, vs):
		return Bees.pour_honey(a, pid, id, v, st)   # honey into a full container of water starts mead (Q1332)
	if not draw and (amount(st) <= 0.0001 or room(vs) <= 0.0001):
		draw = true
	var from: Dictionary = vs if draw else st
	var to: Dictionary = st if draw else vs
	var what := ItemDefs.item_name(str(vs["item"])).to_lower()
	if amount(from) <= 0.0001:
		return a._fail(pid, ("The %s is empty." % what) if draw else "Yours is empty: fill it at water first.")
	if draw and not SoakingJars.tanning(v).is_empty():
		return a._fail(pid, "There are hides in the %s: lift them out first." % what)
	if draw and not (v.get("food", []) as Array).is_empty():
		return a._fail(pid, "There's food in the %s: take it out first." % what)
	if draw and not (v.get("stones", []) as Array).is_empty():
		return a._fail(pid, "Take the stones out of the %s first." % what)
	if room(to) <= 0.0001:
		return a._fail(pid, "Yours is full." if draw else "The %s is full." % what)
	if not can_mix(from, to):
		return a._fail(pid, "That holds %s and this holds %s: empty one first (Shift+right-click)." % [name_of(to), name_of(from)])
	var liquid := name_of(from)
	var moved := transfer(from, to)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	if draw:
		a.feedback.emit(pid, "You draw %s of %s from the %s (%s left in it)." % [Units.volume(moved), liquid, what, Units.volume(amount(vs))])
		return {"ok": true, "action": "draw", "id": id, "moved_l": moved, "position": v["pos"]}
	a.feedback.emit(pid, "You pour in %s (%s)." % [Units.volume(moved), WaterContainers.level_text(vs)])
	return {"ok": true, "action": "pour", "id": id, "moved_l": moved, "water_l": amount(vs), "position": v["pos"]}


## Shift+right-click with a container anywhere but a vessel: pour it out.
static func pour_out(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not WaterContainers.holds_water(str(st["item"])):
		return a._fail(pid, "")
	if amount(st) <= 0.0001:
		return a._fail(pid, "It's already empty.")
	if JarLids.has_lid(st):
		return a._fail(pid, JarLids.refuse(st))
	var liquid := name_of(st)
	var l := amount(st)
	empty(st)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You pour out %s of %s." % [Units.volume(l), liquid])
	return {"ok": true, "action": "pour_out", "moved_l": l, "position": a.players[pid]["pos"]}


## E on a set-down vessel that can't be lifted full (the log trough).
static func too_heavy(st: Dictionary) -> bool:
	return not bool(GameData.item(str(st.get("item", ""))).get("lift_full", true)) and amount(st) > 0.05


## A sip of a liquid with food in it (liquids "kcal_per_l", such as birch
## sap): add its energy. Returns a line to show, or "".
static func sip_kcal(a: GameAuthority, v: Dictionary, st: Dictionary, sip: float) -> String:
	var d: Dictionary = defs().get(kind(st), {})
	var kcal := float(d.get("kcal_per_l", 0.0)) * sip
	if st.has("broth_kcal") and amount(st) > 0.0001:
		# Broth (FoodLiquids): the food boiled out into it, shared by litres.
		var part := float(st["broth_kcal"]) * minf(1.0, sip / amount(st))
		st["broth_kcal"] = float(st["broth_kcal"]) - part
		kcal += part
	if kcal <= 0.0 or a == null:
		return ""
	v["kcal"] = minf(float(Survival.cfg("nutrition")["max_kcal"]), float(v["kcal"]) + kcal)
	return "%s: %s (%+d kcal)." % [name_of(st).capitalize(), str(d.get("taste", "faintly sweet")), roundi(kcal)]


## The curing pass visits each placed stack once. Plain water and dry goods
## have no liquid timers. Mead can be recorded by brew_h without a kind.
static func step_placed(a: GameAuthority, hours: float) -> void:
	var now := a.clock.hours
	for v in a.entities.typed("vessel"):
		var st: Dictionary = v["stack"]
		if not st.has("liquid") and not st.has("brew_h"):
			continue
		var changed := Souring.step(st, hours, now)
		if hours > 0.0 and not (kind(st) == FoodLiquids.BROTH and HotStones.boiling(v)):
			if FoodLiquids.cool(a, st, v["pos"], hours) or (Dairy.ages(st) and Dairy.step_at(a, [st], v["pos"], hours, now)):
				changed = true
		if _ferment_and_drain(st, now) or changed:
			a.entities.changed(int(v["id"]))
	for e in a.entities.typed("storage"):
		var aging := []
		var changed := false
		for st in Storage.contents(e):
			if not st is Dictionary or (not st.has("liquid") and not st.has("brew_h")):
				continue
			if Souring.step(st, hours, now):
				changed = true
			if hours > 0.0:
				if FoodLiquids.cool(a, st, e["pos"], hours):
					changed = true
				if Dairy.ages(st):
					aging.append(st)
					continue
			if _ferment_and_drain(st, now):
				changed = true
		if not aging.is_empty():
			if Dairy.step_stored(a, e, aging, hours, now):
				changed = true
			for st in aging:
				if _ferment_and_drain(st, now):
					changed = true
		if changed:
			a.entities.changed(int(e["id"]))


## Do not short circuit: the next system reads what the previous one left.
static func _ferment_and_drain(st: Dictionary, now: float) -> bool:
	var sap := SapTaps.ferment(st, now)
	var juice := Juicing.ferment(st, now)
	return BeeNests.drain(st, now) or juice or sap


# --- right click (RmbTable) ----------------------------------------------


static func rmb_vessel() -> RmbRow:
	return RmbRow.make("vessel.pour",
		func(c: RmbClick) -> bool: return WaterContainers.holds_water(c.item),
		func(c: RmbClick) -> Dictionary: return Liquids.use_on_vessel(c.a, c.pid, c.id, c.e, c.addr, c.lay())).at("vessel")


static func rmb_pour_out() -> RmbRow:
	# Shift+right-click pours it out.
	return RmbRow.make("water.pour_out",
		func(c: RmbClick) -> bool: return WaterContainers.holds_water(c.item) and c.lay() and c.kind != "water",
		func(c: RmbClick) -> Dictionary: return Liquids.pour_out(c.a, c.pid, c.addr))
