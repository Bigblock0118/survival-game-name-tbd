extends RefCounted
## Smoke checks for how far a laid sod or dirt block reaches over a gap (Block,
## question 105602, 2026-12-29: "beam past about 3 m", then two blocks): a
## block set over air needs a block that stands within two blocks along its
## row, so a gap up to four blocks clear roofs with earth alone and a wider one
## needs a beam or post. Only the placing is checked: earth already laid, or
## the wall under it dug away, stays. Own file, found by the step finder: `t`
## is the smoke test.


static func run(t) -> void:
	print("-- earth span")
	var site: Vector3i = t._find_flat_site(130, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the earth roofs")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	a.survival_frozen = true
	_flatten(w, site)
	a.settle_all()
	var f := site.y + 1
	var x0 := site.x + 1
	t._clear_inv()
	a.give(1, "sod_block", 40)
	a.give(1, "dirt_block", 10)
	# 1. A gap four blocks clear: two pieces from each wall roof it.
	var z4 := site.z + 1
	_walls(w, x0, 4, z4, f)
	var ok4 := true
	for step in [[x0 + 1, -1], [x0 + 2, -1], [x0 + 4, 1], [x0 + 3, 1]]:
		ok4 = bool(_put(t, a, "sod_block", step[0], z4, f, step[1]).get("ok", false)) and ok4
	t.check(ok4, "a 4 block gap is roofed with sod from both walls (two blocks out each way)")
	t.check(w.get_block(x0 + 2, f + 2, z4) == VoxelDefs.CUT_SOD and w.get_block(x0 + 3, f + 2, z4) == VoxelDefs.CUT_SOD, "the middle two sod blocks are in the roof")
	# 2. A gap five blocks clear: the middle block is three from either wall.
	var z5 := site.z + 5
	_walls(w, x0, 5, z5, f)
	var first := true
	for step in [[x0 + 1, -1], [x0 + 2, -1], [x0 + 5, 1], [x0 + 4, 1]]:
		first = bool(_put(t, a, "sod_block", step[0], z5, f, step[1]).get("ok", false)) and first
	t.check(first, "a 5 block gap takes two sod blocks from each wall")
	var before := Inventory.count_item(a.inventory(1), "sod_block")
	var mid := _put(t, a, "sod_block", x0 + 3, z5, f, -1)
	var why := str(mid.get("error", mid.get("why", mid.get("reason", ""))))
	t.check(not bool(mid.get("ok", false)), "the middle sod block of a 5 block gap is refused")
	t.check(why.contains("reaches only") and why.contains("hewn beam"), "and it says the reach and to lay a hewn beam (%s)" % str(mid))
	t.check(w.get_block(x0 + 3, f + 2, z5) == VoxelDefs.AIR and Inventory.count_item(a.inventory(1), "sod_block") == before, "nothing is set and nothing is used up")
	# The preview shows the same refusal in red, and green where it can go.
	var near := _aim(t, a, "sod_block", x0 + 3, z5, f, -1)
	t.check(not near.is_empty() and not bool(near["ok"]) and str(near["text"]).contains("reaches only"),
		"the preview of the middle block is red and says why (%s)" % str(near.get("text", "none")))
	var z6 := site.z + 3
	_walls(w, x0, 5, z6, f)
	var green := _aim(t, a, "sod_block", x0 + 1, z6, f, -1)
	t.check(not green.is_empty() and bool(green["ok"]) and str(green["kind"]) == "block", "a block one out from a wall previews green")
	# 3. Dirt blocks follow the same rule.
	var dirt := _put(t, a, "dirt_block", x0 + 3, z5, f, -1)
	t.check(not bool(dirt.get("ok", false)), "a dirt block is refused there too")
	# 4. A post of laid earth under the middle holds it: the roof closes.
	for y in range(f, f + 2):
		w.set_block(x0 + 3, y, z5, VoxelDefs.CUT_SOD)
	a.settle_all()
	var onpost := _put(t, a, "sod_block", x0 + 3, z5, f, -1)
	t.check(bool(onpost.get("ok", false)), "with a post under the middle, the roof closes (%s)" % str(onpost))
	# 5. Earth already laid never falls: dig the wall away from the 4 block roof.
	for y in range(f, f + 3):
		w.set_block(x0, y, z4, VoxelDefs.AIR)
	a.settle_all()
	t.check(w.get_block(x0 + 1, f + 2, z4) == VoxelDefs.CUT_SOD and w.get_block(x0 + 2, f + 2, z4) == VoxelDefs.CUT_SOD, "taking a wall away leaves the earth roof where it is")
	# 6. A wide roof that is already there (an old save) stays too.
	var z7 := site.z + 8
	for x in range(x0, x0 + 8):
		w.set_block(x, f + 2, z7, VoxelDefs.CUT_SOD)
	a.settle_all()
	var kept := 0
	for x in range(x0, x0 + 8):
		if w.get_block(x, f + 2, z7) == VoxelDefs.CUT_SOD:
			kept += 1
	t.check(kept == 8, "an 8 block earth roof laid before the rule stays up (%d of 8)" % kept)
	# 7. On solid ground or on a wall top, earth is never checked for its reach.
	var z9 := site.z + 11
	a.update_player_position(1, Vector3(x0 + 0.5, f, z9 + 3.5))
	t._select("sod_block")
	var on_ground := a.request_place(1, t._addr_of("sod_block"), t._top_target(Vector3i(x0, f - 1, z9)))
	t.check(bool(on_ground.get("ok", false)), "sod on solid ground is placed (%s)" % str(on_ground))
	var ground_ghost := PlaceGhost.plan(a, 1, Inventory.held(a.inventory(1)), t._top_target(Vector3i(x0 + 2, f - 1, z9)))
	t.check(ground_ghost.is_empty(), "earth aimed at solid ground shows no preview, as before")
	var on_wall := _put(t, a, "sod_block", x0 + 6, z5, f + 1, 0)
	t.check(bool(on_wall.get("ok", false)), "sod on top of a wall is placed (%s)" % str(on_wall))
	a.survival_frozen = false


## Laid sod walls three high at x0 and x0 + gap + 1 along row z.
static func _walls(w: VoxelWorld, x0: int, gap: int, z: int, f: int) -> void:
	for y in range(f, f + 3):
		w.set_block(x0, y, z, VoxelDefs.CUT_SOD)
		w.set_block(x0 + gap + 1, y, z, VoxelDefs.CUT_SOD)


## The preview for `item` aimed at the cell (x, f + 2, z) from the side of its neighbour.
static func _aim(t, a: GameAuthority, item: String, x: int, z: int, f: int, from_dx: int) -> Dictionary:
	var at := Vector3i(x, f + 2, z)
	a.update_player_position(1, Vector3(at.x + 0.5, f, z + 3.5))
	t._select(item)
	return PlaceGhost.plan(a, 1, Inventory.held(a.inventory(1)), t._side_target(at + Vector3i(from_dx, 0, 0), Vector3i(-from_dx, 0, 0)))


## Place `item` at (x, f + 2, z) from the side of its neighbour at x + from_dx
## (-1: the neighbour is to the west). from_dx 0: onto the top of the block under it.
static func _put(t, a: GameAuthority, item: String, x: int, z: int, f: int, from_dx: int) -> Dictionary:
	var at := Vector3i(x, f + 2, z)
	a.update_player_position(1, Vector3(at.x + 0.5, f, z + 3.5))
	t._select(item)
	var addr: String = t._addr_of(item)
	if from_dx == 0:
		return a.request_place(1, addr, t._top_target(at - Vector3i(0, 1, 0)))
	return a.request_place(1, addr, t._side_target(at + Vector3i(from_dx, 0, 0), Vector3i(-from_dx, 0, 0)))


static func _flatten(w: VoxelWorld, site: Vector3i) -> void:
	for x in range(-3, 14):
		for z in range(-3, 14):
			for y in range(site.y + 1, site.y + 9):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
