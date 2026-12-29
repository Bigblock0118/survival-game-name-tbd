extends RefCounted
## Smoke checks for hive raiders, sting protection and Kyle's honeycomb plan
## (Block, 2026-12-21: the badger and brown bear as raiders, every
## recommended answer of questions 1040 to 1045). Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- Hive raiders, stings and honeycomb (Block and Kyle, 2026-12-21)")
	var a: GameAuthority = t.authority
	var saved_hours: float = a.clock.hours
	var was_frozen: bool = a.survival_frozen
	a.survival_frozen = true
	# Just after a late-spring swarm (BeeForecast), so the colonies stay put
	# through the checks below.
	a.clock.hours = BeeForecast.hours_of(Calendar.year(saved_hours) + 1, float(BeeForecast.cfg()["swarm_day"])) + 1.0
	_data(t, a)
	var tree := _bee_tree(t, a)
	t.check(not tree.is_empty(), "found a wild bee tree")
	if not tree.is_empty():
		var keep := tree.duplicate(true)
		_stings(t, a, tree)
		_wild_nest(t, a, tree)
		_felled(t, a, tree)
		_restore(tree, keep)
		_raiders(t, a, tree)
		_restore(tree, keep)
	_honey(t, a)
	_views(t, a)
	_forecast(t, a)
	t._clear_inv()
	a.clock.hours = saved_hours
	a.survival_frozen = was_frozen


## Put the bee tree back as it was, so later steps find it the same.
static func _restore(tree: Dictionary, keep: Dictionary) -> void:
	for k in tree.keys():
		if not keep.has(k):
			tree.erase(k)
	for k in keep:
		tree[k] = keep[k]


static func _data(t, a: GameAuthority) -> void:
	for sp in ["badger", "bear"]:
		var s := Animals.spec(sp)
		t.check(not s.is_empty() and AnimalModels.has_model(sp) and not AnimalSounds.species_cfg(sp).is_empty(), "the %s is an animal with a model and sounds" % sp)
		t.check(BlockTextures.entity_layer("surface.coat_" + sp) >= 0, "the %s has its own coat texture" % sp)
		for suf in ["_pelt", "_pelt_scraped", "_pelt_brained", "_fur", "_rawhide"]:
			var id: String = sp + suf
			t.check(not GameData.item(id).is_empty() and BlockTextures.icon(id) != null and VoxelItems.has_model(id), "%s has an icon and a ground model" % id)
		t.check(not GameData.recipes_making(sp + "_pelt_scraped").is_empty() and not GameData.recipes_making(sp + "_pelt_brained").is_empty(), "the %s pelt is scraped and brain-tanned like other pelts" % sp)
		t.check(HiveRaiders.is_raider(sp), "the %s raids hives" % sp)
	var model := AnimalModels.build({"type": "animal", "species": "bear", "id": 5})
	t.check(model != null and model.get_child_count() > 0, "the bear model builds")
	if model != null:
		model.free()
	t.check(str(GameData.recipe("fur_cloak_bear").get("input", "")) == "bear_fur" and str(GameData.recipe("fur_cloak_bear").get("output", "")) == "fur_cloak", "one bear fur makes a fur cloak")
	# The bear: some days only, not in its first days, asleep all winter.
	var winter := -1.0
	var other := -1.0
	for d in 400:
		var h := float(d) * 24.0 + 20.0
		if Calendar.season(h) == "winter" and winter < 0.0:
			winter = h
		elif Calendar.season(h) != "winter" and d >= 4 and Animals.night_on_day(a, "bear", h) and other < 0.0:
			other = h
	t.check(winter >= 0.0 and not Animals.night_on_day(a, "bear", winter), "bears sleep through the winter")
	t.check(other >= 0.0, "bears are about on some days outside winter")
	t.check(not Animals.night_on_day(a, "bear", 20.0), "no bears on the first day")
	t.check(Animals.night_on_day(a, "badger", 20.0), "badgers aren't limited to some days")
	for id in ["honeycomb", "brood_comb", "brood_comb_roasted"]:
		t.check(BlockTextures.icon(id) != null and VoxelItems.has_model(id), "%s has an icon and a voxel model" % id)
	t.check(Liquids.defs().has(BeeNests.HONEY) and Liquids.defs().has(BeeNests.COMB_HONEY), "honey and draining comb are liquids")


