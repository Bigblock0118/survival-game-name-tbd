class_name Ruins
extends RefCounted
## Stone Age ruins to find on the larger map (Block, question 95506 (a),
## 2026-12-27: all three kinds; docs/roadmap/mod-inspired-features.md, idea 4).
## Rare places earlier people left, each a reason to walk far:
##   standing_stones: a ring of upright stones on high ground with one stone
##                    set outside it, or a short row of stones, lined up with
##                    the sunrise at midsummer or midwinter. I on a stone
##                    reads the line (`study`), and from then on the morning
##                    sun's place on the horizon tells the season (SkyReading);
##   burial_mound:    a turfed earth mound over a stone cist, grave goods
##                    lying in it; digging into the cist notes the find;
##   hut_ring:        the dry stone footing of a round hut, its door to the
##                    south-east, a ring of half-block post holes inside the
##                    wall where the roof posts stood (Block, question 95701
##                    (b)), a cold hearth in the middle and a midden of
##                    what the people ate (shells by the sea, fish bones by a
##                    river or lake, game bones elsewhere).
## Walking up to one writes a line in the journal (once per kind) and marks it
## on every map you carry, like the old work sites (OldSites). No tech unlock
## and no fight: the reward is knowledge, a find and a landmark.
##
## WorldGenerator calls `place_region` as it finishes each region outside the
## first map, after the old work sites: per kind one roll from the seed
## against "chance", then up to "tries" places searched on the generator's
## column data. A site holds its standing blocks as a list, laid by `stamp` as
## each chunk column fills (generator output, not a player edit); its loot and
## hearth are generated entities. Sites are in the world's meta (not saved:
## the same seed finds them again). Numbers, loot and texts in
## data/discovery.json "ruins"; the design is docs/design/ruins.md.

const SALT := 9573
const META := "ruin_list"
const COLS_META := "ruin_cols"
const KINDS: Array[String] = ["standing_stones", "burial_mound", "hut_ring"]
const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
## The sun's declination at the solstices, as main.gd's MAX_DECLINATION moves
## the drawn sun through the year.
const SOLSTICE_DECL := 23.44
## Where grave goods lie in a cist's cell, from its middle.
const QUARTERS: Array[Vector2] = [Vector2(-0.22, -0.22), Vector2(0.22, 0.22), Vector2(0.22, -0.22), Vector2(-0.22, 0.22)]


static func cfg() -> Dictionary:
	return GameData.discovery().get("ruins", {})


static func kind_cfg(kind: String) -> Dictionary:
	return (cfg().get("kinds", {}) as Dictionary).get(kind, {})


## [{"kind", "pos": Vector3 centre on the ground, "y0": the block level it
## stands at, "blocks": [[Vector3i, block name]], "k", and per kind:
## "stones" (Vector2i columns of upright stones), "winter" (bool), "form"
## ("ring" or "row"); "cist" (Vector3i, the cist's first air cell) and "cist2";
## "midden" ("shell", "fish" or "game")}], set by `place_region`.
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


static func reset(w: VoxelWorld) -> void:
	w.set_meta(META, [])
	w.set_meta(COLS_META, {})


## Unit direction on the ground (x east, y south) toward where the sun comes up
## at midsummer (or midwinter), for the latitude the sky is drawn at.
static func rise_dir(winter: bool) -> Vector2:
	return rise_dir_at(-SOLSTICE_DECL if winter else SOLSTICE_DECL)


## Unit direction on the ground (x east, y south) toward where the sun comes up
## when its declination is `decl` degrees.
static func rise_dir_at(decl: float) -> Vector2:
	var lat := float(SkyLight.cfg()["sun"]["latitude_deg"])
	var h0 := acos(clampf(-tan(deg_to_rad(lat)) * tan(deg_to_rad(decl)), -1.0, 1.0))
	var d := SkyLight.body_dir(-h0, decl, lat)
	return Vector2(d.x, d.z).normalized()


# --- placing a region's ruins --------------------------------------------------

## Region r's ruins: find them among the region's `trees`, add them to the
## world's ruins and return their entities. None in the first map.
static func place_region(gen: WorldGenerator, r: Vector2i, trees: Array) -> Array:
	var c := cfg()
	if c.is_empty() or WorldGenerator.in_first_map(r):
		return []
	var mine: Array = []
	var out: Array = []
	for ki in KINDS.size():
		var kc := kind_cfg(KINDS[ki])
		if kc.is_empty() or WorldGenerator.hash3(r.x, r.y, 70 + ki, gen.seed + SALT) >= float(kc.get("chance", 0.0)):
			continue
		out.append_array(try_kind(gen, r, trees, mine, KINDS[ki]))
	return out


