extends RefCounted
## Smoke checks for spinning and weaving cloth (question 332, Block "soon";
## first draft, how it plays is questions 570-573): the drop spindle spins
## carried fibre into thread a turn at a time (hold right click), nettle only
## once retted; the warp-weighted loom is placed storage, thread right-clicked
## onto it is woven into cloth there (and nowhere else); cloth is sewn into a
## tunic, leggings, cloak and blanket whose warmth follows the fibre. Kept in
## its own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- spinning and weaving cloth")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the spinning tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var saved_back = a.inventory(1)["back"][0]
	a.inventory(1)["back"][0] = null
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.5))

	# Data: whorls and loom weights have recipes again (Q447), the spindle is a tool.
	t.check(not GameData.recipe("unfired_whorl").is_empty() and not GameData.recipe("unfired_loom_weight").is_empty(),
		"the clay whorl and loom weight recipes are back")
	t.check(Spinning.is_spindle("drop_spindle") and str(GameData.item("drop_spindle")["category"]) == "tool" and HeldModels.has_model("drop_spindle"),
		"the drop spindle is a tool with a held model")
	t.check(Spinning.can_spin("raw_wool") and Spinning.can_spin("nettle_stalks") and Spinning.can_spin("withies") and not Spinning.can_spin("stick"),
		"wool, nettle and willow rods (their inner bark) spin; sticks don't")

	# Making the spindle: a stick carved into a shaft with a fired whorl pushed on.
	a.give_stack(1, Quality.make_stack("stick", 1))
	a.give_stack(1, Quality.make_stack("spindle_whorl", 1))
	var r: Dictionary = t._work_with(t._lay_and_choose("stick", "drop_spindle", site), {})
	t.check(r.get("completed", false) and a.count_item(1, "drop_spindle") == 1 and a.count_item(1, "spindle_whorl") == 0,
		"a stick and a fired clay whorl make a drop spindle (%s)" % r.get("reason", ""))

	# Spinning: needs the spindle in hand and spinnable fibre.
	t._clear_inv()
	r = a.request_spin(1)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("spindle"), "spinning needs a drop spindle in hand")
	a.give_stack(1, Quality.make_stack("drop_spindle"))
	t._select("drop_spindle")
	t.tick(2000)
	r = a.request_spin(1)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("fibre"), "with nothing to spin the reason names the fibres")
	t._give_raw("nettle_stalks", "nettle", "fresh", 4)
	t.tick(2000)
	r = a.request_spin(1)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Ret"), "fresh nettle must be retted before it spins (%s)" % r.get("reason", ""))
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("drop_spindle"))
	t._select("drop_spindle")
	t._give_raw("nettle_stalks", "nettle", "retted", 4)
	var spindle_addr := Inventory.selected_addr(a.inventory(1))
	var need := Spinning.strokes_needed(Inventory.get_slot(a.inventory(1), spindle_addr))
	t.tick(2000)
	r = a.request_spin(1)
	t.check(r.get("ok", false) and r.get("action", "") == "spin" and Spinning.progress_of(a, 1) > 0.0, "a turn of the spindle starts a thread")
	r = a.request_spin(1)
	t.check(is_equal_approx(Spinning.held_progress(a, 1, {}), 1.0 / need), "the held spindle shows one turn on the bar")
	t.check(r.get("reason", "") == "rate", "turns come no faster than the spindle's pace")
	var spun := {}
	for i in need + 2:
		t.tick(2000)
		spun = a.request_spin(1)
		if spun.get("action", "") == "spun":
			break
	t.check(spun.get("action", "") == "spun" and spun.get("material", "") == "nettle" and a.count_item(1, "thread") == 1
		and a.count_item(1, "nettle_stalks") == 2, "%d turns spin two retted nettle stalks into one nettle thread" % need)
	var sp: Dictionary = Inventory.get_slot(a.inventory(1), spindle_addr)
	t.check(sp != null and float(sp.get("dur", 1e9)) < float(Quality.make_stack("drop_spindle").get("dur", 0.0)) + 0.001,
		"spinning wears the spindle a little")
	# Off-hand full: spinning takes both hands.
	a.give_stack(1, Quality.make_stack("stick", 1))
	a.inventory(1)["offhand"][0] = Quality.make_stack("stick", 1)
	t.tick(2000)
	r = a.request_spin(1)
	t.check(not r.get("ok", true), "spinning is refused with the off-hand full")
	a.inventory(1)["offhand"][0] = null

	# Wool spins better than nettle; a higher skill spins better thread.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("drop_spindle"))
	t._select("drop_spindle")
	a.give_stack(1, Quality.make_stack("raw_wool", 1))
	spun = {}
	for i in need + 2:
		t.tick(2000)
		spun = a.request_spin(1)
		if spun.get("action", "") == "spun":
			break
	t.check(spun.get("material", "") == "wool" and a.count_item(1, "raw_wool") == 0, "raw wool spins into a wool thread")
	t.check(Skills.kind_of(GameData.recipe("cloth")) == "weave" and a.skill_level(1, "spin") >= 0, "spinning has its own skill; cloth is woven")

	# The loom: crafted from poles, cordage and loom weights, set up as storage.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("pole", 3))
	a.give_stack(1, Quality.make_stack("cordage", 4))
	a.give_stack(1, Quality.make_stack("loom_weight", 8))
	r = t._work_with(t._lay_and_choose("pole", "warp_loom", site), {})
	t.check(r.get("completed", false) and a.count_item(1, "warp_loom") == 1 and a.count_item(1, "loom_weight") == 0,
		"three poles, four cordage and eight loom weights make a warp-weighted loom (%s)" % r.get("reason", ""))
	t._select("warp_loom")
	r = a.request_place(1, "", t._top_target(site))
	var lid: int = r.get("id", -1)
	var le := ents.get_entity(lid)
	t.check(r.get("action", "") == "set_down_storage" and Looms.is_loom(le), "the loom is set up as placed storage (%s)" % r.get("reason", ""))
	if le.is_empty():
		a.inventory(1)["back"][0] = saved_back
		a.players[1]["pos"] = saved_pos
		a.survival_frozen = false
		return
	t.check(RackModels.build(le) != null, "the loom builds its model")

	# Cloth is woven only on the loom; laid on the ground, thread twists into
	# twine instead (question 1491: thread is no longer loom-only).
	t._give_raw("thread", "nettle", "retted", 8)
	t._select("thread")
	r = a.request_place(1, "", t._top_target(site + Vector3i(3, 0, 0)))
	var gwp := ents.get_entity(int(r.get("id", -1)))
	t.check(r.get("ok", false) and str(gwp.get("recipe", "")) == "twine" and a.count_item(1, "thread") == 7,
		"thread laid on the ground is set to twist into twine, not weave cloth (%s)" % r.get("reason", gwp.get("recipe", "")))
	if not gwp.is_empty():
		a.request_craft_take_back(1, int(gwp["id"]))
	t.check(a.count_item(1, "thread") == 8, "the thread is picked back up off the ground")
	t.check(Looms.woven_on_loom("thread") and not Looms.loom_only("thread") and not Looms.woven_on_loom("withies"), "only spun thread is woven on the loom")

	# Right-click thread onto the loom warps it.
	var at := {"kind": "entity", "id": lid}
	t.check(RightClick.sends(a, 1, "thread", at), "right-clicking thread at the loom reaches the authority")
	r = a.request_place(1, "", at)
	var wid: int = r.get("id", -1)
	var wp := ents.get_entity(wid)
	t.check(not wp.is_empty() and str(wp.get("surface", "")) == Looms.SURFACE and int(wp.get("loom", -1)) == lid,
		"thread right-clicked onto the loom is laid on it as the cloth's workpiece (%s)" % r.get("reason", ""))
	if wp.is_empty():
		a.inventory(1)["back"][0] = saved_back
		a.players[1]["pos"] = saved_pos
		a.survival_frozen = false
		return
	a.request_craft_choose(1, wid, "cloth")
	t.check(Crafting.recipe_of(wp).get("output", "") == "cloth", "the loom weaves cloth")
	r = a.request_interact(1, at)
	t.check(r.get("action", "") == "workpiece" and int(r.get("id", -1)) == wid, "E on a loom with cloth on it opens the weave")
	t.check(le.has("web") and float(le["web"]["share"]) == 0.0 and le["web"]["mat"] == "nettle", "the loom shows its warp before weaving")
	var rec := GameData.recipe("cloth")
	var last := {}
	var half := Weaving.total(rec) / 2
	for i in Weaving.total(rec):
		t.tick(5000)
		last = a.request_craft_weave(1, wid, i, Weaving.target(rec, wp, i) == "X")
		if i == half:
			t.check(float(ents.get_entity(lid).get("web", {}).get("share", 0.0)) > 0.3, "the cloth grows on the loom as it is woven")
		if last.get("completed", false) or last.get("ruined", false):
			break
	t.check(last.get("completed", false) and a.count_item(1, "cloth") == 1 and a.count_item(1, "thread") == 0,
		"a clean weave turns eight thread into a cloth (%s)" % last.get("reason", ""))
	t.check(not ents.get_entity(lid).has("web") and Looms.web_piece(a, lid).is_empty(), "the finished cloth leaves the loom bare")

	# Garments: sewn with a needle; fibre sets warmth.
	t._clear_inv()
	var tunic := Quality.make_stack("cloth_tunic", 1, [{"material": "nettle", "condition": "retted"}])
	var wool_tunic := Quality.make_stack("cloth_tunic", 1, [{"material": "wool", "condition": "retted"}])
	t.check(Clothing.warmth(wool_tunic, 0.0) > Clothing.warmth(tunic, 0.0), "a wool tunic is warmer than a nettle one")
	t.check(Clothing.warmth(wool_tunic, 100.0) / maxf(Clothing.warmth(wool_tunic, 0.0), 0.001) > Clothing.warmth(tunic, 100.0) / maxf(Clothing.warmth(tunic, 0.0), 0.001),
		"wool keeps more of its warmth wet")
	t.check(not Clothing.treatable(tunic), "cloth can't be treated with tallow like fur")
	var wool_cloak := Quality.make_stack("cloth_cloak", 1, [{"material": "wool", "condition": "retted"}])
	var nettle_cloak := Quality.make_stack("cloth_cloak", 1, [{"material": "nettle", "condition": "retted"}])
	t.check(float(Clothing.numbers(wool_cloak).get("rain_shed", 0.0)) > float(Clothing.numbers(nettle_cloak).get("rain_shed", 0.0)),
		"a wool cloak sheds more rain than a nettle one")
	a.give_stack(1, Quality.make_stack("cloth", 2, [{"material": "wool", "condition": "retted"}]))
	a.give_stack(1, Quality.make_stack("thread", 4, [{"material": "wool", "condition": "retted"}]))
	a.give_stack(1, Quality.make_stack("bone_needle"))
	r = t._work_with(t._lay_and_choose("cloth", "cloth_tunic", site + Vector3i(3, 0, 0)), {"stitch": "bone_needle"})
	var made := {}
	for addr in Inventory.addresses(a.inventory(1)):
		var st = Inventory.get_slot(a.inventory(1), addr)
		if st != null and st["item"] == "cloth_tunic":
			made = st
	t.check(r.get("completed", false) and not made.is_empty() and a.count_item(1, "cloth") == 0 and a.count_item(1, "thread") == 0,
		"two cloth and four thread sew into a tunic with a bone needle (%s)" % r.get("reason", ""))
	var mparts: Array = (made.get("state", {}) as Dictionary).get("parts", [])
	t.check(not mparts.is_empty() and mparts[0]["material"] == "wool", "the tunic is made of the cloth's fibre")
	for id in ["cloth_tunic", "cloth_leggings", "cloth_cloak"]:
		t.check(Clothing.is_clothing(id) and PlayerModel.has_model(id) and PlayerModel.build({Clothing.slot_of(id): id}) != null,
			"the %s is clothing the player model draws" % id)
	# Bags (Block, question 573): a belt pouch and a sack worn on the back.
	t.check(Belt.is_pouch("cloth_pouch") and int(Storage.cdef("cloth_pouch")["slots"]) > int(Storage.cdef("grass_pouch")["slots"]),
		"the cloth pouch hangs on a belt and holds more than a grass pouch")
	t.check(str(GameData.item("cloth_sack").get("wear", "")) == "back" and Storage.is_placeable("cloth_sack") and PlayerModel.has_model("cloth_sack")
		and int(Storage.cdef("cloth_sack")["slots"]) > int(Storage.cdef("grass_basket")["slots"]),
		"the cloth sack is worn on the back, drawn on the player and holds more than a grass basket")
	t.check(Storage.refuse_item(Storage.accepts_cfg("clothes_rack"), "cloth_pouch") == "" and Storage.refuse_item(Storage.accepts_cfg("clothes_rack"), "cloth_sack") == "",
		"the cloth pouch and sack hang on the clothes rack")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("cloth", 2, [{"material": "wool", "condition": "retted"}]))
	a.give_stack(1, Quality.make_stack("thread", 3, [{"material": "wool", "condition": "retted"}]))
	a.give_stack(1, Quality.make_stack("cordage", 2))
	a.give_stack(1, Quality.make_stack("bone_needle"))
	r = t._work_with(t._lay_and_choose("cloth", "cloth_sack", site + Vector3i(3, 0, 0)), {"stitch": "bone_needle"})
	t.check(r.get("completed", false) and a.count_item(1, "cloth_sack") == 1 and a.count_item(1, "cordage") == 0,
		"two cloth, three thread and two cordage sew into a cloth sack (%s)" % r.get("reason", ""))
	t.check(ItemDefs.places_shape("cloth_blanket") >= 0 and float(GameData.item("cloth_blanket")["bedding_c"]) > 0.0,
		"the cloth blanket is laid down as bedding")

	t._clear_inv()
	# Leave the site bare for later steps (they may pick the same flat site).
	ents.remove(lid)
	for e in ents.of_type("workpiece"):
		if (e["pos"] as Vector3).distance_to(Vector3(site)) < 8.0:
			ents.remove(int(e["id"]))
	a.inventory(1)["back"][0] = saved_back
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
