extends RefCounted
## Smoke checks for what the granite moor gives (the moor's first draft,
## 2026-12-23; Block's questions 2513, 2514 and 2517): the five plants' items
## with their art, gorse and heather on a fire, cotton grass tinder, heather
## and bracken beds, and peat cut into turves that dry in a peat stack and
## burn slow and low. Own file; run from smoke_test.gd with `t` = the smoke
## test and `site` = a flat spot of its own.

const ITEMS := ["heather", "bilberries", "gorse", "bracken", "cotton_grass", "heather_bedding", "bracken_bedding", "peat_turf"]


static func run(t, site: Vector3i) -> void:
	print("-- what the granite moor gives")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	for id in ITEMS:
		t.check(not GameData.item(id).is_empty() and BlockTextures.icon(id) != null and VoxelItems.has_model(id), "%s has an icon and a ground model" % id)
	# What each plant gives.
	var gives := {"heather": "heather", "bilberry": "bilberries", "gorse": "gorse", "bracken": "bracken", "cotton_grass": "cotton_grass"}
	for sp in gives:
		var g: Array = GameData.plant(sp).get("gives", [])
		t.check(g.size() == 1 and str(g[0]["item"]) == str(gives[sp]), "%s gives %s" % [sp, gives[sp]])
	t.check(str(GameData.plant("bilberry").get("gives_stage", "")) == "fruiting" and str(GameData.plant("cotton_grass").get("gives_stage", "")) == "seeding",
		"bilberries are picked in fruit and cotton grass in seed")
	t.check(Survival.is_food("bilberries") and str(GameData.item("bilberries").get("dries_into", "")) == "berries_dried", "bilberries are food and dry like the other berries")

	# Fuel: gorse is hot, fast kindling that burns as fuel once the fire goes; heather is green when pulled.
	var gorse: Dictionary = Gathering.stack_of("gorse", "gorse", "deadwood", 1)
	var gpc := {"item": "gorse", "material": "gorse", "condition": "deadwood"}
	var birch := {"item": "stick", "material": "birch", "condition": "deadwood"}
	t.check(not gorse.is_empty() and Fires.piece_kind("gorse") == "kindling" and Fires.stick_fuel("gorse") and Fires.piece_dry(gpc), "dead gorse is dry kindling that burns as fuel once the fire is going")
	t.check(Fires.piece_heat(gpc) > Fires.piece_heat(birch) * 1.2, "gorse burns hotter than birch (%.0f against %.0f)" % [Fires.piece_heat(gpc), Fires.piece_heat(birch)])
	t.check(Fires.piece_hours(gpc) < 0.35, "a piece of gorse is gone in a quarter of a game hour (%.2f h)" % Fires.piece_hours(gpc))
	var hpc := {"item": "heather", "material": "heather", "condition": "green"}
	t.check(Fires.piece_kind("heather") == "kindling" and not Fires.piece_dry(hpc) and Woodpiles.stackable("heather"), "heather is kindling, green when pulled, and dries in a woodpile")
	var hpile := Woodpiles.make_pile(Vector3.ZERO)
	Woodpiles._put(hpile, Gathering.stack_of("heather", "heather", "green", 3))
	Woodpiles.cure(hpile, 48.0 / Curing.speed("heather") + 0.1)
	t.check(str(hpile["stacks"][0]["state"]["parts"][0]["condition"]) == "seasoned", "heather dries in a woodpile in %.0f game hours" % (48.0 / Curing.speed("heather")))

	# Cotton grass tinder.
	var tr := GameData.recipe("tinder_from_cotton_grass")
	t.check(str(tr.get("output", "")) == "tinder_bundle" and Fires.tinder_dryness("cotton_grass", "fresh") >= 80.0, "two cotton grass heads rub into dry tinder (%.0f)" % Fires.tinder_dryness("cotton_grass", "fresh"))

	# Beds of heather and bracken.
	t._clear_inv()
	var k := 0
	for bed in ["heather_bedding", "bracken_bedding"]:
		t.check(str(GameData.recipe(bed).get("output", "")) == bed, "there is a recipe for %s" % bed)
		var bb := site + Vector3i(1 + k * 2, 0, 3)
		k += 1
		t._stand(Vector3(bb.x + 0.5, bb.y + 1, bb.z + 4.5))
		a.give(1, bed, 1)
		var r := a.request_place(1, t._addr_of(bed), t._top_target(bb))
		var s0 := w.get_block(bb.x, bb.y + 1, bb.z)
		t.check(r.get("ok", false) and BlockRegistry.type_name(s0) == bed.replace("bedding", "bed") and Shapes.is_bedding(s0), "%s is laid as a bed (%s)" % [bed, str(r.get("reason", ""))])

	# Peat: the block is cut into turves, cell by cell.
	var peat := BlockRegistry.id("peat")
	var cut := BlockRegistry.id("cut_peat")
	t.check(VoxelDefs.breaks_to(peat) == cut and VoxelDefs.cell_yield(cut) == "peat_turf" and VoxelDefs.is_loose(cut), "peat is cut into loose turves that give peat turf")
	var pb := site + Vector3i(6, 0, 0)
	w.set_block(pb.x, pb.y, pb.z, peat)
	t._stand(Vector3(pb.x + 0.5, pb.y + 1, pb.z + 1.8))
	t._clear_inv()
	var top := Vector3i(pb.x * 2, pb.y * 2 + 1, pb.z * 2)
	var hits := 0
	while w.get_micro(top.x, top.y, top.z) == peat and hits < 20:
		t._swing("digging_stick_refined", t._cell(top))
		hits += 1
	t.check(w.get_micro(top.x, top.y, top.z) == cut, "a digging stick cuts a peat cell loose in %d swings" % hits)
	var scoops := 0
	while w.get_micro(top.x, top.y, top.z) == cut and scoops < 6:
		t._scoop(top)
		scoops += 1
	var st = Inventory.get_slot(a.inventory(1), t._addr_of("peat_turf"))
	t.check(st != null and int(st["count"]) == 1 and str(st["state"]["parts"][0]["material"]) == "peat" and str(st["state"]["parts"][0]["condition"]) == "wet",
		"scooping it up (%d) gives one wet peat turf (%s)" % [scoops, str(st)])
	if st == null:
		return
	var wet: Dictionary = st["state"]["parts"][0]
	var wpc := {"item": "peat_turf", "material": "peat", "condition": "wet"}
	var dpc := {"item": "peat_turf", "material": "peat", "condition": "dry"}
	t.check(not wet.is_empty() and not Fires.piece_dry(wpc) and Fires.piece_dry(dpc), "a wet turf is not dry enough to burn well; a dried one is")
	t.check(Fires.piece_kind("peat_turf") == "fuel" and Fires.piece_hours(dpc) > 0.9 and Fires.piece_heat(dpc) < Fires.piece_heat(birch) * 0.8 and Fires.piece_heat(wpc) < Fires.piece_heat(dpc) * 0.5,
		"dry peat is a slow, low fuel: %.1f game hours a turf, heat %.0f against birch %.0f" % [Fires.piece_hours(dpc), Fires.piece_heat(dpc), Fires.piece_heat(birch)])

	# The peat stack: a turf starts one, more go on, and they dry there.
	a.give_stack(1, Gathering.stack_of("peat_turf", "peat", "wet", 3))
	var spot := site + Vector3i(3, 0, 0)
	t._stand(Vector3(spot.x + 0.5, spot.y + 1, spot.z + 1.8))
	t._select("peat_turf")
	var r2 := a.request_place(1, "", t._top_target(spot))
	var pid: int = r2.get("id", -1)
	var pile: Dictionary = a.entities.get_entity(pid)
	t.check(r2.get("ok", false) and not pile.is_empty() and str(pile.get("type", "")) == "woodpile" and Woodpiles.is_peat_stack(pile), "right-click a peat turf onto the ground starts a peat stack (%s)" % str(r2.get("reason", "")))
	if pile.is_empty():
		return
	var before := Woodpiles.piece_count(pile) + a.count_item(1, "peat_turf")
	a.request_place(1, "", t._fire_at(pid))
	t.check(Woodpiles.piece_count(pile) == 2 and Woodpiles.piece_count(pile) + a.count_item(1, "peat_turf") == before, "another turf goes on it, and none is made or lost")
	t.check(Woodpiles.describe(pile)[0].begins_with("Peat stack") and Woodpiles.describe(pile)[1].contains("wet"), "it reads as a peat stack of wet turves (%s)" % str(Woodpiles.describe(pile)))
	Woodpiles.cure(pile, 71.0)
	t.check(str(pile["stacks"][0]["state"]["parts"][0]["condition"]) == "wet", "after 71 game hours the turves are still wet")
	Woodpiles.cure(pile, 2.0)
	t.check(str(pile["stacks"][0]["state"]["parts"][0]["condition"]) == "dry" and Woodpiles.stack_dry(pile["stacks"][0]), "after 72 game hours stacked they are dry")
	# Carried turves don't dry.
	var carried: Dictionary = Gathering.stack_of("peat_turf", "peat", "wet", 1)
	Curing.advance(carried, 200.0, Curing.CARRIED)
	t.check(str(carried["state"]["parts"][0]["condition"]) == "wet", "a turf in the pack stays wet: peat dries only stacked")
	# Taking the stack back gives what went in.
	var had := a.count_item(1, "peat_turf")
	var on_pile := Woodpiles.piece_count(pile)
	Woodpiles.take(a, 1, pid, pile, 0, -1)
	t.check(a.count_item(1, "peat_turf") == had + on_pile, "taking the stack back gives the turves that went on it (%d)" % on_pile)
	# Tin: none in the first map's streams; black tin sand washes down to tin stone in the pan.
	for id in ["tin_sand", "tin_stone"]:
		t.check(not GameData.item(id).is_empty() and BlockTextures.icon(id) != null and VoxelItems.has_model(id), "%s has an icon and a ground model" % id)
	var tin_here := 0.0
	for z in range(64, 960, 16):
		for x in range(64, 960, 16):
			if w.water_surface(x, z) >= 0:
				tin_here = maxf(tin_here, Panning.tin_richness(w, x, z))
	t.check(tin_here == 0.0, "no stream in the first map carries tin (%.2f)" % tin_here)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var sum := 0
	for i in 200:
		sum += Panning.tin_roll(0.5, rng)
	t.check(sum > 150 and sum < 250 and Panning.tin_roll(0.0, rng) == 0, "a panful at half richness leaves about one handful of black tin sand (%d in 200); none where there is no tin" % sum)
	t._clear_inv()
	var takes := int(Panning.tcfg()["wash_takes"])
	var wc := (site + Vector3i(1, 1, 1)) * 2
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	w.set_micro(wc.x, wc.y, wc.z, VoxelDefs.WATER)
	a.give(1, Panning.ITEM, 1)
	a.give(1, "tin_sand", takes * 2 + 1)
	t._select(Panning.ITEM)
	for i in int(Panning.cfg()["swirls"]) * 2:
		a.request_place(1, "", {"kind": "water", "micro": wc})
	t.check(a.count_item(1, "tin_stone") == 2 and a.count_item(1, "tin_sand") == 1, "two panfuls wash %d handfuls of black sand down to 2 tin stone, and the odd handful is left (%d stone, %d sand)" % [takes * 2, a.count_item(1, "tin_stone"), a.count_item(1, "tin_sand")])
	var r3: Dictionary = a.request_place(1, "", {"kind": "water", "micro": wc})
	t.check(not r3.get("washed_tin", false) and a.count_item(1, "tin_sand") == 1, "with less than a panful of black sand the dish pans the bed instead")
	w.set_micro(wc.x, wc.y, wc.z, VoxelDefs.AIR)
	# Leave the site as it was found.
	for bx in [1, 3]:
		for bz in [2, 3]:
			w.set_block(site.x + bx, site.y + 1, site.z + bz, VoxelDefs.AIR)
	w.set_block(pb.x, pb.y, pb.z, VoxelDefs.GRASS)
	# A sluice keeps the tin sand it catches for whoever empties it.
	var sl := {"type": "sluice", "pos": Vector3(site.x, site.y + 1, site.z), "grains": 0, "nuggets": 0, "tin": 3}
	t.check(" ".join(Sluices.describe(sl)).contains("black tin sand"), "a sluice shows the black tin sand behind its riffles")
	t.check(not GuideBook.title("granite_moor").is_empty(), "the field guide has a page on the granite moor")
