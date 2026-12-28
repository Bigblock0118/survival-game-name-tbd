class_name Trails
extends RefCounted
## Trails from packed ground (asked for by Block, 2026-12-16; first draft).
## A slow mechanic (Block): the first stages come quickly, each later one
## takes far more walking. Every time the player or a land animal steps onto a
## new block of soil, that column gains wear ("walkers" in data/plants.json
## "trails": the player 1, lighter animals less). Wear fades by "fade_per_day"
## every game day. Stages ("stages"): at "trodden" the tall grass there is
## trodden flat and kept short, and grass doesn't creep back onto bare ground
## (PlantSpread asks `holds`); at "bare" the grass is worn off and the top
## becomes dirt; at "packed" it is pressed into packed earth, harder to dig
## and where nothing roots. Fading runs the other way: packed earth whose
## wear falls below "bare" loosens into dirt, and once wear falls below
## "trodden" grass creeps back over it as it does onto any bare ground.
## State lives in GameAuthority.trails: "wear" (Vector2i column -> [wear,
## game hour it was set]; the current wear is computed from both), "fade_h"
## (when fading last ran). Called through GameAuthority (walkers moving,
## cure_now).
##
## Block's answers (2026-12-17): the stages come at 5, 50 and 300 passes (Q75);
## walking on a trail is a bit faster than on grass and much faster than
## through tall grass (Q77, `ground_speed`); old game trails lead to water from
## the start (Q76, `seed_game_trails`, run once per world, "seeded") and
## animals keep to habitual routes (Animals); sand shows tracks that fade
## (the top turns to loose sand, "tracks"), clay packs hard and loosens back
## into clay ("was"), gravel doesn't wear, and walkers trample wild plant
## patches and seedlings (Q78). Footprints in snow, sand and mud are in
## `Footprints` ("prints"), and the path pressed into deep snow in `SnowTrails`
## ("snow").
##
## Each stage has its own look (Block, 2026-12-20: a trampled path is not
## plain dirt): trodden grass is the `trodden_grass` block (blades pressed
## flat), a bare trail is `trail_earth` (dusty compacted earth with faint
## prints, from grass, sod or dirt alike), and packed earth its own pale
## crust; the mesher and block shader fray the edge where tops of different
## wear meet (`worn` in blocks.json, ChunkMesher._edge_code). Fading back:
## packed earth loosens into trail earth, trodden grass springs back to grass
## once wear falls below "trodden", and grass creeps back over an unused
## trail's earth as over any bare ground (PlantSpread).
## The wildwood's leaf litter floor (`forest_floor`) wears to trail earth too,
## and litter, not grass, creeps back over it each autumn (Block, question
## 3307 (a), 2026-12-24; PlantSpread.creep_grass).

const WEARS := [VoxelDefs.GRASS, VoxelDefs.DIRT, VoxelDefs.CUT_DIRT, VoxelDefs.CUT_SOD]
const SALT_TRAILS := 9311
const FADE_SEED_CELLS := 4   # cells `fade` lays game trails on when tick's one a frame falls behind (spread: their columns filled on the workers first)


static func cfg() -> Dictionary:
	return GameData.plants_cfg("trails")


## The leaf litter floor block (`forest_floor`), which wears like grass.
static func litter() -> int:
	return BlockRegistry.id("forest_floor")


## Whether ground block m wears into a trail: grass, dirt, cut dirt and sod,
## and the wildwood's leaf litter.
static func wears(m: int) -> bool:
	return m in WEARS or m == litter()


static func new_state() -> Dictionary:
	return {"wear": {}, "fade_h": -1.0, "tracks": {}, "was": {}, "seeded": false, "seeded_cells": {}, "prints": {}, "snow": {}}


## Co-op (question 2091, Block, 2026-12-22): while a host tracks changes
## (`track_changes`, from `NetSync.start`), every column of "wear", "tracks",
## "was", "seeded_cells", "prints" (Footprints) or "snow" (SnowTrails) set or dropped here is noted in the state's "_net"
## log, so the host sends just those columns instead of copying, hashing and
## comparing the whole state every 4 s (about 43 ms each time on Block's
## long-played co-op world). Change those parts only through `put` and
## `drop`, or note the column with `note`, or clients miss the change.
const NET_PARTS := ["wear", "tracks", "was", "seeded_cells", "prints", "snow"]


