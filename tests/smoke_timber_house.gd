extends RefCounted
## Smoke checks for the timber house (Block, 2026-12-28): the framed walls,
## cut with a copper chisel, and the room that counts as a timber house (framed
## wall round it, a plank floor, a door hung on metal strap hinges). Own file,
## found by the step finder: `t` is the smoke test.


static func run(t) -> void:
	print("-- timber house (framed walls, plank floor, hinged door)")
	_data(t)
	_eaves(t)
	var site: Vector3i = t._find_flat_site(170, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the timber house")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_in_the_hands(t, a)
	_house(t, a, t.world, site)
	t._clear_inv()
	a.inventory(1)["offhand"][0] = null
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	for wall in TimberHouse.WALLS:
		t.check(GameData.recipes().has(wall), "recipe %s exists" % wall)
		t.check(ResourceLoader.exists("res://assets/textures/items/%s.png" % wall), "%s has an inventory icon" % wall)
		t.check(VoxelItems.has_model(wall), "%s has a ground model" % wall)
		var st := BlockRegistry.states_of_type(wall)
		t.check(not st.is_empty() and VoxelDefs.seals(st[0]) and VoxelDefs.carries(st[0]) and VoxelDefs.drops(st[0]) == wall,
			"%s is a sealing wall block (one for each wood) that comes back as itself" % wall)
		var cut: Dictionary = Crafting.stages(GameData.recipe(wall))[0]
		t.check(Crafting.tool_ok(cut, "copper_chisel"), "%s is cut with a copper chisel" % wall)
		t.check(not Crafting.tool_ok(cut, "incisor_chisel") and not Crafting.tool_ok(cut, "copper_knife") and not Crafting.tool_ok(cut, "chert_flake"),
			"%s can't be cut with a beaver-tooth chisel, a knife or a flake" % wall)
		t.check(Crafting.tool_word(cut) == "a copper chisel", "the craft panel asks for a copper chisel (%s)" % Crafting.tool_word(cut))
	var flagged := 0
	for sg in Crafting.stages(GameData.recipe("plank_door")):
		for alt in sg.get("alt", []):
			var hinged: bool = (alt["uses"] as Dictionary).has("copper_hinge_straps")
			t.check(hinged == (str(alt.get("flag", "")) == TimberHouse.HINGED), "a plank door is marked only when hung on strap hinges")
			if hinged:
				flagged += 1
	t.check(flagged > 0, "a plank door can be hung on strap hinges")
	t.check(ProgressGoals.GOALS.any(func(g) -> bool: return str(g[0]) == "timber_house"), "the goals list a timber house")


## A roof piece on a whole wall block draws the wall on up to its slab, as on
## a stone block: the eave strip and two gable wedges, 6 more triangles.
static func _eaves(t) -> void:
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(190, 300)
	var b := site + Vector3i(0, 4, 0)
	while (b.y & 15) == 0:
		b.y += 1
	var below := b + Vector3i(0, -1, 0)
	for y in range(b.y - 2, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var cc := Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)
	var roof := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "none"})
	var empty := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
	w.set_block(b.x, b.y, b.z, roof)
	var roof_only := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
	for wall in ["framed_wall", "log_block"]:
		w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		w.set_block(below.x, below.y, below.z, BlockRegistry.states_of_type(wall)[0])
		var wall_only := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
		w.set_block(b.x, b.y, b.z, roof)
		var both := int(ChunkMesher.build(w.snapshot_for_mesh(cc))["tris"])
		t.check(both - roof_only - wall_only + empty == 12, "a roof on a %s leaves no gap under the eave (%d extra triangles)" % [wall, both - roof_only - wall_only + empty])
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	w.set_block(below.x, below.y, below.z, VoxelDefs.AIR)


## Made in the hands: hewn beam in one, the other parts in the other.
static func _in_the_hands(t, a: GameAuthority) -> void:
	var inv := a.inventory(1)
	t._clear_inv()
	inv["hotbar"][0] = Quality.make_stack("hewn_beam", 1)
	inv["sel"] = 0
	inv["offhand"][0] = Quality.make_stack("hewn_beam", 1)
	inv["hotbar"][1] = Quality.make_stack("copper_chisel", 1)
	a.give(1, "wattle_panel", 1)
	a.give(1, "daub", 2)
	CraftChoices.remember(a, 1, "hewn_beam", "framed_wall")
	t.check(HandAssembly.match_recipe(a, 1) == "framed_wall", "two hewn beams match the framed wall (%s)" % HandAssembly.match_recipe(a, 1))
	var r := {}
	for i in 40:
		t.tick(5000)
		r = a.request_hand_work(1)
		if r.get("completed", false):
			break
		# The wattle panel and the daub are put in the other hand as each join asks.
		for part in ["wattle_panel", "daub"]:
			if inv["offhand"][0] == null and t._have(part) > 0:
				var at: String = t._addr_of(part)
				inv["offhand"][0] = Inventory.remove(inv, at, t._have(part))
				break
	t.check(r.get("completed", false) and a.count_item(1, "framed_wall") == 2,
		"worked in the hands into two framed walls (%s)" % str(r.get("why", r.get("reason", ""))))
	inv["offhand"][0] = null
	t._clear_inv()


