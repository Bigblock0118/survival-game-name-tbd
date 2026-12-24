class_name Mountains
extends RefCounted
## Mountain ranges in the 320-block world (Block, 2026-12-23, questions 3220
## to 3224): peaks near 200 m wherever the mountain noise is highest, near the
## start too (3221); mostly walkable in half-metre steps with cliff faces on
## some slopes (3223); conifers thinning to a tree line about 60 m below the
## peaks, alpine meadow above it and bare rock on the highest tops (3222);
## the rock is the geology already under them (3224), so `Geology` carries on
## upward. Static, for the generator's worker threads (see ChunkMesher's
## threading rule): every function reads only its arguments.

const FREQ := 0.0004           # the mountain noise: ranges about 2.5 km across
const FROM := 0.12             # the noise value where the land starts to rise (about a third of the land is above it)
const TO := 0.55               # and where it reaches the full rise (about the highest hundredth)
const POWER := 1.7             # foothills rise gently, the high ground steeper
const RISE := 120.0            # metres added at the noise value TO (peaks near 200 m with the hills under them)
const ABOVE := 0.4             # above TO the rise levels off toward RISE * (1 + ABOVE)
const CRAG := 12.0              # ridged crags on the high ground, metres
const CALM := 0.7              # the share of the hills' ridges smoothed away at the full rise
const HILL_RIDGE := 12.0       # WorldGenerator.base_height's ridge metres
const SOFT_FROM := 230.0 + Basins.LIFT       # heights over this are pressed down...
const SOFT_K := 0.35           # ...to this share of what is over it, so no peak reaches the ceiling
## Cliff faces on some slopes (question 3223): in patches of the land where
## the cliff noise is high, the rise is cut into ledges CLIFF_STEP metres
## apart with a steep face between them.
const CLIFF_STEP := 8.0
const CLIFF_FROM := 0.05
const CLIFF_TO := 0.3
const CLIFF_FACE := 0.88       # the share of each step that is ledge; the rest is the face
## The start's lowland: no rise within START_R of START (the land the first
## days are spent on, and the smoke test's sites), fading in over START_FADE,
## so ranges come into sight from the start without covering it.
const START := Vector2(300.0, 250.0)
const START_R := 560.0
const START_FADE := 300.0
## Gaps kept round the waters, whose courses and levels are laid out
## before the mountains: the rise fades out over these metres beyond each
## river's, stream's and pond's own valley, so the waters run through broad
## valleys between the mountains instead of gorges.
const RIVER_GAP := 220.0
const STREAM_GAP := 120.0
const POND_GAP := 120.0        # at most: a pond keeps 10 m and three of its radii (ponds lie only where the land doesn't rise)
## What grows up there (question 3222): the tree line, a band below it where
## the trees thin out and shrink, and the bare rock tops (all in metres, with
## a few metres of noise so the lines aren't level).
const TREE_LINE := 140.0 + Basins.LIFT
const TREE_THIN := 30.0
const ROCK_LINE := 182.0 + Basins.LIFT
const LINE_NOISE := 6.0


