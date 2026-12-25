class_name Lightning
extends RefCounted

## Lightning that strikes the ground (Block, 2026-12-18; first draft). In a
## thunderstorm, the land is cut into cells (`cell_m`); each game minute a
## cell may take a strike at a point in it, worked out from the clock and the
## world seed alone (like Weather.lightning), so co-op players agree.
## Block's rule: a strike hits any block or object standing more than
## `min_height_m` (4 m) above the ground near where it comes down, the
## tallest first (`attract_m` round the point); if what it hits can burn
## (FireSpread's lists: trees, thatch, wattle, posts, woodpiles, wood lying
## about...), it catches fire as a wild fire. Nothing that tall: it goes into
## the ground and nothing happens. Lightning never hits players (Block,
## question 351).
##
## The far flashes of Weather.lightning (250 m and beyond) stay look and
## sound only; these ground strikes are the ones within `reach_m` of a player.
## Numbers in data/climate.json "storms" "ground".
##
## Seen often, burning seldom (Block, question 550): strikes come down often
## enough to watch in a storm, but only a `fire_share` of them can start a
## fire, and at most `fires_per_hour` (one) a game hour sets anything alight.
## A strike is thrown out of its storm by up to `throw_m` (the storm is
## read where it was thrown from), so now and then one lands ahead of the
## rain. One with nothing tall to hit sets the dry tall grass where it lands
## alight, but only where no rain is falling and the ground is dry
## (`grass_dry_below`; Block, question 551); those count toward the hourly
## cap too.

const SALT := 9311
## Entity types a strike can hit (players, animals, fires and blood never).
const OBJECT_TYPES := ["tree", "item", "storage", "rack", "woodpile", "trap", "beehive", "vessel", "mortar",
	"workpiece", "log", "stump", "carcass", "light", "pounding"]


static func cfg() -> Dictionary:
	return Weather.cfg("storms")["ground"]


## The strike in cell `cell` during game minute `minute`, if any:
## {"t" game hours, "x", "z", "power" 0-1, "cell", "fire_roll" 0-1}, or {}.
## Cheap when there is none: the weather is only read when its roll could
## pass, at the storm it was thrown from (up to throw_m away).
static func strike_in(world, cell: Vector2i, minute: int) -> Dictionary:
	if Climate.is_fixed():
		return {}
	var c := cfg()
	var ws := Climate.weather_seed()
	var roll := WorldGenerator.hash3(cell.x * 7919 + minute, cell.y, SALT, ws)
	var chance := float(c["chance"])
	if roll >= chance:
		return {}
	var size := float(c["cell_m"])
	var x := (cell.x + WorldGenerator.hash3(cell.x, cell.y * 31 + minute, SALT + 1, ws)) * size
	var z := (cell.y + WorldGenerator.hash3(cell.x * 13 + minute, cell.y, SALT + 2, ws)) * size
	var t0 := float(minute) / 60.0
	var ang := WorldGenerator.hash3(cell.x + minute, cell.y * 17, SALT + 3, ws) * TAU
	var u := WorldGenerator.hash3(cell.x * 5, cell.y + minute, SALT + 4, ws)
	var throw := float(c.get("throw_m", 0.0)) * u * u
	var where := Weather.place(world, Vector3(x + cos(ang) * throw, 0.0, z + sin(ang) * throw))
	var s := Weather.storminess(Weather.report(t0, float(where["lat"]), where))
	if roll >= chance * s:
		return {}
	return {"t": t0 + WorldGenerator.hash3(minute, cell.x, cell.y + SALT, ws) / 60.0, "x": x, "z": z,
		"power": 0.6 + 0.4 * WorldGenerator.hash3(cell.y, minute, cell.x + SALT, ws), "cell": cell,
		"fire_roll": WorldGenerator.hash3(minute * 3, cell.y, cell.x + SALT + 5, ws)}


