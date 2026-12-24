class_name Cords
extends RefCounted
## How strong a cord is (Block, 2026-12-21, question 1491: twine and rope as
## their own items, plain cordage for the rest). An item's "cord" block in
## data/items.json says how many plies it has and what a cord of it holds at
## the reference: "holds_kg" for a binding of tensile ref_tensile() at quality
## 50. A stack holds that times its fibre's tensile over ref_tensile() times
## (0.5 + quality / 100), so grass twine is weak and sinew, milkweed or flax
## strong, and a well-made cord beats a sloppy one (a twisting mistake costs
## quality). Shown on the item's details (in Units), and it decides:
## - how often a snare's cord snaps on a catch: Traps.break_chance times
##   break_mult (half as often for each ply past one; a snare tied from
##   twine keeps "plies" 2 on its stack, Crafting.output_stack's recipe
##   "state");
## - how long a log a hauler can carry lashed on (rope: "lash_log_mult",
##   Haulers).

## The reference tensile "holds_kg" is given at (data/survival.json "cordage").
static func ref_tensile() -> float:
	return float(GameData.survival_cfg("cordage").get("ref_tensile", 70.0))


static func cfg(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("cord", {})


static func is_cord(item_id: String) -> bool:
	return not cfg(item_id).is_empty()


## The binding fibre a stack is made of (its first part), or "".
static func fibre(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return "" if parts.is_empty() else str(parts[0].get("material", ""))


## Plies: a stack's own "plies" (a snare tied from twine) or its item's.
static func plies(st: Dictionary) -> int:
	var s: Dictionary = st.get("state", {})
	if s.has("plies"):
		return int(s["plies"])
	return int(cfg(str(st.get("item", ""))).get("plies", 1))


## About how much one cord of the stack holds, in kg (0 for a non-cord).
static func holds_kg(st: Dictionary) -> float:
	var c := cfg(str(st.get("item", "")))
	if c.is_empty():
		return 0.0
	var ref := ref_tensile()
	var tens := float(GameData.material(fibre(st)).get("traits", {}).get("tensile", ref))
	var q := float(st.get("q", 50.0))
	if q < 0.0:
		q = 50.0
	return float(c.get("holds_kg", 30.0)) * tens / ref * (0.5 + q / 100.0)


## The details line ("Holds about 35 kg, 2 plies"), or "".
static func describe(st: Dictionary) -> String:
	if not is_cord(str(st.get("item", ""))):
		return ""
	var n := plies(st)
	return "Holds about %s (%d %s)." % [Units.mass(holds_kg(st), 0), n, "strand" if n == 1 else "strands"]


## A snare's chance to snap scales by this: half for each ply past one.
static func break_mult(st: Dictionary) -> float:
	return pow(0.5, maxi(plies(st) - 1, 0))


## How much longer a log can be when lashed on with this item (rope 1.5).
static func lash_log_mult(item_id: String) -> float:
	return float(cfg(item_id).get("lash_log_mult", 1.0))
