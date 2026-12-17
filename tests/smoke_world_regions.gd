extends RefCounted
## Smoke checks for world generation phase 2, step 1 (Block, Q32): a 1024 m
## map laid out in 512 m regions, each region column with its own river and
## each region with its own streams, outcrops and fords. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- world generation phase 2: a 1024 m map in 512 m regions")
	var w: VoxelWorld = t.world
	var gs: Dictionary = w.gen_stats
	var regions: Vector2i = gs.get("regions", Vector2i.ZERO)
	t.check(regions == Vector2i(2, 2), "the 1024 m map is 2 x 2 regions of %d m (%s)" % [WorldGenerator.REGION, str(regions)])
	var nreg := regions.x * regions.y
	t.check(int(gs.get("streams", 0)) == WorldGenerator.STREAMS.size() * nreg,
		"every region has %d streams (%d in all)" % [WorldGenerator.STREAMS.size(), int(gs.get("streams", 0))])
	t.check(int(gs.get("outcrops", 0)) >= WorldGenerator.OUTCROPS.size() + nreg,
		"outcrops in every region (%d in all)" % int(gs.get("outcrops", 0)))
	# A river in every region column: running water across each region's
	# middle band on a row in every region.
	var sx := w.size_blocks.x
	var rivers_ok := 0
	for rx in regions.x:
		for rz in regions.y:
			var z := rz * WorldGenerator.REGION + 200
			var found := false
			for x in range(rx * WorldGenerator.REGION + 200, rx * WorldGenerator.REGION + 400):
				var f: Vector2 = w.water_flow[x + z * sx]
				# The river runs south (+z), faster than any stream.
				if f.y > 0.3 and f.length() > 0.5:
					found = true
					break
			if found:
				rivers_ok += 1
	t.check(rivers_ok == nreg, "a river runs south through every region (%d of %d)" % [rivers_ok, nreg])
	# Fords in every region column, none at a stream mouth (checked for
	# depth by the world details test).
	var ford_x: Array = gs.get("ford_x", [])
	var cols := {}
	for fx in ford_x:
		cols[int(fx) / WorldGenerator.REGION] = true
	t.check(cols.size() == regions.x, "every region column's river has fords (%d of %d)" % [cols.size(), regions.x])
	# Region (0, 0) keeps the phase 1 layout: its outcrops and its streams
	# springs (earlier tests dig the outcrop, so the layout is checked).
	var start_ok := WorldGenerator.OUTCROPS[0] == WorldGenerator.OUTCROP_CENTER and w.springs.size() >= WorldGenerator.STREAMS.size()
	for k in WorldGenerator.STREAMS.size():
		if start_ok and absf(w.springs[k].z - float(WorldGenerator.STREAMS[k][1])) > 24.0:
			start_ok = false
	t.check(start_ok, "the start region keeps the phase 1 outcrops and streams")
	# The river levels carry on across the region edge without a jump.
	var a := WorldGenerator.river_level(WorldGenerator.REGION - 1)
	var b := WorldGenerator.river_level(WorldGenerator.REGION)
	var last := WorldGenerator.river_level(w.size_blocks.z - 1)
	t.check(a - b <= 1 and last > 10, "the river steps down across the region edge (%d -> %d, %d at the south edge)" % [a, b, last])
	# Trees and plants fill the far regions too (placement no longer scans
	# every tree for every plant site).
	var far_trees := 0
	var far_plants := 0
	for e in w.generated_entities:
		var p: Vector3 = e["pos"]
		if p.x < WorldGenerator.REGION or p.z < WorldGenerator.REGION:
			continue
		if e["type"] == "tree":
			far_trees += 1
		elif e["type"] == "plant":
			far_plants += 1
	t.check(far_trees > 300 and far_plants > 100, "the far region has trees (%d) and plants (%d)" % [far_trees, far_plants])
	t.report["world_regions"] = {"regions": regions, "streams": gs.get("streams"), "outcrops": gs.get("outcrops"), "fords": gs.get("fords")}