## Every strike during game minute `minute` in the cells within `reach` m of
## `centre` (across the ground), nearest cell rows first.
static func strikes_near(world, centre: Vector3, reach: float, minute: int) -> Array:
	var out := []
	if Climate.is_fixed():
		return out
	var size := float(cfg()["cell_m"])
	var r := ceili(reach / size)
	var k := Vector2i(floori(centre.x / size), floori(centre.z / size))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell := k + Vector2i(dx, dz)
			var s := strike_in(world, cell, minute)
			if s.is_empty():
				continue
			if Vector2(float(s["x"]) - centre.x, float(s["z"]) - centre.z).length() <= reach:
				out.append(s)
	return out


## Top of the ground at column (x, z): the generated surface, or the water
## over it (a strike over water needs something 4 m above the water).
static func ground_y(world, x: int, z: int) -> float:
	var g: int = world.gen_height(x, z)
	return float(maxi(g, world.water_surface(x, z)) + 1)


## What a strike coming down at (x, z) hits: the tallest block or object more
## than min_height_m above the ground within attract_m, nearest first among
## equals. {"kind": "block" | entity type, "top" (y), "at" (Vector3i, block)
## or "id" (entity), "pos" (where it lands)}, or {} (it goes into the ground).
## Reads only; the authority and the weather look both call it.
static func target(world, entities, x: float, z: float) -> Dictionary:
	var c := cfg()
	var attract := float(c["attract_m"])
	var min_h := float(c["min_height_m"])
	var scan := int(c["scan_m"])
	var best := {}
	var best_top := -INF
	var best_d := INF
	var r := ceili(attract)
	var bx := floori(x)
	var bz := floori(z)
	var tops := {}   # chunk -> its highest layer that isn't all air (`_layer_top`)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cx := bx + dx
			var cz := bz + dz
			var d := Vector2(cx + 0.5 - x, cz + 0.5 - z).length()
			if d > attract or not world.in_map_xz(cx, cz) or world.gen_height(cx, cz) < 0:
				continue
			# A chunk column no one has filled yet holds only what the
			# generator lays, nothing that stands over min_h above the
			# ground: reading its blocks would fill it on this thread. The
			# look reads strikes up to 768 m away, so a storm filled whole
			# columns there (and built regions) in one frame: 140 to 270 ms
			# a strike in Block's storm F10 run (the spike pass, 2026-12-23).
			if not world.filled.has(Vector2i(cx >> 4, cz >> 4)):
				continue
			var g := ground_y(world, cx, cz)
			var lo := int(g + min_h)   # a block at this y has its top over min_h
			# The highest block in the column within the scan. Layers of a
			# chunk over its highest block that isn't air are skipped whole:
			# reading every block of the 41 by 41 columns took 100 to 170 ms
			# a strike on the cloud machine, most of it air.
			var y := lo + scan
			while y >= lo:
				var top_y := (y >> 4) * 16 + _layer_top(world, Vector3i(cx >> 4, y >> 4, cz >> 4), tops)
				if y > top_y:
					y = top_y
					continue
				if not world.in_bounds_block(cx, y, cz):
					y -= 1
					continue
				var s: int = world.get_block(cx, y, cz)
				y -= 1
				if s == VoxelDefs.AIR or s == VoxelDefs.WATER:
					continue
				var top := float(y + 2)
				if top > best_top or (top == best_top and d < best_d):
					best_top = top
					best_d = d
					best = {"kind": "block", "top": top, "at": Vector3i(cx, y + 1, cz), "pos": Vector3(cx + 0.5, top, cz + 0.5)}
				break
	if entities != null:
		for e in entities.within_xz(Vector3(x, 0.0, z), attract, OBJECT_TYPES):
			var ep: Vector3 = e["pos"]
			var top := ep.y + (float(e.get("height", 0.0)) if str(e["type"]) == "tree" else 0.3)
			if top - ground_y(world, floori(ep.x), floori(ep.z)) <= min_h:
				continue
			var d := Vector2(ep.x - x, ep.z - z).length()
			if top > best_top or (top == best_top and d < best_d):
				best_top = top
				best_d = d
				best = {"kind": str(e["type"]), "top": top, "id": int(e["id"]), "pos": Vector3(ep.x, top, ep.z)}
	return best


