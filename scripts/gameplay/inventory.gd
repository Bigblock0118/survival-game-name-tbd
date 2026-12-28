class_name Inventory
extends RefCounted
## Slot inventory as plain data (a Dictionary per player), so it saves with
## var_to_bytes and could be sent to a co-op client as-is. Only GameAuthority
## changes it; everything here is a static helper.
##
## Areas and slot addresses ("area:index"):
##   hotbar:0-5  what you carry at hand; the selected slot ("sel") is the item
##               you hold and use (an empty slot = bare hands).
##   back:0      a worn container (bark basket).
##   worn:0-8    clothing, one per wear slot in WORN_SLOTS (Block's slots; the
##               back is the tenth). A new player wears the rough fibre
##               starting clothes (decided by Block). Worn clothing is not in
##               AREAS, so crafting and auto-pickup never take or fill it.
##   offhand:0   what the other hand holds (Hands): any one-handed item, such
##               as a wooden slab map read as a minimap. Not in AREAS, so
##               crafting, counting and auto-pickup leave it alone; it still
##               weighs and drops on death. Maps don't go here: a map that
##               works as a minimap has its own slot (below).
##   map:0       the map slot (asked for by Block, 2026-12-22): one map that
##               works as a minimap (live in data/maps.json: the bark and
##               wooden slab maps). It marks itself as you walk and shows as
##               the minimap without taking a hand, and it stays with you
##               when you die. Not in AREAS; it weighs. Saves from before it
##               get the slot on load (ensure_areas).
##   belt:N      the hang points of the worn belt (Belt; Block, Q41): one
##               tool each, kept on the belt stack under "hangs". Not in
##               AREAS; X quick-draws from it (Belt.quick_draw).
##   pack:N      the slots of the worn container (its contents travel with it).
##   pouch:N     the slots of every pouch hanging on the worn belt, loop by
##               loop (Belt.pouch_slots; Block, Q45): small items only.
##   store:N     the slots of placed storage the player has open (Storage).
##               Only in a view from Storage.view: the authority adds the
##               open container's slot array under "store", never saved.
##               A rack's view also carries "store_accepts" (its accepts
##               block): only those categories go in (Storage.refuse_item).
## A stack: {"item", "count", "q", "state", ["dur"] for tools,
##           ["contents"] for containers}.
## Capacity comes from slots and stack sizes; weight only slows the carrier.

const AREAS := ["hotbar", "back"]
## Wear slots (decided by Block): worn:i holds an item whose "wear" is WORN_SLOTS[i].
const WORN_SLOTS := ["hat", "face", "shirt", "jacket", "belt", "pants", "gloves", "shoes", "neck"]
const WORN_NAMES := {"neck": "Neck", "hat": "Hat", "face": "Face", "shirt": "Shirt", "jacket": "Jacket or cloak", "belt": "Belt",
	"pants": "Pants", "gloves": "Gloves", "shoes": "Shoes"}


static func create() -> Dictionary:
	GameData.ensure_loaded()
	var bar := []
	bar.resize(hotbar_slots())
	return {"hotbar": bar, "back": [null], "worn": starting_clothes(), "offhand": [null], "map": [null], "sel": 0}


const MAP_SLOT := "map:0"


## How many hotbar slots a player has (`inventory.hotbar` in data/items.json;
## 8 since Block asked for it, 2026-12-24, 6 before).
static func hotbar_slots() -> int:
	return int(GameData.inventory_cfg().get("hotbar", 8))


## Fill in areas an inventory from an older save lacks (the map slot, and the
## hotbar slots added since: 6 became 8 on 2026-12-24, new ones empty), and
## move a minimap map held in the off-hand into the map slot (before the map
## slot, the off-hand was where a minimap map was held). Returns whether it
## changed anything.
static func ensure_areas(inv: Dictionary) -> bool:
	var changed := false
	var bar: Array = inv.get("hotbar", [])
	if bar.size() < hotbar_slots():
		bar.resize(hotbar_slots())
		inv["hotbar"] = bar
		changed = true
	var worn: Array = inv.get("worn", [])
	if worn.size() < WORN_SLOTS.size():
		worn.resize(WORN_SLOTS.size())
		inv["worn"] = worn
		changed = true
	if not inv.has("map"):
		inv["map"] = [null]
		changed = true
	var hand: Array = inv.get("offhand", [null])
	var off: Variant = hand[0] if not hand.is_empty() else null
	if off != null and Maps.is_map(str(off["item"])) and inv["map"][0] == null and Maps.is_live(str(off["item"])):
		inv["map"][0] = off
		inv["offhand"][0] = null
		changed = true
	return changed


