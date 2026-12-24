class_name SmithTongs
extends RefCounted
## Riveted bronze smith's tongs (bronze step 7; Block, question 4410 (a),
## 2026-12-24: new all-bronze tongs forged from two bars and a rivet; hot
## forging takes fewer blows, pours hardly wear them, and only metal tongs
## lift the large crucible). Numbers in data/metal.json "smith_tongs"; their
## pour wear and the heavy crucible are in "smelting" "pour_tongs"
## (Smelting.pour_tongs). Called from Workpieces.swing and Smelting.pour.


static func cfg() -> Dictionary:
	return GameData.metal_cfg("smith_tongs")


static func item_id() -> String:
	return str(cfg().get("item", "smith_tongs"))


## Whether the player carries smith's tongs anywhere in the inventory.
static func carried(a: GameAuthority, pid: int) -> bool:
	return a.count_item(pid, item_id()) > 0


## How far one blow moves a hot forging stage on: the tongs hold the glowing
## piece steady on the anvil stone, so it takes forge_blows of the blows
## (1 for any other stage, or without the tongs).
static func per_blow(a: GameAuthority, pid: int, sg: Dictionary) -> int:
	if str(sg.get("tool", "")) != "forge" or not carried(a, pid):
		return 1
	var m := float(cfg().get("forge_blows", 1.0))
	if m >= 0.999:
		return 1
	var h := int(sg.get("hits", 1))
	return maxi(1, ceili(float(h) / float(maxi(1, roundi(h * m)))))


## The blows a stage takes for this player (for hints and tests).
static func blows(a: GameAuthority, pid: int, sg: Dictionary) -> int:
	return ceili(float(int(sg.get("hits", 1))) / float(per_blow(a, pid, sg)))


## Whether this crucible is too heavy for wooden tongs (the large crucible).
static func heavy(cr: Dictionary) -> bool:
	var pt: Dictionary = Smelting.cfg().get("pour_tongs", {})
	return Smelting.holds_kg(cr) > float(pt.get("heavy_over_kg", INF)) + 0.0001


## Whether these tongs can lift a heavy crucible.
static func lifts_heavy(item: String) -> bool:
	var pt: Dictionary = Smelting.cfg().get("pour_tongs", {})
	return (pt.get("heavy", []) as Array).has(item)
