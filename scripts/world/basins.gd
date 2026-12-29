class_name Basins
extends RefCounted
## Drainage basins (world generation phase 2; Block, question 161: "drainage
## basins after strips", about 2 km across, streams joining rivers that run
## downhill into a lake, in any direction). First draft.
##
## The land is split into CELL-sized basins. Each has a lake at its low point
## and the ground rises gently away from it (`tilt_at`: the lowest of the
## basins' cones around, so ridges form where two basins meet). Rivers rise
## at springs below the ridges and run downhill into the lake; streams join
## the rivers. Each channel is a polyline from its spring to its mouth with a
## water level per point that never rises downstream (`layout`).
##
## The first 1024 m map keeps its strip layout (its two rivers, streams and
## fords, WorldGenerator's analytic river and region streams): it sits in
## basin (0, 0), whose two rivers now rise at springs just north of it (the
## "heads"), cross it as before and run on south into the start basin's lake
## (the "tails"); a river on each side of it joins them south of it. No
## channel of this file comes within its valley of the first map.
##
## The tilt and the lakes are static (from the seed alone), so worker threads
## call them; the channels are laid out on the main thread and cached by the
## generator (WorldGenerator._basin), each basin from the seed alone, so a
## region comes out the same whichever regions were made first.

const CELL := 2048
const ORIGIN := -512             # basin (0, 0) is the 2 km square round the first map
const SLOPE_M := 300.0           # the ground rises a block every this many metres from a lake
const START_SLOPE_M := 640.0     # basin (0, 0): the old tilt (WorldGenerator.RIVER_STEP_OUT) north and south of the first map
## Every height the world is made at stands this far above the world's floor:
## the sea's level, the lakes and the land over them, the rock beds, the tree
## and snow lines. It is the room under the sea for deep water (asked for by
## Kyle, 2026-12-23: "make the open sea way deeper"); a multiple of 16.
const LIFT := 64
const LAKE_BASE := 21 + LIFT            # a lake's level is this plus its cone's height
const REL_LO := -1.0             # a lake's cone height range (the start map's is 0)
const REL_HI := -0.3
const INNER_LO := 0.4            # lakes lie in the middle fifth of their basin
const INNER_HI := 0.6
const FIRST := 1024              # the first map (0 to FIRST in x and z) keeps its strip layout
const FIRST_MARGIN := 48.0       # no channel of a basin within this of the first map
const STEP := 8.0                # metres between a channel's points
const DIVIDE_MARGIN := 0.35      # a spring stays this far (in blocks of tilt) below the ridge
const RIVER_RISE := 64.0         # a river may rise a block every this many metres upstream
const STREAM_RISE := 22.0        # a stream every this many (WorldGenerator.STREAM_RISE)
const SALT := 211
const OUT_GAP := 0.6             # radians: no river radiates this close to a lake's outflow or an inflow
const OUT_CUT := 30.0            # a lake spills over its ridge only where the saddle is at most this above it
const SINK_LEVEL := 16 + LIFT           # a closed lake's level; each lake up its chain a block higher
const SEA_REACH := 12            # basins looked over for the nearest sea, side to side (see sea_steps)
const CHAIN_MAX := 4             # up to this many blocks (longer chains run level at the top)
const FALL_CHANCE := 0.25        # a basin river may get a waterfall (Block: easy to find, not too common)
const FALL_MIN := 3              # a waterfall drops this many blocks or more
const FALL_MAX := 6
const FALL_RUN := 6              # points upstream of it whose banks must stand above the raised water
const OUT_GRID := 60.0           # metres between the points an outflow's course is searched over
const OUT_MARGIN := 520.0        # and how far round the two lakes it may swing
const START_OUT_Z := 140.0        # the start lake's outflow keeps this far south of the first map
const OUT_MID := 90.0             # the ground this near a basin's middle counts as low: its lake or pool is cut in there anyway
const OUT_FREE := 8.0            # ground up to this above the water costs nothing extra to cut
const OUT_HIGH := 3.0            # each block above that makes a metre of course dearer by this
const OUT_HW := 5.0              # an outflow's half width and valley, in the hills
const OUT_VALLEY := 26.0
const OUT_WIDER := [6.0, 4.0, 2.5, 1.0]   # it is this much wider when it runs into the sea, a basin above that, ...
const OUT_FED := 1.0             # and this much when another basin's river feeds it
const LAKE_SHARE := 0.12         # land basins with a lake, besides those with a fen (has_lake)
const MEET_R := 18.0             # the pool where rivers meet in a basin without a lake (at most WorldGenerator.LAKE_MIN)
const BEND_M := 300.0            # a big river bends about every this many metres in the lowlands...
const BEND_AMP := 40.0           # ...this far to each side
const BEND_LOW := 10.0           # full bends where the land stands at most this far above the water,
const BEND_HIGH := 24.0          # none where it stands this far above
const JOIN_NEAR := 160.0         # a river joins its basin's big river this far below the pool or more...
const JOIN_FAR := 700.0          # ...and at most this far
# The sea (asked for by Kyle, 2026-12-23, questions 2450 and 2452; first
# draft): some basins are sea. A sea basin has no lake: a wide lobed sheet of
# salt water at SEA_LEVEL round its low point, joined to the sea basins beside
# it, and the lakes of the basins round it spill into it.
const SEA_LEVEL := 14 + LIFT            # below every lake (SINK_LEVEL)
const SEA_R_LO := 640.0          # a sea basin's water reaches this far from its low point, before the shore's bays
const SEA_R_HI := 940.0
const SEA_LINK_R := 740.0        # the strait joining two sea basins side by side
const SEA_WOBBLE := 140.0        # bays and headlands move the shore at most this far
const SOURCE_DRY := 60.0         # no river or stream rises nearer the shore than this
const SEA_BLEND := 160.0         # how smoothly two sheets of sea join
const SEA_COAST := 160.0         # the land comes down to the shore over this many metres
const SEA_CORNER_R := 900.0      # the open water where four sea basins meet
const BAY_CHANCE := 0.6          # how often a bay runs in where a sea basin lies beside a land one
const BAY_IN := 0.4              # its middle is this share of the way to the land basin's middle...
const BAY_SIDE := 420.0          # ...and up to this far to one side
const BAY_R_LO := 280.0
const BAY_R_HI := 460.0
const SEA_OPEN_R := 1600.0       # and round a sea basin with sea on every side, so the open sea is deep all over
const SEA_WIDE := 5.0            # seas and lands are about this many basins across (the noise's step, see is_sea)
const SEA_FINE := 1.7            # and their coasts bend over about this many
const SEA_CUT := 0.53           # how much of the world is sea: about 35% (Kyle, 2026-12-28)
const SEA_START := 6.0           # within this many basins of the start, the near sea's side is likelier sea
const SEA_START_LAND := 0.15     # and the start itself land
const SEA_START_PULL := 0.9
const SEA_FREE := 1              # no sea within this many basins of the start basin
const SEA_NEAR := 2              # one basin this many from the start is always sea
const SEA_IN := 80.0             # a river ends this far out from the shore
const SEA_FLAT := 24.0           # a river into the sea lies at the sea's level from this far inland of the shore line
const SEA_CLIMB := 2             # and above that climbs a block at most every this many points
# Islands (asked for by Kyle, 2026-12-23: "add islands", so boats have a
# reason later): most sea basins hold several, out in the open sea.
# A mix of sizes (Block, question 3511, 2026-12-24: "we need more larger and
# smaller islands"): about half the sea basins hold one large island, and
# most hold a medium one or two and a few small ones.
const ISLE_R_LO := 30.0          # an island's radius, before its own bays (the smallest; always over ISLET_R_HI)
const ISLE_R_HI := 200.0         # the largest, about 400 m across
const ISLE_SMALL_HI := 50.0      # small islands: ISLE_R_LO to this
const ISLE_MID_LO := 50.0        # medium islands: this to ISLE_MID_HI
const ISLE_MID_HI := 140.0
const ISLE_BIG_LO := 150.0       # large islands: this to ISLE_R_HI
const ISLE_BIG_SHARE := 0.5      # the share of sea basins holding a large island
const ISLE_MIDS := [0.4, 0.8]    # a basin's medium islands: none below the first, one below the second, else two
const ISLE_SMALLS := [0.1, 0.35, 0.7, 0.88]   # its small islands: none, one, two, three, else four
const ISLE_GAP := 40.0           # two islands' shores keep at least this far apart
const ISLE_TRIES := 4            # places tried for each island before it is left out
const ISLE_WOBBLE := 0.35        # its bays and points move its shore by this share of its radius
const ISLE_SHORE := 120.0        # its shore keeps at least this far out from the mainland's
const ISLE_BLEND := 40.0         # how smoothly two islands, or an island and the sea, join
const ISLE_PEAK_LO := 3.0        # an island's top stands this many metres over the sea
const ISLE_PEAK_HI := 16.0
const ISLE_STEEP := 0.12         # and never more than this share of its radius
const ISLE_BEACH := 17.0         # its beach lies level this far in from the shore (the widest a beach gets), before the ground climbs
const ISLE_BEACH_SHARE := 0.3    # or this share of its radius on a small one
# Shoals (asked for by Kyle, 2026-12-23: "shoals on the beach that have smaller
# islands", "shoals beaches as well"): a sandbank running out from the
# mainland's beach, a wade deep, to one to three small sandy islets on it.
const SHOAL_OUT_LO := 45.0       # the first islet's middle stands this far out from the shore
const SHOAL_OUT_HI := 110.0
const ISLET_R_LO := 10.0         # an islet's radius (always under ISLE_R_LO)
const ISLET_R_HI := 28.0
const ISLET_PEAK_LO := 1.0       # its top over the sea, metres
const ISLET_PEAK_HI := 2.5
const SHOAL_BAR_R := 16.0        # the bank's half width along the bar
const SHOAL_RIM := 14.0          # the bank reaches this far round each islet
# Skerries and sea stacks (Kyle, 2026-12-23: "diff sea terrain like the
# shoals"; first draft): clusters of bare rock islets out from the shore on a
# reef a boat must steer round, and tall rock pillars close in. An island's
# w (its peak) says its kind: under SKERRY_W a sandy island, from SKERRY_W a
# skerry (peak w - SKERRY_W), from STACK_W a sea stack (peak w - STACK_W).
const SKERRY_W := 100.0
const STACK_W := 1000.0
const SKERRY_OUT_LO := 90.0      # a cluster's middle stands this far out from the shore
const SKERRY_OUT_HI := 260.0
const SKERRY_SPREAD := 55.0      # its skerries lie within this of its middle
const SKERRY_R_LO := 4.0
const SKERRY_R_HI := 13.0
const SKERRY_PEAK_LO := 1.0
const SKERRY_PEAK_HI := 4.5
const REEF_R := 85.0             # the reef round a cluster
const REEF_DEPTH := 1.0          # its tops lie this far under the sea at most
const STACK_OUT_LO := 18.0       # a stack stands this far out from the shore
const STACK_OUT_HI := 55.0
const STACK_R_LO := 3.0
const STACK_R_HI := 6.0
const STACK_PEAK_LO := 8.0
const STACK_PEAK_HI := 20.0
const LAKE_FLAT := 24.0          # a river into a lake lies at the lake's level from this far outside its shore
const MOUTH_M := 120.0           # a river widens over this far before it ends in the sea
const MOUTH_WIDE := 2.5          # to this many times its width
const SIDES4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

# Channel kinds (as WorldGenerator's ch_kind).
const RIVER := 1
const STREAM := 2


static func cell_min(b: Vector2i) -> Vector2:
	return Vector2(ORIGIN + b.x * CELL, ORIGIN + b.y * CELL)


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x - ORIGIN) / CELL), floori((z - ORIGIN) / CELL))


## Is basin b sea? Never the start basin or one beside it; one basin
## SEA_NEAR from the start always is (so every world has a sea within a few
## kilometres, its direction from the seed); the rest by a chance shared by
## groups of basins, so seas are several basins wide. Static: workers call it.
static func is_sea(b: Vector2i, s: int) -> bool:
	var ring := maxi(absi(b.x), absi(b.y))
	if ring <= SEA_FREE:
		return false
	var near := _near_sea(s)
	if ring == SEA_NEAR and b == near:
		return true
	# Smooth noise over the basins, so seas are wide and joined up.
	var v := _sea_noise(Vector2(b) / SEA_WIDE, 60, s) * 0.62 + _sea_noise(Vector2(b) / SEA_FINE, 61, s) * 0.38
	# Round the start the sea lies on the near sea's side and land on the other.
	var far := Vector2(b).length()
	if far < SEA_START:
		var side := Vector2(b).dot(Vector2(near).normalized()) / SEA_START
		v += (side - SEA_START_LAND) * SEA_START_PULL * (1.0 - far / SEA_START)
	return v > SEA_CUT


