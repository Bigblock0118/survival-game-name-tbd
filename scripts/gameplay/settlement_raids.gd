class_name SettlementRaids
extends RefCounted
## Settlement raids both ways (Block, questions 2265 and 2270 to 2275,
## 2026-12-22). Host only; event-driven and light: nothing ticks for distant
## camps and no camp is raided while every player is far away.
##
## Player -> settlement:
##   - Players can hurt settlement people through Hunting, Thrust and
##     GameAuthority._swing_entity. People fight back with age-appropriate
##     weapons (stone or copper from Settlements.copper_known), about a player's
##     strength, and break off/flee when badly hurt.
##   - Killed people are removed from `rec["people"]` so they stay dead, and
##     `SettlementGrowth.mark_raided` records the raid.
##   - Standing loss falls ONLY on the offending player and ONLY with the
##     raided settlement (other settlements are untouched).
##
## Settlement -> player camp:
##   - Only for visible, changeable causes: low standing (after theft or a
##     raid), or a hungry season when a nearby player camp holds plenty.
##   - Warns first (`rec["raid_warning"]`); trade or a gift clears the warning
##     before launch. Raids at most once a season (`rec["last_raid_season"]`).
##   - Launches ONLY while a player is near the camp (waking sleeping players).
##   - Raiders take stores (food, tools, valued goods) up to carry_cap_h, fight
##     to drive players off (killing only if a player keeps fighting), and
##     leave once carrying enough or badly hurt.
##
## All numbers live in data/trade.json "raids" (as built until a playtest,
## Block's rule, 2026-12-24).

const CAUSE_DEATH := "a raid"
const SALT := 9257
const FT_STEP := "tick: settlements: raids"


static func cfg() -> Dictionary:
	return Settlements.cfg("raids")


static func validate(errors: Array[String]) -> void:
	var c := cfg()
	if c.is_empty():
		errors.append("trade.json: missing 'raids' section")
		return
	for key in ["stone_weapons", "copper_weapons"]:
		var list: Array = c.get(key, [])
		if list.is_empty():
			errors.append("trade.json raids.%s must not be empty" % key)
		for wid in list:
			if GameData.item(str(wid)).is_empty():
				errors.append("trade.json raids.%s: unknown item '%s'" % [key, wid])
	if float(c.get("person_hp", 0.0)) <= 0.0:
		errors.append("trade.json raids.person_hp must be above 0")
	var fr := float(c.get("flee_ratio", -1.0))
	if fr <= 0.0 or fr >= 1.0:
		errors.append("trade.json raids.flee_ratio must be between 0 and 1")
	if (c.get("raider_count", []) as Array).size() != 2:
		errors.append("trade.json raids.raider_count needs [lo, hi]")


# --- state helpers -------------------------------------------------------------

static func is_raider(e: Dictionary) -> bool:
	return bool(e.get("raider", false))


static func is_hostile(e: Dictionary) -> bool:
	return str(e.get("raid_state", "calm")) in ["fight", "flee", "loot", "drive", "leave"]


static func is_fleeing(e: Dictionary) -> bool:
	return str(e.get("raid_state", "calm")) in ["flee", "leave"]


static func has_warning(rec: Dictionary) -> bool:
	return rec.has("raid_warning") and rec["raid_warning"] is Dictionary and not (rec["raid_warning"] as Dictionary).is_empty()


static func has_active_raiders(a: GameAuthority, sid: String) -> bool:
	for e in a.entities.typed(Settlements.TYPE):
		if is_raider(e) and str(e.get("sid", "")) == sid:
			return true
	return false


static func ensure_combat_fields(a: GameAuthority, e: Dictionary) -> void:
	var c := cfg()
	if not e.has("max_hp"):
		e["max_hp"] = float(c.get("person_hp", 100.0))
	if not e.has("hp"):
		e["hp"] = float(e["max_hp"])
	if not e.has("weapon"):
		e["weapon"] = weapon_for(a, e)
	if not e.has("raid_state"):
		e["raid_state"] = "calm"
	if not e.has("hurt_by"):
		e["hurt_by"] = {}


