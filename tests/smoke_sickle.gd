extends RefCounted
## Smoke checks for the flint sickle (Block chose it, 2026-12-22; questions
## 2040-2045): three flakes glued into a grooved haft, a sweep of stands a
## stroke (tall grass across the way the player faces, ripe grain, reeds
## and rushes around the stand aimed at), ripe ears that shatter without
## it, and worn flakes retouched in the haft. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.

const TOOLS := {"carve": "chert_flake", "": "hand"}


static func run(t, site: Vector3i) -> void:
	print("-- Flint sickle: grooved haft, sweeps, shattering ears")
	_data(t)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the sickle")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_make(t, a, site)
	_grain(t, a, site)
	_reeds(t, a, site)
	_retouch(t, a, site)
	_grass(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.players[1]["yaw"] = 0.0
	a.survival_frozen = false


static func _data(t) -> void:
	var r := GameData.recipe("sickle")
	t.check(not r.is_empty() and str(r.get("output", "")) == "sickle", "the sickle has a recipe")
	var glued := false
	var flakes := 0
	for sg in r.get("stages", []):
		if (sg as Dictionary).has("glue"):
			glued = not bool(sg.get("optional", false))
		flakes += int((sg.get("uses", {}) as Dictionary).get("chert_flake", 0))
	t.check(glued and flakes == 3, "three sharp flakes are set in pitch, and the pitch can't be left out (question 2042)")
	t.check(ToolDefs.is_tool_item("sickle") and Reaping.reaps_with("sickle") and not Reaping.reaps_with("chert_flake") and not Reaping.reaps_with(ToolDefs.HAND),
		"the sickle reaps; a flake or bare hands don't")
	t.check(TallGrass.cuts_with("sickle"), "the sickle cuts tall grass at the base like a flake")
	t.check(BlockTextures.icon("sickle") != null, "the sickle has an icon")
	t.check(VoxelItems.has_model("sickle") and VoxelItems.mesh("sickle") != null and VoxelItems.lie("sickle") > 0.0, "the sickle lies on the ground as a voxel model")
	t.check(HeldModels.has_model("sickle"), "the sickle has a held model")
	var fl := Quality.make_stack("sickle", 1, [{"material": "flint", "condition": "sound"}, {"material": "birch", "condition": "seasoned"}])
	t.check(ItemDefs.stack_name(fl) == "Flint sickle" and ItemDefs.look_id(fl) == "sickle~flint", "a sickle with flint flakes is a Flint sickle, drawn in flint (%s, %s)" % [ItemDefs.stack_name(fl), ItemDefs.look_id(fl)])
	t.check(is_equal_approx(Reaping.keep("wild_einkorn", ToolDefs.HAND), 0.75) and is_equal_approx(Reaping.keep("wild_barley", "chert_flake"), 0.75)
		and Reaping.keep("wild_einkorn", "sickle") == 1.0 and Reaping.keep("nettle", ToolDefs.HAND) == 1.0,
		"ripe cereal ears shatter by hand or flake and the sickle keeps them; other plants don't shatter (question 2041)")
	t.check(Reaping.reaps_species("reeds") and Reaping.reaps_species("rushes") and not Reaping.reaps_species("wild_flax") and not Reaping.reaps_species("nettle")
		and Reaping.keep("reeds", ToolDefs.HAND) == 1.0 and Reaping.keep("rushes", "chert_flake") == 1.0,
		"the sickle also sweeps reeds and rushes, which don't shatter; flax stays pulled (question 2044)")
	for sp in GameData.plants_cfg("reaping").get("sweeps", []):
		t.check(not GameData.plant(str(sp)).is_empty(), "the sickle's sweep list names a real plant (%s)" % sp)
	var opts := GameData.recipes_for_input("sickle")
	t.check(opts.has("retouch_sickle") and opts.has("retouch_sickle_flaker")
		and str(GameData.recipe("retouch_sickle")["tool"]) == "knap" and str(GameData.recipe("retouch_sickle_flaker")["tool"]) == "flake",
		"a worn sickle's flakes are retouched with a hammerstone or a pressure flaker (question 2045)")


## Lay a stick on a flat stone and work it into a sickle.
static func _make(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	a.give(1, "stick", 1)
	a.give(1, "chert_flake", 5)
	a.give(1, "spruce_pitch", 1)
	t._select("stick")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, "sickle")
	t.check(cr.get("ok", false), "a sickle can be chosen on a laid stick (%s %s)" % [pr.get("reason", ""), cr.get("reason", "")])
	var r: Dictionary = t._work_with(wid, TOOLS)
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	var st: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(st.get("item", "")) == "sickle" and a.count_item(1, "spruce_pitch") == 0 and a.count_item(1, "chert_flake") <= 2,
		"a stick, 3 flakes and pitch are worked into a sickle (%s, %s)" % [st.get("item", "-"), r.get("reason", "")])
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))
	a.world.set_block(site.x, site.y, site.z, was)