## Smooth noise 0 to 1 at p: a random number at each whole point, blended
## between them. Static.
static func _sea_noise(p: Vector2, salt: int, s: int) -> float:
	var x := floori(p.x)
	var z := floori(p.y)
	var u := smoothstep(0.0, 1.0, p.x - x)
	var v := smoothstep(0.0, 1.0, p.y - z)
	return lerpf(lerpf(WorldGenerator.hash3(x, SALT + salt, z, s), WorldGenerator.hash3(x + 1, SALT + salt, z, s), u),
		lerpf(WorldGenerator.hash3(x, SALT + salt, z + 1, s), WorldGenerator.hash3(x + 1, SALT + salt, z + 1, s), u), v)


## The basin SEA_NEAR from the start that is always sea.
static func _near_sea(s: int) -> Vector2i:
	var side := SEA_NEAR * 2
	var k := int(WorldGenerator.hash3(0, SALT + 62, 0, s) * side * 4) % (side * 4)
	var e := k / side
	var i := k % side - SEA_NEAR
	match e:
		0:
			return Vector2i(i, -SEA_NEAR)
		1:
			return Vector2i(SEA_NEAR, i)
		2:
			return Vector2i(-i, SEA_NEAR)
	return Vector2i(-SEA_NEAR, -i)


## The sheets of sea that can reach rect (a chunk column) or lie within
## `reach` of it: Vector4(x, z, radius, 0) for each sea basin near and each
## strait between two side by side, and Vector4(x, z, radius, peak) for each
## island near (`islands_of`; peak above 0 marks an island). Empty far from every sea. Static: a
## worker works these out once per chunk column, for `sea_dist`, handing in
## `known`: each basin's isles_and_shoals, laid beforehand by the main thread
## (WorldGenerator._net_isles), as working them out takes 0.4 ms a basin.
static func seas_for(rect: Rect2, s: int, reach := SEA_COAST, known := {}) -> PackedVector4Array:
	var out := _sheets(rect, s, reach)
	if out.is_empty():
		return out   # (an island never stands clear of the open water round it)
	var mid := rect.get_center()
	var b0 := cell_of(mid.x, mid.y)
	var far := reach + SEA_WOBBLE + SEA_BLEND + rect.size.length() * 0.5
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var b := b0 + Vector2i(dx, dz)
			if not is_sea(b, s):
				continue
			var l := lake(b, s)
			if mid.distance_to(Vector2(l.x, l.y)) >= CELL * 0.75 + far:   # (as far out as _shore_on finds a shore)
				continue
			var list: PackedVector4Array = known[b] if known.has(b) else isles_and_shoals(b, s)
			for c in list:
				if mid.distance_to(Vector2(c.x, c.y)) < c.z * (1.0 + ISLE_WOBBLE) + far:
					out.append(c)
	return out


## Everything that rises from sea basin b's bed: its islands, shoals and
## skerries, in that order, then its fishing bank and lagoons (SeaPlaces); none
## for a basin of land. Static.
static func isles_and_shoals(b: Vector2i, s: int) -> PackedVector4Array:
	return islands_of(b, s) + shoals_of(b, s) + skerries_of(b, s) + SeaPlaces.places_of(b, s)


## The open water alone near rect, as in `seas_for`: each sea basin's sheet,
## the strait between two side by side, and the middle where four meet. Static.
static func _sheets(rect: Rect2, s: int, reach := SEA_COAST) -> PackedVector4Array:
	var out := PackedVector4Array()
	var mid := rect.get_center()
	var b0 := cell_of(mid.x, mid.y)
	var far := reach + SEA_WOBBLE + SEA_BLEND + rect.size.length() * 0.5
	var at: Array[Vector4] = []   # the middle and sheet of each of the nine basins round, w 1 for a sea
	var any := false
	for i in 9:
		@warning_ignore("integer_division")
		var b := b0 + Vector2i(i % 3 - 1, i / 3 - 1)
		var l := lake(b, s)
		if not is_sea(b, s):
			at.append(Vector4(l.x, l.y, 0.0, 0.0))
			continue
		any = true
		at.append(Vector4(l.x, l.y, l.z, 1.0))
		if mid.distance_to(Vector2(l.x, l.y)) < l.z + far:
			out.append(Vector4(l.x, l.y, l.z, 0.0))
	if not any:
		return out
	for i in 9:
		if at[i].w > 0.0 and mid.distance_to(Vector2(at[i].x, at[i].y)) < SEA_OPEN_R + far:
			@warning_ignore("integer_division")
			var b := b0 + Vector2i(i % 3 - 1, i / 3 - 1)
			var open := true
			for k in 9:
				@warning_ignore("integer_division")
				var nb := b + Vector2i(k % 3 - 1, k / 3 - 1)
				if k != 4 and not is_sea(nb, s):
					open = false
					break
			if open:
				out.append(Vector4(at[i].x, at[i].y, SEA_OPEN_R, 0.0))
	for i in 9:
		var c := Vector2(at[i].x, at[i].y)
		@warning_ignore("integer_division")
		var b := b0 + Vector2i(i % 3 - 1, i / 3 - 1)
		for j in [i + 1 if i % 3 < 2 else -1, i + 3 if i < 6 else -1]:
			if j < 0 or (at[i].w == 0.0 and at[j].w == 0.0):
				continue
			var c2 := Vector2(at[j].x, at[j].y)
			if at[i].w > 0.0 and at[j].w > 0.0:
				_put_sheet(out, (c + c2) * 0.5, SEA_LINK_R, mid, far)
				continue
			# Sea beside land: often a bay runs in, so the coast isn't straight.
			var salt := SALT + (66 if j == i + 1 else 70)
			if WorldGenerator.hash3(b.x, salt, b.y, s) < BAY_CHANCE:
				var way := (c2 - c) if at[i].w > 0.0 else (c - c2)
				var from := c if at[i].w > 0.0 else c2
				_put_sheet(out, from + way * BAY_IN + Vector2(-way.y, way.x).normalized() * (WorldGenerator.hash3(b.x, salt + 1, b.y, s) - 0.5) * 2.0 * BAY_SIDE,
					lerpf(BAY_R_LO, BAY_R_HI, WorldGenerator.hash3(b.x, salt + 2, b.y, s)), mid, far)
		if i % 3 == 2 or i > 5:
			continue
		# The middle of four basins: open water with three or four of them sea.
		var sum := Vector2.ZERO
		var wet := 0
		for j in [i, i + 1, i + 3, i + 4]:
			if at[j].w > 0.0:
				sum += Vector2(at[j].x, at[j].y)
				wet += 1
		if wet >= 3:
			_put_sheet(out, sum / wet, SEA_CORNER_R if wet == 4 else SEA_LINK_R, mid, far)
	return out


static func _put_sheet(out: PackedVector4Array, c: Vector2, r: float, mid: Vector2, far: float) -> void:
	if mid.distance_to(c) < r + far:
		out.append(Vector4(c.x, c.y, r, 0.0))


## Metres from (x, z) to the sea's shore, below 0 out at sea, from the
## sheets `seas_for` gave (INF with none). The shore winds in bays and
## headlands (a wobble from the place and the seed alone); islands rise out
## of it unless with_isles is false (the mainland's shore alone). Static.
static func sea_dist(seas: PackedVector4Array, x: float, z: float, s: int, with_isles := true) -> float:
	if seas.is_empty():
		return INF
	var best := INF
	var isles := false
	for c in seas:
		if c.w != 0.0:
			isles = isles or c.w > 0.0   # (a shoal's bank, w below 0, is no sheet)
			continue
		var d := Vector2(x, z).distance_to(Vector2(c.x, c.y)) - c.z
		if d <= best - SEA_BLEND:
			best = d
		elif d < best + SEA_BLEND:   # (a sheet further off than that changes nothing)
			# A smooth minimum, so two sheets join in a rounded strait.
			var h := clampf(0.5 + 0.5 * (best - d) / SEA_BLEND, 0.0, 1.0)
			best = lerpf(best, d, h) - SEA_BLEND * h * (1.0 - h)
	var p1 := float(s % 628) * 0.01
	var p2 := float((s / 7) % 628) * 0.01
	var wob := 0.5 * sin(x * 0.0073 + 2.0 * sin(z * 0.0031 + p1)) + 0.36 * sin(z * 0.0091 + 2.0 * sin(x * 0.0043 + p2)) \
		+ 0.14 * sin((x + z) * 0.027 + p1 + p2)
	best += wob * SEA_WOBBLE
	if not isles or not with_isles:
		return best
	# Islands: land rising out of the sea, joined to it by a smooth maximum.
	for c in seas:
		if c.w <= 0.0:
			continue
		# (a skerry or stack joins the sea sharply: no beach of its own)
		var k := ISLE_BLEND if c.w < SKERRY_W else minf(ISLE_BLEND, c.z * 0.3)
		if c.z * (1.0 + ISLE_WOBBLE) - Vector2(x, z).distance_to(Vector2(c.x, c.y)) <= best - k:
			continue   # too far off to change anything, whatever its shore's bays
		var d := isle_inside(c, x, z)
		var h := clampf(0.5 + 0.5 * (d - best) / k, 0.0, 1.0)
		best = lerpf(best, d, h) + k * h * (1.0 - h)
	return best


## A basin's islands, shoals and skerries come from the seed alone but take
## 4 to 20 microseconds each to work out, and `seas_for` asks for them on
## every call, so `Sea.at` and every system asking about the sea paid for
## them each time (Kyle's all-pull-requests save, 2026-12-25: 0.2 to 0.3 ms a
## call). The main thread keeps what it worked out per basin and seed, in
## `Engine` metadata (static vars can be re-initialised); worker threads
## (the generator, the mesher) work them out afresh, since a Dictionary must
## not grow while other threads read it. The answers are the same either way.
const MEMO_MAX := 4096


static func _memo_get(kind: String, b: Vector2i, s: int) -> Variant:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not Engine.has_meta("basins_memo"):
		return null
	var m: Dictionary = Engine.get_meta("basins_memo")
	if int(m.get("seed", 0)) != s:
		return null
	var k: Dictionary = m.get(kind, {})
	return k.get(b, null)


static func _memo_put(kind: String, b: Vector2i, s: int, v: PackedVector4Array) -> PackedVector4Array:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return v
	var m: Dictionary = Engine.get_meta("basins_memo") if Engine.has_meta("basins_memo") else {}
	if int(m.get("seed", 0)) != s or int(m.get("n", 0)) > MEMO_MAX:
		m = {"seed": s, "n": 0}
		Engine.set_meta("basins_memo", m)
	if not m.has(kind):
		m[kind] = {}
	(m[kind] as Dictionary)[b] = v
	m["n"] = int(m.get("n", 0)) + 1
	return v


## The islands of sea basin b: Vector4(x, z, radius, peak) each, from the
## seed alone. A large one in about half the basins, then none to two medium
## and none to four small (Block, question 3511), largest first, each set
## well inside the basin's sheet of sea, so its shore stays ISLE_SHORE out
## from the mainland's (the shore's bays never take it nearer than its sheet
## less SEA_WOBBLE), and ISLE_GAP from every other island's; one with no room
## left after ISLE_TRIES places is left out. Static.
static func islands_of(b: Vector2i, s: int) -> PackedVector4Array:
	var got = _memo_get("isles", b, s)
	if got != null:
		return got
	return _memo_put("isles", b, s, _islands_of(b, s))


