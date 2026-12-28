class_name Woodlands
extends RefCounted
## The kinds of forest (asked for by Kyle, 2026-12-28: "add dif wood forest
## like oak and the others", "keep it ralistike"; question 3440 (c)): which
## trees make the wood at a place, from its ground. Each kind stands where it
## would for real: oak on ordinary deep soil, pine on poor dry sand and on
## sandstone, spruce up in the cool damp hills, birch where a wood is young
## and up by the tree line, ash with elm and maple on rich damp ground and on
## chalk, yew in small dark groves on the chalk downs, alder along the water.
## In the taiga the same ground parts spruce, pine, birch and larch stands.
##
## Everything is a static function of the seed's noises and the land, so
## workers may call it and nothing is stored. The first 1024 m map keeps the
## trees it has (Block, question 2502); the design is in
## docs/design/woodlands.md.

## The kinds, in the order `weights` gives them.
const OAK := 0
const BIRCH := 1
const PINE := 2
const SPRUCE := 3
const ASH := 4
const YEW := 5
const LARCH := 6
const KINDS := 7
const NAMES := ["Oak wood", "Birch wood", "Pine wood", "Spruce wood", "Ash and elm wood", "Yew grove", "Larch wood"]

## The trees of each kind: [species, share], the shares adding up to 1.
const MIX := [
	[["oak", 0.74], ["birch", 0.12], ["ash", 0.05], ["maple", 0.05], ["elm", 0.04]],
	[["birch", 0.82], ["oak", 0.08], ["pine", 0.06], ["spruce", 0.04]],
	[["pine", 0.82], ["birch", 0.12], ["spruce", 0.03], ["oak", 0.03]],
	[["spruce", 0.8], ["pine", 0.08], ["birch", 0.12]],
	[["ash", 0.56], ["elm", 0.18], ["maple", 0.12], ["oak", 0.14]],
	[["yew", 0.74], ["ash", 0.18], ["maple", 0.08]],
	[["larch", 0.72], ["spruce", 0.12], ["birch", 0.1], ["pine", 0.06]],
]
## The same in the taiga, where no oak, ash, elm, maple or yew grows.
const TAIGA_MIX := {
	BIRCH: [["birch", 0.74], ["spruce", 0.14], ["pine", 0.08], ["larch", 0.04]],
	PINE: [["pine", 0.78], ["birch", 0.09], ["spruce", 0.07], ["larch", 0.06]],
	SPRUCE: [["spruce", 0.78], ["birch", 0.09], ["pine", 0.07], ["larch", 0.06]],
	LARCH: [["larch", 0.7], ["spruce", 0.14], ["birch", 0.08], ["pine", 0.08]],
}
## [lowest, how much more] height of each species here, metres.
const HEIGHT := {
	"oak": [9.0, 5.0], "birch": [9.0, 5.0], "pine": [11.0, 6.0], "spruce": [11.0, 6.0],
	"ash": [13.0, 6.0], "elm": [12.0, 5.0], "maple": [10.0, 5.0], "yew": [6.0, 4.0], "larch": [13.0, 6.0],
}

## The wildwood's beeches and lindens share this much of its own trees
## (question 3440); which of the two leads goes by the ground (`beech_share`).
const WILD_TWO := 0.7
const BEECH_LOW := 0.14
const BEECH_HIGH := 0.6

## How sharply one kind gives way to the next: the scores' difference over
## which the trees change over. The noises move a score by this much in about
## 30 to 60 m, so woods run into each other over tens of metres (Block, question 2508).
const EDGE := 0.075
## Past the first map's edge the new woods come in over this many metres.
const FIRST_BLEND := 70.0
## Alders line streams, ponds and rivers this far out (trees keep 7 m off the
## water), taking this share of the broadleaves there.
const ALDER_M := 17.0
const ALDER_SHARE := 0.6


## 0 in the first map, 1 from FIRST_BLEND outside it.
static func share(x: float, z: float) -> float:
	var f := float(Basins.FIRST)
	var d := maxf(maxf(-x, x - f), maxf(-z, z - f))
	return smoothstep(0.0, FIRST_BLEND, d)


