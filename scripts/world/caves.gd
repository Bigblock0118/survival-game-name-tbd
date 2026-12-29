class_name Caves
extends RefCounted

## Karst caves (world generation phase 3, asked for by Block, 2026-12-18;
## questions 660-664, first draft on the recommended answers): solution
## caves in the limestone beds. Each 512 m region gets a few cave systems,
## each starting at a mouth on a hillside and winding into the hill along the
## beds, with side passages and the odd chamber.
##
## How it is stored: a region's caves are laid out from the seed and its
## column data once that exists (`carve_region`, main thread, from
## `WorldGenerator._columns_done`), as passages (elliptic capsules: two end
## points, a half width and a half height). Each chunk column's data then gets
## the cave's open spans per block column (`VoxelWorld.columns[cc][6]`:
## column index -> PackedInt32Array of [bottom, top] pairs), and where a
## passage reaches the surface the column's height is lowered to the cave
## floor (the mouth), so `gen_height`, placement and everything else read the
## opened ground. Filling a column (`WorldGenerator.fill_column`, worker
## threads) and `gen_block` read the spans through `cave_block`. Caves keep
## `MARGIN` blocks from region edges, so a region's columns that a
## neighbouring region made early (its border ring) are never carved, and a
## region looks the same whatever order regions are built in.
##
## Darkness (question 661): `sky_field` and `sky_of` give each block face how
## much daylight reaches it, from how far (across) it is from a column open to
## the sky at its height; the mesher puts it in the vertex colour's alpha and
## the block shader uses it as ambient occlusion. `eye_sky` does the same for
## the camera, for the light on things drawn outside the chunk meshes.
##
## Numbers in data/caves.json.

const SALT := 6601
const STRIDE := 8   # floats per passage: ax, ay, az, bx, by, bz, half width, half height
const FIELD_R := 8  # sky_field looks this many blocks beyond a chunk's edge


static func cfg() -> Dictionary:
	return GameData.caves_cfg()


## Lay out region r's caves and carve them into its column data. Returns the
## passages (STRIDE floats each). Main thread; the column data of every chunk
## column in r must exist. A region made in the background does the same in
## steps (`carve_begin`, `carve_some` a few columns a frame, `carve_end`):
## in one frame it held the game ~110 ms (the frame hitches pass, 2026-12-19).
static func carve_region(gen: WorldGenerator, r: Vector2i) -> PackedFloat32Array:
	var st := carve_begin(gen, r)
	carve_some(gen, st, -1.0)
	return carve_end(gen, r, st)


## Lay out region r's caves and list the chunk columns they cut: the state
## `carve_some` and `carve_end` work from.
static func carve_begin(gen: WorldGenerator, r: Vector2i) -> Dictionary:
	var mouths: Array = []
	var rooms: Array = []
	var segs := layout(gen, r, mouths, rooms)
	var bins := {}
	for i in range(0, segs.size(), STRIDE):
		var rw := segs[i + 6]
		var x0 := floori(minf(segs[i], segs[i + 3]) - rw - 1.0) >> 4
		var x1 := floori(maxf(segs[i], segs[i + 3]) + rw + 1.0) >> 4
		var z0 := floori(minf(segs[i + 2], segs[i + 5]) - rw - 1.0) >> 4
		var z1 := floori(maxf(segs[i + 2], segs[i + 5]) + rw + 1.0) >> 4
		for cz in range(z0, z1 + 1):
			for cx in range(x0, x1 + 1):
				var cc := Vector2i(cx, cz)
				if not bins.has(cc):
					bins[cc] = PackedInt32Array()
				var b: PackedInt32Array = bins[cc]
				b.append(i)
				bins[cc] = b
	var wob := FastNoiseLite.new()
	wob.seed = gen.seed + SALT
	wob.frequency = 0.15
	return {"segs": segs, "mouths": mouths, "rooms": rooms, "bins": bins, "keys": bins.keys(), "k": 0, "wob": wob}


## Carve the next chunk columns for about `budget_ms` (all of them when
## < 0), always at least one. True when every column is carved.
static func carve_some(gen: WorldGenerator, st: Dictionary, budget_ms: float) -> bool:
	var keys: Array = st["keys"]
	var bins: Dictionary = st["bins"]
	var segs: PackedFloat32Array = st["segs"]
	var k: int = st["k"]
	var t0 := Time.get_ticks_usec()
	while k < keys.size():
		_carve_column(gen.world, keys[k], segs, bins[keys[k]], st["wob"])
		k += 1
		if budget_ms < 0.0:
			LoadProgress.at(0.45 + 0.1 * k / keys.size())
		if budget_ms >= 0.0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	st["k"] = k
	return k >= keys.size()


## Cave water (Block, question 666), once every column is carved: springs
## first (they lower the ground outside the caves), then the pools, which
## need rock all round. Returns the passages. Springs not yet traced by
## `water_some` are traced here.
static func carve_end(gen: WorldGenerator, r: Vector2i, st: Dictionary) -> PackedFloat32Array:
	var segs: PackedFloat32Array = st["segs"]
	if segs.is_empty():
		return segs
	water_some(gen, r, st, -1.0)
	gen.cave_springs[r] = st["springs"]
	_pools(gen.world, st["keys"])
	_sea_water(gen.world, st["keys"])
	return segs


## Trace the cave springs of the next mouths for about `budget_ms` (all of
## them when < 0). True when every mouth is done. A spring's search for
## water looks at up to springs.max_visit blocks, 30 ms and more when it
## finds none, so it stops and picks up again inside the search too.
static func water_some(gen: WorldGenerator, r: Vector2i, st: Dictionary, budget_ms: float) -> bool:
	if not st.has("springs"):
		st["springs"] = []
		st["wi"] = 0
		st["search"] = {}
	var mouths: Array = st["mouths"]
	if (st["segs"] as PackedFloat32Array).is_empty():
		return true
	var t_end := -1 if budget_ms < 0.0 else Time.get_ticks_usec() + int(budget_ms * 1000.0)
	while int(st["wi"]) < mouths.size():
		if not _spring(gen, r, mouths[int(st["wi"])], st, t_end):
			return false
		st["wi"] = int(st["wi"]) + 1
		st["search"] = {}
		if t_end >= 0 and Time.get_ticks_usec() >= t_end and int(st["wi"]) < mouths.size():
			return false
	return true