## Look for a ruin of `kind` in region r (whatever its roll), and if one fits,
## add it and return its entities. `mine` is the region's ruins so far.
static func try_kind(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kind: String) -> Array:
	var kc := kind_cfg(kind)
	var k := (r.x * 131 + r.y * 7919) * 8 + KINDS.find(kind)
	var s := _find(gen, r, trees, mine, kind, kc, k)
	if s.is_empty():
		return []
	s["k"] = k
	var w := gen.world
	var all: Array = sites_of(w)
	mine.append(s)
	all.append(s)
	_index(w, all.size() - 1, s)
	w.set_meta(META, all)
	return _entities(gen, s, kc, k)


## Note the chunk columns a ruin's blocks reach, for `stamp`.
static func _index(w: VoxelWorld, i: int, s: Dictionary) -> void:
	var m: Dictionary = w.get_meta(COLS_META) if w.has_meta(COLS_META) else {}
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		var cc := Vector2i(b.x >> 4, b.z >> 4)
		if not m.has(cc):
			m[cc] = []
		if not (m[cc] as Array).has(i):
			(m[cc] as Array).append(i)
	w.set_meta(COLS_META, m)


static func _roll(gen: WorldGenerator, k: int, a: int, b: int) -> float:
	return WorldGenerator.hash3(k, a, b, gen.seed + SALT)


## Too near this region's own ruins, old work sites or camps (only the region's
## own count, so a region comes out the same whichever were made before it).
static func _too_close(gen: WorldGenerator, r: Vector2i, mine: Array, g: Vector3) -> bool:
	var spacing := float(cfg().get("spacing_m", 80.0))
	for s in mine:
		if (s["pos"] as Vector3).distance_to(g) < spacing:
			return true
	var camp_m := float(cfg().get("camp_m", 30.0))
	for list in [Camps.sites_of(gen.world), OldSites.sites_of(gen.world)]:
		for s in list:
			var cp: Vector3 = s["pos"]
			if Vector2i(floori(cp.x / WorldGenerator.REGION), floori(cp.z / WorldGenerator.REGION)) == r and cp.distance_to(g) < camp_m:
				return true
	return false


## The ground a ruin may stand on.
static func _open_ground(b: int) -> bool:
	return b == VoxelDefs.GRASS or b == VoxelDefs.DIRT or b == BlockRegistry.id("heath")


## Of "tries" places from the region's seed, the ones that fit; standing stones
## take the highest of the first "pick_of" that fit (on a rise), the others the
## first.
static func _find(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kind: String, kc: Dictionary, k: int) -> Dictionary:
	var w := gen.world
	var x0 := r.x * WorldGenerator.REGION
	var z0 := r.y * WorldGenerator.REGION
	var lo_x := maxi(x0, w.min_blocks.x) + 24
	var lo_z := maxi(z0, w.min_blocks.z) + 24
	var span_x := mini(x0 + WorldGenerator.REGION, w.size_blocks.x) - 24 - lo_x
	var span_z := mini(z0 + WorldGenerator.REGION, w.size_blocks.z) - 24 - lo_z
	if span_x <= 0 or span_z <= 0:
		return {}
	var pick_of := int(kc.get("pick_of", 1))
	var best := {}
	var found := 0
	for t in int(cfg().get("tries", 60)):
		var x := lo_x + int(_roll(gen, k, 1, t) * span_x)
		var z := lo_z + int(_roll(gen, k, 2, t) * span_z)
		var s := _site_at(gen, r, trees, mine, kind, kc, x, z, k)
		if s.is_empty():
			continue
		found += 1
		if best.is_empty() or int(s["y0"]) > int(best["y0"]):
			best = s
		if found >= pick_of:
			break
	if best.is_empty():
		return {}
	best["blocks"] = _blocks(gen, best, kc, k)
	return best