## Start noting changed columns in `state` (a trails state). Clears any notes.
static func track_changes(state: Dictionary) -> void:
	var notes := {}
	for part in NET_PARTS:
		notes[part] = {}
	state["_net"] = notes


static func stop_tracking(state: Dictionary) -> void:
	state.erase("_net")


## The columns noted since the last call, by part (part -> {column: true}),
## and a fresh log started; null when `state` isn't tracked (never started,
## or replaced whole by a load since).
static func take_changes(state: Dictionary) -> Variant:
	if not state.has("_net"):
		return null
	var notes: Dictionary = state["_net"]
	track_changes(state)
	return notes


## Note that column (or cell) k of `part` changed; nothing when untracked.
static func note(state: Dictionary, part: String, k: Vector2i) -> void:
	if state.has("_net"):
		(state["_net"][part] as Dictionary)[k] = true


## Set column k of `part` (creating the part), noted for co-op.
static func put(a: GameAuthority, part: String, k: Vector2i, v: Variant) -> void:
	if not a.trails.has(part):
		a.trails[part] = {}
	var d: Dictionary = a.trails[part]
	if part == "wear" and not d.has(k) and int(a.trails.get("_by_col_n", -1)) == d.size():
		# `restamp`'s index of worn columns, kept in step: making it again
		# for every new trail column cost each filled chunk column half a
		# millisecond while new land came in (the land loading pass, 2026-12-28).
		var by_col: Dictionary = a.trails["_by_col"]
		var key := Vector2i(k.x >> 4, k.y >> 4)
		if not by_col.has(key):
			by_col[key] = []
		(by_col[key] as Array).append(k)
		a.trails["_by_col_n"] = d.size() + 1
	d[k] = v
	note(a.trails, part, k)


## Drop column k of `part`, noted for co-op when it was there.
static func drop(a: GameAuthority, part: String, k: Vector2i) -> void:
	if (a.trails.get(part, {}) as Dictionary).erase(k):
		if part == "wear" and int(a.trails.get("_by_col_n", -1)) == (a.trails[part] as Dictionary).size() + 1:
			var list = (a.trails["_by_col"] as Dictionary).get(Vector2i(k.x >> 4, k.y >> 4))
			if list != null:
				(list as Array).erase(k)
			a.trails["_by_col_n"] = (a.trails[part] as Dictionary).size()
		note(a.trails, part, k)


## The packed earth block state.
static func packed() -> int:
	return BlockRegistry.id("packed_earth")


## The trodden grass block state (the "trodden" stage's look).
static func trodden() -> int:
	return BlockRegistry.id("trodden_grass")


## The bare trail block state (the "bare" stage's look).
static func trail_earth() -> int:
	return BlockRegistry.id("trail_earth")


## The wear of column k now (0 if never walked or faded away).
static func wear_at(a: GameAuthority, k: Vector2i) -> float:
	var w = a.trails["wear"].get(k)
	if w == null:
		return 0.0
	var faded := (a.clock.hours - float(w[1])) / 24.0 * float(cfg()["fade_per_day"])
	return maxf(0.0, float(w[0]) - faded)


## The wear at which a stage ("trodden", "bare", "packed") begins.
static func stage_at(stage: String) -> float:
	return float(cfg()["stages"][stage])


## Whether column k is walked enough to keep grass from creeping back.
static func holds(a: GameAuthority, k: Vector2i) -> bool:
	return wear_at(a, k) >= stage_at("trodden")


## A walker moved from `from` to `to` (feet positions). When it crossed onto
## another block column, that column gains the walker's wear. `walker` is
## "player" or an animal species. It leaves its print there too (Footprints),
## unless `prints` is off (a dragged load).
static func step(a: GameAuthority, walker: String, from: Vector3, to: Vector3, prints := true, pid := 0, actor_id: int = 0) -> void:
	SnowTrails.press(a, walker, from, to)   # finer than a column: the path through deep snow
	if floori(from.x) == floori(to.x) and floori(from.z) == floori(to.z):
		return
	var add := float(cfg()["walkers"].get(walker, 0.0))
	if add > 0.0:
		tread(a, Vector3i(floori(to.x), floori(to.y - 0.05), floori(to.z)), add)
	if prints:
		Footprints.lay(a, Footprints.shod(a, pid) if pid > 0 else walker, from, to, INF, 1, 0 if pid > 0 else actor_id)


