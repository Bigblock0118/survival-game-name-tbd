class_name LiquidUses
extends RefCounted
## A liquid that stands in for an item in a recipe stage's "uses" (Block's
## answer to question 1332, 2026-12-21: liquid honey "in place of a comb in the
## honeyed food recipes"). A liquid in data/survival.json hydration "liquids"
## with "use_l" can be named in a stage's "uses" or "alt" like an item
## ({"honey": 1}): one unit is use_l litres, counted across every carried
## container that holds that liquid (kind) and drawn from them when the stage
## is done. It is not an item, so abandoning the work doesn't give it back.
## Called from Workpieces (missing and _take).


static func defs() -> Dictionary:
	return GameData.survival_cfg("hydration").get("liquids", {})


## Litres of one unit of this liquid, or 0 when `k` isn't a liquid use.
static func litres_per_use(k: String) -> float:
	return float((defs().get(k, {}) as Dictionary).get("use_l", 0.0))


static func is_use(k: String) -> bool:
	return litres_per_use(k) > 0.0 and not GameData.items().has(k)


static func name_of(k: String) -> String:
	return str((defs().get(k, {}) as Dictionary).get("name", k))


## The carried containers (the off-hand's too) that hold liquid `k`.
static func holders(a: GameAuthority, pid: int, k: String) -> Array:
	var out: Array = []
	var inv := a.inventory(pid)
	var off = Inventory.get_slot(inv, Hands.OFFHAND)
	var all: Array = Inventory.stacks(inv).map(func(pair: Array) -> Dictionary: return pair[1])
	if off != null:
		all.append(off)
	for st in all:
		if WaterContainers.holds_water(str((st as Dictionary)["item"])) and Liquids.kind(st) == k:
			out.append(st)
	return out


## What a stack is as a recipe part, other than its own item: the liquid it
## holds when that liquid can be a use ("honey" for a jar of honey), else "".
static func part_of(st: Dictionary) -> String:
	if not WaterContainers.holds_water(str(st.get("item", ""))):
		return ""
	var k := Liquids.kind(st)
	return k if k != "" and litres_per_use(k) > 0.0 else ""


## Litres of liquid `k` in the containers the player carries.
static func litres(a: GameAuthority, pid: int, k: String) -> float:
	var total := 0.0
	for st in holders(a, pid, k):
		total += Liquids.amount(st)
	return total


## Whole units of liquid `k` the player carries.
static func count(a: GameAuthority, pid: int, k: String) -> int:
	return floori(litres(a, pid, k) / litres_per_use(k) + 0.0001)


## Draw n units out of the carried containers (the fullest last: small
## amounts first so a part-used jar empties). Returns no stacks.
static func take(a: GameAuthority, pid: int, k: String, n: int) -> Array:
	var need := float(n) * litres_per_use(k)
	var from := holders(a, pid, k)
	from.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Liquids.amount(x) < Liquids.amount(y))
	for st in from:
		if need <= 0.0001:
			break
		var d := minf(need, Liquids.amount(st))
		st["water_l"] = Liquids.amount(st) - d
		need -= d
		if Liquids.amount(st) <= 0.0001:
			Liquids.empty(st)
	a.inventory_changed.emit(pid)
	return []
