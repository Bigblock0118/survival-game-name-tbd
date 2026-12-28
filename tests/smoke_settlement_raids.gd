extends RefCounted
## Smoke checks for settlement raids both ways (SettlementRaids; Block,
## questions 2265 and 2270 to 2275). Discovered automatically by
## tests/step_finder.gd (`static func run(t)`).


static func run(t) -> void:
	print("-- Settlement raids: both ways, weapons, flee, warning, near-only, looting")
	var a: GameAuthority = t.authority
	var bad: Array = []
	for err in GameData.errors():
		if str(err).begins_with("trade.json"):
			bad.append(err)
	t.check(bad.is_empty(), "trade.json raids config validates cleanly (%s)" % str(bad))
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "test world has a band site for raid checks")
	if sites.is_empty():
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	var saved_frozen := a.survival_frozen
	var saved_vitals: Dictionary = (a.players[1]["vitals"] as Dictionary).duplicate(true)
	var had_p2 := a.players.has(2)
	var saved_last_swing: int = int(a.players[1].get("last_swing", -100000))
	a.survival_frozen = true
	# Earlier steps of a shard leave copper carried or in a journal, which makes
	# it known for good (Settlements.copper_known): start with neither.
	var held := {}
	for pid in a.players:
		held[pid] = [a.players[pid]["inv"], a.players[pid].get("journal", [])]
		a.players[pid]["inv"] = Inventory.create()
		a.players[pid]["journal"] = []
	var s: Dictionary = sites[0]
	var sid := str(s["id"])
	var sp: Vector3 = s["pos"]
	a.world.get_block(floori(sp.x), floori(sp.y), floori(sp.z))
	_test_player_raids_settlement(t, a, s, sid)
	_cleanup_entities(a)
	_test_settlement_raids_player(t, a, s, sid)
	_cleanup_entities(a)
	_test_save_roundtrip(t, a, s, sid)
	_cleanup_entities(a)
	if not had_p2 and a.players.has(2):
		a.players.erase(2)
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.players[1]["vitals"] = saved_vitals
	a.players[1]["last_swing"] = saved_last_swing
	a.survival_frozen = saved_frozen
	for pid in held:
		if a.players.has(pid):
			a.players[pid]["inv"] = held[pid][0]
			a.players[pid]["journal"] = held[pid][1]


static func _cleanup_entities(a: GameAuthority) -> void:
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	for e in a.entities.typed("storage"):
		if bool(e.get("_raid_test", false)):
			a.entities.remove(int(e["id"]))
	for e in a.entities.typed("item"):
		if bool(e.get("_raid_test", false)):
			a.entities.remove(int(e["id"]))


