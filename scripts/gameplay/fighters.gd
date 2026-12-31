class_name Fighters
extends RefCounted
## People who fight (asked for by Kyle, 2026-12-28: "we need some type of
## enemy's to make the game hard"; built on Block's answers to questions 2265,
## 2271 and 2273). One way of fighting for every person: a band's people who
## are struck (Settlements, entity type "person") and the ash-marked bandits
## (Bandits, entity type "bandit").
##
## - A player's strike along the look line, throw or shot can hit a person
##   (Thrust.find, Hunting._fly ask `on_line`); `struck` takes their health
##   down and turns them on whoever struck them.
## - A person in a fight ("fight" set: "fight", "flee" or "leave") runs in
##   short legs ("pos" to "to" over "t0".."t1", one entity change each, the
##   same walk PeopleViews eases along on every machine), strikes their foe
##   with the weapon of their age (Hunting's numbers, about a player's
##   strength), and breaks off and runs when badly hurt.
## - They fight to drive a player off, not to kill (question 2273): a player
##   beaten down to yield_health is let be (bandits rob them first), unless
##   the player strikes again after that, when they fight on ("kill").
## Runs on the host only, from GameAuthority.tick (with the people switch).
## Numbers in data/fighting.json.

const FILE := "res://data/fighting.json"
const META := "fighting_data"
const TYPES := ["person", "bandit"]
const SALT := 7731
const FT_STEP := "tick: people: fighters"


static func data() -> Dictionary:
	if Engine.has_meta(META):
		return Engine.get_meta(META)
	var d := {}
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			d = j
	Engine.set_meta(META, d)
	return d


static func cfg(section: String) -> Dictionary:
	return data().get(section, {})


## data/fighting.json names only real weapons and loot (GameData).
static func validate(errors: Array[String]) -> void:
	var d := data()
	for s in ["fight", "band", "raids", "bandits", "camps", "pace"]:
		if not d.has(s):
			errors.append("fighting.json: missing section '%s'" % s)
	var names: Array = []
	for w in (cfg("band").get("weapons", {}) as Dictionary).values():
		names.append(str(w))
	for w in cfg("bandits").get("weapons", []):
		names.append(str(w))
	for l in cfg("bandits").get("loot", []):
		names.append(str((l as Array)[0]))
	names.append(str(cfg("camps").get("stash_item", "storage_basket")))
	names.append(str(cfg("camps").get("cache_item", "raised_cache")))
	for list in ["stash", "cache", "tool_rack", "clothes_rack", "lying"]:
		for t in cfg("camps").get(list, []):
			for gd in (t as Dictionary).get("goods", []):
				names.append(str((gd as Dictionary).get("item", "")))
	var weap: Array = []
	for sc in cfg("pace").get("steps", []):
		var scd: Dictionary = sc
		for id in scd.get("made_any", []):
			names.append(str(id))
		for w in scd.get("weapons", []):
			names.append(str(w))
			weap.append(str(w))
		for pa in scd.get("armour", []):
			names.append(str((pa as Array)[0]))
			if not GameData.item(str((pa as Array)[0])).has("armour"):
				errors.append("fighting.json: pace armour '%s' stops no blows" % str((pa as Array)[0]))
		names.append(str(scd.get("camp_store", "storage_basket")))
		for t in scd.get("camp_goods", []):
			for gd in (t as Dictionary).get("goods", []):
				names.append(str((gd as Dictionary).get("item", "")))
	for n in names:
		if GameData.item(n).is_empty():
			errors.append("fighting.json: unknown item '%s'" % n)
	for w in weap:
		if Hunting.strike_data(str(w)).get("improvised", false):
			errors.append("fighting.json: pace weapon '%s' has no strike of its own" % str(w))
	for w in (cfg("band").get("weapons", {}) as Dictionary).values():
		if not Thrust.can_strike_line(str(w)) or Hunting.strike_data(str(w)).get("improvised", false):
			errors.append("fighting.json: '%s' has no strike of its own" % str(w))


static func is_person(e: Dictionary) -> bool:
	return str(e.get("type", "")) in TYPES


static func game_h(real_s: float) -> float:
	return real_s * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## A person's health (full until first struck).
