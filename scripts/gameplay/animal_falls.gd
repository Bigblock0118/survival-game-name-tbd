class_name AnimalFalls
extends RefCounted
## Animals falling, and herds driven over an edge (Block, question 3293:
## animals take fall damage by the same table as players, and herds can be
## driven over an edge, as its own step after falls had been built).
##
## Animals keep to ground they can walk: a step down of more than a metre is
## an edge, and an animal walking, grazing or fleeing at ease turns along it.
## Only panic takes one over:
## - a lone animal fleeing with its threat close behind (`press_m`) leaps
##   down a bank no higher than `leap_m`, which does it no harm;
## - an animal fleeing in a herd (at least `herd_min` living members) with
##   its threat close behind runs straight on over an edge of any height:
##   running flat out in a crowd, it doesn't stop in time;
## - once one of a herd has gone over, the rest of the herd that is fleeing
##   follows it over for `follow_s` seconds of game time, even with the
##   threat further back (the cliff drives of the Stone Age).
## Birds that fly (`fliers`), fish, kept animals and young ones never go over.
##
## The fall: the animal carries on with its running speed and drops under
## gravity (`gravity`) until it lands on the ground or in water. Its drop is
## read like a player's (`FallDamage.effective_m`, water softening it the
## same way, no load) and the same table gives the harm as a share of a
## player's 100 health, so a fall that would take a player's whole health
## (about 13 m) kills any animal, and 6 m takes about a quarter of its
## health (`FallDamage.harm_for` x the species' hp / 100 x `harm_mult`).
## One that dies becomes a carcass where it landed, a kill for the player
## who drove it (journal, wild stocks); one that lives runs on, slowed by its
## hurt as any hurt animal is (`Wounds.speed_mult`), and one that lands in
## water swims to the nearest bank (`swim_m` at most, else it drowns).
##
## State on the animal (optional keys, so saves didn't change version):
## state "fall"; "fall_top" (the highest point of the fall), "fall_v" (its
## velocity), "driven_by" (the player who drove it); "swim_to" (the bank it
## swims for after landing in water); "over_h" on herd mates (the game hour
## one of their herd went over). Numbers in data/animals.json "falls".

const STATE := "fall"


static func cfg() -> Dictionary:
	return GameData.animals_cfg("falls")


static func falling(e: Dictionary) -> bool:
	return str(e.get("state", "")) == STATE


## Can this animal ever go over an edge? Land animals that aren't birds,
## kept or young.
static func can_fall(e: Dictionary) -> bool:
	var sp := str(e.get("species", ""))
	var hab := str(Animals.spec(sp).get("habitat", ""))
	if hab == "water" or (cfg().get("fliers", []) as Array).has(sp):
		return false
	return not Husbandry.is_kept(e) and not Husbandry.is_young(e)


## How far down the ground is one small step `v` from `at`, when that step is
## an edge: more than a walkable step down, onto ground or into water, with
## no fence in the way. -1 when it isn't an edge (walkable, a wall, a fence,
## off the world).
static func edge_drop(a: GameAuthority, e: Dictionary, at: Vector3, v: Vector3) -> float:
	var x := at.x + v.x
	var z := at.z + v.z
	if not a.world.in_bounds_block(floori(x), 0, floori(z)):
		return -1.0
	var g := a.world.ground_height_at(x, z, at.y + 1.6)
	if g > at.y - float(cfg().get("edge_m", 1.05)):
		return -1.0   # walkable, or higher ground
	if Animals.fenced_off(a, str(e["species"]), Vector3(x, at.y, z)):
		return -1.0   # a fence along the edge keeps it back
	return at.y - g


## Is this animal panicked enough to go over some edge now: fleeing, with
## its threat close behind or its herd going over? (The cheap test, before
## looking at the ground.)
static func may_go_over(a: GameAuthority, e: Dictionary) -> bool:
	if str(e.get("state", "")) != "flee" or not can_fall(e):
		return false
	return following(a, e) or pressed(a, e)


## Did one of its herd go over within `follow_s`? (A stale mark is dropped.)
static func following(a: GameAuthority, e: Dictionary) -> bool:
	if not e.has("over_h"):
		return false
	if a.clock.hours - float(e["over_h"]) <= _follow_h():
		return true
	e.erase("over_h")
	return false


## Would this animal, as it is now, go over an edge `drop_m` high?
static func goes_over(a: GameAuthority, e: Dictionary, drop_m: float) -> bool:
	if drop_m <= 0.0 or not may_go_over(a, e):
		return false
	var c := cfg()
	if following(a, e):
		return true   # one of its herd went over just now: it follows
	if drop_m <= float(c.get("leap_m", 3.0)):
		return true   # a bank it can leap down unhurt
	return stampede(a, e)


