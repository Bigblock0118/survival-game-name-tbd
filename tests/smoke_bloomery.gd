extends RefCounted
## Smoke checks for the bloomery and the first iron (asked for by Block,
## 2026-12-27; questions 98701 to 98706; docs/roadmap/bloomery.md): a shaft of
## straw-tempered clay built course by course on a cold fire pit, a tuyere set
## at its foot, dried; the tuyere's mouth set by an empty-handed right click,
## and with the bellows the air decides the heat; roasted ore gives more iron;
## the bloom pulled with tongs and beaten hot into an iron bar; iron refused by
## the crucible; and the bloomery knocked down without giving back more than
## went in. Found by itself (`static func run(t)`).


const COLD := preload("res://tests/smoke_cold_work.gd")


static func run(t) -> void:
	print("-- The bloomery and the first iron (Block, 2026-12-27)")
	var site: Vector3i = t._find_flat_site(460, 250)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the bloomery")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.4))
	var fid := int(t.entities.add(Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 0.5))))
	_build(t, a, fid)
	_air(t, a, fid)
	_smelt(t, a, fid)
	_roast(t, a, site)
	_take_down(t, a, fid)
	_forge(t, a, site)
	if not a.entities.get_entity(fid).is_empty():
		a.entities.remove(fid)
	for e in a.entities.near(Vector3(site.x + 1.5, site.y + 1, site.z + 1.0), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _click(t, a: GameAuthority, item: String, fid: int) -> Dictionary:
	t._select(item)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	return a.request_place(1, "", {"kind": "entity", "id": fid})


static func _iron(item: String, q := 55.0) -> Dictionary:
	return Quality.make_stack(item, 1, [{"material": "wrought_iron", "condition": "annealed", "q": q}])


## The data: wrought iron as a metal, the iron names on the copper items, and
## iron worked only hot (the copper smith's cold work turns an iron bar away).
static func _data(t) -> void:
	var m := GameData.material("wrought_iron")
	t.check(str(m.get("category", "")) == "metal" and float(m["traits"]["hardness"]) > float(GameData.material("bronze")["traits"]["hardness"]),
		"wrought iron is a metal a little harder than bronze (question 98705)")
	t.check(ItemDefs.stack_name(_iron("copper_bar")) == "Iron bar" and ItemDefs.stack_name(_iron("copper_axe")) == "Iron axe",
		"an iron bar and an iron axe are named for their metal (%s, %s)" % [ItemDefs.stack_name(_iron("copper_bar")), ItemDefs.stack_name(_iron("copper_axe"))])
	var bar_wp := {"state": {"parts": [{"material": "wrought_iron"}]}}
	var cu_wp := {"state": {"parts": [{"material": "copper"}]}}
	t.check(not Crafting.metal_ok(GameData.recipe("copper_nails"), bar_wp) and Crafting.metal_ok(GameData.recipe("copper_nails"), cu_wp),
		"cold nail-making takes a copper bar but not an iron one")
	for rid in ["forge_iron_sheet", "forge_iron_wire", "forge_iron_nails", "forge_iron_rivets", "iron_hinge_straps", "forge_iron_axe_head", "forge_iron_pick_head", "forge_iron_knife_blade", "forge_iron_hammer_head", "consolidate_bloom"]:
		var r := GameData.recipe(rid)
		var hot := false
		for sg in r.get("stages", []):
			hot = hot or bool(sg.get("fire", false))
		for sg in r.get("stages", []):
			if str(sg.get("tool", "")) == "forge":
				hot = hot and bool(sg.get("fire", false))   # every forging blow at a fire (coiling wire after may be cold)
		t.check(hot and (rid == "consolidate_bloom" or Crafting.metal_ok(r, bar_wp) and not Crafting.metal_ok(r, cu_wp)),
			"%s is hot work, offered only for iron" % rid)
	t.check(Crafting.metal_ok(GameData.recipe("smith_tongs"), bar_wp), "iron bars forge smith's tongs too (question 98706)")


## Question 98701 (a): straw-tempered clay laid course by course on a cold
## pit, a tuyere at its foot, and wet clay refuses a charge until it dries.
static func _build(t, a: GameAuthority, fid: int) -> void:
	var c := Bloomery.cfg()
	var e := a.entities.get_entity(fid)
	var need := int(c["courses"]) * int(c["course_clay"])
	t.check(Bloomery.wants("straw_clay", e) and not Bloomery.wants("hematite_ore", e), "a cold pit takes straw-tempered clay for a bloomery, not ore yet")
	a.give(1, "straw_clay", need)
	e["stage"] = "embers"
	var r := _click(t, a, "straw_clay", fid)
	t.check(not r.get("ok", false) and not Bloomery.built(e), "no bloomery goes up round a hot pit")
	e["stage"] = "out"
	var n := 0
	for i in int(c["courses"]):
		if _click(t, a, "straw_clay", fid).get("ok", false):
			n += 1
	t.check(n == int(c["courses"]) and Bloomery.walls_done(e) and a.count_item(1, "straw_clay") == 0,
		"%d courses of %d lumps raise the shaft (%d laid)" % [int(c["courses"]), int(c["course_clay"]), n])
	t.check(EntityManager.aabb_of(e).size.y > 1.1, "the bloomery stands about chest high")
	var look := BloomeryModels.node(e)
	t.check(look != null and look.mesh != null, "the shaft is drawn round the pit")
	if look != null:
		look.free()
	a.give(1, "hematite_ore", 1)
	r = _click(t, a, "hematite_ore", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "hematite_ore") == 1, "ore can't go in before the tuyere is set")
	a.give(1, "tuyere", 1)
	r = _click(t, a, "tuyere", fid)
	t.check(r.get("ok", false) and Bloomery.complete(e) and a.count_item(1, "tuyere") == 0, "a fired tuyere set at its foot finishes it")
	r = _click(t, a, "hematite_ore", fid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("wet"), "wet clay takes no charge (%s)" % r.get("reason", ""))
	a.clock.hours += float(c["dry_h"]) + 0.1
	t.check(Bloomery.dry(a, e), "after %s the clay is dry" % Fires.game_time(float(c["dry_h"])))
	t._clear_inv()


