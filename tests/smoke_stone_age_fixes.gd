extends RefCounted
## Small fixes from the Stone Age playtest (2026-12-24, vault tasks T-0134 to
## T-0136): the cold warning names what is really making you cold, tall
## grass never reads "on ?", pelt names say their state once, and the F3
## tide line shows only near the sea.


static func run(t) -> void:
	_cold_advice(t)
	_tall_grass_base(t)
	_pelt_names(t)
	_tide_line(t)


## Dry on land in cold air: no "get out of the water"; standing in water: it says so.
static func _cold_advice(t) -> void:
	var a: GameAuthority = t.authority
	var pid := 7310
	var site: Vector3 = a.players[1]["pos"]
	a.add_player(pid, site)
	var v := a.vitals(pid)
	v["core"] = 35.0   # cold and shivering
	v["wet"] = 0.0
	var dry := PlayerSurvival.cold_causes(a, pid)
	var tip := str(PlayerSurvival.recovery_tip(v, "Body", dry)[1])
	t.check(not dry.has("water") and not tip.to_lower().contains("water"),
		"dry on land, the cold warning doesn't say to get out of water (%s: %s)" % [",".join(dry), tip])
	t.check(PlayerSurvival.recovery_tip(v, "Body", dry)[0] == "Warm up", "the action stays Warm up")
	t.check(not str(PlayerSurvival.recovery_tip(v, "Body")[1]).to_lower().contains("water"),
		"with no causes given the warning doesn't mention water either")
	var messages: Array[String] = []
	var hear := func(who: int, msg: String) -> void:
		if who == pid:
			messages.append(msg)
	a.feedback.connect(hear)
	var before := Survival.status_key(Survival.new_vitals())
	PlayerSurvival.announce_status(a, pid, before, Survival.status_key(v))
	t.check(messages.any(func(m): return m.begins_with("Body:") and not m.to_lower().contains("water")),
		"the stage message for a dry player names no water (%s)" % str(messages))
	# Water at the player's feet: the warning says to get out of it.
	var p: Vector3 = a.players[pid]["pos"]
	var cell := Vector3i(floori(p.x * 2.0), floori((p.y + 0.05) * 2.0), floori(p.z * 2.0))
	var was := a.world.get_micro(cell.x, cell.y, cell.z)
	a.world.set_micro(cell.x, cell.y, cell.z, VoxelDefs.WATER)
	var wet := PlayerSurvival.cold_causes(a, pid)
	a.world.set_micro(cell.x, cell.y, cell.z, was)
	var wet_tip := str(PlayerSurvival.recovery_tip(v, "Body", wet)[1])
	t.check(wet.has("water") and wet_tip.contains("standing in water") and wet_tip.contains("et out of the water"),
		"standing in water, the cold warning says so (%s)" % wet_tip)
	# Each cause is named only when it applies.
	var by_fire := PlayerSurvival.cold_tip(PackedStringArray(["air"]))
	t.check(by_fire.contains("the air is cold") and not by_fire.contains("no fire") and not by_fire.contains("wind"),
		"by a fire in cold air only the cold air is named (%s)" % by_fire)
	var all := PlayerSurvival.cold_tip(PackedStringArray(["wind", "air", "no_fire"]))
	t.check(all == "Your body is cold: the wind is chilling you, the air is cold and you have no fire near. Get out of the wind and warm up by a fire.",
		"the warning lists the causes and the advice for them (%s)" % all)
	a.feedback.disconnect(hear)
	a.players.erase(pid)


## No tall grass stand in the test world names the ground under it "?",
## half-height grass blocks included.
static func _tall_grass_base(t) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	var c: Vector3 = a.players[1]["pos"]
	var stands := 0
	var halves := 0
	var bad := []
	for dz in range(-48, 49):
		for dx in range(-48, 49):
			var x := floori(c.x) + dx
			var z := floori(c.z) + dz
			var y := TallGrass.stand_y(w, x, z)
			if y < 0:
				continue
			stands += 1
			if w.is_half_block(x, y, z):
				halves += 1
			var mc := Vector3i(x * 2, y * 2, z * 2)
			var base := VoxelHints.ground_name(w, mc, w.get_micro(mc.x, mc.y, mc.z))
			if base == "?" or base == "":
				bad.append(Vector3i(x, y, z))
	t.check(stands > 0 and bad.is_empty(), "no tall grass stand names its ground \"?\" (%d stands, %d on half blocks, bad at %s)" % [stands, halves, str(bad.slice(0, 3))])
	t.check(halves > 0, "the check covered half-height grass blocks, which read as subdivided (%d)" % halves)


## A fresh and a scraped pelt's names each say their state once; the hours left stay.
static func _pelt_names(t) -> void:
	for id: String in ["hare_pelt", "wolf_pelt", "aurochs_hide"]:
		var fresh := Quality.make_stack(id)
		var l := Inventory.label(fresh)
		t.check(l.count("fresh") == 1 and l.contains("(fresh, "), "a fresh %s says fresh once and keeps the hours left (%s)" % [id, l])
		var animal := id.get_slice("_", 0)
		t.check(l.to_lower().count(animal) == 1, "and names the animal once (%s)" % l)
	for id: String in ["hare_pelt_scraped", "wolf_pelt_scraped", "aurochs_hide_scraped"]:
		var st := Quality.make_stack(id)
		var l := Inventory.label(st)
		t.check(l.count("scraped") == 1, "a scraped pelt says scraped once (%s)" % l)
		t.check(l.to_lower().count(id.get_slice("_", 0)) == 1, "and names the animal once (%s)" % l)


## The F3 tide line: left out inland, shown at the sea.
static func _tide_line(t) -> void:
	var w: VoxelWorld = t.authority.world
	var c: Vector3 = t.authority.players[1]["pos"]
	var inland := Vector2(c.x, c.z)
	if Sea.shore_dist(w, inland.x, inland.y) > Sea.NEAR_SEA_M:
		t.check(Sea.debug_line(w, 14.0, inland) == "", "inland the F3 screen shows no tide line")
	var shore := Sea.nearest_shore(w, inland)
	if shore.x != INF:
		t.check(Sea.debug_line(w, 14.0, shore) != "", "by the sea it does (%s)" % Sea.debug_line(w, 14.0, shore))
	t.check(Sea.debug_line(w, 14.0) != "", "with no place given the line is still there (tests, old callers)")
