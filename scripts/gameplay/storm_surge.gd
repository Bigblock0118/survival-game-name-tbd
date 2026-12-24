class_name StormSurge
extends RefCounted
## Storm surges (asked for by Kyle, 2026-12-24; first draft built to the
## recommended answers of questions 4804 to 4806, docs/design/storm-surge.md):
## an onshore gale piles the sea up against the coast over a few hours, and
## where the sea then stands above high tide real water comes up over the
## low shore, puts fires out and washes loose things off. Numbers:
## data/climate.json "surge".
##
## The surge is worked out from the clock and the seed alone (the wind is),
## so it needs no saved state. The water it lays is quiet edits that leave a
## chunk's `modified` as it was (like `Trails.lay_generated`): a chunk no one
## changed is made afresh from the generator, without the flood, and in a
## chunk someone did change, the water above the sea's generated top along
## the shore is the surge's, so it drains again from any save. Runs only on
## the host (GameAuthority.tick); clients get the chunks it changes.

const FORCE_META := "storm_surge_force"   # Engine metadata: tests' surge in metres


static func cfg() -> Dictionary:
	return GameData.climate("surge")


## Tests: hold the surge at `m` metres (NAN: back to the weather's).
static func force(m: float) -> void:
	if is_nan(m):
		if Engine.has_meta(FORCE_META):
			Engine.remove_meta(FORCE_META)
	else:
		Engine.set_meta(FORCE_META, m)


## The micro cell index of the sea's top water cell where it was generated.
static func base_cell() -> int:
	return Basins.SEA_LEVEL * 2 + 1


## Unit vector (x, z) pointing inland from the shore near (x, z): up the
## distance to the shore. Zero with no sea near.
static func landward(world: VoxelWorld, x: float, z: float) -> Vector2:
	var s := 8.0
	var gx := Sea.shore_dist(world, x + s, z) - Sea.shore_dist(world, x - s, z)
	var gz := Sea.shore_dist(world, x, z + s) - Sea.shore_dist(world, x, z - s)
	var g := Vector2(gx, gz)
	if not g.is_finite() or g.length() < 0.001:
		return Vector2.ZERO
	return g.normalized()


## How far (m) the storm has piled the sea up over its tides at a coast whose
## inland direction is `inland`: the wind over the last build_h hours, the
## part of it from from_wind up, squared, all of it blowing onshore and
## pressure_share of it whatever the wind's direction (a deep low lifts the
## sea too). 0 in a fixed climate, unless a test forced one.
static func surge_m(hours: float, where: Dictionary, inland: Vector2) -> float:
	if Engine.has_meta(FORCE_META):
		return float(Engine.get_meta(FORCE_META))
	if Climate.is_fixed() or inland == Vector2.ZERO:
		return 0.0
	var c := cfg()
	var n := maxi(1, int(c["samples"]))
	var from := float(c["from_wind"])
	var share := float(c["pressure_share"])
	var sum := 0.0
	for i in n:
		var w := Wind.at(hours - float(c["build_h"]) * i / maxf(1.0, n - 1.0), where)
		var k := clampf((float(w["strength"]) - from) / maxf(0.01, 1.0 - from), 0.0, 1.0)
		var on := maxf(0.0, (w["dir"] as Vector2).dot(inland))
		sum += k * k * (share + (1.0 - share) * on)
	return float(c["max_m"]) * sum / n


## The sea's height over its generated top (m) at a place now: the surge
## plus the tide (0 or less). Below 0 nothing floods.
static func level_m(world: VoxelWorld, hours: float, pos: Vector3) -> float:
	var s := surge_m(hours, Weather.place(world, pos), landward(world, pos.x, pos.z))
	return s + (Sea.tide_m(hours) if not Climate.is_fixed() else 0.0)


## Each frame from GameAuthority.tick: walk the shore round each player near
## the sea a little at a time, laying or draining the surge's water.
static func step(a: GameAuthority) -> void:
	if a.clock == null or a.world == null:
		return
	var c := cfg()
	var t0 := Time.get_ticks_usec()
	var budget := FrameBudget.take(int(c["budget_us"]))
	for pid in a.players:
		if Time.get_ticks_usec() - t0 >= budget:
			break
		_step_player(a, pid, t0, budget)
	_drain_some(a, t0, budget)
	FrameBudget.spend(t0)


## The chunk columns (16 by 16 blocks) where surge water was laid
## (GameAuthority.surge "laid": Vector2i -> [next column to look at, the
## surge "ver" it was looked at for]).
static func _laid(a: GameAuthority) -> Dictionary:
	if not a.surge.has("laid"):
		a.surge["laid"] = {}
	return a.surge["laid"]