static func _test_player_raids_settlement(t, a: GameAuthority, s: Dictionary, sid: String) -> void:
	a.settlements = {}
	a.clock.hours = 48.0   # Year 1, spring
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	# Seed a second independent band record to verify isolation (question 2274 (b)).
	var other_sid := "999,999,0"
	Settlements.bands(a)[other_sid] = {"sid": other_sid, "name": "Other band", "people": [], "stores": [], "goodwill": {"1": 10.0, "2": 5.0}}
	rec["goodwill"] = {"1": 5.0, "2": 5.0}
	# Age-appropriate weapons (question 2271).
	var stone_list: Array = SettlementRaids.cfg()["stone_weapons"]
	var copper_list: Array = SettlementRaids.cfg()["copper_weapons"]
	a.settlements["copper"] = false
	var w_stone := SettlementRaids.weapon_for(a, rec["people"][0])
	t.check(w_stone in stone_list and SettlementRaids.weapon_damage(w_stone) > 0.0,
		"stone age person picks stone weapon (%s)" % w_stone)
	a.settlements["copper"] = true
	var w_copper := SettlementRaids.weapon_for(a, rec["people"][0])
	t.check(w_copper in copper_list and SettlementRaids.weapon_damage(w_copper) > 0.0,
		"copper age person picks copper weapon (%s)" % w_copper)
	a.settlements["copper"] = false
	# Bring people out near player 1.
	t._stand((s["pos"] as Vector3) + Vector3(2.0, 0.0, 0.0))
	Settlements.step(a, 2.0)
	var people := a.entities.typed(Settlements.TYPE)
	t.check(not people.is_empty(), "band people spawn near player for combat test")
	if people.is_empty():
		return
	var target_e: Dictionary = people[0]
	var target_id := int(target_e["id"])
	var target_name := str(target_e["name"])
	var start_people := (rec["people"] as Array).size()
	# Strike person via SettlementRaids.strike (host path from GameAuthority._swing_entity).
	a.players[1]["last_swing"] = -100000
	var p_pos: Vector3 = target_e["pos"]
	a.players[1]["pos"] = p_pos + Vector3(1.5, 0.0, 0.0)
	var r := SettlementRaids.strike(a, 1, target_id, target_e, "stone_tipped_spear", 60.0)
	t.check(bool(r.get("hit", false)), "striking a settlement person lands damage")
	t.check(str(target_e.get("raid_state", "")) == "fight", "struck person fights back")
	t.check(str(target_e.get("weapon", "")) in stone_list, "fighting person carries stone-age weapon")
	t.check(float(target_e.get("hp", 100.0)) < float(target_e.get("max_hp", 100.0)), "person hp drops on hit")
	# Refuses trade while fighting.
	var open_r := Settlements.interact(a, 1, target_id, target_e)
	t.check(not bool(open_r.get("ok", true)), "fighting person refuses to trade")
	# Standing drops ONLY for offending player 1 on ONLY raided settlement (2274 (b), 2275 (a)).
	t.check(Settlements.goodwill(rec, 1) < 5.0, "raided settlement standing fell for attacker")
	t.check(is_equal_approx(Settlements.goodwill(rec, 2), 5.0), "raided settlement standing untouched for innocent player 2")
	t.check(is_equal_approx(Settlements.goodwill(Settlements.bands(a)[other_sid], 1), 10.0),
		"other settlement standing completely untouched (question 2274 (b))")
	# Person fights back and hurts player when within reach.
	var v1 := a.vitals(1)
	v1["health"] = 100.0
	target_e["attack_h"] = -100.0
	a.players[1]["pos"] = (target_e["pos"] as Vector3) + Vector3(1.0, 0.0, 0.0)
	SettlementRaids.step_person(a, s, rec, target_e, 0.2)
	t.check(Survival.health(v1) < 100.0, "fighting person strikes player back (hp %.1f)" % Survival.health(v1))
	# Verify Thrust.find / SettlementRaids.find_on_ray hits person on look line.
	var eye := (target_e["pos"] as Vector3) + Vector3(0.0, 1.0, 2.0)
	var ray_hit := SettlementRaids.find_on_ray(a.world, a.entities, eye, Vector3(0.0, 0.0, -1.0), 4.0)
	t.check(not ray_hit.is_empty() and int(ray_hit["id"]) == target_id, "find_on_ray locates person for Thrust and Hunting")
	# Badly hurt person breaks off and flees (question 2271 (a)).
	var flee_hp := float(target_e["max_hp"]) * float(SettlementRaids.cfg()["flee_ratio"])
	target_e["hp"] = flee_hp + 2.0
	var res_flee := {}
	SettlementRaids.hit(a, 1, target_id, target_e, 3.0, res_flee)
	t.check(str(target_e.get("raid_state", "")) == "flee", "badly hurt person breaks off and flees")
	# Killing removes exact person from rec["people"] and calls SettlementGrowth.mark_raided.
	var res_kill := {}
	SettlementRaids.hit(a, 1, target_id, target_e, 200.0, res_kill)
	t.check(bool(res_kill.get("killed", false)), "lethal blow kills settlement person")
	t.check(a.entities.get_entity(target_id).is_empty(), "killed person entity is removed")
	t.check((rec["people"] as Array).size() == start_people - 1, "killed person removed from band record exactly once")
	var still_there := false
	for pd in rec["people"]:
		if str((pd as Dictionary).get("name", "")) == target_name:
			still_there = true
	t.check(not still_there, "specific killed person (%s) stays dead in record" % target_name)
	t.check(int(rec.get("raids", 0)) >= 1 and str(rec.get("last_change", "")) == "raided",
		"killing a person triggers SettlementGrowth.mark_raided")


