class_name GrassTufts
extends RefCounted
## Tall grass as scattered tufts (asked for by Block, 2026-12-20: grass
## should spread over its block, not sit as one tight clump; placement
## looked too uniform; sparse areas and a transition from one block to the
## next were missing).
##
## A stand used to be one clump from Block's tall grass pack in the middle of
## its block, so a meadow read as one plant per square. Here each clump is cut
## into a few small tufts (`pieces`), and a stand is drawn as one to "most" of
## them: thick ground gets many tall ones, thin ground one short one
## (`count_for`, TallGrass.thick_at). The tufts stand on spots that ignore the
## block grid (`scatter`): a tile of spots, a few per block, set out so that no
## two crowd each other inside a block or across a block's edge, the first
## spot of every block already an even scatter by itself.
##
## Nothing here costs more to draw: a tuft is a part of the clump it was cut
## from, so a thick stand's tufts together are about the triangles of the one
## clump before and a thin stand's far fewer, and every tuft of a shape still
## shares one MultiMesh (TallGrassView). Settings are data/plants.json
## tall_grass "tufts". Static and read-only.

const META := "grass_tuft_scatter"
const CANDIDATES := 6     # spots tried for each place in the scatter; the one furthest from its neighbours is kept
const RANDOMS := 4        # numbers baked with each spot (turn, height, width, lean)


static func cfg() -> Dictionary:
	return TallGrass.cfg().get("tufts", {})


## A clump's cells (Vector3i -> Color) cut into `n` tufts. The cells are
## dealt out by the direction they lie in from the clump's middle, an equal
## share to each tuft, starting at a direction picked by `salt`. Each tuft's
## share is then fanned round the middle by quarter turns ("fan" steps, so
## its blades lean out to several sides like a small clump and not all one
## way), drawn in toward the middle ("narrow") and moved so its foot stands
## on the middle. A blade the cut left hanging gets a stem down to the ground
## when it is at least "stem_min" cells, and is dropped when smaller.
## Returns the tufts' cells, each in the clump's frame and cell size.
static func pieces(cells: Dictionary, n: int, salt: int, c: Dictionary) -> Array:
	if n < 2 or cells.is_empty():
		return [cells]
	var narrow := float(c.get("narrow", 1.0))
	var fan := maxi(1, int(c.get("fan", 1)))
	var stem_min := int(c.get("stem_min", 6))
	var a0 := WorldGenerator.hash3(salt, 1, 907, 20261220) * TAU
	var order: Array = []
	for k: Vector3i in cells:
		order.append([fposmod(atan2(float(k.z) + 0.5, float(k.x) + 0.5) - a0, TAU), k])
	order.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		return a[1] < b[1])
	var out: Array = []
	var total := order.size()
	for i in n:
		var from := total * i / n
		var to := total * (i + 1) / n
		var p := {}
		for j in range(from, to):
			var k: Vector3i = order[j][1]
			var x := roundi((float(k.x) + 0.5) * narrow - 0.5)
			var z := roundi((float(k.z) + 0.5) * narrow - 0.5)
			for t in ((j - from) * fan / maxi(1, to - from)) % 4:
				var was := x
				x = -z - 1
				z = was
			p[Vector3i(x, k.y, z)] = cells[k]
		out.append(_footed(_grounded(p, stem_min)))
	return out


## Tuft `p` without what the cut left hanging in the air: a part that
## doesn't reach the ground gets a stem straight down from its lowest cell
## when it has at least `stem_min` cells, and is left out when smaller.
static func _grounded(p: Dictionary, stem_min: int) -> Dictionary:
	var out := {}
	var seen := {}
	var keys: Array = p.keys()
	keys.sort()
	for k0: Vector3i in keys:
		if seen.has(k0):
			continue
		var part: Array[Vector3i] = [k0]
		var low := k0
		seen[k0] = true
		var at := 0
		while at < part.size():
			Crumb.n = 137
			var k := part[at]
			at += 1
			if k.y < low.y:
				low = k
			for dz in range(-1, 2):
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var q := k + Vector3i(dx, dy, dz)
						if p.has(q) and not seen.has(q):
							seen[q] = true
							part.append(q)
		if low.y > 1 and part.size() < stem_min:
			continue
		for k in part:
			out[k] = p[k]
		for y in range(0, low.y):
			var s := Vector3i(low.x, y, low.z)
			if not out.has(s):
				out[s] = p[low]
	return out


