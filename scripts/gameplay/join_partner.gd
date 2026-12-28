class_name JoinPartner
extends RefCounted
## The part a two-handed join is waiting for, found in what the player carries
## (Block, 2026-12-28: players should see how to start a craft). With one part
## in hand and the off-hand free, the crosshair names the join and holding R
## takes the part into the off-hand, so nobody has to know about F first
## (docs/design/craft-cues.md). Only joins made part by part in the hands
## (`in_hands: joins`) and unfinished pieces: every other recipe can also be
## laid down and picked from a list. The same two parts join when one is
## dragged onto the other in the inventory (`pair`, `join`).

## Where a dragged part can come from or be let go: what the player carries.
const CARRIED := ["hotbar", "pack", "belt", "pouch", "offhand"]


## {"addr", "item", "words"} for the carried part that would join what is held,
## or {} when the off-hand is taken or nothing carried fits.
static func find(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var held = Inventory.held(inv)
	if held == null or Inventory.get_slot(inv, Hands.OFFHAND) != null:
		return {}
	# A piece with only optional parts left is finished by R as it is.
	if HandAssembly.match_recipe(a, pid) != "":
		return {}
	if HandAssembly.is_piece(held):
		return _for_piece(inv, held)
	return _for_part(a, pid, inv, held)


## The line under the crosshair: the carried part that would join, or that the
## two already in the hands do. "" for neither.
static func cue(a: GameAuthority, pid: int) -> String:
	var p := find(a, pid)
	if not p.is_empty():
		return str(p["words"])
	var inv := a.inventory(pid)
	if Inventory.held(inv) == null or Inventory.get_slot(inv, Hands.OFFHAND) == null:
		return ""
	var rid := HandAssembly.match_recipe(a, pid)
	if rid == "" or not HandAssembly.staged(GameData.recipe(rid)) or not bool(HandAssembly.plan(a, pid, rid).get("ok", false)):
		return ""
	return "Join the two"


static func _for_piece(inv: Dictionary, held: Dictionary) -> Dictionary:
	var r := GameData.recipe(str(held["piece"]["rid"]))
	var sel := Inventory.selected_addr(inv)
	for j in range(int(held["piece"]["next"]), HandAssembly.joins(r).size()):
		for pair_ in Inventory.stacks(inv):
			if str(pair_[0]) != sel and HandAssembly._part_fits(HandAssembly._join_uses(r, j), pair_[1]):
				var words := HandAssembly._join_words(r, j)
				return {"addr": str(pair_[0]), "item": str(pair_[1]["item"]), "words": words.left(1).to_upper() + words.substr(1)}
		if HandAssembly._join_required(r, j, held["piece"]["wp"]):
			break
	return {}


static func _for_part(a: GameAuthority, pid: int, inv: Dictionary, held: Dictionary) -> Dictionary:
	var sel := Inventory.selected_addr(inv)
	var best := {}
	var best_rank := 1 << 30
	for pair_ in Inventory.stacks(inv):
		if str(pair_[0]) == sel or HandAssembly.is_piece(pair_[1]):
			continue
		var other: Dictionary = pair_[1]
		for side in [[held, other], [other, held]]:
			var rank := _rank(a, pid, side[0], side[1])
			if rank < best_rank:
				best_rank = rank
				best = {"addr": str(pair_[0]), "item": str(other["item"]),
					"words": "Join with %s" % ItemDefs.item_name(str(other["item"])).to_lower()}
	return best


## How good a start `part` onto `stock` is, lower first: the recipe last made
## from this stock, then the earliest in the game. 1 << 30 when they don't join.
static func _rank(a: GameAuthority, pid: int, stock: Dictionary, part: Dictionary) -> int:
	var best := 1 << 30
	for rid: String in HandAssembly._index().get(str(stock["item"]), {}):
		var r := GameData.recipe(rid)
		if not HandAssembly.staged(r) or not HandAssembly.stock_ok(r, rid, stock) \
				or not HandAssembly._part_fits(HandAssembly._join_uses(r, 0), part):
			continue
		best = mini(best, -1 if CraftChoices.last_pick(a, pid, str(r["input"])) == rid else CraftOrder.recipe_step(rid))
	return best


static func _piece_takes(piece: Dictionary, part: Dictionary) -> bool:
	var r := GameData.recipe(str(piece["piece"]["rid"]))
	for j in range(int(piece["piece"]["next"]), HandAssembly.joins(r).size()):
		if HandAssembly._part_fits(HandAssembly._join_uses(r, j), part):
			return true
		if HandAssembly._join_required(r, j, piece["piece"]["wp"]):
			break
	return false


## For a stack dragged from `from` and let go on `to`: {"main", "off"}, the
## address of what goes in each hand, or {} when the two don't join.
static func pair(a: GameAuthority, pid: int, from: String, to: String) -> Dictionary:
	var inv := a.inventory(pid)
	if from == to or not CARRIED.has(Inventory.area_of(from)) or not CARRIED.has(Inventory.area_of(to)):
		return {}
	var x: Variant = Inventory.get_slot(inv, from)
	var y: Variant = Inventory.get_slot(inv, to)
	if x == null or y == null or Inventory.same_kind(x, y):
		return {}
	var best := {}
	var best_rank := 1 << 30
	for side in [[to, from, y, x], [from, to, x, y]]:   # the slot let go on is tried as the stock first
		var stock: Dictionary = side[2]
		var part: Dictionary = side[3]
		if HandAssembly.is_piece(part):
			continue
		var rank := best_rank
		if HandAssembly.is_piece(stock):
			if _piece_takes(stock, part):
				rank = -2
		else:
			rank = _rank(a, pid, stock, part)
		if rank < best_rank:
			best_rank = rank
			best = {"main": str(side[0]), "off": str(side[1])}
	return best


## Why the two can't be joined now ("" when they can). Nothing is left moved.
static func why_not(a: GameAuthority, pid: int, from: String, to: String) -> String:
	var inv := a.inventory(pid)
	var before := inv.duplicate(true)
	var why := _to_hands(a, pid, from, to)
	inv.merge(before, true)
	return why


## Drag one part onto the other: one to each hand, ready for R. When they
## can't be joined, nothing moves and the reason is said.
static func join(a: GameAuthority, pid: int, from: String, to: String) -> Dictionary:
	var why := why_not(a, pid, from, to)
	if why != "":
		return a._fail(pid, why)
	_to_hands(a, pid, from, to)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "Both parts are in your hands. Hold R to join them.")
	return {"ok": true, "action": "join_parts"}


