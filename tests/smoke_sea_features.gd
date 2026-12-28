extends RefCounted
## Smoke checks that nothing laid out at a fixed spot and height stands in
## the sea (Kyle, 2026-12-28: a hot spring stood on a stone pillar out at
## sea). Found by itself (see CLAUDE.md); run it alone with
## `-- --only=smoke_sea_features`.

const PILLAR_SEED := 745695764                  # Kyle's world with that pillar
const PILLAR := Vector3(-4335.0, 0.0, -216.0)   # and where it stood


static func run(t) -> void:
	print("-- springs, ponds, lakes and rivers keep out of the sea")
	var w := VoxelWorld.new()   # one world for both: making it is most of the time
	w.set_span(12, 12, 12, 12)
	w.generate(PILLAR_SEED, true, [PILLAR])
	_survey(t, w)
	_pillar(t, w)
	_domes(t)
	w.free()


## Every spring, pond, lake, ford and channel of a world's middle, laid out
## but not built.
static func _survey(t, w: VoxelWorld) -> void:
	var sd := w.world_seed
	var g := w.gen
	var n := 0
	var wet := PackedStringArray()
	for rz in range(-8, 6):
		for rx in range(-11, 3):
			var r := Vector2i(rx, rz)
			var spots: Array = []   # [what, x, z, radius]
			var hot := HotSprings.of_region(g, r)
			for k in range(HotSprings.HEAD, hot.size(), HotSprings.STRIDE):
				spots.append(["steam vent", hot[k], hot[k + 1], hot[k + 2]])
			for p in g._ponds_of(r):   # the hot and salt springs, the streams' springs and the lakes too
				spots.append(["pond", p.x, p.y, p.z])
			for f in g._bfords_of(r):
				spots.append(["ford", f["pos"].x, f["pos"].y, 0.0])
			for s in spots:
				n += 1
				if Basins.sea_dist_at(s[1], s[2], sd) < float(s[3]) + 2.0:
					wet.append("%s at %.0f, %.0f" % [s[0], s[1], s[2]])
	t.check(n > 100 and wet.is_empty(), "seed %d: none of %d springs, vents, ponds and fords lies in the sea (%d: %s)" % [sd, n, wet.size(), ", ".join(wet.slice(0, 3))])
	var chans := 0
	var over := 0
	for bz in range(-2, 3):
		for bx in range(-2, 3):
			for ch in g._basin(Vector2i(bx, bz))["chans"]:
				chans += 1
				var pts: PackedVector2Array = ch["pts"]
				for i in range(0, pts.size(), 2):
					if int(ch["lev"][i]) > Basins.SEA_LEVEL and Basins.sea_dist_at(pts[i].x, pts[i].y, sd) < -2.0:
						over += 1
						break
	t.check(chans > 60 and over == 0, "seed %d: no river or stream stands above the sea it crosses (%d of %d)" % [sd, over, chans])


## The land built round the pillar's spot: nothing stands out of the sea but
## its islands, neither ground, water nor anything placed.
static func _pillar(t, w: VoxelWorld) -> void:
	w.ensure_regions_near([PILLAR], 150.0)
	var sea := 0
	var out := 0
	for z in range(int(PILLAR.z) - 150, int(PILLAR.z) + 151, 2):
		for x in range(int(PILLAR.x) - 150, int(PILLAR.x) + 151, 2):
			if Basins.sea_dist_at(x + 0.5, z + 0.5, PILLAR_SEED) > -3.0:
				continue
			sea += 1
			if w.gen_height(x, z) > Basins.SEA_LEVEL or w.water_surface(x, z) > Basins.SEA_LEVEL:
				out += 1
	t.check(sea > 5000 and out == 0, "where the pillar stood there is only sea (%d places, %d standing out of it)" % [sea, out])
	var high := 0
	for e in w.generated_entities:
		var p: Vector3 = (e as Dictionary).get("pos", Vector3.ZERO)
		if p.y > Basins.SEA_LEVEL + 1.3 and Basins.sea_dist_at(p.x, p.z, PILLAR_SEED) < -3.0:
			high += 1
	t.check(high == 0, "and nothing is placed above it (%d)" % high)


## The granite domes near the start, the only stream tin for kilometres, stand
## on land in every world, and the quick look-up by region finds each.
static func _domes(t) -> void:
	var n := 0
	var wet := 0
	var none := 0
	var lost := 0
	for s in range(1, 101):
		var d := Geology.domes(s)
		none += 1 if d.is_empty() else 0
		for i in range(0, d.size(), 3):
			n += 1
			var o := Basins.owner_at(d[i], d[i + 1], s)
			if Basins.is_sea(Vector2i(int(o.x), int(o.y)), s):
				wet += 1
			if Geology.dome_of(floori(d[i] / Geology.REGION), floori(d[i + 1] / Geology.REGION), s).is_empty():
				lost += 1
	t.check(none == 0 and wet * 50 <= n and lost == 0,
		"every world has a granite dome near the start, on land (%d domes over 100 seeds, %d in a sea basin, %d not found again)" % [n, wet, lost])