## One footfall of weight `add` on block b (the block under the feet). Soil
## tops with open air above wear; sand takes tracks and clay packs (Block,
## Q78); a jump, a swim or a step on stone, gravel or a placed piece leaves
## nothing.
static func tread(a: GameAuthority, b: Vector3i, add: float) -> void:
	var w := a.world
	if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
		return
	# A half-height ground block wears like its full block and keeps its height
	# (quarter-block terrain: set_ground).
	var m := w.ground_block(b.x, b.y, b.z)
	var pk := packed()
	var tg := trodden()
	var te := trail_earth()
	var k := Vector2i(b.x, b.z)
	if m == VoxelDefs.SAND or (m == VoxelDefs.LOOSE_SAND and _tracks(a).has(k)):
		_tread_sand(a, b, k, m, add)
		return
	if not (wears(m) or m == pk or m == tg or m == te or m == VoxelDefs.CLAY):
		return
	var now := minf(wear_at(a, k) + add, float(cfg()["max_wear"]))
	put(a, "wear", k, [now, a.clock.hours])
	if now >= stage_at("trodden"):
		trample(a, b)
	if now >= stage_at("trodden") and m == VoxelDefs.GRASS:
		# Trodden flat: the stand starts over, and stays short while walked.
		if TallGrass.growth(a.grass, k.x, k.y, a.clock.hours) > 0.1:
			a.grass["cut"][k] = a.clock.hours
			a.grass["version"] = int(a.grass["version"]) + 1
	if now >= stage_at("packed"):
		if m != pk:
			if m == VoxelDefs.CLAY:
				put(a, "was", k, "clay")   # loosens back into clay, not dirt
			w.set_ground(b.x, b.y, b.z, pk)
	elif now >= stage_at("bare"):
		if wears(m) or m == tg:
			w.set_ground(b.x, b.y, b.z, te)   # the grass is worn off, the earth pressed into a path
	elif now >= stage_at("trodden") and (m == VoxelDefs.GRASS or m == VoxelDefs.CUT_SOD):
		w.set_ground(b.x, b.y, b.z, tg)   # the grass pressed flat


## Sand takes tracks (Block, Q78): enough treading on flat sand churns its top
## into loose sand, which smooths back into sand as the wear fades.
static func _tread_sand(a: GameAuthority, b: Vector3i, k: Vector2i, m: int, add: float) -> void:
	var now := minf(wear_at(a, k) + add, float(cfg()["max_wear"]))
	put(a, "wear", k, [now, a.clock.hours])
	if m != VoxelDefs.SAND or now < float(cfg().get("sand_tracks_at", 1.0)) or a.world.is_half_block(b.x, b.y, b.z):
		return   # a half-height sand block keeps no tracks (no loose half block)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if a.world.surface_block_y(b.x + d.x, b.z + d.y) < b.y:
			return   # only flat sand: loose sand on a slope would slump
	put(a, "tracks", k, true)
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.LOOSE_SAND)


static func _tracks(a: GameAuthority) -> Dictionary:
	if not a.trails.has("tracks"):
		a.trails["tracks"] = {}
	return a.trails["tracks"]


static func _was(a: GameAuthority) -> Dictionary:
	if not a.trails.has("was"):
		a.trails["was"] = {}
	return a.trails["was"]


## Walkers trample wild plant patches and seedlings on a trodden column
## (Block, Q78): a patch of a species in "trample" starts growing over, like
## a picked one, with nothing gathered.
static func trample(a: GameAuthority, b: Vector3i) -> int:
	var kinds: Array = cfg().get("trample", [])
	if kinds.is_empty():
		return 0
	var n := 0
	var c := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	for e in a.entities.near(c, 1.2, "plant"):
		var p: Vector3 = e["pos"]
		if floori(p.x) != b.x or floori(p.z) != b.z or not kinds.has(str(e.get("species", ""))):
			continue
		if Gathering.plant_picked(e):
			continue
		e["picked_h"] = a.clock.hours
		e["trampled"] = true
		e.erase("left")
		a.entities.changed(int(e["id"]))
		n += 1
	return n


