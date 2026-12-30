class_name GreatCavern
extends RefCounted
## The great cavern (Block, 2026-12-30; the first winter plan's second
## landmark): one huge cave in each world, from_m from where a new game starts,
## with a band of copper ore across its walls. A wide way runs down into it,
## gentle enough for the ox cart, and a pale crag stands over the mouth.
##
## The place is worked out from the seed and the terrain alone (`find`), so
## every machine and every build order gets the same one. It lies wholly inside
## one region, and is made with that region: `carve` opens it in the column data
## (as Caves does) and raises the crag, `stamp` lays its rock and ore as each
## chunk column fills. Numbers in data/caves.json "great_cavern".

const SALT := 6641
const META := "great_cavern_site"
const PAGE := "great_cavern"
const FOUND := "great_cavern:found"
## Rows of limestone laid under the hall's floor and over its roof.
const SHELL_UP := 2
## A column's kind in `_plan`.
const CRAG := 1
const ROCK := 2
const VEIN := 3


static func cfg() -> Dictionary:
	return GameData.caves_cfg().get("great_cavern", {})


static func validate(caves: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = caves.get("great_cavern", {})
	for k in ["from_m", "tries", "hall_half_length", "hall_half_width", "hall_height", "roof", "way_half_width",
			"way_height", "run_per_down", "max_down", "vein_from", "vein_rows", "vein_width", "grey_share",
			"pool_half", "crag_height", "crag_radius", "find_m", "mist", "map_sign", "map_name", "found", "journal"]:
		if not c.has(k):
			errors.append("caves.json: great_cavern.%s missing" % k)
	if (c.get("from_m", []) as Array).size() != 2:
		errors.append("caves.json: great_cavern.from_m needs a nearest and a farthest distance")


# --- the place -------------------------------------------------------------------

## This world's great cavern, or {} when it has none (no room for one, no
## generator), or for now while a region is being made in the background: the
## search reads caches its workers add to.
static func of(w: VoxelWorld) -> Dictionary:
	if w == null or w.gen == null or cfg().is_empty():
		return {}
	if not w.has_meta(META):
		if w.gen.job_region() != null:
			return {}
		w.set_meta(META, find(w.gen))
	return w.get_meta(META)


## The place, for the generator itself while it makes a region (its column
## workers are done by then; a fill started meanwhile is waited for).
static func site(gen: WorldGenerator) -> Dictionary:
	var w := gen.world
	if cfg().is_empty():
		return {}
	if not w.has_meta(META):
		w.prefill_poll(true)
		w.set_meta(META, find(gen))
	return w.get_meta(META)


static func reset(w: VoxelWorld) -> void:
	if w.has_meta(META):
		w.remove_meta(META)


static func _start() -> Vector2:
	var near: Array = SettlementSites.cfg().get("first_near", [108, 128])
	return Vector2(float(near[0]), float(near[1]))


## True when region r reaches into the band of distances the cavern lies in,
## so a region near the start never pays for the search.
static func may_hold(r: Vector2i) -> bool:
	var band: Array = cfg().get("from_m", [0, 0])
	var from := _start()
	var lo := Vector2(r * WorldGenerator.REGION)
	var hi := lo + Vector2.ONE * WorldGenerator.REGION
	var nearest := from.clamp(lo, hi).distance_to(from)
	var farthest := Vector2(maxf(absf(lo.x - from.x), absf(hi.x - from.x)), maxf(absf(lo.y - from.y), absf(hi.y - from.y))).length()
	return farthest >= float(band[0]) and nearest <= float(band[1])


static func find(gen: WorldGenerator) -> Dictionary:
	var c := cfg()
	var from := _start()
	var band: Array = c["from_m"]
	var turn := WorldGenerator.hash3(1, 0, 0, gen.seed + SALT) * TAU
	var cols := {}
	var best := {}
	var passed := 0
	for k in int(c["tries"]):
		var ang := turn + k * 2.39996
		var dist := lerpf(float(band[0]), float(band[1]), WorldGenerator.hash3(k, 1, 0, gen.seed + SALT))
		var x := floori(from.x + cos(ang) * dist)
		var z := floori(from.y + sin(ang) * dist)
		if not gen._inside(x, z, 140) or not _mouth_fits(gen, cols, x, z):
			continue
		var got := _lay_at(gen, cols, x, z, k)
		if got.is_empty():
			continue
		passed += 1
		if best.is_empty() or int(got["rise"]) > int(best["rise"]):
			best = got
		if passed >= 4 or int(best["rise"]) >= 6:
			break
	return best


## Dry grass or earth, well away from water.
static func _mouth_fits(gen: WorldGenerator, cols: Dictionary, x: int, z: int) -> bool:
	var col := GatheringSite._column(gen, cols, x, z)
	var i := (x & 15) + (z & 15) * 16
	if (col["water_dist"] as PackedFloat32Array)[i] < 24.0:
		return false
	var top: int = (col["grounds"] as PackedInt32Array)[i * 3]
	if top < gen._half_base.size() and gen._half_base[top] != 0:
		top = gen._half_base[top]
	return top == VoxelDefs.GRASS or top == VoxelDefs.DIRT


## [ground height, distance to water] at (x, z).
static func _ground(gen: WorldGenerator, cols: Dictionary, x: int, z: int) -> Vector2:
	var col := GatheringSite._column(gen, cols, x, z)
	var i := (x & 15) + (z & 15) * 16
	return Vector2((col["heights"] as PackedInt32Array)[i], (col["water_dist"] as PackedFloat32Array)[i])


## The cavern with its mouth at (x, z), heading into whichever of eight ways
## the land rises most and has room, or {}.
static func _lay_at(gen: WorldGenerator, cols: Dictionary, x: int, z: int, k: int) -> Dictionary:
	var c := cfg()
	var a := float(c["hall_half_length"])
	var b := float(c["hall_half_width"])
	var run := float(c["run_per_down"])
	var max_down := int(c["max_down"])
	var mouth := Vector2(x + 0.5, z + 0.5)
	var hm := int(_ground(gen, cols, x, z).x)
	var region := Vector2i(floori(float(x) / WorldGenerator.REGION), floori(float(z) / WorldGenerator.REGION))
	var turn := int(WorldGenerator.hash3(k, 2, 0, gen.seed + SALT) * 8.0)
	var ways: Array = []
	for n in 8:
		var d := Vector2.from_angle(TAU * float((turn + n) % 8) / 8.0)
		var p := mouth + d * 60.0
		ways.append([_ground(gen, cols, floori(p.x), floori(p.y)).x, d])
	ways.sort_custom(func(m, o): return float(m[0]) > float(o[0]))
	for way in ways.slice(0, 3):
		var d: Vector2 = way[1]
		var side := Vector2(-d.y, d.x)
		var depth := 12
		var gmin := 0
		var ok := true
		for pass_i in 2:
			var len_m := depth * run + 4.0
			var uc := len_m + a - 2.0
			gmin = 1 << 20
			for i: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				for j: float in [-1.0, 0.0, 1.0]:
					var shrink := sqrt(maxf(0.0, 1.0 - i * i))
					var p := mouth + d * (uc + i * a) + side * (j * b * shrink)
					var g := _ground(gen, cols, floori(p.x), floori(p.y))
					gmin = mini(gmin, int(g.x))
					ok = ok and g.y >= 16.0
			# The hall's roof keeps its rock under the lowest ground over it.
			var need := hm + int(c["hall_height"]) + int(c["roof"]) - gmin
			if not ok or need > max_down:
				ok = false
				break
			depth = maxi(4, need)
		if not ok or hm + 1 - depth < 8:
			continue
		# The way in starts level with the land before it, so a cart rolls up to it.
		for u: float in [-9.0, -6.0, -3.0]:
			for v: float in [-2.0, 0.0, 2.0]:
				var p := mouth + d * u + side * v
				ok = ok and absi(int(_ground(gen, cols, floori(p.x), floori(p.y)).x) - hm) <= 1
		if not ok:
			continue
		var len_m := depth * run + 4.0
		var s := {"pos": Vector3(mouth.x, hm + 1.0, mouth.y), "d": d, "f0": hm + 1, "f": hm + 1 - depth,
			"depth": depth, "len": len_m, "rise": gmin - hm, "seed": gen.seed}
		var bbox := _bbox(s)
		var lo := region * WorldGenerator.REGION + Vector2i.ONE * 40
		var hi := (region + Vector2i.ONE) * WorldGenerator.REGION - Vector2i.ONE * 40
		if bbox.position.x < lo.x or bbox.position.y < lo.y or bbox.end.x > hi.x or bbox.end.y > hi.y:
			continue
		for u in range(0, int(len_m), 6):
			var p := mouth + d * float(u)
			var g := _ground(gen, cols, floori(p.x), floori(p.y))
			if g.y < 12.0 or int(g.x) < floor_at(s, float(u)) - 1:
				ok = false
		if not ok:
			continue
		s["region"] = region
		s["bbox"] = bbox
		return s
	return {}


## The block columns the cavern and its crag touch.
static func _bbox(s: Dictionary) -> Rect2i:
	var c := cfg()
	var d: Vector2 = s["d"]
	var side := Vector2(-d.y, d.x)
	var mouth := Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z)
	var a := float(c["hall_half_length"])
	var half := float(c["hall_half_width"]) + float(c["vein_width"]) + 2.0
	var end := float(s["len"]) + 2.0 * a + 2.0
	var box := Rect2(mouth, Vector2.ZERO)
	for u: float in [-8.0, end]:
		for v: float in [-half, half]:
			box = box.expand(mouth + d * u + side * v)
	return Rect2i(Vector2i(floori(box.position.x), floori(box.position.y)), Vector2i(ceili(box.size.x) + 1, ceili(box.size.y) + 1))


