extends RefCounted
## Smoke checks for beachcombing and salt on the coast (asked for by Kyle,
## 2026-12-24; questions 4950 to 4952): what a gale throws up on the beach
## (Flotsam), the salt pan (boiling faster, the sun drying it: SaltPans),
## shell fishhooks and shell beads. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.
## Makes its own world on the sea shore and its own authority.


static func run(t) -> void:
	print("-- beachcombing and salt: flotsam after a gale, salt pans, shell hooks and beads")
	_data(t)
	_salt_pan_boil(t)
	var seed: int = t.world.world_seed
	var sb := Basins._near_sea(seed)
	var lk := Basins.lake(sb, seed)
	# The shore straight out from the sea's middle toward the start, or the
	# nearest stretch of it turned to either side that isn't rocky: a rock
	# shelf or sea cliff (TidePools) has no sand flats to work on.
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	var first_dir := toward
	var first_shore := Vector2.INF
	for turn in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.75, -1.75, 2.1, -2.1, 2.45, -2.45, 2.8, -2.8, 3.14]:
		toward = first_dir.rotated(turn)
		for i in 400:
			shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
			if mainland_dist(shore.x, shore.y, seed) >= 0.0:
				break
		if first_shore == Vector2.INF:
			first_shore = shore
		var side := Vector2(-toward.y, toward.x)
		var sandy := true
		for k in range(-4, 5):
			var p := shore + side * (k * 8.0)
			sandy = sandy and TidePools.rocky(p.x, p.y, seed) <= TidePools.ROCKY_FROM - 0.03
		if sandy:
			break
		if turn == 3.14:
			shore = first_shore
			toward = first_dir
	var at := Vector3(shore.x, 0.0, shore.y)
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [at])
	w.ensure_regions_near([at], 200.0)
	w.prefill(w.columns_near(at, 64.0))
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	at.y = w.ground_height_at(at.x, at.z, float(Basins.SEA_LEVEL + 8)) + 0.1
	a.add_player(1, at)
	_flotsam(t, a, at)
	_sun_pan(t, a, at)
	a.free()
	em.free()
	clock.free()
	w.free()


static func _data(t) -> void:
	for id in ["driftwood", "shell_fishhook", "shell_hook_line", "shell_bead", "shell_bead_string", "unfired_salt_pan", "salt_pan"]:
		t.check(not GameData.item(id).is_empty(), "item %s exists" % id)
	for r in ["shell_fishhook", "shell_hook_line", "shell_beads", "shell_bead_string", "unfired_salt_pan"]:
		t.check(not GameData.recipe(r).is_empty(), "recipe %s exists" % r)
	t.check(str(GameData.item("unfired_salt_pan")["greenware"]["fires_into"]) == "salt_pan", "an unfired salt pan fires into a salt pan")
	t.check(GameData.recipe("shell_fishhook")["surfaces"].has("sandstone") and GameData.recipe("shell_beads")["surfaces"].has("sandstone"),
		"shell hooks and beads are ground on a sandstone slab")
	# The shell hook catches better than a gorge and worse than a bone hook, fish by fish.
	var traps := GameData.animals_cfg("traps")
	var between := true
	for sp in (traps["shell_hook_line"]["catch"] as Dictionary):
		var s := float(traps["shell_hook_line"]["catch"][sp])
		if not (s > float(traps["gorge_line"]["catch"].get(sp, 0.0)) and s < float(traps["bone_hook_line"]["catch"].get(sp, 1.0))):
			between = false
	t.check(between, "a shell hook and line catches more than a gorge and less than a bone hook, for every fish")
	t.check(str((GameData.fire_cfg()["pieces"] as Dictionary).get("driftwood", "")) == "fuel", "driftwood burns as fuel")
	t.check((GameData.fire_cfg()["woodpile_items"] as Array).has("driftwood"), "driftwood stacks in a woodpile to dry")
	var dw := Quality.make_stack("driftwood")
	t.check(str(dw["state"]["parts"][0]["condition"]) == "green", "driftwood comes in soaked (green) until it dries")
	t.check(Flotsam.last_gale_h(null, Vector3.ZERO, 500.0) < 0.0, "no gales in a fixed climate")
	t.check(Settlements.unit_worth(Quality.make_stack("shell_bead_string")) > Settlements.unit_worth(Quality.make_stack("shell_bead")), "the bands value a string of shell beads above a loose bead")