## The passages of region r (STRIDE floats each), from the seed and the
## column data. Each system starts at a mouth on a limestone hillside, heads
## uphill into the hill and winds on along the beds, staying under a roof of
## at least `roof_min` blocks and above the bottom of the limestone.
## `rooms` gets the places a cave camp could be made (CaveCamps): the rock
## shelter cut taller for one, and the chambers deep in the karst
## ({"kind": "shelter" or "deep", "pos", "dir": Vector2 into the rock, ...}).
static func layout(gen: WorldGenerator, r: Vector2i, mouths: Array = [], rooms: Array = []) -> PackedFloat32Array:
	var c := cfg()
	var out := PackedFloat32Array()
	var w := gen.world
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.seed, r.x, r.y, SALT])
	var margin := int(c.get("margin", 40))
	var lo := r * WorldGenerator.REGION + Vector2i(margin, margin)
	var hi := (r + Vector2i.ONE) * WorldGenerator.REGION - Vector2i(margin, margin)
	var geo := Geology.noises(gen.seed)
	var systems := rng.randi_range(int(c.get("systems_min", 2)), int(c.get("systems_max", 4)))
	for s in systems:
		for attempt in int(c.get("mouth_tries", 24)):
			var x := rng.randi_range(lo.x, hi.x)
			var z := rng.randi_range(lo.y, hi.y)
			var h := w.gen_height(x, z)
			if h < 0 or w.wdist(x, z) < float(c.get("water_clear_m", 8.0)) * 1.5:
				continue
			var lime := _lime_bottom(x, z, gen.seed, geo)
			if h - lime < int(c.get("lime_min", 8)):
				continue
			var gx := float(w.gen_height(x + 4, z) - w.gen_height(x - 4, z))
			var gz := float(w.gen_height(x, z + 4) - w.gen_height(x, z - 4))
			if Vector2(gx, gz).length() / 8.0 < float(c.get("mouth_slope", 0.3)):
				continue
			var length := rng.randf_range(float(c.get("length_min_m", 50.0)), float(c.get("length_max_m", 200.0)))
			var rh := float(c.get("half_height", 1.2))
			var start := Vector3(x + 0.5, h + 1.0 - rh * 0.6, z + 0.5)
			var n0 := out.size()
			_walk(gen, geo, rng, out, start, atan2(gz, gx), length, 1.0, true, lo, hi, rooms)
			if out.size() > n0:
				mouths.append(start)
			break
	_fissures(gen, rng, out, r, lo, hi)
	_shelters(gen, rng, out, lo, hi, rooms)
	_sea_caves(gen, rng, out, lo, hi)
	return out


## Sea caves (asked for by Kyle, 2026-12-24, question 4957: "sea caves in
## sea cliffs whose mouths the high tide floods"): up to sea_caves.count
## per region, cut level into the foot of a low sea cliff (TidePools) at
## high-water level, sea_caves.length_m long under a roof of at least
## roof_min. `_sea_water` fills their floors with sea water, which takes
## the whole tide (TidePools.cave_sea).
static func _sea_caves(gen: WorldGenerator, rng: RandomNumberGenerator, out: PackedFloat32Array, lo: Vector2i, hi: Vector2i) -> void:
	var sc: Dictionary = cfg().get("sea_caves", {})
	var seas := Basins.seas_for(Rect2(Vector2(lo), Vector2(hi - lo)), gen.seed)
	if seas.is_empty():
		return
	var w := gen.world
	var roof := int(cfg().get("roof_min", 2))
	var flat := float(cfg().get("floor_flat", 0.5))
	var need := Basins.SEA_LEVEL + int(sc.get("height", 3)) + roof
	var len_r: Array = sc.get("length_m", [8.0, 18.0])
	var rw := float(sc.get("half_width", 2.0))
	var rh := float(sc.get("half_height", 2.0))
	var spacing := float(sc.get("spacing_m", 48.0))
	var made: Array[Vector2] = []
	for attempt in int(sc.get("tries", 400)):
		if made.size() >= int(sc.get("count", 3)):
			break
		# A point near the shore, stepped onto the cliff's foot ledge.
		var p := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		var d := Basins.sea_dist(seas, p.x, p.y, gen.seed)
		if absf(d) > 80.0:
			continue
		var g := Vector2.ZERO
		for step in 4:
			g = Vector2(Basins.sea_dist(seas, p.x + 1.0, p.y, gen.seed) - Basins.sea_dist(seas, p.x - 1.0, p.y, gen.seed),
					Basins.sea_dist(seas, p.x, p.y + 1.0, gen.seed) - Basins.sea_dist(seas, p.x, p.y - 1.0, gen.seed)) * 0.5
			if g.length() < 0.3:
				break
			p -= g.normalized() * (d - TidePools.CLIFF_FOOT_M * 0.5) / g.length()
			d = Basins.sea_dist(seas, p.x, p.y, gen.seed)
		p = Vector2(floorf(p.x) + 0.5, floorf(p.y) + 0.5)
		d = Basins.sea_dist(seas, p.x, p.y, gen.seed)
		if g.length() < 0.3 or d < 0.0 or d >= TidePools.CLIFF_FOOT_M or p.x < lo.x or p.y < lo.y or p.x > hi.x or p.y > hi.y:
			continue
		if TidePools.cliff_h(p.x, p.y, gen.seed) < TidePools.CLIFF_MIN or Deltas.at_gen(gen, p.x, p.y) >= Deltas.MUDDY:
			continue
		var dir := g.normalized()   # inland
		var far := false
		for q in made:
			if q.distance_to(p) < spacing:
				far = true
		if far:
			continue
		# As deep as the rock stands high enough over it for a roof.
		var length := rng.randf_range(float(len_r[0]), float(len_r[1]))
		var reach := 0.0
		var t := 2.0
		while t <= length:
			var c := p + dir * t
			if w.gen_height(floori(c.x), floori(c.y)) < need:
				break
			reach = t
			t += 1.0
		if reach < float(len_r[0]) * 0.75:
			continue
		var a := p - dir * 2.5
		var m := p + dir * reach * 0.55
		var b := p + dir * reach
		var y1 := Basins.SEA_LEVEL + 0.5 + rh * flat - 0.05   # its floor at high water
		var rh2 := rh * 0.8
		var y2 := Basins.SEA_LEVEL + 0.5 + rh2 * flat - 0.05
		out.append_array(PackedFloat32Array([a.x, y1, a.y, m.x, y1, m.y, rw, rh]))
		out.append_array(PackedFloat32Array([m.x, y2, m.y, b.x, y2, b.y, rw * 0.7, rh2]))
		made.append(p)


## Sea water in the sea caves of chunk columns ccs (TidePools.cave_sea):
## the lowest span of a cave on a cliff that lies at high-water level holds
## the sea, and a mouth opened down to under it takes the sea's water.
static func _sea_water(w: VoxelWorld, ccs: Array) -> void:
	var sl := Basins.SEA_LEVEL
	for cc in ccs:
		var col = w.column(cc)
		if col == null or (col as Array).size() < 7:
			continue
		var heights: PackedInt32Array = col[0]
		var tops: PackedInt32Array = col[4]
		var changed := false
		for ci in 256:
			var x: int = cc.x * 16 + (ci & 15)
			var z: int = cc.y * 16 + (ci >> 4)
			var sp = (col[6] as Dictionary).get(ci)
			var cave := sp != null and (sp as PackedInt32Array)[0] == sl
			var mouth := heights[ci] == sl - 1 and tops[ci] < heights[ci]
			if not cave and not mouth:
				continue
			if TidePools.cliff_h(x + 0.5, z + 0.5, w.world_seed) < TidePools.CLIFF_MIN:
				continue
			if cave:
				if (col as Array).size() < 8:
					col.append({})
				(col[7] as Dictionary)[ci] = sl
			if mouth:
				tops[ci] = sl
				changed = true
		if changed:
			col[4] = tops