# --- its shape -------------------------------------------------------------------

## The way's floor (the lowest open block) u metres in from the mouth.
static func floor_at(s: Dictionary, u: float) -> int:
	return int(s["f0"]) - clampi(floori((u - 2.0) / float(cfg()["run_per_down"])), 0, int(s["depth"]))


## Block column (x, z) in the cavern's own measure: u metres in from the mouth
## along its axis, v metres to the side.
static func _uv(s: Dictionary, x: int, z: int) -> Vector2:
	var d: Vector2 = s["d"]
	var p: Vector3 = s["pos"]
	var at := Vector2(x + 0.5 - p.x, z + 0.5 - p.z)
	return Vector2(at.dot(d), at.dot(Vector2(-d.y, d.x)))


## A position u metres in and v to the side, at height y.
static func point(s: Dictionary, u: float, v: float, y: float) -> Vector3:
	var d: Vector2 = s["d"]
	var p: Vector3 = s["pos"]
	var at := Vector2(p.x, p.z) + d * u + Vector2(-d.y, d.x) * v
	return Vector3(at.x, y, at.y)


static func _hall_u(s: Dictionary) -> float:
	return float(s["len"]) + float(cfg()["hall_half_length"]) - 2.0


## How far out in the hall's oval column (u, v) lies (1 = the wall), a little
## ragged from column to column.
static func _oval(s: Dictionary, x: int, z: int, uv: Vector2, grow := 0.0) -> float:
	var c := cfg()
	var du := (uv.x - _hall_u(s)) / (float(c["hall_half_length"]) + grow)
	var dv := uv.y / (float(c["hall_half_width"]) + grow)
	var ragged := 1.0 + (WorldGenerator.hash3(x >> 1, 0, z >> 1, int(s["seed"]) + SALT + 3) - 0.5) * 0.14
	return (du * du + dv * dv) * ragged