## Wild einkorn: by hand a ripe stand sheds a quarter of its ears; one
## stroke of the sickle takes the ripe stands around it whole.
static func _grain(t, a: GameAuthority, site: Vector3i) -> void:
	var y := float(site.y + 1)
	var ids: Array[int] = []
	# one stand on its own for the hand, three close together for the sickle
	for off in [Vector2(0.5, 0.5), Vector2(2.5, 0.5), Vector2(3.2, 0.5), Vector2(2.5, 1.2)]:
		var p := Gathering.make_plant("wild_einkorn", Vector3(site.x + off.x, y, site.z + off.y))
		ids.append(a.entities.add(p))
	var e0 := a.entities.get_entity(ids[0])
	t.check(Reaping.ripe(a, e0), "a test einkorn stand is ripe")
	var full := int((GameData.plant("wild_einkorn")["gives"] as Array)[0]["count"])
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, y, site.z + 2.0))
	t._hold(ToolDefs.HAND)
	var r := a.request_interact(1, {"kind": "entity", "id": ids[0]})
	t.check(r.get("ok", false) and a.count_item(1, "einkorn_ears") == roundi(full * 0.75) and int(r.get("lost", 0)) == full - roundi(full * 0.75),
		"by hand a ripe einkorn stand gives %d of its %d ears: the rest shatter (%d)" % [a.count_item(1, "einkorn_ears"), full, int(r.get("lost", 0))])
	t._clear_inv()
	t._hold("sickle")
	var dur0 := float((Inventory.held(a.inventory(1)) as Dictionary).get("dur", -1))
	r = a.request_interact(1, {"kind": "entity", "id": ids[1]})
	t.check(r.get("ok", false) and int(r.get("stands", 0)) == 3 and a.count_item(1, "einkorn_ears") == full * 3,
		"one stroke of the sickle reaps the stand and the 2 ripe ones beside it, every ear kept (%d stands, %d ears)" % [int(r.get("stands", 0)), a.count_item(1, "einkorn_ears")])
	var held = Inventory.held(a.inventory(1))
	t.check(held != null and dur0 > 0.0 and float(held.get("dur", dur0)) < dur0, "the sickle wears with the stroke")
	t.check(Gathering.plant_picked(a.entities.get_entity(ids[0])) and not Reaping.ripe(a, a.entities.get_entity(ids[0])), "a picked stand is not swept again")
	for id in ids:
		a.entities.remove(id)
	# A sown crop: a flake loses a quarter, the sickle keeps them.
	var crop := Gathering.make_plant("wild_barley", Vector3(site.x + 0.5, y, site.z + 0.5))
	crop["crop"] = true
	crop["g"] = 1.0
	crop["fit_sum"] = 0.5
	var cid := a.entities.add(crop)
	t._clear_inv()
	t._hold("chert_flake")
	r = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(r.get("ok", false) and int(r.get("lost", 0)) > 0, "a sown barley crop cut with a flake loses ears too (%d lost)" % int(r.get("lost", 0)))
	crop = Gathering.make_plant("wild_barley", Vector3(site.x + 0.5, y, site.z + 0.5))
	crop["crop"] = true
	crop["g"] = 1.0
	crop["fit_sum"] = 0.5
	cid = a.entities.add(crop)
	t._clear_inv()
	t._hold("sickle")
	r = a.request_interact(1, {"kind": "entity", "id": cid})
	t.check(r.get("ok", false) and int(r.get("lost", -1)) == 0, "reaped with the sickle, a sown crop loses none")
	t._clear_inv()


