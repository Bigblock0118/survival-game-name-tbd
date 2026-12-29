class_name Bandits
extends RefCounted
## The ash-marked (asked for by Kyle, 2026-12-28: "maybe bandits"; lore
## approved by Kyle the same day, docs/roadmap/bandits.md): people cast out
## of their bands, who go in twos and threes and live on what others make.
##
## Now and then (chance_per_h, more in winter, never before from_day) a
## group comes for a player out in the wilds, never within band_keep_m of a
## band camp. They show up spawn_m off and follow at follow_m for follow_s
## (the warning: a line on screen), then attack with clubs, spears and
## throwing sticks (Fighters). A player beaten down to yield_health is
## robbed of the take_stacks most valuable stacks they carry (what a band
## would give most for), and the group leaves with them; a player who
## strikes again after that is fought to the death (question 2273). Badly
## hurt, a bandit runs; killed, they drop their weapon, their own things and
## what they took. Gone once despawn_m from every player.
##
## Entities of type "bandit" (one group at a time per world), drawn on the
## player body by PeopleViews, run by the host (Fighters.step), shared with
## co-op clients as entities. Numbers in data/fighting.json "bandits".

const TYPE := "bandit"
const SALT := 7741


static func cfg() -> Dictionary:
	return Fighters.cfg("bandits")


static func nearest_player_m(a: GameAuthority, p: Vector3) -> float:
	var best := INF
	for pid in a.players:
		var q: Vector3 = a.players[pid]["pos"]
		best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
	return best


## True when `p` is within band_keep_m of a band camp: the ash-marked keep away.
static func near_band(a: GameAuthority, p: Vector3) -> bool:
	var keep := float(cfg().get("band_keep_m", 150.0))
	for s in SettlementSites.sites_of(a.world):
		var q: Vector3 = s["pos"]
		if Vector2(q.x - p.x, q.z - p.z).length() <= keep:
			return true
	return false


## The chance a group comes for one player in `hours` game hours now.
static func chance(a: GameAuthority, hours: float) -> float:
	var c := cfg()
	var sm: Dictionary = c.get("season_mult", {})
	var m := float(sm.get(Calendar.season(a.clock.hours), 1.0))
	return 1.0 - pow(1.0 - clampf(float(c.get("chance_per_h", 0.0)) * m, 0.0, 1.0), hours)


## Whether a group may come for player `pid` now: late enough in the game,
## out in the wilds, on land, alive.
static func may_come_for(a: GameAuthority, pid: int) -> bool:
	if not a.players.has(pid) or OneLife.is_out(a, pid):
		return false
	if a.clock.hours < float(cfg().get("from_day", 3)) * 24.0:
		return false
	var p: Vector3 = a.players[pid]["pos"]
	if near_band(a, p):
		return false
	return Animals.land_spot(a, p.x, p.z, p.y) != null


## Spawn rolls every check_s, one group at a time (host).
static func step(a: GameAuthority, delta: float) -> void:
	var c := cfg()
	var acc := float(a.get_meta("bandit_acc", 0.0)) + delta
	var every := float(c.get("check_s", 5.0))
	if acc < every:
		a.set_meta("bandit_acc", acc)
		return
	a.set_meta("bandit_acc", 0.0)
	for o in a.entities.typed(TYPE):
		if not o.has("camp"):
			return   # one roaming group at a time (a camp's guards don't count)
	for pid in a.players:
		if not may_come_for(a, int(pid)):
			continue
		var roll := WorldGenerator.hash3(int(pid), int(a.clock.hours * 360.0), a.world.world_seed, SALT)
		if roll < chance(a, Fighters.game_h(every)):
			come(a, int(pid))
			return


## A group comes for player `pid`: spawn_m off, on land, out of a band's
## reach. Returns the new entities' ids (empty when no spot was found).
## Debug (F6, asked for by Kyle, 2026-12-28, to test them): bring a group to
## the player now, whatever the day. Says why when none can come.
static func debug_come(a: GameAuthority, pid: int) -> Array:
	if not a.players.has(pid):
		return []
	var p: Vector3 = a.players[pid]["pos"]
	if near_band(a, p):
		a.feedback.emit(pid, "A band's camp is too near: the ash-marked keep away from it. Go farther off and try again.")
		return []
	var ids := come(a, pid)
	if ids.is_empty():
		a.feedback.emit(pid, "No land around you for them to come from. Try somewhere with more open ground.")
	return ids