static func _bee_tree(t, a: GameAuthority) -> Dictionary:
	for e in a.entities.of_type("tree"):
		if Bees.has_hive(e) and Bees.bees_in(a, e):
			return e
	return {}


static func _stings(t, a: GameAuthority, tree: Dictionary) -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	var worn: Array = inv["worn"]
	var saved_worn := worn.duplicate(true)
	for i in worn.size():
		worn[i] = null
	t.check(is_equal_approx(Stings.guard(a, 1), 0.0), "bare skin keeps no stings off")
	for id in ["fur_hat", "fur_mitts", "leather_tunic", "leather_leggings", "moccasins"]:
		var addr := Inventory.worn_addr(id)
		worn[int(addr.get_slice(":", 1))] = Quality.make_stack(id)
	var g := Stings.guard(a, 1)
	t.check(g >= 0.5 and g <= float(Stings.cfg()["max_guard"]), "a hide outfit keeps most stings off, the face stays bare (%.2f)" % g)
	var v := a.vitals(1)
	v["health"] = 100.0
	var dmg := Stings.sting(a, 1, 20.0)
	t.check(is_equal_approx(dmg, 20.0 * (1.0 - g)) and is_equal_approx(Survival.health(v), 100.0 - dmg), "clothing takes its share off a sting (%.1f of 20)" % dmg)
	for i in worn.size():
		worn[i] = saved_worn[i]
	# A green-grass smudge fire by the nest calms the bees like the ember.
	var np := BeeNests.nest_pos(tree)
	tree.erase("smoked_h")
	t.check(not Stings.calm(a, tree, np), "unsmoked bees aren't calm")
	var fid := a.entities.add({"type": "fire", "pos": np + Vector3(1.5, -BeeNests.nest_height(tree), 0.0), "stage": "fuel", "smudge_until": a.clock.hours + 0.5}, true)
	t.check(Stings.calm(a, tree, np), "a smudge fire beside the nest calms the bees")
	a.entities.get_entity(fid)["smudge_until"] = a.clock.hours - 0.1
	t.check(not Stings.calm(a, tree, np), "once the smudge burns out they aren't")
	a.entities.remove(fid)
	v["health"] = 100.0


static func _wild_nest(t, a: GameAuthority, tree: Dictionary) -> void:
	t._clear_inv()
	var v := a.vitals(1)
	v["health"] = 100.0
	tree.erase("nest_open")
	tree["combs"] = 2
	tree["combs_h"] = a.clock.hours
	tree.erase("brood_h")
	var np := BeeNests.nest_pos(tree)
	t.check(np.y - (tree["pos"] as Vector3).y <= float(BeeForecast.cfg()["h_max"]) + 0.001, "the nest is low enough to reach from the ground (questions 1040 and 3011)")
	t._stand((tree["pos"] as Vector3) + Vector3(sin(BeeNests.nest_angle(tree)), 0.0, cos(BeeNests.nest_angle(tree))) * 0.9)
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": tree["id"]})
	t.check(not r.get("ok", true) and a.count_item(1, "honeycomb") == 0, "E can't reach the comb through the narrow entrance")
	a.give(1, "hafted_stone_axe", 1)
	t._select("hafted_stone_axe")
	a.players[1]["last_swing"] = -100000
	t.check(RightClick.sends(a, 1, "hafted_stone_axe", {"kind": "entity", "id": tree["id"]}), "right-clicking an axe at the bee tree is sent")
	r = a.request_place(1, "", {"kind": "entity", "id": tree["id"]})
	t.check(r.get("action", "") == "open_nest" and BeeNests.is_open(tree), "an axe cuts the entrance wider and opens the hollow (question 1041): %s" % str(r))
	t.check(r.get("stung", false) and Survival.health(v) < 100.0, "unsmoked bees sting while you cut")
	var hp := Survival.health(v)
	tree["smoked_h"] = a.clock.hours
	r = a.request_interact(1, {"kind": "entity", "id": tree["id"]})
	t.check(r.get("action", "") == "gather_honey" and not r.get("stung", true) and is_equal_approx(Survival.health(v), hp), "smoked, E takes a comb from the open hollow")
	r = a.request_interact(1, {"kind": "entity", "id": tree["id"]})
	t.check(r.get("absconded", false) and not Bees.bees_in(a, tree), "the last honey comb drives the colony out")
	t.check(BeeNests.brood_left(a, tree), "the brood stays in the abandoned nest a while")
	r = a.request_interact(1, {"kind": "entity", "id": tree["id"]})
	t.check(r.get("action", "") == "gather_brood" and a.count_item(1, "brood_comb") == 1, "then E cuts out the comb with bee grubs (question 1042)")
	t.check(not BeeNests.brood_left(a, tree), "the brood is taken once")
	t.check(Survival.is_food("brood_comb") and float(GameData.item("brood_comb")["spoil"]["keeps_h"]) < 72.0, "comb with bee grubs is food that spoils within days")
	# A colony that comes back has brood of its own again.
	a.clock.hours = float(tree["gone_until"]) + 0.1
	t.check(Bees.bees_in(a, tree) and BeeNests.brood_left(a, tree), "a returning colony raises brood again")
	# Taking brood from a living colony drives it out.
	tree["combs"] = 0
	tree["combs_h"] = a.clock.hours
	tree["smoked_h"] = a.clock.hours
	r = a.request_interact(1, {"kind": "entity", "id": tree["id"]})
	t.check(r.get("action", "") == "gather_brood" and r.get("absconded", false) and not Bees.bees_in(a, tree), "taking the brood always drives the colony out")
	t._clear_inv()


