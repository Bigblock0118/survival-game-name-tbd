extends RefCounted
## Stump coppice shoots (Block, question 3532): a felled stump sends up
## shoots after a few game seasons, a stand that is cut like coppice for
## poles and green sticks and grows back; pine and spruce stumps and stumps a
## fire left never sprout (StumpShoots). Own file so parallel branches don't
## collide in smoke_test.gd.


static func run(t) -> void:
	print("-- stump coppice shoots")
	var a: GameAuthority = t.authority
	var saved_hours: float = t.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	var made: Array = []

	# Data: which trees sprout, and none of their shoots are generated.
	t.check(StumpShoots.species_for("oak") == "oak_shoots" and StumpShoots.species_for("yew") == "yew_shoots"
		and StumpShoots.species_for("pine") == "" and StumpShoots.species_for("spruce") == "",
		"oak, birch, elm and yew stumps send up shoots; pine and spruce don't (question 3590)")
	var gen_shoots := 0
	for ge in t.world.generated_entities:
		if ge["type"] == "plant" and str(GameData.plant(str(ge["species"])).get("where", "")) == "stump":
			gen_shoots += 1
	t.check(gen_shoots == 0, "the world generator never places stump shoots (%d)" % gen_shoots)

	# Fell an oak: its stump keeps when it was felled.
	var p: Vector3 = saved_pos + Vector3(3.0, 0.0, 0.0)
	var tree := TreeLogic.make_tree("oak", p, 8.0, 0.25)
	var tid := a.entities.add(tree)
	var sides: Array = []
	for i in TreeLogic.notch_needed(tree):
		sides.append(0)
	for i in 100:
		sides.append(4)
	var r: Dictionary = t._chop_until_felled(tree, sides)
	var sid := int(r.get("stump", -1))
	var stump := a.entities.get_entity(sid)
	made.append(sid)
	made.append(int(r.get("log", -1)))
	t.check(not stump.is_empty() and absf(float(stump.get("felled_h", -1.0)) - t.clock.hours) < 0.01 and not a.entities.entities.has(tid),
		"a felled stump keeps the hour it was felled (%s)" % str(stump.get("felled_h", "none")))
	if stump.is_empty():
		_done(t, made, saved_hours, saved_pos)
		return

	# Before the wait is over nothing comes up; the box under the crosshair says when.
	t.check(not StumpShoots.step(a, sid, stump) and not stump.has("shoots") and Gathering.may_step(a, stump),
		"no shoots before a few seasons have passed")
	t.check(StumpShoots.hint(a, stump).begins_with("Shoots come up from it in about"),
		"the stump's box says when its shoots come up (%s)" % StumpShoots.hint(a, stump))
	t.check(is_equal_approx(StumpShoots.wait_h(), float(GameData.plants_cfg("stump_shoots")["after_seasons"]) * Calendar.season_days() * 24.0),
		"the wait is after_seasons seasons (question 3591)")

	# Once it's due, the curing pass sends up a stand of oak shoots on the stump's top.
	t.clock.hours = StumpShoots.due_h(stump) + 1.0
	Gathering.cure_entity(a, sid, stump, 1.0)
	var stand := StumpShoots.stand_of(a, stump)
	if not stand.is_empty():
		made.append(int(stand["id"]))
	t.check(not stand.is_empty() and stand["species"] == "oak_shoots" and int(stand.get("stump", -1)) == sid
		and absf(float((stand["pos"] as Vector3).y) - (float((stump["pos"] as Vector3).y) + float(stump["height"]))) < 0.01,
		"a few seasons on, the curing pass sends up oak shoots on the stump's top")
	if stand.is_empty():
		_done(t, made, saved_hours, saved_pos)
		return
	t.check(not Gathering.may_step(a, stump) and StumpShoots.hint(a, stump) == "",
		"a stump with its shoots on it is left out of the curing pass")
	t.check(PlantGrowth.stage(stand, t.clock.hours) == "sprouts" and not PlantGrowth.ready(stand, t.clock.hours),
		"new shoots start as sprouts and can't be cut yet (%s)" % PlantGrowth.stage(stand, t.clock.hours))
	t.check(BlockTextures.entity_variants("plant.oak_shoots_sprouts") == 2 and BlockTextures.model("plant.oak_shoots_mature").has("near"),
		"stump shoots have far sprites and near voxel models")

	# Too young: an axe is refused. Grown: it cuts them into oak poles and green sticks.
	t._clear_inv()
	t._stand((stand["pos"] as Vector3) + Vector3(1.0, -0.4, 0.0))
	r = t._swing("stone_hand_axe", {"kind": "entity", "id": int(stand["id"])})
	t.check(not r.get("ok", true) and not Gathering.plant_picked(stand), "young shoots can't be cut yet")
	t.clock.hours += float(GameData.plant("oak_shoots")["regrow_days"]) * 24.0
	t.check(PlantGrowth.ready(stand, t.clock.hours), "the shoots are grown after a season")
	var swings := 0
	while not Gathering.plant_picked(stand) and swings < 30:
		r = t._swing("stone_hand_axe", {"kind": "entity", "id": int(stand["id"])})
		swings += 1
	var pole = Inventory.get_slot(a.inventory(1), t._addr_of("pole"))
	var stick = Inventory.get_slot(a.inventory(1), t._addr_of("stick"))
	t.check(a.count_item(1, "pole") == 2 and a.count_item(1, "stick") == 3 and pole != null and stick != null
		and pole["state"]["parts"][0]["material"] == "oak" and stick["state"]["parts"][0]["condition"] == "green",
		"an axe cuts grown oak shoots (%d swings) into 2 oak poles and 3 green oak sticks (question 3592)" % swings)
	t.check(Gathering.plant_picked(stand) and a.entities.entities.has(int(stand["id"])) and PlantGrowth.stage(stand, t.clock.hours) == "sprouts",
		"the cut stand stays on the stump and grows back as coppice")

	# If the stand is lost (a fire took it), the stump sprouts again after the same wait.
	a.entities.remove(int(stand["id"]))
	t.check(Gathering.may_step(a, stump) and StumpShoots.step(a, sid, stump) and not stump.has("shoots")
		and absf(float(stump["felled_h"]) - t.clock.hours) < 0.01,
		"a stump whose shoots were lost starts the wait again")

	# Pine never sprouts; nor does a burned stump. A stump from an older save starts its wait.
	var pine := {"type": "stump", "species": "pine", "pos": p + Vector3(0, 0, 3), "radius": 0.3, "height": 0.4, "felled_h": 0.0}
	var pid := a.entities.add(pine)
	var burned := {"type": "stump", "species": "oak", "pos": p + Vector3(0, 0, -3), "radius": 0.3, "height": 1.2, "burned": true, "felled_h": 0.0}
	var bid := a.entities.add(burned)
	var old := {"type": "stump", "species": "birch", "pos": p + Vector3(3, 0, 0), "radius": 0.3, "height": 0.4}
	var oid := a.entities.add(old)
	made.append_array([pid, bid, oid])
	t.check(not StumpShoots.step(a, pid, pine) and not pine.has("shoots") and not Gathering.may_step(a, pine)
		and StumpShoots.hint(a, pine) == "Pine never sprouts again from the stump",
		"a pine stump never sends up shoots")
	t.check(not StumpShoots.step(a, bid, burned) and not burned.has("shoots") and not Gathering.may_step(a, burned),
		"a stump a fire left never sends up shoots (question 3593)")
	t.check(StumpShoots.step(a, oid, old) and absf(float(old.get("felled_h", -1.0)) - t.clock.hours) < 0.01 and not old.has("shoots"),
		"a stump from an older save starts its wait when the pass first sees it")
	_done(t, made, saved_hours, saved_pos)


static func _done(t, made: Array, hours: float, pos: Vector3) -> void:
	for id in made:
		var e: Dictionary = t.authority.entities.get_entity(int(id))
		if e.has("shoots"):
			t.authority.entities.remove(int(e["shoots"]))
		t.authority.entities.remove(int(id))
	t._clear_inv()
	t.clock.hours = hours
	t._put_player(pos)