## Question 98702 (c): an empty hand sets the tuyere's mouth; with the
## bellows the air decides the heat: too little never smelts, too much loses iron.
static func _air(t, a: GameAuthority, fid: int) -> void:
	var c := Bloomery.cfg()
	var e := a.entities.get_entity(fid)
	var b := Bloomery.of(e)
	t._clear_inv()
	a.inventory(1)["sel"] = 0
	var was := int(b.get("air", 1))
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "bloomery_air" and int(b["air"]) == (was + 1) % 3, "an empty-handed right click turns the tuyere's mouth (%s)" % r.get("reason", ""))
	e["stage"] = "fuel"
	e["coal"] = 1.0
	b["air"] = 0
	b["blow"] = 1.0
	t.check(Bloomery.target_c(e) < float(c["bloom_c"]) and Bloomery.air_band(e) == "weak", "closed, even with the bellows, it never gets hot enough for iron")
	b["air"] = 1
	b["blow"] = 0.0
	t.check(Bloomery.target_c(e) < float(c["bloom_c"]), "half open with no bellows, it doesn't either")
	b["blow"] = float(c["hand_blow"])
	t.check(Bloomery.target_c(e) >= float(c["bloom_c"]) and Bloomery.air_band(e) == "good" and Bloomery.loss(e) == 0.0,
		"half open with a hand bellows, it smelts with nothing lost (%.0f)" % Bloomery.target_c(e))
	b["air"] = 2
	b["blow"] = 1.0
	t.check(Bloomery.air_band(e) == "strong" and Bloomery.loss(e) > 0.2 and Bloomery.burn_mult(e) > 2.5,
		"wide open under a pot bellows the charcoal roars away and iron is lost")
	b["air"] = 1
	b["blow"] = 0.0
	e["stage"] = "out"
	e["coal"] = 0.0


static func _run(a: GameAuthority, e: Dictionary, hours: float, bellows: bool) -> void:
	var h := 0.0
	while h < hours:
		if bellows:
			e["blast_until"] = a.clock.hours + 1.0
		e["stage"] = "fuel"
		e["coal"] = 1.0
		e["burn_h"] = 6.0
		Bloomery.step(a, e, 0.05)
		a.clock.hours += 0.05
		h += 0.05


