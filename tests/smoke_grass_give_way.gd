extends RefCounted
## Smoke checks for tall grass giving way round low plants (Block, question
## 1150: "grass on the eight blocks around a low plant is drawn shorter and
## sparser (looks only; it can still be cut)"): which plants count, the
## stands beside one drawn short with one tuft, across a chunk column's edge
## too, a tall plant and a stand further off left alone, the grass itself
## unchanged, and all of it back when the plant is gone. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- tall grass gives way round low plants")
	var gw: Dictionary = TallGrass.cfg().get("give_way", {})
	t.check(TallGrass.gives_way() and TallGrass.gives_way_to({"type": "plant", "species": "dandelion"}) and TallGrass.gives_way_to({"type": "plant", "species": "plantain"})
		and TallGrass.gives_way_to({"type": "plant", "species": "ramps"}) and not TallGrass.gives_way_to({"type": "plant", "species": "mullein"})
		and not TallGrass.gives_way_to({"type": "plant", "species": "cattail"}) and not TallGrass.gives_way_to({"type": "item", "item": "stick"}),
		"grass gives way to plants no taller than %.1f m (dandelion, plantain, ramps), not to mullein, cattails or things lying about" % float(gw.get("below_m", 0.0)))
	var site: Vector3i = t._find_flat_site(700, 240)
	if site.x < 0:
		t.check(false, "found a grass site for the give-way checks")
		return
	var a: GameAuthority = t.authority
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(site.x + 0.5, site.y + 2.6, site.z + 0.5)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(t.world, a, follow)
	for i in 20000:
		view._process_step(1.0 / 60.0)
		if i > 5 and view._job.is_empty() and view._queue.is_empty() and view._redraw.is_empty() and view._tiles_dirty.is_empty():
			break
	# A stand inside a near column with a two-tuft stand beside it and one two
	# or more blocks off; and a stand on a column's edge with one over the edge.
	var spot := Vector2i.ZERO
	var beside := Vector2i.ZERO
	var off := Vector2i.ZERO
	var cc0 := Vector2i.ZERO
	var found := false
	var edge := Vector2i.ZERO
	var over := Vector2i.ZERO
	var edge_cc := Vector2i.ZERO
	var over_cc := Vector2i.ZERO
	var edge_found := false
	for cc: Vector2i in view._cols:
		var col: Dictionary = view._cols[cc]
		if not col.has("tufts"):
			continue
		var tufts: Dictionary = col["tufts"]
		for at: Vector2i in tufts:
			var lx := posmod(at.x, 16)
			var lz := posmod(at.y, 16)
			if not found and lx >= 3 and lx <= 12 and lz >= 3 and lz <= 12:
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					var far_at := at - d * 2
					if tufts.has(at + d) and (tufts[at + d] as PackedInt32Array).size() >= 6 and tufts.has(far_at) and _same_level(col, at, at + d) and _same_level(col, at, far_at):
						spot = at
						beside = at + d
						off = far_at
						cc0 = cc
						found = true
						break
			if not edge_found and lx == 15 and lz >= 1 and lz <= 14:
				var ncc := cc + Vector2i(1, 0)
				var nat := at + Vector2i(1, 0)
				if view._cols.has(ncc) and (view._cols[ncc] as Dictionary).has("tufts") and (view._cols[ncc]["tufts"] as Dictionary).has(nat) \
						and absf(float(col["bases"][at]) - float(view._cols[ncc]["bases"][nat])) < 0.6:
					edge = at
					over = nat
					edge_cc = cc
					over_cc = ncc
					edge_found = true
	t.check(found and edge_found, "found stands side by side inside a chunk column and across the edge of one")
	if not found or not edge_found:
		view.queue_free()
		follow.queue_free()
		return
	var bases: Dictionary = view._cols[cc0]["bases"]
	var h_beside := view.stand_height(cc0, beside)
	var n_beside := _tufts_drawn(view, cc0, beside)
	var h_off := view.stand_height(cc0, off)
	var n_off := _tufts_drawn(view, cc0, off)
	var beside_block := Vector3i(beside.x, TallGrass.stand_y(a.world, beside.x, beside.y), beside.y)
	var grass_before := TallGrass.at_block(a, beside_block)
	# A tall plant: nothing gives way.
	var tall_id := a.entities.add({"type": "plant", "species": "mullein", "pos": Vector3(spot.x + 0.5, float(bases[spot]), spot.y + 0.5)}, false)
	view._check(cc0)
	view._draw(cc0)
	var tall_ok := view.stand_height(cc0, spot) == 0.0 and is_equal_approx(view.stand_height(cc0, beside), h_beside) and _tufts_drawn(view, cc0, beside) == n_beside
	a.entities.remove(tall_id)
	# A low plant: the stands beside it are short, thin and one tuft each.
	var sig_before := view._item_sig(cc0)
	var low_id := a.entities.add({"type": "plant", "species": "dandelion", "pos": Vector3(spot.x + 0.5, float(bases[spot]), spot.y + 0.5)}, false)
	var noticed := view._item_sig(cc0) != sig_before
	view._draw(cc0)
	var h_low := view.stand_height(cc0, beside)
	var n_low := _tufts_drawn(view, cc0, beside)
	t.check(tall_ok, "a tall plant takes its own block and leaves the grass beside it as it was")
	t.check(noticed and view.stand_height(cc0, spot) == 0.0 and n_beside >= 2 and n_low == mini(n_beside, int(gw["tufts"]))
		and h_low > 0.0 and h_low <= h_beside * float(gw["height"]) + 0.001,
		"beside a low plant a stand is drawn short and sparse (%d tufts of %d, %.2f of %.2f tall)" % [n_low, n_beside, h_low, h_beside])
	t.check(is_equal_approx(view.stand_height(cc0, off), h_off) and _tufts_drawn(view, cc0, off) == n_off, "a stand two blocks off stands as before")
	t.check(is_equal_approx(TallGrass.at_block(a, beside_block), grass_before) and grass_before > 0.0,
		"only the look changes: the stand beside the plant is all there to pull or cut")
	a.entities.remove(low_id)
	view._draw(cc0)
	t.check(is_equal_approx(view.stand_height(cc0, beside), h_beside) and _tufts_drawn(view, cc0, beside) == n_beside and view.stand_height(cc0, spot) > 0.0,
		"with the plant gone the grass stands full again")
	# Across a chunk column's edge.
	var h_over := view.stand_height(over_cc, over)
	var sig_over := view._item_sig(over_cc)
	var edge_id := a.entities.add({"type": "plant", "species": "plantain", "pos": Vector3(edge.x + 0.5, float(view._cols[edge_cc]["bases"][edge]), edge.y + 0.5)}, false)
	var over_noticed := view._item_sig(over_cc) != sig_over
	view._draw(over_cc)
	var h_over_low := view.stand_height(over_cc, over)
	a.entities.remove(edge_id)
	view._draw(over_cc)
	t.check(over_noticed and h_over_low > 0.0 and h_over_low <= h_over * float(gw["height"]) + 0.001 and is_equal_approx(view.stand_height(over_cc, over), h_over),
		"a low plant on a chunk column's edge shortens the grass over the edge too (%.2f of %.2f)" % [h_over_low, h_over])
	view.queue_free()
	follow.queue_free()


## Whether the stands at a and b of one column stand at the same height of
## ground (within half a block).
static func _same_level(col: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	var bases: Dictionary = col["bases"]
	return bases.has(a) and bases.has(b) and absf(float(bases[a]) - float(bases[b])) < 0.6


## How many tufts of the stand at `at` are drawn with a size.
static func _tufts_drawn(view: TallGrassView, cc: Vector2i, at: Vector2i) -> int:
	var col: Dictionary = view._cols[cc]
	var refs: PackedInt32Array = col["tufts"][at]
	var n := 0
	for i in range(0, refs.size(), 3):
		var buf: PackedFloat32Array = col["bufs"][refs[i] if refs[i] >= 0 else -1 - refs[i]]
		if buf[refs[i + 1] * 16 + 5] > 0.0:
			n += 1
	return n
