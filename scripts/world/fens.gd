class_name Fens
## Fens and raised bogs (Block's biome plan, number 2; built by Kyle's side,
## question 3101 (a): round lakes and on basin floors, small ones all fen,
## the larger ones with a raised bog). First draft.
##
## Some basins' lakes lie in a fen: a ring of flat wet ground round the lake,
## its width wandering with the direction from the lake's middle. A fen wide
## enough holds a raised bog on one side: a lobe of bog moss over peat, a
## block above the fen. Everything here comes from the seed alone and is
## static, so the generator's workers and placement read the same answer.
##
## A fen is a PackedFloat32Array: [width in metres, 1 with a raised bog,
## the bog's direction from the lake (radians), its half span (radians),
## the phase of the edge's wander]. Empty: this lake has none.

const SALT := 7610
## How many basin lakes lie in a fen: more north of the start than south
## (first draft numbers; question 3102 is open).
const CHANCE_NORTH := 0.4
const CHANCE_SOUTH := 0.25
const W_LO := 30.0          # a fen's width out from the shore, metres...
const W_HI := 110.0         # ...before its wander (WANDER of it either way)
const WANDER := 0.15
const BOG_FROM := 70.0      # a fen at least this wide holds a raised bog
const BLEND := 30.0         # the fen's flat ground rises to the land round it over this
const FADE := 12.0          # and its plants and peat thin out over this at its edge
const BOG_IN := 0.22        # the bog lies between these shares of the fen's width
const BOG_OUT := 0.82
const BOG_EDGE := 8.0       # the bog's moss gives way to the fen over this, metres
const BOG_RISE := 1.0       # a raised bog stands this far above the fen
const PEAT_FROM := 0.38     # fen hollows this wet (noise) are bare peat
const IRON_FROM := 0.2      # peat hollows where this patch noise is higher hold a bed of bog iron under the peat (Block, 2026-12-27)
const IRON_SOIL := 4        # such a hollow's soil: three blocks of peat on one of bog iron (other peat lies three deep)
const TREES_LOST := 0.92    # this share of the trees a fen's ground would have don't grow
const POOL_EDGE := 7.0      # bogbean stands this close to the fen lake's water


## The fen of basin b's lake, or empty. Never the start basin or a sea.
static func of_basin(b: Vector2i, s: int) -> PackedFloat32Array:
	if b == Vector2i.ZERO or Basins.is_sea(b, s):
		return PackedFloat32Array()
	var north := b.y < 0
	if WorldGenerator.hash3(b.x, SALT, b.y, s) > (CHANCE_NORTH if north else CHANCE_SOUTH):
		return PackedFloat32Array()
	var w := lerpf(W_LO, W_HI, WorldGenerator.hash3(b.x, SALT + 1, b.y, s))
	# None in the first map (Block, question 2502): a lake beside it keeps
	# its fen only when the fen's ground can't reach in.
	var l := Basins.lake(b, s)
	var far := l.z * (1.0 + WorldGenerator.LAKE_LOBE) + w * (1.0 + WANDER) + BLEND
	if l.x > -far and l.x < Basins.FIRST + far and l.y > -far and l.y < Basins.FIRST + far:
		return PackedFloat32Array()
	var ang := WorldGenerator.hash3(b.x, SALT + 2, b.y, s) * TAU
	var span := lerpf(0.7, 1.3, WorldGenerator.hash3(b.x, SALT + 3, b.y, s))
	var phase := WorldGenerator.hash3(b.x, SALT + 4, b.y, s) * TAU
	return PackedFloat32Array([w, 1.0 if w >= BOG_FROM else 0.0, ang, span, phase])


## The fen of pond p (x, z, radius, level), or empty: only a basin's own lake
## can have one.
static func of_pond(p: Vector4, s: int) -> PackedFloat32Array:
	if p.z <= WorldGenerator.LAKE_MIN:
		return PackedFloat32Array()
	var b := Basins.cell_of(p.x, p.y)
	var f := of_basin(b, s)
	if f.is_empty():
		return f
	var l := Basins.lake(b, s)
	if absf(l.x - p.x) > 0.5 or absf(l.y - p.y) > 0.5:
		return PackedFloat32Array()
	return f