## True when the rock at (x, y, z) suits a fissure or a rock shelter (Block,
## question 660): sandstone or granite, or with any_rock, any natural rock
## (the beds seldom bring sandstone and granite up to the ground; Block,
## question 665: prefer them, else any rock).
static func _hard_rock(gen: WorldGenerator, x: int, y: int, z: int, any_rock := false) -> bool:
	return is_rock(gen, gen.gen_block(x, y, z), any_rock)


## True when block `b` (as generated) is sandstone or granite, or with
## any_rock, any natural rock a cave can be cut in.
static func is_rock(gen: WorldGenerator, b: int, any_rock := true) -> bool:
	if b == VoxelDefs.GRANITE or b == gen._geo_ids[0]:
		return true
	return any_rock and (b == VoxelDefs.LIMESTONE or b == VoxelDefs.CHERT or b == gen._geo_ids[1] or b == gen._geo_ids[2] \
		or b == gen._geo_ids[5] or b == gen._geo_ids[6] or b == gen._geo_ids[7] \
		or b == gen._geo_ids[8] or b == gen._geo_ids[9] or b == gen._geo_ids[10])   # (chalk and its flint band, and coal, are rock too)


## Fissure caves: narrow cracks along region r's fault line, open to the
## sky, where sandstone or granite lies under the soil.
static func _fissures(gen: WorldGenerator, rng: RandomNumberGenerator, out: PackedFloat32Array, r: Vector2i, lo: Vector2i, hi: Vector2i) -> void:
	var fc: Dictionary = cfg().get("fissures", {})
	var w := gen.world
	var water := float(cfg().get("water_clear_m", 8.0))
	var f := Geology.fault_of(r.x, r.y, gen.seed)
	var dir := Vector2(f[2], f[3])
	var count := rng.randi_range(int(fc.get("count_min", 1)), int(fc.get("count_max", 3)))
	var half := float(fc.get("half_width", 0.55))
	for k in count:
		var tries := int(fc.get("tries", 12))
		for attempt in tries:
			var any_rock := attempt >= tries / 2
			var t0 := rng.randf_range(-Geology.FAULT_REACH * 0.8, Geology.FAULT_REACH * 0.8)
			var length := rng.randf_range(float(fc.get("length_min_m", 12.0)), float(fc.get("length_max_m", 35.0)))
			var depth := float(rng.randi_range(int(fc.get("depth_min", 4)), int(fc.get("depth_max", 9))))
			var a := Vector2(f[0], f[1]) + dir * t0
			var steps := maxi(2, ceili(length / 3.0))
			var pts: Array[Vector3] = []
			var ok := true
			for i in steps + 1:
				var p := a + dir * (length * i / steps) + Vector2(-dir.y, dir.x) * rng.randf_range(-0.6, 0.6)
				var x := floori(p.x)
				var z := floori(p.y)
				if x < lo.x or z < lo.y or x > hi.x or z > hi.y:
					ok = false
					break
				var h := w.gen_height(x, z)
				if h < 0 or w.wdist(x, z) < water or not _hard_rock(gen, x, h - 3, z, any_rock):
					ok = false
					break
				pts.append(Vector3(p.x, h + 1.0 - depth * 0.5, p.y))
			if not ok:
				continue
			var rh := depth * 0.5 + 1.0
			for i in steps:
				out.append_array(PackedFloat32Array([pts[i].x, pts[i].y, pts[i].z, pts[i + 1].x, pts[i + 1].y, pts[i + 1].z, half, rh]))
			break


## Rock shelters: shallow overhangs cut into sandstone or granite hillsides.
## A region whose roll comes under CaveCamps' "shelter_chance" has its first
## shelter cut taller, wider and deeper, for the people who camped in it
## (Kyle, 2026-12-23: rare camps in the caves, with paintings), and listed in
## `rooms`.
static func _shelters(gen: WorldGenerator, rng: RandomNumberGenerator, out: PackedFloat32Array, lo: Vector2i, hi: Vector2i, rooms: Array = []) -> void:
	var sc: Dictionary = cfg().get("shelters", {})
	var w := gen.world
	var water := float(cfg().get("water_clear_m", 8.0))
	var count := rng.randi_range(int(sc.get("count_min", 2)), int(sc.get("count_max", 5)))
	var camp := CaveCamps.wants_shelter(gen, lo)
	for k in count:
		var big := camp
		var grow: Array = CaveCamps.cfg().get("shelter_grow", [1.0, 1.0, 1.0]) if big else [1.0, 1.0, 1.0]
		var rw := float(sc.get("half_width", 3.0)) * float(grow[0])
		var rh := float(sc.get("half_height", 1.1)) * float(grow[1])
		var deep := float(sc.get("depth_m", 6.0)) * float(grow[2])
		var tries := int(sc.get("tries", 30))
		for attempt in tries:
			var any_rock := attempt >= tries / 2
			var x := rng.randi_range(lo.x, hi.x)
			var z := rng.randi_range(lo.y, hi.y)
			var h := w.gen_height(x, z)
			if h < 0 or w.wdist(x, z) < water * 1.5:
				continue
			var gx := float(w.gen_height(x + 3, z) - w.gen_height(x - 3, z))
			var gz := float(w.gen_height(x, z + 3) - w.gen_height(x, z - 3))
			if Vector2(gx, gz).length() / 6.0 < float(sc.get("slope", 0.45)):
				continue
			var d := Vector2(gx, gz).normalized()
			var inner := Vector2(x + 0.5, z + 0.5) + d * deep
			if not _hard_rock(gen, x, h - 2, z, any_rock) or not _hard_rock(gen, floori(inner.x), h, floori(inner.y), any_rock):
				continue
			var y := h + 0.6 - rh * 0.6
			var mid := Vector2(x + 0.5, z + 0.5) + d * deep * 0.5
			out.append_array(PackedFloat32Array([x + 0.5, y, z + 0.5, mid.x, y - 0.3, mid.y, rw, rh]))
			out.append_array(PackedFloat32Array([mid.x, y - 0.3, mid.y, inner.x, y - 0.6, inner.y, rw * 0.75, rh * 0.85]))
			if big:
				rooms.append({"kind": "shelter", "pos": Vector3(x + 0.5, y, z + 0.5), "dir": d, "depth": deep})
				camp = false
			break


## The bottom of the limestone (first limestone block) in column (x, z).
static func _lime_bottom(x: int, z: int, world_seed: int, geo: Array) -> int:
	var col := Geology.column(x, z, world_seed, geo[0], geo[1])
	return int(ceil(col.x)) + Geology.LIMESTONE_FROM