static func hp(e: Dictionary) -> float:
	return float(e.get("hp", cfg("fight").get("hp", 100.0)))


static func max_hp() -> float:
	return float(cfg("fight").get("hp", 100.0))


static func in_fight(e: Dictionary) -> bool:
	return str(e.get("fight", "")) != ""


## The weapon person `e` fights with: their own, or by their role for a band's people.
static func weapon_of(e: Dictionary) -> String:
	if e.has("weapon"):
		return str(e["weapon"])
	var w: Dictionary = cfg("band").get("weapons", {})
	return str(w.get(str(e.get("role", "")), "club"))


# --- being struck -----------------------------------------------------------

const LEG_SLACK_M := 12.0   # the longest walking leg a person or bandit is given, about

## The person a strike, throw or shot from `eye` along `d` meets first, before
## `stop` metres: {"e", "at", "distance"} or {}. One already fighting gets the
## aim slack an animal gets; anyone else only the look line itself, so a near
## miss at a wolf never hits the trader beside it. Read only (clients ask it).
static func on_line(em: EntityManager, eye: Vector3, d: Vector3, stop: float, slack: float) -> Dictionary:
	var best := {}
	var bd := stop
	for t in TYPES:
		# Searched wide (a walker's stored pos can be a leg behind), then
		# tested where they are now, not along their whole walking leg.
		for e: Dictionary in em.near(eye + d * (stop * 0.5), stop * 0.5 + 1.5 + slack + LEG_SLACK_M, t):
			var box := Settlements.body_box(Settlements.pos_at(e, em.clock.hours)) if em.clock != null else Settlements.aabb_of(e)
			var hit = box.grow(slack if in_fight(e) or str(e.get("type", "")) == "bandit" else 0.0).intersects_ray(eye, d)
			if hit == null:
				continue
			var dist := (hit as Vector3).distance_to(eye)
			if dist < bd:
				bd = dist
				best = {"e": e, "at": hit, "distance": dist}
	return best


## Player `pid` struck person `e` (entity `id`) for `dmg`: health falls, they
## turn on the player (a band's people all do; Settlements.struck), and below
## flee_share they run. Killed, they drop what they carry. Fills `res` like
## Hunting._hit.
static func struck(a: GameAuthority, pid: int, id: int, e: Dictionary, dmg: float, res: Dictionary) -> void:
	res["hit"] = true
	settle(a, e)
	dmg *= 1.0 - BanditPace.armour_share(e)   # a bandit's armour softens your blows (Kyle, 2026-12-29)
	e["hp"] = hp(e) - dmg
	var nm := name_of(e)
	if (int(e.get("foe", -1)) == pid and bool(e.get("yielded", false))) or int(e.get("spared", -1)) == pid:
		e["kill"] = true   # you got up and struck again: now they fight to kill (question 2273)
	if e.has("camp"):
		BanditCamps.unspare(a, e, pid)   # strike a camp's guard and the camp sets on you again
	if hp(e) <= 0.0:
		_alert_group(a, e, pid)   # the others turn on the killer, even when the blow was from someone else
		_dies(a, pid, id, e, res)
		return
	if str(e.get("type", "")) == "person":
		Settlements.struck(a, pid, e)
	if hp(e) < max_hp() * float(cfg("fight").get("flee_share", 0.35)):
		start(a, e, "flee", pid)
		a.feedback.emit(pid, "You hit %s hard. They break off and run." % nm)
	else:
		if str(e.get("fight", "")) != "fight" or int(e.get("foe", -1)) != pid:
			start(a, e, "fight", pid)
		a.feedback.emit(pid, "You hit %s." % nm)
	_alert_group(a, e, pid)
	a.entities.changed(id)


## The whole group of bandit `e` (a roaming group, or a camp's guards) turns
## on whoever struck one of them.
static func _alert_group(a: GameAuthority, e: Dictionary, pid: int) -> void:
	if str(e.get("type", "")) != "bandit":
		return
	var others: Array = BanditCamps.guards_of(a, BanditCamps.record_of(a, e)) if e.has("camp") else Bandits.group_of(a, e)
	for o in others:
		if o == e or str(o.get("fight", "")) == "flee":
			continue
		if bool(e.get("kill", false)):
			o["kill"] = true
		if str(o.get("fight", "")) != "fight" or int(o.get("foe", -1)) != pid:
			start(a, o, "fight", pid)