## Reeds and rushes (question 2044): one stroke of the sickle takes the
## stands of the same kind around the one aimed at; by hand nothing is lost.
static func _reeds(t, a: GameAuthority, site: Vector3i) -> void:
	var y := float(site.y + 1)
	for sp in ["reeds", "rushes"]:
		var ids: Array[int] = []
		for off in [Vector2(2.5, 0.5), Vector2(3.2, 0.5), Vector2(2.5, 1.2), Vector2(0.5, 0.5)]:
			ids.append(a.entities.add(Gathering.make_plant(sp, Vector3(site.x + off.x, y, site.z + off.y))))
		var full := int((GameData.plant(sp)["gives"] as Array)[0]["count"])
		var item := str((GameData.plant(sp)["gives"] as Array)[0]["item"])
		t.check(Reaping.ripe(a, a.entities.get_entity(ids[0])), "a test %s stand is grown" % sp)
		t._clear_inv()
		t._stand(Vector3(site.x + 1.5, y, site.z + 2.0))
		t._hold("sickle")
		var r := a.request_interact(1, {"kind": "entity", "id": ids[0]})
		t.check(r.get("ok", false) and int(r.get("stands", 0)) == 3 and a.count_item(1, item) == full * 3,
			"one stroke of the sickle reaps 3 stands of %s close together (%d stands, %d %s)" % [sp, int(r.get("stands", 0)), a.count_item(1, item), item])
		t._clear_inv()
		t._hold(ToolDefs.HAND)
		r = a.request_interact(1, {"kind": "entity", "id": ids[3]})
		t.check(r.get("ok", false) and a.count_item(1, item) == full and int(r.get("lost", 0)) == 0, "by hand a stand of %s gives all it has (%d)" % [sp, a.count_item(1, item)])
		for id in ids:
			a.entities.remove(id)
	t._clear_inv()


## A worn sickle laid on a stone: its flakes are retouched in the groove
## with a pressure flaker (question 2045), back at full wear and a little
## lower quality.
static func _retouch(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	var st := Quality.make_stack("sickle", 1, [{"material": "flint", "condition": "sound"}, {"material": "birch", "condition": "seasoned"}])
	st["q"] = 60.0
	Durability.init(st)
	st["dur"] = 5
	a.give_stack(1, st)
	t._select("sickle")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(a.request_craft_choose(1, wid, "retouch_sickle_flaker").get("ok", false), "a worn sickle laid on a stone can be retouched with a pressure flaker")
	var r: Dictionary = t._work_with(wid, {"flake": "pressure_flaker"})
	var out: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(out.get("item", "")) == "sickle" and int(out.get("dur", 0)) == Durability.max_of(out)
		and float(out.get("q", 0.0)) < 60.0 and float(out.get("q", 0.0)) > 50.0 and ItemDefs.stack_name(out) == "Flint sickle",
		"retouched, the flint sickle is back at full wear and a little lower quality (q %.1f, %s)" % [float(out.get("q", -1)), r.get("reason", "")])
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()


## Tall grass: one stroke cuts 3 stands across the way the player faces.
static func _grass(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = a.world
	var b := Vector3i(-1, -1, -1)
	for z in range(site.z - 40, site.z + 40):
		for x in range(site.x - 40, site.x + 40):
			var y := TallGrass.stand_y(w, x, z)
			if y < 0 or b.x >= 0:
				continue
			var row := true
			for dx in [-1, 1]:
				if TallGrass.stand_y(w, x + dx, z) != y or TallGrass.at_block(a, Vector3i(x + dx, y, z)) < 1.0:
					row = false
			if row and TallGrass.at_block(a, Vector3i(x, y, z)) >= 1.0:
				b = Vector3i(x, y, z)
	t.check(b.x >= 0, "found three tall grass stands in a row")
	if b.x < 0:
		return
	t._clear_inv()
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 1.8))
	a.players[1]["yaw"] = 0.0   # facing -Z: the sweep runs along x
	t._hold("sickle")
	var r := a.request_interact(1, t._top_target(b))
	var cut := int((TallGrass.cfg()["cut"] as Dictionary)["yield"])
	t.check(r.get("ok", false) and int(r.get("stands", 0)) == 3 and a.count_item(1, "cut_grass") == cut * 3,
		"one stroke of the sickle cuts 3 stands of tall grass across the way the player faces (%d stands, %d cut grass)" % [int(r.get("stands", 0)), a.count_item(1, "cut_grass")])
	t.check(TallGrass.at_block(a, b + Vector3i(1, 0, 0)) < 0.5 and TallGrass.at_block(a, b + Vector3i(-1, 0, 0)) < 0.5, "the stands beside it are cut down too")
	for xz in [Vector2i(b.x, b.z), Vector2i(b.x + 1, b.z), Vector2i(b.x - 1, b.z)]:
		a.grass["cut"].erase(xz)
		(a.grass["strain"] as Dictionary).erase(xz)
	a.grass["version"] = int(a.grass["version"]) + 1
	t._clear_inv()