## One passage, step by step, with side passages (scale < 1, no mouth).
static func _walk(gen: WorldGenerator, geo: Array, rng: RandomNumberGenerator, out: PackedFloat32Array,
		start: Vector3, yaw: float, length: float, scale: float, mouth: bool, lo: Vector2i, hi: Vector2i, rooms: Array = []) -> void:
	var c := cfg()
	var w := gen.world
	var step := float(c.get("step_m", 3.0))
	var turn := float(c.get("turn", 0.35))
	var max_dy := float(c.get("max_dy", 0.6))
	var roof := float(c.get("roof_min", 2))
	var base_w := float(c.get("half_width", 1.6)) * scale
	var base_h := float(c.get("half_height", 1.2)) * maxf(0.8, scale)
	var water := float(c.get("water_clear_m", 8.0))
	var pos := start
	var steps := int(length / step)
	var bends := 0
	var i := 0
	while i < steps:
		yaw += rng.randf_range(-turn, turn)
		var nxt := pos + Vector3(cos(yaw), 0.0, sin(yaw)) * step
		if nxt.x < lo.x or nxt.z < lo.y or nxt.x > hi.x or nxt.z > hi.y:
			yaw += PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
			bends += 1
			if bends > 6:
				return
			continue
		var nx := floori(nxt.x)
		var nz := floori(nxt.z)
		var gh := w.gen_height(nx, nz)
		if gh < 0 or w.wdist(nx, nz) < water:
			return
		var rw := base_w * rng.randf_range(0.8, 1.25)
		var rh := base_h * rng.randf_range(0.85, 1.2)
		var chamber := rng.randf() < float(c.get("chamber_chance", 0.05)) * scale
		if chamber:
			rw *= float(c.get("chamber_w", 2.2))
			rh *= float(c.get("chamber_h", 1.6))
		var lime := _lime_bottom(nx, nz, gen.seed, geo)
		var floor_lo := float(lime) + rh * 0.7
		var ceil_hi := float(gh) - roof - rh
		var target := pos.y
		if mouth and i < int(c.get("mouth_steps", 3)):
			target = pos.y - max_dy * 0.5   # into the hill, a little down
		elif ceil_hi < floor_lo:
			return   # the limestone runs out here (too thin for a passage)
		else:
			target = clampf(pos.y, floor_lo, ceil_hi)
		nxt.y = pos.y + clampf(target - pos.y, -max_dy, max_dy)
		if nxt.y - rh < 3.0:
			return
		out.append_array(PackedFloat32Array([pos.x, pos.y, pos.z, nxt.x, nxt.y, nxt.z, rw, rh]))
		# A chamber far enough in on a main passage could hold a cave camp.
		if chamber and scale >= 1.0 and i >= int(CaveCamps.cfg().get("deep_steps", 8)):
			rooms.append({"kind": "deep", "pos": (pos + nxt) * 0.5, "dir": Vector2(cos(yaw), sin(yaw)), "rw": rw, "rh": rh})
		if scale >= 1.0 and i > 2 and rng.randf() < float(c.get("branch_chance", 0.08)):
			var side := yaw + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5) + rng.randf_range(-0.4, 0.4)
			_walk(gen, geo, rng, out, nxt, side, rng.randf_range(15.0, 60.0), float(c.get("branch_scale", 0.7)), false, lo, hi)
		pos = nxt
		i += 1


## Carve the passages listed in idx into chunk column cc's data: the open
## spans per block column (col[6]), and the mouth where a span reaches the
## surface (height lowered to the cave floor, bare rock).
static func _carve_column(w: VoxelWorld, cc: Vector2i, segs: PackedFloat32Array, idx: PackedInt32Array, wob: FastNoiseLite) -> void:
	var col = w.column(cc)
	if col == null:
		return
	var c := cfg()
	var roof := int(c.get("roof_min", 2))
	var water := float(c.get("water_clear_m", 8.0))
	var flat := float(c.get("floor_flat", 0.7))
	var rough := float(c.get("wall_rough", 0.2))
	var heights: PackedInt32Array = col[0]
	var wd: PackedFloat32Array = col[1]
	var grounds: PackedInt32Array = col[3]
	var tops: PackedInt32Array = col[4]
	var halves: PackedInt32Array = col[5]
	var carves: Dictionary = (col[6] as Dictionary) if col.size() > 6 else {}
	var changed := false
	for lz in 16:
		for lx in 16:
			var ci := lx + lz * 16
			var h := heights[ci]
			var x := cc.x * 16 + lx
			var z := cc.y * 16 + lz
			if tops[ci] > h or (wd[ci] < water and TidePools.cliff_h(x + 0.5, z + 0.5, w.world_seed) < TidePools.CLIFF_MIN):
				continue   # (a sea cave runs in from the water's edge, in a cliff)
			var px := x + 0.5
			var pz := z + 0.5
			var open := {}
			for i in idx:
				var rw := segs[i + 6]
				var rh := segs[i + 7]
				var ax := segs[i]
				var ay := segs[i + 1]
				var az := segs[i + 2]
				var bx := segs[i + 3]
				var by := segs[i + 4]
				var bz := segs[i + 5]
				if px < minf(ax, bx) - rw - 1.0 or px > maxf(ax, bx) + rw + 1.0 \
						or pz < minf(az, bz) - rw - 1.0 or pz > maxf(az, bz) + rw + 1.0:
					continue
				var k := rw / rh
				var dx := bx - ax
				var dy := (by - ay) * k
				var dz := bz - az
				var len2 := dx * dx + dy * dy + dz * dz
				for y in range(floori(minf(ay, by) - rh - 1.0), ceili(maxf(ay, by) + rh + 1.0)):
					if y < 3:
						continue
					var py := y + 0.5
					var t := 0.0
					if len2 > 0.0001:
						t = clampf(((px - ax) * dx + (py - ay) * k * dy + (pz - az) * dz) / len2, 0.0, 1.0)
					var qx := ax + dx * t
					var qy := ay + (by - ay) * t
					var qz := az + dz * t
					if py - qy < -rh * flat:
						continue   # a flat floor (sediment), not a round tube
					var ex := px - qx
					var ey := (py - qy) * k
					var ez := pz - qz
					var rr := rw * (1.0 + rough * wob.get_noise_3d(px, py - Basins.LIFT, pz))
					if ex * ex + ey * ey + ez * ez <= rr * rr:
						open[y] = true
			if open.is_empty():
				continue
			var ys: Array = open.keys()
			ys.sort()
			var spans := PackedInt32Array()
			for y in ys:
				var yi: int = y
				if spans.size() > 0 and spans[spans.size() - 1] == yi - 1:
					spans[spans.size() - 1] = yi
				else:
					spans.append(yi)
					spans.append(yi)
			# The highest span reaching near the surface opens it: a mouth.
			var n := spans.size()
			if spans[n - 1] >= h - roof:
				var floor_y := spans[n - 2] - 1
				spans.resize(n - 2)
				if floor_y >= 2 and floor_y < h:
					heights[ci] = floor_y
					halves[ci] = 0
					grounds[ci * 3] = 0
					grounds[ci * 3 + 1] = 0
					tops[ci] = mini(tops[ci], floor_y)
			# Spans that would now break the roof are dropped.
			var keep := PackedInt32Array()
			for s in range(0, spans.size(), 2):
				if spans[s + 1] < heights[ci] - roof + 1:
					keep.append(spans[s])
					keep.append(spans[s + 1])
			if keep.is_empty():
				carves.erase(ci)
			else:
				carves[ci] = keep
			changed = true
	if not changed:
		return
	col[0] = heights
	col[3] = grounds
	col[4] = tops
	col[5] = halves
	if col.size() > 6:
		col[6] = carves
	else:
		col.append(carves)