static func _salt_pan_boil(t) -> void:
	var pot := {"pot": {"stack": Quality.make_stack("clay_pot"), "heat_h": 0.0, "food": []}}
	var pan := {"pot": {"stack": Quality.make_stack("salt_pan"), "heat_h": 0.0, "food": []}}
	t.check(absf(Boiling.boil_off(pan) - 2.0 * Boiling.boil_off(pot)) < 0.0001, "a salt pan on a fire boils off twice as fast as a pot (%.2f to %.2f l an hour)" % [Boiling.boil_off(pan), Boiling.boil_off(pot)])
	t.check(WaterContainers.capacity("salt_pan") > WaterContainers.capacity("clay_pot"), "a salt pan holds more brine than a pot")


static func _flotsam(t, a: GameAuthority, at: Vector3) -> void:
	var c := Flotsam.cfg()
	var sq := Flotsam.square_of(c, at)
	var ids := Flotsam.wash_once(a, at, sq, 100.0)
	t.check(ids.size() >= 4, "a gale's wash lays things on the beach (%d)" % ids.size())
	var on_line := true
	var kinds := {}
	var green := true
	for id in ids:
		var e := a.entities.get_entity(id)
		var p: Vector3 = e["pos"]
		var sd := Sea.shore_dist(a.world, p.x, p.z)
		var line: Array = c["line_m"]
		if sd < float(line[0]) - 0.6 or sd > float(line[1]) + 0.6:
			on_line = false
		var kind := str(e.get("item", e["type"]))
		kinds[kind] = true
		if kind == "driftwood" and str(e["state"]["parts"][0]["condition"]) != "green":
			green = false
		if e["type"] == "log" and (str(e["condition"]) != "green" or int(e["bark"]) != 0):
			green = false
	t.check(on_line, "everything lies along the tide line, just above high water")
	t.check(kinds.has("driftwood") and kinds.has("bladderwrack"), "the wash holds driftwood and wrack (%s)" % ", ".join(kinds.keys()))
	t.check(green, "washed-up wood is soaked and logs come barkless")
	t.check(Flotsam.wash_once(a, at, sq, 100.0).is_empty(), "one wash per gale for each stretch of shore")
	t.check(Flotsam.wash_once(a, at, sq, 90.0).is_empty(), "an older gale doesn't wash up again")
	t.check(not Flotsam.wash_once(a, at, sq, 160.0).is_empty(), "the next gale brings a new wash")
	var again := Flotsam.wash(a, at, Vector2i(sq.x, sq.y), 100.0)
	var same := again.size() == ids.size()
	t.check(same, "a wash is laid from the seed, the square and the gale alone")
	for id in again:
		a.entities.remove(id)


static func _sun_pan(t, a: GameAuthority, at: Vector3) -> void:
	var st := Quality.make_stack("salt_pan")
	var moved := Salt.fill(st, Salt.sea_g_per_l())
	t.check(moved > 3.9, "a salt pan fills with sea water (%.1f l)" % moved)
	var g := Salt.grams(st)
	var id := a._spawn_item(st, at)
	var e := a.entities.get_entity(id)
	t.check(SaltPans.sun_dries(e), "a salt pan lying on the ground is dried by the sun")
	var l := SaltPans.sun_litres(a.world, e["pos"], 0.0, 10.0)
	t.check(l > 0.0 and l < 1.0, "the sun takes a little water a day from a pan in the open (%.2f l in 10 hours)" % l)
	t.check(SaltPans.dry(a, id, e, 1.0) == 0 and absf(Liquids.amount(e) - (moved - 1.0)) < 0.001 and absf(Salt.grams(e) - g) < 0.01,
		"drying takes water and keeps the salt")
	var before := a.entities.item_ids_in_square(Vector2(at.x - 2.0, at.z - 2.0), 4.0).size()
	var n := SaltPans.dry(a, id, e, 10.0)
	t.check(n == floori(g / Salt.portion_g() + 0.0001) and n >= 2, "a dried pan of sea water leaves its salt (%d portions)" % n)
	t.check(Liquids.amount(e) <= 0.0001 and not Salt.holds_brine(e), "the dried pan is empty")
	t.check(a.entities.item_ids_in_square(Vector2(at.x - 2.0, at.z - 2.0), 4.0).size() == before + 1, "the salt lies beside the pan")
	t.check(SaltPans.sun_litres(a.world, e["pos"], 5.0, 5.0) == 0.0, "no time, no drying")


## The distance from the mainland's shore, islands left out. With islands
## (pull request 627) the first land out from a sea's middle can be an
## island, and sea_dist_at takes a flag to leave them out; main's has none
## yet, so this asks for the flag only where the function takes it.
static func mainland_dist(x: float, z: float, s: int) -> float:
	var sc: Script = Basins
	for m in sc.get_script_method_list():
		if str(m["name"]) == "sea_dist_at" and (m["args"] as Array).size() >= 4:
			return float(sc.callv("sea_dist_at", [x, z, s, false]))
	return Basins.sea_dist_at(x, z, s)
