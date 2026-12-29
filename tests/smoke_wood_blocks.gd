extends RefCounted
## Smoke checks for wooden building blocks taking their tree's look (Block,
## 2026-12-28: "all wood building materials should have color and texture to
## match the tree they come from"): the log, rough log, plank, floor and stair
## blocks have one state per wood, a placed piece takes the wood of the stack
## it was made from, keeps it when taken down, and the mesh table gives each
## wood its own tint (and the tree's own bark on a rough log's side). Own file,
## found by the step finder: `t` is the smoke test.

const TYPES := ["log_block", "rough_log_block", "plank_block", "plank_floor", "wooden_stairs", "framed_wall", "framed_braced_wall", "framed_plank_wall"]


static func _woods() -> Array[String]:
	var out: Array[String] = []
	var mats := GameData.materials()
	for id in mats:
		if str((mats[id] as Dictionary).get("category", "")) == "wood":
			out.append(str(id))
	return out


static func run(t) -> void:
	print("-- wood blocks (one look per wood)")
	_states(t)
	_tints(t)
	var site: Vector3i = t._find_flat_site(160, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the wood blocks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_placing(t, a, w, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _states(t) -> void:
	var woods := _woods()
	t.check(woods.size() >= 17, "the game has its woods (%d)" % woods.size())
	for tn in TYPES:
		var sts := BlockRegistry.states_of_type(tn)
		var seen := {}
		for s in sts:
			seen[BlockRegistry.property(s, "wood")] = true
		var missing := []
		for wd in woods:
			if not seen.has(wd):
				missing.append(wd)
		t.check(missing.is_empty() and seen.has("plain"), "%s has a state for every wood and a plain one (missing %s)" % [tn, str(missing)])
		t.check(BlockRegistry.property(BlockRegistry.state_of(tn), "wood") == "plain", "%s's first state is the plain one" % tn)
	# A world saved before the property named the type alone.
	for tn in TYPES:
		var s := BlockRegistry.id_of_saved(tn)
		t.check(s >= 0 and BlockRegistry.type_name(s) == tn and BlockRegistry.property(s, "wood") == "plain", "an old save's %s is its plain state" % tn)
	var oak := BlockRegistry.state_of("wooden_stairs", {"facing": "east", "wood": "oak"})
	t.check(BlockRegistry.property(oak, "facing") == "east" and BlockRegistry.property(oak, "wood") == "oak", "stairs have a facing and a wood")
	var birch := Shapes.with_wood(oak, "birch")
	t.check(BlockRegistry.property(birch, "facing") == "east" and BlockRegistry.property(birch, "wood") == "birch", "making a state another wood keeps its facing")
	t.check(Shapes.with_wood(oak, "") == oak and Shapes.with_wood(oak, "not_a_wood") == oak, "no wood, or a wood with no look, leaves the state as it is")
	var door := BlockRegistry.state_of("plank_door")
	t.check(Shapes.with_wood(door, "birch") == door, "a block type with no wood property is left as it is")


static func _tints(t) -> void:
	var tex := BlockTextures.mesh_table()
	var S := BlockTextures.STRIDE
	var T := BlockTextures.TINT_AT
	for tn in TYPES:
		var plain := BlockRegistry.state_of(tn)
		t.check(tex[plain * S + T] == 0 and tex[plain * S + T + 1] == 0 and tex[plain * S + T + 2] == 0, "%s's plain state has no tint" % tn)
		var tints := {}
		var all_tinted := true
		for wd in _woods():
			var s := Shapes.with_wood(plain, wd)
			var side: int = tex[s * S + T + 1]
			all_tinted = all_tinted and side != 0 and tex[s * S + 3] > 0 and tex[s * S + T] != 0 and tex[s * S + T + 2] != 0
			tints[side * 100000 + tex[s * S + 2]] = true   # its tint and its side picture
		t.check(all_tinted, "every wood's %s is drawn with its picture and a tint" % tn)
		if tn != "rough_log_block":
			t.check(tints.size() >= 14, "%s: the woods are tinted differently (%d looks)" % [tn, tints.size()])
	var p_birch := Shapes.with_wood(BlockRegistry.state_of("plank_block"), "birch")
	var p_oak := Shapes.with_wood(BlockRegistry.state_of("plank_block"), "oak")
	t.check(tex[p_birch * S + T + 1] != tex[p_oak * S + T + 1], "a birch plank block is not oak's colour")
	var br: int = (tex[p_birch * S + T + 1] >> 8) & 255
	var bo: int = (tex[p_oak * S + T + 1] >> 8) & 255
	t.check(br > bo, "birch is paler than oak (green %d against %d)" % [br, bo])
	var r_oak := Shapes.with_wood(BlockRegistry.state_of("rough_log_block"), "oak")
	var r_haz := Shapes.with_wood(BlockRegistry.state_of("rough_log_block"), "hazel")
	var r_plain := BlockRegistry.state_of("rough_log_block")
	t.check(tex[r_oak * S + 2] != tex[r_plain * S + 2] and tex[r_oak * S + 2] != tex[r_haz * S + 2], "an oak rough log's side is the oak's own bark picture")
	t.check(tex[r_oak * S + T + 1] == (0xFFFFFF | (1 << 24)), "the bark is drawn untinted")
	# A framed wall's frame is its wood's own picture (the daub stays): every wood a different one.
	var f_oak := Shapes.with_wood(BlockRegistry.state_of("framed_wall"), "oak")
	var f_birch := Shapes.with_wood(BlockRegistry.state_of("framed_wall"), "birch")
	t.check(tex[f_oak * S + 2] != tex[f_birch * S + 2] and tex[f_birch * S + 3] == 2, "a birch framed wall has its own two side pictures, not oak's")
	# The mesher turns a tint into the vertex colour.
	var shade := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
	var col: Color = ChunkMesher._col(PackedColorArray([Color.WHITE]), PackedInt32Array([0]), shade, tex, p_birch, 0, 1.0)
	t.check(col.g < 1.0 and col.r >= col.g and col.g >= col.b and col.r > 0.0, "a birch plank face's vertex colour is warm and below white (%s)" % str(col))


static func _stand_state(w: VoxelWorld, b: Vector3i) -> int:
	return w.get_block(b.x, b.y, b.z)


static func _placing(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var b := site + Vector3i(0, 1, 0)
	for y in range(b.y, b.y + 4):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	t.tick(5000)
	# A plank block made of birch goes down as birch, and comes back as birch.
	var st := Quality.make_stack("plank_block", 2)
	((st["state"] as Dictionary)["parts"][0] as Dictionary)["material"] = "birch"
	var inv := a.inventory(1)
	inv["hotbar"][0] = st
	inv["sel"] = 0
	var r := a.request_place(1, "hotbar:0", t._top_target(b - Vector3i(0, 1, 0)))
	var s := _stand_state(w, b)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "plank_block" and BlockRegistry.property(s, "wood") == "birch",
		"a plank block of birch goes down as birch (%s, %s)" % [BlockRegistry.state_name(s), str(r.get("reason", ""))])
	t.tick(5000)
	r = Shapes.take_down(a, 1, b * 2)
	var back = Inventory.get_slot(inv, "hotbar:0")
	var back_wood := Shapes.wood_of(back)
	t.check(r.get("ok", false) and w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR and back_wood == "birch",
		"taken down it comes back as birch (%s)" % back_wood)
	t.tick(5000)
	# Stairs keep their facing as well as their wood.
	var sst := Quality.make_stack("wooden_stairs", 1)
	((sst["state"] as Dictionary)["parts"][0] as Dictionary)["material"] = "pine"
	inv["hotbar"][0] = sst
	r = a.request_place(1, "hotbar:0", t._top_target(b - Vector3i(0, 1, 0)))
	s = _stand_state(w, b)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "wooden_stairs" and BlockRegistry.property(s, "wood") == "pine" and BlockRegistry.property(s, "facing") != "",
		"pine stairs go down as pine with a facing (%s)" % BlockRegistry.state_name(s))
	t.tick(5000)
	Shapes.take_down(a, 1, b * 2)
	t.tick(5000)
	# A stack with no wood part stays plain.
	inv["hotbar"][0] = {"item": "plank_block", "count": 1}
	r = a.request_place(1, "hotbar:0", t._top_target(b - Vector3i(0, 1, 0)))
	s = _stand_state(w, b)
	t.check(r.get("ok", false) and BlockRegistry.property(s, "wood") == "plain", "a plank block with no wood recorded goes down plain (%s)" % BlockRegistry.state_name(s))
	t.tick(5000)
	Shapes.take_down(a, 1, b * 2)
	t._clear_inv()