static func in_way(s: Dictionary, x: int, z: int) -> bool:
	var uv := _uv(s, x, z)
	return uv.x >= -2.0 and uv.x <= float(s["len"]) + 4.0 and absf(uv.y) <= float(cfg()["way_half_width"]) + 0.2


static func in_pool(s: Dictionary, x: int, z: int) -> bool:
	var c := cfg()
	var uv := _uv(s, x, z)
	var half: Array = c["pool_half"]
	var du := (uv.x - _hall_u(s) - float(c["hall_half_length"]) * 0.45) / float(half[0])
	var dv := (uv.y - float(c["hall_half_width"]) * 0.38) / float(half[1])
	return du * du + dv * dv <= 1.0 and _oval(s, x, z, uv) < 0.8


## The open blocks of column (x, z) as [bottom, top] pairs, lowest first.
static func open_spans(s: Dictionary, x: int, z: int) -> PackedInt32Array:
	var c := cfg()
	var uv := _uv(s, x, z)
	var out := PackedInt32Array()
	var r2 := _oval(s, x, z, uv)
	if r2 <= 1.0:
		var h := float(c["hall_height"])
		var bottom := int(s["f"]) - (1 if in_pool(s, x, z) else 0)
		var top := int(s["f"]) + int(h * 0.55 + h * 0.45 * sqrt(1.0 - r2)) - 1
		out.append_array(PackedInt32Array([bottom, top]))
	if in_way(s, x, z):
		var lo := floor_at(s, uv.x)
		_add_span(out, lo, lo + int(c["way_height"]) - 1)
	return out