## Game hours a herd keeps following one that went over.
static func _follow_h() -> float:
	return float(cfg().get("follow_s", 6.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## Is its threat close behind it (within `press_m`)?
static func pressed(a: GameAuthority, e: Dictionary) -> bool:
	var th: Variant = e.get("threat")
	if th == null:
		return false
	var p: Vector3 = e["pos"]
	var t: Vector3 = th
	return Vector2(p.x - t.x, p.z - t.z).length() <= float(cfg().get("press_m", 12.0))


## Is it running in a herd (at least `herd_min` living members)?
static func stampede(a: GameAuthority, e: Dictionary) -> bool:
	if not e.has("herd"):
		return false
	return AnimalGroups.members(a, int(e["herd"])).size() >= int(cfg().get("herd_min", 2))


## The fleeing animal's step: when the straight step toward its goal is an
## edge it goes over, it goes over now. True when it did (it is falling).
static func try_over(a: GameAuthority, e: Dictionary, speed: float, dt: float) -> bool:
	if not e.has("goal") or not may_go_over(a, e):
		return false
	var pos: Vector3 = e["pos"]
	var to: Vector3 = (e["goal"] as Vector3) - pos
	to.y = 0.0
	if to.length() < 0.05:
		return false
	var dir := to.normalized()
	var stepv := dir * maxf(minf(speed * dt, 0.5), 0.3)
	var drop := edge_drop(a, e, pos, stepv)
	if drop < 0.0 or not goes_over(a, e, drop):
		return false
	start(a, e, dir * speed, stepv)
	return true


## Set an animal falling off the edge, moving with `vel` (its running
## velocity), first stepping `stepv` out over the edge.
static func start(a: GameAuthority, e: Dictionary, vel: Vector3, stepv: Vector3) -> void:
	var pos: Vector3 = e["pos"]
	e["state"] = STATE
	e["fall_top"] = pos.y
	e["fall_v"] = Vector3(vel.x, 0.0, vel.z)
	e.erase("walk_in")
	e.erase("steer")
	e.erase("prog")
	var np := Animals._nearest_player(a, pos)
	if int(np[0]) >= 0 and float(np[1]) <= float(cfg().get("press_m", 12.0)) * 2.0:
		e["driven_by"] = int(np[0])   # (a follower further off keeps who drove its herd)
	# The rest of its herd that is running follows it over.
	if e.has("herd"):
		for o in AnimalGroups.members(a, int(e["herd"])):
			if int(o["id"]) != int(e["id"]):
				o["over_h"] = a.clock.hours
				if e.has("driven_by"):
					o["driven_by"] = int(e["driven_by"])
	var nxt := Vector3(pos.x + stepv.x, pos.y, pos.z + stepv.z)
	e["pos"] = nxt
	e["yaw"] = atan2(stepv.x, stepv.z)
	a.entities.moved(int(e["id"]))


## Step a falling or swimming animal. True when handled (the animal is in
## the air or the water this step, or died landing).
static func step(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	if e.has("swim_to"):
		return _swim(a, e, dt)
	if not falling(e):
		return false
	var pos: Vector3 = e["pos"]
	var v: Vector3 = e.get("fall_v", Vector3.ZERO)
	v.y -= float(cfg().get("gravity", 9.8)) * dt
	var nxt := pos + v * dt
	# Against a face (the cliff, or the far side of a pit): it drops straight.
	var g := a.world.ground_height_at(nxt.x, nxt.z, pos.y + 0.4)
	if g > pos.y - 0.01 or not a.world.in_bounds_block(floori(nxt.x), 0, floori(nxt.z)):
		v.x = 0.0
		v.z = 0.0
		nxt = Vector3(pos.x, nxt.y, pos.z)
		g = a.world.ground_height_at(pos.x, pos.z, pos.y + 0.4)
	e["fall_v"] = v
	var top := maxf(float(e.get("fall_top", pos.y)), pos.y)
	e["fall_top"] = top
	# Into water: it lands on the surface, the water under it softening it.
	var surface := _water_top(a, nxt, pos.y)
	if surface > -INF and surface >= g:
		return _land(a, e, Vector3(nxt.x, surface, nxt.z), top - surface, true)
	if nxt.y <= g:
		return _land(a, e, Vector3(nxt.x, g, nxt.z), top - g, false)
	e["pos"] = nxt
	a.entities.moved(int(e["id"]))
	return true


## The top of water the fall passes into at `p` between `from_y` and p.y,
## or -INF when there is none.
static func _water_top(a: GameAuthority, p: Vector3, from_y: float) -> float:
	var x := floori(p.x * 2.0)
	var z := floori(p.z * 2.0)
	var y := floori(p.y * 2.0)
	if a.world.get_micro(x, y, z) != VoxelDefs.WATER:
		return -INF
	var top := y
	var hi := floori(from_y * 2.0)
	while top < hi and a.world.get_micro(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	return (top + 1) * 0.5


## The health an animal of this species loses to a fall that counts as
## `eff_m` high: the players' table read as a share of 100 health.
static func harm_for(species: String, eff_m: float) -> float:
	return FallDamage.harm_for(eff_m) / 100.0 * float(Animals.spec(species).get("hp", 1.0)) * float(cfg().get("harm_mult", 1.0))


## Landing at `at` after dropping `drop_m`. True (handled).
static func _land(a: GameAuthority, e: Dictionary, at: Vector3, drop_m: float, in_water: bool) -> bool:
	var water := FallDamage.water_below(a.world, at) if in_water else 0.0
	var eff := FallDamage.effective_m(maxf(drop_m, 0.0), 0.0, water)
	var harm := harm_for(str(e["species"]), eff)
	e["pos"] = at
	for k in ["fall_top", "fall_v"]:
		e.erase(k)
	e["last_fall_m"] = snappedf(drop_m, 0.1)
	if harm > 0.0:
		Wounds.settle(a, e)
		e["hp"] = float(e["hp"]) - harm
		e["hits"] = int(e.get("hits", 0)) + 1   # heard as its hurt cry (AnimalSounds)
		e["hurt_h"] = a.clock.hours   # it can leave it limping (Wounds.limping)
	if float(e["hp"]) <= 0.0:
		die(a, e)
		return true
	if in_water:
		var bank = bank_near(a, e, at)
		if bank == null:
			die(a, e)   # nowhere to climb out: it drowns
			return true
		e["swim_to"] = bank
		e["pos"] = Vector3(at.x, at.y - Animals.size_of(e).y * 0.5, at.z)
	_after(a, e)
	a.entities.moved(int(e["id"]))
	return true


## Back on its feet: still running while scared, else at rest.
static func _after(a: GameAuthority, e: Dictionary) -> void:
	if a.clock.hours < float(e.get("scared_h", 0.0)):
		e["state"] = "flee"
		e["flee_pick_h"] = -1.0
		e["goal"] = e["pos"]
	else:
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
		e["goal"] = e["pos"]


## Swimming for the bank after landing in water. True (handled) until it
## climbs out.
static func _swim(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var to_bank: Vector3 = e["swim_to"]
	var flat := Vector3(to_bank.x - pos.x, 0.0, to_bank.z - pos.z)
	var stepl := float(Animals.spec(str(e["species"]))["walk"]) * float(cfg().get("swim_mult", 0.5)) * dt
	if flat.length() <= maxf(stepl, 0.6):
		e.erase("swim_to")
		e["pos"] = to_bank
		if falling(e):
			_after(a, e)
		a.entities.moved(int(e["id"]))
		return true
	var d := flat.normalized()
	e["pos"] = Vector3(pos.x + d.x * stepl, pos.y, pos.z + d.z * stepl)
	e["yaw"] = atan2(d.x, d.z)
	a.entities.moved(int(e["id"]))
	return true


## The nearest dry ground an animal in water at `at` can climb out onto
## (within `swim_m`), or null.
static func bank_near(a: GameAuthority, e: Dictionary, at: Vector3) -> Variant:
	var reach := float(cfg().get("swim_m", 24.0))
	var r := 1.0
	while r <= reach:
		var n := maxi(8, int(r * 3.0))
		var best = null
		var best_dy := INF
		for i in n:
			var ang := TAU * i / n
			var x := at.x + cos(ang) * r
			var z := at.z + sin(ang) * r
			if not a.world.in_bounds_block(floori(x), 0, floori(z)):
				continue
			var g := a.world.ground_height_at(x, z, at.y + 1.1)
			if g > at.y + 1.1 or g < at.y - 0.6:
				continue   # a wall too high to climb, or deep under the water
			if a.world.get_micro(floori(x * 2.0), floori((g + 0.1) * 2.0), floori(z * 2.0)) == VoxelDefs.WATER:
				continue   # still water
			var dy := absf(g - at.y)
			if dy < best_dy:
				best_dy = dy
				best = Vector3(x, g, z)
		if best != null:
			return best
		r += 1.0
	return null


## Killed by the fall (or drowned after it): a carcass where it lies, a kill
## for the player who drove it.
static func die(a: GameAuthority, e: Dictionary) -> int:
	var id := int(e["id"])
	var carc := Butchery.make(e)
	carc["fell"] = true
	a.entities.remove(id)
	var cid := a.entities.add(carc)
	var by := int(e.get("driven_by", -1))
	if by >= 0 and a.players.has(by):
		Journal.note(a, by, "kill:" + str(e["species"]))
	if not Husbandry.is_kept(e):
		WildStocks.take(a, str(e["species"]), e["pos"], 1, Husbandry.is_young(e), by)   # question 2210
	return cid


## Checks for data/animals.json "falls" (GameData's validation).
static func validate(c: Dictionary, species: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for k in ["press_m", "leap_m", "herd_min", "follow_s", "gravity", "harm_mult", "edge_m", "swim_m", "swim_mult"]:
		if not c.has(k):
			errors.append("animals.json falls: missing %s" % k)
	for sp in c.get("fliers", []):
		if not species.has(str(sp)):
			errors.append("animals.json falls: flier %s is not a species" % str(sp))
	if errors.is_empty() and float(c["edge_m"]) >= float(c["leap_m"]):
		errors.append("animals.json falls: leap_m must be above edge_m")
	return errors
