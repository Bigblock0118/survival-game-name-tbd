class_name SeaPlaceLife
extends RefCounted
## What crowds round the sea's own places (asked for by Kyle, 2026-12-28:
## fishing banks "with huge fish shoals, diving seabirds, porpoises and
## seals", boulder reefs "with lobsters and conger eels"; where they lie:
## SeaPlaces, SeaBiomes). By a fishing bank or a boulder reef the species in
## data/animals.json "sea_places" "crowd" gather in so many times their usual
## number, and every one of them comes up on the place itself; a hand line let
## down there takes them as much oftener. Grey seals feed over a bank, far
## from any beach ("seals").
##
## Host only, called from the population pass (Animals.queue_population) and
## from HaulOuts; the birds and the shoal seen at a bank are a view (BankLife).

const SALT := 9470
const META := "sea_place_near"
## How far (metres) from the player's spot a boulder reef still counts as
## near, and how far they go before it is looked up again.
const NEAR_M := [0.0, 22.0, 40.0]
const MOVED_M := 8.0


static func cfg() -> Dictionary:
	return Animals.cfg("sea_places")


## How many times its usual number of `species` a sea place holds.
static func crowd(species: String, place: String) -> float:
	if place == "":
		return 1.0
	return float((cfg()["crowd"].get(place, {}) as Dictionary).get(species, 1.0))


## The place that brings more of `species` round a player at `pp`, or "".
static func place_for(a: GameAuthority, pid: int, species: String, pp: Vector3) -> String:
	var known := false
	for pl in cfg()["crowd"]:
		known = known or (cfg()["crowd"][pl] as Dictionary).has(species)
	if not known:
		return ""
	var place := place_near(a, pid, pp)
	return place if crowd(species, place) > 1.0 else ""


## The sea place a player is on or beside, looked up again once they have
## moved MOVED_M.
static func place_near(a: GameAuthority, pid: int, pp: Vector3) -> String:
	if not a.has_meta(META):
		a.set_meta(META, {})
	var kept: Dictionary = a.get_meta(META)
	var last: Dictionary = kept.get(pid, {})
	if not last.is_empty() and (last["at"] as Vector3).distance_to(pp) < MOVED_M:
		return last["place"]
	var place := ""
	if Basins.sea_dist_at(pp.x, pp.z, a.world.world_seed) < -float(SeaBiomes.BOULDER_OUT[0]) * 0.5:
		for m: float in NEAR_M:
			for k in (1 if m == 0.0 else 6):
				if place == "":
					place = SeaPlaces.name_at(a.world, pp.x + cos(k * TAU / 6.0) * m, pp.z + sin(k * TAU / 6.0) * m)
	kept[pid] = {"at": pp, "place": place}
	return place


## Grey seals feeding over the bank a player is at: one or two swim in, up to
## "most" of them, as hauled-out seals do once at sea (HaulOuts).
static func spawn_seals(a: GameAuthority, pid: int, pp: Vector3) -> void:
	var c: Dictionary = cfg()["seals"]
	var bank := SeaPlaces.bank_at(a.world, pp.x, pp.z)
	if bank.z <= 0.0:
		return   # nearly everyone, nearly always
	var sp := str(c["species"])
	var n := 0
	for e in a.entities.typed_shared("animal"):
		if e["species"] == sp and (e["pos"] as Vector3).distance_to(pp) < float(Animals.cfg("spawn")["despawn_m"]):
			n += 1
	if n >= WildStocks.max_near(int(c["most"]), WildStocks.level_for(a, sp, pp)):
		return
	var g = feeding_spot(a, bank, pp, pid + n * 13)
	if g == null or (g as Vector3).distance_to(pp) < float(Animals.cfg("spawn")["radius_min_m"]):
		return
	var e := Animals.make(sp, g)
	e["haul"] = "sea"
	e["feeds"] = true
	e["swim_goal"] = g
	e["back_at_h"] = INF
	e["state"] = "walk"
	a.entities.add(e)


## A spot over bank `bank` for a seal to swim to, its head out of the water,
## within sight of `near`; null where there is none this time.
static func feeding_spot(a: GameAuthority, bank: Vector4, near: Vector3, id: int) -> Variant:
	var t := floori(a.clock.hours * 60.0)
	for k in 6:
		var ang := WorldGenerator.hash3(id, t, k, SALT) * TAU
		var d := lerpf(10.0, 48.0, WorldGenerator.hash3(id, t, k, SALT + 1))
		var p := Vector3(near.x + cos(ang) * d, near.y, near.z + sin(ang) * d)
		if Vector2(p.x - bank.x, p.z - bank.y).length() < bank.z and a.world.region_ready(Vector2i(floori(p.x / VoxelDefs.CHUNK), floori(p.z / VoxelDefs.CHUNK))):
			return HaulOuts._swim_point(a, Animals.spec(str(cfg()["seals"]["species"])), Vector3(p.x, float(Basins.SEA_LEVEL), p.z))
	return null


## A seal feeding over a bank swims from spot to spot there and never makes
## for a beach. True when `e` is one (HaulOuts leaves it alone).
static func step_seal(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> bool:
	if not bool(e.get("feeds", false)):
		return false
	var pos: Vector3 = e["pos"]
	var there := HaulOuts._go(a, e, s, e.get("swim_goal", pos), float(s["hauls_out"]["swim"]) * float(cfg()["seals"]["pace"]), dt)
	if there or e.get("blocked", false):
		e.erase("blocked")
		var bank := SeaPlaces.bank_at(a.world, pos.x, pos.z)
		var g = feeding_spot(a, bank, pos, int(e.get("id", 0))) if bank.z > 0.0 else null
		if g != null:
			e["swim_goal"] = g
	return true