## How well each kind suits the place, 0 to 1 adding up to 1. y: the ground's
## height. n: WorldGenerator._noises(). geo: Geology.noises(). tg: the taiga's
## share there (WorldGenerator.taiga).
static func weights(x: float, z: float, y: float, sd: int, n: Dictionary, geo: Array[FastNoiseLite], tg: float) -> PackedFloat32Array:
	var sand: FastNoiseLite = n["sand"]
	var damp: FastNoiseLite = n["damp"]
	var young: FastNoiseLite = n["young"]
	var hills: FastNoiseLite = n["hills"]
	var up := clampf((y - Basins.LIFT - 34.0) / 40.0, 0.0, 1.0)   # 0 on the lowland, 1 on the high hills
	var hill := maxf(up, 0.6 * WorldGenerator.hill_mask(x, z, hills))
	var cold := WorldGenerator.latitude_deg(z) / WorldGenerator.LAT_MIDDLE_DEG   # -1 far south to 1 where the taiga is
	# How high in the beds the ground lies: sandstone at the bottom weathers to
	# poor sand, limestone and chalk to sweet soil (Geology).
	var s := y - 2.0 - (Geology.BASE_Y + Geology.fold_offset(x, z, geo[1]) + Basins.tilt_at(x, z, sd))
	var poor := sand.get_noise_2d(x, z) * 1.5
	poor += 0.18 * (1.0 - smoothstep(3.0, 9.0, s)) + 0.1 * hill
	var wet := damp.get_noise_2d(x, z) * 1.5 - 0.15 * hill
	var gap := young.get_noise_2d(x, z) * 1.5   # where storm, fire or beavers cleared the old wood
	var chalk := Geology.chalk(x, z, sd, geo[0], geo[1]) * (1.0 - hill)
	var line := smoothstep(float(Mountains.TREE_LINE) - 45.0, float(Mountains.TREE_LINE) - 15.0, y)
	var w := PackedFloat32Array()
	w.resize(KINDS)
	w[OAK] = 0.58 - 0.75 * maxf(poor, 0.0) - 0.75 * hill - 0.25 * maxf(cold, 0.0) - 0.4 * chalk
	w[BIRCH] = -0.12 + 0.85 * gap + 0.12 * absf(poor) + 0.12 * cold + 1.4 * line
	w[PINE] = -0.1 + 0.95 * poor - 0.35 * wet + 0.35 * hill + 0.08 * cold
	w[SPRUCE] = -0.3 + 0.85 * hill + 0.45 * wet - 0.2 * poor + 0.25 * cold
	w[ASH] = -0.02 - 0.55 * poor + 0.5 * wet - 0.5 * hill + 0.55 * minf(chalk * 2.0, 1.0) - 0.2 * maxf(cold, 0.0)
	w[YEW] = -1.0 + 1.3 * minf(chalk * 2.0, 1.0) + 0.9 * gap - 0.3 * wet - 0.5 * hill
	w[LARCH] = -9.0
	if tg > 0.0:
		# The taiga's own four, by the same ground: spruce on the damp, pine on
		# the sand, birch where it is young, larch in the coldest open spots.
		w[OAK] -= 9.0 * tg
		w[ASH] -= 9.0 * tg
		w[YEW] -= 9.0 * tg
		w[SPRUCE] = lerpf(w[SPRUCE], 0.22 + 0.35 * wet - 0.3 * poor, tg)
		w[PINE] = lerpf(w[PINE], 0.1 + 0.8 * poor - 0.3 * wet, tg)
		w[BIRCH] = lerpf(w[BIRCH], -0.12 + 0.75 * gap + 1.4 * line, tg)
		w[LARCH] = lerpf(w[LARCH], -0.12 - 0.75 * gap + 0.1 * hill, tg)
	var top := -INF
	for k in KINDS:
		top = maxf(top, w[k])
	var total := 0.0
	for k in KINDS:
		w[k] = exp((w[k] - top) / EDGE)
		total += w[k]
	for k in KINDS:
		w[k] /= total
	return w


## The kind with the most of the wood in `w`.
static func main_kind(w: PackedFloat32Array) -> int:
	var best := 0
	for k in KINDS:
		if w[k] > w[best]:
			best = k
	return best


## The species a tree is, from two rolls of 0 to 1: `r_kind` picks the wood it
## belongs to (so two woods mix along their edge), `r_sp` the tree in it.
static func species(w: PackedFloat32Array, r_kind: float, r_sp: float, taiga: bool) -> String:
	var k := 0
	var left := r_kind
	while k < KINDS - 1 and left >= w[k]:
		left -= w[k]
		k += 1
	if taiga and not TAIGA_MIX.has(k):
		k = SPRUCE   # (at the taiga's edge an oak's place goes to a spruce)
	var mix: Array = TAIGA_MIX[k] if taiga else MIX[k]
	left = r_sp
	for m in mix:
		left -= float(m[1])
		if left < 0.0:
			return str(m[0])
	return str(mix[0][0])


## The share of the wildwood's trees that are beech, the rest of WILD_TWO
## being linden: beech leads on dry ground and chalk, linden on damp, deep soil.
static func beech_share(x: float, z: float, sd: int, n: Dictionary, geo: Array[FastNoiseLite]) -> float:
	var damp: FastNoiseLite = n["damp"]
	var dry := 0.12 - damp.get_noise_2d(x, z) * 1.5 + 0.5 * Geology.chalk(x, z, sd, geo[0], geo[1])
	return lerpf(BEECH_LOW, BEECH_HIGH, smoothstep(-0.2, 0.2, dry))


static func height(sp: String, r: float) -> float:
	var h: Array = HEIGHT[sp]
	return float(h[0]) + r * float(h[1])


## The name of the wood at a place in `biome` (WorldGenerator.biome_at), for
## the Surroundings panel; "" off the woods, in the first map and where the
## ground isn't loaded.
static func name_at(gen: WorldGenerator, x: float, z: float, biome: String) -> String:
	if not biome in ["lowland_forest", "conifer_hills", "mixed_forest", "taiga", "wildwood"] or share(x, z) <= 0.5:
		return ""
	var y := gen.world.gen_height(floori(x), floori(z))
	if y < 0:
		return ""
	if y >= Mountains.TREE_LINE:
		return ""
	var n := gen._noises()
	var geo := Geology.noises(gen.seed)
	if biome == "wildwood":
		return "Beech wood" if beech_share(x, z, gen.seed, n, geo) > WILD_TWO * 0.5 else "Linden wood"
	var tg := WorldGenerator.taiga(x, z, n["forest"]) if z < 0.0 else 0.0
	return NAMES[main_kind(weights(x, z, y, gen.seed, n, geo, tg))]