## Moves the two into the hands; "" when done and they can be worked, else why
## not, with the inventory half moved (callers put it back or know it works).
static func _to_hands(a: GameAuthority, pid: int, from: String, to: String) -> String:
	var p := pair(a, pid, from, to)
	if p.is_empty():
		return "Those two don't join."
	var inv := a.inventory(pid)
	var main := str(p["main"])
	var off := str(p["off"])
	# Something else in the off-hand is put away first.
	if off != Hands.OFFHAND and main != Hands.OFFHAND and Inventory.get_slot(inv, Hands.OFFHAND) != null:
		var free := ""
		for addr in Inventory.addresses(inv):
			if not addr.begins_with("store:") and Inventory.get_slot(inv, addr) == null \
					and Inventory.move(inv, Hands.OFFHAND, addr, -1, true) == "":
				free = addr
				break
		if free == "":
			return "No free slot to put down what is in your off-hand."
		Inventory.move(inv, Hands.OFFHAND, free)
	if off != Hands.OFFHAND:
		var why := Inventory.move(inv, off, Hands.OFFHAND)
		if why != "":
			return why
		if main == Hands.OFFHAND:
			main = off   # the two changed places
	if Inventory.area_of(main) != "hotbar":
		var slot := Inventory.selected_addr(inv)
		for i in Inventory.hotbar_size(inv):
			if inv["hotbar"][i] == null:
				slot = "hotbar:%d" % i
				break
		var why := Inventory.move(inv, main, slot)
		if why != "":
			return why
		main = slot
	inv["sel"] = Inventory.index_of(main)
	var rid := HandAssembly.match_recipe(a, pid)
	if rid == "":
		return "Those two don't join."
	var made := HandAssembly.plan(a, pid, rid)
	return "" if bool(made.get("ok", false)) else str(made.get("why", ""))


## A fresh R with the off-hand free: take the waiting part into it, so the held
## R joins the two. Nothing moves when the join can't be made yet.
static func ready(a: GameAuthority, pid: int) -> Dictionary:
	var p := find(a, pid)
	if p.is_empty():
		return a._fail(pid, CraftWhy.hands(a, pid))
	var inv := a.inventory(pid)
	if Inventory.move(inv, str(p["addr"]), Hands.OFFHAND) != "":
		return a._fail(pid, CraftWhy.hands(a, pid))
	var rid := HandAssembly.match_recipe(a, pid)
	var made := {"ok": false, "why": ""} if rid == "" else HandAssembly.plan(a, pid, rid)
	if not bool(made["ok"]):
		Inventory.move(inv, Hands.OFFHAND, str(p["addr"]))
		return a._fail(pid, str(made["why"]))
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You take the %s in your off-hand." % ItemDefs.item_name(str(p["item"])).to_lower())
	return {"ok": true, "action": "offhand_swap"}
