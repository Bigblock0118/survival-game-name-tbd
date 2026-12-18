extends RefCounted
## Smoke checks for mining and crushing (M8, asked for by Block, 2026-12-18):
## the antler pick on soft and fire-cracked rock, the grooved stone maul,
## fire-setting and quenching (question 602), cave-ins by rock strength and
## beam frames that hold a roof (questions 600 and 12), crushing and picking
## ore, washing crushed ore in a pan and the plank sluice (questions 601 and
## 280). Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test. Rock is built high in the air above
## `site`, so the checks don't depend on the generated world.


static func run(t, site: Vector3i) -> void:
	print("-- Mining: antler pick, maul, fire-setting, cave-ins, crushing, sluice")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the mining checks")
	if site == Vector3i(-1, -1, -1):
		return
	_tools(t, a, w, site)
	_fire_setting(t, a, w, site)
	_cave_in(t, a, w, site)
	_crushing(t, a, w, site)
	_sluice(t, a, w, site)
	t._clear_inv()
	t._stand(saved_pos)


## Fill (or clear, m = AIR) a box of blocks.
static func _fill(w: VoxelWorld, lo: Vector3i, hi: Vector3i, m: int) -> void:
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				w.set_block(x, y, z, m)


static func _tools(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var granite := BlockRegistry.id("granite")
	var shale := BlockRegistry.id("shale")
	var b := site + Vector3i(0, 30, 0)
	_fill(w, b, b + Vector3i(1, 0, 0), granite)
	w.set_block(b.x + 1, b.y, b.z, shale)
	t._stand(Vector3(b.x + 0.5, b.y + 1.0, b.z + 2.0))
	var gcell := b * 2 + Vector3i(0, 1, 1)
	var r: Dictionary = t._swing("antler_pick", {"kind": "voxel", "micro": gcell, "normal": Vector3i(0, 1, 0)})
	t.check(not r.get("ok", true) and Mining.refuse(a, "antler_pick", gcell, granite) != "", "an antler pick can't break sound granite (%s)" % str(r))
	var scell := (b + Vector3i(1, 0, 0)) * 2 + Vector3i(0, 1, 1)
	r = t._swing("antler_pick", {"kind": "voxel", "micro": scell, "normal": Vector3i(0, 1, 0)})
	t.check(r.get("ok", false) and str(r.get("action", "")) == "break", "an antler pick breaks shale (%s)" % str(r))
	var maul := ToolDefs.profile_for("stone_maul", granite)
	var hammer := ToolDefs.profile_for("hammerstone", granite)
	t.check(float(maul["damage"]) / float(maul["swing"]) > float(hammer["damage"]) / float(hammer["swing"]) * 1.3,
		"the grooved stone maul breaks rock much faster than a hammerstone")
	t.check(ToolDefs.tool_data("stone_maul").has("crush") and not ToolDefs.tool_data("antler_pick").has("crush"), "the maul crushes ore, the antler pick doesn't")
	var flat := func(_look: Array) -> Material: return StandardMaterial3D.new()
	for id in ["antler_pick", "stone_maul"]:
		var hm := HeldModels.build(id, flat)
		t.check(hm != null and hm.get_child_count() > 0, "the %s has a held voxel model" % id)
		if hm != null:
			hm.free()
	t.check(EntityViews._shape_mesh("plank_sluice") is ArrayMesh and EntityViews._shape_mesh("antler_pick") is ArrayMesh, "mining items lie on the ground as box models")
	t.check(not GameData.recipe("antler_pick").is_empty() and not GameData.recipe("stone_maul").is_empty() and not GameData.recipe("plank_sluice").is_empty(),
		"the antler pick, maul and plank sluice have recipes")
	_fill(w, b, b + Vector3i(1, 0, 0), VoxelDefs.AIR)
	a.work.erase(GameAuthority.work_key("cell", scell))


static func _fire_setting(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var granite := BlockRegistry.id("granite")
	var b := site + Vector3i(4, 30, 0)
	# A granite face two blocks high, with a ledge in front for the fire.
	_fill(w, b + Vector3i(0, -1, 0), b + Vector3i(2, -1, 1), granite)
	_fill(w, b + Vector3i(0, 0, 0), b + Vector3i(2, 1, 0), granite)
	var pos := Vector3(b.x + 1.5, b.y, b.z + 1.3)
	var fe := Fires.make_fire(pos)
	fe["stage"] = "fuel"
	var fid := a.entities.add(fe, true)
	var f := a.entities.get_entity(fid)
	Mining.fire_set(a, f, 1.5)
	var face := Vector3i((b.x + 1) * 2, b.y * 2, b.z * 2 + 1)
	t.check(is_equal_approx(Mining.crack(a, face), 1.0), "rock isn't cracked while the fire still burns")
	f["stage"] = "embers"
	var msgs := Mining.fire_set(a, f, 0.1)
	var k1 := Mining.crack(a, face)
	t.check(not msgs.is_empty() and k1 < 0.9 and k1 > 0.5, "the rock beside a fire cracks as it dies down (%.2f as hard)" % k1)
	t.check(Mining.toughness(a, face, granite) < VoxelDefs.toughness(granite), "cracked granite is softer (%.1f)" % Mining.toughness(a, face, granite))
	# Water thrown on the hot rock cracks it further.
	t._clear_inv()
	var bucket := Quality.make_stack("bark_container", 1)
	bucket["water_l"] = WaterContainers.capacity("bark_container")
	a.give_stack(1, bucket)
	t._select("bark_container")
	t._stand(Vector3(b.x + 1.5, b.y + 0.2, b.z + 2.6))
	var tgt := {"kind": "voxel", "micro": face, "normal": Vector3i(0, 0, 1)}
	t.check(Mining.wants_quench(a, Inventory.held(a.inventory(1)), tgt), "water held at the hot rock offers to quench it")
	var q := a.request_place(1, "", tgt)
	var k2 := Mining.crack(a, face)
	t.check(str(q.get("action", "")) == "quench" and k2 < k1 * 0.7, "quenching the hot rock cracks it deeper (%.2f -> %.2f)" % [k1, k2])
	t.check(Mining.refuse(a, "antler_pick", face, granite) == "", "an antler pick can work the fire-set granite (%.1f)" % Mining.toughness(a, face, granite))
	t.check(not Mining.wants_quench(a, Inventory.held(a.inventory(1)), tgt), "the rock can be quenched once per firing")
	t.check(Mining.note(a, face).contains("Cracked"), "inspecting cracked rock says so")
	t.check(Mining.span_limit(a, face, granite) < float(Mining.ccfg()["span_m"]["granite"]), "cracked rock spans less unsupported")
	a.entities.remove(fid)
	_fill(w, b + Vector3i(0, -1, 0), b + Vector3i(2, 1, 1), VoxelDefs.AIR)
	for key in a.work.keys():
		if str(key).begins_with("crack:"):
			a.work.erase(key)


## Shale from lo to hi (blocks) with a tunnel 2 blocks tall at lo.y + 1,
## cells [x0, x1] wide along z from z0 to z1 (cells). Returns the top cell
## of the tunnel's middle.
static func _tunnel(w: VoxelWorld, lo: Vector3i, hi: Vector3i, x0: int, x1: int, z0: int, z1: int) -> Vector3i:
	_fill(w, lo, hi, BlockRegistry.id("shale"))
	var y0 := (lo.y + 1) * 2
	for y in range(y0, y0 + 4):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				w.set_micro(x, y, z, VoxelDefs.AIR)
	return Vector3i((x0 + x1) >> 1, y0 + 3, (z0 + z1) >> 1)


static func _cave_in(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var lo := site + Vector3i(10, 30, 0)
	var hi := lo + Vector3i(11, 4, 11)
	a.work.erase(Mining.PENDING)
	t.check(float(Mining.ccfg()["span_m"]["granite"]) > float(Mining.ccfg()["span_m"]["shale"]), "granite spans wider than shale unsupported (Block, question 600)")
	# A 1 m tunnel in shale (spans 1.5 m) stands.
	var x0 := (lo.x + 5) * 2
	var top := _tunnel(w, lo, hi, x0, x0 + 1, (lo.z + 2) * 2, (lo.z + 9) * 2 + 1)
	Mining.after_open(a, top)
	t.check(not a.work.has(Mining.PENDING), "a narrow tunnel in shale stands (span %.1f m)" % Mining.span_under(w, Mining.roof_over(w, top)))
	# Widened to 3 m, its roof creaks first, then falls in as rubble.
	t._stand(Vector3(lo.x + 5.5, lo.y + 1.2, lo.z + 6.0))
	top = _tunnel(w, lo, hi, (lo.x + 4) * 2, (lo.x + 6) * 2 + 1, (lo.z + 2) * 2, (lo.z + 9) * 2 + 1)
	var rc := Mining.roof_over(w, top)
	var health0 := Survival.health(a.vitals(1))
	Mining.after_open(a, top)
	t.check(a.work.has(Mining.PENDING), "widening the tunnel past what shale spans sets the roof creaking (span %.1f m)" % Mining.span_under(w, rc))
	Mining.step(a)
	t.check(VoxelDefs.solid(w.get_micro(rc.x, rc.y, rc.z)) and BlockRegistry.type_name(w.get_micro(rc.x, rc.y, rc.z)) == "shale", "the roof holds during the warning")
	a.clock.hours += float(Mining.ccfg()["warn_h"]) + 0.01
	Mining.step(a)
	a.settle_all()
	var rubble := 0
	var rid := BlockRegistry.id("shale_rubble")
	for y in range((lo.y + 1) * 2, (lo.y + 4) * 2):
		for z in range(rc.z - 2, rc.z + 3):
			for x in range(rc.x - 2, rc.x + 3):
				if w.get_micro(x, y, z) == rid:
					rubble += 1
	t.check(not a.work.has(Mining.PENDING) and rubble >= 6, "after the warning the roof falls in as rubble (%d cells)" % rubble)
	t.check(Survival.health(a.vitals(1)) < health0, "a player under a falling roof is hurt (%.0f -> %.0f)" % [health0, Survival.health(a.vitals(1))])
	a.vitals(1)["health"] = health0
	# A beam frame across the top of the wide tunnel holds the roof.
	top = _tunnel(w, lo, hi, (lo.x + 4) * 2, (lo.x + 6) * 2 + 1, (lo.z + 2) * 2, (lo.z + 9) * 2 + 1)
	var by := lo.y + 2
	var blocks := [Vector3i(lo.x + 4, by, lo.z + 5), Vector3i(lo.x + 5, by, lo.z + 5), Vector3i(lo.x + 6, by, lo.z + 5)]
	var bid := Beams.next_id(a)
	a.beams[bid] = {"kind": "beam", "start": blocks[0], "dir": Vector3i(1, 0, 0), "length": 3, "length_m": 3.0, "span_m": 3.0,
		"limit_m": 6.0, "species": "oak", "condition": "seasoned", "q": 60.0, "level": "high", "blocks": blocks, "stacks": []}
	rc = Mining.roof_over(w, top)
	t.check(Mining.framed(a, rc), "a beam frame bearing on the walls, touching the roof, holds it")
	Mining.after_open(a, top)
	t.check(not a.work.has(Mining.PENDING), "a framed roof doesn't creak")
	t.check(not Mining.framed(a, Vector3i(rc.x, rc.y, (lo.z + 5 + 8) * 2)), "a frame holds the roof only so far along the tunnel")
	a.beams[bid]["limit_m"] = 1.0
	t.check(not Mining.framed(a, rc), "a beam too weak for its span holds nothing")
	# Taking the frame down checks the roof it held (Block, question 604).
	a.beams[bid]["limit_m"] = 6.0
	var rec: Dictionary = a.beams[bid]
	a.beams.erase(bid)
	Mining.after_frame_gone(a, rec)
	t.check(a.work.has(Mining.PENDING), "taking the frame down sets the wide roof it held creaking (Block, question 604)")
	a.work.erase(Mining.PENDING)
	# Soil spans about half a metre and falls as loose dirt (Block, question 603).
	t.check(is_equal_approx(Mining.span_limit(a, rc, BlockRegistry.id("dirt")), 0.5), "natural soil spans about half a metre (Block, question 603)")
	t.check(Mining.span_limit(a, rc, BlockRegistry.id("cut_sod")) < 0.0 and Mining.span_limit(a, rc, BlockRegistry.id("packed_earth")) < 0.0, "placed sod and packed earth never cave in")
	_fill(w, lo, hi + Vector3i(0, 1, 0), VoxelDefs.AIR)
	_fill(w, lo, hi, BlockRegistry.id("dirt"))
	var y0 := (lo.y + 1) * 2
	for y in range(y0, y0 + 4):
		for z in range((lo.z + 2) * 2, (lo.z + 9) * 2 + 2):
			w.set_micro(x0, y, z, VoxelDefs.AIR)
	top = Vector3i(x0, y0 + 3, (lo.z + 5) * 2)
	Mining.after_open(a, top)
	t.check(not a.work.has(Mining.PENDING), "a half-metre slot in earth stands")
	for y in range(y0, y0 + 4):
		for z in range((lo.z + 2) * 2, (lo.z + 9) * 2 + 2):
			w.set_micro(x0 + 1, y, z, VoxelDefs.AIR)
	rc = Mining.roof_over(w, top)
	Mining.after_open(a, top)
	t.check(a.work.has(Mining.PENDING), "a 1 m tunnel in earth sets the roof trickling (span %.1f m)" % Mining.span_under(w, rc))
	a.clock.hours += float(Mining.ccfg()["warn_h"]) + 0.01
	var fell := Mining.collapse(a, rc)
	a.work.erase(Mining.PENDING)
	t.check(fell > 0 and VoxelDefs.is_loose(w.get_micro(rc.x, rc.y, rc.z)), "after the warning the earth roof falls in as loose dirt (%d cells)" % fell)
	a.vitals(1)["health"] = health0
	a.settle_all()
	_fill(w, lo, hi + Vector3i(0, 1, 0), VoxelDefs.AIR)


static func _crushing(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var anvil := site + Vector3i(0, 1, 3)
	var was := w.get_block(anvil.x, anvil.y, anvil.z)
	w.set_block(anvil.x, anvil.y, anvil.z, BlockRegistry.id("granite"))
	t._stand(Vector3(anvil.x + 0.5, anvil.y + 1, anvil.z + 2.0))
	a.give(1, "copper_ore", 4)
	t._select("copper_ore")
	var tgt: Dictionary = t._top_target(anvil)
	tgt["lay"] = true
	var wp := a.request_place(1, "", tgt)
	var wid: int = wp.get("id", -1)
	var ch := a.request_craft_choose(1, wid, "crushed_ore")
	t.check(ch.get("ok", false), "copper ore laid on a stone can be crushed (%s %s)" % [str(ch), str(wp)])
	t._hold_last("stone_maul")
	var res: Dictionary = t._work_until_done(wid)
	t.check(res.get("completed", false) and a.count_item(1, "crushed_ore") == 3 and a.count_item(1, "picked_ore") == 1 and a.count_item(1, "copper_ore") == 0,
		"four ore crushed with the maul give 3 crushed ore and 1 picked ore (%s)" % res.get("reason", ""))
	# Washing crushed ore in the pan gives malachite grains wherever the water is.
	var wc := anvil * 2 + Vector3i(0, 2, 0)
	w.set_micro(wc.x, wc.y, wc.z, VoxelDefs.WATER)
	a.give(1, Panning.ITEM, 1)
	t._select(Panning.ITEM)
	var need := int(Panning.cfg()["swirls"])
	var r := {}
	for k in need:
		r = a.request_place(1, "", {"kind": "water", "micro": wc})
	t.check(r.get("completed", false) and bool(r.get("crushed", false)) and a.count_item(1, "crushed_ore") == 2 and a.count_item(1, "malachite_grains") >= 2,
		"a panful of crushed ore washes into malachite grains (%s)" % str(r))
	w.set_micro(wc.x, wc.y, wc.z, VoxelDefs.AIR)
	w.set_block(anvil.x, anvil.y, anvil.z, was)
	a.settle_all()


static func _sluice(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "plank_sluice", 1)
	t._select("plank_sluice")
	t.check(not a.request_place(1, "", t._top_target(site)).get("ok", true), "a sluice is only set in running water")
	t.check(Sluices.feeds("crushed_ore") and Sluices.feeds("gravel"), "a sluice takes crushed ore as well as gravel and sand")
	var pos := Vector3(site.x + 2.5, site.y + 1, site.z + 6.5)
	var id := a.entities.add({"type": Sluices.TYPE, "pos": pos, "stack": Quality.make_stack("plank_sluice", 1), "facing": [0.0, 1.0],
		"bed": [site.x + 2, site.z + 6], "loads": 0, "ore_loads": 0, "washed": 0.0, "grains": 0, "nuggets": 0, "washed_h": a.clock.hours}, true)
	var e := a.entities.get_entity(id)
	t._stand(Vector3(pos.x, pos.y, pos.z + 1.5))
	a.give(1, "crushed_ore", 4)
	t._select("crushed_ore")
	for k in 4:
		a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(int(e.get("ore_loads", 0)) == 4, "four loads of crushed ore shovelled into the sluice")
	Sluices.step(a, id, e, 10.0)
	t.check(Sluices.waiting(e) == 0 and int(e["grains"]) >= 4, "the sluice washes crushed ore into grains behind the riffles (%d)" % int(e["grains"]))
	var r := a.request_interact(1, {"kind": "entity", "id": id})
	t.check(str(r.get("action", "")) == "take_catch" and a.count_item(1, "malachite_grains") >= 4, "E scrapes the catch out of the sluice")
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(str(r.get("action", "")) == "take" and a.count_item(1, "plank_sluice") == 2, "an empty sluice comes up again")
	if not a.entities.get_entity(id).is_empty():
		a.entities.remove(id)