## Age-appropriate weapon for a person/raider (question 2271): stone vs copper
## based on Settlements.copper_known(a).
static func weapon_for(a: GameAuthority, person: Dictionary) -> String:
	var c := cfg()
	var copper := Settlements.copper_known(a)
	var list: Array = c.get("copper_weapons" if copper else "stone_weapons", ["club"])
	if list.is_empty():
		return "club"
	var key := "%s|%s|%d" % [str(person.get("name", "")), str(person.get("role", "")), 1 if copper else 0]
	return str(list[absi(key.hash()) % list.size()])


## Damage dealt by a person/raider using `weapon_id` at quality `q`.
static func weapon_damage(weapon_id: String, q: float = -1.0) -> float:
	var c := cfg()
	var qq := float(c.get("weapon_q", 50.0)) if q < 0.0 else q
	var sd := Hunting.strike_data(weapon_id)
	if bool(sd.get("improvised", false)):
		var base := float(c.get("copper_damage", 22.0))
		var lo := float(Hunting.cfg().get("damage_q_min", 0.5))
		return base * (lo + qq / 100.0 * (1.0 - lo))
	return Hunting.damage(weapon_id, "strike", qq)


## Attack cooldown in game hours for `weapon_id`.
static func weapon_swing_h(weapon_id: String) -> float:
	var c := cfg()
	var sd := Hunting.strike_data(weapon_id)
	var s := float(c.get("copper_swing_s", 0.8)) if bool(sd.get("improvised", false)) else float(sd.get("swing", 1.0))
	return maxf(0.25, s) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


## Standing loss for ONLY the offending player on ONLY the given band record
## (questions 2274 (b) and 2275 (a)).
static func penalize_player(rec: Dictionary, pid: int, delta: float) -> void:
	var cap := float(Settlements.cfg("goodwill").get("cap", 40.0))
	if not rec.has("goodwill"):
		rec["goodwill"] = {}
	var g: Dictionary = rec["goodwill"]
	var k := str(pid)
	g[k] = clampf(float(g.get(k, 0.0)) + delta, -cap, cap)


# --- hit detection for Thrust / Hunting ----------------------------------------

## Nearest settlement person along the look line from `eye` along `dir` within
## `stop` metres, or {}: {"id", "at", "distance"}. Used by Thrust and Hunting.
static func find_on_ray(_world: VoxelWorld, em: EntityManager, eye: Vector3, dir: Vector3, stop: float, slack := 0.25) -> Dictionary:
	var d := dir.normalized()
	var best := {}
	var best_d := stop
	for e: Dictionary in em.near(eye + d * (stop * 0.5), stop * 0.5 + 2.0 + slack, Settlements.TYPE):
		var hit = Settlements.aabb_of(e).grow(slack).intersects_ray(eye, d)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_to(eye)
		if dist < best_d:
			best_d = dist
			best = {"id": int(e["id"]), "at": hit, "distance": dist}
	return best


# --- player striking / hurting a settlement person -----------------------------