## Walking speed on the column under the feet (Block, Q77): a worn trail is a
## little faster than open grass, and pushing through a grown tall grass stand
## is much slower. 1 elsewhere.
static func ground_speed(a: GameAuthority, feet: Vector3) -> float:
	var sp: Dictionary = cfg().get("speed", {})
	if sp.is_empty():
		return 1.0
	var b := Vector3i(floori(feet.x), floori(feet.y - 0.05), floori(feet.z))
	var mc := Vector3i(floori(feet.x * 2.0), floori((feet.y - 0.05) * 2.0), floori(feet.z * 2.0))
	if BlockRegistry.type_name(a.world.get_micro(mc.x, mc.y, mc.z)) == "packed_gravel":
		return float(sp.get("packed", 1.0))   # a tamped gravel path walks like a packed trail (Block, 2026-12-20)
	var wr := wear_at(a, Vector2i(b.x, b.z))
	for st in ["packed", "bare", "trodden"]:
		if wr >= stage_at(st):
			return float(sp.get(st, 1.0))
	var g := TallGrass.at_block(a, b)
	if g >= float(sp.get("tall_grass_from", 0.6)):
		return float(sp.get("tall_grass", 1.0))
	return 1.0


## Old game trails from cover down to water (Block, Q76), laid once per world
## from the world seed: from points spread over dry land, each trail follows
## the generator's distance-to-water field downhill to the bank, and every
## soil column on the way gets "wear" (a bare earth path that fades slowly
## unless walked). Returns the number of trails laid.
## With `cells` (ActiveArea cells, chunk streaming), only the trails whose
## start falls in those cells are laid, and the cells are remembered in
## "seeded_cells"; with none, the whole map is ("seeded").
static func seed_game_trails(a: GameAuthority, cells: Array = []) -> int:
	if not a.trails.has("seeded_cells"):
		a.trails["seeded_cells"] = {}
	var only := {}
	for k in cells:
		only[k] = true
		put(a, "seeded_cells", k, true)
	if cells.is_empty():
		a.trails["seeded"] = true
	var gt: Dictionary = cfg().get("game_trails", {})
	var w := a.world
	if gt.is_empty() or not w.has_column_data():
		return 0
	var wear := float(gt.get("wear", 120.0))
	var te := trail_earth()
	var tg := trodden()
	var laid := 0
	var hc := heights(a)
	for path in _paths(a, only):
		for k in path:
			var y := _sy(w, k, hc)
			var m := w.ground_block(k.x, y, k.y)
			if not (wears(m) or m == VoxelDefs.CLAY or m == te or m == tg) or w.get_block(k.x, y + 1, k.y) != VoxelDefs.AIR:
				continue
			put(a, "wear", k, [maxf(wear, wear_at(a, k)), a.clock.hours])
			if wears(m) or m == tg:
				lay_generated(w, k.x, y, k.y, te)
		laid += 1
	return laid


## Change the ground at (x, y, z) as the generator would: the chunk keeps
## its "changed by a player" flag as it was, so game trails don't put
## untouched chunks into saves or keep them loaded (`unload_far`). A chunk
## filled again from the generator gets the trail back from `restamp`.
static func lay_generated(w: VoxelWorld, x: int, y: int, z: int, m: int) -> void:
	var c := w.chunk_at(Vector3i(x >> 4, y >> 4, z >> 4))
	if c == null:
		return
	var was := c.modified
	var quiet := w.quiet_edits
	w.quiet_edits = true   # not a player's edit: no water, dam or regrowth checks
	w.set_ground(x, y, z, m)
	w.quiet_edits = quiet
	c.modified = was


