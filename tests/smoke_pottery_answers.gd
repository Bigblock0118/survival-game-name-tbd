extends RefCounted
## Smoke checks for Block's pottery, charcoal and stone answers (2026-12-18):
## timed burnishing of leather-hard greenware (Q240), greenware slumping in
## rain and water (Q241), the fuel setting the firing heat (Q242), the new
## pottery batch (Q244: lamp, tube hive, lid, water jar, whorls, loom
## weights), charcoal as fuel (Q287), wide-pit clamps (Q286) lit by a fire
## against the mound (Q285), and sandstone slabs, shale paving and hearths,
## malachite paint (Q163). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Pottery, charcoal and stone answers (Q240-244, Q285-287, Q163)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the pottery answers")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_batch(t, a)
	_burnish(t, a, site)
	_slump(t, a, site)
	_heat(t, a, site)
	_lid(t, a, site)
	_clamps(t, a, site)
	_stones(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## Q244: the new coil recipes, what they fire into and how they're drawn.
static func _batch(t, a: GameAuthority) -> void:
	for rid in ["unfired_lamp", "unfired_tube_hive", "unfired_lid", "unfired_water_jar", "unfired_whorl", "unfired_loom_weight"]:
		var r := GameData.recipe(rid)
		var g := Pottery.gdef(str(r.get("output", "")))
		var fired := str(g.get("fires_into", ""))
		t.check(Coiling.is_coil(r) and Coiling.validate(rid, r).is_empty() and not GameData.item(fired).is_empty()
			and PotModels.has_shape(EntityViews.shape_of(fired)) and EntityViews.SCATTER_SHAPES.has(EntityViews.shape_of(fired)),
			"%s is a coil recipe firing into %s, drawn as a clay box model" % [rid, fired])
	# Block's voxel look (2026-12-18): the question 244 pieces are box models
	# whose mesh spans exactly their boxes (centimetres in PotModels.BOXES).
	var boxed := true
	for shape in PotModels.BOXES:
		var m := PotModels.mesh(shape)
		var top := 0.0
		for b in PotModels.BOXES[shape]:
			top = maxf(top, float(b[4]) * 0.01)
		var box := m.get_aabb()
		boxed = boxed and m.get_surface_count() == 1 and absf(box.position.y) < 0.001 and absf(box.end.y - top) < 0.001
	t.check(boxed and PotModels.BOXES.size() == 6 and absf(PotModels.mesh("water_jar").get_aabb().size.y - 0.40) < 0.001,
		"the new pottery pieces are box models standing on y = 0 (water jar 40 cm tall)")
	var flat := func(_k): return StandardMaterial3D.new()
	t.check(HeldModels.build("clay_lamp", flat) != null and LightViews.anchor(HeldModels.build("clay_lamp", flat)) != null,
		"the box-model clay lamp builds in the hand with a flame anchor")
	t.check(Pottery.clay_of("unfired_water_jar") == 6 and Pottery.clay_of("unfired_lamp") == 1, "the water jar takes 6 clay, the lamp 1")
	t.check(Lights.is_lamp("clay_lamp") and HeldModels.has_model("clay_lamp"), "the clay lamp is a lamp with a held model")
	t.check(Bees.is_hive_item("clay_tube_hive") and int(GameData.item("clay_tube_hive")["beehive"]["max_combs"]) > int(GameData.item("bark_hive")["beehive"]["max_combs"]),
		"the clay tube hive is a hive that holds more combs than bark")
	t.check(WaterContainers.holds_water("water_jar") and WaterContainers.capacity("water_jar") > WaterContainers.capacity("clay_pot"),
		"the clay water jar holds water, more than a pot")
	t.check(int(GameData.recipe("unfired_whorl")["count"]) == 4 and int(GameData.recipe("unfired_loom_weight")["count"]) == 2,
		"one clay makes 4 spindle whorls or 2 loom weights")


## Q240: the light burnish on finishing, and the timed one on leather-hard clay.
static func _burnish(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "hammerstone", 1)
	t._select("hammerstone")
	var pot := Quality.make_stack("unfired_pot")
	pot["dry"] = 0.1
	var id := a._spawn_item(pot, Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var tgt := {"kind": "entity", "id": id}
	t.check(RightClick.sends(a, 1, "hammerstone", tgt) and Pottery.wants_burnish(a, "hammerstone", tgt), "a hammerstone right-clicked onto greenware on the ground is sent to burnish it")
	var res := a.request_place(1, "", tgt)
	t.check(not res.get("ok", true), "wet greenware can't be burnished: the stone smears it")
	var e := a.entities.get_entity(id)
	e["dry"] = 0.5
	t.check(Pottery.describe_line(e).contains("leather-hard"), "leather-hard greenware says it can be burnished")
	for k in int(Pottery.cfg()["burnish_strokes"]):
		res = a.request_place(1, "", tgt)
	t.check(res.get("action", "") == "burnish" and bool(e.get("burnished_fine", false)), "a few strokes on leather-hard clay give a fine burnish")
	e.erase("burnished_fine")
	e["dry"] = 0.95
	res = a.request_place(1, "", tgt)
	t.check(not res.get("ok", true) and not bool(e.get("burnished_fine", false)), "too dry, it only scratches")
	a.entities.remove(id)
	# The finishes: fine seeps least and fires a little better.
	var base := Quality.make_stack("unfired_pot")
	base["q"] = 50.0
	var light := base.duplicate(true)
	light["burnished"] = true
	var fine := light.duplicate(true)
	fine["burnished_fine"] = true
	var fp: Dictionary = Pottery.fired_stacks(fine, false)[0]
	var lp: Dictionary = Pottery.fired_stacks(light, false)[0]
	var pp: Dictionary = Pottery.fired_stacks(base, false)[0]
	t.check(Pottery.leak_mult(fp) < Pottery.leak_mult(lp) and Pottery.leak_mult(lp) < Pottery.leak_mult(pp)
		and float(fp["q"]) > float(lp["q"]) and not fp.has("burnish_n"),
		"finely burnished pots seep least and fire a little better (q %.0f vs %.0f)" % [float(fp["q"]), float(lp["q"])])


## Q241: greenware in water or soaked by rain slumps back into clay.
static func _slump(t, a: GameAuthority, site: Vector3i) -> void:
	var at := Vector3(site.x + 1.5, site.y + 1, site.z + 1.5)
	var jar := Quality.make_stack("unfired_jar")
	var id := a._spawn_item(jar, at)
	var e := a.entities.get_entity(id)
	t.check(not Pottery.slumps(a, id, e), "dry greenware under a clear sky stays put")
	e["soak"] = float(Pottery.cfg()["slump_rain_h"]) + 0.1
	var clay_before := a.entities.near(at, 0.6, "item").filter(func(x): return x.get("item", "") == "clay").size()
	t.check(Pottery.slumps(a, id, e) and a.entities.get_entity(id).is_empty(), "rain-soaked greenware slumps")
	var clay := a.entities.near(at, 0.6, "item").filter(func(x): return x.get("item", "") == "clay")
	t.check(clay.size() > clay_before and int(clay[clay.size() - 1].get("count", 0)) == Pottery.clay_of("unfired_jar"),
		"and gives back its %d clay" % Pottery.clay_of("unfired_jar"))
	for c in clay:
		a.entities.remove(int(c["id"]))
	# Rain: with seasons on, find a rainy hour and let it fall on a pot.
	Climate.set_fixed(false)
	var saved_h := a.clock.hours
	var rainy := -1.0
	for h in range(24, 24 * 60, 3):
		if Weather.precip(float(h)) > 0.6 and Weather.precip(float(h) - 1.0) > 0.6:
			rainy = float(h)
			break
	if rainy > 0.0:
		var bowl := Quality.make_stack("unfired_bowl")
		var bid := a._spawn_item(bowl, at)
		var be := a.entities.get_entity(bid)
		a.clock.hours = rainy
		var exposed := Weather.exposed(a.world, at)
		Pottery.dry_item(a, be, 1.0)
		t.check(not exposed or float(be.get("soak", 0.0)) > 0.0, "rain falling on greenware in the open soaks it (%.2f h)" % float(be.get("soak", 0.0)))
		a.entities.remove(bid)
	else:
		t.check(true, "no rainy hour found in the first season (skipped)")
	a.clock.hours = saved_h
	Climate.set_fixed(true)


## Q242 and Q287: the fuel sets the firing heat; charcoal burns hot, long and clean.
static func _heat(t, a: GameAuthority, site: Vector3i) -> void:
	var ref := float(Fires.cfg()["ref_heat_value"])
	var cool := {"heat_v": Quality.trait_value("birch", "green", "heat_value")}
	var hot := {"heat_v": Quality.trait_value("charcoal", "seasoned", "heat_value")}
	t.check(Pottery.firing_kind(Pottery.heat_level(cool)) == "soft" and Pottery.firing_kind(Pottery.heat_level(hot)) == "hard"
		and Pottery.firing_kind(Pottery.heat_level({"heat_v": ref})) == "", "green wood fires soft, seasoned birch normal, charcoal hard")
	var pot := Quality.make_stack("unfired_pot")
	pot["q"] = 60.0
	var soft: Dictionary = Pottery.fired_stacks(pot, false, Pottery.heat_level(cool))[0]
	var hard: Dictionary = Pottery.fired_stacks(pot, false, Pottery.heat_level(hot))[0]
	var mid: Dictionary = Pottery.fired_stacks(pot, false, 1.0)[0]
	t.check(bool(soft.get("fire_soft", false)) and float(soft["q"]) < float(mid["q"]) and Pottery.leak_mult(soft) > Pottery.leak_mult(mid)
		and bool(hard.get("fire_hard", false)) and float(hard["q"]) > float(mid["q"]),
		"soft-fired pots are weaker and seep more; hard-fired ones are better (q %.0f / %.0f / %.0f)" % [float(soft["q"]), float(mid["q"]), float(hard["q"])])
	# A piece in the pit adds up the heat level of the fire over it.
	var f := Fires.make_fire(Vector3(site.x + 3.5, site.y + 1, site.z + 0.5))
	f["stage"] = "fuel"
	f["heat_v"] = Quality.trait_value("birch", "green", "heat_value")
	f["firing"] = [{"stack": pot.duplicate(true), "heat_h": 0.0, "cool_h": 0.0, "packed": true, "fired": ""}]
	for i in 12:
		Pottery.step(f, 0.25)
	var p: Dictionary = Pottery.pieces(f)[0]
	t.check(str(p["fired"]) != "" and Pottery.piece_level(p) < 0.8 and Pottery.describe(f).contains("too cool"),
		"a fire of green wood fires the pots cool (level %.2f)" % Pottery.piece_level(p))
	# Charcoal on a fire: a handful at a time, hot, long, little smoke.
	t._clear_inv()
	var fid := a.entities.add(Fires.make_fire(Vector3(site.x + 3.5, site.y + 1, site.z + 1.5)), true)
	var fe := a.entities.get_entity(fid)
	fe["stage"] = "fuel"
	fe["burn_h"] = 0.05
	fe["heat_v"] = ref
	a.give(1, "charcoal", 10)
	t._select("charcoal")
	var res := a.request_place(1, "", {"kind": "entity", "id": fid})
	var hand := int(Fires.cfg()["charcoal_handful"])
	t.check(res.get("ok", false) and a.count_item(1, "charcoal") == 10 - hand, "charcoal goes on a fire by the handful (%d)" % hand)
	t.check(float(fe["heat_v"]) > ref and float(fe.get("coal", 0.0)) > 0.5 and Fires.smoke_thickness(fe) < 0.5,
		"a fire on charcoal burns hotter with little smoke (heat %.0f, smoke %.2f)" % [float(fe["heat_v"]), Fires.smoke_thickness(fe)])
	var per_kg_coal := Fires.piece_hours({"item": "charcoal", "material": "charcoal", "condition": "seasoned"}) / float(GameData.item("charcoal")["weight"])
	var per_kg_wood := Fires.piece_hours({"item": "firewood", "material": "birch", "condition": "seasoned"}) / float(GameData.item("firewood")["weight"])
	t.check(per_kg_coal > per_kg_wood, "charcoal burns longer per kg than wood")
	var rack := {"type": "rack", "pos": fe["pos"] + Vector3(0.5, 0, 0)}
	t.check(Smoking.fire_at(a, rack["pos"]).is_empty(), "a charcoal fire is too clean to smoke food")
	a.entities.remove(fid)


## Q244: a lid on a pot boils sooner and boils away less; E takes it off first.
static func _lid(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := a.entities.add(Fires.make_fire(Vector3(site.x + 3.5, site.y + 1, site.z + 2.5)), true)
	var fe := a.entities.get_entity(fid)
	fe["stage"] = "fuel"
	fe["burn_h"] = 3.0
	var cp := Quality.make_stack("clay_pot")
	cp["water_l"] = 2.0
	a.give_stack(1, cp)
	a.give(1, "pot_lid", 1)
	t._select("clay_pot")
	a.request_place(1, "", {"kind": "entity", "id": fid})
	var open_need := Boiling.heat_needed_h(fe)
	var open_off := Boiling.boil_off(fe)
	t._select("pot_lid")
	var res := a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(res.get("action", "") == "lid" and Boiling.heat_needed_h(fe) < open_need and Boiling.boil_off(fe) < open_off and Boiling.describe(fe).contains("lidded"),
		"a lid on the pot brings it to the boil sooner and boils away less")
	res = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(res.get("action", "") == "take_lid" and a.count_item(1, "pot_lid") == 1 and Boiling.has_pot(fe), "E takes the lid off first")
	a.entities.remove(fid)


## Q286 and Q285: woodpiles in a wide pit make one clamp, lit by a fire against it.
static func _clamps(t, a: GameAuthority, site: Vector3i) -> void:
	var x := site.x + 6
	var z := site.z + 1
	var y := site.y
	var saved := [a.world.get_block_raw(x, y, z), a.world.get_block_raw(x + 1, y, z)]
	a.world.set_block(x, y, z, VoxelDefs.AIR)
	a.world.set_block(x + 1, y, z, VoxelDefs.AIR)
	var ids: Array = []
	for k in 2:
		var pile := Woodpiles.make_pile(Vector3(x + 0.5 + k, y, z + 0.5))
		pile["stacks"] = [Quality.make_stack("firewood", 10, [{"material": "oak", "condition": "seasoned"}])]
		ids.append(a.entities.add(pile, true))
	var p0 := a.entities.get_entity(ids[0])
	var p1 := a.entities.get_entity(ids[1])
	t.check(Charcoal.group(a, p0).size() == 2 and Charcoal.in_pit(a, p0), "two woodpiles in a wide pit join into one clamp")
	var need := Charcoal.cover_need(a, p0)
	var lone := Woodpiles.make_pile(Vector3(x + 0.5, y, z + 0.5))
	lone["stacks"] = p0["stacks"]
	t._clear_inv()
	t._stand(Vector3(x + 0.5, y + 1, z + 2.5))
	a.give(1, "dirt", need)
	t._select("dirt")
	for k in need:
		a.request_place(1, "", {"kind": "entity", "id": ids[0]})
	t.check(Charcoal.loads(a, p0) == need and Charcoal.cover_loads(p1) > 0 and Charcoal.cover_loads(p0) > 0,
		"earth heaped on one pile is shared over the whole clamp (%d loads)" % need)
	# A fire laid against the mound lights it.
	var f := Fires.make_fire(Vector3(x + 0.5, y + 1, z + 1.6))
	f["stage"] = "fuel"
	f["burn_h"] = 2.0
	var fid := a.entities.add(f, true)
	var fe := a.entities.get_entity(fid)
	Charcoal.fire_beside(a, fe, 0.2)
	t.check(not Charcoal.lit(p0), "a fire beside the mound takes a while to light it")
	var msgs := Charcoal.fire_beside(a, fe, float(Charcoal.cfg()["fire_light_h"]))
	t.check(Charcoal.lit(p0) and Charcoal.lit(p1) and not bool(p0.get("thin", false)) and msgs.size() > 0,
		"a fire laid against the mound lights the whole clamp")
	a.entities.remove(fid)
	a.clock.hours += float(p0["char_h"]) + float(Charcoal.cfg()["cool_h"]) + 0.5
	var ya := Charcoal.yield_of(a, p0, true)
	var yb := Charcoal.yield_of(a, p1, true)
	t._clear_inv()
	var res := a.request_interact(1, {"kind": "entity", "id": ids[0]})
	t.check(res.get("ok", false) and int(res.get("piles", 0)) == 2 and a.count_item(1, "charcoal") == int(ya[0]) + int(yb[0])
		and a.entities.get_entity(ids[1]).is_empty(), "one E opens the whole clamp (%d charcoal)" % a.count_item(1, "charcoal"))
	t._clear_inv()
	for id in ids:
		a.entities.remove(int(id))
	a.world.set_block(x, y, z, saved[0])
	a.world.set_block(x + 1, y, z, saved[1])


## Q163: sandstone and shale quarried into slabs, shale paving and hearths, malachite paint.
static func _stones(t, a: GameAuthority, site: Vector3i) -> void:
	t.check(str(GameData.item("sandstone_slab").get("quarried", {}).get("from", "")) == "sandstone"
		and str(GameData.item("shale_slab").get("quarried", {}).get("from", "")) == "shale",
		"sandstone beds give grinding slabs and shale splits into flat slabs")
	t.check(GameData.item("malachite_grains").get("grinds_into", "") == "malachite_powder" and GameData.item("copper_ore").get("grinds_into", "") == "malachite_powder"
		and str(GameData.recipe("green_paint").get("input", "")) == "malachite_powder" and str(GameData.item("green_paint").get("paint", {}).get("name", "")) == "green",
		"malachite grinds into powder that makes green paint")
	# Shale paving and a hearth on it.
	t._clear_inv()
	var b := Vector3i(site.x + 2, site.y, site.z + 3)
	var keep := [a.world.get_block_raw(b.x, b.y, b.z), a.world.get_block_raw(b.x, b.y + 1, b.z)]
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
	a.world.set_block(b.x, b.y + 1, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.5))
	a.give(1, "shale_slab", 1)
	t._select("shale_slab")
	var res := a.request_place(1, "", t._top_target(b))
	var paved := a.world.get_block(b.x, b.y + 1, b.z) == GameData.voxel_id("SHALE_PAVING")
	t.check(res.get("ok", false) and paved, "a shale slab is laid as paving")
	a.give_stack(1, Quality.make_stack("tinder_bundle", 1, [{"material": "pine", "condition": "seasoned"}]))
	t._select("tinder_bundle")
	res = a.request_place(1, "", {"kind": "voxel", "micro": Vector3i(b.x * 2, (b.y + 1) * 2, b.z * 2), "normal": Vector3i(0, 1, 0)})
	var fe := a.entities.get_entity(int(res.get("id", -1)))
	t.check(res.get("ok", false) and bool(fe.get("hearth", false)), "tinder laid on the paving makes a fire on a hearth")
	if not fe.is_empty():
		fe["stage"] = "embers"
		fe["stage_h"] = 0.0
		Fires.step(fe, float(Fires.cfg()["embers_hours"]) + 0.1)
		t.check(fe["stage"] == "embers", "a hearth keeps its embers longer")
		a.entities.remove(int(fe["id"]))
	a.world.set_block(b.x, b.y + 1, b.z, VoxelDefs.AIR)
	if keep[0] != VoxelDefs.SUBDIV:
		a.world.set_block(b.x, b.y, b.z, keep[0])
	if keep[1] != VoxelDefs.SUBDIV:
		a.world.set_block(b.x, b.y + 1, b.z, keep[1])