## Left click on a person entity in reach (from GameAuthority._swing_entity).
static func strike(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if a is ReplicaAuthority:
		return {"ok": false}
	if not a._rate_ok(pid, Hunting.swing_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	return land_strike(a, pid, id, e, tool_id, q)


## Apply a melee or thrust strike on a person entity (shares Hunting damage,
## class multiplier, and tool wear).
static func land_strike(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float, mult := 1.0) -> Dictionary:
	if a is ReplicaAuthority or e.is_empty():
		return {"ok": false}
	var res := {"ok": true, "action": "strike"}
	var dmg := Hunting.damage(tool_id, "strike", q) * mult * Classes.mult(a, pid, "melee")
	hit(a, pid, id, e, dmg, res)
	a._wear_held(pid, tool_id, -1, res)
	return res


## Apply `dmg` from player `pid` to settlement person `e` (host only).
static func hit(a: GameAuthority, pid: int, id: int, e: Dictionary, dmg: float, res: Dictionary) -> void:
	if a is ReplicaAuthority or e.is_empty():
		return
	var c := cfg()
	ensure_combat_fields(a, e)
	var final_dmg := maxf(0.0, dmg * Jimbo.strike_mult(a, pid))
	e["hp"] = maxf(0.0, float(e["hp"]) - final_dmg)
	var hb: Dictionary = e["hurt_by"]
	hb[str(pid)] = a.clock.hours
	res["hit"] = true
	res["person"] = id
	var sid := str(e.get("sid", ""))
	var rec := Settlements.record(a, sid)
	var nm := str(e.get("name", "They"))
	var band_nm := str(rec.get("name", "the band"))
	var hp := float(e["hp"])
	var max_hp := float(e["max_hp"])
	if hp <= 0.0:
		res["killed"] = true
		if not rec.is_empty():
			penalize_player(rec, pid, -float(c.get("kill_goodwill_loss", 16.0)))
			_remove_person_from_record(rec, e)
			var sn := Settlements.season_no(a.clock.hours)
			var same_season := int(rec.get("raid_hit_season", -1)) == sn
			rec["raid_hit_season"] = sn
			SettlementGrowth.mark_raided(a, sid, 1, true, same_season)
		_drop_loot(a, e)
		a.entities.remove(id)
		a.feedback.emit(pid, "You killed %s of %s." % [nm, band_nm])
		return
	if not rec.is_empty():
		penalize_player(rec, pid, -float(c.get("hit_goodwill_loss", 4.0)))
	if hp <= max_hp * float(c.get("flee_ratio", 0.25)):
		e["raid_state"] = "flee"
		e["raid_target_pid"] = pid
		a.feedback.emit(pid, "%s is badly hurt and flees! (%d/%d)" % [nm, roundi(hp), roundi(max_hp)])
	else:
		if not is_raider(e):
			e["raid_state"] = "fight"
		e["raid_target_pid"] = pid
		e["weapon"] = weapon_for(a, e)
		a.feedback.emit(pid, "You hit %s (%d/%d). They fight back with a %s!" % [
			nm, roundi(hp), roundi(max_hp), ItemDefs.item_name(str(e["weapon"])).to_lower()])
		if not is_raider(e):
			_rally_bandmates(a, sid, id, pid, e["pos"])
	a.entities.changed(id)


static func _rally_bandmates(a: GameAuthority, sid: String, hit_id: int, pid: int, pos: Vector3) -> void:
	for other in a.entities.typed(Settlements.TYPE):
		if int(other["id"]) == hit_id or is_raider(other):
			continue
		if str(other.get("sid", "")) != sid:
			continue
		if (other["pos"] as Vector3).distance_to(pos) > 16.0:
			continue
		ensure_combat_fields(a, other)
		if is_fleeing(other):
			continue
		other["raid_state"] = "fight"
		other["raid_target_pid"] = pid
		other["weapon"] = weapon_for(a, other)
		a.entities.changed(int(other["id"]))


static func _remove_person_from_record(rec: Dictionary, e: Dictionary) -> void:
	var people: Array = rec.get("people", [])
	var nm := str(e.get("name", ""))
	var role := str(e.get("role", ""))
	for i in range(people.size() - 1, -1, -1):
		var pd: Dictionary = people[i]
		if str(pd.get("name", "")) == nm and str(pd.get("role", "")) == role:
			people.remove_at(i)
			rec["people"] = people
			return
	for i in range(people.size() - 1, -1, -1):
		if str((people[i] as Dictionary).get("name", "")) == nm:
			people.remove_at(i)
			rec["people"] = people
			return


static func _drop_loot(a: GameAuthority, e: Dictionary) -> void:
	var loot: Array = e.get("loot", [])
	if loot.is_empty():
		return
	var pos: Vector3 = e.get("pos", Vector3.ZERO)
	for st in loot:
		if st is Dictionary and int(st.get("count", 0)) > 0:
			a._spawn_item(st.duplicate(true), pos)
	e["loot"] = []


static func _deposit_loot(a: GameAuthority, e: Dictionary) -> void:
	var loot: Array = e.get("loot", [])
	if loot.is_empty():
		return
	var rec := Settlements.record(a, str(e.get("sid", "")))
	if not rec.is_empty() and not SettlementGrowth.is_abandoned(rec):
		if not rec.has("stores"):
			rec["stores"] = []
		for st in loot:
			if st is Dictionary and int(st.get("count", 0)) > 0:
				Settlements._store_add(rec["stores"], st.duplicate(true))
	e["loot"] = []


# --- trade clearing warnings (question 2270) -----------------------------------

## Called after a successful trade with band `rec`. Clears a pending raid
## warning when the player raises standing above low_standing_h or gives
## enough goods (appease_h) to satisfy a hungry band.
static func on_trade(a: GameAuthority, rec: Dictionary, pid: int, give_st: Array, take_st: Array) -> bool:
	if a is ReplicaAuthority or not has_warning(rec):
		return false
	var c := cfg()
	var warn: Dictionary = rec["raid_warning"]
	var cause := str(warn.get("cause", ""))
	var given_h := _stacks_worth_h(give_st)
	var taken_h := _stacks_worth_h(take_st)
	var appease := float(c.get("appease_h", 4.0))
	var cleared := false
	if cause == "low_standing":
		if Settlements.goodwill(rec, pid) > float(c.get("low_standing_h", -8.0)):
			cleared = true
		elif taken_h <= 0.0001 and given_h >= appease:
			cleared = true
	elif cause == "hungry":
		if given_h - taken_h >= appease or (taken_h <= 0.0001 and given_h >= appease):
			cleared = true
	if cleared:
		rec.erase("raid_warning")
		a.feedback.emit(pid, "%s accepts your offering and calls off the raid." % str(rec.get("name", "The band")))
	return cleared


static func _stacks_worth_h(stacks: Array) -> float:
	var total := 0.0
	for st in stacks:
		total += Settlements.unit_worth(st) * int(st.get("count", 0))
	return total


# --- stepping raids (host only, near players only) -----------------------------

## Called from Settlements.step (host only). Checks raid warnings, launches
## due raids ONLY while a player is near the camp, and steps active raiders.
static func step(a: GameAuthority, delta: float) -> void:
	if a is ReplicaAuthority:
		return
	var t0 := Time.get_ticks_usec()
	# A warning needs a camp within camp_search_m of the band, and a raid a player
	# within player_near_m of that camp: a band farther from every player than
	# both together has nothing to do, so its stores are not even looked up.
	var reach := float(cfg().get("camp_search_m", 120.0)) + float(cfg().get("player_near_m", 48.0))
	for s in SettlementSites.sites_of(a.world):
		var sid := str(s["id"])
		var bands_d: Dictionary = Settlements.bands(a)
		if not bands_d.has(sid):
			continue
		var rec: Dictionary = bands_d[sid]
		if SettlementGrowth.is_abandoned(rec):
			rec.erase("raid_warning")
			continue
		if _nearest_player_dist(a, s["pos"]) > reach:
			continue
		if has_warning(rec):
			try_launch_raid(a, s, rec)
		else:
			check_warning(a, s, rec)
	var raiders: Array = []
	for e in a.entities.typed(Settlements.TYPE):
		if is_raider(e):
			raiders.append(e)
	for e in raiders:
		step_raider(a, e, delta)
	FrameTimes.add(FT_STEP, t0)


## Step a home-camp person if they are fighting or fleeing. Returns true when
## SettlementRaids owns their movement for this tick (so _walk_on is skipped).
static func step_person(a: GameAuthority, s: Dictionary, _rec: Dictionary, e: Dictionary, delta: float) -> bool:
	var st := str(e.get("raid_state", "calm"))
	if st == "calm":
		return false
	ensure_combat_fields(a, e)
	var c := cfg()
	var pos: Vector3 = e["pos"]
	var tpid := int(e.get("raid_target_pid", -1))
	if st == "flee":
		var away_from: Vector3 = a.players[tpid]["pos"] if a.players.has(tpid) else (s["pos"] as Vector3)
		var d := Vector2(pos.x - away_from.x, pos.z - away_from.z)
		if d.length() >= float(c.get("flee_despawn_m", 42.0)):
			return true
		var dir := d.normalized() if d.length() > 0.05 else Vector2(1.0, 0.0)
		_move_step(a, e, pos + Vector3(dir.x, 0.0, dir.y) * 6.0, float(c.get("run_mps", 3.8)), delta)
		return true
	if st == "fight":
		if float(e["hp"]) <= float(e["max_hp"]) * float(c.get("flee_ratio", 0.25)):
			e["raid_state"] = "flee"
			a.entities.changed(int(e["id"]))
			return true
		if not a.players.has(tpid) or OneLife.is_out(a, tpid):
			e["raid_state"] = "calm"
			e.erase("raid_target_pid")
			a.entities.changed(int(e["id"]))
			return false
		var ppos: Vector3 = a.players[tpid]["pos"]
		var dist := Vector2(ppos.x - pos.x, ppos.z - pos.z).length()
		if dist > 28.0:
			e["raid_state"] = "calm"
			e.erase("raid_target_pid")
			a.entities.changed(int(e["id"]))
			return false
		if dist <= float(c.get("attack_reach_m", 2.4)):
			_try_attack_player(a, e, tpid, true)
		else:
			_move_step(a, e, ppos, float(c.get("run_mps", 3.8)), delta)
		return true
	return false


## Evaluate visible, changeable causes for a raid warning (question 2270).
static func check_warning(a: GameAuthority, s: Dictionary, rec: Dictionary) -> bool:
	if a is ReplicaAuthority or SettlementGrowth.is_abandoned(rec):
		return false
	if has_warning(rec) or has_active_raiders(a, str(rec.get("sid", ""))):
		return false
	var sn := Settlements.season_no(a.clock.hours)
	if int(rec.get("last_raid_season", -1)) == sn:
		return false
	var c := cfg()
	var s_pos: Vector3 = s["pos"]
	var search_m := float(c.get("camp_search_m", 120.0))
	var store_m := float(c.get("store_search_m", 18.0))
	var low_h := float(c.get("low_standing_h", -8.0))
	# Cause 1: low standing with a player near the camp or with stores nearby.
	var low_pid := -1
	for pid_k in rec.get("goodwill", {}):
		var pid := int(pid_k)
		if a.players.has(pid) and Settlements.goodwill(rec, pid) <= low_h:
			low_pid = pid
			break
	if low_pid >= 0:
		var camp := _find_player_camp_pos(a, s_pos, search_m, low_pid)
		if camp != Vector3.INF:
			_set_warning(a, rec, low_pid, "low_standing", camp)
			return true
	# Cause 2: hungry season when a nearby player camp holds plenty of stores.
	var seasons: Array = c.get("hungry_seasons", ["winter", "spring"])
	if Calendar.season(a.clock.hours) in seasons:
		var rich_camp := _find_rich_camp(a, s_pos, search_m, store_m, float(c.get("camp_rich_h", 10.0)))
		if rich_camp != Vector3.INF:
			var target_pid := _nearest_player_to(a, rich_camp, search_m)
			if target_pid >= 0:
				_set_warning(a, rec, target_pid, "hungry", rich_camp)
				return true
	return false


static func _set_warning(a: GameAuthority, rec: Dictionary, pid: int, cause: String, camp_pos: Vector3) -> void:
	var h := a.clock.hours
	var warn_h := float(cfg().get("warn_h", 6.0))
	rec["raid_warning"] = {
		"pid": pid,
		"cause": cause,
		"at_h": h,
		"due_h": h + warn_h,
		"camp_pos": [camp_pos.x, camp_pos.y, camp_pos.z],
	}
	var nm := str(rec.get("name", "The band"))
	if cause == "low_standing":
		a.feedback.emit(pid, "Warning: %s leaves a sharp mark near your camp. Make peace with a trade or gift before they raid." % nm)
	else:
		a.feedback.emit(pid, "Warning: %s watches your full stores during this hungry %s. Share food or trade before they raid." % [nm, Calendar.season(h)])


## Launch a warned raid if due AND a player is near the camp (question 2272).
## Never launches or takes stores while nobody is near.
static func try_launch_raid(a: GameAuthority, s: Dictionary, rec: Dictionary) -> bool:
	if a is ReplicaAuthority or not has_warning(rec) or SettlementGrowth.is_abandoned(rec):
		return false
	var sn := Settlements.season_no(a.clock.hours)
	if int(rec.get("last_raid_season", -1)) == sn:
		return false
	var warn: Dictionary = rec["raid_warning"]
	if a.clock.hours < float(warn.get("due_h", INF)):
		return false
	var cp_arr: Array = warn.get("camp_pos", [])
	if cp_arr.size() != 3:
		return false
	var camp_pos := Vector3(float(cp_arr[0]), float(cp_arr[1]), float(cp_arr[2]))
	var near_m := float(cfg().get("player_near_m", 48.0))
	var near_players: Array[int] = []
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue
		var ppos: Vector3 = a.players[pid]["pos"]
		if Vector2(ppos.x - camp_pos.x, ppos.z - camp_pos.z).length() <= near_m:
			near_players.append(int(pid))
	if near_players.is_empty():
		return false   # question 2272 (a): never raid while no player is near
	var people: Array = rec.get("people", [])
	if people.is_empty():
		rec.erase("raid_warning")
		return false
	rec["last_raid_season"] = sn
	rec.erase("raid_warning")
	var nm := str(rec.get("name", "The band"))
	for pid in near_players:
		if a._asleep(pid):
			PlayerSurvival.wake(a, pid)
			a.feedback.emit(pid, "Footsteps and shouts wake you: %s's raiders are at your camp!" % nm)
		else:
			a.feedback.emit(pid, "%s's raiders approach your camp!" % nm)
	var rc: Array = cfg().get("raider_count", [2, 3])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.world.world_seed if a.world != null else 0, str(rec.get("sid", "")), sn, SALT])
	var count := mini(people.size(), rng.randi_range(int(rc[0]), int(rc[1])))
	var cold := Calendar.season(a.clock.hours) in ["autumn", "winter"]
	var target_pid := near_players[0]
	for i in count:
		var pd: Dictionary = people[i]
		var ang := float(i) * TAU / maxf(1.0, float(count))
		var sx := camp_pos.x + cos(ang) * 11.0
		var sz := camp_pos.z + sin(ang) * 11.0
		var g = Animals.land_spot(a, sx, sz, camp_pos.y) if a.world != null else null
		var at: Vector3 = g if g != null else Vector3(sx, camp_pos.y, sz)
		var w := weapon_for(a, pd)
		var max_hp := float(cfg().get("person_hp", 100.0))
		var e := {
			"type": Settlements.TYPE,
			"raider": true,
			"sid": str(s["id"]),
			"n": i,
			"name": str(pd["name"]),
			"role": str(pd["role"]),
			"body": str(pd["body"]),
			"look": (pd["look"] as Dictionary).duplicate(),
			"worn": Settlements.wear(pd, cold),
			"pos": at,
			"to": at,
			"t0": a.clock.hours,
			"t1": a.clock.hours,
			"rest_h": a.clock.hours,
			"yaw": Settlements._face(at, camp_pos),
			"face": Settlements._face(at, camp_pos),
			"hp": max_hp,
			"max_hp": max_hp,
			"weapon": w,
			"raid_state": "loot",
			"raid_target_pid": target_pid,
			"camp_pos": [camp_pos.x, camp_pos.y, camp_pos.z],
			"carried_h": 0.0,
			"loot": [],
			"hurt_by": {},
		}
		a.entities.add(e)
	return true