## The highest layer (0 to 15) of chunk `cc` with a block that isn't air,
## -1 when it is all air (or outside the world), 15 when its palette doesn't
## start with air; kept in `tops` for the rest of one `target` call.
static func _layer_top(world, cc: Vector3i, tops: Dictionary) -> int:
	if tops.has(cc):
		return int(tops[cc])
	var top := -1
	var ch: ChunkData = world.chunk_at(cc)
	if ch != null and not ch.is_all_air():
		top = 15
		if ch.identity > VoxelDefs.AIR:   # palette index 0 is air
			var air := PackedByteArray()
			air.resize(256)
			while top >= 0 and ch.blocks.slice(top * 256, top * 256 + 256) == air:
				top -= 1
	tops[cc] = top
	return top


## A strike at (x, z) on the authority: what it hits, and whether that
## catches fire (through FireSpread.ignite, so it burns, spreads, warms and
## goes out in rain like any wild fire). With nothing tall to hit, the dry
## tall grass where it lands (grass_candidate). `fire_roll` (0-1, from
## strike_in) must come under fire_share, and no other strike may have
## started a fire this game hour (question 550). Returns {"hit": target or
## {}, "fire": fire id or -1, "grass": true when it landed in grass}.
## Players near hear about it.
static func strike(a: GameAuthority, x: float, z: float, fire_roll := 0.0) -> Dictionary:
	var hit := target(a.world, a.entities, x, z)
	var out := {"hit": hit, "fire": -1}
	var cand := {}
	if hit.is_empty():
		cand = grass_candidate(a, x, z)
		if cand.is_empty():
			return out   # into bare or wet ground: nothing happens
		out["grass"] = true
	else:
		cand = candidate(a, hit)
	if not cand.is_empty() and may_light(a, fire_roll) and not FireSpread.burning_keys(a).has(cand["key"]):
		out["fire"] = FireSpread.ignite(a, cand)
		if int(out["fire"]) >= 0:
			a.set_meta(FIRE_HOUR_KEY, hour_now(a))
	if not hit.is_empty():
		_tell(a, hit, int(out["fire"]) >= 0)
	elif int(out["fire"]) >= 0:
		_tell(a, {"kind": "grass", "pos": cand["pos"]}, true)
	return out


## Authority meta: the game hour a strike last started a fire. Saved with
## the world (`to_save`), so a load doesn't give the hour a second fire.
const FIRE_HOUR_KEY := "lightning_fire_hour"
## Authority meta: the last game minute whose strikes were handled. Never
## saved (the strikes are a function of the clock), and dropped on a load,
## so an F9 back to an earlier hour doesn't skip the strikes until then.
const MINUTE_KEY := "lightning_minute"


## What the save keeps: the hour of the last fire a strike started.
static func to_save(a: GameAuthority) -> Dictionary:
	return {"fire_hour": int(a.get_meta(FIRE_HOUR_KEY, -1))}


static func from_save(a: GameAuthority, data: Variant) -> void:
	for k in [FIRE_HOUR_KEY, MINUTE_KEY]:
		if a.has_meta(k):
			a.remove_meta(k)
	if typeof(data) == TYPE_DICTIONARY and typeof((data as Dictionary).get("fire_hour")) in [TYPE_INT, TYPE_FLOAT]:
		var h := int((data as Dictionary)["fire_hour"])
		if h >= 0:
			a.set_meta(FIRE_HOUR_KEY, h)


static func hour_now(a: GameAuthority) -> int:
	return floori(a.clock.hours) if a.clock != null else 0


## May a strike with this roll start a fire now: under fire_share, and the
## hour's fire (fires_per_hour, one) not yet spent (Block, question 550).
static func may_light(a: GameAuthority, fire_roll: float) -> bool:
	var c := cfg()
	if fire_roll >= float(c.get("fire_share", 1.0)):
		return false
	if int(c.get("fires_per_hour", 1)) <= 0:
		return false
	return int(a.get_meta(FIRE_HOUR_KEY, -1)) != hour_now(a)