static func _test_settlement_raids_player(t, a: GameAuthority, s: Dictionary, sid: String) -> void:
	a.settlements = {}
	# Summer (not hungry), neutral standing, no rich camp -> NO raid warning.
	a.clock.hours = 24.0 * 35.0
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	t.check(Calendar.season(a.clock.hours) != "winter", "season is calm for no-cause check")
	var camp_pos: Vector3 = (s["pos"] as Vector3) + Vector3(30.0, 0.0, 0.0)
	a.players[1]["pos"] = camp_pos + Vector3(200.0, 0.0, 0.0)
	rec["goodwill"] = {"1": 0.0}
	t.check(not SettlementRaids.check_warning(a, s, rec), "no raid warning without cause (question 2270)")
	# Place rich player storage near the band during a hungry season (winter).
	var winter_h := Calendar.year_days() * 24.0 * 0.8
	a.clock.hours = winter_h
	# Confirm we landed in a hungry season.
	var hungry: Array = SettlementRaids.cfg()["hungry_seasons"]
	if not (Calendar.season(a.clock.hours) in hungry):
		a.clock.hours = 24.0
	var store_id := a.entities.add({
		"type": "storage",
		"pos": camp_pos,
		"by": 1,
		"item": {"item": "basket", "count": 1, "contents": [
			Quality.make_stack("meat_dried", 12),
			Quality.make_stack("stone_tipped_spear", 2),
		]},
		"_raid_test": true,
	})
	a.players[1]["pos"] = camp_pos + Vector3(2.0, 0.0, 0.0)
	# A store no player set down (an old cache, a smithy's basket) is no camp.
	var store: Dictionary = a.entities.get_entity(store_id)
	store.erase("by")
	t.check(not SettlementRaids.check_warning(a, s, rec) and SettlementRaids.camp_worth_at(a, camp_pos, 4.0) == 0.0,
		"a store nobody placed draws no raid")
	store["by"] = 0
	t.check(not SettlementRaids.check_warning(a, s, rec), "a world-made store (by 0) draws no raid")
	store["by"] = 1
	# A band far from every player is not looked at.
	a.players[1]["pos"] = camp_pos + Vector3(600.0, 0.0, 0.0)
	SettlementRaids.step(a, 0.2)
	t.check(not SettlementRaids.has_warning(rec), "a band far from every player is skipped")
	a.players[1]["pos"] = camp_pos + Vector3(2.0, 0.0, 0.0)
	SettlementRaids.step(a, 0.2)
	t.check(SettlementRaids.has_warning(rec), "the step warns once a player is near")
	rec.erase("raid_warning")
	t.check(SettlementRaids.check_warning(a, s, rec), "hungry season + rich nearby camp warns first")
	t.check(SettlementRaids.has_warning(rec) and str(rec["raid_warning"]["cause"]) == "hungry", "warning cause recorded as hungry")
	# Trade/gift clears pending warning (question 2270 (a)).
	var cleared := SettlementRaids.on_trade(a, rec, 1, [Quality.make_stack("meat_dried", 5)], [])
	t.check(cleared and not SettlementRaids.has_warning(rec), "gift clears pending hungry raid warning")
	# Low standing warns first (cause 1).
	rec["goodwill"] = {"1": float(SettlementRaids.cfg()["low_standing_h"]) - 2.0}
	t.check(SettlementRaids.check_warning(a, s, rec), "low standing triggers raid warning")
	t.check(str(rec["raid_warning"]["cause"]) == "low_standing", "warning cause recorded as low_standing")
	# Far player: raid does NOT launch even when due (question 2272 (a)).
	a.clock.hours = float(rec["raid_warning"]["due_h"]) + 1.0
	a.players[1]["pos"] = camp_pos + Vector3(200.0, 0.0, 0.0)
	t.check(not SettlementRaids.try_launch_raid(a, s, rec), "raid does NOT launch while player is far away (question 2272)")
	t.check(SettlementRaids.has_warning(rec), "deferred warning remains until player is near")
	# Near player, asleep -> raid launches AND wakes player (question 2272 (a)).
	a.players[1]["pos"] = camp_pos + Vector3(2.0, 0.0, 0.0)
	var v1 := a.vitals(1)
	v1["asleep"] = true
	v1["health"] = float(SettlementRaids.cfg()["drive_off_hp"]) - 5.0
	t.check(SettlementRaids.try_launch_raid(a, s, rec), "raid launches when player is near camp")
	t.check(not a._asleep(1), "raid wakes a sleeping player near the camp (question 2272)")
	var raiders: Array = []
	for e in a.entities.typed(Settlements.TYPE):
		if SettlementRaids.is_raider(e):
			raiders.append(e)
	t.check(not raiders.is_empty(), "raider entities spawned at player camp")
	# At most once a season (question 2270 (a)).
	t.check(not SettlementRaids.check_warning(a, s, rec), "no second raid warning in the same season")
	if not raiders.is_empty():
		var r0: Dictionary = raiders[0]
		# Drive off without killing when player did NOT keep fighting (question 2273 (a)).
		r0["pos"] = (a.players[1]["pos"] as Vector3) + Vector3(1.0, 0.0, 0.0)
		r0["attack_h"] = -100.0
		r0["hurt_by"] = {}
		var hp_before := Survival.health(v1)
		SettlementRaids.step_raider(a, r0, 0.2)
		t.check(Survival.health(v1) >= hp_before, "raider does not kill passive low-hp player (question 2273)")
		# When player DID keep fighting, raider attacks for real damage.
		r0["hurt_by"] = {"1": a.clock.hours}
		r0["attack_h"] = -100.0
		v1["health"] = 90.0
		SettlementRaids.step_raider(a, r0, 0.2)
		t.check(Survival.health(v1) < 90.0, "raider strikes back lethally when player keeps fighting (question 2273)")
		# Raider takes stores up to carry cap and switches to leave.
		a.players[1]["pos"] = camp_pos + Vector3(15.0, 0.0, 0.0)
		r0["hurt_by"] = {}
		r0["pos"] = camp_pos + Vector3(0.5, 0.0, 0.0)
		var worth_before := SettlementRaids.camp_worth_at(a, camp_pos, 4.0)
		SettlementRaids.step_raider(a, r0, 0.2)
		var worth_after := SettlementRaids.camp_worth_at(a, camp_pos, 4.0)
		t.check(worth_after < worth_before and float(r0.get("carried_h", 0.0)) > 0.0,
			"raider took stores from placed storage (%.1f -> %.1f h)" % [worth_before, worth_after])
		t.check(float(r0.get("carried_h", 0.0)) <= float(SettlementRaids.cfg()["carry_cap_h"]) + 1.5,
			"raider respects carry cap")
		# Force loaded -> leaves and deposits loot into band stores.
		r0["raid_state"] = "leave"
		r0["pos"] = camp_pos + Vector3(float(SettlementRaids.cfg()["flee_despawn_m"]) + 2.0, 0.0, 0.0)
		var band_stores_before := (rec.get("stores", []) as Array).size()
		SettlementRaids.step_raider(a, r0, 0.2)
		t.check(a.entities.get_entity(int(r0["id"])).is_empty(), "loaded raider despawns after fleeing far enough")
		t.check((rec.get("stores", []) as Array).size() >= band_stores_before, "retreating raider brings loot back to band")
	if not a.entities.get_entity(store_id).is_empty():
		a.entities.remove(store_id)


static func _test_save_roundtrip(t, a: GameAuthority, s: Dictionary, sid: String) -> void:
	a.settlements = {}
	a.clock.hours = 24.0
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	var dead_name := str((rec["people"][0] as Dictionary)["name"])
	rec["people"].remove_at(0)
	var sn := Settlements.season_no(a.clock.hours)
	rec["last_raid_season"] = sn
	rec["raid_warning"] = {"pid": 1, "cause": "low_standing", "at_h": 24.0, "due_h": 30.0, "camp_pos": [1.0, 2.0, 3.0]}
	var saved: Variant = JSON.parse_string(JSON.stringify(Settlements.to_save(a)))
	Settlements.from_save(a, saved)
	var loaded := Settlements.record(a, sid)
	t.check(int(loaded.get("last_raid_season", -1)) == sn, "last_raid_season round-trips through save JSON")
	t.check(SettlementRaids.has_warning(loaded) and str(loaded["raid_warning"]["cause"]) == "low_standing",
		"raid_warning round-trips through save JSON")
	var found_dead := false
	for pd in loaded["people"]:
		if str((pd as Dictionary).get("name", "")) == dead_name:
			found_dead = true
	t.check(not found_dead, "dead person stays removed after save/load round-trip")