## Step one active raider at a player's camp (question 2273).
static func step_raider(a: GameAuthority, e: Dictionary, delta: float) -> void:
	if a is ReplicaAuthority:
		return
	var id := int(e["id"])
	if a.entities.get_entity(id).is_empty():
		return
	ensure_combat_fields(a, e)
	var c := cfg()
	var cp_arr: Array = e.get("camp_pos", [0.0, 0.0, 0.0])
	var camp_pos := Vector3(float(cp_arr[0]), float(cp_arr[1]), float(cp_arr[2]))
	var pos: Vector3 = e["pos"]
	var despawn_m := float(Settlements.cfg("people").get("despawn_m", 140.0))
	if _nearest_player_dist(a, camp_pos) > despawn_m and _nearest_player_dist(a, pos) > despawn_m:
		_deposit_loot(a, e)
		a.entities.remove(id)
		return
	if float(e["hp"]) <= float(e["max_hp"]) * float(c.get("flee_ratio", 0.25)):
		e["raid_state"] = "flee"
	var st := str(e.get("raid_state", "loot"))
	var run_mps := float(c.get("run_mps", 3.8))
	if st == "flee" or st == "leave":
		var away := Vector2(pos.x - camp_pos.x, pos.z - camp_pos.z)
		var away_m := float(c.get("flee_despawn_m", 42.0))
		if away.length() >= away_m:
			_deposit_loot(a, e)
			a.entities.remove(id)
			return
		var dir := away.normalized() if away.length() > 0.05 else Vector2(1.0, 0.0)
		_move_step(a, e, pos + Vector3(dir.x, 0.0, dir.y) * 8.0, run_mps, delta)
		return
	var cap_h := float(c.get("carry_cap_h", 8.0))
	if float(e.get("carried_h", 0.0)) >= cap_h:
		e["raid_state"] = "leave"
		a.entities.changed(id)
		return
	# If a player within reach fought back (or stands in the way), drive them off.
	var reach_m := float(c.get("attack_reach_m", 2.4))
	var fighter := _nearest_player_to(a, pos, reach_m)
	if fighter >= 0:
		var kept := _player_kept_fighting(e, fighter, a.clock.hours)
		_try_attack_player(a, e, fighter, kept)
		if kept:
			return
	var store := _find_lootable_store(a, camp_pos, float(c.get("store_search_m", 18.0)))
	if store.is_empty():
		e["raid_state"] = "leave"
		a.entities.changed(id)
		return
	var spos: Vector3 = store["pos"]
	var dist_s := Vector2(spos.x - pos.x, spos.z - pos.z).length()
	if dist_s <= float(c.get("loot_reach_m", 2.2)):
		_take_from_store(a, e, store, cap_h - float(e.get("carried_h", 0.0)))
		if float(e.get("carried_h", 0.0)) >= cap_h or _find_lootable_store(a, camp_pos, float(c.get("store_search_m", 18.0))).is_empty():
			e["raid_state"] = "leave"
		a.entities.changed(id)
	else:
		_move_step(a, e, spos, run_mps, delta)


