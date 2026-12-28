class_name CarriedStacks
extends RefCounted
## Everything a player has on them, wherever it is: the hotbar, the back, the
## other hand, the map slot, what is worn, and what is inside any of those (a
## basket in the hotbar, a belt that isn't worn and the pouches on it).
## Inventory.stacks lists only the slots crafting and counting may use, so
## anything that passes with time (spoiling, drying, leaking, souring) goes
## through here instead and nothing stops ageing for being tucked away
## (Block, 2026-12-28, from the code review; docs/design/stack-state.md).


## Every occupied slot as [the slot array it is in, its index, the containers
## round it (outermost first)].
static func slots(inv: Dictionary) -> Array:
	var out := []
	for area in Inventory.AREAS + ["offhand", "map", "worn"]:
		if inv.get(area) is Array:
			_collect(inv[area], [], out)
	return out


static func _collect(arr: Array, inside: Array, out: Array) -> void:
	for i in arr.size():
		if not arr[i] is Dictionary:
			continue
		var st: Dictionary = arr[i]
		out.append([arr, i, inside])
		for k in ["contents", "hangs"]:
			if st.get(k) is Array:
				_collect(st[k], inside + [st], out)


## Every stack a player has on them.
static func all(inv: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in slots(inv):
		out.append(s[0][s[1]])
	return out


## Everything that can spoil on them, as [stack, the rate of the containers
## round it]: food in a sealed box in the hotbar keeps as it does in one set down.
static func food(inv: Dictionary) -> Array:
	var out := []
	for s in slots(inv):
		var st: Dictionary = s[0][s[1]]
		if not Spoilage.perishable(str(st["item"])):
			continue
		var mult := 1.0
		for c in s[2]:
			mult *= Storage.spoil_mult({"type": "storage", "item": c})
		out.append([st, mult])
	return out
