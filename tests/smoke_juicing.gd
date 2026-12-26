extends RefCounted
## Smoke checks for berry juice (Juicing; asked for by Block, 2026-12-21,
## question 1495: mash, then strain): berries ground into mash in the mortar,
## mash squeezed through a cloth or grass basket into a set-down container,
## juice fermenting into berry wine, raw elderberry juice, and the hints;
## and the hand-cranked screw press (asked for by Block, 2026-12-21).


static func run(t, site: Vector3i) -> void:
	print("-- Juicing: mash, strain, ferment")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	_data(t)
	_mash(t, a, at)
	_strain(t, a, at)
	_elder(t, a, at)
	_ferment(t, a)
	_press(t, a, site)
	t._clear_inv()


static func _data(t) -> void:
	for b in ["raspberries", "blackberries"]:
		t.check(GameData.item(b).get("grinds_into", "") == "berry_mash" and Mortars.takes(b) == 4, "%s grind four to a berry mash" % b)
	t.check(GameData.item("elderberries").get("grinds_into", "") == "elderberry_mash", "elderberries grind into elderberry mash")
	for m in ["berry_mash", "elderberry_mash"]:
		t.check(Juicing.is_mash(m) and Liquids.defs().has(str(Juicing.how(m)["liquid"])), "%s strains into a liquid" % m)
	t.check(str(Liquids.defs()["berry_juice"].get("ferments_into", "")) == "berry_wine" and str(Liquids.defs()["berry_wine"].get("sours_into", "")) == "vinegar",
		"berry juice ferments into berry wine, which sours into vinegar")
	t.check(float(Juicing.strainers()["cloth"]) > float(Juicing.strainers()["grass_basket"]), "a cloth wrings out more juice than a grass basket")
	t.check(WorldUses.sentence("berry_mash").contains("juice"), "berry mash's Leads-to line names its juice")


static func _vessel(a: GameAuthority, at: Vector3, item := "water_jar", sealed := true) -> int:
	var st := Quality.make_stack(item)
	if sealed:
		st["sealed"] = true
	return a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)


static func _mash(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var mid := a.entities.add({"type": "mortar", "pos": at, "stack": Quality.make_stack("mortar_stone"), "load": {}, "work": 0.0, "done": []}, true)
	var m := a.entities.get_entity(mid)
	var tgt := {"kind": "entity", "id": mid}
	a.give(1, "raspberries", 4)
	t._select("raspberries")
	var r: Dictionary = {}
	for i in 4:
		r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "fill_mortar" and Mortars.loaded(m) == 4, "four handfuls of raspberries go in the mortar")
	var hs := Quality.make_stack("hammerstone")
	hs["q"] = 50.0
	Durability.init(hs)
	a.inventory(1)["hotbar"][0] = hs
	a.inventory(1)["sel"] = 0
	for i in ceili(Mortars.work_needed("raspberries")):
		t.tick(5000)
		r = a.request_swing(1, tgt)
	t.check(r.get("completed", false) and (m["done"] as Array).size() == 1 and m["done"][0]["item"] == "berry_mash" and Mortars.loaded(m) == 0,
		"pounding them gives one berry mash")
	r = a.request_interact(1, tgt)
	t.check(a.count_item(1, "berry_mash") == 1, "E takes the mash out")
	a.entities.remove(mid)
	t._clear_inv()


