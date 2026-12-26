extends RefCounted
## Smoke checks for crucible smelting and casting (M9; Block, 2026-12-18:
## one-step smelting, question 651; malachite, picked ore and native copper
## go in, crushed ore is washed first, question 653; no added air needed,
## bellows only speed it, question 650; carved sandstone and fired clay
## moulds, question 652). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Crucible smelting and casting (M9, Qs 650-653)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for smelting")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	_data(t)
	_wood_fire(t, a, site)
	var fid := _charcoal_fire(t, a, site)
	_pour(t, a, fid)
	_lift(t, a, fid)
	t.entities.remove(fid)
	_bellows(t, a, site)
	_ore_needs_charcoal(t, a, site)
	_finish_knife(t, a, site)
	_mould_recipes(t, a, site)
	_crack(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	var c := Smelting.cfg()
	for it in (c["charge"] as Dictionary):
		t.check(not GameData.item(it).is_empty(), "charge item %s exists" % it)
	t.check((c["charge"] as Dictionary).has("malachite_grains") and (c["charge"] as Dictionary).has("picked_ore") and (c["charge"] as Dictionary).has("native_copper")
		and not (c["charge"] as Dictionary).has("crushed_ore"), "malachite grains, picked ore and native copper smelt; crushed ore doesn't (Q653)")
	t.check(float(c["charcoal_c"]) > float(c["melt_c"]) and float(c["wood_c"]) < float(c["melt_c"]),
		"a charcoal fire gets past copper's melting point with no added air; a wood fire doesn't (Q650)")
	for k in ["axe", "chisel", "knife", "hoe"]:
		var md: Dictionary = GameData.item(k + "_mould").get("mould", {})
		t.check(not GameData.item(str(md.get("casts", ""))).is_empty() and float(md.get("kg", 0.0)) > 0.0, "the %s mould casts a real item" % k)
		t.check(str(Pottery.gdef("unfired_%s_mould" % k).get("fires_into", "")) == k + "_mould", "a clay %s mould pit-fires into the mould (Q652)" % k)
		t.check(not GameData.recipe(k + "_mould").is_empty() and not GameData.recipe("unfired_%s_mould" % k).is_empty(), "%s moulds are carved from sandstone or shaped in clay" % k)
	for it in ["copper_axe", "copper_chisel", "copper_knife", "copper_hoe", "leather_bellows"]:
		t.check(not GameData.recipe(it).is_empty() and str(GameData.item(it).get("category", "")) == "tool", "%s is a tool with a recipe" % it)
	t.check(ToolDefs.tool_data("copper_hoe")["till"]["power"] > ToolDefs.tool_data("wooden_hoe")["till"]["power"], "a copper hoe tills harder than a wooden one")
	for it in ["leather_bellows", "axe_mould", "unfired_axe_mould", "cast_axe_head", "copper_axe", "copper_chisel", "copper_knife", "copper_hoe"]:
		t.check(BlockTextures.icon(it) != null, "%s has an icon" % it)


static func _fire(t, site: Vector3i, coal: float) -> int:
	var base := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	return t.entities.add({"type": "fire", "pos": base, "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 40.0, "heat_v": 100.0, "ash": 0.0, "drill": 0, "coal": coal})


static func _right_click(t, a: GameAuthority, item: String, fid: int) -> Dictionary:
	t._select(item)
	var r := a.request_place(1, "", {"kind": "entity", "id": fid})
	if r.get("action", "") == "set_crucible":
		Smelting.crucible_of(a.entities.get_entity(fid))["tried"] = true   # no crack roll in these checks (see _crack)
	return r


static func _run(a: GameAuthority, fid: int, hours: float) -> void:
	var e := a.entities.get_entity(fid)
	var n := int(ceil(hours / 0.05))
	for i in n:
		Smelting.step(a, e, 0.05)


## A wood fire never melts copper.
static func _wood_fire(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := _fire(t, site, 0.0)
	a.give(1, "crucible", 1)
	a.give(1, "native_copper", 4)
	var r := _right_click(t, a, "crucible", fid)
	t.check(r.get("action", "") == "set_crucible", "a crucible right-clicked onto a fire beds down in it (%s)" % r.get("reason", ""))
	r = _right_click(t, a, "native_copper", fid)
	t.check(r.get("action", "") == "charge", "native copper charges the crucible (%s)" % r.get("reason", ""))
	_run(a, fid, 8.0)
	var cr := Smelting.crucible_of(a.entities.get_entity(fid))
	t.check(not Smelting.molten(cr) and float(cr["t"]) < 1000.0, "a wood fire leaves it %s, short of melting (%.0f C)" % [Smelting.glow(float(cr["t"])), float(cr["t"])])
	t.entities.remove(fid)


## Charcoal alone melts it, slowly; refuses crushed ore; copper runs
## together in 0.5 kg lots and the crucible holds 2.5 kg (Block, question 631).
static func _charcoal_fire(t, a: GameAuthority, site: Vector3i) -> int:
	t._clear_inv()
	var fid := _fire(t, site, 1.0)
	a.give(1, "crucible", 1)
	a.give(1, "native_copper", 30)
	a.give(1, "malachite_grains", 64)
	a.give(1, "crushed_ore", 1)
	_right_click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(a.entities.get_entity(fid))
	t.check(absf(Smelting.holds_kg(cr) - 2.5) < 0.001 and absf(Smelting.lot_kg() - 0.5) < 0.001, "a crucible holds 2.5 kg of copper, in 0.5 kg lots (Q631)")
	var r := _right_click(t, a, "crushed_ore", fid)
	t.check(not r.get("ok", false) and a.count_item(1, "crushed_ore") == 1, "crushed ore is refused: wash it first (Q653)")
	for i in 20:
		_right_click(t, a, "native_copper", fid)
	for i in 50:
		_right_click(t, a, "malachite_grains", fid)
	t.check((cr["charge"] as Array).size() == 70 and absf(Smelting.charge_kg(cr) - 1.1) < 0.001, "20 nuggets and 50 grains hold 1.1 kg of copper (%s)" % Units.mass(Smelting.charge_kg(cr)))
	_run(a, fid, 1.5)
	t.check(not Smelting.molten(cr), "after 1.5 game hours with no bellows it is still heating (%s)" % Smelting.glow(float(cr["t"])))
	_run(a, fid, 5.0)
	t.check(Smelting.molten(cr) and (cr["charge"] as Array).is_empty(), "a charcoal fire melts it all down in a few game hours, no bellows (Q650)")
	t.check(absf(float(cr["cu_kg"]) - 1.0) < 0.001 and absf(float(cr["pool"]) - 0.1) < 0.001,
		"it runs together as two whole 0.5 kg lots; the 0.1 kg over waits as smelted ore (%.3f, %.3f)" % [float(cr["cu_kg"]), float(cr["pool"])])
	t.check(Fires.describe(a.entities.get_entity(fid)).has(Smelting.describe(a.entities.get_entity(fid))) and Smelting.describe(a.entities.get_entity(fid)).contains("yellow-white"),
		"inspecting the fire shows the crucible's glow")
	var full := 0
	a.give(1, "malachite_grains", 160)
	for i in 160:
		if _right_click(t, a, "malachite_grains", fid).get("ok", false):
			full += 1
	t.check(full > 0 and full < 160 and absf(Smelting.charge_kg(cr) - 2.5) < 0.001, "the crucible takes no more than 2.5 kg of copper (%s)" % Units.mass(Smelting.charge_kg(cr)))
	cr["charge"] = []   # take the extra grains back out for the pour checks
	return fid


static func _pour(t, a: GameAuthority, fid: int) -> void:
	t._clear_inv()
	var cr := Smelting.crucible_of(a.entities.get_entity(fid))
	var kg0 := float(cr["cu_kg"])
	var am := Quality.make_stack("axe_mould")
	Durability.init(am)
	a.give_stack(1, am)
	var r := _right_click(t, a, "axe_mould", fid)
	t.check(not r.get("ok", false) and absf(float(cr["cu_kg"]) - kg0) < 0.0001, "with no tongs the hot crucible can't be lifted to pour (Q657)")
	var wt := Quality.make_stack("tongs")
	Durability.init(wt)
	var wd0 := int(wt["dur"])
	a.give_stack(1, wt)
	r = _right_click(t, a, "axe_mould", fid)
	t.check(r.get("action", "") == "pour" and absf(float(cr["cu_kg"]) - (kg0 - 0.5)) < 0.0001, "an axe mould takes one 0.5 kg lot (Q631)")
	var wts = Inventory.get_slot(a.inventory(1), t._addr_of("tongs"))
	var wear: Dictionary = Smelting.cfg()["pour_tongs"]["wear"]
	t.check(wts != null and int(wts["dur"]) == wd0 - int(wear["tongs"]), "pouring chars wooden tongs (%d wear)" % (wd0 - int(wts["dur"]) if wts != null else -1))
	var ct := Quality.make_stack("copper_tongs")
	Durability.init(ct)
	var cd0 := int(ct["dur"])
	a.give_stack(1, ct)
	t.check(Inventory.area_of(Smelting.pour_tongs(a.inventory(1))) != "" and Inventory.get_slot(a.inventory(1), Smelting.pour_tongs(a.inventory(1)))["item"] == "copper_tongs",
		"copper-jawed tongs are used before wooden ones")
	kg0 = float(cr["cu_kg"])
	var km := Quality.make_stack("knife_mould")
	km["q"] = 80.0
	Durability.init(km)
	var d0 := int(km["dur"])
	a.give_stack(1, km)
	var hq := MeltControl.heat_q(MeltControl.over_c(cr)) * MeltControl.dross_q(cr)   # the pour's heat and dross (question 4411)
	r = _right_click(t, a, "knife_mould", fid)
	var out: Dictionary = r.get("output", {})
	t.check(r.get("action", "") == "pour" and str(out.get("item", "")) == "cast_knife_blade" and a.count_item(1, "cast_knife_blade") == 1,
		"pouring into a knife mould casts a knife blade (%s)" % r.get("reason", ""))
	var cond := ""
	for p in out.get("state", {}).get("parts", []):
		cond = str(p.get("condition", ""))
	t.check(cond == "cast", "a casting comes out soft, as cast")
	var cq := float(cr.get("cu_q", 50.0))
	t.check(absf(float(out.get("q", 0.0)) - lerpf(cq, 80.0, float(Smelting.cfg()["mould_share"])) * hq) < 1.0, "the mould's quality feeds the casting (Q652) (%.1f)" % float(out.get("q", 0.0)))
	t.check(absf(float(cr["cu_kg"])) < 0.0001, "the second pour takes the last lot: nothing odd is left over")
	r = _right_click(t, a, "knife_mould", fid)
	t.check(not r.get("ok", false), "with no whole lot molten, there's nothing to pour")
	var held = Inventory.get_slot(a.inventory(1), t._addr_of("knife_mould"))
	t.check(held != null and int(held["dur"]) == d0 - 1, "a stone mould wears a little each pour")
	var cts = Inventory.get_slot(a.inventory(1), t._addr_of("copper_tongs"))
	t.check(cts != null and int(cts["dur"]) == cd0 - int(wear["copper_tongs"]), "copper-jawed tongs hardly wear in the heat")


static func _lift(t, a: GameAuthority, fid: int) -> void:
	t._clear_inv()
	var e := a.entities.get_entity(fid)
	var r := a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(a.count_item(1, "crucible") == 0 and not Smelting.crucible_of(e).is_empty(), "a glowing crucible can't be lifted out")
	e["stage"] = "out"
	_run(a, fid, 8.0)
	r = a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_crucible" and a.count_item(1, "crucible") == 1, "once the fire is out and it has cooled, E lifts the crucible out")
	var st = Inventory.get_slot(a.inventory(1), t._addr_of("crucible"))
	t.check(st != null and absf(float(st.get("pool", 0.0)) - 0.1) < 0.001, "the part-smelted remainder stays in the crucible for next time")


## Bellows: the crucible melts far sooner with a blast.
static func _bellows(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := _fire(t, site, 1.0)
	a.give(1, "crucible", 1)
	a.give(1, "native_copper", 17)
	a.give(1, "leather_bellows", 1)
	_right_click(t, a, "crucible", fid)
	for i in 17:
		_right_click(t, a, "native_copper", fid)
	t.tick(5000)
	var r := _right_click(t, a, "leather_bellows", fid)
	var e := a.entities.get_entity(fid)
	t.check(r.get("action", "") == "pump" and Smelting.blasting(a, e) and Smelting.burn_mult(a, e) > 1.0, "pumping the bellows blasts the fire, burning its fuel faster (%s)" % r.get("reason", ""))
	for i in 30:
		e["blast_until"] = a.clock.hours + 1.0   # keep pumping
		Smelting.step(a, e, 0.05)
	var cr := Smelting.crucible_of(e)
	t.check(Smelting.molten(cr), "with the bellows going it melts in 1.5 game hours, not 4 (%s)" % Smelting.glow(float(cr["t"])))
	t.entities.remove(fid)


## Ore only gives up its copper on a bed of charcoal.
static func _ore_needs_charcoal(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var fid := _fire(t, site, 0.3)
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	a.give(1, "picked_ore", 1)
	a.give(1, "native_copper", 1)
	_right_click(t, a, "crucible", fid)
	_right_click(t, a, "picked_ore", fid)
	_right_click(t, a, "native_copper", fid)
	for i in 60:
		e["blast_until"] = a.clock.hours + 1.0
		Smelting.step(a, e, 0.05)
	var cr := Smelting.crucible_of(e)
	t.check(float(cr["t"]) >= float(Smelting.cfg()["melt_c"]) and (cr["charge"] as Array).size() == 1 and absf(float(cr["pool"]) - 0.03) < 0.0001,
		"hot enough, but on a wood fire the ore gives no copper: it needs a charcoal bed")
	e["coal"] = 1.0
	for i in 30:
		Smelting.step(a, e, 0.05)
	t.check((cr["charge"] as Array).is_empty() and absf(float(cr["pool"]) - 0.105) < 0.001, "on charcoal the picked ore smelts too (%.3f kg)" % float(cr["pool"]))
	t.entities.remove(fid)


## A cast blade has its edge hammered hard, then is hafted.
static func _finish_knife(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("cast_knife_blade", 1, [{"material": "copper", "condition": "cast", "q": 60.0}]))
	a.give(1, "stick", 1)
	a.give(1, "cordage", 1)
	t._select("cast_knife_blade")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "copper_knife")
	var r: Dictionary = t._work_with(wid, {"hammer": "hammerstone", "": ToolDefs.HAND, "carve": "chert_flake"})
	t.check(r.has("prepared"), "the hammered knife blade comes back ready to haft (%s)" % r.get("reason", ""))
	a.give(1, "chert_flake", 1)
	r = load("res://tests/hand_join_helper.gd").make(t, a, "copper_knife")
	var out: Dictionary = r.get("output", {})
	var cond := ""
	for p in out.get("state", {}).get("parts", []):
		if str(p.get("material", "")) == "copper":
			cond = str(p.get("condition", ""))
	t.check(r.get("completed", false) and str(out.get("item", "")) == "copper_knife" and cond == "work_hardened",
		"a cast knife blade, its edge hammered hard and hafted, makes a work-hardened copper knife (%s, %s)" % [cond, r.get("reason", "")])
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))


static func _mould_recipes(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "sandstone_slab", 1)
	t._select("sandstone_slab")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	var ch := a.request_craft_choose(1, wid, "chisel_mould")
	var r: Dictionary = t._work_with(wid, {"knap": "hammerstone", "": ToolDefs.HAND})
	var out: Dictionary = r.get("output", {})
	var mat := ""
	for p in out.get("state", {}).get("parts", []):
		mat = str(p.get("material", ""))
	t.check(ch.get("ok", false) and str(out.get("item", "")) == "chisel_mould" and mat == "sandstone" and out.has("dur"),
		"a sandstone slab is chipped and ground into a stone mould (%s %s)" % [ch.get("reason", ""), r.get("reason", "")])
	if not a.entities.get_entity(wid).is_empty():
		a.entities.remove(wid)
	var fired: Array = Pottery.fired_stacks(Quality.make_stack("unfired_hoe_mould"), false)
	var fm: Dictionary = fired[0]
	t.check(str(fm.get("item", "")) == "hoe_mould" and _mat(fm) == "clay", "a pit-fired clay mould is a clay hoe mould")
	t.check(float(fm.get("q", 0.0)) > 0.0 and Quality.suitability("clay", "normal", "mould_body") > 0.0 and Quality.suitability("sandstone", "sound", "mould_body") > 0.0,
		"both sandstone and clay suit a mould")


static func _mat(st: Dictionary) -> String:
	for p in st.get("state", {}).get("parts", []):
		return str(p.get("material", ""))
	return ""


## Question 632 (Block): a soft-fired crucible works but cracks more often.
static func _crack(t, a: GameAuthority, site: Vector3i) -> void:
	var soft := Quality.make_stack("crucible")
	soft["fire_soft"] = true
	var hard := Quality.make_stack("crucible")
	hard["fire_hard"] = true
	t.check(Smelting.crack_chance(soft) > Smelting.crack_chance(Quality.make_stack("crucible")) and Smelting.crack_chance(hard) < Smelting.crack_chance(soft)
		and Smelting.crack_chance(hard) > 0.0, "a soft-fired crucible cracks more often than a hard-fired one (Q632)")
	var ck: Dictionary = Smelting.cfg()["crack"]
	var was := float(ck["soft"])
	ck["soft"] = 1.0
	t._clear_inv()
	var fid := _fire(t, site, 1.0)
	a.give_stack(1, soft)
	a.give(1, "native_copper", 17)
	t._select("crucible")
	a.request_place(1, "", {"kind": "entity", "id": fid})
	for i in 17:
		_right_click(t, a, "native_copper", fid)
	_run(a, fid, 6.0)
	t.check(Smelting.crucible_of(a.entities.get_entity(fid)).is_empty(), "a crucible that cracks at melting heat is lost with what it held")
	ck["soft"] = was
	t.entities.remove(fid)
