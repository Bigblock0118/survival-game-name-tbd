extends RefCounted
## Smoke checks for how wolves hunt a player (WolfPacks; asked for by Kyle,
## 2026-12-28): they follow, surround, strike from behind one at a time, back
## off, wait beyond a fire and give up when half the pack is gone. Found by
## smoke_test.gd itself.

const DT := 0.05
## A flat floor in the air over the test site, DECK blocks either way, so trees,
## water and slopes don't decide where a wolf can go. Taken down at the end.
const DECK := 26
const DECK_UP := 24


static func run(t) -> void:
	print("-- wolf packs: follow, surround, strike from behind, back off")
	var a: GameAuthority = t.authority
	var site: Vector3i = t.main_site
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the wolf pack tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_hours := a.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_yaw := float(a.players[1].get("yaw", 0.0))
	var saved_vitals: Dictionary = (a.vitals(1) as Dictionary).duplicate(true)
	var was_frozen := a.survival_frozen
	a.survival_frozen = true
	var floor_y := site.y + DECK_UP
	_deck(a.world, site, floor_y, VoxelDefs.GRANITE)
	var at := Vector3(site.x + 0.5, floor_y + 1, site.z + 0.5)
	a.clock.hours = 24.0 * 9.0 + 22.0

	_follow_and_surround(t, a, at)
	_lone(t, a, at)
	_easy(t, a, at)
	_backs_off(t, a, at)
	_firelight(t, a, at)
	_gives_up(t, a, at)

	_clear(a)
	a.clock.hours = saved_hours
	a.vitals(1).merge(saved_vitals, true)
	a.players[1]["yaw"] = saved_yaw
	a.survival_frozen = was_frozen
	_deck(a.world, site, floor_y, VoxelDefs.AIR)
	t._stand(saved_pos)


## A pack that finds a player standing still and always looking the same way.
static func _follow_and_surround(t, a: GameAuthority, at: Vector3) -> void:
	var pack := _start(t, a, at, 3, 22.0)
	_run(a, pack, 6.0)
	var near := pack.map(func(o: Dictionary) -> float: return (o["pos"] as Vector3).distance_to(at))
	t.check(near.min() > 9.0 and pack.all(func(o: Dictionary) -> bool: return o["tac"] == "shadow"), "a pack first follows from a distance (nearest %s)" % Units.length(near.min()))
	t.check(Animals.describe(a, pack[0]).contains("following you"), "aiming at one says it is following you")
	var h0 := Survival.health(a.vitals(1))
	var bites := []
	var most_at_once := 0
	var gap := TAU
	for i in int(40.0 / DT):
		var before := Survival.health(a.vitals(1))
		_run(a, pack, DT)
		most_at_once = maxi(most_at_once, pack.filter(func(o: Dictionary) -> bool: return o["tac"] == "strike").size())
		if Survival.health(a.vitals(1)) < before:
			bites.append(pack.filter(func(o: Dictionary) -> bool: return o["bite_h"] == a.clock.hours).map(func(o: Dictionary) -> bool: return WolfPacks.faced(a, 1, o["pos"])))
			a.vitals(1)["health"] = 100.0
		if bites.is_empty() and pack.all(func(o: Dictionary) -> bool: return o["tac"] == "surround"):
			gap = minf(gap, _widest_gap(pack, at))
	t.check(rad_to_deg(gap) < 150.0, "then it closes in on every side (widest way out %d degrees)" % roundi(rad_to_deg(gap)))
	t.check(h0 >= 99.0 and bites.size() >= 2 and bites.size() <= 14, "and bites now and then (%d in 40 s)" % bites.size())
	t.check(not bites.is_empty() and bites.all(func(b: Array) -> bool: return b == [false]), "each bite is one wolf's, from where the player isn't looking (%s)" % str(bites))
	t.check(most_at_once == 1, "one wolf rushes in at a time (%d)" % most_at_once)


## A lone wolf isn't sure of itself while the player keeps facing it.
static func _lone(t, a: GameAuthority, at: Vector3) -> void:
	var one := _start(t, a, at, 1, 14.0)
	var first := -1.0
	for i in int(60.0 / DT):
		_look_at(a, one[0]["pos"])
		_run(a, one, DT)
		if Survival.health(a.vitals(1)) < 100.0:
			first = float(i) * DT
			break
	var least := float(WolfPacks.cfg()["shadow_s"]) + float(WolfPacks.cfg()["bold_s"])
	t.check(first >= least - 0.5, "a lone wolf you keep facing holds off for %d s, then dares (%.1f s)" % [roundi(least), first])
	one = _start(t, a, at, 1, 14.0)
	var turned := -1.0
	for i in int(60.0 / DT):
		_run(a, one, DT)
		if Survival.health(a.vitals(1)) < 100.0:
			turned = float(i) * DT
			break
	t.check(turned > 0.0 and turned < first, "with your back to it, it comes sooner (%.1f s)" % turned)


## No waiting for a player who runs or is badly hurt.
static func _easy(t, a: GameAuthority, at: Vector3) -> void:
	var one := _start(t, a, at, 1, 14.0)
	AnimalSenses.set_speed(a, 1, 6.8)
	_run(a, one, 0.5)
	t.check(one[0]["tac"] != "shadow", "running away sets it after you at once (%s)" % one[0]["tac"])
	AnimalSenses.set_speed(a, 1, 0.0)
	one = _start(t, a, at, 1, 14.0)
	a.vitals(1)["health"] = float(WolfPacks.cfg()["weak_health"]) - 5.0
	_run(a, one, 0.5)
	t.check(one[0]["tac"] != "shadow", "and so does being badly hurt")
	a.vitals(1)["health"] = 100.0


