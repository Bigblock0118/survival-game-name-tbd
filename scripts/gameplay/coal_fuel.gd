class_name CoalFuel
extends RefCounted
## Coal and coke as fuels (Block, 2026-12-28, question 100603: "heat, smelting,
## forging, and coke"; docs/design/coal.md). Both count in a fire's coal share
## (Fires: e["coal"]) like charcoal, so they give charcoal's heat and the
## reducing bed for ore. Raw coal keeps its smoke and its sulphur spoils
## smelted metal by the fire's raw coal share (e["raw_coal"]); coke drives
## the heat higher by its share (e["coke"]). Coke is coal baked in a finished
## kiln's chamber (Kiln). Numbers: data/fire.json coal_fuel.


static func cfg() -> Dictionary:
	return GameData.fire_cfg().get("coal_fuel", {})


## Whether the item is raw coal (sulphurous).
static func raw(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("sulphurous", false))


## Whether the item is coke.
static func is_coke(item_id: String) -> bool:
	return str(GameData.item(item_id).get("fuel_material", "")) == "coke"


## How many pieces of a fuel item one right-click puts on a fire.
static func handful(item_id: String) -> int:
	return int(GameData.item(item_id).get("handful", Fires.cfg().get("charcoal_handful", 1)))


## Keeps the fire's raw coal and coke shares when a piece burning h hours
## joins burn_h hours already burning (called from Fires._burn, beside its
## coal share).
static func note_burn(e: Dictionary, item_id: String, h: float, burn_h: float) -> void:
	var total := maxf(burn_h + h, 0.0001)
	for pair in [["raw_coal", raw(item_id)], ["coke", is_coke(item_id)]]:
		var k: String = pair[0]
		var v := 1.0 if bool(pair[1]) else 0.0
		var share := (float(e.get(k, 0.0)) * burn_h + v * h) / total
		if share > 0.0001:
			e[k] = share
		else:
			e.erase(k)


## Forget the shares when the fire goes out.
static func clear(e: Dictionary) -> void:
	e.erase("raw_coal")
	e.erase("coke")


## The share of the fire's burning that cuts its smoke: charcoal and coke,
## not raw coal.
static func clean_share(e: Dictionary) -> float:
	return clampf(float(e.get("coal", 0.0)) - float(e.get("raw_coal", 0.0)), 0.0, 1.0)


## The heat a burning fire drives a crucible, furnace or bloomery toward from
## its fuel: wood_c to charcoal_c by its coal share, plus coke_c by its coke
## share. sc: Smelting.cfg().
static func fuel_c(e: Dictionary, sc: Dictionary) -> float:
	return lerpf(float(sc["wood_c"]), float(sc["charcoal_c"]), clampf(float(e.get("coal", 0.0)), 0.0, 1.0)) \
		+ float(cfg().get("coke_c", 0.0)) * clampf(float(e.get("coke", 0.0)), 0.0, 1.0)


## What smelting on this fire leaves of the metal's quality (1 with no raw
## coal; question 100603, Claude's reading).
static func sulphur_mult(e: Dictionary) -> float:
	return clampf(1.0 - float(cfg().get("sulphur_q_loss", 0.0)) * float(e.get("raw_coal", 0.0)), 0.0, 1.0)


## The item a piece in the kiln's chamber bakes into (coal to coke), or "".
static func bakes_to(item_id: String) -> String:
	return str(GameData.item(item_id).get("kiln_bakes_to", ""))


static func coke_hours() -> float:
	return float(cfg().get("coke_hours", 8.0))


static func coke_level() -> float:
	return float(cfg().get("coke_level", 1.0))


static func coke_per_coal() -> int:
	return maxi(1, int(cfg().get("coke_per_coal", 1)))


## Whether the stream-bank or gravel-bar cobble at (x, z), whose rolls are
## a, b, c, is a washed-down coal lump instead: only inside a coal basin
## (Geology.coal; question 100602 (a)).
static func bank_lump(gen: WorldGenerator, x: int, z: int, a: int, b: int, c: int) -> bool:
	var share := float(cfg().get("bank_coal", 0.0))
	if share <= 0.0 or WorldGenerator.hash3(a, b + 300, c, gen.seed + 1006) >= share:
		return false
	if gen._geo_main.is_empty():
		gen._geo_main = Geology.noises(gen.seed)
	if GenPlacement.field_at(gen, x, z) > 0.0:
		return false
	return Geology.coal(x, z, gen.seed, gen._geo_main[0]) > 0.0
