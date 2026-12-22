class_name UnsafeWater
extends RefCounted
## Unsafe water (decided by Block, 2026-12-16): still pond water can make you
## ill. Each sip from a pond (or from a container filled at one) has a small
## chance to upset your stomach some hours later (a "pond_water" course of
## FoodPoisoning, Block, question 2024; its hours and costs are in
## survival.json "poisoning"). Springs, the river and streams are safe, and
## boiling a pot or tub of pond water makes it safe. The chance and where
## water counts as still are in survival.json water.unsafe.


static func cfg() -> Dictionary:
	return Survival.cfg("water")["unsafe"]


## True where the water at column (x, z) is still pond water: no flowing
## water within safe_flow_within blocks and no spring within spring_within.
static func is_unsafe(world: VoxelWorld, x: int, z: int) -> bool:
	var c := cfg()
	for sp in world.springs:
		if Vector2(sp.x - (x + 0.5), sp.z - (z + 0.5)).length() <= float(c["spring_within"]):
			return false
	var r := int(c["safe_flow_within"])
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var nz := z + dz
			if world.flow_at(nx, nz).length() > 0.05:
				return false
	return true


## One sip of water: unsafe sips may make you ill. Deterministic from the
## player's sip count (no client randomness). An unsafe sip that makes you
## ill starts a pond water course (FoodPoisoning, Block, question 2024): you
## feel it some hours later. Returns true when this sip started one.
static func sip(v: Dictionary, unsafe: bool) -> bool:
	var n := int(v.get("sips", 0)) + 1
	v["sips"] = n
	if not unsafe:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 7919 + 104729
	if rng.randf() >= float(cfg()["chance"]):
		return false
	return FoodPoisoning.start(v, "pond_water", 1.0)


## True while a pond water course is running (before its sickness shows too).
static func is_ill(v: Dictionary) -> bool:
	return FoodPoisoning.has(v, "pond_water")


## A container's water: mark it as pond water (or keep it marked when
## topping up water that was already unsafe).
static func on_fill(st: Dictionary, unsafe: bool) -> void:
	if unsafe or (bool(st.get("unsafe", false)) and WaterContainers.water_l(st) > 0.0001):
		st["unsafe"] = true
	else:
		st.erase("unsafe")


## Boiling makes the water in a pot or tub safe, starts milk's age again and
## splits soured milk into curds and whey (Dairy, question 420).
static func on_boil(st: Dictionary) -> void:
	st.erase("unsafe")
	Dairy.on_heated(st)