static func _backs_off(t, a: GameAuthority, at: Vector3) -> void:
	# Seen coming.
	var one := _start(t, a, at, 1, 14.0)
	var rushed := false
	for i in int(40.0 / DT):
		_run(a, one, DT)
		if one[0]["tac"] == "strike" and (one[0]["pos"] as Vector3).distance_to(at) > float(WolfPacks.cfg()["commit_m"]) + 0.5:
			rushed = true
			_look_at(a, one[0]["pos"])
			_run(a, one, DT * 2.0)
			break
	t.check(rushed and one[0]["tac"] == "back" and Animals.describe(a, one[0]).contains("backing off"), "turning to face a rush makes it break off (%s)" % one[0].get("tac", ""))
	# Hit once.
	one = _start(t, a, at, 1, 3.0)
	_run(a, one, DT)
	Animals.hurt(a, one[0], 1.0, 1)
	_run(a, one, 1.5)
	t.check(one[0]["state"] == "hunt" and (one[0]["pos"] as Vector3).distance_to(at) > 6.0, "a first hit makes it spring back, not leave (%s off)" % Units.length((one[0]["pos"] as Vector3).distance_to(at)))


static func _firelight(t, a: GameAuthority, at: Vector3) -> void:
	var pack := _start(t, a, at, 3, 14.0)
	var f := Fires.make_fire(at + Vector3(1.5, 0, 0))
	f["stage"] = "fuel"
	f["burn_h"] = 100.0
	var fid := a.entities.add(f)
	var closest := INF
	for i in int(45.0 / DT):
		_run(a, pack, DT)
		for o in pack:
			closest = minf(closest, (o["pos"] as Vector3).distance_to(f["pos"]))
	t.check(closest > float(Animals.spec("wolf")["fire_fear_m"]) - 0.3 and Survival.health(a.vitals(1)) >= 100.0,
		"by a burning fire the pack never comes in (nearest %s)" % Units.length(closest))
	t.check(rad_to_deg(_widest_gap(pack, f["pos"])) < 170.0, "it waits spread out round the light (widest gap %d degrees)" % roundi(rad_to_deg(_widest_gap(pack, f["pos"]))))
	a.entities.remove(fid)


static func _gives_up(t, a: GameAuthority, at: Vector3) -> void:
	var pack := _start(t, a, at, 3, 14.0)
	_run(a, pack, 1.0)
	a.entities.remove(int(pack[2]["id"]))
	_run(a, pack, 1.0)
	t.check(pack[0]["state"] == "hunt" and pack[1]["state"] == "hunt", "one of three gone, the pack hunts on")
	a.entities.remove(int(pack[1]["id"]))
	_run(a, pack, 1.0)
	t.check(pack[0]["state"] == "leave", "with half the pack gone the rest give up (%s)" % pack[0]["state"])


# --- helpers -----------------------------------------------------------------

static func _deck(w: VoxelWorld, site: Vector3i, y: int, m: int) -> void:
	for dz in range(-DECK, DECK + 1):
		for dx in range(-DECK, DECK + 1):
			w.set_block(site.x + dx, y, site.z + dz, m)


static func _clear(a: GameAuthority) -> void:
	for e in a.entities.typed("animal"):
		a.entities.remove(int(e["id"]))
	WolfPacks.plans(a).clear()


## `n` wolves together, `m` metres in front of the player at `at`.
static func _start(t, a: GameAuthority, at: Vector3, n: int, m: float) -> Array:
	_clear(a)
	t._stand(at)
	a.players[1]["yaw"] = 0.0
	a.vitals(1)["health"] = 100.0
	AnimalSenses.set_speed(a, 1, 0.0)
	var pack := []
	for i in n:
		var p := at + Vector3(float(i) * 1.5, 0, -m)
		p.y = a.world.ground_height_at(p.x, p.z, at.y + 8.0)
		var o := Animals.make("wolf", p)
		var id := a.entities.add(o)
		pack.append(o)
		if n > 1:
			o["herd"] = int(pack[0]["id"])
		o["id"] = id
	return pack


## Step the pack by `s` seconds, the clock with it.
static func _run(a: GameAuthority, pack: Array, s: float) -> void:
	for i in maxi(1, roundi(s / DT)):
		a.clock.hours += DT * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		for o in pack:
			if not a.entities.get_entity(int(o["id"])).is_empty():
				Animals.step(a, o, DT)


static func _look_at(a: GameAuthority, p: Vector3) -> void:
	var pp: Vector3 = a.players[1]["pos"]
	a.players[1]["yaw"] = atan2(p.x - pp.x, p.z - pp.z) + PI


static func _widest_gap(pack: Array, mid: Vector3) -> float:
	var angs := pack.map(func(o: Dictionary) -> float: return fposmod(atan2(o["pos"].x - mid.x, o["pos"].z - mid.z), TAU))
	angs.sort()
	var most := 0.0
	for i in angs.size():
		most = maxf(most, fposmod(float(angs[(i + 1) % angs.size()]) - float(angs[i]), TAU))
	return most