static func _felled(t, a: GameAuthority, tree: Dictionary) -> void:
	a.clock.hours = float(tree.get("gone_until", a.clock.hours)) + 0.1
	tree["combs"] = 3
	tree["combs_h"] = a.clock.hours
	tree.erase("smoked_h")
	tree.erase("brood_h")
	var lg := {"type": "log", "species": tree["species"], "condition": "green", "pos": (tree["pos"] as Vector3) + Vector3(0, 0.4, 0),
		"dir": Vector3(1, 0, 0), "length": 6.0, "radius": float(tree.get("radius", 0.3)) * 0.92}
	BeeNests.on_felled(a, tree, lg)
	var n: Dictionary = lg.get("nest", {})
	t.check(int(n.get("combs", -1)) == 3 - int(BeeNests.cfg()["felled_lose"]) and bool(n.get("brood", false)), "a felled bee tree's log keeps its combs less the broken ones (question 1045)")
	var lid := a.entities.add(lg, true)
	var le := a.entities.get_entity(lid)
	t.check(BeeNests.angry(a, le) and Bees.is_home(le), "the bees about the felled tree are angry and can be smoked")
	t._clear_inv()
	var v := a.vitals(1)
	v["health"] = 100.0
	t._stand(BeeNests.log_nest_pos(le) + Vector3(0, 0, -0.9))
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": lid})
	t.check(r.get("action", "") == "gather_honey" and r.get("stung", false) and a.count_item(1, "honeycomb") == 1, "E takes a comb from the broken hollow; the angry bees sting")
	le["smoked_h"] = a.clock.hours
	var hp := Survival.health(v)
	r = a.request_interact(1, {"kind": "entity", "id": lid})
	t.check(r.get("action", "") == "gather_honey" and is_equal_approx(Survival.health(v), hp), "smoked, they don't")
	r = a.request_interact(1, {"kind": "entity", "id": lid})
	t.check(r.get("action", "") == "gather_brood" and not le.has("nest"), "the brood comes last and empties the hollow")
	a.clock.hours += float(BeeNests.cfg()["angry_h"]) + 0.1
	a.entities.remove(lid)
	t._clear_inv()