# --- cave water (question 666) ----------------------------------------------

## Still pools (Block, question 666): a flat stretch of the lowest floor of
## the caves in columns ccs, walled in by rock at its height on every side,
## holds water one block deep (cfg pools.chance, at most pools.max_cells
## blocks). Kept per column as col[7]: block index -> the pool's top y.
static func _pools(w: VoxelWorld, ccs: Array) -> void:
	var pc: Dictionary = cfg().get("pools", {})
	var chance := float(pc.get("chance", 0.5))
	var max_cells := int(pc.get("max_cells", 60))
	var floors := {}
	for cc in ccs:
		var col = w.column(cc)
		if col == null or (col as Array).size() < 7:
			continue
		for ci in (col[6] as Dictionary):
			var sp: PackedInt32Array = col[6][ci]
			if sp[1] - sp[0] < 1:
				continue   # too low to hold water under its roof
			floors[Vector2i(cc.x * 16 + (int(ci) & 15), cc.y * 16 + (int(ci) >> 4))] = sp[0]
	var seen := {}
	var nbrs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var keys: Array = floors.keys()
	keys.sort()
	for p0 in keys:
		if seen.has(p0):
			continue
		var f: int = floors[p0]
		var comp: Array[Vector2i] = [p0]
		seen[p0] = true
		var ok := true
		var k := 0
		while k < comp.size():
			var p: Vector2i = comp[k]
			k += 1
			for d in nbrs:
				var q: Vector2i = p + d
				if floors.get(q, -999) == f:
					if not seen.has(q):
						seen[q] = true
						comp.append(q)
					continue
				if ok and not _rock_at(w, q.x, f, q.y):
					ok = false
		if not ok or comp.size() > max_cells:
			continue
		var lo: Vector2i = comp[0]
		if WorldGenerator.hash3(lo.x, f, lo.y, w.gen.seed + SALT + 5) >= chance:
			continue
		for p in comp:
			var col: Array = w.column(Vector2i(p.x >> 4, p.y >> 4))
			if col.size() < 8:
				col.append({})
			(col[7] as Dictionary)[(p.x & 15) + (p.y & 15) * 16] = f


## True when the generator puts rock (not air, water or a cave) at (x, y, z),
## from the column data alone; false where the column isn't known.
static func _rock_at(w: VoxelWorld, x: int, y: int, z: int) -> bool:
	var col = w.column(Vector2i(x >> 4, z >> 4))
	if col == null:
		return false
	var ci := (x & 15) + (z & 15) * 16
	if (col[0] as PackedInt32Array)[ci] < y:
		return false
	if (col as Array).size() > 6:
		var sp = (col[6] as Dictionary).get(ci)
		if sp != null:
			for s in range(0, (sp as PackedInt32Array).size(), 2):
				if y >= sp[s] and y <= sp[s + 1]:
					return false
	return true


## The pool top of block column (x, z) (water from the floor of its lowest
## span up to it), or -1.
static func pool_at(w: VoxelWorld, x: int, z: int) -> int:
	var col = w.column(Vector2i(x >> 4, z >> 4))
	if col == null or (col as Array).size() < 8:
		return -1
	return int((col[7] as Dictionary).get((x & 15) + (z & 15) * 16, -1))


## Cave springs (Block, question 666): some karst mouths let out a small
## stream that runs downhill (4-way steps, never into a cave) until it meets
## the drainage basins' water, cutting through a lip up to springs.max_cut
## blocks above its water. Its bed is cut one block under the water, which
## never rises downstream and stands no higher than the banks either side. Returns the streams'
## paths (block columns, one PackedVector2Array each); each spring goes to
## world.springs.
## One mouth's spring is added to st["springs"]. False when its search for
## water ran out of time (t_end, usec; < 0 = none): call again with the
## same st to go on.
static func _spring(gen: WorldGenerator, r: Vector2i, mp: Vector3, st: Dictionary, t_end: int) -> bool:
	var sc: Dictionary = cfg().get("springs", {})
	var max_cut := int(sc.get("max_cut", 3))
	var mps := float(sc.get("mps", 0.35))
	var w := gen.world
	# Keep to the region's own columns, off its edge ring (a neighbour's
	# ring columns may be filled already).
	var lo := r * WorldGenerator.REGION + Vector2i(16, 16)
	var hi := (r + Vector2i.ONE) * WorldGenerator.REGION - Vector2i(17, 17)
	var nbrs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var start := Vector2i(floori(mp.x), floori(mp.z))
	var search: Dictionary = st["search"]
	if search.is_empty():
		if WorldGenerator.hash3(start.x, 0, start.y, gen.seed + SALT + 7) >= float(sc.get("chance", 0.35)):
			return true
		if not spans_at(w, start.x, start.y).is_empty() or w.gen_height(start.x, start.y) < 0:
			return true
	var found = _spring_path_some(w, start, lo, hi, int(sc.get("max_m", 160)), int(sc.get("max_visit", 8000)), search, t_end)
	if found == null:
		return false
	var path: Array[Vector2i] = found
	if path.size() < 3:
		return true
	# Water levels: never rising downstream, never above the banks.
	var levels := PackedInt32Array()
	var lv := w.gen_height(start.x, start.y)
	var on := {}
	for p in path:
		on[p] = true
	for p in path:
		lv = mini(lv, w.gen_height(p.x, p.y))
		for d in nbrs:
			var q: Vector2i = p + d
			if on.has(q) or w.water_surface(q.x, q.y) >= 0:
				continue
			var hq := w.gen_height(q.x, q.y)
			if hq >= 0:
				lv = mini(lv, hq)
		levels.append(lv)
	var cut := 0
	for i in path.size():
		cut = maxi(cut, w.gen_height(path[i].x, path[i].y) - levels[i])
	if cut > max_cut:
		return true
	var pts := PackedVector2Array()
	for i in path.size():
		var p: Vector2i = path[i]
		var nxt: Vector2i = path[i + 1] if i + 1 < path.size() else p + (p - path[i - 1])
		_set_runnel(w, p, levels[i], Vector2(nxt - p) * mps)
		pts.append(Vector2(p))
	for p in path:
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				_near_water(w, p.x + dx, p.y + dz, Vector2(dx, dz).length())
	w.springs.append(Vector3(start.x + 0.5, float(levels[0]) + 1.0, start.y + 0.5))
	(st["springs"] as Array).append(pts)
	return true


