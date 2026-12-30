extends RefCounted
## Smoke checks for the quickest first house (round 3 of simpler building,
## Block, 2026-12-28): a ring of sod blocks and a sod roof, with a doorway and
## no recipe, is a Solid shelter; crafted blocks can't roof a gap on their own
## and the refusal says to lay a beam.
## Own file, found by the step finder: `t` is the smoke test.

const RING := [Vector3i(-1, 0, -1), Vector3i(0, 0, -1), Vector3i(1, 0, -1), Vector3i(-1, 0, 0),
	Vector3i(1, 0, 0), Vector3i(-1, 0, 1), Vector3i(0, 0, 1), Vector3i(1, 0, 1)]


static func run(t) -> void:
	print("-- earth house")
	var site: Vector3i = t._find_flat_site(130, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the earth house")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_flatten(w, site)
	a.settle_all()
	var f := site.y + 1
	var c := Vector3i(site.x + 3, f, site.z + 2)
	# Sod blocks: a ring two high, a doorway on the south side, a roof of nine.
	t._clear_inv()
	var refused := 0
	for y in [f, f + 1]:
		for r in RING:
			if r == Vector3i(0, 0, 1):
				continue   # the doorway, two blocks high
			if not _put(t, a, w, "sod_block", Vector3i(c.x + r.x, y, c.z + r.z)):
				refused += 1
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if not _put(t, a, w, "sod_block", Vector3i(c.x + dx, f + 2, c.z + dz)):
				refused += 1
	a.settle_all()
	t.check(refused == 0, "sod blocks place as walls and a roof with no recipe and nothing under the middle (%d refused)" % refused)
	var ev := Shelters.evaluate(w, Vector3(c.x + 0.5, f, c.z + 0.5))
	t.check(str(ev.get("class", "")) in ["shelter", "solid_shelter"],
		"a sod ring with a doorway and a sod roof is a shelter without a door (%s)" % str(ev.get("class", "")))
	# Cut-stone blocks: a ring of walls two blocks out, a roof ring on it.
	# A roof block beside it reaches one block (stone), so the next ring is fine
	# but the middle, two blocks from the nearest wall, still needs a beam
	# (Block, 2026-12-28, question 114701: crafted blocks reach past what holds them).
	_flatten(w, site)
	a.settle_all()
	t._clear_inv()
	var ring2: Array = []
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			if maxi(absi(dx), absi(dz)) == 2:
				ring2.append(Vector3i(dx, 0, dz))
	for r in ring2:
		_put(t, a, w, "stone_block", Vector3i(c.x + r.x, f, c.z + r.z))
	for r in ring2:
		_put(t, a, w, "stone_block", Vector3i(c.x + r.x, f + 1, c.z + r.z))
	for r in RING:
		t.check(_put(t, a, w, "stone_block", Vector3i(c.x + r.x, f + 1, c.z + r.z)),
			"a cut-stone roof block one block past a wall places without a beam %s" % str(r))
	var why := _why(t, a, w, "stone_block", Vector3i(c.x, f + 1, c.z))
	t.check(why.contains("lay a hewn beam"), "a cut-stone block two blocks from any wall says to lay a beam across (%s)" % why)
	# A building block says what it is for on the right-click line.
	for item in ["sod_block", "dirt_block", "stone_block", "log_block", "plank_block", "brick_block", "mud_brick_block", "wattle_daub_block"]:
		t.check(str(GameData.item(item).get("place_hint", "")) != "", "%s carries a place hint" % item)
	_flatten(w, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _flatten(w: VoxelWorld, site: Vector3i) -> void:
	for x in range(-3, 12):
		for z in range(-3, 9):
			for y in range(site.y + 1, site.y + 9):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)


## Where `item` can be aimed to set it into block `b`: the top of the block
## below, or the side of a neighbour.
static func _targets(t, w: VoxelWorld, b: Vector3i) -> Array:
	var out: Array = []
	var below := b - Vector3i(0, 1, 0)
	if w.get_block(below.x, below.y, below.z) != VoxelDefs.AIR:
		out.append(t._top_target(below))
	for n in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var nb: Vector3i = b + n
		if w.get_block(nb.x, nb.y, nb.z) != VoxelDefs.AIR:
			out.append(t._side_target(nb, -n))
	return out


static func _put(t, a: GameAuthority, w: VoxelWorld, item: String, b: Vector3i) -> bool:
	a.give(1, item, 1)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	t._select(item)
	var addr: String = t._addr_of(item)
	for tg in _targets(t, w, b):
		if a.request_place(1, addr, tg).get("ok", false):
			return true
	return false


## The reason the last aim at `b` is refused ("" when it would place).
static func _why(t, a: GameAuthority, w: VoxelWorld, item: String, b: Vector3i) -> String:
	a.give(1, item, 1)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	t._select(item)
	var addr: String = t._addr_of(item)
	var why := ""
	var targets := _targets(t, w, b)
	if targets.is_empty():
		# Nothing to aim at: aim at the air block's own face from above.
		targets.append(t._top_target(b - Vector3i(0, 1, 0)))
	for tg in targets:
		var r := a.request_place(1, addr, tg)
		if r.get("ok", false):
			return ""
		why = str(r.get("reason", ""))
	return why
