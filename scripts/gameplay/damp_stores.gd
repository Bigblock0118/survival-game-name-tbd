class_name DampStores
extends RefCounted
## Damp and dry stores (Kyle, question 4301 (a), 2026-12-24; first draft).
## A place food is stored in is damp or not: a cellar, a cave, a store room
## sunk at least damp_depth_m into the ground and a pit lined with anything
## but bark are damp, and storage under open sky is damp while it rains.
## A container that keeps_dry (a lidded jar, a pitch-sealed bark box, the
## raised cache) keeps its food dry anywhere.
## In a damp place the foods in "moulds" (dried and smoked food, grain,
## flour, meal, nuts, bread) spoil moulds_mult faster, and the foods in
## "keeps" (roots, cheese, fresh meat) keep_mult as fast: they don't dry out.
## Numbers and lists in data/survival.json "spoilage" "damp".


static func cfg() -> Dictionary:
	return Spoilage.cfg()["damp"]


## Does this container keep its food dry wherever it stands?
static func keeps_dry(e: Dictionary) -> bool:
	if Storage.is_pit(e):
		return false
	var st: Dictionary = e["item"]
	var c := Storage.cdef(st["item"])
	if bool(c.get("keeps_dry", false)):
		return true
	return bool(st.get("sealed", false)) and bool(c.get("sealed_keeps_dry", false))


## Is placed storage `e` damp before the rain? `room` is StoreRooms.at's
## answer for its spot, `cave` the cave's pull there.
static func damp_place(e: Dictionary, room: Dictionary, cave: float) -> bool:
	if keeps_dry(e):
		return false
	if Storage.is_pit(e):
		return not bool(GameData.item(e["pit"])["pit_lining"].get("dry", false))
	var kind := str(room.get("kind", ""))
	if kind == "cellar" or cave > 0.0:
		return true
	return kind == "store" and float(room.get("depth", 0.0)) >= float(cfg()["damp_depth_m"])


## How much faster this food spoils for being damp (1 if dry, or a food damp doesn't touch).
static func mult(item_id: String, damp: bool) -> float:
	if not damp:
		return 1.0
	var c := cfg()
	if (c["moulds"] as Array).has(item_id):
		return float(c["moulds_mult"])
	if (c["keeps"] as Array).has(item_id):
		return float(c["keep_mult"])
	return 1.0


## Is it raining on storage open to the sky at game hour t?
static func rained_on(open_sky: bool, where: Dictionary, t: float) -> bool:
	return open_sky and Weather.precip(t, where) >= float(cfg()["rain_min"])


## One line for the target box, or "".
static func line(damp: bool, raining: bool) -> String:
	if raining:
		return "Rain is getting in: dried food, grain, flour and nuts go mouldy faster while it's wet."
	if damp:
		return "Damp: dried food, grain, flour and nuts go mouldy faster here; roots, cheese and fresh meat keep a little better."
	return ""
