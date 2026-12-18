extends RefCounted
## Smoke checks for quarter-block terrain (Block's playtest notes, priority 6;
## Block chose half-metre steps): the generator ends dry ground on a
## half-height block where the ground is halfway up a block, stored as one
## byte and read everywhere as a subdivided block (lower 4 cells its full
## block, upper 4 air). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


## A generated half-height grass column with whole grass blocks around it at
## the same top y, far from the other tests' sites. Vector3i(-1, -1, -1) if none.
static func _half_site(w: VoxelWorld) -> Vector3i:
	for z in range(640, 900):
		for x in range(640, 900):
			var y := w.surface_block_y(x, z)
			if not w.is_half_block(x, y, z) or w.ground_block(x, y, z) != VoxelDefs.GRASS:
				continue
			if w.get_block(x, y + 1, z) != VoxelDefs.AIR:
				continue
			return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


static func run(t) -> void:
	print("-- quarter-block terrain: half-height ground in 0.5 m steps")
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var tb := BlockRegistry.tables()
	var hb: PackedInt32Array = tb["half_base"]
	var hv: PackedInt32Array = tb["half_variant"]
	var gh := BlockRegistry.id("grass_half")
	t.check(gh > 0 and gh < BlockRegistry.IDENTITY_MAX and hb[gh] == VoxelDefs.GRASS and hv[VoxelDefs.GRASS] == gh
		and hv[VoxelDefs.DIRT] == BlockRegistry.id("dirt_half") and hv[VoxelDefs.GRANITE] == BlockRegistry.id("granite_half")
		and hv[VoxelDefs.WATER] == 0,
		"half blocks of ground and rock sit in the identity palette (grass_half = %d)" % gh)
	var bh: PackedInt32Array = tb["bed_half_variant"]
	var ht: PackedInt32Array = tb["half_top"]
	var last := 0
	for n in ["granite_half", "limestone_half", "chert_half", "sandstone_half", "shale_half", "copper_ore_half", "sand_bed_half", "gravel_bed_half", "clay_bed_half"]:
		last = maxi(last, BlockRegistry.id(n))
	t.check(last > 0 and last < BlockRegistry.IDENTITY_MAX and hv[VoxelDefs.SAND] == BlockRegistry.id("sand_half")
		and bh[VoxelDefs.SAND] == BlockRegistry.id("sand_bed_half") and ht[bh[VoxelDefs.SAND]] == VoxelDefs.WATER and ht[gh] == VoxelDefs.AIR,
		"rock and water-bed half blocks are in the identity palette too, bed halves topped with water (question 192)")

	# The generator leaves plenty of half-height tops on dry soil, bare rock and
	# water beds (question 192), at no extra memory: half blocks are single bytes.
	var halves := 0
	var tops := 0
	var wet_half := 0
	var dry_bed := 0
	var rock_half := 0
	var rock_halves := []
	for n in ["granite_half", "limestone_half", "chert_half", "sandstone_half", "shale_half", "copper_ore_half"]:
		rock_halves.append(BlockRegistry.id(n))
	var micro_in_gen := 0
	for z in range(512, 1024, 4):
		for x in range(512, 1024, 4):
			var y := w.surface_block_y(x, z)
			tops += 1
			if w.is_half_block(x, y, z):
				halves += 1
				if w.get_block(x, y + 1, z) == VoxelDefs.WATER:
					wet_half += 1
					if w.get_micro(x * 2, y * 2 + 1, z * 2) != VoxelDefs.WATER:
						dry_bed += 1
				elif rock_halves.has(w.get_block_raw(x, y, z)):
					rock_half += 1
	for cz in range(32, 64):
		for cx in range(32, 64):
			for cy in w.size_chunks.y:
				var c := w.chunk_at(Vector3i(cx, cy, cz))
				if not c.modified:
					micro_in_gen += c.micro.size()
	var share := float(halves) / maxf(1.0, float(tops))
	t.report["half_block_share"] = share
	t.check(share > 0.2 and share < 0.7, "about half the dry ground tops out on a half block (%.0f%%)" % (share * 100.0))
	t.check(wet_half > 0 and dry_bed == 0, "river, stream and pond beds step in half metres too, water filling the upper half (%d, %d dry)" % [wet_half, dry_bed])
	t.check(rock_half > 0, "bare rock tops out on half blocks too (%d)" % rock_half)
	t.check(micro_in_gen == 0, "generated half blocks cost no cell storage (%d subdivided blocks in untouched chunks)" % micro_in_gen)

	var s := _half_site(w)
	t.check(s != Vector3i(-1, -1, -1), "found a half-height grass column (%s)" % str(s))
	if s == Vector3i(-1, -1, -1):
		return

	# Reads: SUBDIV through get_block, its own state raw, grass as ground,
	# grass lower cells and air upper cells.
	var cells := w.get_cells(s.x, s.y, s.z)
	t.check(w.get_block(s.x, s.y, s.z) == VoxelDefs.SUBDIV and w.get_block_raw(s.x, s.y, s.z) == gh
		and w.ground_block(s.x, s.y, s.z) == VoxelDefs.GRASS,
		"a half block reads as subdivided, keeps its own state raw and is grass as ground")
	t.check(cells[0] == VoxelDefs.GRASS and cells[3] == VoxelDefs.GRASS and cells[4] == VoxelDefs.AIR and cells[7] == VoxelDefs.AIR
		and w.get_micro(s.x * 2, s.y * 2, s.z * 2) == VoxelDefs.GRASS and w.get_micro(s.x * 2 + 1, s.y * 2 + 1, s.z * 2) == VoxelDefs.AIR,
		"its lower cells are grass and its upper cells air")
	var top := w.ground_height_at(s.x + 0.5, s.z + 0.5, s.y + 3.0)
	t.check(is_equal_approx(top, s.y + 0.5), "the ground stands half a block up it (%.2f for block %d)" % [top, s.y])
	t.check(not w.set_block(s.x, s.y + 3, s.z, VoxelDefs.SUBDIV) and w.get_block(s.x, s.y + 3, s.z) == VoxelDefs.AIR,
		"the subdivided marker can't be written as a block")

	# Movement: the player stands on the half block and steps up 0.5 m from
	# a whole block below without jumping (VoxelMover's step height).
	var mover := VoxelMover.new(w, null)
	mover.half_width = 0.1   # a thin body, so only this column counts
	mover.height = 0.4
	t.check(mover.collides(Vector3(s.x + 0.5, s.y + 0.25, s.z + 0.5)) and not mover.collides(Vector3(s.x + 0.5, s.y + 0.55, s.z + 0.5)),
		"you stand on top of the half block, not inside or above it")
	t.check(VoxelMover.STEP_HEIGHT >= 0.5, "a half-block step is walked up without a jump (step %.2f m)" % VoxelMover.STEP_HEIGHT)

	# Drawing: one 1 m top quad at half height, and sides with their texture
	# shifted up (UV.y 0.5) so the grass edge shows.
	var cc := Vector3i(s.x >> 4, s.y >> 4, s.z >> 4)
	var mesh: Array = ChunkMesher.build(w.snapshot_for_mesh(cc))["opaque"]
	var vv: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var uu: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV]
	var nn: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
	var local := Vector3(s.x & 15, s.y & 15, s.z & 15)
	var top_quad := false
	var shifted_side := false
	for i in range(0, vv.size(), 4):
		var lo := vv[i]
		var hi := vv[i]
		for k in 4:
			lo = lo.min(vv[i + k])
			hi = hi.max(vv[i + k])
		if lo.x < local.x - 0.01 or hi.x > local.x + 1.01 or lo.z < local.z - 0.01 or hi.z > local.z + 1.01:
			continue
		if nn[i].y > 0.9 and is_equal_approx(lo.y, local.y + 0.5) and is_equal_approx(hi.x - lo.x, 1.0) and is_equal_approx(hi.z - lo.z, 1.0):
			top_quad = true
		if absf(nn[i].y) < 0.1 and is_equal_approx(uu[i].y, 0.5) and hi.y <= local.y + 0.51 and lo.y >= local.y - 0.01:
			shifted_side = true
	t.check(top_quad, "the half block is drawn with one whole top face half a block up")
	t.check(shifted_side or w.get_block(s.x + 1, s.y, s.z) != VoxelDefs.AIR, "its sides shift the side texture up to show the grass edge")

	# Tall grass grows on half-height grass, from its real top.
	t.check(TallGrass.stand_y(w, s.x, s.z) in [-1, s.y] and is_equal_approx(TallGrass.stand_base(w, s.x, s.y, s.z), s.y + 0.5),
		"tall grass stands on half-height grass grow from its top")

	# Generated trees on half-height ground stand on its top.
	var on_half := 0
	var floating := 0
	for e in w.generated_entities:
		if str(e.get("type", "")) != "tree":
			continue
		var p: Vector3 = e["pos"]
		var by := floori(p.y - 0.05)
		if w.is_half_block(floori(p.x), by, floori(p.z)):
			on_half += 1
			if not is_equal_approx(p.y, by + 0.5):
				floating += 1
		if on_half > 200:
			break
	t.check(on_half > 0 and floating == 0, "trees on half-height ground stand on it (%d checked, %d floating)" % [on_half, floating])

	# Ground changes keep the height: a half grass block dying back becomes
	# half dirt; a block with no half form becomes cells.
	var g2 := s + Vector3i(0, 0, 0)
	t.check(w.set_ground(g2.x, g2.y, g2.z, VoxelDefs.DIRT) and w.get_block_raw(g2.x, g2.y, g2.z) == BlockRegistry.id("dirt_half"),
		"grass dying back on a half block leaves half-height dirt")
	t.check(w.set_ground(g2.x, g2.y, g2.z, VoxelDefs.LOOSE_DIRT) and w.get_block_raw(g2.x, g2.y, g2.z) == VoxelDefs.SUBDIV
		and w.get_micro(g2.x * 2, g2.y * 2, g2.z * 2) == VoxelDefs.LOOSE_DIRT and w.get_micro(g2.x * 2, g2.y * 2 + 1, g2.z * 2) == VoxelDefs.AIR,
		"a ground change with no half form becomes lower cells, keeping the height")
	w.set_block(g2.x, g2.y, g2.z, gh)

	# Digging a cell turns the half block into real cells, the rest kept.
	t.check(w.set_micro(s.x * 2, s.y * 2, s.z * 2, VoxelDefs.LOOSE_DIRT) and w.get_block_raw(s.x, s.y, s.z) == VoxelDefs.SUBDIV,
		"loosening a cell of a half block turns it into cells")
	var after := w.get_cells(s.x, s.y, s.z)
	t.check(after[0] == VoxelDefs.LOOSE_DIRT and after[1] == VoxelDefs.GRASS and after[3] == VoxelDefs.GRASS and after[4] == VoxelDefs.AIR,
		"the other cells stay as they were (grass below, air above)")
	w.set_block(s.x, s.y, s.z, gh)

	# Tilling a half block is refused until it is levelled (Block, question 190).
	var b := s
	t.check(Farming.wants(a, "digging_stick_refined", {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}),
		"a tilling tool aimed at a half block still goes to farming (to hear why not)")
	var r0 := Farming.till(a, 1, "digging_stick_refined", b)
	t.check(not r0.get("ok", true) and w.get_block_raw(b.x, b.y, b.z) == gh, "tilling half-height grass is refused until it is levelled")
	w.set_block(b.x, b.y, b.z, VoxelDefs.GRASS)
	var strokes := 0
	while w.get_block(b.x, b.y, b.z) != Farming.tilled_id() and strokes < 30:
		var r := Farming.till(a, 1, "digging_stick_refined", b)
		strokes += 1
		if not r.get("ok", false):
			break
	t.check(w.get_block(b.x, b.y, b.z) == Farming.tilled_id(), "once levelled to a whole block it tills (%d strokes)" % strokes)
	w.set_block(b.x, b.y, b.z, gh)

	# A save keeps an edited half block by name.
	var c := w.chunk_at(cc)
	var saved := c.to_save()
	var names: PackedStringArray = saved["palette"]
	t.check(names.has("grass_half"), "a saved chunk names its half blocks (grass_half)")