static func _raiders(t, a: GameAuthority, tree: Dictionary) -> void:
	var site: Vector3i = t._find_flat_site_near(tree["pos"] as Vector3, 30.0)
	if site == Vector3i(-1, -1, -1):
		site = t._find_flat_site(130, 300)   # any flat ground does: the hive needn't be near the bee tree
	t.check(site != Vector3i(-1, -1, -1), "found ground for a hive to raid")
	if site == Vector3i(-1, -1, -1):
		return
	t._clear_inv()
	a.give(1, "log_hive", 1)
	t._select("log_hive")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	var r: Dictionary = a.request_place(1, "", t._top_target(site))
	var hid: int = r.get("id", -1)
	var e := a.entities.get_entity(hid)
	t.check(not e.is_empty() and not bool(e.get("raised", true)), "a hive set on the ground isn't raised")
	t.check(HiveRaiders.can_reach("badger", e) and HiveRaiders.can_reach("bear", e), "badgers and bears can reach a hive on the ground")
	var raised := e.duplicate()
	raised["raised"] = true
	t.check(not HiveRaiders.can_reach("badger", raised) and HiveRaiders.can_reach("bear", raised), "a raised hive is out of a badger's reach, not a bear's")
	t.check(HiveRaiders.can_reach("bear", tree) and not HiveRaiders.can_reach("badger", tree), "bears go for wild nests, badgers don't")
	# Unseen raids, rolled each game hour with nobody near.
	e["bees"] = true
	e["arrived_h"] = a.clock.hours
	e["combs"] = 3
	e["combs_h"] = a.clock.hours
	var far := Vector3(at.x + 200.0, at.y, at.z)
	a.players[1]["pos"] = far
	# The rolls go by the hive's id, which every step before this one shifts, and
	# now and then a hive is spared a whole month: then the month before counts too.
	var raided := false
	for months in [1, 2, 3, 4]:
		if raided:
			break
		e["raid_h"] = a.clock.hours - 24.0 * 30.0 * months
		raided = HiveRaiders.step(a, hid, e)
	t.check(raided and bool(e.get("tipped", false)) and (e.get("hive_raided", {}) as Dictionary).has("by"), "left alone a month, the hive is raided and knocked over (%s)" % str(e.get("hive_raided", {})))
	var c_tipped := Bees.combs(a, e)
	a.clock.hours += 24.0 * 20.0
	t.check(Bees.combs(a, e) == c_tipped, "a tipped hive builds no comb")
	t._stand(at + Vector3(0, 0, -1.0))
	r = a.request_interact(1, {"kind": "entity", "id": hid})
	t.check(r.get("action", "") == "set_upright" and not e.has("tipped"), "E sets a tipped hive upright")
	# Nobody raids with a player standing by.
	e["bees"] = true
	e["arrived_h"] = a.clock.hours
	e["combs"] = 3
	e["combs_h"] = a.clock.hours
	e["raid_h"] = a.clock.hours - 24.0 * 30.0
	t.check(not HiveRaiders.step(a, hid, e), "nothing raids a hive with a player beside it")
	# A raid that takes the last comb eats the brood and the colony leaves.
	e["combs"] = 1
	e["combs_h"] = a.clock.hours
	HiveRaiders.raid(a, e, "badger", a.clock.hours)
	t.check(not bool(e["bees"]) and not BeeNests.brood_left(a, e) and bool(e["tipped"]), "a raid down to the brood drives the colony out")
	# A live badger near a hive may walk to it (WalkIns).
	e.erase("tipped")
	e["bees"] = true
	e["arrived_h"] = a.clock.hours
	e["combs"] = 2
	e["combs_h"] = a.clock.hours
	var badger := Animals.make("badger", at + Vector3(3.0, 0.0, 0.0))
	var target := HiveRaiders.pick(a, badger, 12.0, func(_n: int) -> float: return 0.0)
	t.check(int(target.get("id", -1)) == hid, "a badger near a hive heads for it")
	HiveRaiders.reached(a, badger, e)
	t.check(bool(e.get("tipped", false)) and Bees.combs(a, e) < 2, "reaching it, it knocks the hive over and eats comb")
	var bear := Animals.make("bear", (tree["pos"] as Vector3) + Vector3(4.0, 0.0, 0.0))
	tree["combs"] = 2
	tree["combs_h"] = a.clock.hours
	tree.erase("gone_until")
	tree.erase("nest_open")
	HiveRaiders.reached(a, bear, tree)
	t.check(BeeNests.is_open(tree) and Bees.combs(a, tree) == 0 and not Bees.bees_in(a, tree), "a bear tears a wild nest open and eats it out")
	a.entities.remove(hid)
	t._clear_inv()


