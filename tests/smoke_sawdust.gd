extends RefCounted
## Smoke checks for sawdust from sawing and using it as tinder (question 3531 (a)).
## Discovered automatically by tests/step_finder.gd (`static func run(t)`).


static func run(t) -> void:
	print("-- Sawdust: sawing by-product, tinder in fires, no free wood")
	t.check(not GameData.item("sawdust").is_empty(), "sawdust item exists")
	t.check(Fires.is_tinder("sawdust"), "Fires.is_tinder accepts sawdust")
	t.check(BlockTextures.icon("sawdust") != null, "sawdust has an icon")
	t.check(VoxelItems.has_model("sawdust") and VoxelItems.mesh("sawdust") != null, "sawdust has a ground voxel model")
	# Sawdust is weaker tinder than a tinder bundle of the same dryness.
	t.check(Fires.tinder_dryness("birch", "seasoned", "sawdust") < Fires.tinder_dryness("birch", "seasoned", "tinder_bundle"),
		"seasoned birch sawdust is weaker than a birch tinder bundle")
	# No free wood: 4 planks + 1 sawdust do not exceed input billet weight (or billet cannot be recovered).
	var billet_w := float(GameData.item("billet").get("weight", 0.0))
	var saw_w := float(GameData.item("sawdust").get("weight", 0.0))
	t.check(saw_w > 0.0 and saw_w < billet_w * 0.05, "sawdust weight is a small fraction of a billet")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(270, 270)
	t.check(site != Vector3i(-1, -1, -1), "found flat site for sawdust")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	# 1) Hand-sawing a billet yields 4 planks + 1 sawdust.
	t._clear_inv()
	var bil := Quality.make_stack("billet", 1, [{"material": "birch", "condition": "seasoned"}])
	a.give_stack(1, bil)
	a.give(1, "chert_flake", 1)
	var saw := Quality.make_stack("bronze_saw", 1, [{"material": "bronze", "condition": "forged"}])
	a.give_stack(1, saw)
	t._select("billet")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var pr := a.request_place(1, "", tgt)
	var wid := int(pr.get("id", -1))
	var cr := a.request_craft_choose(1, wid, "saw_planks")
	t.check(cr.get("ok", false), "saw_planks chosen (%s)" % cr.get("reason", ""))
	var r: Dictionary = t._work_with(wid, {"carve": "chert_flake", "saw": "bronze_saw"})
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	t.check(r.get("completed", false) and a.count_item(1, "plank") == 4 and a.count_item(1, "sawdust") == 1,
		"hand-sawing billet gives 4 planks and 1 sawdust (planks=%d sawdust=%d)" % [a.count_item(1, "plank"), a.count_item(1, "sawdust")])
	# 2) Lay sawdust as tinder and light a fire with a fire drill.
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	t._select("sawdust")
	var fp := a.request_place(1, "", t._top_target(site))
	var fid := int(fp.get("id", -1))
	t.check(fid > 0 and Fires.tinder_item(a.entities.get_entity(fid).get("tinder", {})) == "sawdust",
		"sawdust lays down as tinder (%s)" % fp.get("reason", ""))
	if fid > 0:
		a.give(1, "fire_drill", 1)
		t._select("fire_drill")
		var lit := false
		for _i in 60:
			t.tick(600)
			var dr := a.request_swing(1, t._fire_at(fid))
			if dr.get("lit", false) or str(a.entities.get_entity(fid).get("stage", "")) == "tinder":
				lit = true
				break
		t.check(lit, "fire lights on sawdust tinder")
		a.entities.remove(fid)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
