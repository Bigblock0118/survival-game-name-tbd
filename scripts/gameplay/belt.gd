class_name Belt
extends RefCounted
## The belt and its hang points (Block, Q41), and the quick-draw key (Block,
## Q42). A belt is clothing worn in the "belt" wear slot; its item data has
## "belt": {"hangs": N, "max_kg": kg}. The tools hanging on it live on the
## worn belt's stack under "hangs" (an Array of N stacks or null), so they
## travel with the belt like a basket's contents. Slot addresses "belt:i".
##
## Pouches (Block, Q45): a container item with a "pouch" block (bark, woven
## grass or leather) also hangs on a loop. Its slots are the "pouch:N"
## addresses, every hung pouch's slots in loop order (pouch_slots), and hold
## only small items (unit weight up to the pouch's max_item_kg, no
## containers). Quick-draw skips pouches.
##
## Only tools and pouches hang on a belt, one per hang point, each no heavier than the
## belt's max_kg. Quick-draw (X) swaps the next hung tool into your hand; what
## you held goes onto the belt in its place if it can hang, or into a free
## hang point, otherwise the draw is refused. Hung tools count as carried:
## they weigh, and they drop where you die (the belt itself stays on).

const SLOT := "belt"


## The worn belt stack, or null.
static func worn_belt(inv: Dictionary) -> Variant:
	var i := Inventory.WORN_SLOTS.find(SLOT)
	var worn: Array = inv.get("worn", [])
	if i < 0 or i >= worn.size():
		return null
	return worn[i]


static func hang_count(item_id: String) -> int:
	return int((GameData.item(item_id).get("belt", {}) as Dictionary).get("hangs", 0))


static func max_kg(item_id: String) -> float:
	return float((GameData.item(item_id).get("belt", {}) as Dictionary).get("max_kg", 1.5))


## A belt stack's hang points, sized to its item (made on first use).
static func hangs_of(st: Dictionary) -> Array:
	var n := hang_count(str(st["item"]))
	if not st.has("hangs"):
		var a := []
		a.resize(n)
		st["hangs"] = a
	var h: Array = st["hangs"]
	if h.size() < n:
		h.resize(n)
	return h


## The worn belt's hang points ([] with no belt on).
static func hangs(inv: Dictionary) -> Array:
	var b = worn_belt(inv)
	if b == null or hang_count(str(b["item"])) <= 0:
		return []
	return hangs_of(b)


## Why `st` can't hang on the worn belt, or "".
static func refuse(inv: Dictionary, st: Dictionary) -> String:
	var b = worn_belt(inv)
	if b == null:
		return "Wear a belt to hang tools and pouches on it."
	var d := GameData.item(str(st["item"]))
	var name: String = d.get("name", st["item"])
	if str(d.get("category", "")) != "tool" and not is_pouch(str(st["item"])):
		return "Only tools and pouches hang on a belt."
	if Inventory.unit_weight(str(st["item"])) > max_kg(str(b["item"])):
		return "%s is too heavy for the belt." % name
	return ""


## Quick-draw: swap the next hung tool into the held hotbar slot. Returns ""
## or why it can't. Never creates or destroys items.
static func quick_draw(inv: Dictionary) -> String:
	var h := hangs(inv)
	if h.is_empty():
		return "You have no belt to draw from."
	var sel := Inventory.selected(inv)
	var held = inv["hotbar"][sel]
	var start := int(inv.get("belt_next", 0))
	var j := -1
	for k in h.size():
		var idx := (start + k) % h.size()
		if h[idx] != null and not is_pouch(str(h[idx]["item"])):
			j = idx
			break
	if j < 0:
		# Nothing hung: hang what you hold, if it can go there.
		if held == null:
			return "Nothing hangs on your belt."
		var why := refuse(inv, held)
		if why != "":
			return why
		var free := h.find(null)
		if free < 0:
			return "Your belt loops are full."
		h[free] = held
		inv["hotbar"][sel] = null
		return ""
	if held != null:
		var why := refuse(inv, held)
		if why != "":
			return "Put the %s away first: %s" % [str(GameData.item(str(held["item"])).get("name", held["item"])).to_lower(), why]
	var drawn = h[j]
	h[j] = held
	inv["hotbar"][sel] = drawn
	inv["belt_next"] = (j + 1) % h.size()
	return ""


## Does anything hang on this belt (worn or not)?
static func holds_anything(st: Dictionary) -> bool:
	return not StackState.blank(st.get("hangs"))


## What hangs on it in a word: "tools", "pouches" or "tools and pouches".
static func hung_word(st: Dictionary) -> String:
	var pouches := false
	var tools := false
	for h in st.get("hangs", []):
		if h != null:
			pouches = pouches or is_pouch(str(h["item"]))
			tools = tools or not is_pouch(str(h["item"]))
	return "tools and pouches" if pouches and tools else ("pouches" if pouches else "tools")


## Ids of the tools hanging on the worn belt, by hang point ("" for empty).
static func hung_ids(inv: Dictionary) -> Array:
	var out := []
	for st in hangs(inv):
		out.append("" if st == null else str(st["item"]))
	return out


static func is_pouch(item_id: String) -> bool:
	return GameData.item(item_id).has("pouch")


## The heaviest single item a pouch takes (kg).
static func pouch_max_kg(item_id: String) -> float:
	return float((GameData.item(item_id).get("pouch", {}) as Dictionary).get("max_item_kg", 0.0))


## Every slot of the pouches on the worn belt, as [loop, slot] pairs in loop
## order: "pouch:N" is the Nth of these.
static func pouch_slots(inv: Dictionary) -> Array:
	var out := []
	var h := hangs(inv)
	for i in h.size():
		var st = h[i]
		if st == null or not is_pouch(str(st["item"])):
			continue
		for j in (st.get("contents", []) as Array).size():
			out.append([i, j])
	return out


## Why `st` can't go into pouch slot n, or "".
static func pouch_refuse(inv: Dictionary, n: int, st: Dictionary) -> String:
	var ps := pouch_slots(inv)
	if n < 0 or n >= ps.size():
		return "No such slot."
	var pouch: Dictionary = hangs(inv)[ps[n][0]]
	var d := GameData.item(str(st["item"]))
	var name: String = d.get("name", st["item"])
	if d.has("container"):
		return "A container doesn't go inside a pouch."
	var lim := float((GameData.item(str(pouch["item"])).get("pouch", {}) as Dictionary).get("max_item_kg", 0.25))
	if holds_anything(st):
		return "Take what hangs on the %s off it first." % name.to_lower()
	if Inventory.stack_weight(st) / maxi(1, int(st["count"])) > lim:   # a filled cup weighs what is in it too
		return "%s is too big for the pouch." % name
	return ""
