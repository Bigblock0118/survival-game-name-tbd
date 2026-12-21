extends RefCounted
## Smoke checks for Block's flax follow-ups (2026-12-21): linseed oil as a
## wood finish for tools and weir hurdles (question 1757 (c), WoodFinish),
## more seed back from a flax plot (question 1758 (b)) and seed cake as feed
## for kept goats and sheep (question 1759 (b)). Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- flax uses: wood finish, seed back, seed cake feed")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the flax use tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	_seed_back(t)
	_cake(t, a)
	_tools(t, a)
	_weir(t, a, t.world)
	t._clear_inv()


## Q1758: a plot grown at an average fit gives a lamp's worth of seed to
## press, and one to sow again.
static func _seed_back(t) -> void:
	var cc := Farming.crop_cfg("wild_flax")
	var h := Juicing.how("flax_seed")
	var per := float(h["litres"]) * float(JuicePress.cfg()["share"])
	var pressings := ceili(FoodLiquids.fuel_l_of("linseed_oil") / per - 0.0001)
	var need := pressings * Juicing.takes("flax_seed") + int(cc["seed_per_plot"])
	t.check(int(cc["seed_back"]) >= need, "a flax plot gives %d seed back: %d pressings fill a lamp (%s) and one seed sows again" % [int(cc["seed_back"]), pressings, Units.volume(pressings * per)])


## Q1759: kept goats and sheep eat seed cake, a rich feed.
static func _cake(t, a: GameAuthority) -> void:
	t._clear_inv()
	t.check(Husbandry.eats("goat").has("linseed_cake") and Husbandry.eats("sheep").has("linseed_cake") and not Husbandry.eats("boar").has("linseed_cake"),
		"goats and sheep eat seed cake, boar do not")
	var goat := Animals.make("sheep", a.players[1]["pos"] + Vector3(1.0, 0, 0))
	goat["kept"] = true
	goat["owner"] = 1
	goat["fed"] = 0.2
	var gid := a.entities.add(goat)
	a.give(1, "linseed_cake", 1)
	t._select("linseed_cake")
	t.check(Husbandry.wants_feed(a, "linseed_cake", {"kind": "entity", "id": gid}), "seed cake right-clicked onto a kept sheep feeds it")
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": gid})
	var f := float(a.entities.get_entity(gid)["fed"])
	var portion := float(Husbandry.cfg()["portion"])
	t.check(r.get("action", "") == "feed" and f > 0.2 + portion + 0.001 and a.count_item(1, "linseed_cake") == 0,
		"a kept sheep eats seed cake, more than a portion (fed 0.20 to %.2f)" % f)
	a.entities.remove(gid)
	t._clear_inv()


## Q1757: oil rubbed into a wooden tool makes it wear slower for a while.
static func _tools(t, a: GameAuthority) -> void:
	t._clear_inv()
	var c := WoodFinish.cfg()
	t.check(not c.is_empty() and WoodFinish.oilable_item("wooden_spade") and WoodFinish.oilable_item("hafted_stone_axe") and not WoodFinish.oilable_item("hammerstone"),
		"wooden and hafted tools take a linseed finish, a hammerstone doesn't")
	for it in c.get("items", []):
		t.check(Durability.has_durability(str(it)), "%s wears, so oil can protect it" % str(it))
	a.give(1, "hammerstone", 1)
	a.give(1, "wooden_spade", 1)
	var bc := Quality.make_stack("bark_container")
	Liquids.add(bc, "linseed_oil", 0.05)
	a.give_stack(1, bc)
	t._select("bark_container")
	var held = Inventory.held(a.inventory(1))
	var none := {"kind": "none"}
	t.check(WoodFinish.wants(a, 1, held, none) and RightClick.sends(a, 1, "bark_container", none), "a container of linseed oil right-clicked at nothing oils a carried tool")
	a.players[1]["last_swing"] = -1000000
	var r: Dictionary = a.request_place(1, "", none)
	held = Inventory.held(a.inventory(1))
	var spade = null
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == "wooden_spade":
			spade = pair[1]
	t.check(r.get("action", "") == "oil_tool" and r.get("item", "") == "wooden_spade" and WoodFinish.is_oiled(spade)
		and absf(Liquids.amount(held) - (0.05 - float(c["l"]))) < 0.0001, "the spade is oiled and %s of oil is used (%s)" % [Units.volume(float(c["l"])), r.get("reason", "")])
	t.check(Inventory.label(spade).contains("[oiled]"), "an oiled tool says so (%s)" % Inventory.label(spade))
	# Wear: ten uses cost 7 points while oiled.
	var d0 := int(spade["dur"])
	for i in 10:
		Durability.wear(spade, 1.0)
	t.check(d0 - int(spade["dur"]) == roundi(10.0 * float(c["wear_mult"])), "an oiled spade wears %d for 10 uses (bare: 10)" % (d0 - int(spade["dur"])))
	var left := WoodFinish.uses_left(spade)
	t.check(absf(left - (float(Durability.max_of(spade)) * float(c["share"]) - 10.0)) < 0.01, "the finish runs down by the uses (%.0f left)" % left)
	Durability.wear(spade, left + 1.0)
	t.check(not WoodFinish.is_oiled(spade), "the finish wears off, and the tool can be oiled again")
	# Nothing left to oil: the right-click goes back to its old use.
	spade[WoodFinish.STACK_KEY] = 50.0
	t.check(not WoodFinish.wants(a, 1, held, none), "with every tool oiled, oil at nothing does nothing new")
	t._clear_inv()


