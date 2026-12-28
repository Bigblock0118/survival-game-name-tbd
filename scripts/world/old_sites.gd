class_name OldSites
extends RefCounted
## Old work sites that teach a technique (decided by Block, question 2212,
## 2026-12-22: all four kinds). World generation leaves a few places where
## earlier people did a job, each showing a later step of the copper path:
##   charcoal_mound: a fallen-in charcoal clamp, a ring of slumped earth round
##                   a burnt hollow with charcoal and ash left in it (charcoal);
##   adit:           a short fire-set tunnel cut into a rocky hillside, its
##                   cold fire at the mouth, a broken antler pick inside (mining);
##   slag_heap:      a dark heap of rubble by a smelting hearth, with potsherds
##                   of broken crucibles and charcoal (smelting);
##   kiln_ring:      the first courses of an updraft kiln still standing on its
##                   pit, with fallen bricks and failed pots round it (kiln).
## And one for each change of age (asked for by Block, 2026-12-28), rarer,
## each on the ground that holds the next age:
##   pit_kiln:       a caved-in firing pit where clay lies close (pit firing);
##   panning_spot:   a worn dish and washed gravel beside a stream that carries
##                   tin, below a granite moor (stone to copper to bronze);
##   bloomery_ruin:  the stump of a clay shaft beside its waste, and a trench
##                   cut through a fen's peat to the bog iron under it (iron).
## Walking up to one writes a line in the journal that says what was done
## here, with a link to the guide page that tells how (`step`, from
## Journal.step), like the camps and the rock drawings.
##
## WorldGenerator calls `place_region` as it finishes each region (after the
## camps): per kind, one roll from the seed against "chance", then up to
## "tries" places searched on the generator's column data (no chunk is
## filled). A site holds its standing blocks as a list (`blocks`: a mound's
## earth, a heap's rubble, an adit's air), which VoxelWorld lays with `stamp`
## as each chunk column fills (generator output, not a player edit; a name of
## "ground:BLOCK" takes the place of the ground's own block); what lies
## about is generated entities with the region's. Sites are in the world's
## meta (not saved: the same seed finds them again). Numbers, loot and texts in
## data/discovery.json "old_sites"; the design is docs/design/old-work-sites.md.

const SALT := 6143
const META := "old_site_list"
const COLS_META := "old_site_cols"
const KINDS: Array[String] = ["charcoal_mound", "adit", "slag_heap", "kiln_ring", "pit_kiln", "panning_spot", "bloomery_ruin"]
## The kinds that dig or heap the ground: plants and loose things the region
## already had where they stand are taken out.
const CLEARS: Array[String] = ["pit_kiln", "panning_spot", "bloomery_ruin"]
const GROUND := "ground:"
const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


static func cfg() -> Dictionary:
	return GameData.discovery().get("old_sites", {})


static func kind_cfg(kind: String) -> Dictionary:
	return (cfg().get("kinds", {}) as Dictionary).get(kind, {})


## [{"kind", "pos": Vector3 where the site is centred (the mouth of an adit),
## "fwd": Vector3i (into the hill for an adit), "y0": the block level it
## stands at, "blocks": [[Vector3i, block name]], "depth"}], set by `place_region`.
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


static func reset(w: VoxelWorld) -> void:
	w.set_meta(META, [])
	w.set_meta(COLS_META, {})


# --- placing a region's sites --------------------------------------------------

## Region r's old work sites: find them among the region's `trees`, add them to
## the world's sites and return their entities. What `by_col` ({chunk column:
## [entity]}) already has where a CLEARS site stands is taken out. `st` goes on
## from where `place_some` got to.
static func place_region(gen: WorldGenerator, r: Vector2i, trees: Array, by_col := {}, st := {}) -> Array:
	while not place_some(gen, r, trees, by_col, st, -1.0):
		pass
	return st["out"]


## One kind's part of `place_region`, so a frame while playing takes only one
## search (and a long one only `budget_ms` of it, when not negative). `st` is
## empty on the first call; true when done, the entities in st["out"].
static func place_some(gen: WorldGenerator, r: Vector2i, trees: Array, by_col: Dictionary, st: Dictionary, budget_ms: float) -> bool:
	if st.is_empty():
		st.merge({"ki": 0, "mine": [], "out": []})
	var ki: int = st["ki"]
	while ki < KINDS.size() and not cfg().is_empty():
		var kc := kind_cfg(KINDS[ki])
		# (A search left half done was rolled for on an earlier call.)
		if kc.is_empty() or (not st.has("scan") and WorldGenerator.hash3(r.x, r.y, 40 + ki, gen.seed + SALT) >= float(kc.get("chance", 0.0))):
			ki += 1
			continue
		var found := try_kind(gen, r, trees, st["mine"], KINDS[ki], by_col, st, budget_ms)
		if st.has("scan"):
			break   # go on with this one next time
		(st["out"] as Array).append_array(found)
		ki += 1
		break
	st["ki"] = ki
	return ki >= KINDS.size() or cfg().is_empty()


