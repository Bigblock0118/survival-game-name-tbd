class_name Flotsam
extends RefCounted
## Driftwood and wrack thrown up on the beach by a gale (asked for by Kyle,
## 2026-12-24, question 4950; numbers in data/climate.json "flotsam").
##
## Event-driven, never ticking far land: every curing pass (GameAuthority
## _cure_pass) each player near a sea shore asks when the last gale at their
## place blew itself out (Weather's wind, from the clock alone). If the
## shore square they stand by hasn't had its wash for that gale (a.work, so
## saved and kept the same in co-op), the sea's leavings are laid along the
## tide line round them: driftwood (soaked, so green until it dries in a
## woodpile), sticks, heaps of wrack (bladderwrack, kelp), sometimes bones
## and now and then a whole barkless log. A square never visited gets the
## last gale's wash when a player first comes by, as long as that gale is
## within look_back_h; older gales are gone.

const WORK := "flotsam"


static func cfg() -> Dictionary:
	return GameData.climate("flotsam")


static func square_of(c: Dictionary, p: Vector3) -> Vector2i:
	var m := float(c["square_m"])
	return Vector2i(floori(p.x / m), floori(p.z / m))


static func key_of(sq: Vector2i) -> String:
	return GameAuthority.work_key(WORK, Vector3i(sq.x, 0, sq.y))


## Is the wind at weather report `w` a gale for washing things up?
static func is_gale(c: Dictionary, w: Dictionary) -> bool:
	return float(w.get("wind", 0.0)) >= float(c["gale_wind"])


## The game hour the last gale at `pos` blew itself out (the first calm hour
## after it), within look_back_h before `hours`; -1 with none, or while one
## is still blowing.
static func last_gale_h(world: VoxelWorld, pos: Vector3, hours: float) -> float:
	if Climate.is_fixed():
		return -1.0   # no weather in a fixed climate (tests call wash)
	var c := cfg()
	var where := Weather.place(world, pos)
	var h := floorf(hours)
	if is_gale(c, Weather.at(h, where)):
		return -1.0   # still blowing: wait for it to pass
	var calm := h
	var stop := hours - float(c["look_back_h"])
	h -= 1.0
	while h >= stop:
		if is_gale(c, Weather.at(h, where)):
			return calm
		calm = h
		h -= 1.0
	return -1.0


## Curing pass (host only): lay each shore square's wash once per gale.
static func step(a: GameAuthority) -> void:
	if a.clock == null or a.world == null:
		return
	var c := cfg()
	var done := {}
	for pid in a.players:
		var p: Vector3 = a.players[pid]["pos"]
		var d := Sea.shore_dist(a.world, p.x, p.z)
		if d == INF or absf(d) > float(c["near_shore_m"]):
			continue
		var sq := square_of(c, p)
		if done.has(sq):
			continue
		done[sq] = true
		var gale := last_gale_h(a.world, p, a.clock.hours)
		if gale >= 0.0:
			wash_once(a, p, sq, gale)


## Lay square `sq`'s wash for the gale that ended at `gale_h`, unless it has
## had it (or a later one's) already. Returns the ids laid.
static func wash_once(a: GameAuthority, p: Vector3, sq: Vector2i, gale_h: float) -> Array:
	var key := key_of(sq)
	if a.work.has(key) and float(a.work[key]) >= gale_h - 0.001:
		return []
	a.work[key] = gale_h
	return wash(a, p, sq, gale_h)


## Is (x, z) a spot on the tide line to lay something: beach sand just above
## high water, in land already made (never fills a column), with air above.
## Returns the ground's top in metres, or NAN.
static func tide_line_y(world: VoxelWorld, c: Dictionary, x: float, z: float) -> float:
	if not world.filled.has(Vector2i(floori(x) >> 4, floori(z) >> 4)):
		return NAN
	var line: Array = c["line_m"]
	var sd := Sea.shore_dist(world, x, z)
	if sd < float(line[0]) or sd > float(line[1]):
		return NAN
	var y := world.ground_height_at(x, z, float(Basins.SEA_LEVEL + 6))
	var b := world.get_block(floori(x), floori(y - 0.25), floori(z))
	if b != VoxelDefs.SAND and b != VoxelDefs.LOOSE_SAND and VoxelDefs.material_name(b) != "sand":
		return NAN
	var above := world.get_block(floori(x), floori(y + 0.25), floori(z))
	if above == VoxelDefs.WATER or VoxelDefs.is_solid(above):
		return NAN
	return y


## Lay one gale's wash round `p` (the square `sq`'s own nearest shore).
## Returns the ids of what was laid.
static func wash(a: GameAuthority, p: Vector3, sq: Vector2i, gale_h: float) -> Array:
	var c := cfg()
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sq.x, sq.y, int(gale_h), a.world.world_seed, WORK])
	var shore := Sea.nearest_shore(a.world, Vector2(p.x, p.z), 1)
	if shore.x == INF:
		return out
	var spread := float(c["spread_m"])
	var spots: Array = []
	var tries := int(c["tries"])
	for i in tries * 4:
		if i >= tries and not spots.is_empty():
			break   # (longer only where the tide line is thin: a steep beach)
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread
		var x := shore.x + cos(ang) * r
		var z := shore.y + sin(ang) * r
		var y := tide_line_y(a.world, c, x, z)
		if not is_nan(y):
			spots.append(Vector3(x, y, z))
	if spots.is_empty():
		return out
	var n := 0
	for pick in c["picks"]:
		var pd: Dictionary = pick
		if rng.randf() >= float(pd.get("chance", 1.0)):
			continue
		var nr: Array = pd["n"]
		var cr: Array = pd["count"]
		for k in rng.randi_range(int(nr[0]), int(nr[1])):
			var at: Vector3 = spots[n % spots.size()]
			n += 1
			var choices: Array = []
			if pd.has("condition"):
				choices = [{"condition": str(pd["condition"])}]
			var st := Quality.make_stack(str(pd["item"]), rng.randi_range(int(cr[0]), int(cr[1])), choices)
			out.append(a._spawn_item(st, at + Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))))
	if rng.randf() < float(c["log_chance"]):
		var at: Vector3 = spots[n % spots.size()]
		var species: Array = c["log_species"]
		var lr: Array = c["log_length_m"]
		var rr: Array = c["log_radius_m"]
		var radius := snappedf(rng.randf_range(float(rr[0]), float(rr[1])), 0.01)
		var dir_ang := rng.randf() * TAU
		out.append(a.entities.add({"type": "log", "species": str(species[rng.randi() % species.size()]), "condition": "green",
			"pos": at + Vector3(0.0, radius, 0.0), "dir": Vector3(cos(dir_ang), 0.0, sin(dir_ang)),
			"length": snappedf(rng.randf_range(float(lr[0]), float(lr[1])), 0.25), "radius": radius, "bark": 0, "drift": true}, true))
	return out