## Q1757: an oiled weir hurdle weathers slower and keeps its condition.
static func _weir(t, a: GameAuthority, w: VoxelWorld) -> void:
	# The second stretch of running water the weir upkeep test (smoke_liquids_paint)
	# would find, well away from its first, so the two never share a hurdle.
	var first := Vector3i(-1, -1, -1)
	var run := Vector3i(-1, -1, -1)
	for z in range(40, w.size_blocks.z - 40, 2):
		for x in range(20, w.size_blocks.x - 20, 2):
			var hh := w.surface_block_y(x, z)
			if w.get_block(x, hh + 1, z) != VoxelDefs.WATER or w.get_block(x, hh + 2, z) != VoxelDefs.WATER:
				continue
			if w.flow_at(x, z).length() > 0.3:
				if first.x < 0:
					first = Vector3i(x, hh, z)
				elif absi(x - first.x) + absi(z - first.z) > 12 and w.get_block(x, hh + 3, z) != VoxelDefs.WATER:
					run = Vector3i(x, hh, z)
					break
		if run.x >= 0:
			break
	t.check(run.x >= 0, "found running water for the oiled weir tests")
	if run.x < 0:
		return
	t._clear_inv()
	var saved: Vector3 = a.players[1]["pos"]
	var top := run.y + 1
	while w.get_block(run.x, top + 1, run.z) == VoxelDefs.WATER:
		top += 1
	a.players[1]["pos"] = Vector3(run.x + 0.5, top + 1.0, run.z + 0.5)   # wading over the spot
	a.give(1, "wooden_mallet", 1)
	a.give(1, "pen_hurdle", 1)
	t._select("pen_hurdle")
	var wt := {"kind": "water", "micro": Vector3i(run.x * 2, top * 2 + 1, run.z * 2), "normal": Vector3i(0, 1, 0),
		"position": Vector3(run.x + 0.5, top + 1.0, run.z + 0.5)}
	var bed := Vector3i(run.x, run.y + 1, run.z)
	var r: Dictionary = a.request_place(1, "", wt)
	t.check(r.get("ok", false) and Weirs.is_weir(w, bed), "a weir hurdle stands in the stream (%s)" % r.get("reason", ""))
	if not Weirs.is_weir(w, bed):
		a.players[1]["pos"] = saved
		return
	var bare := Weirs.wear_per_hour(w, bed)
	var h0 := a.clock.hours
	a.clock.hours = h0 + 0.3 / bare
	var cond := Weirs.condition(w, bed, a.clock.hours)
	t._clear_inv()
	var bc := Quality.make_stack("bark_container")
	Liquids.add(bc, "linseed_oil", 0.05)
	a.give_stack(1, bc)
	t._select("bark_container")
	var held = Inventory.held(a.inventory(1))
	t.check(WoodFinish.wants_weir(a, held, wt), "linseed oil right-clicked onto a weir hurdle oils it")
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", wt)
	t.check(r.get("action", "") == "oil_weir" and WoodFinish.weir_oiled(w, bed) and absf(Weirs.condition(w, bed, a.clock.hours) - cond) < 0.001,
		"the hurdle is oiled and keeps its condition (%.3f to %.3f; %s)" % [cond, Weirs.condition(w, bed, a.clock.hours), str(r)])
	var oiled := Weirs.wear_per_hour(w, bed)
	t.check(absf(oiled - bare * float(WoodFinish.cfg()["weir_mult"])) < 0.000001, "an oiled hurdle weathers %s as fast" % str(WoodFinish.cfg()["weir_mult"]))
	t.check(Weirs.describe(a, bed).contains("oiled") and not WoodFinish.wants_weir(a, held, wt), "the target box says it's oiled, and it isn't oiled twice")
	Weirs.on_set(a, bed)
	t.check(not WoodFinish.weir_oiled(w, bed), "mending with fresh rods takes the oiled rods away")
	Shapes._remove(a, bed)
	a.settle_all()
	a.clock.hours = h0
	a.players[1]["pos"] = saved
	t._clear_inv()