## Tuft `p` moved so the middle of its foot (its lowest three rows) stands on
## the middle of its frame, which is where the view sets it down.
static func _footed(p: Dictionary) -> Dictionary:
	var sum := Vector2.ZERO
	var n := 0
	for k: Vector3i in p:
		if k.y <= 2:
			sum += Vector2(float(k.x) + 0.5, float(k.z) + 0.5)
			n += 1
	if n == 0:
		return p
	var off := Vector2i(roundi(sum.x / n), roundi(sum.y / n))
	if off == Vector2i.ZERO:
		return p
	var out := {}
	for k: Vector3i in p:
		out[Vector3i(k.x - off.x, k.y, k.z - off.y)] = p[k]
	return out


## How far the cells of a tuft reach sideways from its middle, in metres
## (their outer corners).
static func reach_of(cells: Dictionary, v: float) -> float:
	var r := 0.0
	for k: Vector3i in cells:
		var fx := maxf(absf(float(k.x)), absf(float(k.x) + 1.0))
		var fz := maxf(absf(float(k.z)), absf(float(k.z) + 1.0))
		r = maxf(r, sqrt(fx * fx + fz * fz))
	return r * v


## How many tufts a stand shows: one on the thinnest ground, "most" on the
## thickest (`thick` 0 to 1, TallGrass.thick_at), the step between two
## counts picked per stand by `r` (0 to 1) so counts mix where the ground
## changes instead of stepping in a line. `curve` above 1 keeps middling
## ground nearer the one tuft ("count_curve").
static func count_for(thick: float, r: float, most: int, curve := 1.0) -> int:
	return clampi(1 + int(pow(clampf(thick, 0.0, 1.0), curve) * float(most - 1) + r), 1, most)


## The spots tufts stand on: {"tile": blocks to a side, "per": spots per
## block, "pts": PackedVector2Array (the spot's place on its block, 0 to 1
## each way, within "edge_m" of no side; block (bx, bz) of the tile has its
## spots at ((bx + bz * tile) * per) on, in the order they are used),
## "rnd": PackedFloat32Array (RANDOMS numbers 0 to 1 for each spot)}.
## The tile repeats every "tile" blocks and wraps, so spots keep their
## distance across its edges too. Made once and kept in Engine metadata
## (remade when the settings change); the same for every world.
static func scatter() -> Dictionary:
	var c := cfg()
	var tile := maxi(2, int(c.get("tile", 13)))
	var per := maxi(1, int(c.get("most", 5)))
	var edge := clampf(float(c.get("edge_m", 0.14)), 0.0, 0.45)
	var key := [tile, per, edge]
	if Engine.has_meta(META):
		var have: Dictionary = Engine.get_meta(META)
		if have["key"] == key:
			return have
	var made := make_scatter(tile, per, edge)
	made["key"] = key
	Engine.set_meta(META, made)
	return made


## Builds `scatter`'s tile. Spots are placed a round at a time, one per block
## each round: of CANDIDATES random places on the block, the one furthest
## from every spot already set on it and the eight blocks round it (wrapping
## at the tile's edge) is kept. So the first round is an even scatter of one
## spot per block that follows no grid, and each later round fills the
## widest gaps left.
static func make_scatter(tile: int, per: int, edge: float) -> Dictionary:
	var blocks := tile * tile
	var pts := PackedVector2Array()
	pts.resize(blocks * per)
	var rnd := PackedFloat32Array()
	rnd.resize(blocks * per * RANDOMS)
	var span := 1.0 - 2.0 * edge
	# The blocks in a mixed order, so a round doesn't sweep in rows.
	var order: Array = []
	for b in blocks:
		order.append([WorldGenerator.hash3(b, 3, 11, 20261220), b])
	order.sort()
	var have := PackedInt32Array()   # spots set on each block so far
	have.resize(blocks)
	for rank in per:
		for o in order:
			var b: int = o[1]
			var bx := b % tile
			var bz := b / tile
			var best := Vector2(0.5, 0.5)
			var best_d := -1.0
			for cand in CANDIDATES:
				var p := Vector2(edge + span * WorldGenerator.hash3(b, 20 + rank, cand * 2, 20261220),
					edge + span * WorldGenerator.hash3(b, 20 + rank, cand * 2 + 1, 20261220))
				var near := INF
				for oz in range(-1, 2):
					for ox in range(-1, 2):
						var nb := posmod(bx + ox, tile) + posmod(bz + oz, tile) * tile
						for i in have[nb]:
							var q := pts[nb * per + i]
							var dx := float(ox) + q.x - p.x
							var dz := float(oz) + q.y - p.y
							near = minf(near, dx * dx + dz * dz)
				if near > best_d:
					best_d = near
					best = p
			pts[b * per + rank] = best
			have[b] = rank + 1
			for k in RANDOMS:
				rnd[(b * per + rank) * RANDOMS + k] = WorldGenerator.hash3(b, 60 + rank, k, 20261220)
	return {"tile": tile, "per": per, "pts": pts, "rnd": rnd}