## Is block column (x, z) in a square some player's surge still floods?
static func _covered(squares: Array, x: int, z: int) -> bool:
	for sq in squares:
		if x >= sq.position.x and x < sq.end.x and z >= sq.position.y and z < sq.end.y:
			return true
	return false


## The squares (block x, z) players' surges flood now.
static func _squares(a: GameAuthority) -> Array:
	var out := []
	for pid in a.players:
		var st: Dictionary = a.surge.get(pid, {})
		if st.is_empty() or (int(st["n_sea"]) == 0 and int(st["n_land"]) == 0):
			continue
		var c: Vector2i = st["centre"]
		var r := int(st["r"])
		out.append(Rect2i(c.x - r, c.y - r, r * 2 + 1, r * 2 + 1))
	return out


## Drain the surge's water, a little each frame, from chunk columns no
## player's surge floods now (the storm passed, or the player moved on).
## A chunk column a flooded square still covers in part keeps its place and
## is looked at again when a square changes (surge "ver").
static func _drain_some(a: GameAuthority, t0: int, budget: int) -> void:
	var laid := _laid(a)
	var ver := int(a.surge.get("ver", 0))
	var squares := _squares(a)
	for cc in laid.keys():
		var rec: Array = laid[cc]
		if int(rec[0]) >= 256 and int(rec[1]) == ver:
			continue
		var box := Rect2i(cc.x * 16, cc.y * 16, 16, 16)
		var part := false
		var whole := false
		for sq in squares:
			if (sq as Rect2i).encloses(box):
				whole = true
			elif (sq as Rect2i).intersects(box):
				part = true
		if whole:
			laid[cc] = [256, ver]
			continue
		var i := 0 if int(rec[1]) != ver else int(rec[0])
		while i < 256:
			if Time.get_ticks_usec() - t0 >= budget:
				laid[cc] = [i, ver]
				return
			var x: int = cc.x * 16 + (i & 15)
			var z: int = cc.y * 16 + (i >> 4)
			i += 1
			if (not part or not _covered(squares, x, z)) and a.world.filled.has(cc):
				set_cells(a.world, x, z, 0)
		if part:
			laid[cc] = [256, ver]
		else:
			laid.erase(cc)


static func _step_player(a: GameAuthority, pid: int, t0: int, budget: int) -> void:
	var c := cfg()
	var p: Vector3 = a.players[pid]["pos"]
	var hours := a.clock.hours
	var st: Dictionary = a.surge.get(pid, {})
	if st.is_empty() or hours - float(st["at"]) >= float(c["update_h"]) or hours < float(st["at"]):
		var d := Sea.shore_dist(a.world, p.x, p.z)
		var near := is_finite(d) and absf(d) <= float(c["coast_near_m"])
		if not near and (st.is_empty() or (int(st["n_sea"]) == 0 and int(st["n_land"]) == 0 and int(st["i"]) < 0)):
			a.surge.erase(pid)   # nothing laid round here: nothing to do away from the coast
			return
		var s := 0.0
		var tide := 0.0
		var inland := Vector2.ZERO
		if near:
			inland = landward(a.world, p.x, p.z)
			var where := Weather.place(a.world, p)
			s = surge_m(hours, where, inland)
			tide = Sea.tide_m(hours) if not Climate.is_fixed() else 0.0
			_warn(a, pid, hours, s + tide, where, inland, st)
		var centre := Vector2i(snappedi(floori(p.x), 8), snappedi(floori(p.z), 8))
		if not near and st.has("centre"):
			centre = st["centre"]   # drain where it was laid
		# The flood on land stands at surge plus tide; the sea's columns are
		# drawn lowered by the tide (Sea.surface_shift), so they take the
		# tide's cells more to meet it level.
		# Whole blocks only: water filling just the lower half of a block is
		# drawn as a bank all round, white with lapping foam (the first
		# pictures; ChunkMesher._water_corner), so the level goes in 1 m
		# steps, rounded.
		var n_land := maxi(0, roundi(s + tide)) * 2
		var n_sea := 0 if n_land == 0 else n_land + roundi(-tide) * 2
		var changed: bool = st.is_empty() or n_sea != int(st["n_sea"]) or n_land != int(st["n_land"]) or centre != st["centre"]
		st["at"] = hours
		st["surge"] = s
		st["level"] = s + tide
		if changed:
			st["n_sea"] = n_sea
			st["n_land"] = n_land
			st["centre"] = centre
			st["r"] = int(c["player_reach_m"])
			st["i"] = 0   # walk the square again
			a.surge["ver"] = int(a.surge.get("ver", 0)) + 1   # the drain looks again
		a.surge[pid] = st
	if int(st.get("i", -1)) < 0:
		return
	if _walk_some(a, st, t0, budget):
		st["i"] = -1
		if bool(st.get("wet_seen", false)):
			wreck(a, st["centre"], int(st["r"]))
		for k in ["wet_seen", "queue", "seen", "phase"]:
			st.erase(k)


