class_name Strandings
extends RefCounted
## A dead whale washed up on a beach (asked for by Kyle, 2026-12-24: "whales:
## seen far out, sometimes washing up on the shore as a huge source of meat,
## blubber and bone"). Stone Age coast people didn't hunt whales from the
## shore; they took the ones the sea brought them. Once each game day, for
## each player within sea_within_m of the sea, a roll of chance_per_day
## (after_storm_chance when the day before brought a thunderstorm or a gale:
## whales wash up after storms, Kyle, 2026-12-24) puts
## a whale carcass (a "carcass" entity of a species with "spawns": false)
## on a beach near_m from them, already going off a little, and the players
## within news_m hear the gulls crowding over it. It is butchered like any
## carcass (Butchery), in many steps, and rots where it lies.
##
## Host only (GameAuthority.tick; a co-op client steps nothing). The day last
## rolled isn't saved: a loaded game rolls again from the next day on, so a
## reload never brings a second whale the same day. Numbers in
## data/animals.json "strandings".

const META := "strandings_day"
const SALT := 9431


static func cfg() -> Dictionary:
	return Animals.cfg("strandings")


## Roll the day's strandings once the game day changes.
static func step(a: GameAuthority) -> void:
	var day := int(floor(a.clock.hours / 24.0))
	if not a.has_meta(META):
		a.set_meta(META, day)
		return
	if int(a.get_meta(META)) == day:
		return
	a.set_meta(META, day)
	var c := cfg()
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue
		var pp: Vector3 = a.players[pid]["pos"]
		if Sea.shore_dist(a.world, pp.x, pp.z) > float(c.get("sea_within_m", 300.0)):
			continue
		var chance := float(c.get("chance_per_day", 0.03))
		if stormy_day(a, pp, float(day - 1) * 24.0):
			chance = float(c.get("after_storm_chance", 0.25))   # whales wash up after storms (Kyle, 2026-12-24)
		if WorldGenerator.hash3(day, int(pid), a.world.world_seed, SALT) < chance:
			strand_near(a, pid, day)


## Was the day starting at game hour `from_h` stormy at `pos`: a
## thunderstorm (Weather.storminess) or a gale (Wind mean of gale_ms or more)
## at any of its sample hours? Whales wash up most after storms (asked for
## by Kyle, 2026-12-24).
static func stormy_day(a: GameAuthority, pos: Vector3, from_h: float) -> bool:
	var c := cfg()
	var where := Weather.place(a.world, pos)
	var lat := Climate.latitude_at(a.world, pos)
	var step := float(c.get("storm_sample_h", 2.0))
	var h := from_h
	while h < from_h + 24.0:
		if Weather.storminess(Weather.report(h, lat, where)) > 0.0:
			return true
		if float(Wind.at(h, where)["mean_ms"]) >= float(c.get("gale_ms", 14.0)):
			return true
		h += step
	return false


## Put a stranded whale on a beach near player pid. Returns its entity id, or
## -1 when no beach was found near them.
static func strand_near(a: GameAuthority, pid: int, salt := 0, near: Array = []) -> int:
	var c := cfg()
	var pp: Vector3 = a.players[pid]["pos"]
	var p = beach_spot(a, pp, salt, near)
	if p == null:
		return -1
	var spot: Vector3 = p
	var kinds: Array = c.get("species", ["minke_whale"])
	var sp := str(kinds[int(WorldGenerator.hash3(salt, 2, 0, SALT) * kinds.size()) % kinds.size()])
	# Lying along the shore: across the way down to the sea.
	var down := _seaward(a, spot)
	var ss: Array = c.get("spoil_start", [0.1, 0.6])
	var e := {"type": "carcass", "species": sp, "kind": str(Animals.spec(sp)["carcass"]), "pos": spot,
		"yaw": atan2(down.x, down.y) + PI * 0.5, "step": 0, "work": 0, "stranded": true,
		"spoil": lerpf(float(ss[0]), float(ss[1]), WorldGenerator.hash3(salt, 3, 0, SALT))}
	var id := a.entities.add(e)
	CarcassGulls.spawn_flock(a, e, CarcassGulls.flock_size(id))   # the gulls are there already (Kyle)
	var news := float(c.get("news_m", 260.0))
	for q in a.players:
		var qp: Vector3 = a.players[q]["pos"]
		if qp.distance_to(spot) <= news:
			a.feedback.emit(q, "Gulls are crowding and crying over the shore to the %s: something big has washed up."
				% ProgressHints.direction_word(qp, Vector2(spot.x, spot.z)))
	return id


## Debug (F6, asked for by Kyle, 2026-12-24): wash a whale up on the
## nearest beach now, a few tries closer in first, then farther out.
## Returns the carcass id, or -1 with a message when no beach is near.
static func debug_strand(a: GameAuthority, pid: int) -> int:
	var base := int(a.clock.hours * 60.0)
	for r in [[8.0, 40.0], [8.0, 90.0], [8.0, 150.0]]:
		for k in 4:
			var id := strand_near(a, pid, base * 16 + k, r)
			if id >= 0:
				return id
	a.feedback.emit(pid, "No beach within %s. Go to the nearest sea shore first (F6, Player)." % Units.length(150.0, 0))
	return -1


## A beach spot near_m from `from`: dry land a few metres up from the sea's
## edge, in land already made, or null after `tries` tries. `near` overrides
## the distance range (the F6 button looks closer in).
static func beach_spot(a: GameAuthority, from: Vector3, salt := 0, near: Array = []) -> Variant:
	var c := cfg()
	var nm: Array = near if near.size() == 2 else c.get("near_m", [40.0, 150.0])
	var w := a.world
	for t in int(c.get("tries", 32)):
		var ang := WorldGenerator.hash3(salt, t, 0, SALT + 1) * TAU
		var d := lerpf(float(nm[0]), float(nm[1]), WorldGenerator.hash3(salt, t, 1, SALT + 1))
		var x := from.x + cos(ang) * d
		var z := from.z + sin(ang) * d
		var sd := Sea.shore_dist(w, x, z)
		if sd < 1.0 or sd > 7.0:
			continue
		if not w.in_map_xz(floori(x), floori(z)):
			continue
		if not w.region_ready(Vector2i(floori(x / VoxelDefs.CHUNK), floori(z / VoxelDefs.CHUNK))):
			continue   # land still being made
		if w.gen_height(floori(x), floori(z)) < 0:
			continue   # its column data isn't made yet: don't make it now
		var g := w.ground_height_at(x, z, float(w.size_blocks.y) - 1.0)
		var p := Vector3(x, g, z)
		if Animals._water_at(a, p + Vector3(0, 0.1, 0)):
			continue
		if g > float(Basins.SEA_LEVEL) + 3.0:
			continue   # up a bank or a dune, not where the sea leaves things
		return p
	return null


## The way down to the sea from a beach spot (x, z), unit length.
static func _seaward(a: GameAuthority, p: Vector3) -> Vector2:
	var e := 2.0
	var gx := Sea.shore_dist(a.world, p.x + e, p.z) - Sea.shore_dist(a.world, p.x - e, p.z)
	var gz := Sea.shore_dist(a.world, p.x, p.z + e) - Sea.shore_dist(a.world, p.x, p.z - e)
	var v := -Vector2(gx, gz)
	return v.normalized() if v.length() > 0.0001 else Vector2.RIGHT
