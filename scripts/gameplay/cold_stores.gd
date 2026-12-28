class_name ColdStores
extends RefCounted
## Snow stores (Block, question 4303 (a), 2026-12-28; "Pack it in at the
## store"; first draft). While snow lies outside, a right click with bare
## hands or a spade packs a load into a lined storage pit, or round a box or
## basket in a cellar. While any is left the store keeps near freezing, and
## the snow melts by how warm the store would have been without it: slowly in
## a cold spring, fast in high summer, and not at all in a frost. In a cellar
## the snow round any one store cools every store in the room, and the loads
## add up. The snow stays with the spot: taking the store up leaves it behind.
##
## State is "snow_kg" on the storage entity (absent for none). Storage.step
## melts it; Storage.keep_place and keep_air_c make food (and milk) feel it.
## Numbers in data/survival.json "spoilage" "snow_store".

const KEY := "snow_kg"
## The target box and the views redraw when this many kg have gone or come.
const SHOW_KG := 10.0


static func cfg() -> Dictionary:
	return Spoilage.cfg()["snow_store"]


static func snow_kg(e: Dictionary) -> float:
	return float(e.get(KEY, 0.0))


static func is_spade(item_id: String) -> bool:
	return item_id in (cfg()["spades"] as Array)


## A thing snow can be packed into or round: a lined pit, or a placed box,
## basket or jar. Not a rack, a hauler or a boat.
static func holds_snow(e: Dictionary) -> bool:
	if str(e.get("type", "")) != "storage":
		return false
	if Storage.is_pit(e):
		return true
	return e.has("item") and Storage.rack_of(e) == "" and not Haulers.is_hauler(e) and not Canoes.is_canoe(e) \
		and not str(e["item"]["item"]) in (cfg()["never"] as Array)


## Why snow won't keep at this store, or "": a pit anywhere, anything else
## only in a cellar.
static func place_refusal(a: GameAuthority, e: Dictionary) -> String:
	if not holds_snow(e):
		return "Snow won't keep here."
	if Storage.is_pit(e) or str(StoreRooms.at(a, e["pos"])["kind"]) == "cellar":
		return ""
	return "Snow only keeps in a storage pit or a cellar."


## How deep the snow lies on open ground over a store (cm).
static func lying_cm(a: GameAuthority, pos: Vector3) -> float:
	if a.world == null or a.clock == null:
		return 0.0
	var top := a.world.ground_height_at(pos.x, pos.z, VoxelWorld.ceiling_y())
	var up := Vector3(pos.x, maxf(pos.y, top) if is_finite(top) else pos.y, pos.z)
	return Snow.depth_cm(a.clock.hours, Climate.latitude_at(a.world, pos), Climate.cool_at(a.world, up))


static func snow_lies(a: GameAuthority, pos: Vector3) -> bool:
	return lying_cm(a, pos) >= float(cfg()["min_lying_cm"])


## How much more this store takes (kg).
static func room_kg(e: Dictionary) -> float:
	return maxf(0.0, float(cfg()["max_kg"]) - snow_kg(e))


## Would a right click here with `st` (the held stack, or null for bare
## hands) pack snow? Anything else in hand, a full store or bare ground
## outside leaves the right click to what it did before.
static func wants(a: GameAuthority, pid: int, st: Variant, target: Dictionary) -> bool:
	if a == null or target.get("kind", "") != "entity" or bool(target.get("lay", false)):
		return false
	if st != null and not is_spade(str(st["item"])):
		return false
	if Lifting.is_lifting(a, pid):
		return false
	var e := a.entities.get_entity(int(target.get("id", -1)))
	if not holds_snow(e) or room_kg(e) < 1.0:
		return false
	return place_refusal(a, e) == "" and snow_lies(a, e["pos"])