static func _dies(a: GameAuthority, pid: int, id: int, e: Dictionary, res: Dictionary) -> void:
	var at := Settlements.pos_at(e, a.clock.hours)
	var drops: Array = [{"item": weapon_of(e), "count": 1, "q": BanditPace.weapon_q(e)}]
	for arm_id in e.get("armour", []):
		drops.append({"item": str(arm_id), "count": 1, "q": BanditPace.weapon_q(e)})
	var own: Array = Bandits.carried(e) if str(e.get("type", "")) == "bandit" else (e.get("taken", []) as Array)
	for st in own:
		drops.append((st as Dictionary).duplicate(true))
	for st in drops:
		a._spawn_item(st, at + Vector3(0, 0.3, 0))
	res["killed"] = true
	var nm := name_of(e)
	if str(e.get("type", "")) == "person":
		Settlements.killed(a, pid, e)
	else:
		Journal.note(a, pid, "kill:bandit")
	a.entities.remove(id)
	if e.has("camp"):
		BanditCamps.lost_guard(a, e, pid)
	a.feedback.emit(pid, "You killed %s. What they carried lies where they fell." % nm)


## True when the crosshair box should sit low so it doesn't cover the face of
## `e`: a bandit, or a person in a fight, within 3 m of `from` (Kyle's GPU try
## of PR 1034: at arm's length the box hid the bandit's face).
static func box_low(e: Dictionary, from: Vector3) -> bool:
	if not (str(e.get("type", "")) == "bandit" or (is_person(e) and in_fight(e))):
		return false
	var p: Vector3 = e.get("pos", Vector3.INF)
	return p.distance_to(from) <= 3.0


static func name_of(e: Dictionary) -> String:
	if str(e.get("type", "")) == "bandit":
		return "the ash-marked bandit"
	return str(e.get("name", "them"))


# --- the fight ------------------------------------------------------------

## Put person `e` into state `st` ("fight", "flee" or "leave") against player `foe`.
static func start(a: GameAuthority, e: Dictionary, st: String, foe: int) -> void:
	settle(a, e)
	if str(e.get("fight", "")) != st:
		e["since_h"] = a.clock.hours
	e["fight"] = st
	e["foe"] = foe
	e["seen_h"] = a.clock.hours
	if st == "fight":
		e["yielded"] = false
	e["rest_h"] = a.clock.hours   # a band's people walk again at once when it ends
	e["t1"] = a.clock.hours   # the next step plans a fresh leg
	a.entities.changed(int(e["id"]))


## Stop the walk where it has got to: "pos" is where they stand now.
static func settle(a: GameAuthority, e: Dictionary) -> void:
	var at := Settlements.pos_at(e, a.clock.hours)
	e["pos"] = at
	e["to"] = at
	e["t0"] = a.clock.hours
	e["t1"] = a.clock.hours


