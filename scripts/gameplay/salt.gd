class_name Salt
extends RefCounted
## Brine and salt (Block chose salt, 2026-12-22; questions 2010 and 2011).
## Water drawn at a salt spring (SaltSprings) is the liquid "brine": its
## stack carries `salt_g`, the grams of salt in it (Liquids.SHARED_KEYS, so
## it splits when poured). Brine is too salty to drink. Boiled in a fired
## clay pot on a fire (Boiling._step_fired), its water steams off as water
## does, and once it is gone the salt is left in the pot as portions of
## salt (`salt` from_brine.g grams each) that E takes out like boiled food;
## a leftover too small for a portion is lost. More brine poured into the
## pot while it boils keeps it going. Numbers: data/survival.json hydration
## liquids "brine" and data/items.json salt "from_brine".
## Called through GameAuthority, so every change still goes through it.

const BRINE := "brine"
const SALT_ITEM := "salt"
const KEY := "salt_g"


static func cfg() -> Dictionary:
	return Liquids.defs().get(BRINE, {})


## Grams of salt in a litre of spring brine.
static func g_per_l() -> float:
	return float(cfg().get("salt_g_per_l", 80.0))


## Grams of salt in one portion of salt.
static func portion_g() -> float:
	return float((GameData.item(SALT_ITEM).get("from_brine", {}) as Dictionary).get("g", 50.0))


static func holds_brine(st: Variant) -> bool:
	return st is Dictionary and Liquids.kind(st) == BRINE


## Grams of salt in a stack of brine (litres x strength when it has no count).
static func grams(st: Dictionary) -> float:
	if not holds_brine(st):
		return 0.0
	return float(st.get(KEY, Liquids.amount(st) * g_per_l()))


## Grams of salt in a litre of sea water (Kyle, question 2452): weaker than
## a salt spring's brine, so a pot of it leaves less salt.
static func sea_g_per_l() -> float:
	return float(cfg().get("sea_salt_g_per_l", 35.0))


## Fill `st` with brine up to its capacity (drawn at a salt spring, or from
## the sea with `strength` = sea_g_per_l()). Returns the litres that went in.
static func fill(st: Dictionary, strength := -1.0) -> float:
	var before := grams(st)
	var moved := Liquids.add(st, BRINE, Liquids.room(st))
	if moved > 0.0:
		st[KEY] = before + moved * (strength if strength >= 0.0 else g_per_l())
	return moved


## Water drawn at block column (x, z): is it brine (a salt spring's, or sea water)?
static func is_brine_water(world: VoxelWorld, x: int, z: int) -> bool:
	return SaltSprings.brine_at(world, x, z) or Sea.at(world, x, z) or TidePools.at(world, x, z) or TidePools.cave_sea(world, x, z) or SeaPlaces.in_lagoon(world, x + 0.5, z + 0.5)


## Grams of salt in a litre of the water at block column (x, z).
static func strength_at(world: VoxelWorld, x: int, z: int) -> float:
	if SaltSprings.brine_at(world, x, z):
		return g_per_l()
	return sea_g_per_l() if Sea.at(world, x, z) or TidePools.at(world, x, z) or TidePools.cave_sea(world, x, z) or SeaPlaces.in_lagoon(world, x + 0.5, z + 0.5) else 0.0   # a tide pool is the sea's water


## A sip from a salt spring, the sea or a container of brine: refused.
static func refuse_drink(sea := false) -> String:
	if sea:
		return "It's sea water: too salty to drink, it would only make you thirstier. Boil it down in a clay pot for salt."
	return "It's brine from a salt spring: far too salty to drink, it would only make you thirstier. Boil it down in a clay pot for salt."


# --- scraping salt crust (question 2014) ------------------------------------

## A sharp flake or knife, not a digging or chopping tool, scrapes the crust.
static func can_scrape(tool: String) -> bool:
	return ToolDefs.form_of(tool) in ["flake", "knife"]


static func is_crust(m: int) -> bool:
	return m == BlockRegistry.id("salt_crust") or m == BlockRegistry.id("salt_crust_half")


static func wants_scrape(world: VoxelWorld, tool: String, mc: Vector3i) -> bool:
	return can_scrape(tool) and is_crust(world.get_micro(mc.x, mc.y, mc.z))