static func come(a: GameAuthority, pid: int) -> Array:
	var c := cfg()
	var p: Vector3 = a.players[pid]["pos"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.world.world_seed, int(a.clock.hours * 60.0), pid, SALT])
	var gr: Array = c.get("group", [2, 3])
	var n := rng.randi_range(int(gr[0]), int(gr[1]))
	var r := float(c.get("spawn_m", 50.0))
	var base_ang := rng.randf() * TAU
	var spot = null
	for i in 12:
		var ang := base_ang + float(i) * TAU / 12.0
		var x := p.x + cos(ang) * r
		var z := p.z + sin(ang) * r
		var cc := Vector2i(floori(x) >> 4, floori(z) >> 4)
		if not a.world.filled.has(cc):
			continue
		var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, p.y + 20.0))
		if g != null and not near_band(a, g):
			spot = g
			break
	if spot == null:
		return []
	var at: Vector3 = spot
	var gid := int(a.clock.hours * 3600.0) % 1000000
	var ids: Array = []
	var step := BanditPace.step_of(a, pid)   # they keep pace with the player they come for (Kyle, 2026-12-29)
	for i in n:
		var off := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		var g2 = Animals.land_spot(a, at.x + off.x, at.z + off.z, at.y)
		var pos: Vector3 = g2 if g2 != null else at
		var e := {"type": TYPE, "group": gid, "n": i, "body": "female" if rng.randf() < 0.3 else "male",
			"look": _look(rng), "worn": _wear(),
			"loot": _loot(rng), "taken": [],
			"pos": pos, "to": pos, "t0": a.clock.hours, "t1": a.clock.hours, "yaw": 0.0, "face": 0.0,
			"fight": "follow", "foe": pid, "since_h": a.clock.hours, "seen_h": a.clock.hours}
		BanditPace.dress(e, BanditPace.kit(rng, step))
		ids.append(a.entities.add(e))
	a.feedback.emit(pid, "Figures are following you through the trees, faces grey with ash: the ash-marked. Ready a weapon, or make for a band's camp.")
	return ids


static func _look(rng: RandomNumberGenerator) -> Dictionary:
	return {"skin": rng.randi_range(1, PlayerLook.SKIN_TONES.size() - 1), "hair": rng.randi() % PlayerLook.HAIR_COLOURS.size(),
		"style": str(PlayerLook.STYLES[rng.randi() % 6]), "eyes": rng.randi() % PlayerLook.EYE_COLOURS.size(),
		"beard": str(PlayerLook.BEARDS[rng.randi() % PlayerLook.BEARDS.size()]),
		"height": rng.randi_range(1, 3), "build": str(PlayerLook.BUILDS[rng.randi() % PlayerLook.BUILDS.size()])}


static func _wear() -> Dictionary:
	var w: Dictionary = cfg().get("wear", {})
	var worn: Dictionary = (w.get("all", {}) as Dictionary).duplicate()
	worn["mats"] = (w.get("mats", {}) as Dictionary).duplicate()
	return worn