## One frame of a walk round a player, in three parts so only land the sea
## can reach floods (question 4813): the sea's columns in the square
## (phase 0), then out from them over the land column by column while it
## lies under the water (1), then the rest of the land, dried (2). True when
## the walk is done.
static func _walk_some(a: GameAuthority, st: Dictionary, t0: int, budget: int) -> bool:
	var w := a.world
	var r := int(st["r"])
	var side := r * 2 + 1
	var centre: Vector2i = st["centre"]
	var n_land := int(st["n_land"])
	var n_sea := int(st["n_sea"])
	if not st.has("phase"):
		st["phase"] = 0
		st["queue"] = []
		st["seen"] = {}
	var queue: Array = st["queue"]
	var seen: Dictionary = st["seen"]
	var taper := float(cfg()["sea_taper_m"])
	while true:
		if Time.get_ticks_usec() - t0 >= budget:
			return false
		var phase := int(st["phase"])
		if phase == 1:
			if queue.is_empty():
				st["phase"] = 2
				st["i"] = 0
				continue
			var q: Vector2i = queue.pop_back()
			if seen.has(q):
				continue
			seen[q] = true
			if _kind(w, q.x, q.y) != 2 or not set_cells(w, q.x, q.y, n_land):
				continue
			_note_wet(a, st, q)
			for nb in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var o: Vector2i = q + nb
				if absi(o.x - centre.x) <= r and absi(o.y - centre.y) <= r and not seen.has(o):
					queue.append(o)
			continue
		var i := int(st["i"])
		if i >= side * side:
			if phase == 2:
				return true
			st["phase"] = 1
			continue
		st["i"] = i + 1
		var x := centre.x - r + i % side
		var z := centre.y - r + i / side
		if phase == 2:
			if not seen.has(Vector2i(x, z)) and _kind(w, x, z) == 2:
				set_cells(w, x, z, 0)
			continue
		if _kind(w, x, z) != 1:
			continue
		var d := Sea.shore_dist(w, x + 0.5, z + 0.5)
		var n := ceili(n_sea * 0.5 * clampf(1.0 + d / taper, 0.0, 1.0)) * 2
		if set_cells(w, x, z, n):
			_note_wet(a, st, Vector2i(x, z))
		if n_land > 0:
			for nb in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var o: Vector2i = Vector2i(x, z) + nb
				if absi(o.x - centre.x) <= r and absi(o.y - centre.y) <= r:
					queue.append(o)
	return false


static func _note_wet(a: GameAuthority, st: Dictionary, col: Vector2i) -> void:
	st["wet_seen"] = true
	var cc := Vector2i(col.x >> 4, col.y >> 4)
	if not _laid(a).has(cc):
		_laid(a)[cc] = [256, int(a.surge.get("ver", 0))]


## What block column (x, z) is to the surge: 1 the sea (within sea_taper_m
## of the shore, at the sea's generated level), 2 the shore it can flood
## (out to land_reach_m, no river or pond above the sea there), 0 neither or
## not filled.
static func _kind(world: VoxelWorld, x: int, z: int) -> int:
	if not world.filled.has(Vector2i(x >> 4, z >> 4)):
		return 0
	var c := cfg()
	var d := Sea.shore_dist(world, x + 0.5, z + 0.5)
	if not is_finite(d) or d > float(c["land_reach_m"]) or d < -float(c["sea_taper_m"]):
		return 0
	var top := world.water_surface(x, z)
	if d < 0.0:
		return 1 if top == Basins.SEA_LEVEL else 0
	return 0 if top > Basins.SEA_LEVEL else 2


## Water in the cells 1..n over the sea's generated top of block column
## (x, z), air above that up to max_cells, wherever those cells are air or
## water (ground and pieces stay). Quiet edits that keep each chunk's
## `modified`. True when any surge water stands there now.
static func set_cells(world: VoxelWorld, x: int, z: int, n: int) -> bool:
	var base := base_cell()
	var most := int(cfg()["max_cells"])
	n = clampi(n, 0, most)
	var any := false
	for j in range(1, most + 1):
		var my := base + j
		var want := VoxelDefs.WATER if j <= n else VoxelDefs.AIR
		for k in 4:
			var mx := x * 2 + (k & 1)
			var mz := z * 2 + (k >> 1)
			var m := world.get_micro(mx, my, mz)
			if m == VoxelDefs.WATER and j <= n:
				any = true
			if m == want or not (m == VoxelDefs.AIR or m == VoxelDefs.WATER):
				continue
			_put(world, mx, my, mz, want)
			if want == VoxelDefs.WATER:
				any = true
	return any