## The way water from a spring at start takes to other water: the path whose
## highest ground is lowest (as a pool would fill and spill), found by a
## priority flood over the ground heights (4-way, never into a cave), at most
## max_m blocks out and inside lo..hi, looking at no more than max_visit
## blocks (a few milliseconds on the main thread). Ends beside water; empty
## if none.
static func _spring_path(w: VoxelWorld, start: Vector2i, lo: Vector2i, hi: Vector2i, max_m: int, max_visit: int) -> Array[Vector2i]:
	return _spring_path_some(w, start, lo, hi, max_m, max_visit, {}, -1)


## `_spring_path` in steps: null when the clock passes t_end (usec; < 0 =
## no limit) with the flood kept in `ps`, to go on from at the next call.
static func _spring_path_some(w: VoxelWorld, start: Vector2i, lo: Vector2i, hi: Vector2i, max_m: int, max_visit: int, ps: Dictionary, t_end: int) -> Variant:
	var none: Array[Vector2i] = []
	var nbrs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if ps.is_empty():
		var h0 := w.gen_height(start.x, start.y)
		ps["buckets"] = {h0: [start]}
		ps["heads"] = {h0: 0}   # first in, first out within a height: short paths across flats
		ps["parent"] = {start: start}
		ps["key"] = h0
		ps["top"] = h0
		ps["visited"] = 0
	var buckets: Dictionary = ps["buckets"]
	var heads: Dictionary = ps["heads"]
	var parent: Dictionary = ps["parent"]
	var key: int = ps["key"]
	var top: int = ps["top"]
	var found := Vector2i(-1073741824, 0)
	var visited: int = ps["visited"]
	var n := 0
	while key <= top and visited < max_visit:
		var b = buckets.get(key)
		if b == null or int(heads[key]) >= (b as Array).size():
			key += 1
			continue
		n += 1
		if t_end >= 0 and (n & 63) == 0 and Time.get_ticks_usec() >= t_end:
			ps["key"] = key
			ps["top"] = top
			ps["visited"] = visited
			return null
		var p: Vector2i = (b as Array)[int(heads[key])]
		heads[key] = int(heads[key]) + 1
		visited += 1
		for d in nbrs:
			var q: Vector2i = p + d
			if parent.has(q):
				continue
			if q.x < lo.x or q.y < lo.y or q.x > hi.x or q.y > hi.y or absi(q.x - start.x) + absi(q.y - start.y) > max_m:
				continue
			if w.water_surface(q.x, q.y) >= 0:
				found = p
				break
			if not spans_at(w, q.x, q.y).is_empty():
				continue
			var hq := w.gen_height(q.x, q.y)
			if hq < 0:
				continue
			parent[q] = p
			var k := maxi(hq, key)
			if not buckets.has(k):
				buckets[k] = []
				heads[k] = 0
			(buckets[k] as Array).append(q)
			top = maxi(top, k)
			if k < key:
				key = k
		if found.x != -1073741824:
			break
	if found.x == -1073741824:
		return none
	var path: Array[Vector2i] = []
	var c := found
	while c != start:
		path.append(c)
		c = parent[c]
	path.append(start)
	path.reverse()
	return path


## One block of a cave spring's stream: bed of gravel one block under water
## standing at level, current flow.
static func _set_runnel(w: VoxelWorld, p: Vector2i, level: int, flow: Vector2) -> void:
	var col: Array = w.column(Vector2i(p.x >> 4, p.y >> 4))
	var ci := (p.x & 15) + (p.y & 15) * 16
	var hs: PackedInt32Array = col[0]
	var wd: PackedFloat32Array = col[1]
	var fl: PackedVector2Array = col[2]
	var gr: PackedInt32Array = col[3]
	var tp: PackedInt32Array = col[4]
	var hv: PackedInt32Array = col[5]
	hs[ci] = level - 1
	wd[ci] = 0.0
	fl[ci] = flow
	gr[ci * 3] = VoxelDefs.GRAVEL
	gr[ci * 3 + 1] = 1
	tp[ci] = level
	hv[ci] = 0
	col[0] = hs
	col[1] = wd
	col[2] = fl
	col[3] = gr
	col[4] = tp
	col[5] = hv


## Bring the generator's distance to water at (x, z) down to d.
static func _near_water(w: VoxelWorld, x: int, z: int, d: float) -> void:
	var col = w.column(Vector2i(x >> 4, z >> 4))
	if col == null:
		return
	var wd: PackedFloat32Array = col[1]
	var ci := (x & 15) + (z & 15) * 16
	if wd[ci] > d:
		wd[ci] = d
		col[1] = wd


## The cave spans of block column (x, z), or an empty array (no cave there
## or no data loaded).
static func spans_at(w: VoxelWorld, x: int, z: int) -> PackedInt32Array:
	var col = w.column(Vector2i(x >> 4, z >> 4))
	if col == null or (col as Array).size() < 7:
		return PackedInt32Array()
	var sp = (col[6] as Dictionary).get((x & 15) + (z & 15) * 16)
	return PackedInt32Array() if sp == null else sp


## True when (x, y, z) is in a cave's open space (generated, before edits).
static func in_cave(w: VoxelWorld, x: int, y: int, z: int) -> bool:
	var sp := spans_at(w, x, z)
	for s in range(0, sp.size(), 2):
		if y >= sp[s] and y <= sp[s + 1]:
			return true
	return false


## The block a cave puts at (x, y, z), or -1 where the cave doesn't change the
## rock: air in the spans, a stalagmite on the floor or a stalactite under
## the roof of a span tall enough and deep enough, clay in patches of the
## floor. ids: [stalagmite, stalactite, clay]; ch: [stalagmite chance,
## stalactite chance, clay share, formation depth]. Static and stateless:
## workers call it (fill_column) and so does gen_block.
static func cave_block(x: int, y: int, z: int, world_seed: int, spans: PackedInt32Array, h: int,
		ids: PackedInt32Array, ch: PackedFloat32Array) -> int:
	for s in range(0, spans.size(), 2):
		var y0 := spans[s]
		var y1 := spans[s + 1]
		if y == y0 - 1:
			if WorldGenerator.hash3(x >> 2, y - Basins.LIFT, z >> 2, world_seed + SALT + 3) < ch[2]:
				return ids[2]
			return -1
		if y < y0 or y > y1:
			continue
		if y1 - y0 >= 2 and h - y1 >= int(ch[3]):
			var roll := WorldGenerator.hash3(x, y0 - Basins.LIFT, z, world_seed + SALT + 1)
			if y == y0 and roll < ch[0]:
				return ids[0]
			if y == y1 and WorldGenerator.hash3(x, y1 - Basins.LIFT, z, world_seed + SALT + 2) < ch[1]:
				return ids[1]
		return VoxelDefs.AIR
	return -1