static func _site_at(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kind: String, kc: Dictionary, x: int, z: int, k: int) -> Dictionary:
	if not gen._inside(x, z, 16):
		return {}
	var fw: Array = kc.get("from_water_m", [10.0, 400.0])
	var wd := gen._wdist(x, z)
	if wd < float(fw[0]) or wd > float(fw[1]):
		return {}
	var y := gen._surface(x, z)
	var rad := int(kc.get("radius", 4))
	var lean := int(kc.get("lean", 0))   # how far the ground may step over the footprint
	for dz in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			var h := gen._surface(x + dx, z + dz)
			if absi(h - y) > lean or not _open_ground(gen.gen_ground(x + dx, h, z + dz)):
				return {}
			if gen.gen_block(x + dx, h + 1, z + dz) != VoxelDefs.AIR or gen.gen_block(x + dx, y + 2, z + dz) != VoxelDefs.AIR:
				return {}
	var g := gen._ground(x, z)
	if g == Vector3.INF or _too_close(gen, r, mine, g):
		return {}
	if GenPlacement._near_trees(gen, trees, g, float(kc.get("tree_clear_m", rad + 2.0)), false) > 0:
		return {}
	var s := {"kind": kind, "pos": g, "y0": y + 1, "blocks": []}
	match kind:
		"standing_stones":
			s["winter"] = _roll(gen, k, 3, x) < float(kc.get("winter_share", 0.5))
			s["form"] = "row" if _roll(gen, k, 4, x) < float(kc.get("row_share", 0.35)) else "ring"
			# The lone stone (or the row) must land on the same open ground.
			var tip := _rise_cell(s, kc)
			var th := gen._surface(tip.x, tip.y)
			if absi(th - y) > 1 or not _open_ground(gen.gen_ground(tip.x, th, tip.y)) or gen.gen_block(tip.x, th + 1, tip.y) != VoxelDefs.AIR:
				return {}
		"hut_ring":
			var wet := Basins.sea_dist_at(float(x), float(z), gen.seed)
			s["midden"] = "shell" if wet < float(kc.get("shell_sea_m", 300.0)) else ("fish" if wd < float(kc.get("fish_water_m", 60.0)) else "game")
	return s


## The column of the stone that marks the sunrise: the lone stone outside a
## ring, or the far end of a row.
static func _rise_cell(s: Dictionary, kc: Dictionary) -> Vector2i:
	var g: Vector3 = s["pos"]
	var d := rise_dir(bool(s["winter"]))
	var reach := float(kc.get("outlier_m", 8.5)) if str(s["form"]) == "ring" else float(kc.get("row_m", 2.5)) * float(int(kc.get("row_n", 4)) - 1) * 0.5
	return Vector2i(floori(g.x + d.x * reach), floori(g.z + d.y * reach))


