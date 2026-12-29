extends RefCounted
## Smoke checks for the kinds of forest (asked for by Kyle, 2026-12-28;
## Woodlands, docs/design/woodlands.md): the first map keeps its trees
## (question 2502), each kind stands on its own ground, woods mix along their
## edges (question 2508), and the trees generated in each are mostly its own.

const SEED := 12345


static func run(t) -> void:
	print("-- kinds of forest")
	_tables(t)
	var w := VoxelWorld.new()
	w.set_span(16, 48, 16, 16)
	w.generate(SEED, true, [Vector3(100, 0, 100)])
	_ground(t, w.gen)
	_edges(t, w.gen)
	_generated(t, w)
	w.free()


static func _tables(t) -> void:
	var mixes: Array = Woodlands.MIX + Woodlands.TAIGA_MIX.values()
	var good := true
	for mix in mixes:
		var sum := 0.0
		for m in mix:
			sum += float(m[1])
			good = good and TreeLogic.SPECIES.has(m[0]) and Woodlands.HEIGHT.has(m[0])
		good = good and is_equal_approx(sum, 1.0) and float(mix[0][1]) > 0.5
	t.check(good, "each kind of forest is over half its own tree, of species the game has, the shares adding up to 1")
	t.check(Woodlands.NAMES.size() == Woodlands.KINDS and Woodlands.MIX.size() == Woodlands.KINDS, "every kind has a name and its trees")
	var far := float(Basins.FIRST) + 500.0
	t.check(Woodlands.share(0.0, 0.0) == 0.0 and Woodlands.share(1023.0, 500.0) == 0.0 and Woodlands.share(-500.0, 500.0) == 1.0 and Woodlands.share(500.0, far) == 1.0,
		"the first map keeps its own trees (question 2502), the land round it has the kinds of forest")


## The weights by the ground: averaged over the land so the noises even out.
static func _ground(t, gen: WorldGenerator) -> void:
	var n := gen._noises()
	var geo := Geology.noises(SEED)
	var sand: FastNoiseLite = n["sand"]
	var low := PackedFloat32Array()
	low.resize(Woodlands.KINDS)
	var high := low.duplicate()
	var top := low.duplicate()
	var poor := low.duplicate()
	var rich := low.duplicate()
	var chalk := low.duplicate()
	var north := low.duplicate()
	var plain := low.duplicate()
	var sums := true
	for i in 900:
		var x := -4000.0 + (i % 30) * 260.0
		var z := 1500.0 + int(i / 30.0) * 260.0
		var y0 := 30.0 + Basins.LIFT + Basins.tilt_at(x, z, SEED)
		var a := Woodlands.weights(x, z, y0, SEED, n, geo, 0.0)
		var b := Woodlands.weights(x, z, y0 + 45.0, SEED, n, geo, 0.0)
		var c := Woodlands.weights(x, z, Mountains.TREE_LINE - 12.0, SEED, n, geo, 0.0)
		var d := Woodlands.weights(x, -20000.0 - z, y0, SEED, n, geo, 1.0)
		var on_chalk := Geology.chalk(x, z, SEED, geo[0], geo[1]) > 0.5
		var total := 0.0
		for k in Woodlands.KINDS:
			total += a[k]
			low[k] += a[k]
			high[k] += b[k]
			top[k] += c[k]
			north[k] += d[k]
			if sand.get_noise_2d(x, z) > 0.2:
				poor[k] += a[k]
			elif sand.get_noise_2d(x, z) < -0.2:
				rich[k] += a[k]
			if on_chalk:
				chalk[k] += a[k]
			else:
				plain[k] += a[k]
		sums = sums and is_equal_approx(total, 1.0)
	t.check(sums, "the kinds' shares add up to 1 at every place")
	t.check(Woodlands.main_kind(low) == Woodlands.OAK, "oak is the lowland's commonest forest (%s)" % str(low))
	t.check(low[Woodlands.BIRCH] > 30.0 and low[Woodlands.PINE] > 30.0 and low[Woodlands.ASH] > 30.0, "birch, pine and ash woods stand there too")
	t.check(high[Woodlands.SPRUCE] > low[Woodlands.SPRUCE] * 3.0 and high[Woodlands.OAK] * 4.0 < low[Woodlands.OAK], "spruce takes over from oak up in the hills")
	t.check(Woodlands.main_kind(top) == Woodlands.BIRCH, "birch makes the last woods under the tree line")
	t.check(Woodlands.main_kind(poor) == Woodlands.PINE and rich[Woodlands.PINE] * 5.0 < poor[Woodlands.PINE], "pine woods stand on the poor sandy ground")
	t.check(chalk[Woodlands.YEW] > plain[Woodlands.YEW] and chalk[Woodlands.ASH] > chalk[Woodlands.OAK], "chalk grows ash woods, and yew groves that stand nowhere else")
	t.check(north[Woodlands.OAK] + north[Woodlands.ASH] + north[Woodlands.YEW] < 0.01 and north[Woodlands.LARCH] > 30.0 and north[Woodlands.SPRUCE] > 30.0,
		"the taiga has spruce, pine, birch and larch woods and no broadleaf wood but birch")


