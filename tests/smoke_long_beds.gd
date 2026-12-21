extends RefCounted
## Smoke checks for two-block beds (Block, 2026-12-20: "leaf litter beds
## should be 2 blocks long, same goes for any other bedding"): leaf litter,
## the cloth blanket and the down bedroll are laid like the reed mat, a foot
## where you aim and a head one block on, away from you. Either end is
## bedding, E on either lies you in the middle, taking up or knocking out
## either end takes the whole bed as one item, old one-block beds still load
## and work, and world generation lays a bed whole (Shapes.stamp_generated,
## for camps). Kept in its own file; run from smoke_test.gd with `t` = the
## smoke test.

const BEDS := ["leaf_litter", "cloth_blanket", "down_bedroll"]


static func run(t, site: Vector3i) -> void:
	print("-- two-block beds")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the bed tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()

	# Data: every bedding item lays a long piece, and the old one-block leaf
	# bedding stays for old saves.
	for item in BEDS:
		var first := ItemDefs.places_shape(item)
		t.check(first >= 0 and BlockRegistry.property(first, "end") == "foot" and BlockRegistry.property(first, "facing") != "",
			"%s lays a two-block bed (%s)" % [item, BlockRegistry.state_name(first)])
	var legacy := BlockRegistry.id("leaf_bedding")
	t.check(legacy >= 0 and legacy < 64 and Shapes.is_bedding(legacy) and BlockRegistry.id_of_saved("leaf_bedding") == legacy,
		"the old one-block leaf bedding keeps its place in the first states and still loads as bedding")
	t.check(BlockRegistry.id_of_saved("down_bedroll") == BlockRegistry.state_of("down_bedroll")
		and BlockRegistry.id_of_saved("cloth_blanket") == BlockRegistry.state_of("cloth_blanket"),
		"a one-block bedroll or blanket from an older save loads as a bed's foot")

	# Lay each bed from the south: foot where aimed, head one block north.
	for k in BEDS.size():
		var item: String = BEDS[k]
		var g := site + Vector3i(k * 2, 0, 1)   # ground under the foot
		var fb := g + Vector3i.UP
		var hb := fb + Vector3i(0, 0, -1)
		var st := Quality.make_stack(item, 1)
		st["q"] = 41.0
		a.give_stack(1, st)
		t._select(item)
		t._stand(Vector3(fb.x + 0.5, fb.y, fb.z + 1.5))
		var r: Dictionary = a.request_place(1, t._addr_of(item), t._top_target(g))
		var fs := w.get_block(fb.x, fb.y, fb.z)
		var hs := w.get_block(hb.x, hb.y, hb.z)
		t.check(r.get("ok", false) and BlockRegistry.property(fs, "end") == "foot" and BlockRegistry.property(hs, "end") == "head"
			and BlockRegistry.type_name(fs) == BlockRegistry.type_name(hs) and BlockRegistry.property(fs, "facing") == "north",
			"%s is laid two blocks long, its head away from you (%s)" % [item, r.get("reason", "")])
		t.check(Shapes.partner_block(w, hb, hs) == fb and Shapes.base_block(w, hb, hs) == fb
			and not w.get_block_data(fb, Shapes.DATA_KEY).is_empty() and w.get_block_data(hb, Shapes.DATA_KEY).is_empty(),
			"%s: the head finds its foot, which keeps the item" % item)
		# Its look meets across the two blocks: the foot reaches its north
		# edge and the head its south edge, and neither is open at the ends.
		var f_end := 1.0
		var f_out := 0.0
		for bx in VoxelDefs.shape_boxes(fs):
			f_end = minf(f_end, bx.position.z)
			f_out = maxf(f_out, bx.end.z)
		var h_end := 0.0
		var h_out := 1.0
		for bx in VoxelDefs.shape_boxes(hs):
			h_end = maxf(h_end, bx.end.z)
			h_out = minf(h_out, bx.position.z)
		t.check(is_zero_approx(f_end) and is_equal_approx(h_end, 1.0) and f_out < 1.0 and h_out > 0.0,
			"%s's two ends join into one piece" % item)
		t.check(Shapes.on_bedding(a, Vector3(fb.x + 0.5, fb.y + 0.1, fb.z + 0.5)) and Shapes.on_bedding(a, Vector3(hb.x + 0.5, hb.y + 0.1, hb.z + 0.5)),
			"%s: both ends are bedding" % item)
		var mid := Vector3(fb.x + 0.5, 0.0, fb.z)
		var lf := Shapes.lie_point(w, fb)
		var lh := Shapes.lie_point(w, hb)
		t.check(lf.is_equal_approx(lh) and is_equal_approx(lf.x, mid.x) and is_equal_approx(lf.z, mid.z) and lf.y > float(fb.y),
			"%s: you lie in its middle, at the same height from either end (%s, %s)" % [item, str(lf), str(lh)])

	# E on the bedroll's head: lie down in the middle and sleep there.
	var vit := a.vitals(1)
	var keep := vit.duplicate(true)
	vit["awake"] = 20.0
	vit["core"] = 37.0
	var rb := site + Vector3i(4, 1, 1)
	var rh := rb + Vector3i(0, 0, -1)
	t._stand(Vector3(rb.x + 1.5, rb.y, rb.z + 0.5))
	var r2: Dictionary = a.request_interact(1, {"kind": "voxel", "micro": Vector3i(rh.x * 2, rh.y * 2, rh.z * 2), "normal": Vector3i(0, 1, 0)})
	t.check(r2.get("ok", false) and bool(vit.get("asleep", false)) and bool(vit.get("bedding", false))
		and float(vit.get("bed_rest", 1.0)) == float(GameData.item("down_bedroll")["bed_rest"])
		and (a.players[1]["pos"] as Vector3).is_equal_approx(Shapes.lie_point(w, rb)),
		"E on a bedroll's head lies you down asleep in its middle (%s)" % r2.get("reason", ""))
	a.request_wake(1)
	for key in keep:
		vit[key] = keep[key]
	for key in ["bedding", "bedding_c", "bed_rest", "asleep"]:
		if not keep.has(key):
			vit.erase(key)

	# A bed needs 2 m of clear, level ground.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("leaf_litter", 1))
	t._select("leaf_litter")
	var g2 := site + Vector3i(-1, 0, 1)
	var block := g2 + Vector3i(0, 1, -1)
	w.set_block(block.x, block.y, block.z, VoxelDefs.LOOSE_DIRT)
	t._stand(Vector3(g2.x + 0.5, g2.y + 1, g2.z + 1.5))
	var r3: Dictionary = a.request_place(1, t._addr_of("leaf_litter"), t._top_target(g2))
	t.check(not r3.get("ok", false) and w.get_block(g2.x, g2.y + 1, g2.z) == VoxelDefs.AIR and t._have("leaf_litter") == 1,
		"a bed isn't laid without room for its length (%s)" % r3.get("reason", ""))
	w.set_block(block.x, block.y, block.z, VoxelDefs.AIR)
	t._clear_inv()

	# Taking up the blanket by its head takes the whole blanket, quality kept.
	var cb := site + Vector3i(2, 1, 1)
	var ch := cb + Vector3i(0, 0, -1)
	a.players[1]["last_swing"] = -100000
	t._stand(Vector3(cb.x + 1.5, cb.y, cb.z + 0.5))
	var r4: Dictionary = Shapes.take_down(a, 1, Vector3i(ch.x * 2, ch.y * 2, ch.z * 2))
	var back = Inventory.get_slot(a.inventory(1), t._addr_of("cloth_blanket"))
	var got: bool = back != null and is_equal_approx(float((back as Dictionary).get("q", 0.0)), 41.0)
	t.check(r4.get("ok", false) and w.get_block(cb.x, cb.y, cb.z) == VoxelDefs.AIR and w.get_block(ch.x, ch.y, ch.z) == VoxelDefs.AIR
		and a.count_item(1, "cloth_blanket") == 1 and got, "taking up a blanket's head takes up the whole blanket, quality kept (%s)" % r4.get("reason", ""))
	t._clear_inv()

	# Digging out the ground under the leaf bed's head: the whole bed falls
	# and lands as one armful of litter.
	var lb := site + Vector3i(0, 1, 1)
	var lh2 := lb + Vector3i(0, 0, -1)
	var under := lh2 + Vector3i.DOWN
	var before := 0
	for id in t.entities.items_near(Vector3(lb) + Vector3(0.5, 0, 0.5), 3.0):
		if t.entities.get_entity(id).get("item", "") == "leaf_litter":
			before += 1
	a.settle_all()
	w.set_block(under.x, under.y, under.z, VoxelDefs.AIR)
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(under * 2 + VoxelDefs.cell_coords(ci))
	a.settle_all()
	var after := 0
	for id in t.entities.items_near(Vector3(lb) + Vector3(0.5, 0, 0.5), 3.0):
		if t.entities.get_entity(id).get("item", "") == "leaf_litter":
			after += 1
			t.entities.remove(id)
	t.check(w.get_block(lb.x, lb.y, lb.z) == VoxelDefs.AIR and w.get_block(lh2.x, lh2.y, lh2.z) == VoxelDefs.AIR and after - before == 1,
		"with the ground under its head dug away the whole leaf bed falls, as one armful (%d)" % (after - before))
	w.set_block(under.x, under.y, under.z, VoxelDefs.GRASS)

	# An old one-block bed (a lone foot, as old saves load) still works alone.
	var ob := site + Vector3i(0, 1, 1)
	w.set_block(ob.x, ob.y, ob.z, BlockRegistry.id_of_saved("down_bedroll"))
	t.check(Shapes.partner_block(w, ob, w.get_block(ob.x, ob.y, ob.z)) == ob and Shapes.on_bedding(a, Vector3(ob.x + 0.5, ob.y + 0.1, ob.z + 0.5))
		and is_equal_approx(Shapes.lie_point(w, ob).x, ob.x + 0.5) and is_equal_approx(Shapes.lie_point(w, ob).z, ob.z + 0.5),
		"an old one-block bedroll is still a bed on its own")
	a.players[1]["last_swing"] = -100000
	t._stand(Vector3(ob.x + 1.5, ob.y, ob.z + 0.5))
	var r5: Dictionary = Shapes.take_down(a, 1, Vector3i(ob.x * 2, ob.y * 2, ob.z * 2))
	t.check(r5.get("ok", false) and w.get_block(ob.x, ob.y, ob.z) == VoxelDefs.AIR and a.count_item(1, "down_bedroll") == 1,
		"an old one-block bedroll is taken up as a bedroll")
	t._clear_inv()

	# World generation (camps) lays a bed whole, keeping the item on its foot,
	# and never leaves a lone head when the foot's block is taken.
	var sb := site + Vector3i(2, 1, 1)
	var sch := w.chunk_at(Vector3i(sb.x >> 4, sb.y >> 4, sb.z >> 4))
	var sch_was := sch.modified
	sch.modified = false
	var made: Array = Shapes.stamp_generated(w, sb, "leaf_litter", Vector3(0, 0, -1))
	var sh := sb + Vector3i(0, 0, -1)
	t.check(made.size() == 2 and BlockRegistry.property(w.get_block(sb.x, sb.y, sb.z), "end") == "foot"
		and BlockRegistry.property(w.get_block(sh.x, sh.y, sh.z), "end") == "head"
		and not w.get_block_data(sb, Shapes.DATA_KEY).is_empty() and not sch.modified,
		"world generation lays a leaf bed whole, as generator output (%d blocks)" % made.size())
	for b in made:
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	w.set_block(sb.x, sb.y, sb.z, VoxelDefs.LOOSE_DIRT)
	made = Shapes.stamp_generated(w, sb, "leaf_litter", Vector3(0, 0, -1))
	t.check(made.is_empty() and w.get_block(sh.x, sh.y, sh.z) == VoxelDefs.AIR, "a generated bed whose foot is taken leaves no lone head")
	w.set_block(sb.x, sb.y, sb.z, VoxelDefs.AIR)
	sch.modified = sch_was or sch.modified

	# Clear what's left.
	for k in BEDS.size():
		for dz in [0, -1]:
			var b := site + Vector3i(k * 2, 1, 1 + dz)
			if VoxelDefs.is_shape(w.get_block(b.x, b.y, b.z)):
				w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()
	a.survival_frozen = false
	a.players[1]["pos"] = saved_pos