static func _player_kept_fighting(e: Dictionary, pid: int, now_h: float) -> bool:
	var hb: Dictionary = e.get("hurt_by", {})
	var k := str(pid)
	if not hb.has(k):
		return false
	return now_h - float(hb[k]) <= float(cfg().get("keep_fighting_h", 0.5))


static func _try_attack_player(a: GameAuthority, e: Dictionary, pid: int, lethal_ok: bool) -> void:
	if not a.players.has(pid) or OneLife.is_out(a, pid):
		return
	var w := str(e.get("weapon", "club"))
	var last_h := float(e.get("attack_h", -INF))
	if a.clock.hours - last_h < weapon_swing_h(w):
		return
	var v := a.vitals(pid)
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)
	var cur_hp := Survival.health(v)
	var drive_hp := float(cfg().get("drive_off_hp", 30.0))
	if not lethal_ok and cur_hp <= drive_hp:
		e["attack_h"] = a.clock.hours
		if not bool(e.get("warned_drive", false)):
			e["warned_drive"] = true
			a.feedback.emit(pid, "%s warns you to back off: they only came for your stores." % str(e.get("name", "The raider")))
		return
	e["attack_h"] = a.clock.hours
	var dmg := weapon_damage(w)
	if not lethal_ok and cur_hp - dmg < drive_hp:
		dmg = maxf(0.0, cur_hp - drive_hp)
	if dmg <= 0.0:
		return
	Survival.hurt(v, dmg)
	Knockback.push_from(a, pid, e["pos"], dmg)
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, CAUSE_DEATH)
		return
	a.feedback.emit(pid, "%s strikes you with a %s (health %d)." % [
		str(e.get("name", "A raider")), ItemDefs.item_name(w).to_lower(), roundi(Survival.health(v))])