## The tall grass where a strike with nothing tall to hit lands, as a
## FireSpread candidate, or {} when there is none or it is wet: rain falling
## on that spot, lying snow, or ground still wet from rain (Block, question
## 551: dry grass catches only where there is no rain).
static func grass_candidate(a: GameAuthority, x: float, z: float) -> Dictionary:
	var bx := floori(x)
	var bz := floori(z)
	if not a.world.filled.has(Vector2i(bx >> 4, bz >> 4)):
		return {}   # land no one has filled yet: reading it would fill it on this thread, a strike at a time
	var gy := TallGrass.stand_y(a.world, bx, bz)
	if gy < 0:
		return {}
	var hours := a.clock.hours if a.clock != null else 0.0
	var g := TallGrass.growth(a.grass, bx, bz, hours)
	if g < float(TallGrass.cfg()["min_growth"]):
		return {}
	var pos := Vector3(bx + 0.5, TallGrass.stand_base(a.world, bx, gy, bz), bz + 0.5)
	if not dry_spot(a, pos, hours):
		return {}
	return {"key": "g:%d,%d" % [bx, bz], "kind": "grass", "at": Vector3i(bx, gy, bz), "pos": pos,
		"catch": float(FireSpread.cfg()["grass"]["catch"]) * g}


## No rain falling at `pos`, no snow lying and the ground dry enough there.
static func dry_spot(a: GameAuthority, pos: Vector3, hours: float) -> bool:
	var where := Weather.place(a.world, pos)
	if float(Weather.at(hours, where)["precip"]) > 0.0:
		return false
	if Snow.lying_cm(a.world, pos, hours) > 0.0:
		return false
	return Weather.ground_wet(hours, where) < float(cfg().get("grass_dry_below", 0.3))


## The FireSpread candidate for what was hit, or {} when it can't burn.
static func candidate(a: GameAuthority, hit: Dictionary) -> Dictionary:
	if str(hit["kind"]) == "block":
		var b: Vector3i = hit["at"]
		var bd := FireSpread.block_def(a.world.get_block(b.x, b.y, b.z))
		if bd.is_empty():
			return {}
		return {"key": "b:%d,%d,%d" % [b.x, b.y, b.z], "kind": "block", "at": b,
			"pos": Vector3(b.x + 0.5, b.y + 0.1, b.z + 0.5), "catch": float(bd["catch"])}
	var e := a.entities.get_entity(int(hit["id"]))
	if e.is_empty():
		return {}
	var k := 0.0
	match str(e["type"]):
		"tree":
			k = FireSpread.tree_catch(e)
		"woodpile":
			k = FireSpread.woodpile_catch(e)
		"item":
			k = FireSpread.item_catch(GameAuthority.entity_stack(e))
	if k <= 0.0:
		return {}
	return {"key": "e:%d" % int(e["id"]), "kind": str(e["type"]), "id": int(e["id"]), "pos": e["pos"], "catch": k}


static func _tell(a: GameAuthority, hit: Dictionary, burning: bool) -> void:
	var tell := float(cfg()["tell_m"])
	var p: Vector3 = hit["pos"]
	var what := "a tree" if str(hit["kind"]) == "tree" else ("the dry grass" if str(hit["kind"]) == "grass" else "something standing tall")
	var text := "Lightning strikes %s nearby%s" % [what, ", and it catches fire!" if burning else "."]
	for pid in a.players:
		var pp: Vector3 = a.players[pid]["pos"]
		if Vector2(pp.x - p.x, pp.z - p.z).length() <= tell:
			a.feedback.emit(pid, text)


## Every ground strike since the last call, near any player (from
## Fires.step_all each game minute). A minute is handled once it is over;
## after a long jump only the last few minutes are (`catch_up_min`).
static func step_all(a: GameAuthority) -> void:
	if a.clock == null or Climate.is_fixed() or a.players.is_empty():
		return
	var now := floori(a.clock.hours * 60.0) - 1   # the last whole minute
	var last := int(a.get_meta(MINUTE_KEY, now - 1))
	if now <= last:
		return
	a.set_meta(MINUTE_KEY, now)   # never saved: the strikes are a function of the clock
	var reach := float(cfg()["reach_m"])
	for minute in range(maxi(last + 1, now - int(cfg()["catch_up_min"]) + 1), now + 1):
		var done := {}
		for pid in a.players:
			for s in strikes_near(a.world, a.players[pid]["pos"], reach, minute):
				if done.has(s["cell"]):
					continue
				done[s["cell"]] = true
				strike(a, float(s["x"]), float(s["z"]), float(s.get("fire_roll", 0.0)))
