class_name JoinPartner
extends RefCounted
## The part a two-handed join is waiting for, found in what the player carries
## (Block, 2026-12-28: players should see how to start a craft). With one part
## in hand and the off-hand free, the crosshair names the join and holding R
## takes the part into the off-hand, so nobody has to know about F first
## (docs/design/craft-cues.md). Only joins made part by part in the hands
## (`in_hands: joins`) and unfinished pieces: every other recipe can also be
## laid down and picked from a list.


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


static func _for_piece(inv: Dictionary, held: Dictionary) -> Dictionary:
	var r := GameData.recipe(str(held["piece"]["rid"]))
	var sel := Inventory.selected_addr(inv)
	for j in range(int(held["piece"]["next"]), HandAssembly.joins(r).size()):
		var uses := HandAssembly._join_uses(r, j)
		for pair in Inventory.stacks(inv):
			if str(pair[0]) != sel and HandAssembly._part_fits(uses, pair[1]):
				var words := HandAssembly._join_words(r, j)
				return {"addr": str(pair[0]), "item": str(pair[1]["item"]), "words": words.left(1).to_upper() + words.substr(1)}
		if HandAssembly._join_required(r, j, held["piece"]["wp"]):
			break
	return {}


static func _for_part(a: GameAuthority, pid: int, inv: Dictionary, held: Dictionary) -> Dictionary:
	var idx := HandAssembly._index()
	var sel := Inventory.selected_addr(inv)
	var best := {}
	var best_rank := 1 << 30
	for pair in Inventory.stacks(inv):
		if str(pair[0]) == sel or HandAssembly.is_piece(pair[1]):
			continue
		var other: Dictionary = pair[1]
		for side in [[held, other], [other, held]]:
			var stock: Dictionary = side[0]
			for rid: String in idx.get(str(stock["item"]), {}):
				var r := GameData.recipe(rid)
				if not HandAssembly.staged(r) or not HandAssembly.stock_ok(r, rid, stock) \
						or not HandAssembly._part_fits(HandAssembly._join_uses(r, 0), side[1]):
					continue
				# The recipe last made from this stock first, then the earliest in the game.
				var rank := -1 if CraftChoices.last_pick(a, pid, str(r["input"])) == rid else CraftOrder.recipe_step(rid)
				if rank < best_rank:
					best_rank = rank
					best = {"addr": str(pair[0]), "item": str(other["item"]),
						"words": "Join with %s" % ItemDefs.item_name(str(other["item"])).to_lower()}
	return best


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