static func _loot(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for l in cfg().get("loot", []):
		var la: Array = l
		if rng.randf() < float(la[1]):
			out.append({"item": str(la[0]), "count": 1})
	return out


## The others of bandit `e`'s group.
static func group_of(a: GameAuthority, e: Dictionary) -> Array:
	var out: Array = []
	for o in a.entities.typed(TYPE):
		if int(o.get("group", -1)) == int(e.get("group", -2)):
			out.append(o)
	return out


## One step of a following bandit: keep follow_m off the player, and attack
## once follow_s is up; give up when the player reaches a band's camp.
static func follow_step(a: GameAuthority, e: Dictionary) -> void:
	var pid := int(e.get("foe", -1))
	var at := Settlements.pos_at(e, a.clock.hours)
	if not a.players.has(pid) or OneLife.is_out(a, pid):
		Fighters.start(a, e, "leave", pid)
		return
	var fp: Vector3 = a.players[pid]["pos"]
	if near_band(a, fp):
		for o in group_of(a, e):
			Fighters.start(a, o, "leave", pid)
		a.feedback.emit(pid, "The ash-marked fall back: they won't come near a band's camp.")
		return
	if a.clock.hours - float(e.get("since_h", 0.0)) >= Fighters.game_h(float(cfg().get("follow_s", 30.0))):
		Fighters.start(a, e, "fight", pid)
		if int(e.get("n", 0)) == 0:
			a.feedback.emit(pid, "A whistle in the trees, and the ash-marked come at you.")
		return
	var d := Vector2(fp.x - at.x, fp.z - at.z).length()
	var keep := float(cfg().get("follow_m", 28.0))
	if d > keep + 4.0:
		Fighters._leg(a, e, at, fp, false)
	elif d < keep - 6.0:
		Fighters._leg(a, e, at, fp, true)
	else:
		Fighters._face_to(e, at, fp)
		Fighters._stand(a, e, at, a.clock.hours)


## Player `pid` is beaten down: bandit `e` takes the take_stacks stacks a
## band would give most for (Settlements' worth and need), and the whole
## group leaves with them.
static func rob(a: GameAuthority, e: Dictionary, pid: int) -> void:
	var inv := a.inventory(pid)
	var worth: Array = []   # [value, addr]
	for addr in Inventory.addresses(inv):
		if not Inventory.area_of(addr) in Settlements.TRADE_AREAS:
			continue
		var st = Inventory.get_slot(inv, addr)
		if st == null:
			continue
		var v := Settlements.unit_worth(st) * float(st["count"])
		if v <= 0.0:
			v = 0.01 * float(st["count"])   # nothing a band wants: last of all
		worth.append([v, addr])
	worth.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var took: Array = []
	var names: Array = []
	for i in mini(int(cfg().get("take_stacks", 3)), worth.size()):
		var addr: String = worth[i][1]
		var st = Inventory.get_slot(inv, addr)
		var piece := Inventory.remove(inv, addr, int(st["count"]))
		if piece.is_empty():
			continue
		took.append(piece)
		names.append(ItemDefs.stack_name(piece).to_lower())
	(e["taken"] as Array).append_array(took)
	a.inventory_changed.emit(pid)
	for o in group_of(a, e):
		Fighters.start(a, o, "leave", pid)
		o["yielded"] = true   # struck again after this, they fight to kill (question 2273)
		o["spared"] = pid
	if e.has("camp"):
		BanditCamps.spare(a, e, pid)   # the guards leave the one they robbed be, until struck again
		if names.is_empty():
			a.feedback.emit(pid, "The ash-marked search you, find nothing worth taking, and go back to their fire.")
		else:
			a.feedback.emit(pid, "The ash-marked take your %s back to their fire and stash. Come for it, if you dare." % ", ".join(names))
	elif names.is_empty():
		a.feedback.emit(pid, "The ash-marked search you, find nothing worth taking, and leave you lying there.")
	else:
		a.feedback.emit(pid, "The ash-marked take your %s and melt away into the trees. Catch them and they'll fight for it." % ", ".join(names))


## What a killed bandit drops beside their weapon: their own things and what they took.
static func carried(e: Dictionary) -> Array:
	return (e.get("loot", []) as Array) + (e.get("taken", []) as Array)


## E on one of the ash-marked: there is no talking to them.
static func interact(a: GameAuthority, pid: int, _id: int, _e: Dictionary) -> Dictionary:
	return a._fail(pid, "The ash-marked won't trade or talk. Fight them off, or get away to a band's camp.")


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": Settlements.aabb_of,
			"interact": interact,
			"hint": BanditHints.fill,
			"mesh": PeopleViews.mesh_for,
			"spot": false,
		}},
		"views": [PeopleViews],
	}