## Lay the formations of chunk column cc (main thread, after its fill):
## stalagmites and stalactites are shape states outside the identity
## palette, so the column fill leaves their blocks open and they are set
## here, as generator output (the chunk's modified flag kept, no edit
## counted). A chunk a player changed keeps its own blocks.
static func stamp(w: VoxelWorld, cc: Vector2i) -> void:
	var col = w.column(cc)
	if col == null or (col as Array).size() < 7 or (col[6] as Dictionary).is_empty() or w.gen == null:
		return
	var gen := w.gen
	var hs: PackedInt32Array = col[0]
	var quiet := w.quiet_edits
	w.quiet_edits = true
	for ci in (col[6] as Dictionary):
		var sp: PackedInt32Array = col[6][ci]
		var x: int = cc.x * 16 + (int(ci) & 15)
		var z: int = cc.y * 16 + (int(ci) >> 4)
		for s in range(0, sp.size(), 2):
			for y in [sp[s], sp[s + 1]]:
				var m := cave_block(x, y, z, gen.seed, sp, hs[int(ci)], gen._cave_ids, gen._cave_ch)
				if m < BlockRegistry.IDENTITY_MAX:
					continue
				var ch := w.chunk_at(Vector3i(x >> 4, int(y) >> 4, z >> 4))
				if ch.modified or w.get_block(x, y, z) != VoxelDefs.AIR:
					continue
				w.set_block(x, y, z, m)
				ch.modified = false
	w.quiet_edits = quiet


# --- darkness (question 661) -------------------------------------------------

## The sky field of a chunk: for each of its 17 block layers (wy0 .. wy0 + 16)
## and each column of the (16 + 2 FIELD_R)² area around it, the distance
## (blocks, across) to the nearest column whose sky top is at or below that
## layer. tops: the sky top of each column of that area (row-major, x
## fastest); -1 where unknown (counted open). Empty when every point of the
## chunk is open to the sky (nothing to darken). Static, for worker threads.
static func sky_field(tops: PackedInt32Array, wy0: int) -> PackedFloat32Array:
	var n := 16 + FIELD_R * 2
	var hi := -1
	for t in tops:
		hi = maxi(hi, t)
	if hi <= wy0:
		return PackedFloat32Array()
	var far := float(FIELD_R + 1) * 1.5
	var out := PackedFloat32Array()
	out.resize(17 * n * n)
	var d := PackedFloat32Array()
	d.resize(n * n)
	for ly in 17:
		var y := wy0 + ly
		var any_open := false
		var any_shut := false
		for i in n * n:
			if tops[i] <= y:
				d[i] = 0.0
				any_open = true
			else:
				d[i] = far
				any_shut = true
		if any_shut and any_open:
			# Two-pass chamfer distance (1, 1.4).
			for z in n:
				for x in n:
					var i := x + z * n
					var v := d[i]
					if v == 0.0:
						continue
					if x > 0:
						v = minf(v, d[i - 1] + 1.0)
					if z > 0:
						v = minf(v, d[i - n] + 1.0)
						if x > 0:
							v = minf(v, d[i - n - 1] + 1.4)
						if x < n - 1:
							v = minf(v, d[i - n + 1] + 1.4)
					d[i] = v
			for z in range(n - 1, -1, -1):
				for x in range(n - 1, -1, -1):
					var i := x + z * n
					var v := d[i]
					if v == 0.0:
						continue
					if x < n - 1:
						v = minf(v, d[i + 1] + 1.0)
					if z < n - 1:
						v = minf(v, d[i + n] + 1.0)
						if x < n - 1:
							v = minf(v, d[i + n + 1] + 1.4)
						if x > 0:
							v = minf(v, d[i + n - 1] + 1.4)
					d[i] = v
		var base := ly * n * n
		for i in n * n:
			out[base + i] = d[i]
	return out


## Daylight share (0-1) at chunk-local point p (metres from the chunk's
## corner) from a sky field: full within `lit_m` of an opening, none past
## `lit_m + fade_m`.
static func sky_of(field: PackedFloat32Array, p: Vector3, lit_m: float, fade_m: float) -> float:
	if field.is_empty():
		return 1.0
	var n := 16 + FIELD_R * 2
	var lx := clampi(floori(p.x) + FIELD_R, 0, n - 1)
	var lz := clampi(floori(p.z) + FIELD_R, 0, n - 1)
	var ly := clampi(floori(p.y), 0, 16)
	var dist := field[ly * n * n + lx + lz * n]
	return clampf(1.0 - (dist - lit_m) / maxf(0.1, fade_m), 0.0, 1.0)


## What the mesher needs to work out chunk cc's sky tops (main thread,
## cheap): the generated heights of the 3 x 3 chunk columns around it, and
## the sky top of every column of the area that a player dug open (only
## where a chunk was changed). Put in the mesh snapshot; `tops_from` turns it
## into the tops on the worker. Empty (nothing to darken, the usual case)
## unless a cave or a player's digging is near the chunk.
static func sky_input(w: VoxelWorld, cc: Vector3i) -> Array:
	var cols: Array = []
	var over := PackedInt32Array()
	var wy0 := cc.y * 16
	var near := false
	var x0 := cc.x * 16 - FIELD_R
	var z0 := cc.z * 16 - FIELD_R
	var n := 16 + FIELD_R * 2
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := Vector2i(cc.x + dx, cc.z + dz)
			var col = w.column(k)
			var hs := PackedInt32Array() if col == null else (col[0] as PackedInt32Array)
			cols.append(hs)
			if hs.is_empty():
				continue
			if not near and (col as Array).size() > 6:
				for sp in (col[6] as Dictionary).values():
					var p: PackedInt32Array = sp
					for i in range(0, p.size(), 2):
						if p[i + 1] >= wy0 - 1 and p[i] <= wy0 + 16:
							near = true
							break
					if near:
						break
			if not _column_modified(w, k):
				continue
			near = true
			for lz in 16:
				for lx in 16:
					var x := k.x * 16 + lx
					var z := k.y * 16 + lz
					if x < x0 or z < z0 or x >= x0 + n or z >= z0 + n:
						continue
					var h := hs[lx + lz * 16]
					var t := sky_top(w, x, z, h)
					if t != h + 1:
						over.append_array(PackedInt32Array([x - x0, z - z0, t]))
	return [cols, over] if near else []


static func _column_modified(w: VoxelWorld, k: Vector2i) -> bool:
	for cy in w.levels(k.x, k.y):
		var c = w.chunks.get(Vector3i(k.x, cy, k.y))
		if c != null and (c as ChunkData).modified:
			return true
	return false


