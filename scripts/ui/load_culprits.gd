class_name LoadCulprits
extends RefCounted
## What is weighing you down (Block, 2026-12-28): pointing at the Load line
## lights up the heaviest stacks you carry and tags the really heavy ones.

const SHOWN := 3
const LEAST_KG := 1.0   # lighter than this is never a culprit
const TAG_KG := 3.0     # a stack heavier than this also says its weight


## What the slot itself weighs in your hands. A worn basket or belt counts
## only itself: what is in it is shown in slots of its own.
static func kg(addr: String, st: Variant) -> float:
	var w := Inventory.stack_weight(st)
	if st != null and Inventory.area_of(addr) in ["back", "worn"]:
		for c in st.get("contents", []):
			w -= Inventory.stack_weight(c)
	return w


## The addresses of the heaviest carried stacks, heaviest first.
static func heaviest(inv: Dictionary) -> Array[String]:
	var found: Array = []
	for addr in Inventory.addresses(inv):
		if Inventory.area_of(addr) == "store":
			continue
		var w := kg(addr, Inventory.get_slot(inv, addr))
		if w >= LEAST_KG:
			found.append([w, addr])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out: Array[String] = []
	for f in found.slice(0, SHOWN):
		out.append(str(f[1]))
	return out


## "18 kg" for a stack over TAG_KG, else "".
static func tag(addr: String, st: Variant) -> String:
	var w := kg(addr, st)
	return Units.mass(w) if w > TAG_KG else ""