## Look region r over for one site of `kind`, clear of the sites in `mine`;
## where one fits it joins them and the world's, and its entities come back.
## With a `budget_ms` a long search may stop part way, leaving its place in
## st["scan"] to go on from.
static func try_kind(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kind: String, by_col := {}, st := {}, budget_ms := -1.0) -> Array:
	var kc := kind_cfg(kind)
	var k := (r.x * 131 + r.y * 7919) * 8 + KINDS.find(kind)
	var s: Dictionary
	match kind:
		"adit":
			s = _find_adit(gen, r, mine, kc, k)
		"panning_spot":
			s = _find_panning(gen, r, trees, mine, kc, k)
		"bloomery_ruin":
			s = _find_bloomery(gen, r, trees, mine, kc, k, st, budget_ms)
		_:
			s = _find_open(gen, r, trees, mine, kind, kc, k)
	if s.is_empty():
		return []
	s["k"] = k
	if kind in CLEARS:
		TinCamps._clear(by_col, s)
	var w := gen.world
	var all: Array = sites_of(w)
	mine.append(s)
	all.append(s)
	_index(w, all.size() - 1, s)
	w.set_meta(META, all)
	return _entities(gen, s, kc, k)


## Note the chunk columns a site's blocks reach, for `stamp`.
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


## A salt for the rolls that choose among sites: the world seed and the site.
static func _roll(gen: WorldGenerator, k: int, a: int, b: int) -> float:
	return WorldGenerator.hash3(k, a, b, gen.seed + SALT)


static func _too_close(gen: WorldGenerator, r: Vector2i, mine: Array, g: Vector3, spacing := -1.0, camp_m := -1.0) -> bool:
	# Only this region's own sites and camps count, so a region comes out the
	# same whichever regions were made before it.
	if spacing < 0.0:
		spacing = float(cfg().get("spacing_m", 70.0))
	if camp_m < 0.0:
		camp_m = float(cfg().get("camp_m", 25.0))
	for s in mine:
		if (s["pos"] as Vector3).distance_to(g) < spacing:
			return true
	for s in Camps.sites_of(gen.world):
		var cp: Vector3 = s["pos"]
		if Vector2i(floori(cp.x / WorldGenerator.REGION), floori(cp.z / WorldGenerator.REGION)) == r and cp.distance_to(g) < camp_m:
			return true
	return false


## An open-ground site (a mound, a heap, a kiln ring): nearly flat grass or
## dirt of one level over its footprint, not far from water and not on its
## bank, clear of trees and other sites. The first of "tries" places the
## region's seed gives that fits.
static func _find_open(gen: WorldGenerator, r: Vector2i, trees: Array, all: Array, kind: String, kc: Dictionary, k: int) -> Dictionary:
	var w := gen.world
	var x0 := r.x * WorldGenerator.REGION
	var z0 := r.y * WorldGenerator.REGION
	var span_x := mini(WorldGenerator.REGION, w.size_blocks.x - x0) - 40
	var span_z := mini(WorldGenerator.REGION, w.size_blocks.z - z0) - 40
	if span_x <= 0 or span_z <= 0:
		return {}
	for t in int(kc.get("tries", cfg().get("tries", 40))):
		var x := x0 + 20 + int(_roll(gen, k, 1, t) * span_x)
		var z := z0 + 20 + int(_roll(gen, k, 2, t) * span_z)
		var s := _open_site(gen, r, trees, all, kind, kc, x, z, k)
		if not s.is_empty():
			return s
	return {}


static func _open_site(gen: WorldGenerator, r: Vector2i, trees: Array, all: Array, kind: String, kc: Dictionary, x: int, z: int, k: int) -> Dictionary:
	if not gen._inside(x, z, 12):
		return {}
	var fw: Array = kc.get("from_water_m", [8.0, 90.0])
	var wd := gen._wdist(x, z)
	if wd < float(fw[0]) or wd > float(fw[1]):
		return {}
	var y := gen._surface(x, z)
	var rad := int(kc.get("radius", 3))
	# One level over the footprint, open air above it.
	for dz in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if gen._surface(x + dx, z + dz) != y:
				return {}
	var top := gen.gen_ground(x, y, z)
	if top != VoxelDefs.GRASS and top != VoxelDefs.DIRT:
		return {}
	var g := gen._ground(x, z)
	if g == Vector3.INF or _too_close(gen, r, all, g):
		return {}
	for dz in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if gen.gen_block(x + dx, y + 1, z + dz) != VoxelDefs.AIR:
				return {}
	if GenPlacement._near_trees(gen, trees, g, float(kc.get("tree_clear_m", 4.0)), false) > 0:
		return {}
	var fwd: Vector3i = DIRS[int(_roll(gen, k, 3, x) * 4.0) % 4]
	if kind == "pit_kiln" and not _pit_ground(gen, x, y, z, fwd, kc):
		return {}
	var s := {"kind": kind, "pos": g, "fwd": fwd, "y0": y + 1, "blocks": []}
	s["blocks"] = _open_blocks(gen, s, kc, k)
	return s