## The sky tops sky_field needs (worker): for each column of the
## (16 + 2 FIELD_R)² area around chunk cc, the lowest y open to the sky down
## from the ground (`sky_top`); -1 where unknown. Empty when the chunk is
## wholly above the ground there.
static func tops_from(input: Array, cc: Vector3i) -> PackedInt32Array:
	if input.is_empty():
		return PackedInt32Array()
	var n := 16 + FIELD_R * 2
	var cols: Array = input[0]
	var over: PackedInt32Array = input[1]
	var out := PackedInt32Array()
	out.resize(n * n)
	var x0 := cc.x * 16 - FIELD_R
	var z0 := cc.z * 16 - FIELD_R
	var hi := -1
	for lz in n:
		var z := z0 + lz
		var rz := (z >> 4) - cc.z + 1
		for lx in n:
			var x := x0 + lx
			var hs: PackedInt32Array = cols[((x >> 4) - cc.x + 1) + rz * 3]
			var t := -1
			if not hs.is_empty():
				t = hs[(x & 15) + (z & 15) * 16] + 1
			out[lx + lz * n] = t
			hi = maxi(hi, t)
	if hi <= cc.y * 16:
		return PackedInt32Array()
	for i in range(0, over.size(), 3):
		out[over[i] + over[i + 1] * n] = over[i + 2]
	return out


## The lowest y open to the sky in column (x, z) down from its generated
## ground h (after cave mouths): h + 1 where no one has dug it open, lower
## where a player dug down. What stands above the ground (huts, roofs) is
## left out, so only rock and soil darken a place. Never fills a column.
static func sky_top(w: VoxelWorld, x: int, z: int, h: int) -> int:
	var c = w.chunks.get(Vector3i(x >> 4, h >> 4, z >> 4))
	if c == null or (c as ChunkData).pending or not (c as ChunkData).modified:
		return h + 1
	var y := h
	var stop := maxi(1, h - 64)
	while y > stop:
		var ch = w.chunks.get(Vector3i(x >> 4, y >> 4, z >> 4))
		if ch == null or (ch as ChunkData).pending:
			return y + 1
		var m := w.get_block(x, y, z)
		if m == VoxelDefs.SUBDIV or VoxelDefs.solid(m):
			return y + 1
		y -= 1
	return y + 1


## Daylight share (0-1) at world point p for the eye (main thread): how far
## across it is to a column open to the sky at its height, by the same rule
## as the block faces.
static func eye_sky(w: VoxelWorld, p: Vector3) -> float:
	var c := cfg()
	var lit := float(c.get("lit_m", 2.0))
	var fade := float(c.get("fade_m", 6.0))
	var reach := ceili(lit + fade)
	var y := floori(p.y)
	var bx := floori(p.x)
	var bz := floori(p.z)
	if _sky_top(w, bx, bz) <= y:
		return 1.0
	var best := INF
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var dd := sqrt(float(dx * dx + dz * dz))
			if dd >= best or dd > reach:
				continue
			if _sky_top(w, bx + dx, bz + dz) <= y:
				best = dd
	return clampf(1.0 - (best - lit) / maxf(0.1, fade), 0.0, 1.0)


static func _sky_top(w: VoxelWorld, x: int, z: int) -> int:
	var h := w.gen_height(x, z)
	return -1 if h < 0 else sky_top(w, x, z, h)


## Put each vertex's daylight share (0-1) in its colour's alpha, for the
## block shader (ambient occlusion). Vertices are chunk-local. A vertex is
## looked at from the open space in front of its face (half a block out),
## at the layers either side of it (a side face's corner sits between two),
## the brighter counting; the field is only worked out when some vertex is
## under cover. Static, for the mesher's worker threads: tops from tops_from.
static func shade_vertices(ov: PackedVector3Array, on: PackedVector3Array, oc: PackedColorArray,
		tops: PackedInt32Array, wy0: int, lit: float, fade: float) -> void:
	if tops.is_empty():
		return
	var n := 16 + FIELD_R * 2
	var nn := n * n
	var inv := 1.0 / maxf(0.1, fade)
	var field := PackedFloat32Array()
	for i in ov.size():
		var v := ov[i]
		var nv := on[i]
		var px := v.x + nv.x * 0.5
		var pz := v.z + nv.z * 0.5
		var ly_hi: int
		var ly_lo: int
		if absf(nv.y) > 0.5:
			ly_hi = clampi(floori(v.y + nv.y * 0.5), 0, 16)
			ly_lo = ly_hi
		else:
			ly_hi = clampi(floori(v.y + 0.01), 0, 16)
			ly_lo = clampi(floori(v.y - 0.01), 0, 16)
		var ci := clampi(floori(px) + FIELD_R, 0, n - 1) + clampi(floori(pz) + FIELD_R, 0, n - 1) * n
		if tops[ci] <= wy0 + ly_hi:
			continue   # open to the sky: alpha stays 1
		if field.is_empty():
			field = sky_field(tops, wy0)
			if field.is_empty():
				return
		var best := 0.0
		for ly in [ly_lo, ly_hi]:
			var sum := 0.0
			for k in 4:
				var sx := px + (0.45 if (k & 1) == 1 else -0.45)
				var sz := pz + (0.45 if (k & 2) == 2 else -0.45)
				var cj := clampi(floori(sx) + FIELD_R, 0, n - 1) + clampi(floori(sz) + FIELD_R, 0, n - 1) * n
				sum += clampf(1.0 - (field[int(ly) * nn + cj] - lit) * inv, 0.0, 1.0)
			best = maxf(best, sum * 0.25)
		var c := oc[i]
		c.a = best
		oc[i] = c


# --- cave air (question 664) -------------------------------------------------

## How far the air at pos is pulled toward the deep ground's temperature
## (0 in the open, up to air_share deep in a cave): by the daylight share at
## head height, below deep_sky counting as deep.
static func air_pull(w: VoxelWorld, pos: Vector3) -> float:
	if w == null:
		return 0.0
	var c := cfg()
	var sky := eye_sky(w, pos + Vector3(0.0, 1.5, 0.0))
	if sky >= 0.999:
		return 0.0
	var deep := clampf(float(c.get("deep_sky", 0.3)), 0.0, 0.99)
	return float(c.get("air_share", 0.85)) * clampf((1.0 - sky) / (1.0 - deep), 0.0, 1.0)


## air_pull for player pid, kept for a while per player (warmth sources are
## asked every game-minute step).
static func pull_for(a: GameAuthority, pid: int) -> float:
	var p: Vector3 = a.players[pid]["pos"]
	var cache: Dictionary = a.get_meta("cave_air", {})
	var k = cache.get(pid)
	if k != null and ((k as Array)[0] as Vector3).distance_squared_to(p) < 0.25:
		return float((k as Array)[1])
	var v := air_pull(a.world, p)
	cache[pid] = [p, v]
	a.set_meta("cave_air", cache)
	return v


## Warmth source "cave": degrees C the cave's steady air adds (or takes) for
## player pid, against the air outside.
static func warmth_for(a: GameAuthority, pid: int) -> float:
	if a.clock == null:
		return 0.0
	var share := pull_for(a, pid)
	if share <= 0.0:
		return 0.0
	var lat := Climate.latitude_at(a.world, a.players[pid]["pos"])
	var cool := Climate.cool_at(a.world, a.players[pid]["pos"])
	return (Cellars.earth_c(a.clock.hours, lat, cool) - Survival.air_c(a.clock.hours, lat, cool)) * share