## Join [lo, hi] into a list of [bottom, top] pairs.
static func _add_span(spans: PackedInt32Array, lo: int, hi: int) -> void:
	var pairs: Array = [[lo, hi]]
	for i in range(0, spans.size(), 2):
		pairs.append([spans[i], spans[i + 1]])
	pairs.sort_custom(func(m, o): return int(m[0]) < int(o[0]))
	spans.clear()
	for p in pairs:
		var n := spans.size()
		if n > 0 and int(p[0]) <= spans[n - 1] + 1:
			spans[n - 1] = maxi(spans[n - 1], int(p[1]))
		else:
			spans.append_array(PackedInt32Array([int(p[0]), int(p[1])]))


## How many blocks the crag stands over the ground of column (x, z): a pale
## stack beside the mouth, 0 off it.
static func crag_rise(s: Dictionary, x: int, z: int) -> int:
	var c := cfg()
	var uv := _uv(s, x, z)
	if absf(uv.y) <= float(c["way_half_width"]) + 1.0:
		return 0
	var radius := float(c["crag_radius"])
	var tall := float(c["crag_height"])
	var side := float(c["way_half_width"]) + radius + 0.5
	var ragged := 0.75 + WorldGenerator.hash3(x >> 1, 2, z >> 1, int(s["seed"]) + SALT + 6) * 0.5
	# The tall stack, and a lower shoulder behind it.
	var rise := 0.0
	for part: Vector3 in [Vector3(0.0, side, 1.0), Vector3(radius * 1.3, side + 1.5, 0.6)]:
		var far := Vector2(uv.x - part.x, uv.y - part.y).length() / (radius * part.z + radius * (1.0 - part.z) * 0.6) * ragged
		if far <= 1.0:
			rise = maxf(rise, tall * part.z * (1.0 - far * far * 0.6))
	if rise <= 0.0:
		return 0
	var jag := WorldGenerator.hash3(x, 1, z, int(s["seed"]) + SALT + 4) * 3.0 - 1.5
	return maxi(1, roundi(rise + jag))


## A cave formation on the floor of the cart's road, which would stop it: the
## way in, and on to the middle of the hall.
static func in_the_road(s: Dictionary, x: int, y: int, z: int) -> bool:
	if s.is_empty() or not (s["bbox"] as Rect2i).has_point(Vector2i(x, z)):
		return false
	var uv := _uv(s, x, z)
	return uv.x >= -2.0 and uv.x <= _hall_u(s) and absf(uv.y) <= float(cfg()["way_half_width"]) + 0.2 \
			and y == floor_at(s, uv.x)


