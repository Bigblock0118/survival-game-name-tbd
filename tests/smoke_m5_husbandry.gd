extends RefCounted
## Smoke checks for the M5 leftovers, husbandry (Block's question 55 and his
## capture choice "Both"): young grabbed by hand, live catches from a box
## trap, pens of hurdles, feeding, needs, growing up, breeding, eggs from
## fed fowl and tamed dogs. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M5 husbandry: young by hand, box traps, pens, feeding, breeding, dogs")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the husbandry tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	# Data: the box trap and live items have recipes and icons.
	var icons_ok := true
	for it in ["box_trap", "live_hare", "live_grouse", "piglet", "wolf_pup", "duckling", "gosling", "aurochs_calf"]:
		if BlockTextures.icon(it) == null:
			icons_ok = false
	t.check(Husbandry.live_item("aurochs", true) == "aurochs_calf" and Husbandry.live_item("aurochs", false) == "",
		"an aurochs calf is the young aurochs's live item (Block, question 3444: calves now)")
	t.check(icons_ok and not GameData.recipe("box_trap").is_empty() and bool(Traps.kind_cfg("box_trap").get("live", false)),
		"the box trap (planks) and the live animals have recipes, icons and a live trap kind")
	# A young boar beside its sow: E grabs it, and the sow charges.
	var inside := Vector3(site.x + 2.5, w.surface_block_y(site.x + 2, site.z + 2) + 1.0, site.z + 2.5)
	t._stand(inside)
	var sow := Animals.make("boar", inside + Vector3(3.0, 0, 0))
	var sow_id := a.entities.add(sow)
	var y := Animals.make("boar", inside + Vector3(1.0, 0, 0))
	y["young"] = true
	y["mother"] = sow_id
	var yid := a.entities.add(y)
	t.check(Animals.size_of(y).x < Animals.size_of(sow).x * 0.6, "a young one is smaller than its mother")
	var res := a.request_interact(1, {"kind": "entity", "id": yid})
	t.check(res.get("ok", false) and a.count_item(1, "piglet") == 1 and a.entities.get_entity(yid).is_empty() and a.entities.get_entity(sow_id)["state"] == "charge",
		"E grabs a young boar as a piglet and its mother charges (%s)" % res.get("reason", ""))
	a.entities.remove(sow_id)
	var hare := Animals.make("hare", inside + Vector3(1.0, 0, 0))
	var hid := a.entities.add(hare)
	res = a.request_interact(1, {"kind": "entity", "id": hid})
	t.check(not res.get("ok", false) and not a.entities.get_entity(hid).is_empty(), "a grown wild hare can't be caught by hand")
	a.entities.remove(hid)
	# A pen: a ring of pen hurdles round a 6 x 6 patch.
	var hs := BlockRegistry.state_of("pen_hurdle", {"facing": "north"})
	var old := {}
	for z in range(-1, 7):
		for x in range(-1, 7):
			if x >= 0 and x <= 5 and z >= 0 and z <= 5:
				continue
			var bx := site.x + x
			var bz := site.z + z
			var by := w.surface_block_y(bx, bz) + 1
			if w.is_half_block(bx, by - 1, bz):
				# A hurdle needs a whole block under it (quarter-block terrain).
				old[Vector3i(bx, by - 1, bz)] = w.get_block_raw(bx, by - 1, bz)
				w.set_block(bx, by - 1, bz, w.ground_block(bx, by - 1, bz))
			old[Vector3i(bx, by, bz)] = w.get_block_raw(bx, by, bz)
			w.set_block(bx, by, bz, hs)
	var pen := Husbandry.pen_of(a, inside)
	t.check(bool(pen["closed"]) and (pen["cells"] as Array).size() == 36, "pen hurdles all round make a closed pen of 36 cells (%d)" % (pen["cells"] as Array).size())
	# Let the piglet out inside it.
	t._select("piglet")
	var ib := Vector3i(site.x + 2, w.surface_block_y(site.x + 2, site.z + 2), site.z + 2)
	res = a.request_place(1, "", t._top_target(ib))
	var pid_e := a.entities.get_entity(int(res.get("id", -1)))
	t.check(res.get("ok", false) and bool(res.get("penned", false)) and Husbandry.is_kept(pid_e) and Husbandry.is_young(pid_e) and a.count_item(1, "piglet") == 0,
		"a piglet right-clicked onto the ground inside the pen is let out, kept and penned (%s)" % res.get("reason", ""))
	var pig_id := int(res.get("id", -1))
	# Feeding: acorns yes, an egg no.
	pid_e["fed"] = 0.2
	a.give(1, "bird_egg", 1)
	t._select("bird_egg")
	var at := {"kind": "entity", "id": pig_id}
	t.check(not RightClick.eats(a, 1, "bird_egg", at) and RightClick.sends(a, 1, "bird_egg", at), "food aimed at a kept animal is offered to it, not eaten")
	res = a.request_place(1, "", at)
	t.check(not res.get("ok", false) and a.count_item(1, "bird_egg") == 1, "a boar won't eat an egg here")
	a.give(1, "acorns", 2)
	t._select("acorns")
	res = a.request_place(1, "", at)
	t.check(res.get("ok", false) and float(pid_e["fed"]) > 0.5, "right-clicking acorns onto it feeds it (fed %.2f)" % float(pid_e["fed"]))
	# Needs over game hours: no water in this pen, so it goes hungry-thirsty.
	pid_e["need_h"] = a.clock.hours - 10.0
	pid_e["health"] = 80.0
	var fed0 := float(pid_e["fed"])
	Husbandry.step(a, pig_id, pid_e)
	t.check(float(pid_e["fed"]) < fed0 and (float(pid_e["health"]) < 80.0) == not bool(pen["water"]),
		"over 10 game hours it gets hungrier, and loses health without water in the pen (water %s)" % str(pen["water"]))
	# Growing up.
	pid_e["born_h"] = a.clock.hours - 24.0 * 9.0
	pid_e["need_h"] = a.clock.hours - 1.0
	pid_e["fed"] = 0.8
	Husbandry.step(a, pig_id, pid_e)
	t.check(not Husbandry.is_young(pid_e) and is_equal_approx(Husbandry.scale_of(pid_e), 1.0), "after its grow days the piglet is a grown boar")
	# Breeding: two fed adults in a roomy pen.
	var mate := Animals.make("boar", inside + Vector3(1, 0, 1))
	for k in ["kept", "fed", "health", "born_h", "need_h"]:
		mate[k] = {"kept": true, "fed": 0.9, "health": 90.0, "born_h": a.clock.hours - 500.0, "need_h": a.clock.hours}[k]
	mate["owner"] = 1
	a.entities.add(mate)
	pid_e["bred_h"] = a.clock.hours - 24.0 * 11.0
	pid_e["need_h"] = a.clock.hours - 1.0
	pid_e["fed"] = 0.9
	var before := _kept(a, "boar")
	Husbandry.step(a, pig_id, pid_e)
	t.check(_kept(a, "boar") == before + 1, "two fed boars in a roomy pen breed a young one (%d -> %d)" % [before, _kept(a, "boar")])
	# Kept animals stay when everyone is far off; wild ones go.
	var far_hare := Animals.make("hare", inside + Vector3(4, 0, 4))
	var fh_id := a.entities.add(far_hare)
	a.players[1]["pos"] = inside + Vector3(0, 0, 400.0) if inside.z + 400.0 < w.size_blocks.z else inside - Vector3(0, 0, 300.0)
	Animals.keep_population(a)
	t.check(not a.entities.get_entity(pig_id).is_empty() and a.entities.get_entity(fh_id).is_empty(), "kept animals stay when every player is far off")
	t._stand(inside)
	# Pick a small kept animal back up, and the box trap's live catch.
	t._clear_inv()
	a.give(1, "box_trap", 1)
	t._select("box_trap")
	var tb := Vector3i(site.x + 4, w.surface_block_y(site.x + 4, site.z + 4), site.z + 4)
	res = a.request_place(1, "", t._top_target(tb))
	var trap_id := int(res.get("id", -1))
	var trap := a.entities.get_entity(trap_id)
	t.check(res.get("ok", false) and trap.get("kind", "") == "box_trap", "a box trap is set on the ground (%s)" % res.get("reason", ""))
	if not trap.is_empty():
		trap["catch"] = "hare"
		trap["caught_h"] = a.clock.hours
		res = a.request_interact(1, {"kind": "entity", "id": trap_id})
		t.check(res.get("action", "") == "take_live" and a.count_item(1, "live_hare") == 1 and a.entities.get_entity(trap_id)["catch"] == "",
			"E on a box trap holding a hare takes it alive and the trap is set again")
		trap["catch"] = "boar"
		res = a.request_interact(1, {"kind": "entity", "id": trap_id})
		t.check(a.count_item(1, "piglet") == 1, "a boar caught in a box trap is a young one: a piglet")
		a.entities.remove(trap_id)
	t._select("live_hare")
	res = a.request_place(1, "", t._top_target(ib))
	var kh_id := int(res.get("id", -1))
	a.entities.get_entity(kh_id)["fed"] = 0.42
	res = a.request_interact(1, {"kind": "entity", "id": kh_id})
	var back = Inventory.get_slot(a.inventory(1), t._addr_of("live_hare")) if t._addr_of("live_hare") != "" else null
	t.check(res.get("ok", false) and back != null and is_equal_approx(float(back.get("fed", 0.0)), 0.42), "E picks a kept hare back up, keeping how fed it is")
	# Out of a pen an animal runs off.
	var ob := Vector3i(site.x - 3, w.surface_block_y(site.x - 3, site.z + 2), site.z + 2)
	t._stand(Vector3(ob.x + 0.5, ob.y + 1.0, ob.z + 0.5))
	t._select("live_hare")
	res = a.request_place(1, "", t._top_target(ob))
	var lh := a.entities.get_entity(int(res.get("id", -1)))
	t.check(res.get("ok", false) and not bool(res.get("penned", true)), "let out with no closed pen round it, it isn't penned")
	if not lh.is_empty():
		lh["need_h"] = a.clock.hours - 7.0
		Husbandry.step(a, int(lh["id"]), lh)
		t.check(not Husbandry.is_kept(lh), "after a few game hours unpenned it runs off and is wild again")
		a.entities.remove(int(lh["id"]))
	t._stand(inside)
	# Fowl lay only when fed; dogs from wolf pups fed meat.
	var duck := Animals.make("duck", inside)
	duck["kept"] = true
	duck["fed"] = 0.1
	duck["health"] = 90.0
	t.check(not Husbandry.can_lay(duck), "a hungry kept duck doesn't lay")
	duck["fed"] = 0.8
	t.check(Husbandry.can_lay(duck) and Husbandry.can_lay(Animals.make("duck", inside)), "a fed kept duck lays, like a wild one")
	a.give(1, "wolf_pup", 1)
	t._select("wolf_pup")
	res = a.request_place(1, "", t._top_target(ib))
	var pup_id := int(res.get("id", -1))
	var pup := a.entities.get_entity(pup_id)
	for i in 6:
		pup["fed"] = 0.1
		a.give(1, "meat_raw", 1)
		t._select("meat_raw")
		a.request_place(1, "", {"kind": "entity", "id": pup_id})
	t.check(Husbandry.is_dog(pup) and Husbandry.name_of(pup) == "Dog", "a wolf pup fed meat again and again grows tame: a dog")
	t.check(Husbandry.dog_near(a, inside + Vector3(3, 0, 0)) and not Husbandry.dog_near(a, inside + Vector3(40, 0, 0)), "a dog keeps raiders off storage near it, not far away")
	# A young carcass gives less.
	var yb := Animals.make("boar", inside)
	yb["young"] = true
	var yc := Butchery.make(yb)
	t.check(float(yc.get("yield", 1.0)) < 0.5, "a young animal's carcass gives less meat")
	# ...and lies there as the small young one, not a grown boar (Kyle, 2026-12-20).
	var ac := Butchery.make(Animals.make("boar", inside))
	t.check(Husbandry.is_young(yc) and Animals.size_of(yc).x < Animals.size_of(ac).x * 0.6
		and EntityManager.aabb_of(yc).size.x < EntityManager.aabb_of(ac).size.x * 0.6,
		"a young animal's carcass is as small as the young one was")
	var ym := AnimalModels.build(yc, Butchery.steps(yc).size())
	var am := AnimalModels.build(ac, Butchery.steps(ac).size())
	t.check(ym != null and am != null and ym.scale.x < am.scale.x * 0.6, "a young animal's carcass is drawn at the young one's size")
	# A boar's bladder is made of boar hide, not the default deer's (Kyle, 2026-12-20).
	var bl := Quality.make_stack("bladder", 1, Butchery.hide_choices("bladder", "boar"))
	var dl := Quality.make_stack("bladder", 1, Butchery.hide_choices("bladder", "roe_deer"))
	t.check(str(bl["state"]["parts"][0]["material"]) == "boar_hide" and str(dl["state"]["parts"][0]["material"]) == "deer_hide",
		"a gutted boar gives a boar's bladder, a deer a deer's")
	if ym != null:
		ym.free()
	if am != null:
		am.free()
	# Clean up.
	for e in a.entities.typed("animal"):
		if Husbandry.is_kept(e):
			a.entities.remove(int(e["id"]))
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _kept(a: GameAuthority, species: String) -> int:
	var n := 0
	for e in a.entities.typed("animal"):
		if Husbandry.is_kept(e) and e["species"] == species:
			n += 1
	return n