static func _islands_of(b: Vector2i, s: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	if not is_sea(b, s):
		return out
	var l := lake(b, s)
	# The sizes first: [low, high] radius bands, largest first.
	var bands: Array[Vector2] = []
	if WorldGenerator.hash3(b.x, SALT + 200, b.y, s) < ISLE_BIG_SHARE:
		bands.append(Vector2(ISLE_BIG_LO, ISLE_R_HI))
	var hm := WorldGenerator.hash3(b.x, SALT + 201, b.y, s)
	for k in ISLE_MIDS.size():
		if hm >= float(ISLE_MIDS[k]):
			bands.append(Vector2(ISLE_MID_LO, ISLE_MID_HI))
	var hs := WorldGenerator.hash3(b.x, SALT + 202, b.y, s)
	for k in ISLE_SMALLS.size():
		if hs >= float(ISLE_SMALLS[k]):
			bands.append(Vector2(ISLE_R_LO, ISLE_SMALL_HI))
	for i in bands.size():
		var salt := SALT + 210 + i * 8
		var r := lerpf(bands[i].x, bands[i].y, WorldGenerator.hash3(b.x, salt, b.y, s))
		var reach := r * (1.0 + ISLE_WOBBLE)
		var room := l.z - SEA_WOBBLE - reach - ISLE_SHORE
		if room <= 0.0:
			continue
		var peak := minf(lerpf(ISLE_PEAK_LO, ISLE_PEAK_HI, WorldGenerator.hash3(b.x, salt + 1, b.y, s)), maxf(ISLE_PEAK_LO, r * ISLE_STEEP))
		for tr in ISLE_TRIES:
			var a := WorldGenerator.hash3(b.x, salt + 2 + tr * 2, b.y, s) * TAU
			var d := sqrt(WorldGenerator.hash3(b.x, salt + 3 + tr * 2, b.y, s)) * room
			var p := Vector2(l.x + cos(a) * d, l.y + sin(a) * d)
			var clear := true
			for o in out:
				if p.distance_to(Vector2(o.x, o.y)) < reach + o.z * (1.0 + ISLE_WOBBLE) + ISLE_GAP:
					clear = false
					break
			if clear:
				out.append(Vector4(p.x, p.y, r, peak))
				break
	return out


## The shoals off sea basin b's beaches, from the seed alone: each a run of
## bank discs Vector4(x, z, radius, -1) from the mainland's shore out to its
## islets, and the islets themselves as small islands Vector4(x, z, radius,
## peak), radius under ISLE_R_LO. None to three a basin, each on a stretch of
## shore no other sheet of sea comes near. Static.
static func shoals_of(b: Vector2i, s: int) -> PackedVector4Array:
	var got = _memo_get("shoals", b, s)
	if got != null:
		return got
	return _memo_put("shoals", b, s, _shoals_of(b, s))


static func _shoals_of(b: Vector2i, s: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	if not is_sea(b, s):
		return out
	var l := lake(b, s)
	var land := _land_sides(b, s)
	if land.is_empty():
		return out
	var sheets := _sheets(Rect2(cell_min(b), Vector2(CELL, CELL)), s)
	var at_side := 0
	var hn := WorldGenerator.hash3(b.x, SALT + 90, b.y, s)
	var n := 0 if hn < 0.15 else (1 if hn < 0.5 else (2 if hn < 0.8 else 3))
	for i in n:
		var dir := Vector2.ZERO
		var shore := Vector2(INF, INF)
		while shore.x == INF and at_side < land.size():   # the next side with a shore of its own
			var a := land[at_side] - WorldGenerator.hash3(b.x, SALT + 91 + i * 5, b.y, s) * 0.35
			dir = Vector2(cos(a), sin(a))
			shore = _shore_on(l, dir, s, sheets)
			at_side += 1
		if shore.x == INF:
			continue
		var hs := [WorldGenerator.hash3(b.x, SALT + 92 + i * 5, b.y, s), WorldGenerator.hash3(b.x, SALT + 93 + i * 5, b.y, s),
			WorldGenerator.hash3(b.x, SALT + 94 + i * 5, b.y, s), WorldGenerator.hash3(b.x, SALT + 95 + i * 5, b.y, s)]
		var r := lerpf(ISLET_R_LO, ISLET_R_HI, float(hs[0]))
		var out_m := lerpf(SHOAL_OUT_LO, SHOAL_OUT_HI, float(hs[1])) + r
		var side := Vector2(-dir.y, dir.x)
		var lean := (float(hs[2]) - 0.5) * 0.8   # the bar runs out at a slant
		var tip := shore - (dir + side * lean).normalized() * out_m
		var isles := [Vector4(tip.x, tip.y, r, lerpf(ISLET_PEAK_LO, ISLET_PEAK_HI, float(hs[3])))]
		# One or two smaller islets further along the bank.
		var more := int(float(hs[2]) * 7.0) % 3
		var at := tip
		for j in more:
			var hj := WorldGenerator.hash3(b.x + j, SALT + 96 + i * 5, b.y, s)
			var rj := lerpf(ISLET_R_LO, r, hj)
			var step := (side * (1.0 if j == 0 else -1.0) * 0.9 - dir * 0.45).normalized()
			at = (tip if j == 1 else at) + step * (r + rj + 18.0 + hj * 20.0)
			isles.append(Vector4(at.x, at.y, rj, lerpf(ISLET_PEAK_LO, ISLET_PEAK_HI, hj) * 0.8))
		# The bank: discs from the beach out to the first islet, and round each.
		# It winds a little, broad by the beach and narrower out to the islet.
		var from := shore + dir * 30.0
		var steps := ceili(from.distance_to(tip) / (SHOAL_BAR_R * 0.6))
		var ph := float(hs[1]) * TAU
		for k in steps + 1:
			var f := float(k) / float(maxi(1, steps))
			var q := from.lerp(tip, f) + side * sin(f * PI) * sin(f * 5.0 + ph) * SHOAL_BAR_R * 1.2
			var br := SHOAL_BAR_R * lerpf(1.5, 0.8, f) * (0.8 + 0.4 * absf(sin(f * 9.0 + ph * 2.0)))
			out.append(Vector4(q.x, q.y, br, -1.0))
		for isle in isles:
			out.append(Vector4(isle.x, isle.y, isle.z + SHOAL_RIM, -1.0))
		for k in isles.size() - 1:
			var m := (Vector2(isles[k].x, isles[k].y) + Vector2(isles[k + 1].x, isles[k + 1].y)) * 0.5
			out.append(Vector4(m.x, m.y, SHOAL_BAR_R, -1.0))
		for isle in isles:
			out.append(isle)
	return out


## The bearings from sea basin b's middle toward the land basins round it
## (none out in the open sea), in an order from the seed. Static.
static func _land_sides(b: Vector2i, s: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var l := lake(b, s)
	var from := int(WorldGenerator.hash3(b.x, SALT + 74, b.y, s) * 8.0)
	for i in 8:
		var k := (from + i * 3) % 8
		@warning_ignore("integer_division")
		var nb := b + (Vector2i(k % 3 - 1, k / 3 - 1) if k < 4 else Vector2i((k + 1) % 3 - 1, (k + 1) / 3 - 1))
		if not is_sea(nb, s):
			var c := lake(nb, s)
			out.append(Vector2(c.x - l.x, c.y - l.y).angle())
	return out


## The point of the mainland's shore on bearing dir out from sea basin b's
## middle, or INF where the sea runs on past the basin that way (or another
## basin's middle lies nearer, whose shore it is). `sheets`: the open water round it, `_sheets`.
## Static.
static func _shore_on(l: Vector4, dir: Vector2, s: int, sheets: PackedVector4Array) -> Vector2:
	var c := Vector2(l.x, l.y)
	var t := l.z * 0.7
	for k in 10:
		var q := c + dir * t
		var d := sea_dist(sheets, q.x, q.y, s)
		if absf(d) < 2.0:
			for o in sheets:
				if o.z != SEA_OPEN_R and q.distance_to(Vector2(o.x, o.y)) < t - CELL * 0.35:
					return Vector2(INF, INF)
			return q
		t += -d * 0.9
		if t > CELL * 0.75 or t < 0.0:
			break
	return Vector2(INF, INF)


## The skerries and sea stacks of sea basin b, from the seed alone: none to
## two clusters of skerries, each on its reef (a disc Vector4(x, z, radius,
## -2)), and none to three stacks close in, all as islands whose w says
## their kind (SKERRY_W, STACK_W). Kept off the shoals' bearings. Static.
static func skerries_of(b: Vector2i, s: int) -> PackedVector4Array:
	var got = _memo_get("skerries", b, s)
	if got != null:
		return got
	return _memo_put("skerries", b, s, _skerries_of(b, s))


static func _skerries_of(b: Vector2i, s: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	if not is_sea(b, s):
		return out
	var l := lake(b, s)
	var land := _land_sides(b, s)
	if land.is_empty():
		return out
	var sheets := _sheets(Rect2(cell_min(b), Vector2(CELL, CELL)), s)
	var at_side := 0
	var hn := WorldGenerator.hash3(b.x, SALT + 110, b.y, s)
	var n := 0 if hn < 0.3 else (1 if hn < 0.8 else 2)
	for i in n:
		# To the other side of the land's bearing than the shoals (shoals_of).
		var dir := Vector2.ZERO
		var shore := Vector2(INF, INF)
		while shore.x == INF and at_side < land.size():
			var a := land[land.size() - 1 - at_side] + 0.15 + WorldGenerator.hash3(b.x, SALT + 111 + i * 3, b.y, s) * 0.3
			dir = Vector2(cos(a), sin(a))
			shore = _shore_on(l, dir, s, sheets)
			at_side += 1
		if shore.x == INF:
			continue
		var mid := shore - dir * lerpf(SKERRY_OUT_LO, SKERRY_OUT_HI, WorldGenerator.hash3(b.x, SALT + 112 + i * 3, b.y, s))
		out.append(Vector4(mid.x, mid.y, REEF_R, -2.0))
		var m := 3 + int(WorldGenerator.hash3(b.x, SALT + 113 + i * 3, b.y, s) * 6.0)
		for j in m:
			var h1 := WorldGenerator.hash3(b.x + j * 13, SALT + 114 + i, b.y, s)
			var h2 := WorldGenerator.hash3(b.x + j * 13, SALT + 115 + i, b.y, s)
			var h3 := WorldGenerator.hash3(b.x + j * 13, SALT + 116 + i, b.y, s)
			var p := mid + Vector2(cos(h1 * TAU), sin(h1 * TAU)) * sqrt(h2) * SKERRY_SPREAD
			var r := lerpf(SKERRY_R_LO, SKERRY_R_HI, h3 * h3)
			out.append(Vector4(p.x, p.y, r, SKERRY_W + lerpf(SKERRY_PEAK_LO, SKERRY_PEAK_HI, h2)))
	var hk := WorldGenerator.hash3(b.x, SALT + 120, b.y, s)
	var k := 0 if hk < 0.45 else (1 if hk < 0.8 else (2 if hk < 0.95 else 3))
	for i in k:
		var ha := WorldGenerator.hash3(b.x, SALT + 121 + i * 3, b.y, s) * land.size()
		var a := land[int(ha) % land.size()] + (fposmod(ha, 1.0) - 0.5) * 1.1
		var dir := Vector2(cos(a), sin(a))
		var shore := _shore_on(l, dir, s, sheets)
		if shore.x == INF:
			continue
		var h2 := WorldGenerator.hash3(b.x, SALT + 122 + i * 3, b.y, s)
		var h3 := WorldGenerator.hash3(b.x, SALT + 123 + i * 3, b.y, s)
		var r := lerpf(STACK_R_LO, STACK_R_HI, h3)
		var p := shore - dir * (lerpf(STACK_OUT_LO, STACK_OUT_HI, h2) + r)
		out.append(Vector4(p.x, p.y, r, STACK_W + lerpf(STACK_PEAK_LO, STACK_PEAK_HI, h2 * h3)))
	return out


## `seas` without the shoals' banks, the reefs and the SeaPlaces (w below 0), which have no
## part in where the shore lies: what sea_dist, isle_rise and rocky_isle need.
static func without_banks(seas: PackedVector4Array) -> PackedVector4Array:
	var out := PackedVector4Array()
	for c in seas:
		if c.w >= 0.0:
			out.append(c)
	return out


## Is (x, z) on bare rock out at sea: a skerry or a sea stack, a little past
## its shore too (no beach round them). Static.
static func rocky_isle(seas: PackedVector4Array, x: float, z: float) -> bool:
	for c in seas:
		if c.w >= SKERRY_W and Vector2(x, z).distance_to(Vector2(c.x, c.y)) < c.z * (1.0 + ISLE_WOBBLE) + 6.0 and isle_inside(c, x, z) > -6.0:
			return true
	return false


## How much a reef lifts the sea bed at (x, z), 0 to 1 (full: REEF_DEPTH
## under the sea), patchy, from the reefs in seas (`skerries_of`). Static.
static func reef_lift(seas: PackedVector4Array, x: float, z: float) -> float:
	var lift := 0.0
	for c in seas:
		if c.w > -1.5 or c.w < -2.5:
			continue
		var d := c.z - Vector2(x, z).distance_to(Vector2(c.x, c.y))
		if d > 0.0:
			var patch := 0.5 + 0.5 * sin(x * 0.21 + 2.0 * sin(z * 0.17)) * sin(z * 0.23 + 1.5 * sin(x * 0.13))
			lift = maxf(lift, smoothstep(0.0, c.z * 0.6, d) * smoothstep(0.35, 0.75, patch))
	return lift


## How much a shoal's bank lifts the sea bed at (x, z), 0 to 1 (full: a wade
## deep), from the banks in seas (`shoals_of`). Static.
static func shoal_lift(seas: PackedVector4Array, x: float, z: float) -> float:
	var lift := 0.0
	for c in seas:
		if c.w >= 0.0 or c.w < -1.5:
			continue
		var d := c.z - Vector2(x, z).distance_to(Vector2(c.x, c.y))
		if d > 0.0:
			lift = maxf(lift, smoothstep(0.0, c.z * 0.5, d))
	return lift


## Metres inside island c's shore at (x, z), below 0 out at sea: its radius
## less the distance to its middle, with bays and points round it. Static.
static func isle_inside(c: Vector4, x: float, z: float) -> float:
	var dx := x - c.x
	var dz := z - c.y
	var th := atan2(dz, dx)
	var p := fmod(absf(c.x) * 0.37 + absf(c.y) * 0.11, TAU)
	var wob := 0.45 * sin(3.0 * th + p) + 0.3 * sin(5.0 * th + 2.0 * p) + 0.25 * sin(x * 0.043 + 1.7 * sin(z * 0.031 + p))
	return c.z * (1.0 + ISLE_WOBBLE * wob) - sqrt(dx * dx + dz * dz)


## The island (x, z) stands on, from the islands in seas: Vector4(x, z,
## radius, peak), or Vector4.ZERO off every island. Static.
static func island_at(seas: PackedVector4Array, x: float, z: float) -> Vector4:
	var best := Vector4.ZERO
	var most := 0.0
	for c in seas:
		if c.w <= 0.0 or Vector2(x, z).distance_to(Vector2(c.x, c.y)) >= c.z * (1.0 + ISLE_WOBBLE):
			continue
		var d := isle_inside(c, x, z)
		if d > most:
			most = d
			best = c
	return best


## How far an island's ground rises over the sea at (x, z), from the islands
## in seas (`seas_for`); below 0 off every island. Its beach lies level, as
## the mainland's does (Kyle, 2026-12-23: half-block steps up a sloping beach
## threw zigzag bands of shadow at low sun), and behind it the ground climbs
## to the island's peak, lumpy, never steeper than its size allows. Static.
static func isle_rise(seas: PackedVector4Array, x: float, z: float) -> float:
	var top := -1.0
	for c in seas:
		if c.w <= 0.0 or Vector2(x, z).distance_to(Vector2(c.x, c.y)) >= c.z * (1.0 + ISLE_WOBBLE):
			continue
		var d := isle_inside(c, x, z)
		if d <= 0.0:
			continue
		if c.w >= STACK_W:
			# A sea stack: sheer sides, a ragged top.
			top = maxf(top, (c.w - STACK_W) * smoothstep(0.0, minf(1.5, c.z * 0.3), d) * (0.9 + 0.1 * sin(x * 0.9 + z * 0.7)))
			continue
		if c.w >= SKERRY_W:
			# A skerry: rock humps, steep from the water.
			top = maxf(top, (c.w - SKERRY_W) * smoothstep(0.0, c.z * 0.45, d) * (0.7 + 0.3 * sin(x * 0.31 + 2.0 * sin(z * 0.27))))
			continue
		var t := smoothstep(minf(ISLE_BEACH, c.z * ISLE_BEACH_SHARE), c.z * 0.85, d)
		var lump := 0.75 + 0.25 * sin(x * 0.067 + 2.0 * sin(z * 0.051)) + 0.15 * sin(z * 0.11 + x * 0.023)
		top = maxf(top, c.w * t * lump)
	return top


## `sea_dist` for one place (main thread, layouts and tests).
static func sea_dist_at(x: float, z: float, s: int, with_isles := true) -> float:
	return sea_dist(seas_at(x, z, s), x, z, s, with_isles)


## `seas_for` for the chunk column (16 by 16 blocks) that holds (x, z), as
## the generator asks for it. The main thread keeps each column's answer
## (`_memo_put`): working the sheets out again for every place asked about
## was most of the cost of `Sea.at`, `Sea.shore_dist` and the tide's
## `Sea.surface_shift`, which fish, floating things, the storm surge and
## the snow ask many times a frame out at sea (Kyle, 2026-12-28: "running
## very slow in the ocean"). Static.
static func seas_at(x: float, z: float, s: int) -> PackedVector4Array:
	var cc := Vector2i(floori(x) >> 4, floori(z) >> 4)
	var got = _memo_get("near", cc, s)
	if got != null:
		return got
	return _memo_put("near", cc, s, seas_for(Rect2(cc.x * 16.0, cc.y * 16.0, 16.0, 16.0), s))


## The lake of basin b: Vector4(x, z, radius, cone height at its centre).
## A sea basin's is its sheet of sea (radius before the shore's bays).
static func lake(b: Vector2i, s: int) -> Vector4:
	var h1 := WorldGenerator.hash3(b.x, SALT, b.y, s)
	var h2 := WorldGenerator.hash3(b.x, SALT + 1, b.y, s)
	var h3 := WorldGenerator.hash3(b.x, SALT + 2, b.y, s)
	if b == Vector2i.ZERO:
		# South of the first map, between its two rivers.
		var lx := 556.0 + (h1 - 0.5) * 80.0
		var lz := 1300.0 + (h2 - 0.5) * 80.0
		return Vector4(lx, lz, 66.0 + h3 * 14.0, start_cone(lx, lz, lz))
	var m := cell_min(b)
	var h4 := WorldGenerator.hash3(b.x, SALT + 3, b.y, s)
	if is_sea(b, s):
		return Vector4(m.x + CELL * lerpf(INNER_LO, INNER_HI, h1), m.y + CELL * lerpf(INNER_LO, INNER_HI, h2),
			lerpf(SEA_R_LO, SEA_R_HI, h3), lerpf(REL_LO, REL_HI, h4))
	return Vector4(m.x + CELL * lerpf(INNER_LO, INNER_HI, h1), m.y + CELL * lerpf(INNER_LO, INNER_HI, h2),
		60.0 + h3 * 50.0 if has_lake(b, s) else MEET_R, lerpf(REL_LO, REL_HI, h4))


## Does land basin b hold a lake? In the others the rivers meet in a pool
## MEET_R wide and run on, so a river goes a long way between lakes (Kyle,
## 2026-12-28: "rivers longer", "like real like rivers"). Every lake with a
## fen stays. A closed basin gets its lake back (`lake_of`). Static.
static func has_lake(b: Vector2i, s: int) -> bool:
	if WorldGenerator.hash3(b.x, SALT + 64, b.y, s) < LAKE_SHARE:
		return true
	return WorldGenerator.hash3(b.x, Fens.SALT, b.y, s) <= (Fens.CHANCE_NORTH if b.y < 0 else Fens.CHANCE_SOUTH)


## `lake`, with the closed basins' lakes at their full size: water with no
## way out stands in one (main thread: it follows the outflows).
static func lake_of(gen: WorldGenerator, b: Vector2i) -> Vector4:
	var l := lake(b, gen.seed)
	if l.z <= MEET_R and spills_to(gen, b) == b:
		l.z = 60.0 + WorldGenerator.hash3(b.x, SALT + 2, b.y, gen.seed) * 50.0
	return l


## Basin (0, 0)'s cone: 0 over the first map, rising north of it and falling
## south of it to the lake's row as the old tilt did, rising again past the
## lake and to the west and east.
static func start_cone(x: float, z: float, lz: float) -> float:
	return _ty(z, lz) + _ex(x) / SLOPE_M


static func _ty(z: float, lz: float) -> float:
	if z < 0.0:
		return -z / START_SLOPE_M
	if z <= FIRST:
		return 0.0
	if z <= lz:
		return -(z - FIRST) / START_SLOPE_M
	return -(lz - FIRST) / START_SLOPE_M + (z - lz) / SLOPE_M


static func _ex(x: float) -> float:
	return maxf(0.0, maxf(-x, x - FIRST))


## Basin b's cone: Vector4(lake x, lake z, height, 1 for basin (0, 0)).
static func cone_of(b: Vector2i, s: int) -> Vector4:
	var l := lake(b, s)
	return Vector4(l.x, l.y, l.w, 1.0 if b == Vector2i.ZERO else 0.0)


static func cone(c: Vector4, x: float, z: float) -> float:
	if c.w > 0.5:
		return start_cone(x, z, c.y)
	return c.z + Vector2(x, z).distance_to(Vector2(c.x, c.y)) / SLOPE_M


## How far the land (and the rock beds) are raised at (x, z), in blocks: 0
## over the first map. Static: workers call it.
static func tilt_at(x: float, z: float, s: int) -> float:
	var b := cell_of(x, z)
	var best := cone(cone_of(b, s), x, z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			var nb := b + Vector2i(dx, dz)
			if nb != Vector2i.ZERO and _lower_bound(nb, x, z) >= best:
				continue
			best = minf(best, cone(cone_of(nb, s), x, z))
	return best


## The lowest a generic basin nb's cone can be at (x, z), without hashing.
static func _lower_bound(nb: Vector2i, x: float, z: float) -> float:
	var m := cell_min(nb)
	var lo := m + Vector2(CELL * INNER_LO, CELL * INNER_LO)
	var hi := m + Vector2(CELL * INNER_HI, CELL * INNER_HI)
	var dx := maxf(0.0, maxf(lo.x - x, x - hi.x))
	var dz := maxf(0.0, maxf(lo.y - z, z - hi.y))
	return REL_LO + sqrt(dx * dx + dz * dz) / SLOPE_M


## The cones that can be the lowest anywhere in rect (a chunk column), for
## `tilt_from` (a worker works these out once per chunk column).
static func cones_for(rect: Rect2, s: int) -> PackedVector4Array:
	var b0 := cell_of(rect.position.x, rect.position.y)
	var b1 := cell_of(rect.end.x, rect.end.y)
	var all := PackedVector4Array()
	var lows := PackedFloat32Array()
	var cap := INF
	for bz in range(b0.y - 1, b1.y + 2):
		for bx in range(b0.x - 1, b1.x + 2):
			var c := cone_of(Vector2i(bx, bz), s)
			var mm := _min_max(c, rect)
			all.append(c)
			lows.append(mm.x)
			cap = minf(cap, mm.y)
	var out := PackedVector4Array()
	for i in all.size():
		if lows[i] <= cap + 0.001:
			out.append(all[i])
	return out


## The lowest and highest cone c gets over rect.
static func _min_max(c: Vector4, rect: Rect2) -> Vector2:
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	if c.w > 0.5:
		# Separable: the north-south part falls to the lake's row then rises,
		# the east-west part is 0 over the first map and rises either side.
		var ty_min := _ty(clampf(c.y, z0, z1), c.y)
		var ty_max := maxf(_ty(z0, c.y), _ty(z1, c.y))
		var ex_min := 0.0 if x1 >= 0.0 and x0 <= FIRST else minf(_ex(x0), _ex(x1))
		var ex_max := maxf(_ex(x0), _ex(x1))
		return Vector2(ty_min + ex_min / SLOPE_M, ty_max + ex_max / SLOPE_M)
	var near := Vector2(clampf(c.x, x0, x1), clampf(c.y, z0, z1))
	var far := 0.0
	for p in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		far = maxf(far, (p as Vector2).distance_to(Vector2(c.x, c.y)))
	return Vector2(c.z + near.distance_to(Vector2(c.x, c.y)) / SLOPE_M, c.z + far / SLOPE_M)


static func tilt_from(cones: PackedVector4Array, x: float, z: float) -> float:
	var best := INF
	for c in cones:
		best = minf(best, cone(c, x, z))
	return best


## The basin whose cone is lowest at (x, z) and by how much: Vector3(bx, bz,
## margin to the next lowest, in blocks of tilt).
static func owner_at(x: float, z: float, s: int) -> Vector3:
	var b := cell_of(x, z)
	var best := INF
	var second := INF
	var who := b
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nb := b + Vector2i(dx, dz)
			var v := cone(cone_of(nb, s), x, z)
			if v < best:
				second = best
				best = v
				who = nb
			elif v < second:
				second = v
	return Vector3(who.x, who.y, second - best)


## A lake's level from where it sits in its chain of spilling lakes (Block
## chose lakes stepping down so outflows fall): a closed lake at SINK_LEVEL,
## each lake spilling into it a block higher, up to CHAIN_MAX blocks (main
## thread: it follows the outflows). The start lake keeps its own level.
static func level_of(gen: WorldGenerator, b: Vector2i) -> int:
	var s := gen.seed
	if b == Vector2i.ZERO:
		return lake_level(b, s)
	if is_sea(b, s):
		return SEA_LEVEL
	var h := 0
	var c := b
	for i in CHAIN_MAX:
		var nb := spills_to(gen, c)
		if nb == c:
			break
		h += 1
		c = nb
		if is_sea(c, s):
			# A chain that ends in the sea: its last lake two blocks above it.
			return SEA_LEVEL + 1 + h
	return SINK_LEVEL + h


## The basin b's lake spills into, among its lower neighbours (see `drains`)
## that a way over the ridge leads to: the lowest whose own chain of lakes
## reaches the sea, else the lowest. b itself for a closed lake, when every
## way is too high (main thread; cached per seed). The start lake keeps its
## own level, so it spills only where the next lake stands no higher and leads
## to the sea (Kyle, with Block's agreement, 2026-12-28), else it stays closed.
static func spills_to(gen: WorldGenerator, b: Vector2i) -> Vector2i:
	var cache := _drain_cache(gen, "basin_spills")
	if cache.has(b):
		return cache[b]
	var to := b
	for nb in drains(b, gen.seed):
		if outflow_path(gen, b, nb).is_empty():
			continue
		if reaches_sea(gen, nb) and (b != Vector2i.ZERO or level_of(gen, nb) <= lake_level(b, gen.seed)):
			to = nb
			break
		if to == b and b != Vector2i.ZERO:
			to = nb
	cache[b] = to
	return to


## Does the water of basin b run on, from lake to lake, to the sea?
static func reaches_sea(gen: WorldGenerator, b: Vector2i) -> bool:
	while not is_sea(b, gen.seed):
		var to := spills_to(gen, b)
		if to == b:
			return false
		b = to
	return true


## A cache kept on the generator, emptied when its seed changes.
static func _drain_cache(gen: WorldGenerator, name: String) -> Dictionary:
	var cache: Dictionary = gen.get_meta(name, {})
	if int(cache.get("seed", gen.seed)) != gen.seed:
		cache = {}
	cache["seed"] = gen.seed
	gen.set_meta(name, cache)
	return cache


## The base water level of basin b's lake (before its place in a chain;
## the outflow search measures cuts from it).
static func lake_level(b: Vector2i, s: int) -> int:
	var l := lake(b, s)
	if b == Vector2i.ZERO:
		return WorldGenerator.river_level(int(l.y))
	return LAKE_BASE + floori(l.w)


## How low basin b lies in the drainage between basins (from the seed): how
## many basins it is from the nearest sea, by way of side neighbours that
## aren't the start basin (at most SEA_REACH), with the seed's own number
## under one added to choose between basins equally far. A lake spills only
## into a lower basin, so chains lead to the sea and never go round in a loop
## (Kyle and Block, question 2451: most lakes drain to the sea; before that
## the number alone, so chains wandered and mostly ended inland).
static func potential(b: Vector2i, s: int) -> float:
	return sea_steps(b, s) + WorldGenerator.hash3(b.x, SALT + 40, b.y, s) * 0.99


## Basins from b to the nearest sea basin, stepping side to side over land
## and never through the start basin: 0 for a sea basin, SEA_REACH when none
## is that near.
static func sea_steps(b: Vector2i, s: int) -> int:
	if is_sea(b, s):
		return 0
	var seen := {b: true}
	var ring: Array[Vector2i] = [b]
	for n in range(1, SEA_REACH):
		var next: Array[Vector2i] = []
		for c in ring:
			for d in SIDES4:
				var nb := c + d
				if nb == Vector2i.ZERO or seen.has(nb):
					continue
				if is_sea(nb, s):
					return n
				seen[nb] = true
				next.append(nb)
		ring = next
	return SEA_REACH


## The side neighbours basin b's lake could spill into, the lowest first;
## none for a sea basin. Nothing spills into the start basin, whose rivers are
## the first map's own, so its lake may spill into any neighbour but the one
## north of it, past the first map.
static func drains(b: Vector2i, s: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if is_sea(b, s):
		return out
	var bp := INF if b == Vector2i.ZERO else potential(b, s)
	var ps: Array[float] = []
	for d in SIDES4:
		var nb := b + d
		if nb == Vector2i.ZERO or (b == Vector2i.ZERO and nb.y < 0):
			continue
		var p := potential(nb, s)
		if p >= bp:
			continue
		var i := ps.bsearch(p)
		ps.insert(i, p)
		out.insert(i, nb)
	return out


## The course of basin b's outflow into basin `to`'s lake: from inside b's
## lake, round the hills and over the lowest ground between them (a search
## over a grid of OUT_GRID metres that makes high ground dear), into `to`'s
## lake, inside the two basins' cells and clear of the first map. Empty when
## the way has to cut more than OUT_CUT through the ridge: that lake stays
## closed. From the seed alone (cached per seed): b's layout lays it, `to`'s
## keeps its own rivers and streams out of its way.
static func outflow_path(gen: WorldGenerator, b: Vector2i, to: Vector2i) -> PackedVector2Array:
	var ck := Vector4i(b.x, b.y, to.x, to.y)
	var cache := _drain_cache(gen, "basin_outflows")
	if cache.has(ck):
		return cache[ck]
	var pts := _outflow_search(gen, b, to)
	cache[ck] = pts
	return pts


static func _outflow_search(gen: WorldGenerator, b: Vector2i, to: Vector2i) -> PackedVector2Array:
	var s := gen.seed
	var n := gen._net_noises()
	var ls := lake(b, s)
	var ld := lake(to, s)
	var cs := Vector2(ls.x, ls.y)
	var cd := Vector2(ld.x, ld.y)
	var ll := maxi(lake_level(b, s), lake_level(to, s))
	var lo := Vector2(minf(cs.x, cd.x), minf(cs.y, cd.y)) - Vector2(OUT_MARGIN, OUT_MARGIN)
	var hi := Vector2(maxf(cs.x, cd.x), maxf(cs.y, cd.y)) + Vector2(OUT_MARGIN, OUT_MARGIN)
	var nx := ceili((hi.x - lo.x) / OUT_GRID) + 1
	var nz := ceili((hi.y - lo.y) / OUT_GRID) + 1
	var cones := cones_for(Rect2(lo, hi - lo), s)
	# Each grid point's ground (INF where the course may not go), worked out
	# when the search first comes to it (NAN until then).
	var hgt := PackedFloat32Array()
	hgt.resize(nx * nz)
	hgt.fill(NAN)
	var start := _grid_of(cs, lo, nx, nz)
	var goal := _grid_of(cd, lo, nx, nz)
	if start < 0 or goal < 0:
		return PackedVector2Array()
	# A* on a binary heap; a step costs its length, more over high ground.
	var dist := PackedFloat32Array()
	dist.resize(nx * nz)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(nx * nz)
	prev.fill(-1)
	var heap_k := PackedFloat32Array()
	var heap_v := PackedInt32Array()
	dist[start] = 0.0
	_heap_push(heap_k, heap_v, 0.0, start)
	var done := PackedByteArray()
	done.resize(nx * nz)
	var goal_v := Vector2(goal % nx, goal / nx)
	var steps: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	while not heap_k.is_empty():
		var k := _heap_pop(heap_k, heap_v)
		if done[k] == 1:
			continue
		done[k] = 1
		if k == goal:
			break
		var kx := k % nx
		var kz := k / nx
		for st in steps:
			var mx := kx + st.x
			var mz := kz + st.y
			if mx < 0 or mz < 0 or mx >= nx or mz >= nz:
				continue
			var m := mx + mz * nx
			var h := hgt[m]
			if is_nan(h):
				var p := lo + Vector2(mx, mz) * OUT_GRID
				var c := cell_of(p.x, p.y)
				if (c != b and c != to) or _out_barred(b, c, p, 0.0):
					h = INF
				elif p.distance_to(cs) < maxf(OUT_MID, ls.z * 0.8) or p.distance_to(cd) < maxf(OUT_MID, ld.z * 0.8):
					h = float(ll)
				else:
					h = WorldGenerator.natural_height(p.x, p.y, n["large"], n["detail"], n["hills"], n["ridge"], tilt_from(cones, p.x, p.y), n["mount"])
				hgt[m] = h
			if h == INF:
				continue
			var step_m := OUT_GRID * (1.4142 if st.x != 0 and st.y != 0 else 1.0)
			var nd := dist[k] + step_m * (1.0 + maxf(0.0, h - ll - OUT_FREE) * OUT_HIGH)
			if nd < dist[m]:
				dist[m] = nd
				prev[m] = k
				_heap_push(heap_k, heap_v, nd + Vector2(mx, mz).distance_to(goal_v) * OUT_GRID, m)
	if prev[goal] < 0:
		return PackedVector2Array()
	var cells: Array[int] = []
	var at := goal
	while at >= 0:
		cells.push_front(at)
		at = prev[at]
	var cut := 0.0
	var way: Array = []
	for g in cells:
		# The search keeps off the mountains, but the cut is measured without
		# them: they stand back from a river's valley (Mountains.gap).
		var p := lo + Vector2(g % nx, g / nx) * OUT_GRID
		if p.distance_to(cs) >= maxf(OUT_MID, ls.z * 0.8) and p.distance_to(cd) >= maxf(OUT_MID, ld.z * 0.8):
			cut = maxf(cut, WorldGenerator.base_height(p.x, p.y, n["large"], n["detail"], n["hills"], n["ridge"], tilt_from(cones, p.x, p.y)) - ll)
		way.append(p)
	if cut > OUT_CUT:
		return PackedVector2Array()
	# Smooth the grid's corners, keep it out of the lakes' middles (start and
	# end inside their edges) and let it meander a little.
	var sm: Array = []
	for i in way.size():
		var acc := Vector2.ZERO
		var cnt := 0
		for j in range(maxi(0, i - 1), mini(way.size(), i + 2)):
			acc += way[j]
			cnt += 1
		sm.append(acc / cnt)
	var thin: Array = []
	for i in range(0, sm.size(), 2):
		var p: Vector2 = sm[i]
		if p.distance_to(cs) < ls.z * 0.6 or p.distance_to(cd) < ld.z * 0.6:
			continue
		thin.append(p)
	if thin.size() < 2:
		return PackedVector2Array()
	thin.push_front(cs + ((thin[0] as Vector2) - cs).normalized() * ls.z * 0.6)
	thin.append(cd + ((thin[thin.size() - 1] as Vector2) - cd).normalized() * ld.z * 0.6)
	var pts := _path(gen, thin, 4.0, _key(b, to.x - b.x + 2 * (to.y - b.y) + 3, 4))
	for way_pts in [_bend(gen, pts, ll, cones, _key(b, 1, 4)), pts]:   # without its bends when they stray
		var stays := true
		for p in (way_pts as PackedVector2Array):
			var c := cell_of(p.x, p.y)
			if (c != b and c != to) or _out_barred(b, c, p, OUT_GRID * 0.5):
				stays = false
				break
		if stays:
			return way_pts
	return PackedVector2Array()


## May basin b's outflow not run at p, in basin c: too near the first map,
## or, for the start lake's own, so far north in the start basin (give or
## take `slack`) that it would meet the rivers down the first map's sides.
static func _out_barred(b: Vector2i, c: Vector2i, p: Vector2, slack: float) -> bool:
	return in_first(p, FIRST_MARGIN + OUT_VALLEY) \
		or (b == Vector2i.ZERO and c == b and p.y < FIRST + START_OUT_Z - slack)


static func _grid_of(p: Vector2, lo: Vector2, nx: int, nz: int) -> int:
	var ix := roundi((p.x - lo.x) / OUT_GRID)
	var iz := roundi((p.y - lo.y) / OUT_GRID)
	if ix < 0 or iz < 0 or ix >= nx or iz >= nz:
		return -1
	return ix + iz * nx


static func _heap_push(keys: PackedFloat32Array, vals: PackedInt32Array, k: float, v: int) -> void:
	keys.append(k)
	vals.append(v)
	var i := keys.size() - 1
	while i > 0:
		var up := (i - 1) / 2
		if keys[up] <= keys[i]:
			break
		var tk := keys[up]
		keys[up] = keys[i]
		keys[i] = tk
		var tv := vals[up]
		vals[up] = vals[i]
		vals[i] = tv
		i = up


## Take the value with the smallest key (read keys[0] first for the key).
static func _heap_pop(keys: PackedFloat32Array, vals: PackedInt32Array) -> int:
	var out := vals[0]
	var last := keys.size() - 1
	keys[0] = keys[last]
	vals[0] = vals[last]
	keys.resize(last)
	vals.resize(last)
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < last and keys[l] < keys[m]:
			m = l
		if r < last and keys[r] < keys[m]:
			m = r
		if m == i:
			break
		var tk := keys[m]
		keys[m] = keys[i]
		keys[i] = tk
		var tv := vals[m]
		vals[m] = vals[i]
		vals[i] = tv
		i = m
	return out


static func in_first(p: Vector2, margin: float) -> bool:
	return p.x > -margin and p.y > -margin and p.x < FIRST + margin and p.y < FIRST + margin


## Lay out basin b's lake, rivers, streams and fords (main thread): {"b",
## "lake": Vector4(x, z, radius, level), "chans": [channel], "fords": [ford],
## "drains_to" (the basin its lake spills into, or b), "inflows" (basins
## spilling into it), "avoid" (their outflows' courses)}.
## A channel: {"kind", "key", "pts" (spring to mouth), "lev" (water level
## per point), "hw" (half width), "valley", "deep" (deepest, m), "mps",
## "rect" (its reach), "parent" (river index for a stream, else -1), "at"
## (the parent's point it joins at), "outflow" (only on a lake's outflow:
## the basin it runs to), "falls" ([point index, drop]: waterfalls), "delta"
## and "branch" (a river's delta at the sea, and a side channel across it:
## Deltas)}. A ford: {"pos", "dir" (downstream),
## "hw", "lev", "key"}.
static func layout(gen: WorldGenerator, b: Vector2i) -> Dictionary:
	var s := gen.seed
	var l := lake_of(gen, b)
	var ll := level_of(gen, b)
	var out := {"b": b, "lake": Vector4(l.x, l.y, l.z, ll), "chans": [], "fords": [], "rel": l.w, "ll": ll,
		"drains_to": b, "inflows": [], "avoid": [], "sea": is_sea(b, s)}
	if b == Vector2i.ZERO:
		_layout_start(gen, out)
	else:
		_layout_generic(gen, out)
	return out


static func _layout_generic(gen: WorldGenerator, bas: Dictionary) -> void:
	var b: Vector2i = bas["b"]
	var s := gen.seed
	var lk: Vector4 = bas["lake"]
	var c := Vector2(lk.x, lk.y)
	# Its outflow over the ridge into the next basin's lake (laid first, so
	# streams keep clear of it), and the outflows of basins spilling into
	# this one (laid by them; kept clear of here). No river radiates along
	# either.
	var gaps: Array[float] = []
	var op := _add_outflow(gen, bas)
	if not op.is_empty():
		gaps.append((op[op.size() / 2] - c).angle())
	bas["inflows"] = []
	for d in SIDES4:
		var nb := b + d
		if spills_to(gen, nb) != b:
			continue
		var ip := outflow_path(gen, nb, b)
		if ip.is_empty():
			continue
		(bas["inflows"] as Array).append(nb)
		gaps.append((ip[ip.size() / 2] - c).angle())
		var lo := ip[0]
		var hi := ip[0]
		for p in ip:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		(bas["avoid"] as Array).append({"pts": ip, "rect": Rect2(lo, hi - lo)})
	var n := 3 + int(WorldGenerator.hash3(b.x, SALT + 10, b.y, s) * 3.0)
	var a0 := WorldGenerator.hash3(b.x, SALT + 11, b.y, s) * TAU
	var sheets := _sheets(Rect2(cell_min(b), Vector2(CELL, CELL)), s)   # a neighbour's sea may run in here
	for i in n:
		var ang := a0 + i * TAU / n + (WorldGenerator.hash3(b.x * 7 + i, SALT + 12, b.y, s) - 0.5) * 0.6
		var near_gap := false
		for g in gaps:
			if absf(angle_difference(ang, g)) < OUT_GAP:
				near_gap = true
		if near_gap:
			continue
		var dir := Vector2(cos(ang), sin(ang))
		var dist := lk.z + 40.0
		var last := -1.0
		while dist < 1150.0:
			var p := c + dir * dist
			var o := owner_at(p.x, p.y, s)
			if Vector2i(int(o.x), int(o.y)) != b or o.z < DIVIDE_MARGIN:
				break
			if not bas["sea"] and sea_dist(sheets, p.x, p.y, s) < SOURCE_DRY:
				break   # no river rises in the sea
			last = dist
			dist += 24.0
		if last < lk.z + 300.0:
			continue
		var src := c + dir * (last - 40.0)
		var mouth := c + dir * (lk.z * 0.6)
		var key := _key(b, i, 0)
		var pts := PackedVector2Array()
		var parent := -1
		var at := -1
		if not op.is_empty() and lk.z <= MEET_R:
			# It joins the basin's big river on its way, slanting downstream,
			# the further down the nearer it comes from that side.
			at = _join_index(bas, op, dir, c)
			var j := op[at]
			var flow := (op[mini(op.size() - 1, at + 4)] - op[maxi(0, at - 4)]).normalized()
			pts = _keep_in(_path(gen, [src, src.lerp(j, 0.55) - flow * src.distance_to(j) * 0.16, j],
				minf(60.0, last * 0.09), key), b, s)
			parent = 0
			if not _apart(pts, bas, Vector2(INF, INF)):
				pts = PackedVector2Array()
				parent = -1
				at = -1
		if parent < 0:
			pts = _keep_in(_path(gen, [src, mouth], minf(70.0, (last - lk.z) * 0.1), key), b, s)
			if not bas["sea"] and not _apart(pts, bas, c):
				continue   # it would cross another river on its way
		if bas["sea"]:
			pts = _end_at_sea(pts, s)
			if pts.size() < 12:
				continue
		# Some rivers come down off high ground over a waterfall.
		var fall := 0
		if WorldGenerator.hash3(key, SALT + 50, 3, s) < FALL_CHANCE:
			fall = FALL_MIN + int(WorldGenerator.hash3(key, SALT + 51, 3, s) * (FALL_MAX - FALL_MIN + 1))
		var into := int(lk.w)
		if parent >= 0:
			into = ((bas["chans"][parent] as Dictionary)["lev"] as PackedInt32Array)[at]
		var lev := _levels(gen, pts, into, bas, RIVER_RISE, fall, PackedFloat32Array(),
			_sea_flat_index(pts, s) if bas["sea"] else -1, -1 if bas["sea"] or parent >= 0 else _lake_flat_index(pts, lk))
		if _over_sea(pts, lev, s):
			continue
		var ri := _add(bas, RIVER, key, pts, lev, 4.5, 22.0, 2.5, parent, at)
		if bas["sea"]:
			(bas["chans"][ri] as Dictionary)["mouth"] = true
		_add_streams(gen, bas, ri, 2 + int(WorldGenerator.hash3(b.x * 7 + i, SALT + 13, b.y, s) * 2.0))
	_add_dome_streams(gen, bas)
	_add_fords(bas)


## The point of the basin's outflow `op` a river from the direction `dir`
## (from the basin's middle c) joins: JOIN_NEAR below the pool when it comes
## from the far side, up to JOIN_FAR (inside the basin) from beside it.
static func _join_index(bas: Dictionary, op: PackedVector2Array, dir: Vector2, c: Vector2) -> int:
	var turn := absf(angle_difference(dir.angle(), (op[op.size() / 2] - c).angle()))
	var most := JOIN_NEAR
	var b: Vector2i = bas["b"]
	while most < JOIN_FAR and int(most / STEP) + 8 < op.size() * 0.45 and cell_of(op[int(most / STEP) + 8].x, op[int(most / STEP) + 8].y) == b:
		most += STEP
	return mini(op.size() - 6, int(lerpf(most, JOIN_NEAR, turn / PI) / STEP))


## Is a river's course clear of the basin's other rivers and of the ones that
## come in from other basins, 60 m from them, but near its own mouth (its last
## points) and within 90 m of the pool or lake it runs into (c)?
static func _apart(pts: PackedVector2Array, bas: Dictionary, c: Vector2) -> bool:
	var lk: Vector4 = bas["lake"]
	for i in range(0, pts.size() - 10, 3):
		var p := pts[i]
		if c.x != INF and p.distance_to(c) < lk.z + 90.0:
			break
		for ch in (bas["chans"] as Array) + (bas["avoid"] as Array):
			if int(ch.get("kind", RIVER)) == RIVER and (ch["rect"] as Rect2).grow(60.0).has_point(p) and dist_to(ch, p) < 60.0:
				return false
	return true


## How much wider than OUT_HW basin b's outflow is: rivers grow toward the
## sea, and where other basins' rivers feed them. Never narrower than one
## that runs into it, except below a lake at a chain's closed end.
static func _river_wider(gen: WorldGenerator, b: Vector2i) -> float:
	var wider := 0.0
	var c := b
	for i in OUT_WIDER.size():
		c = spills_to(gen, c)
		if is_sea(c, gen.seed):
			wider = OUT_WIDER[i]
			break
	for d in SIDES4:
		if spills_to(gen, b + d) == b:
			return wider + OUT_FED
	return wider


## Lay the outflow of bas's lake into the lake it spills into (spills_to), if
## any, and set its "drains_to"; returns its course.
static func _add_outflow(gen: WorldGenerator, bas: Dictionary) -> PackedVector2Array:
	var b: Vector2i = bas["b"]
	var s := gen.seed
	var to := spills_to(gen, b)
	if to == b:
		return PackedVector2Array()
	var op := outflow_path(gen, b, to)
	var to_sea := is_sea(to, s)
	if to_sea and not op.is_empty():
		op = _end_at_sea(op, s)
	if op.is_empty():
		return op
	# From this lake's level down to the next one's, a block at a time
	# spread evenly along the way (down to the sea's before its shore).
	var ll: int = bas["ll"]
	var ld := mini(ll, level_of(gen, to))
	var lev := PackedInt32Array()
	lev.resize(op.size())
	# It reaches that level before the lake's shore: a block higher, it
	# stood out in the lake as a wall of water (Kyle, 2026-12-28).
	var down := maxi(1, _lake_flat_index(op, lake_of(gen, to)))
	if to_sea:
		down = maxi(1, _sea_flat_index(op, s))
	for i in op.size():
		lev[i] = ll - floori(float(ll - ld) * mini(i, down) / down)
	lev[op.size() - 1] = ld
	var wider := _river_wider(gen, b)
	var oi := _add(bas, RIVER, _key(b, 0, 4), op, lev, OUT_HW + wider, OUT_VALLEY + wider * 2.0, 2.5 + wider * 0.15, -1, -1)
	var ch: Dictionary = bas["chans"][oi]
	ch["outflow"] = to
	ch["outflow_lake"] = lake_of(gen, to)
	if to_sea:
		ch["mouth"] = true
		Deltas.add(gen, bas, oi, _key(b, 2, 4))
	bas["drains_to"] = to
	return op


static func _layout_start(gen: WorldGenerator, bas: Dictionary) -> void:
	var s := gen.seed
	var b := Vector2i.ZERO
	var lk: Vector4 = bas["lake"]
	var c := Vector2(lk.x, lk.y)
	var river: FastNoiseLite = gen._net_noises()["river"]
	_add_outflow(gen, bas)   # laid first, so streams keep clear of it
	var tails: Array[int] = []
	for rx in 2:
		# Head: from a spring north of the first map down to its edge, along
		# the old river's line and levels.
		var zs := 0.0
		while zs > -440.0:
			var z := zs - 16.0
			var o := owner_at(WorldGenerator.river_center(z, s, river, rx), z, s)
			if Vector2i(int(o.x), int(o.y)) != b or o.z < DIVIDE_MARGIN:
				break
			zs = z
		zs = minf(zs + 24.0, -48.0)
		var pts := PackedVector2Array()
		var lev := PackedInt32Array()
		var z := zs
		while z < 0.0:
			pts.append(Vector2(WorldGenerator.river_center(z, s, river, rx), z))
			lev.append(WorldGenerator.river_level(floori(z)))
			z += STEP
		pts.append(Vector2(WorldGenerator.river_center(0.0, s, river, rx), 0.0))
		lev.append(WorldGenerator.river_level(0))
		var hi := _add(bas, RIVER, _key(b, rx, 1), pts, lev, WorldGenerator.RIVER_HALF_WIDTH, WorldGenerator.RIVER_VALLEY, 3.0, -1, -1)
		_add_streams(gen, bas, hi, 1)
		# Tail: from the first map's south edge, bending into the lake.
		var start := Vector2(WorldGenerator.river_center(float(FIRST), s, river, rx), float(FIRST))
		var target := c + (start - c).normalized() * lk.z * 0.7
		pts = PackedVector2Array()
		lev = PackedInt32Array()
		z = float(FIRST)
		while z < target.y:
			var u := smoothstep(float(FIRST), target.y, z)
			pts.append(Vector2(lerpf(WorldGenerator.river_center(z, s, river, rx), target.x, u), z))
			lev.append(maxi(WorldGenerator.river_level(floori(z)), int(lk.w)))
			z += STEP
		pts.append(target)
		lev.append(int(lk.w))
		for i in range(_lake_flat_index(pts, lk), lev.size()):
			lev[i] = int(lk.w)
		tails.append(_add(bas, RIVER, _key(b, rx, 2), pts, lev, WorldGenerator.RIVER_HALF_WIDTH, WorldGenerator.RIVER_VALLEY, 3.0, -1, -1))
		_add_streams(gen, bas, tails[rx], 1)
	# A river down each side of the first map, joining its tail.
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		var edge := 0.0 if side == 0 else float(FIRST)
		var h := WorldGenerator.hash3(side, SALT + 20, 0, s)
		var src := Vector2(edge + sx * (300.0 + h * 60.0), -250.0 + (WorldGenerator.hash3(side, SALT + 21, 0, s) - 0.5) * 120.0)
		for k in 8:
			var o := owner_at(src.x, src.y, s)
			if Vector2i(int(o.x), int(o.y)) == b and o.z >= DIVIDE_MARGIN:
				break
			src += Vector2(-sx * 24.0, 24.0)   # toward the first map and south, off the ridge
		var tail: Dictionary = (bas["chans"] as Array)[tails[side]]
		var tp: PackedVector2Array = tail["pts"]
		var at := int(tp.size() * 0.3)
		var bend := Vector2(edge + sx * (260.0 + (WorldGenerator.hash3(side, SALT + 22, 0, s) - 0.5) * 40.0), FIRST + 16.0)
		var key := _key(b, side, 3)
		var pts := _path(gen, [src, bend, tp[at]], 30.0, key)
		var tl: PackedInt32Array = tail["lev"]
		var lev := _levels(gen, pts, tl[at], bas, RIVER_RISE)
		var ri := _add(bas, RIVER, key, pts, lev, 4.0, 22.0, 2.5, tails[side], at)
		_add_streams(gen, bas, ri, 3)
	_add_dome_streams(gen, bas)
	_add_fords(bas)


## The first point of pts at or past the sea's shore (its last with none).
static func _shore_index(pts: PackedVector2Array, s: int) -> int:
	for i in pts.size():
		if sea_dist_at(pts[i].x, pts[i].y, s) <= 0.0:
			return i
	return pts.size() - 1


## Where a river into the sea comes down to the sea's level: the first
## point that lies within SEA_FLAT of the shore line or out at sea. From
## there on its water is the sea's (and takes the tide near the shore line,
## Sea.TIDE_REACH); above it the river climbs a block at most every
## SEA_CLIMB points, so it never reaches the shore, or crosses a bay,
## standing above the sea (Kyle, 2026-12-23: a sea basin's rivers ran out
## into the sea two and three blocks above it, a raised sheet of water
## held by walls).
static func _sea_flat_index(pts: PackedVector2Array, s: int) -> int:
	for i in pts.size():
		if sea_dist_at(pts[i].x, pts[i].y, s) < SEA_FLAT:
			return i
	return pts.size() - 1


## The first point of pts within LAKE_FLAT of lake lk's shore (its last with
## none): from there on a river into the lake lies at the lake's level.
static func _lake_flat_index(pts: PackedVector2Array, lk: Vector4) -> int:
	for i in pts.size():
		var p := pts[i]
		if p.distance_to(Vector2(lk.x, lk.y)) < WorldGenerator.pond_r(lk, p.x, p.y) + LAKE_FLAT:
			return i
	return pts.size() - 1


## pts cut off SEA_IN out from the shore: a river into the sea ends there.
## Empty when it never reaches the sea.
static func _end_at_sea(pts: PackedVector2Array, s: int) -> PackedVector2Array:
	for i in pts.size():
		if sea_dist_at(pts[i].x, pts[i].y, s) <= -SEA_IN:
			return pts.slice(0, i + 1)
	return PackedVector2Array()


## Would a channel stand up out of the sea: its source by the shore or out at
## sea, or its water above the sea's level past the shore line (Kyle's hot
## spring on a pillar in the sea, 2026-12-28, was the same mistake)?
static func _over_sea(pts: PackedVector2Array, lev: PackedInt32Array, s: int) -> bool:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var sheets := _sheets(box, s, SOURCE_DRY)
	if sheets.is_empty():
		return false
	if sea_dist(sheets, pts[0].x, pts[0].y, s) < SOURCE_DRY:
		return true
	for i in range(0, pts.size(), 2):
		if lev[i] > SEA_LEVEL and sea_dist(sheets, pts[i].x, pts[i].y, s) < 0.0:
			return true
	return false


static func _key(b: Vector2i, i: int, kind: int) -> int:
	return (b.x * 7919 + b.y * 104729 + i * 31 + kind * 1009 + 50000) & 0xFFFFF


## A meandering line through the waypoints, a point every STEP metres. amp:
## the furthest it swings off the straight line, metres (none at the ends).
static func _path(gen: WorldGenerator, way: Array, amp: float, key: int) -> PackedVector2Array:
	var noise: FastNoiseLite = gen._net_noises()["stream"]
	var out := PackedVector2Array()
	for wi in way.size() - 1:
		var a: Vector2 = way[wi]
		var b: Vector2 = way[wi + 1]
		var length := a.distance_to(b)
		var n := maxi(2, ceili(length / STEP))
		var d := (b - a) / length
		var perp := Vector2(-d.y, d.x)
		var first := 0 if wi == 0 else 1
		for i in range(first, n + 1):
			var u := float(i) / n
			var swing := clampf(noise.get_noise_1d(float(key % 997) * 37.0 + u * length * 0.15 + wi * 500.0) * 2.0, -1.0, 1.0)
			out.append(a.lerp(b, u) + perp * amp * sin(PI * u) * swing)
	return out


## Lay bends into a big river's course: swings of up to BEND_AMP to each side
## about every BEND_M, uneven along the way, fading out at both ends and
## where the land stands high above the water (level ll), so it winds through
## the lowlands and runs straighter through the hills.
static func _bend(gen: WorldGenerator, pts: PackedVector2Array, ll: int, cones: PackedVector4Array, key: int) -> PackedVector2Array:
	var n := gen._net_noises()
	var noise: FastNoiseLite = n["stream"]
	var out := pts.duplicate()
	var k := pts.size()
	var turn := float(key % 628) * 0.01
	for i in range(1, k - 1):
		var ends := smoothstep(0.0, 160.0, minf(i, k - 1 - i) * STEP)
		var p := pts[i]
		var over := WorldGenerator.base_height(p.x, p.y, n["large"], n["detail"], n["hills"], n["ridge"], tilt_from(cones, p.x, p.y)) - ll
		var wander := noise.get_noise_1d(float(key % 991) * 53.0 + i * STEP * 0.12)
		turn += TAU * STEP / BEND_M * (1.0 + wander * 0.8)
		var amp := BEND_AMP * ends * (1.0 - smoothstep(BEND_LOW, BEND_HIGH, over)) * (0.75 + wander * 0.5)
		var d := (pts[mini(k - 1, i + 4)] - pts[maxi(0, i - 4)]).normalized()
		out[i] = p + Vector2(-d.y, d.x) * sin(turn) * amp
	return out


## Pull any point that strays out of basin b back onto the straight line.
static func _keep_in(pts: PackedVector2Array, b: Vector2i, s: int) -> PackedVector2Array:
	var a := pts[0]
	var e := pts[pts.size() - 1]
	for i in pts.size():
		var o := owner_at(pts[i].x, pts[i].y, s)
		if Vector2i(int(o.x), int(o.y)) != b:
			pts[i] = a.lerp(e, float(i) / (pts.size() - 1))
	return pts


## Water levels from the mouth (`mouth`) up to the spring: never below the
## basin's slope above its lake, and rising a block at most every `rise`
## metres while the ground beside it is at least 3 blocks higher, so the
## water never runs uphill. `fall` (blocks, 0 for none): one waterfall where
## the river first comes down off ground high enough, in the middle of its
## course, that its banks stand above the raised water for FALL_RUN points
## upstream (natural ledges at the edge of the hills); the water drops
## `fall` blocks at once there (`_add` lists it in "falls").
static func _levels(gen: WorldGenerator, pts: PackedVector2Array, mouth: int, bas: Dictionary, rise: float,
		fall := 0, dome := PackedFloat32Array(), sea_from := -1, lake_from := -1) -> PackedInt32Array:
	var s := gen.seed
	var n := gen._net_noises()
	var dstrata: FastNoiseLite = null if dome.is_empty() else Geology.noises(s)[0]
	var rel: float = bas["rel"]
	var ll: int = bas["ll"]
	var k := pts.size()
	var lev := PackedInt32Array()
	lev.resize(k)
	lev[k - 1] = mouth
	# A dome's stream crosses rolling ground instead of running straight down
	# a slope, so its water at a point may stand no higher than the lowest
	# ground at any point upstream of it (`cap`): the lowest of the ground on
	# the line and DOME_BANK metres to each side, with the dome's own rise
	# (which base_height doesn't know) less the depth of a peat hollow. Where
	# a rise lies below a hollow the stream cuts a gully through it.
	var cap := PackedFloat32Array()
	if dstrata != null:
		cap.resize(k)
		var low := INF
		for i in k:
			for sd in [Vector2i.ZERO] + SIDES4:
				var q: Vector2 = pts[i] + Vector2(sd) * DOME_BANK
				low = minf(low, WorldGenerator.base_height(q.x, q.y, n["large"], n["detail"], n["hills"], n["ridge"], tilt_at(q.x, q.y, s))
					+ WorldGenerator.moor_lift(dome, q.x, q.y, dstrata, n["hills"], n["ridge"]) - WorldGenerator.MOOR_PEAT_DIP)
			cap[i] = low
	var run := 0.0
	for i in range(k - 2, -1, -1):
		var p := pts[i]
		run += p.distance_to(pts[i + 1])
		if lake_from >= 0 and i >= lake_from:
			lev[i] = mouth   # in its lake and just before it (_lake_flat_index)
			continue
		var t := tilt_at(p.x, p.y, s)
		var lv := lev[i + 1]
		var target := ll + floori(t - rel)
		if target > lv:
			# (A dome's stream may join the river to the sea where that has cut
			# down far below the valley: it climbs from there a block at a point.)
			lv = target if dstrata == null else lv + 1
			run = 0.0
		elif run >= rise:
			var gh := cap[i] if dstrata != null else WorldGenerator.base_height(p.x, p.y, n["large"], n["detail"], n["hills"], n["ridge"], t)
			if gh - 3.0 > lv:
				lv += 1
				run = 0.0
		# A river into the sea (`sea_from`, _sea_flat_index): at the sea's
		# level from there on, and climbing slowly above it.
		if sea_from >= 0:
			@warning_ignore("integer_division")
			var most := mouth + (sea_from - i + SEA_CLIMB - 1) / SEA_CLIMB if i < sea_from else mouth
			if lv > most:
				lv = maxi(most, lev[i + 1])
		if fall > 0 and (sea_from < 0 or i < sea_from) and i >= FALL_RUN and i < k - 1 - k / 5 and i > k / 5 and lv == lev[i + 1] \
				and _banks_above(pts, i, lv + fall + 2, s, n):
			lv += fall
			run = 0.0
			fall = 0
		lev[i] = lv
	return lev


## Is the natural ground at least `top` at point i and FALL_RUN points upstream?
static func _banks_above(pts: PackedVector2Array, i: int, top: int, s: int, n: Dictionary) -> bool:
	for j in range(i, i - FALL_RUN - 1, -1):
		var p := pts[j]
		if WorldGenerator.base_height(p.x, p.y, n["large"], n["detail"], n["hills"], n["ridge"], tilt_at(p.x, p.y, s)) < top:
			return false
	return true


static func _add(bas: Dictionary, kind: int, key: int, pts: PackedVector2Array, lev: PackedInt32Array,
		hw: float, valley: float, deep: float, parent: int, at: int) -> int:
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var reach := valley + 4.0
	var falls: Array = []   # [point index, drop in blocks]: the water falls between that point and the next
	for i in lev.size() - 1:
		if lev[i] - lev[i + 1] >= FALL_MIN:
			falls.append([i, lev[i] - lev[i + 1]])
	var ch := {"falls": falls, "kind": kind, "key": key, "pts": pts, "lev": lev, "hw": hw, "valley": valley, "deep": deep,
		"rect": Rect2(lo - Vector2(reach, reach), hi - lo + Vector2(reach, reach) * 2.0), "parent": parent, "at": at}
	var list: Array = bas["chans"]
	list.append(ch)
	return list.size() - 1


## Distance from p to channel ch's centre line.
## Distance from p to the segment a-b. Static and plain arithmetic, for the
## generator's worker threads.
static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func dist_to(ch: Dictionary, p: Vector2) -> float:
	var pts: PackedVector2Array = ch["pts"]
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])))
	return best


## `count` streams joining river ri from either side, each rising toward
## its spring upstream of where it joins, kept clear of the other channels,
## the lake and the first map.
static func _add_streams(gen: WorldGenerator, bas: Dictionary, ri: int, count: int) -> void:
	var s := gen.seed
	var lk: Vector4 = bas["lake"]
	var chans: Array = bas["chans"]
	var rv: Dictionary = chans[ri]
	var rp: PackedVector2Array = rv["pts"]
	var rl: PackedInt32Array = rv["lev"]
	var k := rp.size()
	if k < 12:
		return
	var rkey: int = rv["key"]
	for j in count:
		for attempt in 4:
			var h := func(salt: int) -> float:
				return WorldGenerator.hash3(rkey + j * 13 + attempt * 101, SALT + salt, 7, s)
			var vi := clampi(int(lerpf(0.15, 0.8, float(h.call(30))) * (k - 1)), 2, k - 3)
			var fwd := (rp[vi + 1] - rp[vi - 1]).normalized()
			var side := -1.0 if float(h.call(31)) < 0.5 else 1.0
			var perp := Vector2(-fwd.y, fwd.x) * side
			var length: float = 110.0 + float(h.call(32)) * 150.0
			var src := rp[vi] + (perp * 0.87 - fwd * 0.5) * length
			if not _clear(bas, src, ri, length * 0.6, s):
				continue
			var mid := rp[vi].lerp(src, 0.5)
			if not _clear(bas, mid, ri, length * 0.25, s):
				continue
			var key := (rkey * 7 + j * 3 + 1) & 0xFFFFF
			var pts := _path(gen, [src, rp[vi]], minf(14.0, length * 0.08), key)
			var ok := true
			for i in pts.size() - 3:
				if in_first(pts[i], FIRST_MARGIN) or Vector2(lk.x, lk.y).distance_to(pts[i]) < lk.z * 1.25 + 20.0:
					ok = false
			if not ok:
				continue
			var lev := _levels(gen, pts, rl[vi], bas, STREAM_RISE)
			if _over_sea(pts, lev, s):
				continue
			_add(bas, STREAM, key, pts, lev, WorldGenerator.STREAM_HALF_WIDTH, WorldGenerator.VALLEY_HALF_WIDTH, 2.0, ri, vi)
			break


## Is p a fit place for a stream's spring or course: inside the basin below
## its ridge, off the lake and the first map, `own` metres from its river
## and 60 from every other channel.
static func _clear(bas: Dictionary, p: Vector2, ri: int, own: float, s: int) -> bool:
	var b: Vector2i = bas["b"]
	var lk: Vector4 = bas["lake"]
	var o := owner_at(p.x, p.y, s)
	if Vector2i(int(o.x), int(o.y)) != b or o.z < DIVIDE_MARGIN * 0.7:
		return false
	if in_first(p, FIRST_MARGIN + 16.0) or Vector2(lk.x, lk.y).distance_to(p) < lk.z * 1.25 + 40.0:
		return false
	var chans: Array = bas["chans"]
	for i in chans.size():
		var need := own if i == ri else 60.0
		var ch: Dictionary = chans[i]
		if (ch["rect"] as Rect2).grow(need).has_point(p) and dist_to(ch, p) < need:
			return false
	for ch in bas.get("avoid", []):   # other basins' outflows running in here
		if ((ch as Dictionary)["rect"] as Rect2).grow(60.0).has_point(p) and dist_to(ch, p) < 60.0:
			return false
	return true


## A stream of its own for each granite dome in this basin (Kyle, question
## 3334 (a), 2026-12-23): it rises on the dome's high ground, by the wettest
## hollow on the side it runs off, and runs down to the nearest river or
## stream of the basin, so every moor has water crossing its tin veins
## (Panning.tin_richness). None where a channel already runs through the
## dome's middle, or no clear way to one is found.
const DOME_STREAM_KIND := 5       # its `_key` kind
const DOME_STREAM_MIN := 70.0     # no stream shorter than this
const DOME_STREAM_MAX := 1100.0   # nor longer
const DOME_BANK := 16.0           # its water level goes by the lowest ground this far to each side
static func _add_dome_streams(gen: WorldGenerator, bas: Dictionary) -> void:
	var s := gen.seed
	var b: Vector2i = bas["b"]
	# owner_at considers only the containing cell and its eight neighbours.
	var domes := Geology.domes_near(s, cell_min(b) + Vector2.ONE * CELL * 0.5, CELL * 1.5)
	for di in range(0, domes.size(), 3):
		var c := Vector2(domes[di], domes[di + 1])
		var o := owner_at(c.x, c.y, s)
		if Vector2i(int(o.x), int(o.y)) != b:
			continue
		var dome := domes.slice(di, di + 3)
		var chans: Array = bas["chans"]
		# The nearest point of each channel, nearest channel first, and the
		# lake's own river to the sea after the rest: in many valleys it is the
		# one within reach. Not a delta's side channels.
		var cands: Array = []
		for ci in chans.size():
			var ch: Dictionary = chans[ci]
			if ch.has("branch"):
				continue
			var cp: PackedVector2Array = ch["pts"]
			var bi := -1
			var bd := INF
			for i in range(2, cp.size() - 2):
				var d := c.distance_squared_to(cp[i])
				if d < bd:
					bd = d
					bi = i
			if bi >= 0:
				cands.append([sqrt(bd), ci, bi, sqrt(bd) + (CELL * 4.0 if ch.has("outflow") else 0.0)])
		cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[3]) < float(y[3]))
		var strata: FastNoiseLite = Geology.noises(s)[0]
		for cand in cands:
			var ci: int = cand[1]
			var vi: int = cand[2]
			var ch: Dictionary = chans[ci]
			var mouth: Vector2 = (ch["pts"] as PackedVector2Array)[vi]
			# The spring: the wettest of a fan of spots on the side the
			# stream runs off, between a quarter and half way out.
			var out_dir := (mouth - c).normalized()
			var src := c + out_dir * dome[2] * 0.35
			var wettest := -INF
			for k in 15:
				var ang := out_dir.angle() + (float(k % 5) - 2.0) * 0.4
				var q := c + Vector2(cos(ang), sin(ang)) * dome[2] * (0.25 + 0.12 * float(k / 5))
				var wet := strata.get_noise_2d(q.x * 1.1 + 7300.0, q.y * 1.1)
				if wet > wettest:
					wettest = wet
					src = q
			var length := src.distance_to(mouth)
			if float(cand[0]) < dome[2] * 0.3 or length < DOME_STREAM_MIN:
				break   # water already runs through the dome's middle
			if length > DOME_STREAM_MAX:
				continue
			var key := _key(b, di / 3, DOME_STREAM_KIND)
			var pts := _keep_in(_path(gen, [src, mouth], minf(14.0, length * 0.05), key), b, s)
			if not _dome_stream_clear(bas, pts, ci):
				continue
			var lev := _levels(gen, pts, (ch["lev"] as PackedInt32Array)[vi], bas, STREAM_RISE, 0, dome)
			if _over_sea(pts, lev, s):
				continue
			var parent := ci if int(ch["kind"]) == RIVER else -1
			var at := _add(bas, STREAM, key, pts, lev, WorldGenerator.STREAM_HALF_WIDTH, WorldGenerator.VALLEY_HALF_WIDTH, 2.0, parent, vi if parent >= 0 else -1)
			(chans[at] as Dictionary)["dome"] = di / 3
			break


