extends RefCounted
## Smoke checks for the decayed old camps (Block, 2026-12-21, question 1211:
## the first camp stands whole, most others have fallen in to different
## degrees, whole ones are rare; the camps' loot is the baseline, some camps
## have more and some less). Run from smoke_test.gd with `t` = the smoke test
## and `site` a flat grass patch (see _find_flat_site).

const KEEP_COUNTS := [15, 13, 11, 6, 1]   # lean-to blocks standing by decay state


static func run(t, site: Vector3i) -> void:
	print("-- camps: decayed lean-tos and varied loot")
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var sites := Camps.sites_of(w)
	var first: Dictionary = sites[0]
	t.check(Camps.decay_of(first) == 0 and bool(first.get("first", false)), "the first camp stands whole")
	# The roll: every state turns up, in the weights' proportions, the same each time.
	var wts: Array = Camps.cfg()["decay"]["weights"]
	var tally := [0, 0, 0, 0, 0]
	for i in 1000:
		tally[Camps._roll_decay((i + 0.5) / 1000.0)] += 1
	var shares_ok := true
	var total := 0.0
	for x in wts:
		total += float(x)
	for i in 5:
		if absf(float(tally[i]) / 1000.0 - float(wts[i]) / total) > 0.01:
			shares_ok = false
	t.check(shares_ok and Camps.DECAY_STATES.size() == 5 and Camps._roll_decay(0.3) == Camps._roll_decay(0.3),
		"each decay state is rolled by its weight (%s)" % [tally])
	t.check(float(wts[0]) / total <= 0.2, "whole lean-tos are rare among the later camps")
	var rolled := 0
	for s in sites:
		if s == first or not (s["parts"] as Array).has("lean_to"):
			continue
		rolled += 1
		if int(s.get("decay", -1)) < 0 or int(s["decay"]) > 4 or absi(int(s.get("side", 0))) != 1:
			rolled = -1000
	t.check(rolled >= 0, "every other lean-to camp has a decay state and a side from the seed (%d)" % rolled)

	# Each state stamped on bare ground: the pieces that stand are exactly
	# lean_to_blocks, the rest of the whole lean-to is air, and what stands holds.
	var base := Vector3i(site.x, site.y + 1, site.z)
	var g := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var fwd := Vector3i(1, 0, 0)
	var cols: Array = []
	for cx in range((site.x - 2) >> 4, ((site.x + 8) >> 4) + 1):
		for cz in range((site.z - 4) >> 4, ((site.z + 4) >> 4) + 1):
			cols.append(Vector2i(cx, cz))
	var counts_ok := true
	var stand_ok := true
	var holds_ok := true
	var bed_ok := true
	var cover := []
	for d in 5:
		for side in [1, -1]:
			for dx in range(-1, 8):
				for dz in range(-4, 5):
					for dy in range(1, 6):
						w.set_block(site.x + dx, site.y + dy, site.z + dz, VoxelDefs.AIR)
			var s := {"pos": g, "fwd": fwd, "parts": ["fire", "lean_to"], "decay": d, "side": side}
			var all := Camps.sites_of(w)
			all.append(s)
			Camps.stamp(w, cols)
			var stands := Camps.lean_to_blocks(s)
			var whole := Camps.whole_blocks(s)
			counts_ok = counts_ok and stands.size() == KEEP_COUNTS[d]
			var want := {}
			for piece in stands:
				want[piece[0]] = int(piece[2])
			for piece in whole:
				var b: Vector3i = piece[0]
				var have := w.get_block(b.x, b.y, b.z)
				if have != int(want.get(b, VoxelDefs.AIR)):
					stand_ok = false
					print("  decay ", d, " side ", side, ": ", b, " is ", BlockRegistry.state_name(have))
			for piece in stands:
				var b: Vector3i = piece[0]
				var kind: String = piece[1]
				var held := true
				if kind == "beam":
					held = not Beams.settle(a, b)
				elif kind == "roof":
					held = not Roofs.settle(a, b)
				else:
					held = Shapes.supported(w, b)
				if not held:
					holds_ok = false
					print("  decay ", d, " side ", side, ": ", kind, " at ", b, " would fall")
			var bf := Camps.bed_block(s)
			var bed := Shapes.is_bedding(w.get_block(bf.x, bf.y, bf.z))
			bed_ok = bed_ok and bed == (d < 4)
			if side == 1:
				cover.append(HomeCamp.has_cover(w, bf) if bed else false)
			all.erase(s)
			# Clear it for the next state.
			for piece in whole:
				var b2: Vector3i = piece[0]
				w.set_block(b2.x, b2.y, b2.z, VoxelDefs.AIR)
	t.check(counts_ok, "the lean-to keeps 15, 13, 11, 6 and 1 blocks from whole to ruin")
	t.check(stand_ok, "a decayed camp is stamped with exactly the pieces that still stand")
	t.check(holds_ok, "every piece left standing in a decayed lean-to is held up (nothing falls on its own)")
	t.check(bed_ok, "the leaf bed is there until the lean-to is a ruin")

	# A camp you claim needs its roof over the bed (HomeCamp): the bed's head lies
	# under the middle thatch, so a lean-to that has lost it needs mending first.
	t.check(cover == [true, false, false, false, false], "only a whole lean-to covers its bed; a decayed one needs its thatch mended first (%s)" % [cover])

	# A camp that fell in leaves its pieces lying about; whole ones leave none.
	var gen: WorldGenerator = w.gen
	var s2 := {"pos": first["pos"], "fwd": first["fwd"], "parts": first["parts"], "decay": 0}
	t.check(Camps._fallen_items(gen, s2, 7).is_empty(), "a whole lean-to has nothing fallen about it")
	var fell_ok := true
	var last := 0
	for d in range(1, 5):
		s2["decay"] = d
		s2["side"] = 1
		var items := Camps._fallen_items(gen, s2, 7)
		var names := {}
		for e in items:
			names[str(e["item"])] = true
		fell_ok = fell_ok and items.size() >= last and names.has("thatch_bundle")
		last = items.size()
	t.check(fell_ok, "the more fallen in, the more thatch and timber lies about the lean-to")
	s2["decay"] = 4
	var rn := {}
	for e in Camps._fallen_items(gen, s2, 7):
		rn[str(e["item"])] = true
	t.check(rn.has("hewn_beam") and rn.has("wooden_post") and rn.has("wattle_panel") and rn.has("leaf_litter"),
		"a ruin has its beam, posts, a panel and its bedding lying on the ground (%s)" % [rn.keys()])

	# Loot: the first camp has the baseline; others vary around it, deterministically.
	var base_loot: Array = Camps.cfg()["loot"]["fire"]
	t.check(Camps.loot_for(gen, first, 3, "fire") == base_loot, "the first camp's loot is the baseline")
	var more := false
	var less := false
	var same := true
	for k in range(100, 400):
		var s3 := {"pos": g, "fwd": fwd, "parts": ["fire", "lean_to"], "decay": k % 5}
		var got := Camps.loot_for(gen, s3, k, "lean_to")
		same = same and got == Camps.loot_for(gen, s3, k, "lean_to")
		var bl: Array = Camps.cfg()["loot"]["lean_to"]
		var total_base := 0
		for d in bl:
			total_base += int(d.get("count", 1))
		var total_got := 0
		for d in got:
			total_got += int(d.get("count", 1))
		more = more or total_got > total_base
		less = less or total_got < total_base
	t.check(more and less and same, "other camps have more or less than the baseline, the same every time")
	var pool := false
	for k in range(100, 400):
		var s4 := {"pos": g, "fwd": fwd, "parts": ["fire"], "decay": 0}
		if Camps.loot_for(gen, s4, k, "fire").size() > base_loot.size():
			pool = true
	t.check(pool, "some camps have extras by the fire")