static func _take_from_store(a: GameAuthority, raider: Dictionary, store: Dictionary, room_h: float) -> float:
	if room_h <= 0.0:
		return 0.0
	var cs: Array = Storage.contents(store)
	if not raider.has("loot"):
		raider["loot"] = []
	var took_h := 0.0
	var passes := [["food"], ["tools"], []]
	for want_kinds in passes:
		for i in cs.size():
			if took_h >= room_h:
				break
			var st = cs[i]
			if st == null or int(st.get("count", 0)) <= 0:
				continue
			var uw := Settlements.unit_worth(st)
			if uw <= 0.0:
				continue
			var kind := Settlements.kind_of(str(st["item"]))
			if not (want_kinds as Array).is_empty() and not (kind in want_kinds):
				continue
			var can_take := maxi(1, floori((room_h - took_h) / uw)) if uw <= (room_h - took_h) + 0.0001 else 0
			if can_take <= 0 and took_h <= 0.0001:
				can_take = 1   # always take at least one valuable item if empty-handed
			var n := mini(can_take, int(st["count"]))
			if n <= 0:
				continue
			var piece := Inventory.piece_of(st, n)
			st["count"] = int(st["count"]) - n
			if int(st["count"]) <= 0:
				cs[i] = null
			(raider["loot"] as Array).append(piece)
			took_h += uw * n
	raider["carried_h"] = float(raider.get("carried_h", 0.0)) + took_h
	if took_h > 0.0:
		a.entities.changed(int(store["id"]))
	return took_h