## Is a dome stream's course clear: off the first map and the lake, and off
## every channel but the one it joins (`join`), which it meets only at its end?
static func _dome_stream_clear(bas: Dictionary, pts: PackedVector2Array, join: int) -> bool:
	var lk: Vector4 = bas["lake"]
	var chans: Array = bas["chans"]
	for i in range(0, pts.size(), 2):
		var p := pts[i]
		if in_first(p, FIRST_MARGIN) or Vector2(lk.x, lk.y).distance_to(p) < lk.z * 1.25 + 20.0:
			return false
		var near_end := i >= pts.size() - 6
		for ci in chans.size():
			if ci == join and near_end:
				continue
			var need := 30.0 if ci == join else 45.0
			var ch: Dictionary = chans[ci]
			if (ch["rect"] as Rect2).grow(need).has_point(p) and dist_to(ch, p) < need:
				return false
		for ch in bas.get("avoid", []):
			if ((ch as Dictionary)["rect"] as Rect2).grow(60.0).has_point(p) and dist_to(ch, p) < 60.0:
				return false
	return true


## Fords on each river: shallow crossings where its level holds for a few
## points either side, away from streams joining it and from the lake.
static func _add_fords(bas: Dictionary) -> void:
	var chans: Array = bas["chans"]
	var lk: Vector4 = bas["lake"]
	var joins := {}
	for ch in chans:
		if int(ch["parent"]) >= 0:
			joins[Vector2i(int(ch["parent"]), int(ch["at"]))] = true
	for ci in chans.size():
		var ch: Dictionary = chans[ci]
		if int(ch["kind"]) != RIVER or ch.has("branch"):
			continue
		var pts: PackedVector2Array = ch["pts"]
		var lev: PackedInt32Array = ch["lev"]
		var k := pts.size()
		for f in [0.3, 0.55, 0.8]:
			var vi := int(f * (k - 1))
			if vi < 3 or vi > k - 4:
				continue
			var ok := true
			for d in range(-3, 4):
				if lev[vi + d] != lev[vi] or joins.has(Vector2i(ci, vi + d)):
					ok = false
			if not ok or Vector2(lk.x, lk.y).distance_to(pts[vi]) < lk.z * 1.25 + 30.0 or in_first(pts[vi], FIRST_MARGIN):
				continue
			if ch.has("mouth") and vi > k - 6 - ceili(MOUTH_M / STEP):   # nor where it widens into the sea
				continue
			if ch.has("outflow_lake"):   # nor near the lake an outflow runs into
				var dl: Vector4 = ch["outflow_lake"]
				if Vector2(dl.x, dl.y).distance_to(pts[vi]) < dl.z * 1.25 + 30.0:
					continue
			(bas["fords"] as Array).append({"pos": pts[vi], "dir": (pts[vi + 1] - pts[vi - 1]).normalized(),
				"hw": float(ch["hw"]), "lev": lev[vi], "key": (int(ch["key"]) * 13 + vi) & 0xFFFF})
