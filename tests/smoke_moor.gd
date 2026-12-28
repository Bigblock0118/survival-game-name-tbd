extends RefCounted
## Smoke checks for the granite moor (Block's biome plan, 2026-12-23,
## docs/roadmap/biomes.md; built by Kyle): a granite dome or two beyond the
## first map, a rolling upland of heath on thin soil over granite, tors and
## boulders, peat in its wet hollows, the five moor plants and no trees.
## Own file; run from smoke_test.gd with `t` = the smoke test.

const PLANTS := {"heather": ["young", "mature", "flowering", "dormant"], "bilberry": ["young", "mature", "flowering", "fruiting", "dormant"],
	"gorse": ["young", "mature", "flowering"], "bracken": ["young", "mature", "dormant"], "cotton_grass": ["young", "mature", "seeding", "dormant"]}


static func run(t) -> void:
	print("-- the granite moor")
	_data(t)
	var sd: int = t.world.world_seed
	var domes := Geology.domes(sd)
	t.check(domes.size() == 3 or domes.size() == 6, "the near map has one or two granite domes (%d)" % (domes.size() / 3))
	var strata: FastNoiseLite = Geology.noises(sd)[0]
	var ok := 0
	for i in range(0, domes.size(), 3):
		var r := Vector2i(floori(domes[i] / Geology.REGION), floori(domes[i + 1] / Geology.REGION))
		var reach := domes[i + 2] * (1.0 + Geology.DOME_WARP)
		var inside := domes[i] - reach >= r.x * Geology.REGION and domes[i] + reach <= (r.x + 1) * Geology.REGION \
			and domes[i + 1] - reach >= r.y * Geology.REGION and domes[i + 1] + reach <= (r.y + 1) * Geology.REGION
		var off := Vector2(domes[i] - Basins.FIRST * 0.5, domes[i + 1] - Basins.FIRST * 0.5).length()
		if not WorldGenerator.in_first_map(r) and Geology.vent_of(r.x, r.y, sd).is_empty() and inside and off < 8000.0 \
				and Geology.dome_of(r.x, r.y, sd) == domes.slice(i, i + 3) \
				and Geology.moor(domes[i], domes[i + 1], sd, strata) > 0.9 and Geology.moor(domes[i] + reach + 2.0, domes[i + 1], sd, strata) == 0.0:
			ok += 1
		else:
			print("   dome %d: region %s inside %s off %.0f first %s vent %s same %s mid %.2f out %.2f" % [i / 3, str(r), str(inside), off, str(WorldGenerator.in_first_map(r)), str(Geology.vent_of(r.x, r.y, sd)), str(Geology.dome_of(r.x, r.y, sd) == domes.slice(i, i + 3)), Geology.moor(domes[i], domes[i + 1], sd, strata), Geology.moor(domes[i] + reach + 2.0, domes[i + 1], sd, strata)])
	t.check(ok == domes.size() / 3, "each dome lies beyond the first map, inside one region with no volcanic field, within 8 km (%d of %d)" % [ok, domes.size() / 3])
	for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		t.check(Geology.dome_of(c.x, c.y, sd).is_empty(), "the first map has no granite dome (%s)" % str(c))
	# Other seeds too: always one or two, never in the first map.
	var bad := 0
	for s2 in range(1, 60):
		var d2 := Geology.domes(s2 * 7919)
		if d2.size() != 3 and d2.size() != 6:
			bad += 1
		for i in range(0, d2.size(), 3):
			var r2 := Vector2i(floori(d2[i] / Geology.REGION), floori(d2[i + 1] / Geology.REGION))
			if WorldGenerator.in_first_map(r2) or not Geology.vent_of(r2.x, r2.y, s2 * 7919).is_empty() or absi(r2.x) > 15 or absi(r2.y) > 15:
				bad += 1
	t.check(bad == 0, "every seed has one or two nearby domes, out of the first map and its volcanic fields, inside the map (%d bad)" % bad)
	if domes.size() >= 3:
		_dome(t, sd, domes.slice(0, 3), strata)