## The key is the spring's region, not a cell: moving to the next white
## patch, digging its blocks or joining with another player cannot reset it.
## The ordinary authority work map already persists and syncs with co-op.
static func scrape_key(world: VoxelWorld, mc: Vector3i) -> String:
	var b := GameAuthority.block_of(mc)
	var r := WorldGenerator.region_of_column(Vector2i(b.x >> 4, b.z >> 4))
	var spring := SaltSprings.of_region(world.gen, r) if world.gen != null else PackedFloat32Array()
	if spring.is_empty():
		return ""
	var d := Vector2(b.x + 0.5 - spring[0], b.z + 0.5 - spring[1]).length() - spring[2]
	if not SaltSprings.crusted(d, 1.0):
		return ""
	return GameAuthority.work_key("salt_scrape", Vector3i(r.x, 0, r.y))


static func scrape_wait(a: GameAuthority, key: String) -> float:
	if not a.work.has(key):
		return 0.0
	return maxf(0.0, float(a.work[key]) + float(cfg()["crust_regrow_h"]) - a.clock.hours)


static func scrape_seconds(q: float) -> float:
	return float(cfg()["crust_scrape_s"]) / Quality.tool_speed(q)


static func scrape(a: GameAuthority, pid: int, tool: String, q: float, mc: Vector3i) -> Dictionary:
	if not wants_scrape(a.world, tool, mc):
		return a._fail(pid, "")
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	var key := scrape_key(a.world, mc)
	if key == "":
		return a._fail(pid, "There is no salt spring feeding this crust.")
	var wait := scrape_wait(a, key)
	if wait > 0.0:
		return a._fail(pid, "The spring's crust has been scraped. Give it another %d game hours to replenish." % ceili(wait))
	var why := a._room_for(pid, SALT_ITEM)
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, scrape_seconds(q)):
		return {"ok": false, "reason": "rate"}
	if a.give(pid, SALT_ITEM, 1) != 1:
		return a._fail(pid, "No room for the scraped salt.")
	a.work[key] = a.clock.hours
	Journal.found(a, pid, SALT_ITEM)
	var res := {"ok": true, "action": "scrape", "completed": true, "progress": 1.0}
	a._wear_held(pid, tool, -1, res)
	a.feedback.emit(pid, "You scrape a small portion of dirty salt from the spring's crust.")
	return res


# --- boiling brine down ---------------------------------------------------------

## Boiling has taken `st`'s water down by `off` litres. When the last of the
## brine's water is gone, its salt becomes salt portions in `food` (taken
## out with E) and the pot is left empty. Returns the litres boiled off and
## appends event texts to `out`.
static func boil_down(st: Dictionary, off: float, food: Array, out: Array) -> float:
	if not holds_brine(st):
		return off
	var g := grams(st)
	var w := Liquids.amount(st)
	if w - off > 0.0001:
		st["water_l"] = w - off
		st[KEY] = g
		return off
	var n := floori(g / portion_g() + 0.0001)
	for i in n:
		food.append({"item": SALT_ITEM, "done_h": 0.0, "boiled": true})
	Liquids.empty(st)
	if n > 0:
		out.append("The brine has boiled away, leaving %d portion%s of salt crusted in the pot (%s): press E on the fire to scrape %s out." % [
			n, "" if n == 1 else "s", Units.mass(n * portion_g() / 1000.0, 2), "it" if n == 1 else "them"])
	else:
		out.append("The brine has boiled away, leaving only a thin white film: too little salt to scrape out. Boil more brine at once.")
	return w


## Right-click a container of brine onto a fire whose fired pot holds brine,
## or is empty: pour in as much as fits, to keep boiling it down.
static func wants_pour(fire: Dictionary, st: Variant) -> bool:
	if not holds_brine(st) or not Boiling.has_pot(fire):
		return false
	var pot: Dictionary = fire["pot"]["stack"]
	if not Boiling.fireproof(pot):
		return false
	return holds_brine(pot) or Liquids.amount(pot) <= 0.0001


static func pour_into_pot(a: GameAuthority, pid: int, id: int, fire: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if not wants_pour(fire, st):
		return a._fail(pid, "")
	if not a._in_reach(pid, fire["pos"]):
		return a._fail(pid, "Too far away.")
	var pot: Dictionary = fire["pot"]["stack"]
	if Liquids.room(pot) <= 0.0001:
		return a._fail(pid, "The pot is full.")
	if Liquids.kind(pot) == "":
		Liquids.empty(pot)
	var moved := Liquids.transfer(st, pot)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pour %s of brine into the pot to boil down for salt." % Units.volume(moved))
	return {"ok": true, "action": "pour_brine", "id": id, "moved_l": moved, "position": fire["pos"]}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_pour() -> RmbRow:
	# Brine to boil down for salt (question 2011).
	return RmbRow.make("salt.pour",
		func(c: RmbClick) -> bool: return Salt.wants_pour(c.e, c.st),
		func(c: RmbClick) -> Dictionary: return Salt.pour_into_pot(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