## A ruin's standing blocks, and the per-kind places it keeps (stones, cist).
static func _blocks(gen: WorldGenerator, s: Dictionary, kc: Dictionary, k: int) -> Array:
	var g: Vector3 = s["pos"]
	var cx := floori(g.x)
	var cz := floori(g.z)
	var y0: int = s["y0"]
	var out: Array = []
	match str(s["kind"]):
		"standing_stones":
			var rock: String = (kc.get("rock", ["granite"]) as Array)[int(_roll(gen, k, 5, cx) * (kc.get("rock", ["granite"]) as Array).size())]
			var tall: Array = kc.get("tall", [2, 3])
			var stones: Array = []
			var cols: Array = []
			if str(s["form"]) == "ring":
				var n := int(kc.get("ring_n", 10))
				var rad := float(kc.get("ring_m", 4.5))
				var turn := _roll(gen, k, 6, cz) * TAU
				for i in n:
					var a := turn + TAU * float(i) / float(n)
					var c := Vector2i(floori(g.x + cos(a) * rad), floori(g.z + sin(a) * rad))
					if not cols.has(c):
						cols.append(c)
				cols.append(_rise_cell(s, kc))   # the lone stone the sun rises over
			else:
				# A row along the sunrise line, through the middle.
				var d := rise_dir(bool(s["winter"]))
				var n2 := int(kc.get("row_n", 4))
				var step := float(kc.get("row_m", 2.5))
				for i in n2:
					var f := (float(i) - float(n2 - 1) * 0.5) * step
					var c2 := Vector2i(floori(g.x + d.x * f), floori(g.z + d.y * f))
					if not cols.has(c2):
						cols.append(c2)
			for i in cols.size():
				var c: Vector2i = cols[i]
				var last := i == cols.size() - 1
				# Some of the ring have fallen or gone; never the stone that marks the line.
				if not last and str(s["form"]) == "ring" and _roll(gen, k, 7, i) < float(kc.get("gone", 0.15)):
					continue
				var h := int(tall[0]) + int(_roll(gen, k, 8, i) * float(int(tall[1]) - int(tall[0]) + 1))
				if last:
					h = int(tall[1])
				var base := gen._surface(c.x, c.y) + 1
				for yy in h:
					out.append([Vector3i(c.x, base + yy, c.y), rock])
				stones.append(c)
			s["stones"] = stones
		"burial_mound":
			# The cist: two cells of air walled and roofed with stone, the
			# mound of earth heaped over it, turfed on top.
			var fwd: Vector3i = DIRS[int(_roll(gen, k, 3, cx) * 4.0) % 4]
			var slab := str(kc.get("cist_rock", "sandstone"))
			var a := Vector3i(cx, y0, cz)
			var b := a + fwd
			s["cist"] = a
			s["cist2"] = b
			var inner := {Vector2i(a.x, a.z): true, Vector2i(b.x, b.z): true}
			var walls := {}
			for c3: Vector3i in [a, b]:
				for d3 in DIRS:
					var q := Vector2i(c3.x + d3.x, c3.z + d3.z)
					if not inner.has(q):
						walls[q] = true
			# The cist's floor is a whole block, so what lies in it rests on it.
			out.append([a, "air"])
			out.append([b, "air"])
			var rad := float(kc.get("mound_m", 4.4))
			var high := int(kc.get("mound_h", 3))
			var irad := ceili(rad)
			for dz in range(-irad - 1, irad + 2):
				for dx in range(-irad - 1, irad + 2):
					var q := Vector2i(cx + dx, cz + dz)
					# Measured from the middle of the cist's two cells.
					var d := Vector2(q.x + 0.5 - (a.x + b.x + 1) * 0.5, q.y + 0.5 - (a.z + b.z + 1) * 0.5).length()
					if d > rad:
						continue
					var h := clampi(ceili(float(high) * (1.0 - d / (rad + 0.5)) + 0.25), 1, high)
					for yy in h:
						var at := Vector3i(q.x, y0 + yy, q.y)
						if inner.has(q) and yy == 0:
							continue   # the cist's own space
						var name := "dirt"
						if (inner.has(q) and yy == 1) or (walls.has(q) and yy == 0):
							name = slab   # walls and capstone
						elif yy == h - 1:
							name = "grass"
						out.append([at, name])
		"hut_ring":
			var stone := str(kc.get("wall", "dry_stone_granite"))
			var lo := float(kc.get("ring_m", [2.6, 3.6])[0])
			var hi := float(kc.get("ring_m", [2.6, 3.6])[1])
			var door := rise_dir(true)   # the door faces the south-east
			for dz in range(-4, 5):
				for dx in range(-4, 5):
					var v := Vector2(dx, dz)
					var d := v.length()
					if d < lo or d > hi:
						continue
					if v.normalized().dot(door) > float(kc.get("door_dot", 0.93)):
						continue   # the doorway
					if _roll(gen, k, 10 + dx, dz) < float(kc.get("gap", 0.2)):
						continue   # tumbled
					out.append([Vector3i(cx + dx, gen._surface(cx + dx, cz + dz) + 1, cz + dz), stone])
			# The roof posts' holes, a ring inside the wall (Block, question 95701 (b)).
			var n := int(kc.get("posts", 8))
			var pr := float(kc.get("post_m", 1.8))
			var seen := {}
			for i in n:
				var ang := TAU * float(i) / float(n)
				var q := Vector2i(roundi(cos(ang) * pr), roundi(sin(ang) * pr))
				if seen.has(q) or q == Vector2i.ZERO:
					continue
				seen[q] = true
				out.append([Vector3i(cx + q.x, gen._surface(cx + q.x, cz + q.y), cz + q.y), "hollow"])
	return out


# --- standing blocks -----------------------------------------------------------

## Lay the ruins' blocks reaching into chunk columns `cols` (all when empty), as
## generator output. Called by VoxelWorld as each chunk column fills.
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(META):
		return
	var all := sites_of(w)
	var which: Array = []
	if cols.is_empty():
		which = range(all.size())
	else:
		var m: Dictionary = w.get_meta(COLS_META) if w.has_meta(COLS_META) else {}
		for cc in cols:
			for i in m.get(cc, []):
				if not which.has(i):
					which.append(i)
	for i in which:
		var s: Dictionary = all[int(i)]
		for pair in s["blocks"]:
			var b: Vector3i = pair[0]
			if not cols.is_empty() and not cols.has(Vector2i(b.x >> 4, b.z >> 4)):
				continue
			if str(pair[1]) == "hollow":
				_hollow(w, b)
				continue
			if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
				continue   # "air" (a cist's space) only levels the ground under it
			# What stands on a half-height block fills it up to its whole block.
			if w.is_half_block(b.x, b.y - 1, b.z):
				w.set_block(b.x, b.y - 1, b.z, w.ground_block(b.x, b.y - 1, b.z))
				w.chunk_at(Vector3i(b.x >> 4, (b.y - 1) >> 4, b.z >> 4)).modified = false
			w.set_block(b.x, b.y, b.z, VoxelDefs.AIR if str(pair[1]) == "air" else BlockRegistry.state_of(str(pair[1])))
			w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = false   # generator output