static func _put(world: VoxelWorld, mx: int, my: int, mz: int, m: int) -> void:
	var ch := world.chunk_at(Vector3i(mx >> 5, my >> 5, mz >> 5))
	if ch == null:
		return
	var was := ch.modified
	var quiet := world.quiet_edits
	world.quiet_edits = true   # not a player's edit: no water, dam or regrowth checks
	world.set_micro(mx, my, mz, m)
	world.quiet_edits = quiet
	ch.modified = was


## Is this place under the surge's water (a water cell over the sea's
## generated top, on the shore)?
static func flooded(world: VoxelWorld, pos: Vector3) -> bool:
	var my := floori((pos.y + 0.1) * 2.0)
	if my <= base_cell() or my > base_cell() + int(cfg()["max_cells"]):
		return false
	return world.get_micro(floori(pos.x * 2.0), my, floori(pos.z * 2.0)) == VoxelDefs.WATER


## What the flood does in the square walked round `centre` (block x, z):
## fires under it go out, loose things on the ground under it wash off,
## wash_keep of them (by their id) thrown up landward where the water ends,
## the rest gone with the sea.
static func wreck(a: GameAuthority, centre: Vector2i, r: int) -> void:
	var c := cfg()
	var from := Vector3(centre.x, 0.0, centre.y)
	for f in a.entities.within_xz(from + Vector3(0.5, 0.0, 0.5), float(r), ["fire"]):
		if str(f.get("stage", "")) != "out" and flooded(a.world, f["pos"]):
			put_out(a, f)
	var corner := Vector2(centre.x - r, centre.y - r)
	for id in a.entities.item_ids_in_square(corner, r * 2.0 + 1.0):
		var e := a.entities.get_entity(id)
		if e.is_empty() or not flooded(a.world, e["pos"]):
			continue
		var keep := float(posmod(hash(int(id) * 7919 + 17), 1000)) / 1000.0 < float(c["wash_keep"])
		var to := wrack_spot(a.world, e["pos"]) if keep else Vector3.INF
		if to == Vector3.INF:
			a.entities.remove(id)
		else:
			e["pos"] = to
			a.entities.moved(id)
			a.entities.changed(id)


## Put a fire out under the water (like the rain does: what it burned stays).
static func put_out(a: GameAuthority, f: Dictionary) -> void:
	if f.has("wild"):
		FireSpread.put_out(a, f)
		return
	f["stage"] = "out"
	f["stage_h"] = 0.0
	f["burn_h"] = 0.0
	f["heat_v"] = 0.0
	for k in ["burn_kg", "banked", "low_told", "kindle_eff", "kindle_n", "rain_h"]:
		f.erase(k)
	a.entities.changed(int(f["id"]))


## Where a thing washed off at `pos` comes ashore: the first dry ground
## landward (up the distance to the shore) within wrack_search_m, on top of
## it. Vector3.INF when there is none.
static func wrack_spot(world: VoxelWorld, pos: Vector3) -> Vector3:
	var inland := landward(world, pos.x, pos.z)
	if inland == Vector2.ZERO:
		return Vector3.INF
	var reach := int(cfg()["wrack_search_m"])
	for k in range(1, reach + 1):
		var x := pos.x + inland.x * k
		var z := pos.z + inland.y * k
		var g := world.ground_height_at(x, z, pos.y + 6.0)
		var p := Vector3(x, g, z)
		if is_finite(g) and not flooded(world, p) and world.get_micro(floori(x * 2.0), floori((g + 0.1) * 2.0), floori(z * 2.0)) != VoxelDefs.WATER:
			return p
	return Vector3.INF


## Warn a player near the coast an hour ahead (warn_ahead_h) when the sea
## will stand warn_m over high tide and doesn't yet, once a storm
## (warn_again_h).
static func _warn(a: GameAuthority, pid: int, hours: float, now_m: float, where: Dictionary, inland: Vector2, st: Dictionary) -> void:
	var c := cfg()
	if now_m >= float(c["warn_m"]) * 0.5:
		return
	if hours - float(st.get("warned", -1e9)) < float(c["warn_again_h"]):
		return
	var p: Vector3 = a.players[pid]["pos"]
	if absf(Sea.shore_dist(a.world, p.x, p.z)) > float(c["warn_near_m"]):
		return
	var ahead := hours + float(c["warn_ahead_h"])
	var later := surge_m(ahead, where, inland) + (Sea.tide_m(ahead) if not Climate.is_fixed() else 0.0)
	if later < float(c["warn_m"]):
		return
	st["warned"] = hours
	a.feedback.emit(pid, "The sea is rising with the storm. Move fires and loose things off the low shore.")
