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
	var saved_frozen := a.survival_frozen
	var saved_hours := a.clock.hours
	var saved_swing := int(a.players[1].get("last_swing", -100000))
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	# 1) Hand-sawing a seasoned birch billet yields 4 planks + 1 seasoned birch sawdust.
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
	# 2) Sparks and TorchLighting both apply sawdust's lower dryness multiplier.
	var sd_st := _find_stack(a.inventory(1), "sawdust")
	var tb_st := Quality.make_stack("tinder_bundle", 1, [{"material": "birch", "condition": "seasoned"}])
	t.check(TorchLighting._dryness(sd_st) < TorchLighting._dryness(tb_st),
		"TorchLighting applies sawdust weaker-tinder dryness (%.1f < %.1f)" % [TorchLighting._dryness(sd_st), TorchLighting._dryness(tb_st)])
	a.give_stack(1, Quality.make_stack("chert_flake", 1, [{"material": "flint", "condition": "sound"}]))
	var saw_fire := {"tinder": {"material": "birch", "condition": "seasoned", "item": "sawdust"}}
	var bdl_fire := {"tinder": {"material": "birch", "condition": "seasoned", "item": "tinder_bundle"}}
	var saw_ref := Sparks.refusal(a, 1, saw_fire, "pyrite")
	var bdl_ref := Sparks.refusal(a, 1, bdl_fire, "pyrite")
	t.check(saw_ref != "" and bdl_ref == "",
		"Sparks.refusal refuses birch sawdust (72 < 90) while accepting a birch tinder bundle (90) [saw='%s' bdl='%s']" % [saw_ref, bdl_ref])
	# 3) Lay seasoned birch sawdust as tinder and light a fire with a fire drill (must reach Fires.BURNING).
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	t._select("sawdust")
	var fp := a.request_place(1, "", t._top_target(site))
	var fid := int(fp.get("id", -1))
	t.check(fid > 0 and Fires.tinder_item(a.entities.get_entity(fid).get("tinder", {})) == "sawdust",
		"sawdust lays down as tinder (%s)" % fp.get("reason", ""))
	if fid > 0:
		t.check(str(a.entities.get_entity(fid).get("stage", "")) == "laid",
			"sawdust fire starts in laid stage before drilling")
		a.give(1, "fire_drill", 1)
		t._select("fire_drill")
		var lit := false
		for _i in 60:
			a.players[1]["last_swing"] = -100000
			var dr := a.request_swing(1, t._fire_at(fid))
			if dr.get("lit", false):
				lit = str(a.entities.get_entity(fid).get("stage", "")) in Fires.BURNING
				break
		t.check(lit and str(a.entities.get_entity(fid).get("stage", "")) in Fires.BURNING,
			"fire drill lights sawdust into burning stage (%s)" % str(a.entities.get_entity(fid).get("stage", "")))
		a.entities.remove(fid)
	# 4) Hand-sawing a green oak billet yields green oak sawdust, refused as tinder.
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	var gbil := Quality.make_stack("billet", 1, [{"material": "oak", "condition": "green"}])
	a.give_stack(1, gbil)
	a.give(1, "chert_flake", 1)
	a.give_stack(1, Quality.make_stack("bronze_saw", 1, [{"material": "bronze", "condition": "forged"}]))
	t._select("billet")
	var gtgt: Dictionary = t._top_target(site)
	gtgt["lay"] = true
	var gpr := a.request_place(1, "", gtgt)
	var gwid := int(gpr.get("id", -1))
	a.request_craft_choose(1, gwid, "saw_planks")
	var gr: Dictionary = t._work_with(gwid, {"carve": "chert_flake", "saw": "bronze_saw"})
	if not t.entities.get_entity(gwid).is_empty():
		t.entities.remove(gwid)
	var gsd := _find_stack(a.inventory(1), "sawdust")
	var gparts: Array = ((gsd.get("state", {}) as Dictionary).get("parts", []))
	var gmat := str((gparts[0] as Dictionary).get("material", "")) if not gparts.is_empty() else ""
	var gcond := str((gparts[0] as Dictionary).get("condition", "")) if not gparts.is_empty() else ""
	t.check(gr.get("completed", false) and gmat == "oak" and gcond == "green",
		"hand-sawing green oak billet gives green oak sawdust (got %s/%s)" % [gmat, gcond])
	t.check(Fires.tinder_dryness("oak", "green", "sawdust") <= 0.0, "green oak sawdust has 0 dryness")
	t._select("sawdust")
	var gfp := a.request_place(1, "", t._top_target(site))
	var gfid := int(gfp.get("id", -1))
	if gfid > 0:
		a.give(1, "fire_drill", 1)
		t._select("fire_drill")
		a.players[1]["last_swing"] = -100000
		var gdr := a.request_swing(1, t._fire_at(gfid))
		t.check(not gdr.get("ok", false) and str(a.entities.get_entity(gfid).get("stage", "")) == "laid",
			"green oak sawdust is refused as tinder when lighting (%s)" % str(gdr.get("reason", "")))
		a.entities.remove(gfid)
	else:
		t.check(not gfp.get("ok", false), "green oak sawdust refused as tinder (%s)" % str(gfp.get("reason", "")))
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.clock.hours = saved_hours
	a.players[1]["last_swing"] = saved_swing
	a.survival_frozen = saved_frozen


static func _find_stack(inv: Dictionary, item_id: String) -> Dictionary:
	for pair in Inventory.stacks(inv):
		if str(pair[1]["item"]) == item_id:
			return pair[1]
	return {}