## A post hole at ground block b: the ground's top drops half a block (a whole
## ground block becomes its half, a half block goes and the one under it
## becomes its half). Ground with no half form is left as it is.
static func _hollow(w: VoxelWorld, b: Vector3i) -> void:
	if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
		return
	var hv: PackedInt32Array = BlockRegistry.tables()["half_variant"]
	var at := b
	var s := w.get_block_raw(b.x, b.y, b.z)
	if w.is_half_block(b.x, b.y, b.z):
		at = b + Vector3i.DOWN
		s = w.get_block_raw(at.x, at.y, at.z)
		if s < 0 or s >= hv.size() or hv[s] == 0 or w.is_half_block(at.x, at.y, at.z):
			return
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = false
	elif s < 0 or s >= hv.size() or hv[s] == 0:
		return
	w.set_block(at.x, at.y, at.z, hv[s])
	w.chunk_at(Vector3i(at.x >> 4, at.y >> 4, at.z >> 4)).modified = false   # generator output


# --- what lies about -----------------------------------------------------------

## A ruin's entities: the grave goods in a cist, a hut ring's cold hearth and
## midden. Standing stones have none.
static func _entities(gen: WorldGenerator, s: Dictionary, kc: Dictionary, k: int) -> Array:
	var out: Array = []
	var g: Vector3 = s["pos"]
	var y0: int = s["y0"]
	match str(s["kind"]):
		"burial_mound":
			var a: Vector3i = s["cist"]
			var b: Vector3i = s["cist2"]
			var i := 0
			for d: Dictionary in kc.get("loot", []):
				i += 1
				if d.has("chance") and _roll(gen, k, 60, i) >= float(d["chance"]):
					continue
				# Spread over the cist's two cells, a quarter of a cell each.
				var c: Vector3i = a if out.size() % 2 == 0 else b
				var q: Vector2 = QUARTERS[(out.size() / 2) % QUARTERS.size()]
				out.append(WorldGenerator._item(Camps._loot(d), Vector3(c.x + 0.5 + q.x, float(y0), c.z + 0.5 + q.y)))
		"hut_ring":
			var pit := Fires.make_fire(g)
			pit["ash"] = float(kc.get("ash", 0.6))
			out.append(pit)
			# The midden: a heap of what was eaten, outside the wall opposite the door.
			var door := rise_dir(true)
			var at := g - Vector3(door.x, 0.0, door.y) * float(kc.get("midden_m", 5.5))
			var i := 0
			for d: Dictionary in (kc.get("midden", {}) as Dictionary).get(str(s["midden"]), []):
				i += 1
				if d.has("chance") and _roll(gen, k, 60, i) >= float(d["chance"]):
					continue
				# Scattered round the heap's middle, a little further out each.
				var ang := float(i) * 2.4 + _roll(gen, k, 61, 0) * TAU
				var off := Vector3(cos(ang), 0.0, sin(ang)) * (0.3 + 0.25 * float(i))
				out.append(WorldGenerator._item(Camps._loot(d), Camps._at(gen, at + off)))
	return out


# --- finding them ---------------------------------------------------------------

