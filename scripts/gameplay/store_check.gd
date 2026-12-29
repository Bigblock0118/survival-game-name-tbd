class_name StoreCheck
extends RefCounted
## Judging the stores before winter (the first winter plan, step 3; Block,
## 2026-12-28): how long food in a placed store has left where it is now.
## I on a store says it as a thought, and hovering food in an open store adds
## a line to its details. It reads the store's warmth, damp and snow as
## Storage.step does, averaged over a day so night and noon read the same;
## a passing shower is left out. Read-only, on host and clients alike.

const SAMPLES := 12


## How fast food `st` spoils in store `e` over the day from now (1 = at the
## reference temperature, as data/items.json counts keeps_h).
static func rate(a: GameAuthority, e: Dictionary, st: Dictionary) -> float:
	var place := Storage.keep_place(a, e)
	var snowy := float(place.get("snow_kg", 0.0)) > 0.0
	var m := 0.0
	for i in SAMPLES:
		var air := Storage.open_air_c(place, a.clock.hours + (i + 0.5) * 24.0 / SAMPLES)
		m += Spoilage.temp_mult(ColdStores.chill_c(air) if snowy else air)
	var wet := bool(place["damp"]) or (snowy and not DampStores.keeps_dry(e))
	var wash := LimeWash.spoil_mult(a.world, e["pos"]) if a.world != null else 1.0
	return m / SAMPLES * Storage.spoil_mult(e) * wash * DampStores.mult(str(st["item"]), wet) \
		* Pickling.stack_mult(st) * Salting.stack_mult(st)


## Game hours until `st` starts to spoil in `e`, or, once spoiling, until it
## has rotted. -1 for what doesn't spoil (or ripens instead).
static func hours_left(a: GameAuthority, e: Dictionary, st: Dictionary) -> float:
	var item := str(st.get("item", ""))
	if not Spoilage.perishable(item) or Spoilage.ripens(item):
		return -1.0
	var d := Spoilage.def_of(item)
	var f := Spoilage.frac(st)
	var need := (1.0 - f) * float(d["keeps_h"]) if f < 1.0 else (2.0 - f) * float(d["rots_h"])
	return need / maxf(0.0001, rate(a, e, st))


## "40 days", "30 hours" or "more than a year".
static func span(h: float) -> String:
	if h > Calendar.year_days() * 24.0:
		return "more than a year"
	if h >= 48.0:
		return "%d days" % roundi(h / 24.0)
	var n := maxi(1, ceili(h))
	return "1 hour" if n == 1 else "%d hours" % n


static func _when(h: float) -> String:
	return span(h) if h > Calendar.year_days() * 24.0 else "about " + span(h)


## The details line for food `st` hovered in store `e` ("" if it doesn't spoil).
static func line(a: GameAuthority, e: Dictionary, st: Dictionary) -> String:
	var h := hours_left(a, e, st)
	if h < 0.0:
		return ""
	var what := "completely spoiled" if Spoilage.is_spoiling(st) else "starts to spoil"
	return "Here: %s in %s." % [what, _when(h)]


## Every stack of food in the store, down into baskets and jars kept in it.
static func _food(stacks: Array, out: Array) -> Array:
	for st: Variant in stacks:
		if st == null:
			continue
		if Spoilage.perishable(st["item"]) and not Spoilage.ripens(st["item"]):
			out.append(st)
		_food(st.get("contents", []), out)
	return out


## Is there food in store `e`? Cheap, for the crosshair box.
static func has_food(e: Dictionary) -> bool:
	return not _food(Storage.contents(e), []).is_empty()


## What the character makes of a store on I: the food that goes first, and the
## one that lasts longest if it is another kind. "" with no food in it, or
## when `target` is not a placed store.
static func thought(a: GameAuthority, target: Dictionary) -> String:
	if str(target.get("kind", "")) != "entity":
		return ""
	var e := a.entities.get_entity(int(target["id"]))
	if str(e.get("type", "")) != "storage":
		return ""
	var first := {}
	var last := {}
	var first_h := INF
	var last_h := -1.0
	for st: Dictionary in _food(Storage.contents(e), []):
		var h := hours_left(a, e, st)
		if h < first_h:
			first_h = h
			first = st
		if h > last_h:
			last_h = h
			last = st
	if first.is_empty():
		return ""
	var name := ItemDefs.item_name(str(first["item"])).to_lower()
	var out := ""
	if Spoilage.is_spoiling(first):
		out = "Left here, the spoiling %s will be rotten in %s." % [name, _when(first_h)]
	else:
		out = "Left here, the %s will start to turn in %s." % [name, _when(first_h)]
	if str(last["item"]) != str(first["item"]) and not Spoilage.is_spoiling(last):
		out += " The %s should keep %s." % [ItemDefs.item_name(str(last["item"])).to_lower(), _when(last_h)]
	return out