## The rough fibre clothes every player starts in (decided by Block): items
## marked "starting", not craftable, at their fixed low quality.
static func starting_clothes() -> Array:
	var worn := []
	worn.resize(WORN_SLOTS.size())
	for id in GameData.items():
		var d := GameData.item(id)
		if d.has("starting") and not (d["starting"] as Dictionary).has("class") and WORN_SLOTS.has(str(d.get("wear", ""))):
			var st := Quality.make_stack(id)
			st["q"] = float(d["starting"].get("q", 5.0))
			worn[WORN_SLOTS.find(str(d["wear"]))] = st
	return worn


## The worn clothing slot for an item ("" if it isn't clothing).
static func worn_addr(item_id: String) -> String:
	var i := WORN_SLOTS.find(str(GameData.item(item_id).get("wear", "")))
	return "" if i < 0 else "worn:%d" % i


## Every worn clothing stack (not the back container), for comfort.
static func worn_stacks(inv: Dictionary) -> Array:
	var out := []
	for st in inv.get("worn", []):
		if st != null:
			out.append(st)
	return out


## Slot name -> item id of everything worn, the back included (PlayerModel).
static func worn_ids(inv: Dictionary) -> Dictionary:
	var out := {}
	var worn: Array = inv.get("worn", [])
	for i in worn.size():
		if worn[i] != null:
			out[WORN_SLOTS[i]] = worn[i]["item"]
	if inv["back"][0] != null:
		out["back"] = inv["back"][0]["item"]
	return out


static func area_of(addr: String) -> String:
	return addr.get_slice(":", 0)


static func index_of(addr: String) -> int:
	return int(addr.get_slice(":", 1))


static func hotbar_size(inv: Dictionary) -> int:
	return (inv["hotbar"] as Array).size()


static func selected(inv: Dictionary) -> int:
	return clampi(int(inv.get("sel", 0)), 0, hotbar_size(inv) - 1)


static func selected_addr(inv: Dictionary) -> String:
	return "hotbar:%d" % selected(inv)


## The stack in the selected hotbar slot (null = empty hand).
static func held(inv: Dictionary) -> Variant:
	return inv["hotbar"][selected(inv)]


static func pack(inv: Dictionary) -> Array:
	var b = inv["back"][0]
	if b == null or not b.has("contents"):
		return []
	return b["contents"]


static func has_pack(inv: Dictionary) -> bool:
	return inv["back"][0] != null and (inv["back"][0] as Dictionary).has("contents")


static func valid_address(inv: Dictionary, addr: String) -> bool:
	var a := area_of(addr)
	var i := index_of(addr)
	# A slot has one address. Permissive integer conversion would make
	# "hotbar:00" or "hotbar:bad" aliases for hotbar:0.
	if addr != "%s:%d" % [a, i]:
		return false
	match a:
		"hotbar", "back", "offhand", "map":
			return inv.has(a) and i >= 0 and i < (inv[a] as Array).size()
		"worn":
			return inv.has("worn") and i >= 0 and i < (inv["worn"] as Array).size()
		"pack":
			return i >= 0 and i < pack(inv).size()
		"belt":
			return i >= 0 and i < Belt.hangs(inv).size()
		"pouch":
			return i >= 0 and i < Belt.pouch_slots(inv).size()
		"store":
			return inv.has("store") and i >= 0 and i < (inv["store"] as Array).size()
	return false