## Called from Journal.step: walking up to a ruin notes it (once per kind) and
## marks it on every map you carry; reaching into a mound's cist notes the
## grave goods.
static func step(a: GameAuthority, pid: int) -> void:
	var pos: Vector3 = a.players[pid]["pos"]
	var near := float(cfg().get("find_m", 10.0))
	for s in sites_of(a.world):
		var g: Vector3 = s["pos"]
		if Vector2(g.x - pos.x, g.z - pos.z).length() > near or absf(g.y - pos.y) > 8.0:
			continue
		var kind := str(s["kind"])
		if Journal.note(a, pid, "ruin:" + kind):
			var said := str(kind_cfg(kind).get("found", ""))
			if kind == "hut_ring":
				said += " " + str((kind_cfg(kind).get("midden_found", {}) as Dictionary).get(str(s["midden"]), ""))
			a.feedback.emit(pid, said.strip_edges())
		var name := map_name(kind)
		var marked := Maps.mark_place(a, pid, site_key(s), g, str(cfg().get("map_sign", "ruin")), name)
		if not marked.is_empty():
			a.feedback.emit(pid, str(cfg().get("map_marked", "You mark the %s on your %s.")) % [name.to_lower(), " and ".join(marked)])
		if kind == "burial_mound" and in_cist(s, pos) and Journal.note(a, pid, "ruin:grave_goods"):
			a.feedback.emit(pid, str(kind_cfg(kind).get("goods_found", "")))


## True when `pos` (a player's feet) is in or right at the mound's cist.
static func in_cist(s: Dictionary, pos: Vector3) -> bool:
	var reach := float(kind_cfg("burial_mound").get("cist_reach_m", 1.6))
	for c: Vector3i in [s["cist"], s["cist2"]]:
		if Vector2(c.x + 0.5 - pos.x, c.z + 0.5 - pos.z).length() <= reach and absf(float(c.y) - pos.y) < 1.6:
			return true
	return false


## The standing stones a block belongs to, or {}.
static func stones_at(w: VoxelWorld, b: Vector3i) -> Dictionary:
	for s in sites_of(w):
		if str(s["kind"]) != "standing_stones":
			continue
		if not (s["stones"] as Array).has(Vector2i(b.x, b.z)):
			continue
		var y0: int = s["y0"]
		if b.y >= y0 - 2 and b.y <= y0 + 4 and w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
			return s
	return {}


## The standing stones aimed at by a target from the crosshair (a voxel
## target's micro cell), or {}.
static func stones_of_target(w: VoxelWorld, target: Dictionary) -> Dictionary:
	if str(target.get("kind", "")) != "voxel" or not target.has("micro"):
		return {}
	var m: Vector3i = target["micro"]
	return stones_at(w, Vector3i(m.x >> 1, m.y >> 1, m.z >> 1))


## What the character makes of standing stones (I on one of them).
static func stones_thought(s: Dictionary) -> String:
	var kc := kind_cfg("standing_stones")
	var key := "%s_%s" % [str(s.get("form", "ring")), "winter" if bool(s.get("winter", false)) else "summer"]
	return str((kc.get("thoughts", {}) as Dictionary).get(key, ""))


## I on a standing stone (request_study_ruin): note that the stones mark the
## solstice sunrise, which teaches reading the sun's rise for the season.
static func study(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false, "why": "No player."}
	var s := stones_at(a.world, b)
	if s.is_empty():
		return {"ok": false, "why": "That is not a standing stone."}
	var pos: Vector3 = a.players[pid]["pos"]
	if Vector2(b.x + 0.5 - pos.x, b.z + 0.5 - pos.z).length() > float(cfg().get("study_m", 8.0)):
		return {"ok": false, "why": "Too far to make it out."}
	var text := stones_thought(s)
	if Journal.note(a, pid, "ruin:stones_aligned"):
		a.feedback.emit(pid, str(kind_cfg("standing_stones").get("studied", "")))
	return {"ok": true, "text": text}


## True once a player has read the stones' line: the sunrise's place then tells
## the season (SkyReading).
static func reads_sunrise(a: GameAuthority, pid: int) -> bool:
	return Journal.has(a, pid, "ruin:stones_aligned")


## The name a ruin's sign carries on a map ("Standing stones").
static func map_name(kind: String) -> String:
	return str(kind_cfg(kind).get("map_name", kind.capitalize()))


## A ruin's own key on maps: where it stands, so the same ruin is one sign.
static func site_key(s: Dictionary) -> String:
	var g: Vector3 = s["pos"]
	return "ruin:%d,%d" % [floori(g.x), floori(g.z)]


## The journal line for a ruin key ("ruin:KIND", "ruin:grave_goods",
## "ruin:stones_aligned"), with a link to the guide page.
static func journal_text(id: String) -> String:
	var texts: Dictionary = cfg().get("journal", {})
	var text := str(texts.get(id, id))
	var page := str(cfg().get("page", ""))
	return text if page == "" else "%s (%s)" % [text, GuideBook.link(page, str(cfg().get("link", "old stones and mounds")))]