## Questions 98703 and 98704: roasted ore gives more iron than raw; the bloom
## gathers, is pulled with tongs while hot, and the front is daubed shut.
static func _smelt(t, a: GameAuthority, fid: int) -> void:
	var c := Bloomery.cfg()
	var e := a.entities.get_entity(fid)
	var b := Bloomery.of(e)
	t.check(Bloomery.charge_kg("roasted_hematite") > Bloomery.charge_kg("hematite_ore") * 1.3, "roasted ore yields more iron than raw")
	a.give(1, "roasted_hematite", 3)
	a.give(1, "hematite_ore", 2)
	var n := 0
	for i in 3:
		if _click(t, a, "roasted_hematite", fid).get("ok", false):
			n += 1
	for i in 2:
		if _click(t, a, "hematite_ore", fid).get("ok", false):
			n += 1
	t.check(n == 5 and Bloomery.charge(e).size() == 5, "five pieces of ore are charged into the top (%d)" % n)
	_run(a, e, 0.5, false)
	t.check(float(b.get("bloom", 0.0)) == 0.0, "with no bellows nothing comes down (%.0f)" % float(b.get("t", 0.0)))
	_run(a, e, 3.0, true)
	var want := 3.0 * Bloomery.charge_kg("roasted_hematite") + 2.0 * Bloomery.charge_kg("hematite_ore")
	t.check(Bloomery.charge(e).is_empty() and absf(float(b["bloom"]) - want) < 0.01,
		"under the bellows the charge comes down into a bloom (%.2f of %.2f)" % [float(b.get("bloom", 0.0)), want])
	t.check(float(b["bloom_q"]) > float(c["q_base"]), "a good air and roasted ore make a better bloom (%.0f)" % float(b["bloom_q"]))
	t.check(Bloomery.blooms(e) == 1, "enough iron for one bloom")
	e["stage"] = "out"
	e["coal"] = 0.0
	t._clear_inv()
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("tongs"), "a glowing bloom needs tongs (%s)" % r.get("reason", ""))
	a.give_stack(1, _iron("smith_tongs"))
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "pull_bloom" and Bloomery.is_open(e), "with tongs E breaks the front open and pulls the bloom (%s)" % r.get("reason", ""))
	var got := 0
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "iron_bloom":
			got += int(pair[1].get("count", 1))
			t.check(Bloomery.is_iron(pair[1]), "the bloom is wrought iron")
	if got == 0:
		for it in a.entities.near(e["pos"], 3.0, "item"):
			if str(it.get("stack", {}).get("item", "")) == "iron_bloom":
				got += 1
	t.check(got == 1, "one iron bloom comes out (%d)" % got)
	a.give(1, "hematite_ore", 1)
	r = _click(t, a, "hematite_ore", fid)
	t.check(not r.get("ok", false), "a bloomery with its front open takes no charge")
	a.give(1, "straw_clay", 1)
	r = _click(t, a, "straw_clay", fid)
	t.check(r.get("action", "") == "mend_bloomery" and not Bloomery.is_open(e), "straw-tempered clay daubs the front shut for the next smelt")
	t.check(Bloomery.is_iron(_iron("copper_bar")) and not Bloomery.is_iron(Quality.make_stack("copper_bar")), "an iron bar reads as iron, a copper one doesn't")
	t._clear_inv()


## Question 98703 (a): ore roasted in an open fire turns into roasted ore.
static func _roast(t, a: GameAuthority, site: Vector3i) -> void:
	var rc := OreRoasting.cfg()
	var fid := COLD._fire(t, site + Vector3i(0, 0, 2))
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	a.give(1, "limonite_ore", 2)
	var n := 0
	for i in 2:
		if _click(t, a, "limonite_ore", fid).get("ok", false):
			n += 1
	t.check(n == 2 and OreRoasting.pieces(e).size() == 2, "iron ore lies in an open fire to roast (%d)" % n)
	OreRoasting.step(e, float(rc["roast_h"]) + 0.1)
	t.check(OreRoasting.done_count(e) == 2, "after %s it is roasted" % Fires.game_time(float(rc["roast_h"])))
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "rake_ore" and a.count_item(1, "roasted_limonite") + _near(a, e, "roasted_limonite") == 2,
		"E rakes the roasted ore out (%s)" % r.get("reason", ""))
	a.entities.remove(fid)
	t._clear_inv()


static func _near(a: GameAuthority, e: Dictionary, item: String) -> int:
	var n := 0
	for it in a.entities.near(e["pos"], 3.0, "item"):
		if str(it.get("stack", {}).get("item", "")) == item:
			n += int(it["stack"].get("count", 1))
	return n