static func _strain(t, a: GameAuthority, at: Vector3) -> void:
	var vid := _vessel(a, at)
	var ve := a.entities.get_entity(vid)
	var tgt := {"kind": "entity", "id": vid}
	a.give(1, "berry_mash", 3)
	t._select("berry_mash")
	t.check(RightClick.sends(a, 1, "berry_mash", tgt) and not RightClick.eats(a, 1, "berry_mash", tgt), "mash right-clicked at a set-down jar goes in, not eaten")
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("cloth"), "with nothing to strain through, it says to carry a cloth or basket (%s)" % r.get("reason", ""))
	t.check(_rmb(t, a, vid).contains("cloth"), "the right-click line says the same")
	a.give_stack(1, Quality.make_stack("grass_basket"))
	t._select("berry_mash")
	t.check(_rmb(t, a, vid).contains("Squeeze"), "with a basket carried, the right-click line offers to squeeze it")
	r = a.request_place(1, "", tgt)
	var litres := float(Juicing.how("berry_mash")["litres"])
	var basket := litres * float(Juicing.strainers()["grass_basket"])
	t.check(r.get("action", "") == "strain" and r.get("strainer", "") == "grass_basket" and absf(Liquids.amount(ve["stack"]) - basket) < 0.001,
		"through a grass basket the juice runs into the jar (%.3f l)" % Liquids.amount(ve["stack"]))
	t.check(Liquids.kind(ve["stack"]) == "berry_juice" and Liquids.drinkable(ve["stack"]) and ve["stack"].has(Juicing.AGE_KEY), "it is berry juice, drinkable, dated")
	t.check(a.count_item(1, "berry_pulp") == 1 and a.count_item(1, "berry_mash") == 2, "the pulp stays in your hands")
	a.give_stack(1, Quality.make_stack("cloth"))
	t._select("berry_mash")
	r = a.request_place(1, "", tgt)
	t.check(r.get("strainer", "") == "cloth" and absf(Liquids.amount(ve["stack"]) - basket - litres) < 0.001, "a cloth carried wrings out the whole share")
	a.give(1, "elderberry_mash", 1)
	t._select("elderberry_mash")
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("empty it"), "elderberry mash won't go into berry juice (%s)" % r.get("reason", ""))
	# Drawn off into a waterskin, the juice keeps its age.
	var skin := Quality.make_stack("waterskin")
	var got := Liquids.transfer(ve["stack"], skin)
	t.check(got > 0.0 and Liquids.kind(skin) == "berry_juice" and skin.has(Juicing.AGE_KEY), "poured off, the juice keeps when it was pressed")
	var v := a.vitals(1)
	v["kcal"] = 0.0
	var line := Liquids.sip_kcal(a, v, skin, 0.1)
	t.check(float(v["kcal"]) > 0.0 and line.to_lower().contains("berry juice"), "a sip of juice feeds a little: %s" % line)
	a.entities.remove(vid)
	t._clear_inv()


static func _elder(t, a: GameAuthority, at: Vector3) -> void:
	var vid := _vessel(a, at)
	var ve := a.entities.get_entity(vid)
	a.give_stack(1, Quality.make_stack("cloth"))
	a.give(1, "elderberry_mash", 1)
	t._select("elderberry_mash")
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": vid})
	var st: Dictionary = ve["stack"]
	t.check(r.get("action", "") == "strain" and Liquids.kind(st) == "elderberry_juice" and bool(st.get("unsafe", false)), "elderberry juice is pressed raw (unsafe)")
	t.check(Liquids.name_of(st).contains("boil it"), "it is named as raw: %s" % Liquids.name_of(st))
	t.check(a.count_item(1, "elderberry_pulp") == 1, "elderberry pulp comes back")
	UnsafeWater.on_boil(st)
	t.check(not st.has("unsafe") and not Liquids.name_of(st).contains("boil"), "boiled, it is safe")
	a.entities.remove(vid)
	t._clear_inv()


static func _ferment(t, a: GameAuthority) -> void:
	var now := a.clock.hours
	var jar := Quality.make_stack("water_jar")
	jar["sealed"] = true
	Liquids.add(jar, "berry_juice", 0.5)
	jar[Juicing.AGE_KEY] = now
	var leaky := Quality.make_stack("bark_container")
	Liquids.add(leaky, "berry_juice", 0.5)
	leaky[Juicing.AGE_KEY] = now
	var raw := Quality.make_stack("water_jar")
	raw["sealed"] = true
	Liquids.add(raw, "elderberry_juice", 0.3)
	raw["unsafe"] = true
	raw[Juicing.AGE_KEY] = now
	var h := float(Liquids.defs()["berry_juice"]["ferment_h"])
	t.check(not Juicing.ferment(jar, now + h - 1.0), "juice hasn't turned before its time")
	t.check(Juicing.ferment(jar, now + h + 0.1) and Liquids.kind(jar) == "berry_wine" and not jar.has(Juicing.AGE_KEY), "in a sealed jar it ferments into berry wine")
	t.check(not Juicing.ferment(leaky, now + h + 0.1) and Liquids.kind(leaky) == "berry_juice", "in a leaky bark container it doesn't")
	t.check(Juicing.ferment(raw, now + h + 0.1) and Liquids.kind(raw) == "berry_wine" and bool(raw.get("unsafe", false)), "raw elderberry juice stays raw once it ferments")
	t.check(Souring.step(jar, float(Liquids.defs()["berry_wine"]["sour_h"]) + 1.0, now + 200.0) and Liquids.kind(jar) == "vinegar", "berry wine left open sours into vinegar")
	# Carried juice ferments in the curing pass.
	t._clear_inv()
	var skin := Quality.make_stack("waterskin")
	skin["sealed"] = true
	Liquids.add(skin, "berry_juice", 0.4)
	skin[Juicing.AGE_KEY] = a.clock.hours - h - 1.0
	a.give_stack(1, skin)
	Juicing.ferment_all(a)
	var found := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "waterskin":
			found = Liquids.kind(pair[1])
	t.check(found == "berry_wine", "juice carried in a skin ferments too (%s)" % found)


