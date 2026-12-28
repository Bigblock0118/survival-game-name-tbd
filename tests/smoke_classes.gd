extends RefCounted
## Smoke checks for the classes (trades) chosen on the character creator
## (Classes; the seven classes approved by Block, 2026-12-23): the data, the
## head start and the class tunic on choosing, the tunic again after death,
## the lines the creator shows, the traits read where their systems decide,
## the creator's class buttons, and the class tunics and face paint on the
## model. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.

const PID := 931


static func run(t) -> void:
	print("-- Classes")
	var a: GameAuthority = t.authority
	_data(t)
	_choose(t, a)
	_traits(t, a)
	_creator(t, a)
	_models(t)
	a.players.erase(PID)


static func _data(t) -> void:
	var errors: Array[String] = []
	Classes.validate(errors)
	t.check(errors.is_empty(), "classes: data/classes.json is valid (%s)" % ", ".join(errors))
	var ids := Classes.ids()
	t.check(ids.size() == 10 and ids[0] == Classes.DEFAULT
		and ids == ["wanderer", "hunter", "forager", "toolmaker", "firekeeper", "herder", "potter", "smith", "miller", "carpenter"],
		"classes: the ten classes in the creator's order, the wanderer first, the later-age trades last (question 3212)")
	t.check(Classes.sanitize("wizard") == "wanderer" and Classes.sanitize(null) == "wanderer" and Classes.sanitize("potter") == "potter",
		"classes: an unknown class reads as the wanderer")
	# Every class but the wanderer has two head starts, a strength and a weakness;
	# no trait moves a number more than 15%.
	var fair := true
	for id in ids:
		var s := Classes.spec(str(id))
		var tr: Dictionary = s.get("traits", {})
		var good := 0
		var bad := 0
		for k in tr:
			var m := float(tr[k])
			if absf(m - 1.0) > 0.151 or is_equal_approx(m, 1.0):
				fair = false
			if (m > 1.0) == bool(Classes.TRAITS[k][1]):
				good += 1
			else:
				bad += 1
		if id == Classes.DEFAULT:
			fair = fair and tr.is_empty() and (s.get("skills", []) as Array).is_empty()
		else:
			fair = fair and (s.get("skills", []) as Array).size() == 2 and good >= 1 and bad == 1
	t.check(fair, "classes: each trade has two head starts, a strength or two and one weakness, all within 15%")
	t.check(Classes.trait_line("throw_hit", 1.1) == "+ Throws and shots hit 10% more often"
		and Classes.trait_line("hunger", 1.1) == "- You get hungry 10% faster"
		and Classes.trait_line("poison", 0.85) == "+ Food poisoning takes you 15% less often"
		and Classes.trait_line("carry", 0.9) == "- You can carry before slowing 10% less",
		"classes: strengths read + and weaknesses -, in words")
	var hl := Classes.lines("hunter")
	t.check(hl.size() == 4 and hl[0].begins_with("Starts with some skill in ") and Classes.lines("wanderer").size() == 1,
		"classes: the creator's lines name the head start and every trait")
	t.check(Classes.scaled_count(4, 1.15, 0.5) == 5 and Classes.scaled_count(4, 1.15, 0.7) == 4
		and Classes.scaled_count(4, 1.0, 0.0) == 4 and Classes.scaled_count(10, 0.9, 0.99) == 9,
		"classes: a share more or less of a count, the part left over by chance")