## One step of every person in a fight (host). Called each frame; a person
## plans a new leg only when the last one is done, so most frames change nothing.
static func step(a: GameAuthority, delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	Bandits.step(a, delta)
	BandRaids.step(a, delta)
	BanditCamps.step(a, delta)
	for t in TYPES:
		for e in a.entities.typed(t):
			if in_fight(e):
				_step_one(a, e)
	FrameTimes.add(FT_STEP, t0)


static func _foe_ok(a: GameAuthority, pid: int) -> bool:
	return a.players.has(pid) and not OneLife.is_out(a, pid) and Survival.health(a.vitals(pid)) > 0.0


static func _step_one(a: GameAuthority, e: Dictionary) -> void:
	var h := a.clock.hours
	if h < float(e.get("t1", 0.0)):
		return
	var fc := cfg("fight")
	var at := Settlements.pos_at(e, h)
	var st := str(e.get("fight", ""))
	var foe := int(e.get("foe", -1))
	if st == "follow":
		Bandits.follow_step(a, e)
		return
	if st == "raid":
		BandRaids.raid_step(a, e)
		return
	if st == "guard" or (st == "leave" and e.has("camp")):
		BanditCamps.guard_step(a, e)   # a camp's guards keep watch, and go back to their fire
		return
	if st != "fight" and BandRaids.is_raider(e):
		BandRaids.leave_step(a, e)
		return
	if st == "fight" and not _foe_ok(a, foe):
		_calm(a, e, foe)
		return
	if st == "fight":
		var fp: Vector3 = a.players[foe]["pos"]
		if str(e.get("type", "")) == "person" and not BandRaids.is_raider(e) and not Settlements.may_chase(a, e, fp):
			_calm(a, e, foe)
			return
		if e.has("camp") and not BanditCamps.may_chase(a, e, fp):
			_calm(a, e, foe)   # a camp's guards don't go far from their fire
			return
		if str(e.get("type", "")) == "bandit" and not e.has("camp") and Bandits.near_band(a, fp):
			_calm(a, e, foe)   # you made it to a band's camp: the group goes (as while following)
			return
		var d := Vector2(fp.x - at.x, fp.z - at.z).length()
		var reach := minf(Thrust.reach_m(weapon_of(e)), float(fc.get("max_reach_m", 2.6)))
		if d <= reach and absf(fp.y - at.y) < 1.6 and _clear(a, at, fp):
			e["seen_h"] = h
			_face_to(e, at, fp)
			_try_strike(a, e, foe)
			_stand(a, e, at, h)
			return
		if h - float(e.get("seen_h", h)) > game_h(float(fc.get("give_up_s", 40.0))):
			_calm(a, e, foe)   # can't get at you (a shut door, deep water): they give up
			return
		if _leg(a, e, at, fp, false):
			e["seen_h"] = h
		return
	# fleeing or leaving: away from the foe, until far from everyone, or calm again
	var away: Vector3 = a.players[foe]["pos"] if a.players.has(foe) else at - Vector3(0, 0, 1)
	if str(e.get("type", "")) == "bandit":
		if Bandits.nearest_player_m(a, at) > float(Bandits.cfg().get("despawn_m", 120.0)):
			if e.has("camp"):
				BanditCamps.lost_guard(a, e, foe)   # fled for good
			a.entities.remove(int(e["id"]))
			return
	elif h - float(e.get("since_h", h)) > game_h(float(fc.get("flee_s", 25.0))):
		_calm(a, e, foe)
		return
	_leg(a, e, at, away, true)


## Can a blow from `from` reach `to` without solid ground between them?
static func _clear(a: GameAuthority, from: Vector3, to: Vector3) -> bool:
	var eye := from + Vector3(0, 1.5, 0)
	var tgt := to + Vector3(0, 1.2, 0)
	var dv := tgt - eye
	var r := VoxelRaycast.cast(a.world, eye, dv.normalized(), dv.length())
	return not r.get("hit", false)


static func _face_to(e: Dictionary, from: Vector3, to: Vector3) -> void:
	var d := to - from
	if Vector2(d.x, d.z).length() > 0.05:
		e["yaw"] = atan2(d.x, d.z)
		e["face"] = e["yaw"]


## Stand where they are until the next plan.
static func _stand(a: GameAuthority, e: Dictionary, at: Vector3, h: float) -> void:
	e["pos"] = at
	e["to"] = at
	e["t0"] = h
	e["t1"] = h + game_h(float(cfg("fight").get("plan_s", 0.4)))
	a.entities.changed(int(e["id"]))


## Run one leg toward `goal` (or away from it): plan_s at run_mps, turning
## up to 90 degrees each way round what stops them. False when every way is blocked.
static func _leg(a: GameAuthority, e: Dictionary, at: Vector3, goal: Vector3, away: bool) -> bool:
	var fc := cfg("fight")
	var plan := float(fc.get("plan_s", 0.4))
	var step_m := float(fc.get("run_mps", 4.4)) * plan
	var dir := Vector2(goal.x - at.x, goal.z - at.z)
	if away:
		dir = -dir
	if dir.length() < 0.01:
		dir = Vector2(0, 1)
	if not away:
		step_m = minf(step_m, maxf(0.0, dir.length() - 1.0))
	dir = dir.normalized()
	var h := a.clock.hours
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.57, -1.57]:
		var dd := dir.rotated(turn)
		var g = Animals.land_spot(a, at.x + dd.x * step_m, at.z + dd.y * step_m, at.y)
		if g == null or not _clear(a, at, g):
			continue
		var to: Vector3 = g
		e["pos"] = at
		e["to"] = to
		e["t0"] = h
		e["t1"] = h + game_h(plan)
		e["yaw"] = atan2(dd.x, dd.y)
		e["face"] = e["yaw"]
		a.entities.changed(int(e["id"]))
		return true
	_stand(a, e, at, h)
	return false