static func _honey(t, a: GameAuthority) -> void:
	t._clear_inv()
	var cont := Quality.make_stack("water_jar")
	cont["sealed"] = true
	var vid := a.entities.add({"type": "vessel", "pos": (a.players[1]["pos"] as Vector3) + Vector3(0.8, 0.0, 0.0), "stack": cont}, true)
	var ve := a.entities.get_entity(vid)
	a.give(1, "honeycomb", 2)
	t._select("honeycomb")
	t.check(RightClick.sends(a, 1, "honeycomb", {"kind": "entity", "id": vid}) and not RightClick.eats(a, 1, "honeycomb", {"kind": "entity", "id": vid}), "honeycomb right-clicked at a set-down jar goes in, not eaten")
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": vid})
	t.check(r.get("action", "") == "crush_comb" and Liquids.kind(ve["stack"]) == BeeNests.COMB_HONEY and a.count_item(1, "beeswax") == 1, "crushed comb goes into the jar, the wax comes back (question 1043): %s" % str(r))
	r = a.request_place(1, "", {"kind": "entity", "id": vid})
	var l := float(BeeNests.cfg()["honey_l"])
	t.check(absf(Liquids.amount(ve["stack"]) - l * 2.0) < 0.001, "each comb adds its honey")
	t.check(not Liquids.drinkable(ve["stack"]), "it can't be drunk while it drains")
	a.clock.hours += BeeNests.drain_hours() + 0.1
	BeeNests.drain_all(a)
	t.check(Liquids.kind(ve["stack"]) == BeeNests.HONEY and Liquids.drinkable(ve["stack"]), "after a few hours it has drained into honey")
	var v := a.vitals(1)
	v["kcal"] = 0.0
	Liquids.sip_kcal(a, v, ve["stack"], l)
	t.check(absf(float(v["kcal"]) - float(Survival.food_of("honeycomb")["kcal"])) < 5.0, "a comb's worth of honey feeds like the comb (%.0f kcal)" % float(v["kcal"]))
	a.entities.remove(vid)
	t._clear_inv()


