class_name IronGate
extends RefCounted
## Iron needs bronze first (Block, on cards, 2026-12-28: "Yes, iron needs
## bronze", then "Both" on question 107101; docs/roadmap/bronze-landmarks.md):
## - every iron ore in the ground (the ironstone bed's hematite and limonite,
##   and bog iron's rusted crust) breaks only under a bronze or iron pick,
##   also where a fire has cracked it (Mining.refuse);
## - a bloom is beaten into a bar, or into an iron anvil, only with a bronze
##   or iron hammer: those recipe stages carry "tool_metals"
##   (Workpieces.swing). Iron bars still forge under a copper hammer, so a
##   world that already has bars can make itself an iron hammer;
## - the trip hammer takes blooms once somebody carrying such a hammer has set
##   it up for them ("bloom_ok" on the machine), from then on from chutes too.
## Ore, blooms, bars and tools somebody already has stay as they are.
## Numbers and lists: data/metal.json "iron_gate".

const BLOOM := "iron_bloom"


static func cfg() -> Dictionary:
	return GameData.metal_cfg("iron_gate")


## True for an iron ore in the ground (or its half-height block).
static func is_ore(m: int) -> bool:
	return (cfg()["ores"] as Array).has(BlockRegistry.type_name(m).trim_suffix("_half"))


## The metal of a stack's working part ("bronze"), or "" for none.
static func metal_of(st: Variant) -> String:
	if not st is Dictionary:
		return ""
	return str(ColdWork.metal_part(st as Dictionary).get("material", ""))


## Why the tool in pid's hand can't break ore m ("" = it can, or m is no
## iron ore). Without a player the metal isn't known, so it is refused.
static func ore_refusal(a: GameAuthority, pid: int, tool_id: String, m: int) -> String:
	if not is_ore(m):
		return ""
	var st: Variant = Inventory.held(a.inventory(pid)) if pid >= 0 else null
	if tool_id == str(cfg()["pick"]) and st is Dictionary and str((st as Dictionary)["item"]) == tool_id \
			and (cfg()["metals"] as Array).has(metal_of(st)):
		return ""
	return "%s turns the edge of stone, antler and copper: it takes a bronze pick." % VoxelDefs.material_name(m)


## Is st of a metal hard enough for stage sg? Only stages that name their
## "tool_metals" ask.
static func tool_ok(sg: Dictionary, st: Variant) -> bool:
	var metals: Array = sg.get("tool_metals", [])
	return metals.is_empty() or metals.has(metal_of(st))


static func hammer_word() -> String:
	return "a bronze or iron hammer"


## Does pid carry a hammer that can beat a bloom?
static func carries_hammer(a: GameAuthority, pid: int) -> bool:
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if str(st["item"]) == str(cfg()["hammer"]) and (cfg()["metals"] as Array).has(metal_of(st)):
			return true
	return false


## Why pid can't put `item` under trip hammer e ("" = it can).
static func trip_refusal(a: GameAuthority, pid: int, e: Dictionary, item: String) -> String:
	if item != BLOOM or str(e.get("kind", "")) != "trip_hammer" or bool(e.get("bloom_ok", false)) or carries_hammer(a, pid):
		return ""
	return "A bloom has to be knocked together before the trip hammer can work it: have %s on you the first time." % hammer_word()


## pid put `item` under trip hammer e: it is set up for blooms from now on.
static func note_trip(e: Dictionary, item: String) -> void:
	if item == BLOOM and str(e.get("kind", "")) == "trip_hammer":
		e["bloom_ok"] = true


## May a chute feed `item` to machine e?
static func chute_ok(e: Dictionary, item: String) -> bool:
	return item != BLOOM or str(e.get("kind", "")) != "trip_hammer" or bool(e.get("bloom_ok", false))
