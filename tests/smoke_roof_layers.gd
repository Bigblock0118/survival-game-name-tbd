extends RefCounted
## Smoke checks for Block's 2026-12-18 roof answers: extra layers on a
## covered roof piece raise its insulation up to a cap and come off top first
## (question 105), and thatch tied from grass keeps less heat in than reed
## (question 106). Corners only on request (question 210) are checked in
## smoke_m5_roof_corners.gd. Own file; run from smoke_test.gd with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- roofs: extra layers and grass thatch (questions 105, 106)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	if site == Vector3i(-1, -1, -1):
		site = _open_spot(t.world)
	t.check(site != Vector3i(-1, -1, -1), "found a site for the roof layer tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	# A piece in the air above the site (nothing here settles it).
	var b := site + Vector3i(0, 3, 0)
	for y in range(site.y + 1, site.y + 5):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var piece := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	w.set_block(b.x, b.y, b.z, piece)
	var reed := _bundle("reed")
	w.set_block_data(b, Shapes.DATA_KEY, reed, a.clock.hours)
	var base := Shelters.block_insulation(w, b)
	t._stand(Vector3(b.x + 0.5, site.y + 1, b.z + 2.5))

	# Question 105: the same covering right-clicked on the top lays a layer.
	a.give(1, "thatch_bundle", 16)
	var r := a.request_place(1, t._addr_of("thatch_bundle"), t._top_target(b))
	var one := Shelters.block_insulation(w, b)
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == 1 and w.get_block(b.x, b.y, b.z) == piece and t._have("thatch_bundle") == 14,
		"thatch right-clicked on a covered thatch piece lays a second layer with 2 more bundles (%s)" % str(r.get("reason", "")))
	t.check(one > base, "the extra layer keeps more heat in (%.2f -> %.2f)" % [base, one])
	var cap := int(Roofs.layers_cfg().get("max_layers", 3))
	for i in cap + 1:
		r = a.request_place(1, t._addr_of("thatch_bundle"), t._top_target(b))
	var full := Shelters.block_insulation(w, b)
	t.check(not r.get("ok", true) and Roofs.layers_at(w, b).size() == cap, "layers stop at the cap (%d extra)" % cap)
	t.check(full > one and full <= 1.0, "a thicker roof insulates more, up to the cap (%.2f)" % full)
	a.give(1, "bark_shingles", 2)
	r = a.request_place(1, t._addr_of("bark_shingles"), t._top_target(b))
	t.check(not r.get("ok", true) and Roofs.layers_at(w, b).size() == cap, "a different covering can't be laid as a layer on thatch")

	# A swing takes the top layer off first, then the covering itself.
	var before: int = t._have("thatch_bundle")
	t.tick(5000)
	r = Roofs.take_down(a, 1, Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2))
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == cap - 1 and w.get_block(b.x, b.y, b.z) == piece
		and t._have("thatch_bundle") == before + 2, "a swing takes the top layer off and gives its bundles back")
	var drops := Roofs.coverings_at(w, b)
	t.check(drops.size() == cap, "a piece that falls drops its covering and every layer (%d stacks)" % drops.size())

	# A 2-bundle layer with only one matching inventory space: one bundle
	# returns to that stack, the other must appear on the ground.
	var stored: Dictionary = Roofs.layers_at(w, b).back()
	var inv := a.inventory(1)
	for addr in Inventory.addresses(inv):
		if Inventory.area_of(addr) in GroundSpots.PULL_AREAS:
			Inventory._put(inv, addr, Quality.make_stack("bone", Inventory.stack_limit("bone")))
	var nearly_full := stored.duplicate(true)
	nearly_full["count"] = Inventory.stack_limit("thatch_bundle") - 1
	inv["hotbar"][0] = nearly_full
	t.tick(5000)
	r = Roofs.take_down(a, 1, Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2))
	var overflow := a.entities.get_entity(int(r.get("item_entity", -1)))
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == cap - 2 and int(inv["hotbar"][0]["count"]) == Inventory.stack_limit("thatch_bundle")
		and overflow.get("item", "") == "thatch_bundle" and int(overflow.get("count", 0)) == 1,
		"taking off a two-bundle roof layer with room for one drops the second without losing it")
	if not overflow.is_empty():
		a.entities.remove(int(overflow["id"]))
	t._clear_inv()

	# Question 106: grass thatch keeps less heat in than reed.
	w.set_block_data(b, Roofs.LAYERS_KEY, null, a.clock.hours)
	w.set_block_data(b, Shapes.DATA_KEY, reed, a.clock.hours)
	var reed_ins := Shelters.block_insulation(w, b)
	w.set_block_data(b, Shapes.DATA_KEY, _bundle("grass"), a.clock.hours)
	var grass_ins := Shelters.block_insulation(w, b)
	t.check(is_equal_approx(reed_ins, base) and grass_ins < reed_ins and Roofs.material_mult(_bundle("grass"), "wear_mult") > 1.0,
		"grass thatch insulates less than reed (%.2f < %.2f) and is marked to wear out sooner" % [grass_ins, reed_ins])
	t.check(is_equal_approx(Roofs.material_mult({"item": "thatch_bundle", "count": 2}, "insulation_mult"), 1.0),
		"a bundle with no recorded material counts as reed (its default)")

	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _bundle(material: String) -> Dictionary:
	return {"item": "thatch_bundle", "count": 2, "q": 50.0,
		"state": {"parts": [{"role": "weave", "material": material, "condition": "fresh"}]}}


## Any dry ground with open air above (the piece goes up in the air, so the
## site needn't be flat).
static func _open_spot(w: VoxelWorld) -> Vector3i:
	for z in range(440, 520, 3):
		for x in range(200, 280, 3):
			var y := w.surface_block_y(x, z)
			if w.get_block(x, y + 1, z) == VoxelDefs.AIR and w.get_block(x, y + 4, z) == VoxelDefs.AIR:
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)