static func _views(t, a: GameAuthority) -> void:
	var tree := {"type": "tree", "species": "oak", "id": 1, "pos": Vector3(0, 10, 0), "radius": 0.4, "height": 12.0}
	while Bees.has_hive(tree):
		tree["id"] = int(tree["id"]) + 1
	var bees := {"type": "beehive", "id": 2, "pos": Vector3(2, 10, 0), "stack": Quality.make_stack("log_hive"), "bees": true, "combs": 2, "combs_h": a.clock.hours, "cap_h": a.clock.hours}
	var lg := {"type": "log", "id": 3, "species": "oak", "pos": Vector3(4, 10, 0), "dir": Vector3(1, 0, 0), "length": 5.0, "radius": 0.3,
		"nest": {"combs": 2, "brood": true, "felled_h": a.clock.hours, "angry": true, "at": 1.0}}
	for e in [bees, lg]:
		var n := BeeNestViews.build(a, e)
		t.check(n.get_child_count() > 0 and BeeNestViews._sig(a, e) != "", "%s's nest is drawn" % e["type"])
		n.free()
	t.check(BeeNestViews._sig(a, tree) == "", "an oak without bees draws no nest")
	# The nest sits on the trunk as drawn, thin or big (Kyle, 2026-12-24:
	# it hung in the air beside a big oak).
	var on_bark := 0
	var off_bare := 0.0
	var tried := 0
	for id in range(1, 400):
		for sz in [[0.25, 8.0], [0.9, 10.0], [1.3, 16.0]]:
			var oak := {"type": "tree", "species": "oak", "id": id, "pos": Vector3(0, 10, 0), "radius": sz[0], "height": sz[1]}
			if not Bees.has_hive(oak):
				continue
			var sf := TreeBark.surface_at(oak, BeeNests.nest_height(oak))
			if sf.is_empty():
				continue
			tried += 1
			var p := BeeNestViews.drawn_nest_pos(oak)
			var ax: Vector3 = sf["axis"]
			if absf(Vector2(p.x - ax.x, p.z - ax.z).length() - float(sf["r"])) < 0.01:
				on_bark += 1
			var bare := BeeNests.nest_pos(oak)
			off_bare = maxf(off_bare, Vector2(p.x - bare.x, p.z - bare.z).length())
	t.check(tried > 20 and on_bark == tried, "a wild nest sits on the drawn trunk of oaks big and small (%d of %d; up to %.2f m from where the bare radius put it)" % [on_bark, tried, off_bare])
	# The nest inside an opened hollow (Kyle, 2026-12-23): its front skin is
	# broken open wider at each stage, so it has fewer cells as combs go.
	var counts: Array[int] = []
	for st in BeeNestViews.NEST_STAGES:
		var m := BeeNestViews._nest_mesh(st)
		var nv := 0
		for si in m.get_surface_count():
			nv += (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		counts.append(nv)
	var shrinks := true
	for i in range(1, counts.size()):
		shrinks = shrinks and counts[i] < counts[i - 1]
	# The closed nest shows from outside (Kyle, 2026-12-23): bees fly in and
	# out of the entrance, moving over time.
	var b0 := BeeNestViews._bee_at(1, 0.5, 0.0)
	var b1 := BeeNestViews._bee_at(1, 0.5, 2.0)
	t.check(b0.distance_to(b1) > 0.01 and b1.length() < 1.0, "bees fly about a nest's entrance and stay near it")
	t.check(counts[0] > 0 and shrinks, "an opened nest's skin is broken open wider as combs are taken (%s)" % str(counts))


## Bee nests foretell the winter's snow (Kyle's answers to questions 3010 to
## 3014, 2026-12-23).
static func _forecast(t, a: GameAuthority) -> void:
	var c := BeeForecast.cfg()
	var swarm := float(c["swarm_day"])
	var h_min := float(c["h_min"])
	var h_max := float(c["h_max"])
	t.check(BeeForecast.bee_year(BeeForecast.hours_of(3, swarm) - 1.0) == 2 and BeeForecast.bee_year(BeeForecast.hours_of(3, swarm) + 1.0) == 3,
		"the bee year turns when the colonies swarm in late spring (question 3010)")
	t.check(Calendar.season(BeeForecast.hours_of(3, swarm)) == "spring", "the swarm day is in spring")
	# Hollows: each its own height, within reach.
	var hollows: Array = []
	var id := 1
	while hollows.size() < 400:
		var e := {"type": "tree", "species": "oak", "id": id, "pos": Vector3.ZERO, "radius": 0.3, "height": 12.0}
		if Bees.has_hive(e):
			hollows.append(e)
		id += 1
	var in_reach := true
	for e in hollows:
		var hh := BeeNests.nest_height(e)
		in_reach = in_reach and hh >= h_min - 0.001 and hh <= h_max + 0.001
	t.check(in_reach, "every hollow's entrance is %.1f to %.1f m up (question 3011)" % [h_min, h_max])
	t.check(is_equal_approx(BeeForecast.depth(5, 0.0), 0.5), "under the tests' fixed climate every winter is middling")
	Climate.set_fixed(false)
	BeeForecast.reset()
	# The winters vary, and where the swarms nest follows them.
	var lat := 20.0
	var depths: Array[float] = []
	var mean_h: Array[float] = []
	var near := 0
	var far := 0
	var moved := true
	var prev := {}
	for y in range(2, 14):
		var d := BeeForecast.depth(y, lat)
		var mark := BeeForecast.mark_m(y, lat)
		var sum_h := 0.0
		var n := 0
		var now := {}
		for e in hollows:
			if BeeForecast.occupied(e, y, lat):
				var hh := BeeNests.nest_height(e)
				sum_h += hh
				n += 1
				now[int(e["id"])] = true
				if absf(hh - mark) <= 0.3:
					near += 1
				elif absf(hh - mark) > 0.45:
					far += 1
		if not prev.is_empty():
			var same := 0
			for k in now:
				if prev.has(k):
					same += 1
			moved = moved and same < now.size()
		prev = now
		depths.append(d)
		mean_h.append(sum_h / maxf(1.0, float(n)))
	var lo := 1.0
	var hi := 0.0
	for d in depths:
		lo = minf(lo, d)
		hi = maxf(hi, d)
	t.check(lo <= 0.2 and hi >= 0.8, "some winters are light and some deep (%.2f to %.2f)" % [lo, hi])
	t.check(_corr(depths, mean_h) > 0.85, "the nests sit higher before a deep winter, lower before a light one (r %.2f)" % _corr(depths, mean_h))
	t.check(moved, "the colonies move to other hollows each year")
	t.check(near > far * 2 and far > 0, "the sign is usually right, but one nest can mislead (%d near the mark, %d far off; question 3012)" % [near, far])
	# A hollow cut open is passed over by the next year's swarms.
	var opened: Dictionary = {}
	for e in hollows:
		if BeeForecast.occupied(e, 5, lat):
			opened = e.duplicate()
			break
	opened["nest_open"] = true
	opened["nest_open_h"] = BeeForecast.hours_of(5, swarm + 10.0)
	t.check(BeeForecast.occupied(opened, 5, lat), "a hollow opened this year keeps its colony")
	var never := true
	for y in range(6, 14):
		never = never and not BeeForecast.occupied(opened, y, lat)
	t.check(never, "no swarm takes a hollow that was cut open in an earlier year")
	# Spread over frames or all at once, the same winters.
	BeeForecast.reset()
	var hours := BeeForecast.hours_of(8, swarm + 1.0)
	var guard := 0
	while not BeeForecast.warm(hours, lat) and guard < 10000:
		BeeForecast.warm_some(hours, lat, 300)
		guard += 1
	var spread_sum := BeeForecast.snow_sum(8, roundi(lat))
	var spread_d := BeeForecast.depth(8, lat)
	t.check(BeeForecast.warm(hours, lat) and guard > 3, "the winters are worked out a little each frame (%d frames)" % guard)
	BeeForecast.reset()
	t.check(is_equal_approx(BeeForecast.snow_sum(8, roundi(lat)), spread_sum) and is_equal_approx(BeeForecast.depth(8, lat), spread_d), "worked out at once they come out the same")
	# Kept hives narrow their entrance before a deep winter (question 3013).
	var deep := -1
	var light := -1
	for y in range(2, 14):
		var d := BeeForecast.depth(y, lat)
		if d >= 0.99 and deep < 0:
			deep = y
		if d <= 0.01 and light < 0:
			light = y
	var hive := {"type": "beehive", "id": 77, "pos": Vector3(0, 10, 0), "stack": Quality.make_stack("log_hive"), "bees": true,
		"combs": 1, "combs_h": 0.0, "baited": false, "checked_day": 0, "forage_mult": 1.0}
	t.check(deep > 0 and light > 0, "found a deep winter (year %d) and a light one (year %d)" % [deep, light])
	if deep > 0 and light > 0:
		var summer := BeeForecast.hours_of(deep, float(c["seal_from_day"]) - 5.0)
		var autumn := BeeForecast.hours_of(deep, 80.0)
		t.check(BeeForecast.seal(summer, hive, lat) == 0.0, "no seal before late in the year")
		t.check(BeeForecast.seal(autumn, hive, lat) >= 0.8 and BeeForecast.seal(BeeForecast.hours_of(light, 80.0), hive, lat) <= 0.2,
			"before a deep winter the hive walls its entrance down; before a light one it leaves it wide")
		t.check(BeeForecast.seal(BeeForecast.hours_of(deep, 110.0), hive, lat) >= 0.8 and BeeForecast.seal(BeeForecast.hours_of(deep + 1, 2.0), hive, lat) == 0.0,
			"the seal stays through the winter and is opened in spring")
		t.check("slit" in BeeForecast.seal_text(BeeForecast.seal(autumn, hive, lat)) and "wide" in BeeForecast.seal_text(0.1), "the hive's inspect text tells the seal")
		t.check(not ("snow" in BeeForecast.seal_text(1.0)) and not ("winter" in BeeForecast.seal_text(1.0)), "the inspect text doesn't name the forecast (question 3014)")
		var n1 := BeeNestViews._seal_mesh(3, 0.064, 0.064)
		t.check(n1 != null and n1.get_surface_count() > 0, "the propolis seal has a model")
		var en := BeeNestViews.entrance("log_hive")
		t.check(float(en["w"]) > 0.02 and float(en["w"]) < 0.15, "a kept hive's entrance is found on its model")
	Climate.set_fixed(true)
	BeeForecast.reset()
	t.check(_guide_has("bees that nest high expect deep snow"), "the field guide tells the lore (question 3014)")


static func _guide_has(s: String) -> bool:
	var f := FileAccess.open("res://data/guide.json", FileAccess.READ)
	return f != null and f.get_as_text().find(s) >= 0


static func _corr(x: Array[float], y: Array[float]) -> float:
	var n := float(x.size())
	var mx := 0.0
	var my := 0.0
	for i in x.size():
		mx += x[i] / n
		my += y[i] / n
	var sxy := 0.0
	var sxx := 0.0
	var syy := 0.0
	for i in x.size():
		sxy += (x[i] - mx) * (y[i] - my)
		sxx += (x[i] - mx) * (x[i] - mx)
		syy += (y[i] - my) * (y[i] - my)
	return sxy / maxf(1e-9, sqrt(sxx * syy))