# --- spatial queries -----------------------------------------------------------

static func _find_player_camp_pos(a: GameAuthority, s_pos: Vector3, search_m: float, pid: int) -> Vector3:
	var best_pos := Vector3.INF
	var best_d := search_m
	for e in _player_stores(a, s_pos, search_m):
		if _store_worth_h(e) <= 0.0:
			continue
		var p: Vector3 = e["pos"]
		var d := Vector2(p.x - s_pos.x, p.z - s_pos.z).length()
		if d < best_d:
			best_d = d
			best_pos = p
	if best_pos != Vector3.INF:
		return best_pos
	if a.players.has(pid):
		var pp: Vector3 = a.players[pid]["pos"]
		if Vector2(pp.x - s_pos.x, pp.z - s_pos.z).length() <= search_m:
			return pp
	return Vector3.INF


static func _find_rich_camp(a: GameAuthority, s_pos: Vector3, search_m: float, store_m: float, rich_h: float) -> Vector3:
	for e in _player_stores(a, s_pos, search_m):
		var p: Vector3 = e["pos"]
		if camp_worth_at(a, p, store_m) >= rich_h:
			return p
	return Vector3.INF


static func camp_worth_at(a: GameAuthority, pos: Vector3, radius_m: float) -> float:
	var total := 0.0
	for e in _player_stores(a, pos, radius_m):
		total += _store_worth_h(e)
	return total