## True where nothing generated may stand: the land before the mouth, the crag.
static func keeps_clear(w: VoxelWorld, p: Vector3) -> bool:
	if not w.has_meta(META):
		return false
	var s: Dictionary = w.get_meta(META)
	if s.is_empty():
		return false
	var x := floori(p.x)
	var z := floori(p.z)
	if not (s["bbox"] as Rect2i).grow(8).has_point(Vector2i(x, z)):
		return false
	var uv := _uv(s, x, z)
	if uv.x >= -16.0 and uv.x <= 6.0 and absf(uv.y) <= float(cfg()["way_half_width"]) + 3.0:
		return p.y > float(s["f0"]) - 6.0
	return crag_rise(s, x, z) > 0


## What the cavern does with block column (x, z): [kind, lowest y, highest y,
## the vein's lowest y], kind 0 nothing, CRAG, ROCK (limestone) or VEIN.
static func _plan(s: Dictionary, x: int, z: int) -> PackedInt32Array:
	if s.is_empty() or not (s["bbox"] as Rect2i).has_point(Vector2i(x, z)):
		return PackedInt32Array([0, 0, -1, 0])
	if crag_rise(s, x, z) > 0:
		return PackedInt32Array([CRAG, int(s["f0"]) - 3, 1 << 20, 0])
	var c := cfg()
	var uv := _uv(s, x, z)
	var f: int = s["f"]
	var lo := f - SHELL_UP
	var hi := f + int(c["hall_height"]) - 1 + SHELL_UP
	if _oval(s, x, z, uv) <= 1.0:
		return PackedInt32Array([ROCK, lo, hi, 0])   # the floor under the hall and the rock over it
	if _oval(s, x, z, uv, float(c["vein_width"])) > 1.0:
		return PackedInt32Array([0, 0, -1, 0])
	# The vein: a band round the wall that rises and falls a block.
	var wave := roundi(sin(atan2(uv.y, uv.x - _hall_u(s)) * 3.0))
	return PackedInt32Array([VEIN, lo, hi, f + int(c["vein_from"]) + wave])


## The block of a planned column at height y, or -1.
static func _planned(s: Dictionary, plan: PackedInt32Array, x: int, y: int, z: int, ids: PackedInt32Array, weathered: int) -> int:
	if y < plan[1] or y > plan[2]:
		return -1
	if plan[0] == CRAG:
		var worn := WorldGenerator.hash3(x, y >> 1, z, int(s["seed"]) + SALT + 7) < 0.45
		return weathered if worn else VoxelDefs.LIMESTONE
	if plan[0] == VEIN and y >= plan[3] and y < plan[3] + int(cfg()["vein_rows"]):
		var grey := WorldGenerator.hash3(x >> 1, y >> 1, z >> 1, int(s["seed"]) + SALT + 5) < float(cfg()["grey_share"])
		return ids[11] if grey else ids[2]
	return VoxelDefs.LIMESTONE


## What the cavern puts at (x, y, z) where the generator has solid ground: its
## limestone, its ore, or -1 to leave the ground as it is.
static func block(s: Dictionary, x: int, y: int, z: int, ids: PackedInt32Array, weathered: int) -> int:
	var plan := _plan(s, x, z)
	return _planned(s, plan, x, y, z, ids, weathered) if plan[0] != 0 else -1


# --- making it with its region -------------------------------------------------------