## Lay seeded game trails on a few active cells that don't have them yet
## (from GameAuthority.tick, `per_call` cells a frame; -1 every one), so
## reaching new ground never lays them all in one frame.
static func seed_some(a: GameAuthority, per_call: int, spread := false) -> int:
	if bool(a.trails.get("seeded", false)) or per_call == 0:
		return 0
	if not a.trails.has("seeded_cells"):
		a.trails["seeded_cells"] = {}
	var done: Dictionary = a.trails["seeded_cells"]
	var fresh: Array = []
	for k in ActiveArea.cells(a):
		if not done.has(k):
			fresh.append(k)
			if per_call > 0 and fresh.size() >= per_call:
				break
	if fresh.is_empty():
		return 0
	if spread and not a.world.prefill_poll():
		return 0   # the last batch is still being filled
	# The trails read the ground of the columns they cross: fill those on all
	# threads first, not one by one on this one. Each look ahead follows the
	# trails until they reach a column not filled yet; when `spread` (the
	# authority's tick) one such batch, a column per worker thread, is filled
	# in the background between frames, and the cells are laid once a look
	# ahead needs nothing more.
	var only := {}
	for k in fresh:
		only[k] = true
	var batch := maxi(1, WorkerThreads.count())
	for i in 8:   # the trails stop at their first unfilled column, so a few rounds
		var need := {}
		_paths(a, only, need)
		if need.is_empty():
			break
		var cols: Array = need.keys()
		if spread:
			# Started without waiting, only in regions already made (making one
			# here would hold the frame; the authority makes them as players
			# come near), and finished by a later call.
			var ready: Array = []
			for cc in cols:
				if a.world.region_ready(cc):
					ready.append(cc)
					if ready.size() >= batch:
						break
			a.world.prefill_start(ready)
			return 0
		a.world.prefill(cols)
	return seed_game_trails(a, fresh)


## Chunk column cc was just filled from the generator (VoxelWorld.on_filled):
## lay the worn-bare columns of trails in it again, as `seed_game_trails`
## did, without marking it changed. A chunk a player changed is saved and
## kept, trail and all, so only fresh generator output gets here.
static func restamp(a: GameAuthority, cc: Vector2i) -> int:
	var wear: Dictionary = a.trails.get("wear", {})
	if wear.is_empty():
		return 0
	var by_col: Dictionary = a.trails.get("_by_col", {})
	if int(a.trails.get("_by_col_n", -1)) != wear.size():
		by_col = {}
		for k in wear:
			var key := Vector2i(k.x >> 4, k.y >> 4)
			if not by_col.has(key):
				by_col[key] = []
			(by_col[key] as Array).append(k)
		a.trails["_by_col"] = by_col
		a.trails["_by_col_n"] = wear.size()
	if not by_col.has(cc):
		return 0
	var w := a.world
	var bare := stage_at("bare")
	var te := trail_earth()
	var laid := 0
	for k in by_col[cc]:
		if not wear.has(k) or wear_at(a, k) < bare:
			continue
		var y := w.surface_block_y(k.x, k.y)
		var m := w.ground_block(k.x, y, k.y)
		if wears(m) and w.get_block(k.x, y + 1, k.y) == VoxelDefs.AIR:
			lay_generated(w, k.x, y, k.y, te)
			laid += 1
	return laid


