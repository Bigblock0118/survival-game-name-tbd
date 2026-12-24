class_name SaltPans
extends RefCounted
## The sun drying brine in a salt pan set down out in the open (asked for by
## Kyle, 2026-12-24, question 4701; numbers in data/survival.json hydration
## liquids "brine": sun_l_per_h, sun_from_c).
##
## A salt pan (an item with `sun_dries`) lying on the ground full of brine,
## with nothing roofing it over, loses sun_l_per_h litres a game hour while
## the air is at least sun_from_c, times the drying share of the weather
## there (Weather.dry_share: rain stops it, wind and summer heat speed it).
## In the north that is slow: a full pan of sea water takes days of summer.
## When the last water is gone the salt is left as portions of salt beside
## the pan, as boiling leaves it in a pot (Salt.boil_down). Runs each curing
## pass (GameAuthority._cure_pass) over pans near players only.

const NEAR_M := 96.0


static func sun_dries(st: Variant) -> bool:
	return st is Dictionary and bool(GameData.item(str(st.get("item", ""))).get("sun_dries", false))


## Litres the sun takes from a pan at `pos` over the game hours from
## `from_h` to `to_h` (0 under a roof or in cool air).
static func sun_litres(world: VoxelWorld, pos: Vector3, from_h: float, to_h: float) -> float:
	if to_h <= from_h or not Weather.exposed(world, pos):
		return 0.0
	var c := Salt.cfg()
	var mid := 0.5 * (from_h + to_h)
	if not Climate.is_fixed() and Climate.air_c(mid, Climate.latitude_at(world, pos), Climate.cool_at(world, pos)) < float(c.get("sun_from_c", 10.0)):
		return 0.0
	return float(c.get("sun_l_per_h", 0.02)) * (to_h - from_h) * Weather.dry_share(world, pos, from_h, to_h)


## Take `litres` of water off the brine in pan entity `e` (id `id`); once the
## last is gone, lay its salt beside it. Returns the portions of salt left.
static func dry(a: GameAuthority, id: int, e: Dictionary, litres: float) -> int:
	if not Salt.holds_brine(e) or litres <= 0.0:
		return 0
	var g := Salt.grams(e)
	var w := Liquids.amount(e)
	if w - litres > 0.0001:
		e["water_l"] = w - litres
		e[Salt.KEY] = g
		a.entities.changed(id)
		return 0
	var n := floori(g / Salt.portion_g() + 0.0001)
	Liquids.empty(e)
	a.entities.changed(id)
	if n > 0:
		a._spawn_item(Quality.make_stack(Salt.SALT_ITEM, n), (e["pos"] as Vector3) + Vector3(0.35, 0.0, 0.0))
	return n


## Curing pass: every brine-filled pan lying near a player dries a little.
static func step(a: GameAuthority, from_h: float, to_h: float) -> void:
	if to_h <= from_h:
		return
	var seen := {}
	for pid in a.players:
		var p: Vector3 = a.players[pid]["pos"]
		for id in a.entities.item_ids_in_square(Vector2(p.x - NEAR_M, p.z - NEAR_M), 2.0 * NEAR_M):
			if seen.has(id):
				continue
			seen[id] = true
			var e := a.entities.get_entity(id)
			if e.is_empty() or not sun_dries(e) or not Salt.holds_brine(e):
				continue
			dry(a, id, e, sun_litres(a.world, e["pos"], from_h, to_h))