static func _data(t) -> void:
	var heath := BlockRegistry.id("heath")
	var peat := BlockRegistry.id("peat")
	t.check(heath > 0 and peat > 0 and maxi(maxi(heath, peat), maxi(BlockRegistry.id("heath_half"), BlockRegistry.id("peat_half"))) < BlockRegistry.IDENTITY_MAX,
		"heath and peat and their half blocks are states the generator can write")
	for sp in PLANTS:
		var d := GameData.plant(sp)
		t.check(not d.is_empty() and ["moor", "moor_wet", "moor_taiga"].has(str(d.get("where", ""))), "%s grows on the moor" % sp)
		for st in PLANTS[sp]:
			t.check(BlockTextures.entity_layer("plant.%s_%s" % [sp, st]) >= 0, "%s has a %s look" % [sp, st])


## The first dome, made in a world of its own wide enough to hold it.
static func _dome(t, sd: int, d: PackedFloat32Array, strata: FastNoiseLite) -> void:
	var r := Vector2i(floori(d[0] / Geology.REGION), floori(d[1] / Geology.REGION))
	var w := VoxelWorld.new()
	w.set_span(16, 16, 16, 16)
	w.generate(sd, true, [Vector3(d[0], 0, d[1])])
	var gen := w.gen
	gen.build_region(r, true)   # made already when the world was generated round it; else now
	var made: Array = w.generated_entities
	var heath := BlockRegistry.id("heath")
	var peat := BlockRegistry.id("peat")
	var cx := floori(d[0])
	var cz := floori(d[1])
	var n := {"heath": 0, "peat": 0, "grass": 0, "granite_under": 0, "cols": 0, "bare": 0}
	var inner := int(d[2] * 0.45)
	var hi := 0.0
	for dz in range(-inner, inner + 1, 3):
		for dx in range(-inner, inner + 1, 3):
			var x := cx + dx
			var z := cz + dz
			if gen._wdist(x, z) < 8.0:
				continue
			var y := gen._surface(x, z)
			var g := gen.gen_ground(x, y, z)
			n["cols"] += 1
			hi += float(y)
			if g == heath:
				n["heath"] += 1
			elif g == peat:
				n["peat"] += 1
			elif g == VoxelDefs.GRASS:
				n["grass"] += 1
			elif g == VoxelDefs.GRANITE:
				n["bare"] += 1
			if gen.gen_block(x, y - 3, z) == VoxelDefs.GRANITE:
				n["granite_under"] += 1
	var cols: int = maxi(1, n["cols"])
	hi /= float(cols)
	var lo := 0.0
	var ring := 0
	for k in 24:
		var a := float(k) * TAU / 24.0
		var x := cx + int(cos(a) * d[2] * 1.4)
		var z := cz + int(sin(a) * d[2] * 1.4)
		if not w.in_map_xz(x, z) or gen._wdist(x, z) < 8.0 or Vector2i(floori(x / float(Geology.REGION)), floori(z / float(Geology.REGION))) != r:
			continue
		lo += float(gen._surface(x, z))
		ring += 1
	lo /= float(maxi(1, ring))
	print("   dome at (%d, %d) r %d: %s, mean height %.1f, round it %.1f (%d points)" % [cx, cz, int(d[2]), str(n), hi, lo, ring])
	t.check(n["heath"] > cols * 0.6 and n["grass"] == 0, "the dome's upland is heath, not grass (%s)" % str(n))
	t.check(n["granite_under"] > cols * 0.9, "granite lies right under its thin soil (%d of %d)" % [n["granite_under"], cols])
	t.check(n["peat"] > 0 and n["peat"] < cols * 0.3, "peat lies in some of its hollows (%d of %d)" % [n["peat"], cols])
	t.check(ring >= 6 and hi - lo > WorldGenerator.MOOR_RISE * 0.5 and hi - lo < WorldGenerator.MOOR_RISE * 2.0, "the upland stands well above the land round it (%.1f m)" % (hi - lo))
	# Tors: bare granite standing over the ground beside them.
	var tors := Geology.tors(d, sd)
	var stand := 0
	for tp in tors:
		var best := 0.0
		var bx := 0
		var bz := 0
		for dz in range(-9, 10):
			for dx in range(-9, 10):
				var th := Geology.tor_height(tp, floori(tp.x) + dx, floori(tp.y) + dz, sd)
				if th > best:
					best = th
					bx = floori(tp.x) + dx
					bz = floori(tp.y) + dz
		if best >= 2.0 and gen.gen_ground(bx, gen._surface(bx, bz), bz) == VoxelDefs.GRANITE \
				and Geology.tor_height(tp, floori(tp.x) + 12, floori(tp.y), sd) == 0.0:
			stand += 1
	t.check(tors.size() >= 3 and stand == tors.size(), "its tors are stacks of bare granite at least 2 m high (%d of %d)" % [stand, tors.size()])
	# The edge is a ragged band: both heath and grass in the ring where the dome fades out.
	var eh := 0
	var eg := 0
	for k in 720:
		var a := float(k) * TAU / 720.0
		for f in [0.86, 0.92, 0.98, 1.04]:
			var x := cx + int(cos(a) * d[2] * f)
			var z := cz + int(sin(a) * d[2] * f)
			var mt := Geology.moor_in(d, x, z, strata)
			if mt <= 0.0 or mt > WorldGenerator.MOOR_EDGE + WorldGenerator.MOOR_EDGE_BAND:
				continue
			var g := gen.gen_ground(x, gen._surface(x, z), z)
			if g == heath:
				eh += 1
			elif g == VoxelDefs.GRASS:
				eg += 1
	t.check(eh > 20 and eg > 20, "heath and grass mix along the dome's edge (%d heath, %d grass)" % [eh, eg])
	# Plants: the five moor species on their ground, and no trees on heath or peat.
	var count := {}
	var wrong := 0
	var trees_on := 0
	for e in made:
		var p: Vector3 = e.get("pos", Vector3.ZERO)
		var x := floori(p.x)
		var z := floori(p.z)
		var typ := str(e.get("type", ""))
		if typ != "plant" and typ != "tree":
			continue
		var g := gen.gen_ground(x, gen._surface(x, z), z)
		if typ == "tree":
			if g == heath or g == peat:
				trees_on += 1
			continue
		var sp := str(e.get("species", ""))
		if not PLANTS.has(sp):
			continue
		count[sp] = int(count.get(sp, 0)) + 1
		if g != (peat if sp == "cotton_grass" else heath):
			wrong += 1
	print("   moor plants: %s" % str(count))
	for sp in PLANTS:
		t.check(int(count.get(sp, 0)) > 0, "%s grows on the dome (%d)" % [sp, int(count.get(sp, 0))])
	t.check(int(count.get("heather", 0)) > 3000 and int(count.get("heather", 0)) < 16000, "heather covers the upland without flooding it with entities (%d)" % int(count.get("heather", 0)))
	t.check(wrong == 0, "moor plants stand on heath, cotton grass on peat (%d wrong)" % wrong)
	t.check(trees_on == 0, "no trees grow on the heath or the peat (%d)" % trees_on)
	# Stream tin (question 2511): the water that crosses the dome's edge carries tin into its bed; far from it there is none.
	var best := 0.0
	var rich := 0
	var flowing := 0
	var reach := int(d[2] * 2.0)
	for z in range(cz - reach, cz + reach, 3):
		for x in range(cx - reach, cx + reach, 3):
			if w.water_surface(x, z) < 0 or w.flow_at(x, z).length() < 0.02:
				continue
			flowing += 1
			var tr := Panning.tin_richness(w, x, z)
			best = maxf(best, tr)
			if tr >= 0.15:
				rich += 1
	print("   stream tin: %d flowing water columns sampled round the dome, %d with a clear show of tin, best %.2f" % [flowing, rich, best])
	t.check(flowing > 0 and rich >= 5 and best >= 0.45, "streams below the dome carry tin in their beds (%d of %d sampled, best %.2f)" % [rich, flowing, best])
	# A stream of the dome's own (Kyle, question 3334 (a)): every dome whose
	# middle no channel already crosses has one rising on it, on several seeds.
	var own := 0
	var crossed := 0
	var none := 0
	var bad := ""
	for sd2 in [sd, 11, 4242, 90210, 77, 3]:
		var g2 := WorldGenerator.new(w, sd2)
		var ds := Geology.domes(sd2)
		for di in range(0, ds.size(), 3):
			var c2 := Vector2(ds[di], ds[di + 1])
			var o := Basins.owner_at(c2.x, c2.y, sd2)
			var bas := Basins.layout(g2, Vector2i(int(o.x), int(o.y)))
			var found := false
			var near := INF
			for ch in bas["chans"]:
				var pts: PackedVector2Array = ch["pts"]
				if not ch.has("dome"):
					for p in pts:
						near = minf(near, c2.distance_to(p))
					continue
				found = true
				var lev: PackedInt32Array = ch["lev"]
				if c2.distance_to(pts[0]) > ds[di + 2] * 0.6:
					bad += " seed %d: rises off the dome" % sd2
				for i in lev.size() - 1:
					if lev[i + 1] > lev[i]:
						bad += " seed %d: runs uphill" % sd2
						break
			if found:
				own += 1
			elif near < ds[di + 2] * 0.6:
				crossed += 1
			else:
				none += 1
	print("   dome streams over 6 seeds: %d domes with a stream of their own, %d already crossed by water, %d with neither" % [own, crossed, none])
	t.check(own >= 3 and none == 0 and bad == "", "each dome has a stream rising on it and running downhill, unless water already crosses its middle (%d own, %d crossed, %d neither;%s)" % [own, crossed, none, bad])
	var has_own := false
	for ch in gen._basin(Vector2i(int(Basins.owner_at(d[0], d[1], sd).x), int(Basins.owner_at(d[0], d[1], sd).y)))["chans"]:
		if ch.has("dome"):
			has_own = true
			var p0: Vector2 = (ch["pts"] as PackedVector2Array)[4]
			t.check(w.water_surface(floori(p0.x), floori(p0.y)) >= 0 or gen._wdist(floori(p0.x), floori(p0.y)) < 3.0, "the dome's stream is water in the generated world near its spring")
	if not has_own:
		print("   (this seed's dome has no stream of its own: water crosses it already)")
	t.check(gen.biome_at(d[0], d[1]) == "moor" and Wind.biome_at(w, d[0], d[1]) == "moor" and gen.biome_at(d[0] + d[2] * 3.0, d[1]) != "moor", "the dome's heath is the moor biome; the land beside it is not (question 3333)")
	t.check(Wind.ground_kind(w, Vector3(d[0], 60.0, d[1])) == "open" or w.wdist(cx, cz) <= 0.5, "the moor is open ground to the wind")
	t.check(Panning.tin_vein(d, cx, cz, strata) == 0.0 and Panning.tin_vein(d, cx + int(d[2] * 3.0), cz, strata) == 0.0, "the veins lie in a band inside the dome's edge, not in its middle or outside it")
	t.check(Panning.tin_reading(0.5).contains("black") and Panning.tin_reading(0.0) == "", "a panful with tin shows heavy black grains; one without says nothing of it")
	load("res://tests/smoke_tin_camp.gd").in_world(t, w, r, made)   # the old tinners' camp on it
	w.free()