## Woods run into each other: along a line, most of the places where the main
## kind changes have a stretch round them where neither has it all.
static func _edges(t, gen: WorldGenerator) -> void:
	var n := gen._noises()
	var geo := Geology.noises(SEED)
	var changes := 0
	var sharp := 0
	var last := -1
	var jump := 0.0
	var before := PackedFloat32Array()
	for i in 3000:
		var x := -9000.0 + i * 2.0
		var w := Woodlands.weights(x, 1800.0, 94.0 + Basins.tilt_at(x, 1800.0, SEED), SEED, n, geo, 0.0)
		var k := Woodlands.main_kind(w)
		if last >= 0 and k != last:
			changes += 1
			if w[k] > 0.85:
				sharp += 1
		if not before.is_empty():
			for j in Woodlands.KINDS:
				jump = maxf(jump, absf(w[j] - before[j]))
		last = k
		before = w
	t.check(changes >= 6 and changes <= 80, "a 6 km walk passes through several forests, none a few steps wide (%d changes)" % changes)
	t.check(sharp == 0 and jump < 0.35, "no forest ends at a line: the trees change over gradually (at most %.2f in 2 m)" % jump)
	var gone := PackedFloat32Array([INF, -INF])
	for x in range(-8000, 8000, 400):
		for z in range(int(WorldGenerator.z_of_latitude(-WorldGenerator.WILDWOOD_FROM_DEG)) - 200, 14000, 20):
			if WorldGenerator.wildwood(x, z, n["forest"]) > 0.5:
				gone[0] = minf(gone[0], z)
				gone[1] = maxf(gone[1], z)
				break
	t.check(gone[1] - gone[0] > 400.0, "the wildwood's edge swings in and out (%d blocks) instead of running straight" % int(gone[1] - gone[0]))


## The trees of two regions beside the first map, by the wood they stand in.
static func _generated(t, w: VoxelWorld) -> void:
	var gen := w.gen
	for at in [Vector3(-700, 0, 200), Vector3(-900, 0, 1300)]:
		w.ensure_regions_near([at], 10.0)
	var by := {}
	var inside := {}
	var alder_far := 0
	for e in w.generated_entities:
		if e["type"] != "tree":
			continue
		var p: Vector3 = e["pos"]
		var sp := str(e["species"])
		if Woodlands.share(p.x, p.z) == 0.0:
			inside[sp] = int(inside.get(sp, 0)) + 1
			continue
		if sp == "alder" and gen._wdist(floori(p.x), floori(p.z)) > GenPlacement.CARR_M and not WorldGenerator.on_floodplain(w, floori(p.x), floori(p.z)):
			alder_far += 1
		var nm := Woodlands.name_at(gen, p.x, p.z, gen.biome_at(p.x, p.z))
		if not by.has(nm):
			by[nm] = {}
		by[nm][sp] = int(by[nm].get(sp, 0)) + 1
	for sp in ["ash", "maple", "alder", "larch", "beech"]:
		t.check(int(inside.get(sp, 0)) == 0, "no %s in the first map" % sp)
	for p in [["Oak wood", "oak"], ["Birch wood", "birch"], ["Pine wood", "pine"], ["Spruce wood", "spruce"], ["Ash and elm wood", "ash"]]:
		var c: Dictionary = by.get(p[0], {})
		var most := ""
		var all := 0
		for sp in c:
			all += int(c[sp])
			if most == "" or int(c[sp]) > int(c[most]):
				most = sp
		t.check(most == p[1] and all > 60, "most trees of the %s are %s (%d of %d)" % [str(p[0]).to_lower(), p[1], int(c.get(p[1], 0)), all])
	t.check(alder_far == 0, "alders keep to the water's edge")
	t.check(Woodlands.name_at(gen, 500.0, 500.0, "lowland_forest") == "" and Woodlands.name_at(gen, -700.0, 200.0, "open_plains") == "", "the first map's woods and the plains have no kind of forest")
	var tx := Surroundings.text({"day": 1, "time": "08:00", "season": "", "weather": "", "air_c": 5.0, "felt_c": 5.0, "region": "", "biome": "lowland_forest", "wood": "Oak wood",
		"structure": {"name": "", "effect": "", "next": [], "smokehouse": ""}})
	t.check(tx.contains("Forest: Oak wood"), "the Surroundings panel names the forest")