## Fen f's width in the direction `a` from its lake's middle, metres.
static func width(f: PackedFloat32Array, a: float) -> float:
	return f[0] * (1.0 + WANDER * (0.6 * sin(2.0 * a + f[4]) + 0.4 * sin(5.0 * a + f[4] * 1.7)))


## The furthest a fen's ground can reach from its lake's shore, metres.
static func reach(f: PackedFloat32Array) -> float:
	return f[0] * (1.0 + WANDER) + BLEND


## How much (x, z) is fen ground of fen f round pond p: 1 in it, falling to 0
## over FADE at its edge, 0 in the water. `ds`: metres from the lake's shore.
static func fen_share(f: PackedFloat32Array, ds: float, a: float) -> float:
	if ds < 0.0:
		return 0.0
	var w := width(f, a)
	return 1.0 - smoothstep(w - FADE, w, ds)


## How much (x, z) is raised bog of fen f: 1 on the moss, falling to 0 over
## BOG_EDGE. `wob`: -1 to 1, a noise that makes the bog's edge ragged.
static func bog_share(f: PackedFloat32Array, ds: float, a: float, wob: float) -> float:
	if f[1] < 0.5 or ds < 0.0:
		return 0.0
	var w := width(f, a)
	var d := ds + wob * 6.0
	var radial := smoothstep(w * BOG_IN, w * BOG_IN + BOG_EDGE, d) * (1.0 - smoothstep(w * BOG_OUT - BOG_EDGE, w * BOG_OUT, d))
	if radial <= 0.0:
		return 0.0
	var off := absf(angle_difference(a, f[2])) + wob * 0.08
	return radial * (1.0 - smoothstep(f[3] - 0.12, f[3], off))


## The fen lake among `ponds` whose fen holds (x, z), as [pond, fen, metres
## from its shore, direction from its middle], or [] (main thread or
## placement: it makes arrays).
static func at(ponds: Array, x: float, z: float, s: int) -> Array:
	for p in ponds:
		var pv: Vector4 = p
		var f := of_pond(pv, s)
		if f.is_empty():
			continue
		var pr := WorldGenerator.pond_r(pv, x, z)
		var ds := Vector2(x, z).distance_to(Vector2(pv.x, pv.y)) - pr
		if ds < 0.0 or ds > f[0] * (1.0 + WANDER):
			continue
		var a := atan2(z - pv.y, x - pv.x)
		if ds < width(f, a):
			return [pv, f, ds, a]
	return []


## The fens of the lakes among `ponds` as [pond, fen] pairs: what a
## placement pass over an area asks once, then `share_in` per column.
static func among(ponds: Array, s: int) -> Array:
	var out: Array = []
	for p in ponds:
		var pv: Vector4 = p
		var f := of_pond(pv, s)
		if not f.is_empty():
			out.append([pv, f])
	return out


## How much (x, z) is fen ground of any of `fens` (from `among`): 0 to 1.
static func share_in(fens: Array, x: float, z: float) -> float:
	var best := 0.0
	for e in fens:
		var pv: Vector4 = e[0]
		var ds := Vector2(x, z).distance_to(Vector2(pv.x, pv.y)) - WorldGenerator.pond_r(pv, x, z)
		if ds < 0.0 or ds > e[1][0] * (1.0 + WANDER):
			continue
		best = maxf(best, fen_share(e[1], ds, atan2(z - pv.y, x - pv.x)))
	return best


## Metres from (x, z) to the shore of the nearest fen lake among `fens`
## whose fen holds it, or INF.
static func shore_in(fens: Array, x: float, z: float) -> float:
	var best := INF
	for e in fens:
		var pv: Vector4 = e[0]
		var ds := Vector2(x, z).distance_to(Vector2(pv.x, pv.y)) - WorldGenerator.pond_r(pv, x, z)
		if ds >= 0.0 and ds < width(e[1], atan2(z - pv.y, x - pv.x)):
			best = minf(best, ds)
	return best
