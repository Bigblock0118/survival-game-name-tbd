class_name NearPiles
extends RefCounted
## Materials for a craft from the piles lying beside the player (Block,
## 2026-12-28: "pull from nearby GroundSpots piles only (~2.5 m reach), not
## from chests/baskets (keep containers explicit)").
##
## What the player carries is always used first; a pile gives only what is
## still lacking, the nearest pile first. Only things set down on a tidy spot
## count (GroundSpots, "spot"): loose things a tree or a carcass dropped, what
## lies in a chest, basket, rack or fire, and a jar or basket with something in
## it stay where they are. Tools on the ground don't count either: a tool is
## taken in the hand (ToolSwap). Liquids are poured from carried containers.


static func reach_m() -> float:
	return float(CraftChoices.cfg().get("near_piles_m", 2.5))


## The piles in reach, nearest first (then the oldest).
static func piles(a: GameAuthority, pid: int) -> Array:
	if not a.players.has(pid):
		return []
	var at: Vector3 = a.players[pid]["pos"]
	var out: Array = a.entities.near(at, reach_m(), "item").filter(
		func(e: Dictionary) -> bool: return bool(e.get("spot", false)) and not StackState.filled(e))
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var dx := at.distance_squared_to(x["pos"])
		var dy := at.distance_squared_to(y["pos"])
		return dx < dy if dx != dy else int(x["id"]) < int(y["id"]))
	return out


## How many of an item the piles hold; with `dry`, only dry ones.
static func count(a: GameAuthority, pid: int, item_id: String, dry := false) -> int:
	return int(tally(a, pid, dry).get(item_id, 0))


## Everything the piles hold, counted once for a whole list: item id -> count.
static func tally(a: GameAuthority, pid: int, dry := false) -> Dictionary:
	var out := {}
	for e in piles(a, pid):
		if not dry or Fires.stack_dry(GameAuthority.entity_stack(e)):
			var k := str(e["item"])
			out[k] = int(out.get(k, 0)) + int(e.get("count", 1))
	return out


## Take up to n of an item from the piles: the stacks taken.
static func take(a: GameAuthority, pid: int, item_id: String, n: int, dry := false) -> Array:
	var out := []
	for e in piles(a, pid):
		if n <= 0:
			break
		if str(e["item"]) != item_id:
			continue
		var st := GameAuthority.entity_stack(e)
		if dry and not Fires.stack_dry(st):
			continue
		var k := mini(n, int(st["count"]))
		out.append(Inventory.piece_of(st, k))
		n -= k
		if k >= int(st["count"]):
			a.entities.remove(int(e["id"]))
		else:
			Inventory.drop_front(e, k)
			a.entities.changed(int(e["id"]))
	return out