static func _choose(t, a: GameAuthority) -> void:
	a.players.erase(PID)
	a.add_player(PID, Vector3(0, 40, 0))
	var p: Dictionary = a.players[PID]
	var shirt_i := Inventory.WORN_SLOTS.find("shirt")
	t.check(str((p["inv"]["worn"] as Array)[shirt_i]["item"]) == "rough_fibre_tunic" and Classes.of(p) == "wanderer",
		"classes: a new player starts as a wanderer in the rough fibre tunic")
	var r := PlayerLook.request(a, PID, {"body": "male", "skin": 1, "class": "hunter"})
	var worn: Array = p["inv"]["worn"]
	t.check(r["ok"] and Classes.of(p) == "hunter" and str(worn[shirt_i]["item"]) == "hunter_vest"
		and Skills.xp(p, "scrape") >= 100.0 and Skills.xp(p, "carve") >= 100.0 and Skills.xp(p, "knap") == 0.0,
		"classes: choosing the look chooses the class: its tunic and a head start in its two kinds of work")
	t.check(Skills.level(p, "scrape") > 30.0 and Skills.level(p, "scrape") < 37.0, "classes: a head start is about a third of the way up")
	t.check(PlayerLook.of(p)["class"] == "hunter" and str(PlayerLook.key(PlayerLook.of(p))).contains("hunter"),
		"classes: the class is part of the look the model draws")
	r = PlayerLook.request(a, PID, {"body": "male", "class": "potter"})
	t.check(not r["ok"] and Classes.of(p) == "hunter", "classes: the class is locked with the look")
	# Death: the class tunic is a starting tunic and kept; a rough fibre tunic
	# (a world from before classes) becomes the class's own on waking.
	worn[shirt_i] = Quality.make_stack("rough_fibre_tunic")
	Classes.refit(a, PID)
	t.check(str(worn[shirt_i]["item"]) == "hunter_vest" and float(worn[shirt_i]["q"]) == 5.0,
		"classes: the class tunic replaces the rough fibre tunic, at its own rough quality")
	worn[shirt_i] = Quality.make_stack("leather_tunic")
	Classes.refit(a, PID)
	t.check(str(worn[shirt_i]["item"]) == "leather_tunic", "classes: a tunic you made is never swapped")
	worn[shirt_i] = null
	Classes.refit(a, PID)
	t.check(worn[shirt_i] == null, "classes: nothing is given when the shirt slot is empty")
	t.check(Classes.is_starting_shirt("hunter_vest") and Classes.is_starting_shirt("rough_fibre_tunic")
		and not Classes.is_starting_shirt("leather_tunic"), "classes: the class tunics are starting tunics")
	# The class tunics stay out of a new character's clothes.
	var fresh := Inventory.worn_ids(Inventory.create())
	t.check(str(fresh.get("shirt", "")) == "rough_fibre_tunic", "classes: a new inventory starts in the rough fibre tunic, not a class tunic")


