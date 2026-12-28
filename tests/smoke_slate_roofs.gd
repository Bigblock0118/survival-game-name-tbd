extends RefCounted
## Smoke checks for slate roofs (Block, 2026-12-28, questions 100701 (a) and
## 100702 (a); docs/roadmap/slate-roofs.md): roofing slates split four to a
## slab with no other item, laid on the roof system like any covering, no
## heavier on the frame than thatch, fireproof, and keeping less heat in.
## Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- slate roofs (questions 100701, 100702)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world

	# Question 100701 (a): one slab splits into four slates, nothing else needed.
	var rec := GameData.recipe("roofing_slate")
	t.check(str(rec.get("input", "")) == "slate_slab" and str(rec.get("output", "")) == "roofing_slate" and int(rec.get("count", 0)) == 4,
		"a slate slab splits into four roofing slates")
	var uses := false
	for st in rec.get("stages", []):
		if (st as Dictionary).has("uses"):
			uses = true
	t.check(not uses, "splitting roofing slates needs no other item")

	# The covering, its roof piece and ridge cap.
	var cover := Roofs.cover_of("roofing_slate")
	t.check(str(cover.get("roof", "")) == "slate" and int(cover.get("per_block", 0)) == 4 and Roofs.is_cover_item("roofing_slate"),
		"roofing slate is a roof covering, four to a block")
	var roof := BlockRegistry.state_of("slate_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	var cap := BlockRegistry.state_of("slate_cap", {"axis": "x", "level": "low"})
	t.check(roof > 0 and cap > 0 and Roofs.is_roof_state(roof) and Roofs.is_roof_state(cap), "slate roof pieces and ridge caps are roof states")
	t.check(str(BlockRegistry.tables()["drops"][roof]) == "roofing_slate" and str(BlockRegistry.tables()["drops"][cap]) == "roofing_slate",
		"a slate roof piece and cap give roofing slates back")

	# Slate does not burn (a fire spreading over roofs leaves it alone).
	t.check(FireSpread.block_def(roof).is_empty() and FireSpread.block_def(cap).is_empty(), "slate roofs do not burn")
	t.check(not FireSpread.block_def(BlockRegistry.state_of("bark_roof", {"facing": "north"})).is_empty(), "bark roofs still burn")

	# A piece in the air: covered, keeps less heat in than thatch, takes layers, comes off as slates.
	var site: Vector3i = t._open_spot() if t.has_method("_open_spot") else _open_spot(w)
	t.check(site != Vector3i(-1, -1, -1), "found a site for the slate roof test")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var b := site + Vector3i(0, 3, 0)
	for y in range(site.y + 1, site.y + 5):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var stack := {"item": "roofing_slate", "count": 4, "q": 50.0,
		"state": {"parts": [{"role": "percussor", "material": "slate", "condition": "sound"}]}}
	w.set_block(b.x, b.y, b.z, roof)
	w.set_block_data(b, Shapes.DATA_KEY, stack, a.clock.hours)
	var slate_ins := Shelters.block_insulation(w, b)
	var thatch := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	w.set_block(b.x, b.y, b.z, thatch)
	w.set_block_data(b, Shapes.DATA_KEY, {"item": "thatch_bundle", "count": 2, "q": 50.0,
		"state": {"parts": [{"role": "weave", "material": "reed", "condition": "fresh"}]}}, a.clock.hours)
	var thatch_ins := Shelters.block_insulation(w, b)
	t.check(slate_ins > 0.0 and slate_ins < thatch_ins, "slate keeps less heat in than reed thatch (%.2f < %.2f)" % [slate_ins, thatch_ins])

	w.set_block(b.x, b.y, b.z, roof)
	w.set_block_data(b, Shapes.DATA_KEY, stack, a.clock.hours)
	t._stand(Vector3(b.x + 0.5, site.y + 1, b.z + 2.5))
	a.give(1, "roofing_slate", 12)
	var r := a.request_place(1, t._addr_of("roofing_slate"), t._top_target(b))
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == 1 and w.get_block(b.x, b.y, b.z) == roof and t._have("roofing_slate") == 8,
		"four slates right-clicked on a slate piece lay a second layer (%s)" % str(r.get("reason", "")))
	t.check(Shelters.block_insulation(w, b) > slate_ins, "the extra layer keeps more heat in")
	var before: int = t._have("roofing_slate")
	t.tick(5000)
	r = Roofs.take_down(a, 1, Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2))
	t.check(r.get("ok", false) and Roofs.layers_at(w, b).size() == 0 and t._have("roofing_slate") == before + 4,
		"a swing takes the top layer off and gives its slates back")

	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _open_spot(w: VoxelWorld) -> Vector3i:
	for z in range(440, 520, 3):
		for x in range(200, 280, 3):
			var y := w.surface_block_y(x, z)
			if w.get_block(x, y + 1, z) == VoxelDefs.AIR and w.get_block(x, y + 4, z) == VoxelDefs.AIR:
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)