## A room 3 x 3 inside and two high: framed walls, a plank floor, a door in the
## south wall and a plank block lid.
static func _house(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var o := site + Vector3i(0, 1, 0)
	for x in range(-2, 7):
		for z in range(-2, 7):
			for y in range(0, 6):
				w.set_block(o.x + x, o.y + y, o.z + z, VoxelDefs.AIR)
			if w.get_block(o.x + x, o.y - 1, o.z + z) == VoxelDefs.AIR:
				w.set_block(o.x + x, o.y - 1, o.z + z, BlockRegistry.states_of_type("plank_block")[0])
	var wall: int = BlockRegistry.states_of_type("framed_wall")[0]
	var lid: int = BlockRegistry.states_of_type("log_block")[0]
	var floor_s: int = BlockRegistry.states_of_type("plank_floor")[0]
	var doorway := Vector3i(2, 0, 4)
	for x in range(0, 5):
		for z in range(0, 5):
			if x == 0 or x == 4 or z == 0 or z == 4:
				for y in 2:
					if Vector3i(x, 0, z) != doorway:
						w.set_block(o.x + x, o.y + y, o.z + z, wall)
			else:
				w.set_block(o.x + x, o.y, o.z + z, floor_s)
			w.set_block(o.x + x, o.y + 2, o.z + z, lid)
	# The door goes in through the game, so it keeps the item it came from.
	var door := o + doorway
	t._clear_inv()
	var hung := Quality.make_stack("plank_door", 1)
	hung[TimberHouse.HINGED] = true
	a.inventory(1)["hotbar"][0] = hung
	a.inventory(1)["sel"] = 0
	t._stand(Vector3(door.x + 0.5, door.y, door.z + 2.5))
	t.tick(5000)
	var r := a.request_place(1, t._addr_of("plank_door"), t._top_target(door - Vector3i(0, 1, 0)))
	t.check(r.get("ok", false), "a plank door goes into the doorway (%s)" % str(r.get("reason", "")))
	var inside := Vector3(o.x + 2.5, o.y + 0.25, o.z + 2.5)
	var st := Shelters.evaluate(w, inside)
	var found: Dictionary = st.get("timber", {})
	t.check(bool(found.get("done", false)) and str(st["name"]).contains("timber house"),
		"framed walls, a plank floor and a hinged door make a timber house (%s, %s)" % [str(st["name"]), str(found)])
	# A door without strap hinges doesn't count, and the panel says what is missing.
	var data := w.get_block_data(door, Shapes.DATA_KEY)
	var kept: Dictionary = (data[0] as Dictionary).duplicate(true)
	var plain := kept.duplicate(true)
	plain.erase(TimberHouse.HINGED)
	w.set_block_data(door, Shapes.DATA_KEY, plain, a.clock.hours)
	w.set_block(o.x + 2, o.y + 2, o.z + 2, VoxelDefs.AIR)   # an edit, so the room is read again
	w.set_block(o.x + 2, o.y + 2, o.z + 2, lid)
	st = Shelters.evaluate(w, inside)
	t.check(not bool((st.get("timber", {}) as Dictionary).get("done", false)) and str(st["next"]).contains("hung on strap hinges"),
		"a lashed door is not enough, and Surroundings says so (%s)" % str(st["next"]))
	w.set_block_data(door, Shapes.DATA_KEY, kept, a.clock.hours)
	# Seen from the journal once someone has made a framed wall.
	a.update_player_position(1, inside)
	w.set_block(o.x + 2, o.y + 2, o.z + 2, VoxelDefs.AIR)
	w.set_block(o.x + 2, o.y + 2, o.z + 2, lid)
	Journal.made(a, 1, "framed_wall")
	Journal.step(a, 1)
	t.check(Journal.has(a, 1, "timber_house"), "the journal notes the timber house")
	for x in range(0, 5):
		for z in range(0, 5):
			for y in [2, 1, 0]:
				w.set_block(o.x + x, o.y + y, o.z + z, VoxelDefs.AIR)