static func _traits(t, a: GameAuthority) -> void:
	var p: Dictionary = a.players[PID]
	p["class"] = "hunter"
	Classes.refit(a, PID)
	t.check(is_equal_approx(Classes.mult(a, PID, "throw_hit"), 1.1) and is_equal_approx(Classes.mult(a, PID, "notice"), 0.9)
		and is_equal_approx(Classes.mult(a, PID, "hunger"), 1.1) and Classes.mult(a, PID, "drill") == 1.0
		and Classes.mult(a, 99999, "hunger") == 1.0 and Classes.mult(null, PID, "hunger") == 1.0,
		"classes: a trait reads 1 for no trait, no player or no authority")
	# Animals notice a hunter later; herd animals notice a herder later.
	var e := {"species": "goat", "pos": (p["pos"] as Vector3) + Vector3(200, 0, 0)}
	var hunter_d := AnimalSenses.alarm_distance(a, e, PID, 20.0)
	p["class"] = "herder"
	var herder_d := AnimalSenses.alarm_distance(a, e, PID, 20.0)
	p["class"] = "wanderer"
	var plain_d := AnimalSenses.alarm_distance(a, e, PID, 20.0)
	t.check(is_equal_approx(hunter_d, plain_d * 0.9) and is_equal_approx(herder_d, plain_d * 0.85),
		"classes: animals notice a hunter later, and goats a herder later")
	# Carrying: a toolmaker slows down with less on the back.
	var bar: Array = p["inv"]["hotbar"]
	bar[0] = Quality.make_stack("granite_stone", Inventory.stack_limit("granite_stone")) if GameData.has_item("granite_stone") else Quality.make_stack("chert_nodule", Inventory.stack_limit("chert_nodule"))
	bar[1] = bar[0].duplicate(true)
	bar[2] = bar[0].duplicate(true)
	bar[3] = bar[0].duplicate(true)
	var plain_f := a.load_speed_factor(PID)
	p["class"] = "toolmaker"
	var tool_f := a.load_speed_factor(PID)
	t.check(tool_f <= plain_f, "classes: a toolmaker is slowed by a load as soon as or sooner than a wanderer (%.3f vs %.3f)" % [tool_f, plain_f])
	for i in 4:
		bar[i] = null
	# Food poisoning: a forager's is milder.
	p["class"] = "forager"
	Classes.refit(a, PID)
	var v: Dictionary = p["vitals"]
	t.check(is_equal_approx(float(v.get("class_poison", 1.0)), 0.85), "classes: a forager's vitals carry the rarer poisoning")
	# Rarer, not milder (Block, question 3211): about 15 in 100 poisonings pass
	# a forager by, the rest come at full strength; others never shrug one off.
	var fv := {"class_poison": 0.85}
	var off := 0
	for i in 400:
		if FoodPoisoning.shrugs_off(fv, "spoiled"):
			off += 1
	var plain_v := {}
	var plain_off := 0
	for i in 50:
		if FoodPoisoning.shrugs_off(plain_v, "spoiled"):
			plain_off += 1
	t.check(off > 35 and off < 90 and plain_off == 0 and not plain_v.has("ill_rolls"),
		"classes: a forager shrugs off about 15% of poisonings (%d of 400), others none" % off)
	var fv2 := {"class_poison": 0.85, "ill": []}
	var started := 0
	for i in 40:
		fv2["ill"] = []
		if FoodPoisoning.start(fv2, "spoiled", 1.0):
			started += 1
			t.check(is_equal_approx(float((fv2["ill"] as Array)[0]["d"]), 1.0) or i > 0, "classes: a poisoning that takes hold is at full strength")
	t.check(started > 25 and started < 40, "classes: the rest of a forager's poisonings start as usual (%d of 40)" % started)
	p["class"] = "wanderer"
	Classes.refit(a, PID)
	t.check(not v.has("class_poison"), "classes: other classes carry none")
	# Pottery: a potter's pieces crack less in the firing.
	var piece := {"stack": Quality.make_stack(_any_greenware()), "dry_at": 0.7}
	var plain_c := Pottery.crack_chance(piece)
	piece["crack_mult"] = 0.85
	var potter_c := Pottery.crack_chance(piece)
	t.check(plain_c > potter_c and potter_c > 0.0, "classes: a potter's pieces crack less often (%.3f vs %.3f)" % [potter_c, plain_c])
	# Thirst and hunger: the survival drain follows the class.
	p["class"] = "firekeeper"
	t.check(is_equal_approx(Classes.mult(a, PID, "thirst"), 1.1) and is_equal_approx(Classes.mult(a, PID, "fire_warmth"), 1.15)
		and is_equal_approx(Classes.mult(a, PID, "drill"), 0.85), "classes: a firekeeper's fire comes quicker and warms more, and thirst comes sooner")
	# The later-age trades (question 3212).
	p["class"] = "smith"
	t.check(is_equal_approx(Classes.mult(a, PID, "cast_q"), 1.1) and Classes.trait_line("cast_q", 1.1) == "+ Castings come out 10% better",
		"classes: a smith's castings come out better")
	p["class"] = "miller"
	var floor_e := {"kind": "crushing_stone", "heap": []}
	t.check(is_equal_approx(Classes.mult(a, PID, "pound_speed"), 0.85) and Pounding.swing_seconds(a, PID, floor_e) == 0.0,
		"classes: a miller's pounding swings are shorter (nothing on the stone: no swing)")
	p["class"] = "carpenter"
	t.check(is_equal_approx(Classes.mult(a, PID, "carry"), 1.1), "classes: a carpenter carries more before slowing")
	p["class"] = "wanderer"
	_body(t, a)