## The hand-cranked juice press: set down, filled with mash, the crank
## turned, juice drawn off, pulp and mash taken out, its trough fermenting.
static func _press(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var rec: Dictionary = GameData.recipe("juice_press")
	var metal := false
	for sg in (rec.get("stages", []) as Array):
		if str((sg as Dictionary).get("edge", "")) == "metal":
			metal = true
	t.check(metal, "the press's screw needs a copper edge (Block, 2026-12-21: after copper tools)")
	t.check(JuicePress.litres_of("berry_mash") > float(Juicing.how("berry_mash")["litres"]) * float(Juicing.strainers()["cloth"]),
		"the press wrings more juice from a mash than a cloth")
	a.give(1, "juice_press", 1)
	t._select("juice_press")
	var spot := Vector3i((site.x - 1) * 2, site.y * 2 + 1, site.z * 2)
	var r := a.request_place(1, "", {"kind": "voxel", "micro": spot, "normal": Vector3i(0, 1, 0)})
	t.check(r.get("action", "") == "set_down_press", "the press sets down on the ground (%s)" % r.get("reason", ""))
	var pid := int(r.get("id", -1))
	var e := a.entities.get_entity(pid)
	var tgt := {"kind": "entity", "id": pid}
	t.check(not e.is_empty() and Inventory.count_item(a.inventory(1), "juice_press") == 0, "the press leaves the hand")
	t.check(PressVoxels.mesh(e) != null and PressVoxels.aabb(e).size.y > 1.0, "the press has its voxel model")
	# Turning an empty press does nothing.
	t._clear_inv()
	r = a.request_swing(1, tgt)
	t.check(not r.get("ok", false), "an empty press won't turn")
	# Raspberries won't go in; mash will, one at a time.
	a.give(1, "raspberries", 1)
	t._select("raspberries")
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", false), "berries go in only as mash")
	t._clear_inv()
	a.give(1, "berry_mash", 3)
	t._select("berry_mash")
	t.check(_rmb(t, a, pid).contains("basket"), "the right-click line offers the basket")
	for i in 2:
		r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "fill_press" and JuicePress.loaded(e) == 2, "two mashes go in the basket")
	a.give(1, "elderberry_mash", 1)
	t._select("elderberry_mash")
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", false), "elderberry mash waits until the berry mash is pressed")
	# Turn the crank: each mash takes turns_per_mash turns.
	var n := ceili(JuicePress.turns_needed())
	for i in n:
		t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
		r = a.request_swing(1, tgt)
	var one := JuicePress.litres_of("berry_mash")
	var tr: Dictionary = e["trough"]
	t.check(r.get("completed", false) and absf(Liquids.amount(tr) - one) < 0.001 and Liquids.kind(tr) == "berry_juice",
		"%d turns press one mash into %s of berry juice" % [n, Units.volume(one)])
	t.check(JuicePress.loaded(e) == 1 and int(e["pulp"].get("berry_pulp", 0)) == 1, "one mash pressed leaves one pulp")
	t.check(JuicePress.describe(e).contains("trough"), "the target box tells the juice in the trough")
	# E takes the pulp first, then the mash back; the press stays while juice is in it.
	t._clear_inv()
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_pulp" and Inventory.count_item(a.inventory(1), "berry_pulp") == 1, "E takes the pulp out first")
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_back" and Inventory.count_item(a.inventory(1), "berry_mash") == 1, "then the mash back")
	r = a.request_interact(1, tgt)
	t.check(not r.get("ok", false) and not a.entities.get_entity(pid).is_empty(), "the press won't be picked up with juice in it")
	# Draw the juice off into a waterskin.
	t._clear_inv()
	var skin := Quality.make_stack("waterskin")
	a.give_stack(1, skin)
	t._select("waterskin")
	t.check(_rmb(t, a, pid).contains("Draw the juice"), "a container's right-click line draws the juice")
	r = a.request_place(1, "", tgt)
	var held = Inventory.held(a.inventory(1))
	t.check(r.get("action", "") == "draw_press" and held != null and Liquids.kind(held) == "berry_juice" and absf(Liquids.amount(held) - one) < 0.001,
		"the juice is drawn off into the skin")
	t.check(Liquids.amount(e["trough"]) <= 0.0001, "the trough is empty after")
	# The trough's juice ferments in the curing pass.
	var tr2: Dictionary = JuicePress.trough(e)
	JuicePress.run_out(a, tr2, "berry_juice", 0.2, false)
	tr2[Juicing.AGE_KEY] = a.clock.hours - float(Liquids.defs()["berry_juice"]["ferment_h"]) - 1.0
	Juicing.ferment_all(a)
	t.check(Liquids.kind(e["trough"]) == "berry_wine", "juice left in the trough ferments into berry wine")
	e["trough"] = {"item": JuicePress.ITEM}
	_press_conservation(t, a, pid, e)
	# Empty again, E picks the press up.
	t._clear_inv()
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	r = a.request_interact(1, tgt)
	recovery.returned(t, a, prior, {"juice_press": 1}, "juicing")
	t.check(r.get("action", "") == "pick_up_press" and Inventory.count_item(a.inventory(1), "juice_press") == 1, "E picks up the empty press")
	t._clear_inv()