## Stores a player set down or built ("by" is their id). What the world made
## (old sites, ruins, camps, a smithy's basket) is no player's camp.
static func _player_stores(a: GameAuthority, pos: Vector3, radius_m: float) -> Array:
	var out: Array = []
	for e in a.entities.within_xz(pos, radius_m, ["storage"]):
		if int(e.get("by", 0)) > 0:
			out.append(e)
	return out


static func _store_worth_h(store: Dictionary) -> float:
	var total := 0.0
	for st in Storage.contents(store):
		if st != null:
			total += Settlements.unit_worth(st) * int(st.get("count", 0))
	return total


static func _find_lootable_store(a: GameAuthority, camp_pos: Vector3, radius_m: float) -> Dictionary:
	var best := {}
	var best_d := INF
	for e in _player_stores(a, camp_pos, radius_m):
		if _store_worth_h(e) <= 0.0:
			continue
		var d := Vector2((e["pos"] as Vector3).x - camp_pos.x, (e["pos"] as Vector3).z - camp_pos.z).length()
		if d < best_d:
			best_d = d
			best = e
	return best


static func _nearest_player_to(a: GameAuthority, pos: Vector3, max_m: float) -> int:
	var best := -1
	var bd := max_m
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue
		var q: Vector3 = a.players[pid]["pos"]
		var d := Vector2(q.x - pos.x, q.z - pos.z).length()
		if d <= bd:
			bd = d
			best = int(pid)
	return best


static func _nearest_player_dist(a: GameAuthority, pos: Vector3) -> float:
	var bd := INF
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue
		var q: Vector3 = a.players[pid]["pos"]
		bd = minf(bd, Vector2(q.x - pos.x, q.z - pos.z).length())
	return bd


static func _move_step(a: GameAuthority, e: Dictionary, target: Vector3, speed_mps: float, dt: float) -> void:
	var pos: Vector3 = e["pos"]
	var flat := Vector2(target.x - pos.x, target.z - pos.z)
	if flat.length() < 0.05:
		return
	var step_m := minf(flat.length(), speed_mps * maxf(0.05, dt))
	var dir := flat.normalized()
	var nx := pos.x + dir.x * step_m
	var nz := pos.z + dir.y * step_m
	var g = Animals.land_spot(a, nx, nz, pos.y) if a.world != null else null
	var next_p: Vector3 = g if g != null else Vector3(nx, pos.y, nz)
	e["pos"] = next_p
	e["to"] = next_p
	e["t0"] = a.clock.hours
	e["t1"] = a.clock.hours
	e["yaw"] = Settlements._face(pos, next_p)
	e["face"] = e["yaw"]
	a.entities.changed(int(e["id"]))