static func addresses(inv: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for a in AREAS:
		for i in (inv[a] as Array).size():
			out.append("%s:%d" % [a, i])
	for i in pack(inv).size():
		out.append("pack:%d" % i)
	for i in Belt.pouch_slots(inv).size():
		out.append("pouch:%d" % i)
	for i in (inv.get("store", []) as Array).size():
		out.append("store:%d" % i)
	return out


static func get_slot(inv: Dictionary, addr: String) -> Variant:
	if not valid_address(inv, addr):
		return null
	if area_of(addr) == "pack":
		return pack(inv)[index_of(addr)]
	if area_of(addr) == "belt":
		return Belt.hangs(inv)[index_of(addr)]
	if area_of(addr) == "pouch":
		var ps: Array = Belt.pouch_slots(inv)[index_of(addr)]
		return (Belt.hangs(inv)[ps[0]]["contents"] as Array)[ps[1]]
	return inv[area_of(addr)][index_of(addr)]   # hotbar, back, worn, store


static func _put(inv: Dictionary, addr: String, st: Variant) -> void:
	if area_of(addr) == "pack":
		pack(inv)[index_of(addr)] = st
	elif area_of(addr) == "belt":
		Belt.hangs(inv)[index_of(addr)] = st
	elif area_of(addr) == "pouch":
		var ps: Array = Belt.pouch_slots(inv)[index_of(addr)]
		(Belt.hangs(inv)[ps[0]]["contents"] as Array)[ps[1]] = st
	else:
		inv[area_of(addr)][index_of(addr)] = st


static func stack_limit(item_id: String) -> int:
	return maxi(1, int(GameData.item(item_id).get("stack", 1)))


## Why `st` can't go into `addr` as the only content, or "" if it can.
static func refuse(inv: Dictionary, addr: String, st: Dictionary) -> String:
	if not valid_address(inv, addr):
		return "No such slot."
	var d := GameData.item(st["item"])
	var name: String = d.get("name", st["item"])
	match area_of(addr):
		"back":
			if d.get("wear", "") != "back":
				return "Only a basket can be worn on the back."
		"worn":
			var slot: String = WORN_SLOTS[index_of(addr)]
			if str(d.get("wear", "")) != slot:
				return "%s isn't worn there (%s)." % [name, WORN_NAMES[slot].to_lower()]
		"offhand":
			if Maps.is_live(str(st["item"])):
				return "A %s goes in the map slot (Tab), where it works as a minimap without taking a hand." % name.to_lower()
			if bool(d.get("two_handed", false)):
				return "%s takes both hands: it can't be held in the off-hand." % name
			if d.has("container"):
				return "Wear a basket on your back, not in your hand."
		"map":
			if not Maps.is_live(str(st["item"])):
				if Maps.is_map(str(st["item"])):
					return "The %s doesn't work as a minimap: only a birch bark or wooden slab map goes in the map slot." % name.to_lower()
				return "Only a map goes in the map slot."
		"pack":
			if d.has("container"):
				return "A container doesn't go inside a container."
			if not d.get("pack", true):
				return "%s doesn't fit in the basket." % name
			if Belt.holds_anything(st):
				return "Take the %s off the %s first." % [Belt.hung_word(st), name.to_lower()]   # what hangs on it can't be seen or reached in there (Block, 2026-12-28)
		"belt":
			var why := Belt.refuse(inv, st)
			if why != "":
				return why
		"pouch":
			var why := Belt.pouch_refuse(inv, index_of(addr), st)
			if why != "":
				return why
		"store":
			if st.has("contents") and used_slots(st) > 0:
				return "Empty the %s before you store it." % name.to_lower()
			if Belt.holds_anything(st):
				return "Take the %s off the %s before you store it." % [Belt.hung_word(st), name.to_lower()]
			var rack_why := Storage.refuse_item(inv.get("store_accepts", {}), str(st["item"]))
			if rack_why != "":
				return rack_why
	if int(st["count"]) > stack_limit(st["item"]):
		return "Only %d fit in one slot." % stack_limit(st["item"])
	return ""


## Stacks merge only with the same item, quality tier and materials, and only
## when what else they carry allows it (StackState): items with durability,
## contents, liquid or metal never merge, and part-done work must match in its
## flags and averages in its hours. Bundling items (sticks) merge
## across trees and tiers when equally dry (Bundles). Food of very different freshness
## merges only by hand (Inventory.add checks Spoilage.close).
static func same_kind(a: Dictionary, b: Dictionary) -> bool:
	if a["item"] != b["item"] or not StackState.same(a, b):
		return false
	if Bundles.is_bundle(a) and Bundles.is_bundle(b):
		return Bundles.same(a, b)   # sticks of any tree, as dry (Bundles; Block, Q820)
	if Quality.tier(a["q"]) != Quality.tier(b["q"]):
		return false
	if str(a.get("tint", "")) != str(b.get("tint", "")):
		return false   # painted hides stay apart (Paint.tint)
	if not Dyes.same(a, b):
		return false   # stained and dyed cloth stays apart (Dyes)
	if Pickling.is_pickled(a) != Pickling.is_pickled(b):
		return false   # pickled food stays apart from fresh (Pickling)
	if not Stews.same(a, b):
		return false   # stews of different pots stay apart (Stews)
	if Salting.is_salted(a) != Salting.is_salted(b):
		return false   # salted meat, fish and hides stay apart from fresh (Salting)
	if not FishFrames.same(a, b):
		return false   # raw fish of different species, and split fish, stay apart (FishFrames)
	if str(a.get("hammered", "")) != str(b.get("hammered", "")):
		return false   # cast pieces hammered under a trip hammer stay apart (Machines)
	if absf(float(a.get("tin", -1.0)) - float(b.get("tin", -1.0))) > 0.000001:
		return false   # bronze of different tin shares stays apart (Smelting.tin_in, question 3467)
	if absf(float(a.get("arsenic", -1.0)) - float(b.get("arsenic", -1.0))) > 0.000001:
		return false   # and arsenical copper of different arsenic shares (Arsenic)
	if SoakingJars.oak_tanned(a) != SoakingJars.oak_tanned(b):
		return false   # oak-tanned leather and fur stay apart from brain-tanned (SoakingJars)
	if (a.get("state", {}) as Dictionary).get("plies", 0) != (b.get("state", {}) as Dictionary).get("plies", 0):
		return false   # a snare or net tied from twine stays apart from one of cord (Cords)
	if not Domestication.same(a, b):
		return false   # saved grain seed lines stay apart (Domestication)
	return _materials_key(a) == _materials_key(b)


static func _materials_key(st: Dictionary) -> String:
	var k := ""
	for p in st.get("state", {}).get("parts", []):
		k += "%s/%s;" % [p["material"], p["condition"]]
	return k


static func unit_weight(item_id: String) -> float:
	return float(GameData.item(item_id).get("weight", 0.0))


static func stack_weight(st: Variant) -> float:
	if st == null:
		return 0.0
	var w := unit_weight(st["item"]) * int(st["count"])
	w += float(st.get("water_l", 0.0))   # a filled water container: 1 l = 1 kg
	for c in st.get("contents", []):
		w += stack_weight(c)
	for c in st.get("hangs", []):
		w += stack_weight(c)
	w += Stews.bowl_weight(st)   # a portion of stew carries its bowl (question 2004)
	return w


static func weight(inv: Dictionary) -> float:
	var w := 0.0
	for a in AREAS + ["offhand", "map"]:
		for st in inv.get(a, []):
			w += stack_weight(st)
	for st in inv.get("worn", []):
		w += stack_weight(st)
	return w


static func count_item(inv: Dictionary, item_id: String) -> int:
	var n := 0
	for addr in addresses(inv):
		var st = get_slot(inv, addr)
		if st != null and st["item"] == item_id:
			n += int(st["count"])
	return n


## How many of an item are there to be used up: one with something in it is not
## a part to build with (StackState.filled; Block, 2026-12-28).
static func count_free(inv: Dictionary, item_id: String) -> int:
	var n := 0
	for addr in addresses(inv):
		var st = get_slot(inv, addr)
		if st != null and st["item"] == item_id and not StackState.filled(st):
			n += int(st["count"])
	return n


## Every occupied slot as [addr, stack].
static func stacks(inv: Dictionary) -> Array:
	var out := []
	for addr in addresses(inv):
		var st = get_slot(inv, addr)
		if st != null:
			out.append([addr, st])
	return out


## `stacks` with the tools hanging on the worn belt too: what to look through
## for a tool to work with. Parts and stock are counted by `stacks`, so nothing
## on the belt is ever used up.
static func with_belt(inv: Dictionary) -> Array:
	var out := stacks(inv)
	var hung := Belt.hangs(inv)
	for i in hung.size():
		if hung[i] != null and not Belt.is_pouch(str(hung[i]["item"])):
			out.append(["belt:%d" % i, hung[i]])
	return out


static func _area_addrs(inv: Dictionary, area: String) -> Array[String]:
	var out: Array[String] = []
	var n := 0
	match area:
		"pack":
			n = pack(inv).size()
		"pouch":
			n = Belt.pouch_slots(inv).size()
		"store":
			n = (inv.get("store", []) as Array).size()
		_:
			n = (inv[area] as Array).size()
	for i in n:
		out.append("%s:%d" % [area, i])
	return out


## Empty-slot order used when something is picked up or gathered: everything
## fills the hotbar first until it is full, then the back container, then belt
## pouches (asked for by Kyle, 2026-12-20; materials used to go to the basket
## first). A basket or other back container goes on the back first.
static func _auto_order(inv: Dictionary, item_id: String) -> Array[String]:
	var order: Array[String] = []
	if GameData.item(item_id).get("category", "") == "container":
		order.append("back:0")
	if Maps.is_live(item_id) and inv.has("map"):
		order.append(MAP_SLOT)   # a minimap map picked up goes in the empty map slot first
	var areas: Array[String] = ["hotbar", "pack", "pouch"]
	if BagRules.wants_bag(inv, item_id):   # the player's switch or filter
		areas = ["pack", "pouch", "hotbar"]
	for area in areas:
		order.append_array(_area_addrs(inv, area))
	return order


## Add as much of `st` as fits: first topping up matching stacks (hotbar, then
## basket), then empty slots. Returns how many units were added; `st` itself
## is not changed.
static func add(inv: Dictionary, st: Dictionary) -> int:
	var left := int(st["count"])
	if left <= 0:
		return 0
	var added := 0
	var lim := stack_limit(st["item"])
	# A bundle hands its sticks over in order, so each part placed takes the
	# next ones (Bundles); `st` itself still isn't changed.
	var bundle := Bundles.is_bundle(st)
	var rest: Dictionary = st.duplicate(true) if bundle else st
	for addr in _area_addrs(inv, "hotbar") + _area_addrs(inv, "pack") + _area_addrs(inv, "pouch"):
		var cur = get_slot(inv, addr)
		if cur == null or left <= 0 or not same_kind(cur, st) or not Spoilage.close(cur, st):
			continue
		var n := mini(lim - int(cur["count"]), left)
		if n > 0:
			_merge(cur, rest, n)
			if bundle:
				Bundles.drop_front(rest, n, true)
			left -= n
			added += n
	for addr in _auto_order(inv, st["item"]):
		if left <= 0:
			break
		if get_slot(inv, addr) != null:
			continue
		var piece := _piece(rest, mini(left, lim))
		if refuse(inv, addr, piece) != "":
			continue
		_put(inv, addr, piece)
		left -= int(piece["count"])
		added += int(piece["count"])
		if bundle:
			Bundles.drop_front(rest, int(piece["count"]), true)
	return added


## Add n units of `src`'s kind to `dst` (a slot's stack, or a pile on the
## ground: GroundSpots), as merging in the inventory does.
static func merge_stack(dst: Dictionary, src: Dictionary, n: int) -> void:
	_merge(dst, src, n)


## Add n units of `src`'s kind to `dst`: quality, freshness (decided by Block)
## and every kind of part-done progress average by count (StackState).
static func _merge(dst: Dictionary, src: Dictionary, n: int) -> void:
	var have := int(dst["count"])
	StackState.average(dst, src, have, n)
	if Bundles.is_bundle(dst) and Bundles.is_bundle(src):
		Bundles.merge(dst, src, n)   # the tally, count and average quality
		return
	dst["q"] = _avg(dst["q"], have, src["q"], n)
	SeaBlooms.merge(dst, src, have, n)   # a bloom's poison averages too, so it can't be told apart
	dst["count"] = have + n


static func _avg(qa: float, na: int, qb: float, nb: int) -> float:
	if qa < 0.0 or qb < 0.0:
		return qa
	return (qa * na + qb * nb) / float(na + nb)


static func _piece(st: Dictionary, n: int) -> Dictionary:
	if Bundles.is_bundle(st):
		return Bundles.piece(st, n)   # the next n sticks of a bundle
	var p := st.duplicate(true)
	p["count"] = n
	return p


## n units of a stack as a stack of their own (`st` unchanged): a bundle
## gives its next n sticks (Bundles).
static func piece_of(st: Dictionary, n: int) -> Dictionary:
	return _piece(st, n)


## Take n units off the front of a stack in place (a slot's, or a pile on
## the ground: GameAuthority._pickup), keeping a bundle's tally right.
static func drop_front(st: Dictionary, n: int) -> void:
	if Bundles.is_bundle(st):
		Bundles.drop_front(st, n)
	else:
		st["count"] = int(st["count"]) - n


## Remove n units from a slot; returns the removed piece ({} if nothing).
static func remove(inv: Dictionary, addr: String, n: int) -> Dictionary:
	var cur = get_slot(inv, addr)
	if cur == null or n <= 0:
		return {}
	n = mini(n, int(cur["count"]))
	var piece := _piece(cur, n)
	drop_front(cur, n)
	if int(cur["count"]) <= 0:
		_put(inv, addr, null)
	return piece


## Remove n units of an item from anywhere (basket first, hotbar last).
static func take_item(inv: Dictionary, item_id: String, n: int) -> Array:
	var removed := []
	var addrs := addresses(inv)
	addrs.reverse()
	for addr in addrs:
		if n <= 0:
			break
		var st = get_slot(inv, addr)
		if st != null and st["item"] == item_id and not StackState.filled(st):
			var p := remove(inv, addr, n)
			n -= int(p["count"])
			removed.append(p)
	return removed


## Move `count` units (-1 = all) from one slot to another: merge into a
## compatible stack, move into an empty slot, or swap two whole stacks.
## Returns "" on success or the reason it was refused.
## With `dry` it only answers whether the move would work (DragHints).
static func move(inv: Dictionary, from: String, to: String, count := -1, dry := false) -> String:
	if count == 0 or count < -1:
		return "Choose a positive number of items to move."
	if not valid_address(inv, from) or not valid_address(inv, to):
		return "No such slot."
	if from == to:
		return ""
	var src = get_slot(inv, from)
	if src == null:
		return "Nothing there."
	if (from == "back:0" and area_of(to) == "pack") or (to == "back:0" and area_of(from) == "pack"):
		return "The basket can't go inside itself."
	# Taking the worn belt away also removes the addresses of its loops
	# and pouches. Refuse both directions before touching either stack.
	var belt_addr := "worn:%d" % WORN_SLOTS.find("belt")
	if (from == belt_addr and area_of(to) in ["belt", "pouch"]) or (to == belt_addr and area_of(from) in ["belt", "pouch"]):
		return "The belt can't go inside itself."
	var n := int(src["count"]) if count == -1 else mini(count, int(src["count"]))
	if n <= 0:
		return "Nothing there."
	var dst = get_slot(inv, to)
	if dst == null:
		var piece := _piece(src, n)
		var why := refuse(inv, to, piece)
		if why != "":
			return why
		if dry:
			return ""
		remove(inv, from, n)
		_put(inv, to, piece)
		return ""
	if same_kind(dst, src):
		var space := stack_limit(src["item"]) - int(dst["count"])
		if space <= 0:
			return "That stack is full."
		if dry:
			return ""
		var k := mini(space, n)
		_merge(dst, src, k)
		remove(inv, from, k)
		return ""
	if n != int(src["count"]):
		return "Split into an empty slot."
	# Swap whole stacks.
	var why_a := refuse(inv, to, src)
	var why_b := refuse(inv, from, dst)
	if why_a != "" or why_b != "":
		return why_a if why_a != "" else why_b
	if dry:
		return ""
	_put(inv, to, src)
	_put(inv, from, dst)
	return ""


## Shift-click: send a whole stack between the hotbar and the basket (or a
## basket to/from the back), topping up matching stacks first. With storage
## open (a view with "store"), it goes between your own slots and the
## storage instead. "" on success.
static func quick_move(inv: Dictionary, from: String) -> String:
	var st = get_slot(inv, from)
	if st == null:
		return "Nothing there."
	var targets: Array[String] = []
	if inv.has("store"):
		if area_of(from) == "store":
			targets = _area_addrs(inv, "pack") + _area_addrs(inv, "hotbar")
		else:
			targets = _area_addrs(inv, "store")
	else:
		match area_of(from):
			"hotbar", "pack":
				var wa := worn_addr(st["item"])
				if GameData.item(st["item"]).get("wear", "") == "back" and inv["back"][0] == null:
					targets = ["back:0"]
				elif Maps.is_live(str(st["item"])) and valid_address(inv, MAP_SLOT) and get_slot(inv, MAP_SLOT) == null:
					targets = [MAP_SLOT]   # put the map in the map slot
				elif wa != "" and get_slot(inv, wa) == null:
					targets = [wa]   # put clothing on
				elif area_of(from) == "hotbar":
					targets = _area_addrs(inv, "pack")
				else:
					targets = _area_addrs(inv, "hotbar")
			"back", "offhand", "map", "belt":
				targets = _area_addrs(inv, "hotbar") + _area_addrs(inv, "pack")
			"pouch":
				targets = _area_addrs(inv, "pack") + _area_addrs(inv, "hotbar")
			"worn":
				targets = _area_addrs(inv, "pack") + _area_addrs(inv, "hotbar")   # take it off
	if targets.is_empty():
		return "You have no basket on your back."
	var moved := false
	for to in targets:
		var dst = get_slot(inv, to)
		if dst != null and same_kind(dst, st) and int(dst["count"]) < stack_limit(st["item"]):
			move(inv, from, to)
			moved = true
			st = get_slot(inv, from)
			if st == null:
				return ""
	for to in targets:
		if get_slot(inv, to) == null and move(inv, from, to) == "":
			return ""
	return "" if moved else "No room there."


## " (fresh oak)" for a raw item's first part, leaving out a word the name
## already says: "Hare pelt (scraped)" is not followed by "(scraped hare)"
## (the Stone Age playtest, 2026-12-24); "" when both words are in the name.
static func _part_tag(title: String, condition: String, material: String) -> String:
	var said := {}
	for w in title.to_lower().replace("(", " ").replace(")", " ").replace(",", " ").split(" ", false):
		said[w] = true
	var words := PackedStringArray()
	if condition != "" and not said.has(condition.replace("_", "-")) and not said.has(condition):
		words.append(condition)
	if material != "" and not said.has(material):
		words.append(material)
	return "" if words.is_empty() else " (%s)" % " ".join(words)


## Short label for lists and tooltips.
static func label(st: Variant) -> String:
	if st == null:
		return "-"
	var d := GameData.item(st["item"])
	var s: String = Spoilage.display_name(st, ItemDefs.stack_name(st))
	if d.get("stage", "") == "raw":
		var parts: Array = st.get("state", {}).get("parts", [])
		if Bundles.mixed(st):
			s += " (%s, mixed wood)" % Bundles.dryness_of(st)
		elif not ItemDefs.by_material(st).is_empty():
			s += " (%s)" % str(parts[0]["condition"]).replace("_", "-")   # the name says the stone already
		elif not parts.is_empty() and not (Spoilage.is_spoiling(st) and str(parts[0]["condition"]) == "fresh"):
			var md := GameData.material(parts[0]["material"])
			s += _part_tag(s, str(parts[0]["condition"]), (md.get("name", "") as String).get_slice(" ", 0).to_lower())
	# A name that says "(fresh)" loses it when the spoil tag below says
	# "(fresh, 24 h)" (the Stone Age playtest, 2026-12-24).
	if Spoilage.tag(st).begins_with(" (fresh,"):
		s = s.replace(" (fresh)", "")
	if int(st["count"]) > 1:
		s += " x%d" % int(st["count"])
	s += FishFrames.tag(st) + Spoilage.tag(st) + Paint.tint_tag(st) + Dyes.tag(st) + Domestication.tag(st) + PoorBatch.tag(st)
	if float(st["q"]) >= 0.0:
		s += " (%s %d)" % [Quality.tier(st["q"]), roundi(st["q"])]
	if bool(st.get("hardened", false)):
		s += " [fire-hardened]"
	s += WoodFinish.tag(st)
	if st.has("dur"):
		s += " %d/%d" % [int(st["dur"]), Durability.max_of(st)]
	if st.has("contents"):
		s += " [%d/%d]" % [used_slots(st), (st["contents"] as Array).size()]
	if float(st.get("water_l", 0.0)) > 0.0:
		s += " [%s %s]" % [Units.volume(float(st["water_l"])), Liquids.name_of(st)]
	if Sealing.leaks(st):
		s += " (unsealed: leaks)"
	if st.has("lid"):
		s += " (lidded)"
	s += FirePots.tag(st)
	s += Souring.tag(st) + Pickling.tag(st) + Salting.tag(st) + BrineJars.tag(st) + Dairy.tag(st) + Stews.tag(st)
	return s


static func used_slots(container: Dictionary) -> int:
	var used := 0
	for c in container.get("contents", []):
		if c != null:
			used += 1
	return used