## The standing blocks of an open-ground site.
static func _open_blocks(gen: WorldGenerator, s: Dictionary, kc: Dictionary, k: int) -> Array:
	var g: Vector3 = s["pos"]
	var cx := floori(g.x)
	var cz := floori(g.z)
	var y0: int = s["y0"]
	var out: Array = []
	match str(s["kind"]):
		"charcoal_mound":
			# A ring of slumped earth round the burnt hollow, with gaps where
			# it has washed away.
			var lo := float(kc.get("ring_m", [1.8, 2.7])[0])
			var hi := float(kc.get("ring_m", [1.8, 2.7])[1])
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					var d := Vector2(dx, dz).length()
					if d < lo or d > hi or _roll(gen, k, 10 + dx, dz) < float(kc.get("gap", 0.25)):
						continue
					out.append([Vector3i(cx + dx, y0, cz + dz), str(kc.get("earth", "dirt"))])
		"slag_heap":
			# A low heap of dark rubble: two blocks high in the middle.
			var rock := str(kc.get("rubble", "basalt_rubble"))
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var d := Vector2(dx, dz).length()
					if d > 1.6 or _roll(gen, k, 20 + dx, dz) < 0.15:
						continue
					out.append([Vector3i(cx + dx, y0, cz + dz), rock])
					if d < 0.8 or (d < 1.5 and _roll(gen, k, 30 + dx, dz) < 0.35):
						out.append([Vector3i(cx + dx, y0 + 1, cz + dz), rock])
		"pit_kiln":
			# The pit dug one block down, its spoil banked along the back.
			var fwd: Vector3i = s["fwd"]
			# One corner on the spoil side has slumped back in.
			var slump := _ahead(cx, cz, fwd, -1 if _roll(gen, k, 19, 0) < 0.5 else 1, 0)
			for q: Vector2i in _pit_cells(cx, cz, fwd):
				out.append([Vector3i(q.x, y0 - 1, q.y),
					GROUND + str(kc.get("earth", "dirt")) if q == slump else "air"])
			for u in range(-1, 2):
				if _roll(gen, k, 20 + u, 0) < float(kc.get("gap", 0.25)):
					continue
				var b := _ahead(cx, cz, fwd, u, -2)
				out.append([Vector3i(b.x, y0, b.y), str(kc.get("earth", "dirt"))])
	return out


## The column u across and v along `fwd` from (x, z).
static func _ahead(x: int, z: int, fwd: Vector3i, u: int, v: int) -> Vector2i:
	return Vector2i(x + fwd.x * v - fwd.z * u, z + fwd.z * v + fwd.x * u)