## One load of snow packed in.
static func pack(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if e.is_empty() or not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var why := place_refusal(a, e)
	if why != "":
		return a._fail(pid, why)
	if not snow_lies(a, e["pos"]):
		return a._fail(pid, "There isn't enough snow lying to pack in.")
	var room := room_kg(e)
	if room < 1.0:
		return a._fail(pid, "It is packed with all the snow it will take.")
	if not a._rate_ok(pid, float(cfg()["pack_s"])):
		return {"ok": false, "reason": "rate"}
	var st = Inventory.held(a.inventory(pid))
	var spade: bool = st != null and is_spade(str(st["item"]))
	var kg := minf(room, float(cfg()["spade_kg" if spade else "hand_kg"]))
	e[KEY] = snow_kg(e) + kg
	a.entities.changed(id)
	var res := {"ok": true, "action": "pack_snow", "id": id, "position": e["pos"], "kg": kg}
	if spade:
		a._wear_held(pid, str(st["item"]), -1, res)
	var where := "into the pit" if Storage.is_pit(e) else "round the %s" % ItemDefs.item_name(str(e["item"]["item"])).to_lower()
	a.feedback.emit(pid, "You pack snow %s: %s of %s." % [where, Units.mass(snow_kg(e), 0), Units.mass(float(cfg()["max_kg"]), 0)])
	return res


# --- cooling and melting ----------------------------------------------------

## Every kg of snow cooling store `e`: its own, or in a cellar the snow round
## every store in the room. `room` is StoreRooms.at for the store.
static func pool_kg(a: GameAuthority, e: Dictionary, room: Dictionary) -> float:
	if str(room.get("kind", "")) != "cellar":
		return snow_kg(e)
	var inside: Dictionary = room.get("interior", {})
	var kg := snow_kg(e)
	var reach := float(Shelters.cfg()["room_max_m"]) + 1.0
	for o in a.entities.near(e["pos"], reach, "storage"):
		if int(o.get("id", -1)) != int(e.get("id", -2)) and snow_kg(o) > 0.0 and inside.has(Cellars.block_of(o["pos"])):
			kg += snow_kg(o)
	return kg


## The warmth a store with snow keeps, from what it would be without.
static func chill_c(air_c: float) -> float:
	return minf(air_c, float(cfg()["snow_c"]))


## Snow melted (kg) in `hours` by a store that would be at `air_c` without it.
static func melt_kg(air_c: float, hours: float) -> float:
	return float(cfg()["melt_kg_per_deg_h"]) * maxf(0.0, air_c) * maxf(0.0, hours)


## What shows of an amount of snow, in SHOW_KG steps (0 for none).
static func shown(kg: float) -> int:
	return ceili(kg / SHOW_KG - 0.001)


## Set a store's snow after melting: under half a kg is gone.
static func set_snow(e: Dictionary, kg: float) -> void:
	if kg < 0.5:
		e.erase(KEY)
	else:
		e[KEY] = kg


# --- what the player reads --------------------------------------------------

## Days the snow will last at today's warmth, or -1 while it isn't melting.
static func days_left(a: GameAuthority, place: Dictionary) -> float:
	var kg := float(place.get("snow_kg", 0.0))
	var per_day := 0.0
	for i in 4:
		per_day += melt_kg(Storage.open_air_c(place, a.clock.hours + 3.0 + 6.0 * i), 6.0)
	return kg / per_day if per_day > 0.01 else -1.0


## The target box line for a store the snow cools, or "".
static func line(a: GameAuthority, e: Dictionary) -> String:
	if a == null or a.clock == null:
		return ""
	var place := Storage.keep_place(a, e)
	var kg := float(place.get("snow_kg", 0.0))
	if kg <= 0.0:
		return ""
	var head := "Packed with %s of snow" % Units.mass(kg, 0)
	if snow_kg(e) <= 0.0:
		head = "The snow in this cellar (%s)" % Units.mass(kg, 0)
	var keeps := "%s: food keeps at about %s" % [head, Units.temp(chill_c(Storage.open_air_c(place, a.clock.hours)), 0)]
	var days := days_left(a, place)
	if days < 0.0:
		return keeps + ". It isn't melting in this cold."
	if days < 1.0:
		return keeps + ". Less than a day of snow left."
	var n := roundi(days)
	return keeps + ". About %d %s of snow left at today's warmth." % [n, "day" if n == 1 else "days"]
