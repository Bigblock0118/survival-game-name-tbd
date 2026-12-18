extends RefCounted
## Smoke checks for fire spread (asked for by Kyle, 2026-12-18; FireSpread):
## only flammable things burn, grass fires spread and burn out, a built
## piece burns away while stone beside it doesn't, a tree burns to a charred
## stump, water puts a fire out, and standing in one hurts. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.

const MINUTE := 1.0 / 60.0


static func run(t, site: Vector3i) -> void:
	print("-- Fire spread: grass, built pieces, trees, water")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	var sc: Dictionary = FireSpread.cfg()
	var saved_dry := float(sc["fixed_dryness"])
	var saved_base := float(sc["base_per_hour"])

	# Only flammable things are listed (Kyle).
	var bad := []
	for tn in (sc["blocks"] as Dictionary):
		if BlockRegistry.states_of_type(str(tn)).is_empty():
			bad.append(tn)
	t.check(bad.is_empty(), "every flammable block type in fire.json exists (%s)" % [bad])
	t.check(FireSpread.block_def(VoxelDefs.GRASS).is_empty() and FireSpread.block_def(VoxelDefs.DIRT).is_empty()
		and FireSpread.block_def(BlockRegistry.id("granite")).is_empty() and FireSpread.block_def(BlockRegistry.state_of("chimney")).is_empty(),
		"ground, stone and the chimney never burn")
	t.check(not FireSpread.block_def(BlockRegistry.state_of("thatch_roof", {"facing": "north"})).is_empty(),
		"a thatch roof burns")
	t.check(FireSpread.item_catch(Quality.make_stack("chert_nodule", 1)) == 0.0 and FireSpread.item_catch(Quality.make_stack("hammerstone", 1)) == 0.0,
		"stone items on the ground never burn")
	t.check(FireSpread.item_catch(Quality.make_stack("stick", 1)) > 0.0 and FireSpread.item_catch(Quality.make_stack("cut_grass", 1)) > 0.0,
		"dropped sticks and cut grass can burn")

	# On here only (the other tests keep it off), dry and quick.
	a.fire_spread = true
	sc["fixed_dryness"] = 1.0
	sc["base_per_hour"] = 200.0   # quick, so a few game minutes show it
	_clear_wild(a)

	# A grass fire: find a grown stand with grown neighbours near the site.
	var spot := _grass_patch(a, w, site)
	t.check(spot.x > -9999, "found tall grass to burn near the test site")
	if spot.x > -9999:
		var cands := FireSpread.candidates(a, Vector3(spot.x + 0.5, spot.y + 1.0, spot.z + 0.5), 1.0)
		var stand: Dictionary = {}
		for c in cands:
			if c["kind"] == "grass" and c["at"] == spot:
				stand = c
		var id := FireSpread.ignite(a, stand)
		t.check(id >= 0 and FireSpread.is_wild(a.entities.get_entity(id)), "a grass stand catches as a wild fire")
		for i in 6:
			Fires.step_all(a, MINUTE)
		t.check(_wild_count(a, "grass") > 1, "the grass fire spreads to the stands around it (%d burning)" % _wild_count(a, "grass"))
		for i in 30:
			Fires.step_all(a, MINUTE)
		t.check(a.grass["cut"].has(Vector2i(spot.x, spot.z)) and not a.entities.entities.has(id),
			"a burned-out grass fire leaves the stand burned short, and goes")
		var now := a.clock.hours
		t.check(FireSpread.burned_at(a.grass, spot.x, spot.z, now) >= 0.0
			and TallGrass.regrow_hours(a.grass, spot.x, spot.z) < float(TallGrass.cfg()["regrow_hours"]) - 0.01,
			"burned grass grows back faster than pulled grass (Kyle)")
		t.check(float(FireSpread.ash_fert(a, spot.x, spot.z)[0]) > 0.0 and float(FireSpread.ash_fert(a, spot.x + 500, spot.z)[0]) == 0.0,
			"ground tilled where it burned starts richer, like a dressing of wood ash (Kyle)")
		_clear_wild(a)

	# A built piece burns away; stone beside it doesn't.
	var b := Vector3i(site.x + 2, site.y + 1, site.z)
	var panel := BlockRegistry.state_of("wattle_wall", {"facing": "north"})
	w.set_block(b.x, b.y, b.z, panel)
	w.set_block(b.x + 1, b.y, b.z, BlockRegistry.id("granite"))
	var src := Fires.make_fire(Vector3(b.x - 0.5, b.y, b.z + 0.5))
	src["stage"] = "fuel"
	src["burn_h"] = 4.0
	src["heat_v"] = 60.0
	var src_id := a.entities.add(src, false)
	var caught := false
	for i in 60:
		Fires.step_all(a, MINUTE)
		if _wild_count(a, "block") > 0:
			caught = true
	t.check(not caught, "a campfire in its pit never spreads, even beside a wattle panel (Kyle)")
	a.entities.remove(src_id)
	sc["base_per_hour"] = 0.0   # from here on nothing new catches by itself
	# A lit torch held to the panel sets it alight (Kyle).
	t._clear_inv()
	a.give(1, "bark_torch", 1)
	t._select("bark_torch")
	var torch = Inventory.get_slot(a.inventory(1), t._addr_of("bark_torch"))
	Lights._light_on(a, torch)
	a.players[1]["pos"] = Vector3(b.x - 1.5, b.y, b.z + 0.5)
	var tgt := {"kind": "voxel", "micro": b * 2, "normal": Vector3i(-1, 0, 0)}
	t.check(RightClick.sends(a, 1, "bark_torch", tgt), "the player sends a lit torch's right-click at a wattle panel")
	var tr_res := a.request_place(1, "", tgt)
	t.check(tr_res.get("ok", false) and str(tr_res.get("action", "")) == "set_alight" and _wild_count(a, "block") == 1,
		"a lit torch right-clicked on a wattle panel sets it alight (%s)" % [tr_res])
	Lights._light_off(a, torch)
	t.check(not FireSpread.wants_torch(a, torch, tgt), "an unlit torch sets nothing alight")
	t._clear_inv()
	for i in 70:
		Fires.step_all(a, MINUTE)
	t.check(w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "the wattle panel burns away")
	t.check(w.get_block(b.x + 1, b.y, b.z) == BlockRegistry.id("granite"), "the stone beside it is untouched")
	w.set_block(b.x + 1, b.y, b.z, VoxelDefs.AIR)
	_clear_wild(a)

	# A tree burns down to a charred stump.
	var trees := a.entities.within_xz(Vector3(site) , 60.0, ["tree"])
	t.check(not trees.is_empty(), "a tree near the site to burn")
	if not trees.is_empty():
		var tr: Dictionary = trees[0]
		var tid := int(tr["id"])
		var fid := FireSpread.ignite(a, {"key": "e:%d" % tid, "kind": "tree", "id": tid, "pos": tr["pos"], "catch": 1.0})
		var hours := float(a.entities.get_entity(fid)["burn_h"])
		t.check(hours > 0.5, "a tree burns for a good while (%.1f h)" % hours)
		for i in int(ceil(hours * 60.0)) + 3:
			Fires.step_all(a, MINUTE)
		var stumps := a.entities.near(tr["pos"], 0.1, "stump")
		t.check(not a.entities.entities.has(tid) and not stumps.is_empty() and bool(stumps[0].get("burned", false)),
			"the burned tree leaves a charred stump")
		_clear_wild(a)

	# Animals run from a fire (Kyle).
	if spot.x > -9999:
		a.grass["cut"].erase(Vector2i(spot.x, spot.z))
		var hc := FireSpread.candidates(a, Vector3(spot.x + 0.5, spot.y + 1.0, spot.z + 0.5), 0.8)
		var hf := -1
		for c in hc:
			if c["kind"] == "grass" and c["at"] == spot:
				hf = FireSpread.ignite(a, c)
		var fp: Vector3 = a.entities.get_entity(hf)["pos"]
		var hare := Animals.make("hare", fp + Vector3(6.0, 0, 0))
		var hid := a.entities.add(hare, false)
		var he := a.entities.get_entity(hid)
		t.check(FireSpread.animal_flees(a, he, Animals.spec("hare"), 0.1) and str(he["state"]) == "flee"
			and (he["threat"] as Vector3).distance_to(fp) < 0.01, "an animal near a spreading fire runs from it (Kyle)")
		a.entities.remove(hid)
		_clear_wild(a)
		a.grass["cut"].erase(Vector2i(spot.x, spot.z))

	# Standing in it hurts; water puts it out and leaves what it was burning.
	if spot.x > -9999:
		var k := Vector2i(spot.x, spot.z)
		a.grass["cut"].erase(k)
		var cands2 := FireSpread.candidates(a, Vector3(spot.x + 0.5, spot.y + 1.0, spot.z + 0.5), 0.8)
		var gid := -1
		for c in cands2:
			if c["kind"] == "grass" and c["at"] == spot:
				gid = FireSpread.ignite(a, c)
		var fe := a.entities.get_entity(gid)
		a.players[1]["pos"] = fe["pos"]
		var v: Dictionary = a.players[1]["vitals"]
		var hp := Survival.health(v)
		a.survival_frozen = false
		FireSpread.hurt_players(a, MINUTE)
		t.check(Survival.health(v) < hp, "standing in a burning patch costs health")
		v["health"] = hp
		a.players[1]["pos"] = (fe["pos"] as Vector3) + Vector3(1.0, 0, 0)
		t._clear_inv()
		a.give(1, "bark_container", 1)
		t._select("bark_container")
		var cont = Inventory.get_slot(a.inventory(1), t._addr_of("bark_container"))
		cont["water_l"] = 1.0
		var res := a.request_place(1, "", {"kind": "entity", "id": gid})
		t.check(res.get("ok", false) and str(res.get("action", "")) == "douse", "a water container right-clicked onto the fire douses it (%s)" % [res])
		Fires.step_all(a, MINUTE)
		t.check(not a.entities.entities.has(gid) and not a.grass["cut"].has(k), "the doused fire goes and the grass is left standing")
		t._clear_inv()

	_clear_wild(a)
	sc["fixed_dryness"] = saved_dry
	sc["base_per_hour"] = saved_base
	a.fire_spread = false
	a.players[1]["pos"] = saved_pos


## A grown tall grass stand with at least three grown neighbours, near the site.
static func _grass_patch(a: GameAuthority, w: VoxelWorld, site: Vector3i) -> Vector3i:
	for r in range(0, 60):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := site.x + dx
				var z := site.z + dz
				var y := TallGrass.stand_y(w, x, z)
				if y < 0 or TallGrass.growth(a.grass, x, z, a.clock.hours) < 1.0:
					continue
				var n := 0
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if TallGrass.stand_y(w, x + o.x, z + o.y) >= 0 and TallGrass.growth(a.grass, x + o.x, z + o.y, a.clock.hours) >= 1.0:
						n += 1
				if n >= 3:
					return Vector3i(x, y, z)
	return Vector3i(-99999, 0, 0)


static func _wild_count(a: GameAuthority, kind: String) -> int:
	var n := 0
	for f in a.entities.typed("fire"):
		if str(f.get("wild", "")) == kind and FireSpread.SOURCES.has(str(f["stage"])):
			n += 1
	return n


static func _clear_wild(a: GameAuthority) -> void:
	for f in a.entities.typed("fire"):
		if FireSpread.is_wild(f):
			a.entities.remove(int(f["id"]))