## Height and build in play (BodyBuild, question 3203).
static func _body(t, a: GameAuthority) -> void:
	var p: Dictionary = a.players[PID]
	var had = p.get("look")
	p["look"] = {"height": 4, "build": "stocky"}
	t.check(BodyBuild.steps(a, PID) == 2 and is_equal_approx(BodyBuild.reach_mult(a, PID), 1.08)
		and is_equal_approx(BodyBuild.hunger_mult(a, PID), 1.04 * 1.05) and is_equal_approx(BodyBuild.carry_mult(a, PID), 1.08)
		and is_equal_approx(BodyBuild.reach_m(a, PID), ToolDefs.reach_m() * 1.08),
		"body: tall reaches and sees 8% further and higher, stocky carries 8% more, both hungrier")
	var tall_eye := a._eye(PID).y - (p["pos"] as Vector3).y
	p["look"] = {"height": 0, "build": "slim"}
	t.check(is_equal_approx(BodyBuild.reach_mult(a, PID), 0.92) and is_equal_approx(BodyBuild.hunger_mult(a, PID), 0.96 * 0.95)
		and is_equal_approx(BodyBuild.carry_mult(a, PID), 0.92) and tall_eye > a._eye(PID).y - (p["pos"] as Vector3).y,
		"body: short reaches 8% less and sees from lower, slim carries 8% less, both less hungry")
	p["look"] = {"height": 2, "build": "average"}
	t.check(BodyBuild.reach_mult(a, PID) == 1.0 and BodyBuild.hunger_mult(a, PID) == 1.0 and BodyBuild.carry_mult(a, PID) == 1.0
		and BodyBuild.lines(2, "average").is_empty(), "body: average height and build change nothing")
	p.erase("look")
	t.check(BodyBuild.reach_mult(a, PID) == 1.0 and BodyBuild.reach_mult(null, 1) == 1.0, "body: no look chosen yet counts as average")
	t.check(BodyBuild.lines(4, "stocky").size() == 2 and BodyBuild.lines(4, "stocky")[0].contains("8% higher"),
		"body: the creator spells out what height and build do")
	if had != null:
		p["look"] = had


static func _any_greenware() -> String:
	for id in GameData.items():
		if (GameData.item(str(id)).get("greenware", {}) as Dictionary).has("fires_into"):
			return str(id)
	return "clay"


static func _creator(t, a: GameAuthority) -> void:
	var cc := CharacterCreator.new().setup(a, PID, false)
	var hunter := cc.find_child("class_1", true, false) as Button
	t.check(hunter != null and hunter.text == "Hunter", "creator: a button for each class")
	cc.picker().choose("class", 5)
	t.check(cc.picker().look()["class"] == "herder", "creator: a clicked class is the picked one")
	t.check(cc.model().get_node("hips/torso").get_child_count() > PlayerModel.build({"shirt": "rough_fibre_tunic"}).get_node("hips/torso").get_child_count(),
		"creator: the preview is drawn in the class's tunic")
	var text := ""
	for n in cc.find_children("*", "Label", true, false):
		text += (n as Label).text + "\n"
	t.check(text.contains("Spinning") and text.contains("- Lighting a fire takes 10% more strokes"),
		"creator: what the picked class does is spelled out")
	cc.randomize_look(3)
	t.check(cc.picker().look()["class"] == "herder", "creator: Random look keeps the chosen class")
	cc.free()


static func _models(t) -> void:
	# Each class tunic draws its trade piece; each class's paint draws on the face.
	var ok := true
	var base := PlayerModel.build({"shirt": "rough_fibre_tunic"}, Callable(), "male", {}).get_node("hips/torso").get_child_count()
	for id in ClassClothes.SHIRTS:
		for bd in PlayerModel.BODIES:
			var m := PlayerModel.build({"shirt": id}, Callable(), bd, {})
			if m.get_node("hips/torso").get_child_count() <= base and bd == "male":
				ok = false
			m.free()
	t.check(ok, "classes: every class tunic adds its own piece over the tunic")
	var one := PlayerModel.build({}, Callable(), "male", {"class": "potter"})   # one patch across the brow
	var two := PlayerModel.build({}, Callable(), "male", {"class": "firekeeper"})   # two bands
	var five := PlayerModel.build({}, Callable(), "male", {"class": "forager"})   # one dot and two pairs
	# The head's shader draws each patch, both of a mirrored pair at once.
	var n: Array = []
	for m: Node in [one, two, five]:
		n.append(int(((m.get_node("hips/torso/neck/" + PlayerFace.HEAD_NODE) as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("paints")))
	t.check(n == [1, 2, 3], "classes: the class paint is drawn on the face (%s patches)" % str(n))
	for m: Node in [one, two, five]:
		m.free()
