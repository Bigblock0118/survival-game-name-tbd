extends RefCounted
## Smoke checks for the M5 leftovers, stakes: pointed stakes, pen hurdles
## driven in with the wooden mallet (no land animal gets through), and the
## mallet-and-wedge firewood split. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M5 stakes: stakes, pen hurdles, mallet and wedge splitting")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the stakes tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 1.5))
	var stakes := Crafting.output_stack({"src": Quality.make_stack("pole"), "recipe": "stake", "taken": {}, "surface": "ground"}, {}, "chert_flake", 50.0)
	t.check(stakes.get("item", "") == "stake" and int(stakes.get("count", 0)) == 2, "a pole is cut and pointed into 2 stakes")
	var r := GameData.recipe("pen_hurdle")
	t.check(r.get("kind", "") == "weave" and int((r["extras"] as Dictionary).get("stake", 0)) == 3 and ItemDefs.places_shape("pen_hurdle") >= 0,
		"willow rods woven on 3 stakes make a pen hurdle that places as a piece")
	t.check(BlockTextures.icon("stake") != null and BlockTextures.icon("pen_hurdle") != null, "stakes and pen hurdles have icons")
	# Placing needs the mallet to drive the stakes in.
	a.give(1, "pen_hurdle", 1)
	t._select("pen_hurdle")
	var hb := site + Vector3i(0, 1, 0)
	var res := a.request_place(1, "", t._top_target(site))
	t.check(not res.get("ok", false) and w.get_block(hb.x, hb.y, hb.z) == VoxelDefs.AIR, "a pen hurdle won't go in without a mallet carried")
	a.give(1, "wooden_mallet", 1)
	t._select("pen_hurdle")
	res = a.request_place(1, "", t._top_target(site))
	var hs := w.get_block(hb.x, hb.y, hb.z)
	t.check(res.get("ok", false) and VoxelDefs.is_shape(hs) and BlockRegistry.type_name(hs) == "pen_hurdle" and not VoxelDefs.seals(hs),
		"with a mallet carried the pen hurdle is driven in (it fences, it doesn't seal a room) (%s)" % res.get("reason", ""))
	var at := Vector3(hb.x + 0.5, hb.y, hb.z + 0.5)
	t.check(Animals.fenced_off(a, "hare", at) and Animals.fenced_off(a, "roe_deer", at) and Animals.fenced_off(a, "wild_boar", at),
		"no land animal steps through a pen hurdle, hares included")
	var hare := Animals.make("hare", Vector3(hb.x + 0.5, hb.y, hb.z - 1.5))
	hare["id"] = -1
	hare["goal"] = Vector3(hb.x + 0.5, hb.y, hb.z + 2.5)
	# Animal AI pass: it may walk round a lone hurdle, but never through it.
	var through := false
	for i in 40:
		Animals._move(a, hare, 2.0, 0.05)
		if Animals.fenced_off(a, "hare", hare["pos"]):
			through = true
	t.check(not through, "a hare doesn't get past it")
	w.set_block(hb.x, hb.y, hb.z, VoxelDefs.AIR)
	# Mallet and wedge: the best firewood split.
	var mallet_n := Firewood.firewood_count("wooden_mallet", 50.0)
	t.check(mallet_n > Firewood.firewood_count("hafted_stone_axe", 50.0) and absf(Firewood.yield_share("wooden_mallet", 50.0) - 0.9) < 0.001,
		"a mallet driving a wedge splits raw timber into about 90% firewood, more than an axe")
	t._clear_inv()
	t._hold("wooden_mallet")
	var bid: int = a._spawn_item(Gathering.stack_of("billet", "oak", "seasoned", 1), Vector3(site.x + 1.5, site.y + 1, site.z + 1.5))
	t.tick(5000)
	res = a.request_swing(1, {"kind": "entity", "id": bid})
	t.check(not res.get("ok", false), "the mallet won't split without a wedge carried")
	a.give(1, "wooden_wedge", 1)
	for i in Firewood.swings_needed("wooden_mallet", "split"):
		t.tick(5000)
		res = a.request_swing(1, {"kind": "entity", "id": bid})
	t.check(res.get("completed", false) and a.count_item(1, "firewood") == mallet_n and a.count_item(1, "wooden_wedge") == 1,
		"with a wedge it splits the timber (%d firewood) and keeps the wedge" % a.count_item(1, "firewood"))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