## The noise the ranges follow, for a world seed (made once per generator
## with its other noises).
static func noise(world_seed: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = world_seed + 113
	n.frequency = FREQ
	n.fractal_octaves = 2
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	return n


## True where the mountains may rise within about 12 m of (x, z) (the noise
## changes by far less than the margin over that distance).
static func may_rise(mount: FastNoiseLite, x: float, z: float) -> bool:
	return mount.get_noise_2d(x, z) > FROM - 0.06


## Metres the mountains add to the ground at (x, z). `large` and `ridge` are
## the generator's own noises (the cliff patches and the crags read them at
## other places, so no other noise is needed).
## The hills' sharp ridges (WorldGenerator.base_height) are calmed under
## the mountains, by up to CALM of them, so the slopes stay walkable.
static func rise(x: float, z: float, mount: FastNoiseLite, large: FastNoiseLite, ridge: FastNoiseLite,
		hills: FastNoiseLite) -> float:
	return rise_face(x, z, mount, large, ridge, hills).x


## `rise` (x) and whether (x, z) is on a cliff face (y 1, else 0): where the
## rise is cut into ledges and the spot is on the steep part between two of
## them (its ground is bare rock).
static func rise_face(x: float, z: float, mount: FastNoiseLite, large: FastNoiseLite, ridge: FastNoiseLite,
		hills: FastNoiseLite) -> Vector2:
	var n := mount.get_noise_2d(x, z)
	var k := smoothstep(FROM, TO, n)
	if k <= 0.0:
		return Vector2.ZERO
	var sc := smoothstep(START_R, START_R + START_FADE, Vector2(x, z).distance_to(START))
	if sc <= 0.0:
		return Vector2.ZERO
	var m := _smooth_rise(x, z, k, n, ridge)
	var face := 0.0
	var c := _cliffs(x, z, k, large)
	if c > 0.0:
		var f := m / CLIFF_STEP
		if c >= 0.5 and f - floorf(f) > CLIFF_FACE:
			face = 1.0
		m = lerpf(m, terrace(m), c)
	var rg := 1.0 - absf(ridge.get_noise_2d(x, z)) * 2.0
	return Vector2((maxf(m, 0.0) - WorldGenerator.hill_mask(x, z, hills) * (rg + 1.0) * HILL_RIDGE * CALM * k) * sc, face if sc >= 0.5 else 0.0)


## The rise before cliffs: RISE at the noise value TO, still climbing above
## it but levelling off toward RISE * (1 + ABOVE), so the highest ground
## keeps its peaks instead of a plateau (and stays under the ceiling).
static func _smooth_rise(x: float, z: float, k: float, n: float, ridge: FastNoiseLite) -> float:
	var e := maxf(0.0, (n - FROM) / (TO - FROM))
	var m := RISE * pow(e, POWER)
	if e > 1.0:
		m = RISE * (1.0 + ABOVE * (1.0 - exp(-POWER * (e - 1.0) / ABOVE)))
	var rg := 1.0 - absf(ridge.get_noise_2d(x * 0.4 + 911.0, z * 0.4 - 377.0)) * 2.0
	return m + rg * CRAG * k * k * k


## 0 to 1: how far the rise at (x, z) is cut into ledges (patches of the
## land, only once the slopes have begun).
static func _cliffs(x: float, z: float, k: float, large: FastNoiseLite) -> float:
	return smoothstep(CLIFF_FROM, CLIFF_TO, large.get_noise_2d(x * 1.3 + 7919.0, z * 1.3 - 3571.0)) * smoothstep(0.15, 0.4, k)


## Ledges CLIFF_STEP apart with a steep face between them.
static func terrace(m: float) -> float:
	var f := m / CLIFF_STEP
	var i := floorf(f)
	return (i + smoothstep(CLIFF_FACE, 1.0, f - i)) * CLIFF_STEP


## The whole ground height with the tops pressed down under the ceiling.
static func soften(h: float) -> float:
	return h if h <= SOFT_FROM else SOFT_FROM + (h - SOFT_FROM) * SOFT_K


## The share of the rise left at distance d from a water whose valley
## reaches `valley`: none in the valley, all of it from `reach` beyond.
static func gap(d: float, valley: float, reach: float) -> float:
	return smoothstep(valley, valley + reach, d)


## How far beyond its own banks a pond of radius r keeps the mountains back.
static func pond_gap(r: float) -> float:
	return minf(POND_GAP, 10.0 + r * 3.0)


## How far a spot the mountains raise by m metres counts as hill country
## (the generator's hill share: conifers, thin soil).
static func hill_share(m: float) -> float:
	return smoothstep(4.0, 40.0, m)


## -1 to 1: moves the tree line and the rock line up and down a little.
static func wobble(detail: FastNoiseLite, x: float, z: float) -> float:
	return clampf(detail.get_noise_2d(x * 3.0 + 1700.0, z * 3.0 - 900.0) * 2.5, -1.0, 1.0)


## Share of the trees that still grow at height y (1 below the thinning
## band, 0 at the tree line and above); `wobble` -1 to 1 moves the line.
static func tree_share(y: float, wobble: float) -> float:
	var line := TREE_LINE + wobble * LINE_NOISE
	return 1.0 - smoothstep(line - TREE_THIN, line, y)


static func above_tree_line(y: float, wobble: float) -> bool:
	return y >= TREE_LINE + wobble * LINE_NOISE


static func bare_rock(y: float, wobble: float) -> bool:
	return y >= ROCK_LINE + wobble * LINE_NOISE