## A stopped pressing keeps its work, mash and output, and collection
## gives each unit back only once (including a second host-side player).
static func _press_conservation(t, a: GameAuthority, id: int, e: Dictionary) -> void:
	var tgt := {"kind": "entity", "id": id}
	t._clear_inv()
	a.give(1, "berry_mash", 4)
	t._select("berry_mash")
	for i in 4:
		a.request_place(1, "", tgt)
	var n := ceili(JuicePress.turns_needed())
	var one := JuicePress.litres_of("berry_mash")
	t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
	var r: Dictionary = a.request_swing(1, tgt)
	var work := float(e["work"])
	t.check(r.get("ok", false) and not r.get("completed", false) and work > 0.0, "an interrupted pressing has unfinished work")
	# Fill the trough to less than one pressing's remaining capacity.
	var tr := JuicePress.trough(e)
	var almost := JuicePress.trough_l() - one * 0.5
	JuicePress.run_out(a, tr, "berry_juice", almost, false)
	var before := e.duplicate(true)
	var b := HintBox.new()
	PressHints.fill(HintCtx.new(), e, b)
	t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
	r = a.request_swing(1, tgt)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("Not enough room") and e == before,
		"a nearly full trough refuses the next turn without losing mash, juice, pulp or progress")
	t.check(b.acts[0][0] == "Hold LMB" and not bool(b.acts[0][2]) and b.acts[0][1] == r.get("reason", ""),
		"the crank hint gives the same insufficient-room refusal")
	t.check(JuicePress.run_out(a, tr, "berry_juice", one, false) == 0.0 and e == before,
		"the output helper refuses a partial pressing without changing the trough")
	# A wrong liquid cannot draw the juice off.
	t._clear_inv()
	var wrong := Quality.make_stack("waterskin")
	Liquids.add(wrong, "water", 1.0)
	a.give_stack(1, wrong)
	t._select("waterskin")
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", false) and _rmb(t, a, id).contains("empty it first") and e == before,
		"a mismatched carried liquid refuses drawing and its hint explains why")
	# Draw the nearly full trough into an empty skin, leaving the saved work.
	t._clear_inv()
	a.give(1, "waterskin", 1)
	t._select("waterskin")
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "draw_press" and is_equal_approx(float(r.get("moved_l", 0.0)), almost)
		and is_equal_approx(float(e["work"]), work), "drawing the juice off preserves unfinished crank work")
	for i in range(n - int(work)):
		t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
		r = a.request_swing(1, tgt)
	t.check(r.get("completed", false) and JuicePress.loaded(e) == 3 and is_equal_approx(Liquids.amount(e["trough"]), one)
		and int(e["pulp"].get("berry_pulp", 0)) == 1, "resuming completes exactly one whole pressing")
	# While more mash waits, the output can ferment into a different liquid.
	tr = JuicePress.trough(e)
	tr[Juicing.AGE_KEY] = a.clock.hours - float(Liquids.defs()["berry_juice"]["ferment_h"]) - 1.0
	JuicePress.ferment_all(a, a.clock.hours)
	before = e.duplicate(true)
	t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
	r = a.request_swing(1, tgt)
	t.check(Liquids.kind(tr) == "berry_wine" and not r.get("ok", false) and e == before and str(r.get("reason", "")).contains("wine"),
		"fermented wine blocks fresh juice without changing the existing liquid or mash")
	t.check(JuicePress.run_out(a, tr, "berry_juice", one, false) == 0.0 and e == before,
		"the output helper cannot relabel the wine as fresh juice")
	# Take the wine out and prove an exactly fitting pressing still succeeds.
	t._clear_inv()
	a.give(1, "waterskin", 1)
	t._select("waterskin")
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "draw_press" and Liquids.kind(Inventory.held(a.inventory(1))) == "berry_wine",
		"the wine remains recoverable in a separate vessel")
	tr = JuicePress.trough(e)
	JuicePress.run_out(a, tr, "berry_juice", JuicePress.trough_l() - one, false)
	for i in n:
		t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
		r = a.request_swing(1, tgt)
	t.check(r.get("completed", false) and JuicePress.loaded(e) == 2 and is_equal_approx(Liquids.amount(tr), JuicePress.trough_l()),
		"one pressing exactly filling the trough gives its complete output")
	# Take the pulp, then collect the two unpressed mash with just one place
	# free in a matching stack. Only the remainder should fall at the press.
	t._clear_inv()
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_pulp" and a.count_item(1, "berry_pulp") == 2, "only the two completed pressings produced pulp")
	var other := 76234
	a.add_player(other, a.players[1]["pos"])
	var bar: Array = a.inventory(other)["hotbar"]
	for i in bar.size():
		bar[i] = Quality.make_stack("chert_flake", Inventory.stack_limit("chert_flake"))
	var lim := Inventory.stack_limit("berry_mash")
	var orig: Dictionary = e["load"].duplicate(true)
	bar[0] = Inventory.piece_of(orig, lim - 1)
	var pos: Vector3 = e["pos"]
	var ids := a.entities.items_near(pos, 2.0)
	r = a.request_interact(other, tgt)
	var drops := 0
	var expected := Inventory.piece_of(orig, 1)
	for drop_id in a.entities.items_near(pos, 2.0):
		if not ids.has(drop_id):
			var dropped := GameAuthority.entity_stack(a.entities.get_entity(drop_id))
			if dropped.get("item", "") == "berry_mash":
				drops += int(dropped["count"])
				t.check(dropped == expected, "the overflow mash keeps its original stack state")
				a.request_interact(1, {"kind": "entity", "id": drop_id})
	t.check(r.get("action", "") == "take_back" and a.count_item(other, "berry_mash") == lim and drops == 1
		and a.count_item(1, "berry_mash") == 1 and JuicePress.loaded(e) == 0 and is_zero_approx(float(e["work"])),
		"two players recover exactly two unpressed mash, one carried and one dropped, without duplication")
	r = a.request_interact(other, tgt)
	t.check(not r.get("ok", false) and a.count_item(other, "berry_mash") == lim and not a.entities.get_entity(id).is_empty(),
		"retrying the same interaction cannot grant the mash again or remove the filled press")
	a.players.erase(other)
	# Empty the full trough by the real interaction for the original teardown.
	t._clear_inv()
	a.give(1, "waterskin", 1)
	t._select("waterskin")
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "draw_press" and is_equal_approx(float(r.get("moved_l", 0.0)), JuicePress.trough_l()),
		"the full final trough is recovered in its entirety")


static func _rmb(t, a: GameAuthority, vid: int) -> String:
	var c := HintCtx.new()
	c.bind(a, t.entities, t.world, t.clock, 1)
	c.look({"kind": "entity", "id": vid}, a.players[1]["pos"], false)
	return JSON.stringify(RmbHints.action(c, {"kind": "entity", "id": vid}))
