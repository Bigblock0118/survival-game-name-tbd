class_name LeafLitter
extends RefCounted
## Leaf litter (M5, first draft): last autumn's dry leaves on the ground under
## broadleaf trees, gathered by hand (E on the ground) for bedding. A block
## that was raked keeps the game time in its per-block data and gives litter
## again once it has built back up. Numbers in data/plants.json "leaf_litter".

const DATA_KEY := "litter_taken"


static func cfg() -> Dictionary:
	return GameData.plants_cfg("leaf_litter")


## Is ground block b (its top face open) under a broadleaf tree?
static func under_trees(a: GameAuthority, b: Vector3i) -> bool:
	var c := cfg()
	# A half-height step is ground too (hills rise 0.5 m at a time, so much of
	# the ground under trees is one): `get_block` reads it as cells, which
	# gave no litter on any slope (found in the bug check, 2026-12-21). Not
	# the bed of the shallows, which is a half block with water over it.
	var ground := a.world.ground_block(b.x, b.y, b.z)
	if not VoxelDefs.solid(ground) or a.world.is_wet_half(b.x, b.y, b.z) or a.world.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
		return false
	var sp: Array = c.get("species", [])
	for t in a.entities.near(Vector3(b) + Vector3(0.5, 1.0, 0.5), float(c.get("radius_m", 0.0)), "tree"):
		if sp.has((t as Dictionary).get("species", "")):
			return true
	return false


## Hours until raked ground under trees has litter again (0 = it has some now).
static func hours_left(a: GameAuthority, b: Vector3i) -> float:
	var d := a.world.get_block_data(b, DATA_KEY)
	if d.is_empty():
		return 0.0
	return maxf(0.0, float(d[1]) + float(cfg().get("regrow_days", 1.0)) * 24.0 - a.clock.hours)


static func gather(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	var left := hours_left(a, b)
	if left > 0.0:
		return a._fail(pid, "This ground was raked clean; more leaves gather here in about %d game hours." % ceili(left))
	var item: String = cfg().get("item", "leaf_litter")
	var why := a._room_for(pid, item)
	if why != "":
		return a._fail(pid, why)
	var n := a.give(pid, item, int(cfg().get("yield", 1)))
	a.world.set_block_data(b, DATA_KEY, true, a.clock.hours)
	a.feedback.emit(pid, "You scrape together an armful of dry leaves.")
	return {"ok": true, "action": "gather", "item": item, "count": n, "block": b}