## Knocking it down: once fired, only the tuyere comes back; an unfired one
## gives back exactly the clay laid (no free items, Kyle's rule).
static func _take_down(t, a: GameAuthority, fid: int) -> void:
	var c := Bloomery.cfg()
	var e := a.entities.get_entity(fid)
	t._clear_inv()
	e["stage"] = "out"
	e["lay"] = []
	e["tinder"] = {}
	Bloomery.of(e)["t"] = 20.0
	t.check(TakeUp.holds(e), "hold E takes a bloomery down")
	var r := Bloomery.take_down(a, 1, fid, e)
	t.check(not Bloomery.built(e) and a.count_item(1, "straw_clay") + _near(a, e, "straw_clay") == 0
		and a.count_item(1, "tuyere") + _near(a, e, "tuyere") == 1, "a fired bloomery knocked down gives back its tuyere, not its clay")
	for it in a.entities.near(e["pos"], 3.0, "item"):
		a.entities.remove(int(it["id"]))
	t._clear_inv()
	a.give(1, "straw_clay", int(c["course_clay"]) * 2)
	_click(t, a, "straw_clay", fid)
	_click(t, a, "straw_clay", fid)
	r = Bloomery.take_down(a, 1, fid, e)
	t.check(r.get("ok", false) and a.count_item(1, "straw_clay") + _near(a, e, "straw_clay") == int(c["course_clay"]) * 2,
		"an unfired half-built one gives back exactly the clay laid")
	for it in a.entities.near(e["pos"], 3.0, "item"):
		a.entities.remove(int(it["id"]))
	t._clear_inv()


## Question 98704 (a): the bloom is beaten hot on an anvil stone into one
## iron bar, and an iron bar forges an iron axe head (question 98706 (c)).
static func _forge(t, a: GameAuthority, site: Vector3i) -> void:
	var anvil := site + Vector3i(-2, 0, 0)
	var was := a.world.get_block(anvil.x, anvil.y, anvil.z)
	a.world.set_block(anvil.x, anvil.y, anvil.z, VoxelDefs.GRANITE)
	t._stand(Vector3(anvil.x + 0.5, anvil.y + 1, anvil.z + 2.5))
	var fid := COLD._fire(t, anvil)
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("iron_bloom", 1, [{"material": "wrought_iron", "condition": "cast", "q": 60.0}]))
	t._select("iron_bloom")
	var tgt: Dictionary = t._top_target(anvil)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(a.request_craft_choose(1, wid, "consolidate_bloom").get("ok", false), "a bloom on the anvil stone can be beaten into a bar")
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
	var bar: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(bar.get("item", "")) == "copper_bar" and ItemDefs.stack_name(bar) == "Iron bar",
		"three heats beat the bloom into an iron bar (%s %s)" % [ItemDefs.stack_name(bar) if not bar.is_empty() else "-", r.get("reason", "")])
	for it in a.entities.near(Vector3(anvil.x + 0.5, anvil.y + 1, anvil.z + 0.5), 3.0, "item"):
		a.entities.remove(int(it["id"]))
	t._clear_inv()
	a.give_stack(1, bar.duplicate(true) if not bar.is_empty() else _iron("copper_bar"))
	t._select("copper_bar")
	tgt = t._top_target(anvil)
	tgt["lay"] = true
	wid = int(a.request_place(1, "", tgt).get("id", -1))
	t.check(not a.request_craft_choose(1, wid, "copper_nails").get("ok", false), "an iron bar isn't offered the copper smith's cold nails")
	t.check(a.request_craft_choose(1, wid, "forge_iron_axe_head").get("ok", false), "an iron bar can be forged into an axe head")
	r = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND, "grind": "sandstone_slab"})
	var head: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(head.get("item", "")) == "cast_axe_head" and ItemDefs.stack_name(head).begins_with("Forged iron"),
		"the iron bar is forged into an iron axe head (%s %s)" % [ItemDefs.stack_name(head) if not head.is_empty() else "-", r.get("reason", "")])
	for it in a.entities.near(Vector3(anvil.x + 0.5, anvil.y + 1, anvil.z + 0.5), 3.0, "item"):
		a.entities.remove(int(it["id"]))
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	t.entities.remove(fid)
	a.world.set_block(anvil.x, anvil.y, anvil.z, was)
	t._clear_inv()