## A firing pit's columns: 3 across, 2 along.
static func _pit_cells(x: int, z: int, fwd: Vector3i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for v in range(0, 2):
		for u in range(-1, 2):
			out.append(_ahead(x, z, fwd, u, v))
	return out


## Whether a firing pit can be dug here: whole blocks over it with ground
## under them, and clay within "clay_m" to make pots from.
static func _pit_ground(gen: WorldGenerator, x: int, y: int, z: int, fwd: Vector3i, kc: Dictionary) -> bool:
	for q in _pit_cells(x, z, fwd):
		if gen.gen_is_half(q.x, y, q.y) or gen.gen_block(q.x, y - 1, q.y) == VoxelDefs.AIR:
			return false
	var reach := int(kc.get("clay_m", 24))
	if reach <= 0:
		return true
	for dz in range(-reach, reach + 1, 3):
		for dx in range(-reach, reach + 1, 3):
			var h := gen._surface(x + dx, z + dz)
			if gen.gen_block(x + dx, h, z + dz) == VoxelDefs.CLAY or gen.gen_block(x + dx, h - 1, z + dz) == VoxelDefs.CLAY:
				return true
	return false


## An old panning place: beside shallow running water that carries tin from a
## granite moor upstream, but below the moor itself (the tin camp's ground), so
## it leads there. Looked for only where a dome is within "dome_m" of the
## region's middle; "tries" places, at most "looks" of them asked for their
## tin (a walk upstream). {} when none.
static func _find_panning(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kc: Dictionary, k: int) -> Dictionary:
	if WorldGenerator.in_first_map(r):
		return {}
	var mid := (Vector2(r) + Vector2(0.5, 0.5)) * WorldGenerator.REGION
	var reach := float(kc.get("dome_m", 420.0))
	var near := Geology.domes_near(gen.seed, mid, reach)
	if near.is_empty():
		return {}
	var strata: FastNoiseLite = Geology.noises(gen.seed)[0]
	var side := WorldGenerator.REGION - 40
	var looks := 0
	for t in int(kc.get("tries", 400)):
		if looks >= int(kc.get("looks", 8)):
			break
		var x := r.x * WorldGenerator.REGION + 20 + int(_roll(gen, k, 1, t) * side)
		var z := r.y * WorldGenerator.REGION + 20 + int(_roll(gen, k, 2, t) * side)
		if not gen._inside(x, z, 12):
			continue
		var fw: Array = kc.get("from_water_m", [2.0, 7.0])
		var wd := gen._wdist(x, z)
		if wd < float(fw[0]) or wd > float(fw[1]):
			continue
		var y := gen._surface(x, z)
		var top := gen.gen_ground(x, y, z)
		if not TinCamps._open_ground(top) or gen.gen_block(x, y + 1, z) != VoxelDefs.AIR:
			continue
		var lean := 0
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				lean = maxi(lean, absi(gen._surface(x + dx, z + dz) - y))
		if lean > int(kc.get("lean", 1)):
			continue
		var on_moor := false
		for i in range(0, near.size(), 3):
			on_moor = on_moor or Geology.moor_in(near.slice(i, i + 3), x, z, strata) > 0.0
		if on_moor:
			continue
		var g := gen._ground(x, z)
		if g == Vector3.INF or _too_close(gen, r, mine, g) or GenPlacement._near_trees(gen, trees, g, float(kc.get("tree_clear_m", 3.0)), false) > 0:
			continue
		var stream := TinCamps._trough_at(gen, x, z)
		if stream.is_empty():
			continue
		var bed: Vector2i = stream["bed"]
		looks += 1
		if Panning.tin_richness(gen.world, bed.x, bed.y) < float(kc.get("min_tin", 0.1)):
			continue
		var to := Vector2(bed.x - x, bed.y - z)
		var fwd := Vector3i(signi(roundi(to.x)), 0, 0) if absf(to.x) > absf(to.y) else Vector3i(0, 0, signi(roundi(to.y)))
		var s := {"kind": "panning_spot", "pos": g, "fwd": fwd, "y0": y + 1, "bed": bed, "blocks": []}
		var out: Array = []
		# A scrape of bare gravel toward the water, and two low heaps of what
		# was washed and thrown back.
		for v in range(0, 3):
			for u in range(-1, 2):
				var q := _ahead(x, z, fwd, u, v)
				var h := gen._surface(q.x, q.y)
				if gen.gen_block(q.x, h + 1, q.y) == VoxelDefs.AIR and TinCamps._open_ground(gen.gen_ground(q.x, h, q.y)) and _roll(gen, k, 20 + u, v) >= 0.15:
					out.append([Vector3i(q.x, h, q.y), GROUND + "gravel"])
		for heap: Array in [[-2, 0], [2, 1], [0, -2]]:
			var q := _ahead(x, z, fwd, int(heap[0]), int(heap[1]))
			var h := gen._surface(q.x, q.y)
			if gen.gen_block(q.x, h + 1, q.y) == VoxelDefs.AIR and not gen.gen_is_half(q.x, h, q.y):
				out.append([Vector3i(q.x, h + 1, q.y), "gravel_half"])
		s["blocks"] = out
		return s
	return {}


## A ruined bloomery in bog-iron country: a stepped trench cut through a fen's
## peat down to the bed of bog iron under it, and on dry ground close by the
## stump of the clay shaft and its heap of waste. The fens near the region are
## gone over on a grid of "step_m" (iron patches are small and few), starting
## where the seed says, and at most "looks" trenches try for a shaft. {} when
## none, or with a budget when stopped part way (st["scan"], {"i", "looks"}).
static func _find_bloomery(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kc: Dictionary, k: int, st: Dictionary, budget_ms: float) -> Dictionary:
	var fens := gen.fens_near((r.x + 0.5) * WorldGenerator.REGION, (r.y + 0.5) * WorldGenerator.REGION)
	if fens.is_empty():
		return {}
	var iron := BlockRegistry.id("bog_iron")
	var step_m := maxi(1, int(kc.get("step_m", 3)))
	var side := WorldGenerator.REGION / step_m
	var total := side * side
	var first := int(_roll(gen, k, 1, 0) * total)
	var scan: Dictionary = st.get("scan", {"i": 0, "looks": 0})
	st.erase("scan")
	var looks: int = scan["looks"]
	var from: int = scan["i"]
	var t0 := Time.get_ticks_usec()
	for i in range(from, total):
		if budget_ms >= 0.0 and i > from and (i & 63) == 0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			st["scan"] = {"i": i, "looks": looks}
			return {}
		var at := (first + i * TinCamps.STRIDE) % total   # all over, not row by row
		var x := r.x * WorldGenerator.REGION + (at % side) * step_m
		var z := r.y * WorldGenerator.REGION + (at / side) * step_m
		if Fens.share_in(fens, x, z) <= 0.0 or not gen._inside(x, z, 24):
			continue
		var h := gen._surface(x, z)
		if gen.gen_block(x, h - 3, z) != iron:
			continue
		var trench := _trench_at(gen, x, h, z, iron, int(_roll(gen, k, 4, i) * 4.0))
		if trench.is_empty():
			continue
		# The trench keeps its distance too: a shaft just far enough from a camp
		# still had its trench dug under the camp's lean-to.
		var at_trench := gen._ground(x, z)
		if at_trench == Vector3.INF or _too_close(gen, r, mine, at_trench, 12.0, 12.0) or GenPlacement._near_trees(gen, trees, at_trench, 3.0, false) > 0:
			continue
		looks += 1
		if looks > int(kc.get("looks", 12)):
			break
		var s := _shaft_near(gen, r, trees, mine, kc, x, h, z)
		if s.is_empty():
			continue
		(s["blocks"] as Array).append_array(trench)
		s["trench"] = Vector3i(x, h, z)
		# The waste heap, a couple of paces behind the shaft.
		var fwd: Vector3i = s["fwd"]
		var g: Vector3 = s["pos"]
		# Three separate lumps, so it reads as tipped waste and not a wall.
		for lump: Array in [[-1, -3], [0, -2], [1, -3]]:
			var q := _ahead(floori(g.x), floori(g.z), fwd, int(lump[0]), int(lump[1]))
			var hq := gen._surface(q.x, q.y)
			if gen.gen_block(q.x, hq + 1, q.y) != VoxelDefs.AIR:
				continue
			var rubble := str(kc.get("rubble", "basalt_rubble"))
			if gen.gen_is_half(q.x, hq, q.y):   # fills the half step: a low lump
				(s["blocks"] as Array).append([Vector3i(q.x, hq, q.y), GROUND + rubble])
			else:
				(s["blocks"] as Array).append([Vector3i(q.x, hq + 1, q.y), rubble])
		return s
	return {}


## The trench's cells from column (x, z), its top block at h: one, two, then
## three blocks deep, so a player steps down and up again, the deep end floored
## with bog iron. Tried toward each side from DIRS[first]; [] where the ground
## isn't level or the iron doesn't lie under the deep end.
static func _trench_at(gen: WorldGenerator, x: int, h: int, z: int, iron: int, first: int) -> Array:
	for i in 4:
		var d := DIRS[(first + i) % 4]
		# (x, z), the iron's column, is the deep end.
		var out: Array = []
		for step_n in 3:
			var cx := x - d.x * (2 - step_n)
			var cz := z - d.z * (2 - step_n)
			var deep := step_n + 1
			if gen._surface(cx, cz) != h or gen.gen_block(cx, h + 1, cz) != VoxelDefs.AIR or gen.gen_block(cx, h - deep, cz) == VoxelDefs.AIR:
				break
			for n in deep:
				out.append([Vector3i(cx, h - n, cz), "air"])
		if out.size() == 6:
			return out
	return []


## Whether column (x, z) lies in region r with room round it for a site's heap
## and loose things: entities outside their region's columns are dropped.
static func _well_inside(r: Vector2i, x: int, z: int) -> bool:
	var lx := x - r.x * WorldGenerator.REGION
	var lz := z - r.y * WorldGenerator.REGION
	return mini(lx, lz) >= 8 and maxi(lx, lz) < WorldGenerator.REGION - 8


## Level dry ground for the shaft within "shaft_m" of the trench at (x, z),
## near its own height (h): the nearest such, ring by ring.
static func _shaft_near(gen: WorldGenerator, r: Vector2i, trees: Array, mine: Array, kc: Dictionary, x: int, h: int, z: int) -> Dictionary:
	var sm: Array = kc.get("shaft_m", [5, 20])
	for rr in range(int(sm[0]), int(sm[1]) + 1, 2):
		for i in 12:
			var ang := TAU * i / 12.0
			var px := x + roundi(cos(ang) * rr)
			var pz := z + roundi(sin(ang) * rr)
			if not _well_inside(r, px, pz):
				continue   # a region keeps only what lies in it
			var y := gen._surface(px, pz)
			var top := gen.gen_ground(px, y, pz)
			if absi(y - h) > 2 or (top != VoxelDefs.GRASS and top != VoxelDefs.DIRT) or gen._wdist(px, pz) < 4.0:
				continue
			var level := true
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					level = level and gen._surface(px + dx, pz + dz) == y and gen.gen_block(px + dx, y + 1, pz + dz) == VoxelDefs.AIR
			if not level:
				continue
			var g := gen._ground(px, pz)
			if g == Vector3.INF or _too_close(gen, r, mine, g) or GenPlacement._near_trees(gen, trees, g, float(kc.get("tree_clear_m", 4.0)), false) > 0:
				continue
			# The front of the shaft faces the trench, the heap lies behind.
			var to := Vector2(x - px, z - pz)
			var fwd := Vector3i(signi(roundi(to.x)), 0, 0) if absf(to.x) > absf(to.y) else Vector3i(0, 0, signi(roundi(to.y)))
			return {"kind": "bloomery_ruin", "pos": g, "fwd": fwd, "y0": y + 1, "blocks": []}
	return {}


## A fire-set adit: a tunnel cut into a hillside of rock. The search starts at
## one of the region's rock outcrops (picked from the seed) and goes ring by
## ring outward for a column whose neighbour rises to a rock face, and takes
## the first with a tunnel cut cleanly into it. {} when none.
static func _find_adit(gen: WorldGenerator, r: Vector2i, all: Array, kc: Dictionary, k: int) -> Dictionary:
	var oc := gen._outcrops_of(r)
	if oc.is_empty():
		return {}
	var o0 := int(_roll(gen, k, 4, 0) * oc.size())
	for oi in oc.size():
		var c := oc[(o0 + oi) % oc.size()]
		var cx := floori(c.x)
		var cz := floori(c.y)
		for rr in range(2, int(kc.get("search_m", 22)) + 1):
			for t in range(-rr, rr):
				for p: Vector2i in [Vector2i(cx + t, cz - rr), Vector2i(cx + rr, cz + t), Vector2i(cx - t, cz + rr), Vector2i(cx - rr, cz - t)]:
					var hp := gen._surface(p.x, p.y)
					for d in DIRS:
						if gen._surface(p.x + d.x, p.y + d.z) < hp + 2:
							continue
						var s := _adit_at(gen, r, all, kc, p, hp, d, k)
						if not s.is_empty():
							return s
	return {}


static func _adit_at(gen: WorldGenerator, r: Vector2i, all: Array, kc: Dictionary, p: Vector2i, hp: int, d: Vector3i, k: int) -> Dictionary:
	if not gen._inside(p.x, p.y, 14) or gen._wdist(p.x, p.y) < 4.0:
		return {}
	var y0 := hp + 1
	var g := gen._ground(p.x, p.y)
	if g == Vector3.INF or gen.gen_is_half(p.x, hp, p.y) or gen.gen_block(p.x, y0 + 1, p.y) != VoxelDefs.AIR:
		return {}
	if _too_close(gen, r, all, g):
		return {}
	var depth := int(kc.get("depth", 5))
	var cells: Array = []
	for i in range(1, depth + 1):
		var cx := p.x + d.x * i
		var cz := p.y + d.z * i
		if gen._surface(cx, cz) < y0 + 2:
			break
		var ok := true
		for yy in [y0, y0 + 1]:
			var b := gen.gen_block(cx, yy, cz)
			# Solid and dry; deeper than the first block it is rock.
			if b == VoxelDefs.AIR or b == VoxelDefs.WATER or (i >= 2 and not Caves.is_rock(gen, b)):
				ok = false
		if not ok:
			break
		cells.append(Vector3i(cx, y0, cz))
	if cells.size() < int(kc.get("min_depth", 3)):
		return {}
	var blocks: Array = []
	for cell: Vector3i in cells:
		blocks.append([cell, "air"])
		blocks.append([cell + Vector3i.UP, "air"])
	return {"kind": "adit", "pos": g, "fwd": d, "y0": y0, "depth": cells.size(), "blocks": blocks}


# --- standing blocks -----------------------------------------------------------

## Lay the sites' blocks reaching into chunk columns `cols` (all when empty), as
## generator output: earth heaped, rubble tipped, a tunnel cut. Called by
## VoxelWorld as each chunk column fills.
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
		var y0: int = s["y0"]
		for pair in s["blocks"]:
			var b: Vector3i = pair[0]
			if not cols.is_empty() and not cols.has(Vector2i(b.x >> 4, b.z >> 4)):
				continue
			if not w.in_bounds_block(b.x, b.y, b.z):
				continue
			var cur := w.get_block(b.x, b.y, b.z)
			var name := str(pair[1])
			if name.begins_with(GROUND):
				if cur == VoxelDefs.AIR or cur == VoxelDefs.WATER:
					continue
				var half := "_half" if w.is_half_block(b.x, b.y, b.z) and BlockRegistry.state_of(name.trim_prefix(GROUND) + "_half") >= 0 else ""
				w.set_block(b.x, b.y, b.z, BlockRegistry.state_of(name.trim_prefix(GROUND) + half))
			elif name == "air":
				if cur == VoxelDefs.AIR or cur == VoxelDefs.WATER:
					continue
				w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
			else:
				if cur != VoxelDefs.AIR:
					continue
				# The ground a heap stands on is levelled: a half-height block under
				# it is filled up to its whole block.
				if b.y == y0 and w.is_half_block(b.x, b.y - 1, b.z):
					w.set_block(b.x, b.y - 1, b.z, w.ground_block(b.x, b.y - 1, b.z))
					w.chunk_at(Vector3i(b.x >> 4, (b.y - 1) >> 4, b.z >> 4)).modified = false
				w.set_block(b.x, b.y, b.z, BlockRegistry.state_of(name))
			# Generator output, not a player edit.
			w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = false


# --- what lies about -----------------------------------------------------------

## A site's entities: its loot (data/discovery.json "old_sites" "kinds" ->
## "loot"; an entry with "chance" lies there only sometimes, "at" names a place
## in an adit), and a cold fire pit where the kind has one.
static func _entities(gen: WorldGenerator, s: Dictionary, kc: Dictionary, k: int) -> Array:
	var out: Array = []
	var g: Vector3 = s["pos"]
	var kind := str(s["kind"])
	var y0: int = s["y0"]
	var taken := {}
	for pair in s["blocks"]:
		var laid := str(pair[1])
		if not laid.begins_with(GROUND) or laid.ends_with("rubble"):   # things lie on a gravel scrape, not in a lump
			taken[Vector2i((pair[0] as Vector3i).x, (pair[0] as Vector3i).z)] = true
	var fwd := Vector3(s["fwd"])
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	# The cold fire.
	match kind:
		"kiln_ring":
			var kiln := Fires.make_fire(g)
			kiln["ash"] = float(kc.get("ash", 0.8))
			kiln["kiln"] = {"bricks": int(kc.get("bricks", 4)), "seal": 0, "chamber": [], "fired_n": int(kc.get("fired_n", 1))}
			out.append(kiln)
		"slag_heap":
			var at := _at(gen, g + right * float(kc.get("hearth_m", 3.2)))
			var pit := Fires.make_fire(at)
			pit["ash"] = float(kc.get("ash", 1.0))
			out.append(pit)
		"pit_kiln":
			var mid := _ahead(floori(g.x), floori(g.z), s["fwd"], 0, 0)
			var bare := Fires.make_fire(Vector3(mid.x + 0.5, float(y0 - 1), mid.y + 0.5))
			bare["ash"] = float(kc.get("ash", 1.0))
			out.append(bare)
		"panning_spot":
			var cold := Fires.make_fire(_at(gen, g - right * float(kc.get("hearth_m", 3.0))))
			cold["ash"] = float(kc.get("ash", 0.5))
			out.append(cold)
		"bloomery_ruin":
			var stump := Fires.make_fire(g)
			stump["ash"] = float(kc.get("ash", 1.0))
			stump["bloomery"] = Bloomery.ruin(int(kc.get("courses", 2)))
			out.append(stump)
		"adit":
			var q := Vector2i(floori(g.x), floori(g.z))
			var mouth := Vector3(g)
			var back := Vector2i(q.x - (s["fwd"] as Vector3i).x, q.y - (s["fwd"] as Vector3i).z)
			if gen._surface(back.x, back.y) == y0 - 1 and gen._ground(back.x, back.y) != Vector3.INF:
				mouth = gen._ground(back.x, back.y)
			var pit2 := Fires.make_fire(mouth)
			pit2["ash"] = float(kc.get("ash", 0.8))
			pit2["char"] = float(kc.get("char", 0.0))
			out.append(pit2)
	# The loot, on free ground round the site (or in the tunnel).
	var free: Array = []
	if kind != "adit":
		var rad := int(kc.get("radius", 3))
		var cx := floori(g.x)
		var cz := floori(g.z)
		for dz in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var key := Vector2i(cx + dx, cz + dz)
				if taken.has(key) or Vector2(dx, dz).length() < 0.9:
					continue
				free.append(Vector3(cx + dx + 0.5, float(y0), cz + dz + 0.5))
		free.sort_custom(func(u: Vector3, v: Vector3) -> bool:
			return Vector2(u.x - g.x, u.z - g.z).length() + _roll(gen, k, 50, int(u.x) * 31 + int(u.z)) * 1.5 \
				< Vector2(v.x - g.x, v.z - g.z).length() + _roll(gen, k, 50, int(v.x) * 31 + int(v.z)) * 1.5)
	# A firing pit's floor, where its sherds lie.
	var floor_cells: Array[Vector3] = []
	if kind == "pit_kiln":
		var slumped := {}
		for pair in s["blocks"]:
			if (pair[0] as Vector3i).y == y0 - 1 and pair[1] != "air":
				slumped[Vector2i((pair[0] as Vector3i).x, (pair[0] as Vector3i).z)] = true
		for q in _pit_cells(floori(g.x), floori(g.z), s["fwd"]):
			if q != Vector2i(floori(g.x), floori(g.z)) and not slumped.has(q):
				floor_cells.append(Vector3(q.x + 0.5, float(y0 - 1), q.y + 0.5))
	var cells: Array = []
	if kind == "adit":
		for pair in s["blocks"]:
			if (pair[1] as String) == "air" and (pair[0] as Vector3i).y == y0:
				cells.append(pair[0])
	var i := 0
	for d: Dictionary in kc.get("loot", []):
		i += 1
		if d.has("chance") and _roll(gen, k, 60, i) >= float(d["chance"]):
			continue
		var st := Camps._loot(d)
		if kind == "adit":
			if cells.is_empty():
				break
			var cell: Vector3i = cells[cells.size() - 1] if str(d.get("at", "end")) == "end" else cells[mini(cells.size() - 1, maxi(0, cells.size() / 2 - 1))]
			var jx := _roll(gen, k, 61, i) * 0.4 - 0.2
			var jz := _roll(gen, k, 62, i) * 0.4 - 0.2
			out.append(WorldGenerator._item(st, Vector3(cell.x + 0.5 + jx, float(y0), cell.z + 0.5 + jz)))
		elif str(d.get("at", "")) == "pit" and not floor_cells.is_empty():
			var on: Vector3 = floor_cells[(i - 1) % floor_cells.size()]
			out.append(WorldGenerator._item(st, on + Vector3(_roll(gen, k, 61, i) * 0.4 - 0.2, 0.0, _roll(gen, k, 62, i) * 0.4 - 0.2)))
		else:
			if free.is_empty():
				break
			var spot: Vector3 = free[(i - 1) % free.size()]
			var jx2 := _roll(gen, k, 61, i) * 0.4 - 0.2
			var jz2 := _roll(gen, k, 62, i) * 0.4 - 0.2
			out.append(WorldGenerator._item(st, _at(gen, spot + Vector3(jx2, 0.0, jz2))))
	return out


## The ground at `p` (a point on open ground), or `p` itself.
static func _at(gen: WorldGenerator, p: Vector3) -> Vector3:
	return Camps._at(gen, p)


# --- the journal ---------------------------------------------------------------

## Called from Journal.step: walking up to an old work site notes it (once per
## kind) and says what was done there, and every map you carry that covers it
## marks it (Block, question 3401: one sign per site, on each map once, so a
## map carried there later marks it then).
static func step(a: GameAuthority, pid: int) -> void:
	var pos: Vector3 = a.players[pid]["pos"]
	var near := float(cfg().get("find_m", 7.0))
	for s in sites_of(a.world):
		var g: Vector3 = s["pos"]
		if Vector2(g.x - pos.x, g.z - pos.z).length() > near or absf(g.y - pos.y) > 8.0:
			continue
		var kind := str(s["kind"])
		if Journal.note(a, pid, "old_site:" + kind):
			a.feedback.emit(pid, str(kind_cfg(kind).get("found", "")))
		var name := map_name(kind)
		var marked := Maps.mark_place(a, pid, site_key(s), g, str(cfg().get("map_sign", "old_site")), name)
		if not marked.is_empty():
			a.feedback.emit(pid, str(cfg().get("map_marked", "You mark the %s on your %s.")) % [name.to_lower(), " and ".join(marked)])


## The name an old work site's sign carries on a map ("Old charcoal mound").
static func map_name(kind: String) -> String:
	return str(kind_cfg(kind).get("map_name", kind.capitalize()))


## A site's own key on maps: where it stands, so the same site is one sign.
static func site_key(s: Dictionary) -> String:
	var g: Vector3 = s["pos"]
	return "old_site:%d,%d" % [floori(g.x), floori(g.z)]


## The journal line for an old work site's key ("old_site:KIND"), with a link
## to the guide page about the step.
static func journal_text(kind: String) -> String:
	var kc := kind_cfg(kind)
	if kc.is_empty():
		return kind
	var page := str(kc.get("page", ""))
	var text := str(kc.get("note", kind))
	return text if page == "" else "%s (%s)" % [text, GuideBook.link(page, str(kc.get("link", "how it is done")))]
