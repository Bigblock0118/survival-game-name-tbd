extends RefCounted
## Smoke checks for the ash-marked keeping pace with the player (asked for by
## Kyle, 2026-12-29; BanditPace). Own file, found by the smoke test by itself;
## sets up all it needs and puts it back.


static func run(t) -> void:
	print("-- The ash-marked keep pace with you")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	var saved_journal: Array = (a.players[1].get("journal", []) as Array).duplicate(true)
	var saved_vitals: Dictionary = (a.players[1]["vitals"] as Dictionary).duplicate(true)
	a.survival_frozen = true
	_clear(a)
	_steps(t, a)
	_kits(t)
	var home := _spot(a, saved_pos)
	if home == Vector3.INF:
		t.check(false, "a spot on land away from band camps for the pace checks")
	else:
		_roaming(t, a, home)
		_clear(a)
		_camp_grows(t, a, home)
	_clear(a)
	t._clear_inv()
	a.players[1]["journal"] = saved_journal
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["vitals"] = saved_vitals
	t._stand(saved_pos)
	a.survival_frozen = false


static func _clear(a: GameAuthority) -> void:
	for ty in Fighters.TYPES:
		for e in a.entities.typed(ty):
			a.entities.remove(int(e["id"]))
	for ty in ["fire", "storage"]:
		for e in a.entities.typed(ty):
			if e.has("bandit_camp"):
				a.entities.remove(int(e["id"]))


static func _spot(a: GameAuthority, near: Vector3) -> Vector3:
	for r: float in [300.0, 340.0, 380.0, 420.0]:
		for i in 8:
			var ang := float(i) * TAU / 8.0 + 0.3
			var x := near.x + cos(ang) * r
			var z := near.z + sin(ang) * r
			var g = Animals.land_spot(a, x, z, a.world.ground_height_at(x, z, near.y + 30.0))
			if g != null and not Bandits.near_band(a, g):
				return g
	return Vector3.INF


## The step follows what the player has made, highest first.
static func _steps(t, a: GameAuthority) -> void:
	a.players[1]["journal"] = []
	t.check(BanditPace.step_of(a, 1) == 0, "a player who has made nothing is at the stone step")
	Journal.made(a, 1, "war_club")
	t.check(BanditPace.step_of(a, 1) == 1, "making a war club takes you to the next step")
	Journal.made(a, 1, "copper_spear")
	t.check(BanditPace.step_of(a, 1) == 2, "a copper spear: the copper step")
	Journal.made(a, 1, "bronze_sword")
	t.check(BanditPace.step_of(a, 1) == 3, "a bronze sword: the bronze step")
	a.players[1]["journal"] = []


## A bandit is at the step or one below, never ahead; gear from that step.
static func _kits(t) -> void:
	var ahead := 0
	var below := 0
	var wrong := 0
	var armoured := 0
	var base_q := float(Fighters.cfg("fight")["weapon_q"])
	for i in 300:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + i
		var k := BanditPace.kit(rng, 2)
		var s := int(k["step"])
		ahead += 1 if s > 2 else 0
		below += 1 if s == 1 else 0
		if not str(k["weapon"]) in (BanditPace.step_cfg(s)["weapons"] as Array):
			wrong += 1
		if not is_equal_approx(float(k["q"]), base_q + float(BanditPace.cfg()["q_per_step"]) * s):
			wrong += 1
		armoured += 1 if not (k["armour"] as Array).is_empty() else 0
	t.check(ahead == 0, "no bandit is ever a step ahead of the player")
	t.check(below > 60 and below < 200, "some lag a step behind (%d of 300)" % below)
	t.check(wrong == 0, "weapons and quality come from their own step")
	t.check(armoured > 60, "at the copper step many wear armour (%d of 300)" % armoured)
	var rng0 := RandomNumberGenerator.new()
	rng0.seed = 5
	var k0 := BanditPace.kit(rng0, 0)
	t.check(int(k0["step"]) == 0 and (k0["armour"] as Array).is_empty(), "at the stone step: no armour, as before")