## Open region r's part of the cavern in its column data, and raise the crag.
## After the region's own caves (their water is in by then), before anything is
## placed on the ground.
static func carve(gen: WorldGenerator, r: Vector2i) -> void:
	if not may_hold(r):
		return
	var s := site(gen)
	if s.is_empty() or s["region"] != r:
		return
	var w := gen.world
	var bbox: Rect2i = s["bbox"]
	for cz in range(bbox.position.y >> 4, ((bbox.end.y - 1) >> 4) + 1):
		for cx in range(bbox.position.x >> 4, ((bbox.end.x - 1) >> 4) + 1):
			_carve_column(w, s, Vector2i(cx, cz))
	# No erratic boulder stands in the way in.
	for key: Vector2i in w.erratics.keys():
		if bbox.has_point(key) and (in_way(s, key.x, key.y) or not open_spans(s, key.x, key.y).is_empty()):
			w.erratics.erase(key)


static func _carve_column(w: VoxelWorld, s: Dictionary, cc: Vector2i) -> void:
	var col = w.column(cc)
	if col == null:
		return
	var roof := int(GameData.caves_cfg().get("roof_min", 2))
	var heights: PackedInt32Array = col[0]
	var grounds: PackedInt32Array = col[3]
	var tops: PackedInt32Array = col[4]
	var halves: PackedInt32Array = col[5]
	while (col as Array).size() < 7:
		col.append({})
	var carves: Dictionary = col[6]
	var changed := false
	for ci in 256:
		var x := cc.x * 16 + (ci & 15)
		var z := cc.y * 16 + (ci >> 4)
		var rise := crag_rise(s, x, z)
		if rise > 0:
			heights[ci] += rise
			halves[ci] = 0
			grounds[ci * 3] = VoxelDefs.LIMESTONE
			grounds[ci * 3 + 1] = 0
			carves.erase(ci)
			changed = true
			continue
		var open := open_spans(s, x, z)
		if open.is_empty():
			continue
		var old = carves.get(ci)
		if old != null:
			for i in range(0, (old as PackedInt32Array).size(), 2):
				_add_span(open, old[i], old[i + 1])
		var h := heights[ci]
		var n := open.size()
		if open[n - 1] >= h - roof:
			# It reaches the surface: the ground comes down to its floor.
			var floor_y := open[n - 2] - 1
			open.resize(n - 2)
			if floor_y >= 2 and floor_y < h:
				heights[ci] = floor_y
				halves[ci] = 0
				grounds[ci * 3] = 0
				grounds[ci * 3 + 1] = 0
				tops[ci] = mini(tops[ci], floor_y)
		var keep := PackedInt32Array()
		for i in range(0, open.size(), 2):
			if open[i + 1] < heights[ci] - roof + 1:
				keep.append_array(PackedInt32Array([open[i], open[i + 1]]))
		if keep.is_empty():
			carves.erase(ci)
		else:
			carves[ci] = keep
		changed = true
		if in_pool(s, x, z) and not keep.is_empty():
			while (col as Array).size() < 8:
				col.append({})
			(col[7] as Dictionary)[ci] = int(s["f"]) - 1
	if not changed:
		return
	col[0] = heights
	col[3] = grounds
	col[4] = tops
	col[5] = halves
	col[6] = carves


## Lay the cavern's rock and ore in chunk column cc, after its fill, as
## generator output (a chunk a player changed keeps its own blocks).
static func stamp(w: VoxelWorld, cc: Vector2i) -> void:
	if not w.has_meta(META) or w.gen == null:
		return
	var s: Dictionary = w.get_meta(META)
	if s.is_empty():
		return
	var here := Rect2i(cc * 16, Vector2i(16, 16)).intersection(s["bbox"])
	if not here.has_area():
		return
	var ids := w.gen._geo_ids
	var col = w.column(cc)
	if col == null:
		return
	var carves: Dictionary = col[6] if (col as Array).size() > 6 else {}
	var quiet := w.quiet_edits
	w.quiet_edits = true
	for z in range(here.position.y, here.end.y):
		for x in range(here.position.x, here.end.x):
			var plan := _plan(s, x, z)
			var road := in_way(s, x, z) or in_the_road(s, x, floor_at(s, _uv(s, x, z).x), z)
			if plan[0] == 0 and not road:
				continue
			var spans = carves.get((x & 15) + (z & 15) * 16)
			var h := w.gen_height(x, z)
			if road:
				_clear_road(w, s, x, z)
			for y in range(plan[1], mini(plan[2], h) + 1):
				var want := _planned(s, plan, x, y, z, ids, w.gen._weathered)
				var now := w.get_block(x, y, z)
				if now == want or now == VoxelDefs.AIR or now == VoxelDefs.WATER or now >= BlockRegistry.IDENTITY_MAX \
						or w.is_half_block(x, y, z):
					continue
				# The cave's own floor and open blocks stay as the carve made them.
				if spans != null and Caves.cave_block(x, y, z, w.gen.seed, spans, h, w.gen._cave_ids, w.gen._cave_ch) >= 0:
					continue
				_lay(w, x, y, z, want)
	w.quiet_edits = quiet


