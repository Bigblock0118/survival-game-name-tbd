extends RefCounted
## Smoke checks for the M6 playtest bug fixes (icons, log hitbox, animal
## speed, co-op menu, hunger, chert, improvised strikes, F6 categories). Kept
## in their own file so parallel branches don't collide at the end of
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M6 playtest fixes")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the playtest-fix tests")

	# Icons: the texture is kept, so a slot's draw never points at a freed one.
	var i1 := BlockTextures.icon("acorns")
	t.check(i1 != null and is_same(i1, BlockTextures.icon("acorns")), "item icons are loaded once and kept (they drew as white squares)")

	# Fallen logs are hit along their trunk, not across their whole bounding square.
	var base := Vector3(site.x + 0.5, site.y + 1.5, site.z + 0.5)
	var lg := {"type": "log", "species": "oak", "condition": "green", "pos": base,
		"dir": Vector3(1, 0, 1).normalized(), "length": 8.0, "radius": 0.3}
	var down := Vector3.DOWN
	var on_trunk := base + Vector3(2, 0, 2) + Vector3(0, 3, 0)
	var off_trunk := base + Vector3(5, 0, 0.5) + Vector3(0, 3, 0)   # inside the square, metres off the trunk
	t.check(TreeLogic.log_aabb(lg).has_point(off_trunk + Vector3(0, -3, 0)), "(the old box does cover the off-trunk point)")
	t.check(TreeLogic.log_ray_hit(lg, on_trunk, down) != null and TreeLogic.log_ray_hit(lg, off_trunk, down) == null,
		"a ray hits a diagonal log on its trunk and misses beside it")
	var end_on = TreeLogic.log_ray_hit(lg, base + Vector3(-2, 0, -2), Vector3(1, 0, 1).normalized())
	t.check(end_on != null and (end_on as Vector3).distance_to(base) < 0.05, "a ray along the log meets its cut end")
	var lid := ents.add(lg)
	var hit := ents.raycast(off_trunk, down, 6.0)
	t.check(hit.get("id", -1) != lid, "aiming beside a fallen log no longer targets it")
	hit = ents.raycast(on_trunk, down, 6.0)
	t.check(hit.get("id", -1) == lid, "aiming at its trunk does")
	t.check(TreeLogic.log_closest(lg, base + Vector3(10, 0, 0)).distance_to(base + Vector3(10, 0, 0)) > 3.0,
		"reach is measured to the trunk, not the bounding square")
	ents.remove(lid)

	# Animals: a sprinting player can keep up with fleeing deer, and outrun a boar.
	for sp in ["red_deer", "roe_deer", "boar", "hare", "fox", "wolf"]:
		var run := float(Animals.spec(sp)["run"])
		t.check(run <= 7.5 and run >= Player.WALK, "%s runs at %s m/s, near a sprint (%s), not far past it" % [sp, run, Player.SPRINT])
	t.check(float(Animals.spec("boar")["run"]) < Player.SPRINT, "a sprinting player can get clear of a charging boar")

	# The co-op menu opens in the middle of the screen.
	var cp := CoopPanel.new()
	t.root.add_child(cp)
	var ns := NetSession.new()
	cp.setup(ns, {})
	cp.open()
	# (Headless text has no real metrics, so check the placement rule rather
	# than on-screen bounds.)
	var vs := cp.get_viewport_rect().size
	t.check(cp.position == ((vs - cp.size) * 0.5).round(), "the co-op menu is centred on screen (at %s, %s on %s)" % [cp.position, cp.size, vs])
	cp.queue_free()
	ns.free()

	# Hunger: an idle game day no longer empties you.
	var nu: Dictionary = GameData.survival_cfg("nutrition")
	t.check(float(nu["burn_per_hour"]) * 24.0 < 1500.0, "resting burns under 1500 kcal a game day (%d)" % int(float(nu["burn_per_hour"]) * 24.0))

	# Chert: some cobbles on stream and river banks are chert nodules.
	var bank_chert := 0
	for e in ents.entities.values():
		if e["type"] == "item" and str(e.get("item", "")) == "chert_nodule":
			var p: Vector3 = e["pos"]
			var wi: int = int(p.x) + int(p.z) * t.world.size_blocks.x
			if wi >= 0 and wi < t.world.water_dist.size() and t.world.water_dist[wi] <= 6:
				bank_chert += 1
	t.check(bank_chert >= 20, "chert nodules lie among the cobbles on stream and river banks (%d)" % bank_chert)

	# Any held item, or bare hands, hurts an animal; hunting tools hurt more.
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at)
	a.clock.hours = 48.0 + 12.0
	var hd := Hunting.damage(ToolDefs.HAND, "strike", -1.0)
	var hs := Hunting.damage("hammerstone", "strike", 50.0)
	var ax := Hunting.damage("hafted_stone_axe", "strike", 50.0)
	var cl := Hunting.damage("club", "strike", 50.0)
	var sp := Hunting.damage("stone_tipped_spear", "strike", 50.0)
	t.check(hd > 0.0 and hs > hd and ax > hs and sp > ax, "bare hands < hammerstone < axe < spear (%.1f, %.1f, %.1f, %.1f; club %.1f)" % [hd, hs, ax, sp, cl])
	for tool in [ToolDefs.HAND, "hammerstone"]:
		t._hold(tool)
		var hare := Animals.make("hare", at + Vector3(1.0, 0, 0))
		var hid := ents.add(hare)
		var hp0 := float(hare["hp"])
		t.tick(5000)
		var r: Dictionary = a.request_swing(1, {"kind": "entity", "id": hid})
		var e2 := ents.get_entity(hid)
		t.check(r.get("hit", false) and (e2.is_empty() or float(e2["hp"]) < hp0), "a strike with %s hurts a hare" % ("bare hands" if tool == ToolDefs.HAND else tool))
		if not e2.is_empty():
			ents.remove(hid)
		elif r.has("carcass"):
			ents.remove(int(r["carcass"]))

	# F6: items sorted into groups, searchable, and a building kit.
	var groups_ok := true
	for id in GameData.items():
		if not ItemCategories.ORDER.has(ItemCategories.of(id)):
			groups_ok = false
	t.check(groups_ok, "every item falls in one of the F6 groups")
	var building := ItemCategories.filter("Building", "")
	t.check(building.has("hewn_beam") and building.has("wattle_panel") and building.has("thatch_bundle") and building.has("plank_door"),
		"the Building group lists beams, panels, thatch and doors")
	t.check(ItemCategories.of("club") == "Hunting and traps" and ItemCategories.of("stone_hand_axe") == "Tools" and ItemCategories.of("acorns") == "Food",
		"clubs are hunting gear, hand axes tools, acorns food")
	t.check(ItemCategories.filter(ItemCategories.ALL, "BEAM").has("hewn_beam") and not ItemCategories.filter(ItemCategories.ALL, "beam").has("acorns"),
		"the F6 search matches names and ids, any case")
	var kit: Array = GameData.test_kit().get("building", [])
	var kit_ok := kit.size() >= 10
	for e in kit:
		kit_ok = kit_ok and ItemCategories.of(str(e[0])) in ["Building", "Blocks and soil"]
	t.check(kit_ok, "the F6 building kit holds %d kinds of building piece" % kit.size())
	var sp_panel := SpawnPanel.new()
	sp_panel.setup(a)
	t.check(sp_panel._item_ids.size() == GameData.items().size(), "the F6 item list starts with every item")
	sp_panel._cat.selected = ItemCategories.ORDER.find("Building") + 1
	sp_panel._refill_items()
	t.check(sp_panel._item_ids == building, "choosing Building narrows the list to building pieces")
	sp_panel._search.text = "zzzz no such item"
	sp_panel._refill_items()
	t.check(sp_panel._item_ids.is_empty() and sp_panel._item.disabled, "a search with no match shows an empty, disabled list")
	sp_panel.free()