static func _roaming(t, a: GameAuthority, home: Vector3) -> void:
	t._stand(home)
	a.players[1]["journal"] = []
	Journal.made(a, 1, "copper_dagger")
	var ids := Bandits.come(a, 1)
	t.check(not ids.is_empty(), "a group comes for a copper-step player")
	if ids.is_empty():
		return
	var ok := true
	for id in ids:
		var e := a.entities.get_entity(int(id))
		var s := int(e.get("step", -1))
		ok = ok and (s == 1 or s == 2) and str(e["weapon"]) in (BanditPace.step_cfg(s)["weapons"] as Array)
	t.check(ok, "they carry gear of the copper step, or one below")
	# Armour softens the player's blows, and drops with them.
	var id0 := int(ids[0])
	var e0 := a.entities.get_entity(id0)
	e0["armour"] = ["hide_armour"]
	e0["hp"] = 100.0
	var res := {}
	Fighters.struck(a, 1, id0, e0, 10.0, res)
	t.check(is_equal_approx(Fighters.hp(e0), 92.5), "hide armour takes a quarter off a blow (%.1f of 100 left)" % Fighters.hp(e0))
	var at := Settlements.pos_at(e0, a.clock.hours)
	e0["hp"] = 1.0
	Fighters.struck(a, 1, id0, e0, 50.0, res)
	var found := false
	for it in a.entities.within_xz(at, 4.0, ["item"]):
		found = found or str(it.get("item", "")) == "hide_armour"
	t.check(bool(res.get("killed", false)) and found, "killed, a bandit drops the armour they wore")
	for it in a.entities.within_xz(at, 4.0, ["item"]):
		a.entities.remove(int(it["id"]))
	a.players[1]["journal"] = []


static func _camp_grows(t, a: GameAuthority, home: Vector3) -> void:
	a.players[1]["journal"] = []
	t._stand(home + Vector3(0, 0, 250))
	var k := "pace,0"
	var rec := BanditCamps.lay_out(a, k, home)
	BanditCamps.records(a)[k] = rec
	t.check(int(rec.get("step", -1)) == 0, "a camp laid out by a stone-step player starts at the stone step")
	Journal.made(a, 1, "copper_knife")
	t._stand(home + Vector3(0, 0, 50))
	BanditCamps._wake_or_sleep(a, rec)
	t.check(int(rec.get("step", -1)) == 2, "it grows to the copper step when a copper-step player comes near")
	var grown: Array = rec.get("grown", [])
	t.check(grown.size() >= 1, "and sets out new stores of those steps' goods (%d)" % grown.size())
	var copper := false
	for sid in grown:
		var st := a.entities.get_entity(int(sid))
		for sl in (st.get("item", {}) as Dictionary).get("contents", []):
			if sl != null and str(sl["item"]) in ["copper_spear", "copper_dagger", "copper_knife", "hide_armour", "wooden_shield", "copper_cake"]:
				copper = true
	t.check(copper, "copper goods among them")
	var gs := BanditCamps.guards_of(a, rec)
	var geared := not gs.is_empty()
	for e in gs:
		geared = geared and int(e.get("step", -1)) >= 1
	t.check(geared, "its guards come out at the new step")
	# Away and back: no more stores for a step already set out.
	t._stand(home + Vector3(0, 0, 250))
	BanditCamps._wake_or_sleep(a, rec)
	t._stand(home + Vector3(0, 0, 50))
	BanditCamps._wake_or_sleep(a, rec)
	t.check((rec.get("grown", []) as Array).size() == grown.size(), "a step's goods are set out once, never again")
	for sid in rec.get("grown", []):
		a.entities.remove(int(sid))
	BanditCamps.records(a).erase(k)
	a.players[1]["journal"] = []