## Strike the foe when the weapon's swing is ready: Hunting's damage for the
## weapon at weapon_q, knockback, and the death of a player who kept fighting.
static func _try_strike(a: GameAuthority, e: Dictionary, pid: int) -> void:
	var fc := cfg("fight")
	var h := a.clock.hours
	var w := weapon_of(e)
	var q := BanditPace.weapon_q(e)
	var swing := Hunting.swing_seconds(w, q) * float(fc.get("swing_mult", 1.8))
	if h - float(e.get("swing_h", -100.0)) < game_h(swing):
		return
	var v := a.vitals(pid)
	var yield_at := float(fc.get("yield_health", 25.0))
	if Survival.health(v) <= yield_at and not bool(e.get("kill", false)):
		_beaten(a, e, pid)
		return
	e["swing_h"] = h
	e["swing"] = "thrust" if Thrust.can_thrust(w) else "blow"
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)
	var g := Guard.take(a, pid, Hunting.damage(w, "strike", q) * float(fc.get("damage_mult", 1.0)), e["pos"])   # a raised shield and worn armour (Kyle's weapons pack, pull request 1084)
	var dmg := float(g["dmg"])
	Survival.hurt(v, dmg)
	Knockback.push_from(a, pid, e["pos"], dmg)
	var nm := name_of(e)
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, "bandit" if str(e.get("type", "")) == "bandit" else "person")
		_calm(a, e, pid)
		return
	a.feedback.emit(pid, "%s strikes you with a %s (health %d).%s" % [nm.left(1).to_upper() + nm.substr(1),
		ItemDefs.item_name(w).to_lower(), roundi(Survival.health(v)), str(g["note"])])


## Their foe is beaten down: bandits rob them and go; a band's people have
## driven them off and go back to their camp. They let the player be
## ("yielded") until struck again.
static func _beaten(a: GameAuthority, e: Dictionary, pid: int) -> void:
	if str(e.get("type", "")) == "bandit":
		Bandits.rob(a, e, pid)
		return
	e["yielded"] = true
	e["spared"] = pid   # kept after they calm down: strike them again and they fight to kill
	a.feedback.emit(pid, "%s lowers their %s: you've had enough. Leave them be." % [name_of(e), ItemDefs.item_name(weapon_of(e)).to_lower()])
	_calm(a, e, pid)


## The fight is over for person `e`: a band's people walk back to their camp;
## a bandit leaves.
static func _calm(a: GameAuthority, e: Dictionary, pid: int) -> void:
	if str(e.get("type", "")) == "bandit":
		start(a, e, "leave", pid)
		return
	if BandRaids.is_raider(e):
		# Driven you off (or lost you): back to the stores, or home with what they have.
		var store := a.entities.get_entity(int(e.get("raid", -1)))
		var go := "raid" if (e.get("taken", []) as Array).is_empty() and not store.is_empty() else "leave"
		var y := bool(e.get("yielded", false))
		start(a, e, go, pid)
		e["yielded"] = y
		return
	settle(a, e)
	e.erase("fight")
	e.erase("foe")
	e.erase("kill")
	e["rest_h"] = a.clock.hours
	a.entities.changed(int(e["id"]))


## What person `e` is doing and how hurt they look, for the target box.
static func state_words(e: Dictionary) -> String:
	var st := str(e.get("fight", ""))
	var doing: String = {"guard": "keeping watch by a cold fire", "follow": "following you", "fight": "fighting", "flee": "running away", "leave": "leaving", "raid": "raiding"}.get(st, "")
	var share := hp(e) / maxf(1.0, max_hp())
	var hurt := "unhurt" if share >= 0.99 else ("hurt" if share >= float(cfg("fight").get("flee_share", 0.35)) else "badly hurt")
	return hurt if doing == "" else "%s, %s" % [doing, hurt]
