class_name UnsafeWater
extends RefCounted
## Unsafe water (decided by Block, 2026-12-16): still pond water can make you
## ill. Each sip from a pond (or from a container filled at one) has a small
## chance to upset your stomach for some game hours, draining health, water
## and food. Springs, the river and streams are safe, and boiling a pot or
## tub of pond water makes it safe. Numbers in survival.json water.unsafe.


static func cfg() -> Dictionary:
	return Survival.cfg("water")["unsafe"]


## True where the water at column (x, z) is still pond water: no flowing
## water within safe_flow_within blocks and no spring within spring_within.
static func is_unsafe(world: VoxelWorld, x: int, z: int) -> bool:
	var c := cfg()
	var sx := world.size_blocks.x
	var sz := world.size_blocks.z
	for sp in world.springs:
		if Vector2(sp.x - (x + 0.5), sp.z - (z + 0.5)).length() <= float(c["spring_within"]):
			return false
	var r := int(c["safe_flow_within"])
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var nz := z + dz
			if nx < 0 or nz < 0 or nx >= sx or nz >= sz:
				continue
			if world.water_flow[nx + nz * sx].length() > 0.05:
				return false
	return true


## One sip of water: unsafe sips may make you ill. Deterministic from the
## player's sip count (no client randomness). Returns a message or "".
static func sip(v: Dictionary, unsafe: bool) -> String:
	var n := int(v.get("sips", 0)) + 1
	v["sips"] = n
	if not unsafe:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 7919 + 104729
	if rng.randf() >= float(cfg()["chance"]):
		return ""
	var already := float(v.get("gut_h", 0.0)) > 0.0
	v["gut_h"] = float(cfg()["hours"])
	if already:
		return ""
	return "Your stomach turns: that pond water was bad. Boil water from ponds, or drink from springs and running water."


static func is_ill(v: Dictionary) -> bool:
	return float(v.get("gut_h", 0.0)) > 0.0


## Called from Survival.step: an upset stomach drains health, water and food.
static func step(v: Dictionary, dt: float) -> Array:
	var g := float(v.get("gut_h", 0.0))
	if g <= 0.0:
		return []
	var c := cfg()
	var t := minf(dt, g)
	Survival.hurt(v, float(c["health_per_hour"]) * t)
	v["water"] = maxf(0.0, float(v["water"]) - float(c["water_per_hour"]) * t)
	v["kcal"] = maxf(0.0, float(v["kcal"]) - float(c["kcal_per_hour"]) * t)
	v["gut_h"] = g - dt
	if g - dt <= 0.0:
		v.erase("gut_h")
		return [{"kind": "gut", "text": "Your stomach has settled."}]
	return []


## A container's water: mark it as pond water (or keep it marked when
## topping up water that was already unsafe).
static func on_fill(st: Dictionary, unsafe: bool) -> void:
	if unsafe or (bool(st.get("unsafe", false)) and WaterContainers.water_l(st) > 0.0001):
		st["unsafe"] = true
	else:
		st.erase("unsafe")


## Boiling makes the water in a pot or tub safe.
static func on_boil(st: Dictionary) -> void:
	st.erase("unsafe")