static func _clear_road(w: VoxelWorld, s: Dictionary, x: int, z: int) -> void:
	var y := floor_at(s, _uv(s, x, z).x)
	if in_the_road(s, x, y, z) and w.get_block(x, y, z) >= BlockRegistry.IDENTITY_MAX:
		_lay(w, x, y, z, VoxelDefs.AIR)


## Generator output: the chunk stays unmodified, and a player's chunk is left.
static func _lay(w: VoxelWorld, x: int, y: int, z: int, block_id: int) -> void:
	var chunk := w.chunk_at(Vector3i(x >> 4, y >> 4, z >> 4))
	if not chunk.modified:
		w.set_block(x, y, z, block_id)
		chunk.modified = false


# --- finding it ----------------------------------------------------------------

## Walking up to the mouth: into the journal once, and onto carried maps.
static func step(a: GameAuthority, pid: int) -> void:
	var s := of(a.world)
	if s.is_empty():
		return
	var c := cfg()
	var pos: Vector3 = a.players[pid]["pos"]
	var at: Vector3 = s["pos"]
	if Vector2(at.x - pos.x, at.z - pos.z).length() > float(c["find_m"]) or absf(at.y - pos.y) > 16.0:
		return
	if Journal.note(a, pid, FOUND):
		a.feedback.emit(pid, str(c["found"]))
	var marked := Maps.mark_place(a, pid, PAGE, at, str(c["map_sign"]), str(c["map_name"]))
	if not marked.is_empty():
		a.feedback.emit(pid, "You mark the %s on your %s." % [str(c["map_name"]).to_lower(), " and ".join(marked)])


## The gathering's elder draws it on the maps a player carries, far off as it
## is (AutumnGathering). True when a map took the sign.
static func tell(a: GameAuthority, pid: int) -> bool:
	var s := of(a.world)
	if s.is_empty():
		return false
	var at: Vector3 = s["pos"]
	for st in Maps.carried(a.inventory(pid)):
		Maps.lay_page_over(st, at)
	return not Maps.mark_place(a, pid, PAGE, at, str(cfg()["map_sign"]), str(cfg()["map_name"])).is_empty()


static func journal_text(id: String) -> String:
	var texts: Dictionary = cfg().get("journal", {})
	return "%s (%s)" % [str(texts.get(id, id)), GuideBook.link(PAGE, "the great cavern")]


## Where the mouth breathes mist at `hours`, or null: cold mornings only, and
## only within show_m of `at`.
static func mist_at(w: VoxelWorld, at: Vector3, hours: float) -> Variant:
	var s := of(w)
	if s.is_empty():
		return null
	var c: Dictionary = cfg()["mist"]
	var day := fposmod(hours, 24.0)
	var p: Vector3 = s["pos"]
	if day < float(c["from_hour"]) or day > float(c["to_hour"]) or Vector2(p.x - at.x, p.z - at.z).length() > float(c["show_m"]) \
			or Climate.air_c(hours, Climate.latitude_at(w, p)) > float(c["below_c"]):
		return null
	return point(s, 3.0, 0.0, p.y)