## Columns from (x, z) down the distance-to-water field to the bank: each step
## goes to the neighbour nearest water that isn't a climb over 1 m.
## With `need` (seed_some's look ahead), a step onto a column not filled yet
## adds it to `need` and stops the trail there (empty result) rather than
## fill it on this thread.
static func _downhill(w: VoxelWorld, x: int, z: int, bank: float, max_len: int, need = null, hc: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = [Vector2i(x, z)]
	var none: Array[Vector2i] = []
	var cur := Vector2i(x, z)
	for i in max_len:
		var here := w.wdist(cur.x, cur.y)
		if here <= bank:
			return out
		var best := cur
		var bd := here
		if need != null and _unfilled(w, cur, need):
			return none
		var hy := _sy(w, cur, hc)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n: Vector2i = cur + d
			if not w.in_bounds_block(n.x, 0, n.y):
				continue
			if need != null and _unfilled(w, n, need):
				return none
			if absi(_sy(w, n, hc) - hy) > 1:
				continue
			var nd := w.wdist(n.x, n.y)
			if nd < bd - 0.05:
				bd = nd
				best = n
		if best == cur:
			return out   # stuck in a hollow
		cur = best
		out.append(cur)
	return out


## Fade every walked column by game time, at most once a game hour. A packed
## column whose wear has fallen below "bare" loosens back into trail earth
## (or clay); trodden grass whose wear has fallen below "trodden" springs
## back into grass; an unused trail's earth is bare ground PlantSpread lets
## grass creep back over. Wear that has faded to nothing is forgotten.
static func fade(a: GameAuthority, seed_cells := -1) -> int:
	# Laid as players first come near (chunk streaming): a whole 1024 m map
	# at once took about 4 s, and every cell in reach at once over 1 s.
	# GameAuthority.tick lays a cell a frame (`seed_some`) and its spread
	# curing pass catches up `seed_cells` more when that falls behind; a full
	# pass (cure_now: tests, time skips) lays every cell still bare (-1).
	# The catch-up is spread too: the columns its trails cross are started on
	# the worker threads and the cells laid by a later call, as tick's are.
	# Filling them here and waiting took 40 ms on a slowed machine and 120 to
	# 160 ms on CI's two-thread walk, once every curing pass (2026-12-22).
	seed_some(a, seed_cells, seed_cells >= 0)
	var last := float(a.trails.get("fade_h", -1.0))
	if last >= 0.0 and a.clock.hours - last < 1.0:
		return 0
	a.trails["fade_h"] = a.clock.hours
	Footprints.fade(a)
	SnowTrails.fade(a)
	var w := a.world
	var pk := packed()
	var tg := trodden()
	var te := trail_earth()
	var wear: Dictionary = a.trails["wear"]
	var bare := stage_at("bare")
	var trod := stage_at("trodden")
	var loosened := 0
	var tracks := _tracks(a)
	var was := _was(a)
	var sand_at := float(cfg().get("sand_tracks_at", 1.0))
	for k in wear.keys():
		var now := wear_at(a, k)
		# A column not filled (never reached, or dropped by `unload_far`) holds
		# only generator ground: no packed earth or sand tracks to undo, and
		# reading it would fill it here, 5-20 ms each (a 0.9 s hitch an hour
		# after a long walk, 2026-12-19 bug test). Its wear still fades.
		if not w.filled.has(Vector2i(k.x >> 4, k.y >> 4)):
			drop(a, "tracks", k)
			if now <= 0.0:
				drop(a, "wear", k)
			continue
		if now < bare:
			var y := w.surface_block_y(k.x, k.y)
			var g := w.ground_block(k.x, y, k.y)
			if g == pk:
				w.set_ground(k.x, y, k.y, VoxelDefs.CLAY if str(was.get(k, "")) == "clay" else te)
				drop(a, "was", k)
				loosened += 1
			elif g == tg and now < trod:
				w.set_ground(k.x, y, k.y, VoxelDefs.GRASS)   # pressed grass springs back
				loosened += 1
		if tracks.has(k) and now < sand_at:
			var ys := w.surface_block_y(k.x, k.y)
			if w.get_block(k.x, ys, k.y) == VoxelDefs.LOOSE_SAND:
				w.set_block(k.x, ys, k.y, VoxelDefs.SAND)   # the tracks smooth over
			drop(a, "tracks", k)
		if now <= 0.0:
			drop(a, "wear", k)
	return loosened


static func to_save(state: Dictionary) -> Dictionary:
	return {"wear": (state["wear"] as Dictionary).duplicate(true), "fade_h": float(state["fade_h"]),
		"tracks": (state.get("tracks", {}) as Dictionary).duplicate(), "was": (state.get("was", {}) as Dictionary).duplicate(),
		"seeded": bool(state.get("seeded", false)), "seeded_cells": (state.get("seeded_cells", {}) as Dictionary).duplicate(),
		"prints": (state.get("prints", {}) as Dictionary).duplicate(true),
		"snow": (state.get("snow", {}) as Dictionary).duplicate(true)}


## Saves from before game trails get them laid on the next fade.
static func from_save(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return new_state()
	return {"wear": (d.get("wear", {}) as Dictionary).duplicate(true), "fade_h": float(d.get("fade_h", -1.0)),
		"tracks": (d.get("tracks", {}) as Dictionary).duplicate(), "was": (d.get("was", {}) as Dictionary).duplicate(),
		"seeded": bool(d.get("seeded", false)), "seeded_cells": (d.get("seeded_cells", {}) as Dictionary).duplicate(),
		"prints": (d.get("prints", {}) as Dictionary).duplicate(true),
		"snow": (d.get("snow", {}) as Dictionary).duplicate(true)}


## The game trails starting in `only` (ActiveArea cells; empty: the whole
## map), each the columns from its start down to the bank. Read from the
## generator's data and the ground; with `need`, columns not filled yet are
## collected there instead of filled (see `_downhill`), so `seed_some` can
## fill them on all threads before laying.
static func _paths(a: GameAuthority, only: Dictionary, need = null) -> Array:
	var gt: Dictionary = cfg().get("game_trails", {})
	var w := a.world
	var out: Array = []
	if gt.is_empty() or not w.has_column_data():
		return out
	var every := int(gt.get("every_m", 40))
	var lo := float(gt.get("from_water", [12, 60])[0])
	var hi := float(gt.get("from_water", [12, 60])[1])
	var bank := float(gt.get("bank", 3.5))
	var hc := heights(a)
	# The start grid (every `every` m from 0): only its points in the given
	# cells, or over the whole map.
	var pts: Array[Vector2i] = []
	if only.is_empty():
		for cz in range(ceili(float(w.min_blocks.z) / every) * every, w.size_blocks.z, every):
			for cx in range(ceili(float(w.min_blocks.x) / every) * every, w.size_blocks.x, every):
				pts.append(Vector2i(cx, cz))
	else:
		var cs := ActiveArea.CELL
		var keys: Array = only.keys()
		keys.sort()
		for k in keys:
			var cell: Vector2i = k
			for cz in range(ceili(float(cell.y * cs) / every) * every, (cell.y + 1) * cs, every):
				for cx in range(ceili(float(cell.x * cs) / every) * every, (cell.x + 1) * cs, every):
					pts.append(Vector2i(cx, cz))
		pts.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p.y < q.y or (p.y == q.y and p.x < q.x))
	for pt in pts:
		var cx := pt.x
		var cz := pt.y
		var x := cx + int(WorldGenerator.hash3(cx, 1, cz, SALT_TRAILS + w.world_seed) * every)
		var z := cz + int(WorldGenerator.hash3(cx, 2, cz, SALT_TRAILS + w.world_seed) * every)
		if not w.in_bounds_block(x, 0, z):
			continue
		var d0 := w.wdist(x, z)
		if d0 < lo or d0 > hi or WorldGenerator.hash3(cx, 3, cz, SALT_TRAILS + w.world_seed) > float(gt.get("chance", 0.6)):
			continue
		var path := _downhill(w, x, z, bank, int(gt.get("max_len_m", 100)), need, hc)
		if path.size() < 6:
			continue
		out.append(path)
	return out


## Column of block (x, z) not filled yet: noted in `need`.
static func _unfilled(w: VoxelWorld, b: Vector2i, need: Dictionary) -> bool:
	var cc := Vector2i(b.x >> 4, b.y >> 4)
	if w.filled.has(cc) or not w.in_map_column(cc.x, cc.y):
		return false
	need[cc] = true
	return true


## Ground heights the trails have read (column -> surface_block_y), kept on
## the authority (never saved) while no block changes (`edit_count`): the
## look ahead and the laying read the same columns many times, at tens of
## microseconds each.
static func heights(a: GameAuthority) -> Dictionary:
	var m: Dictionary = a.get_meta("trail_heights", {})
	if int(m.get("ec", -1)) != a.world.edit_count or (m.get("h", {}) as Dictionary).size() > 200000:
		m = {"ec": a.world.edit_count, "h": {}}
		a.set_meta("trail_heights", m)
	return m["h"]


static func _sy(w: VoxelWorld, b: Vector2i, hc: Dictionary) -> int:
	var y = hc.get(b)
	if y == null:
		y = w.surface_block_y(b.x, b.y)
		hc[b] = y
	return y
