extends RefCounted
## Smoke checks for lime and its uses (asked for by Block, 2026-12-22,
## questions 2032 and 2033): quicklime slaked in water to lime putty, putty
## thinned to limewash, lime mortar and plaster, plaster sealing a daubed
## wall and limewash whitening it, a limewashed room keeping food cleaner,
## bricks laid in lime mortar as brick wall (question 2031),
## and hides dehaired both ways (soaked in limewater, or pasted and rolled).
## Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Lime: slaking, plaster, limewash, dehairing (Block, 2026-12-22)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the lime checks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	_items(t)
	_slake(t, a)
	_walls(t, a, site)
	_bricks(t, a, site)
	_cell_walls(t, a, site)
	_room(t, a, site)
	t._stand(at + Vector3(0, 0, -1.0))
	_soak(t, a, at)
	_paste(t, a, at)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _items(t) -> void:
	for item in ["quicklime", "lime_putty", "lime_mortar", "lime_plaster", "limewash"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null, "%s exists with an icon" % item)
	for rid in ["lime_mortar", "lime_plaster"]:
		t.check(GameData.recipe(rid).get("input", "") == "lime_putty", "%s is made from lime putty" % rid)
	for ty in ["plastered_wall", "limewashed_wall", "plastered_log_wall", "limewashed_log_wall"]:
		t.check(BlockRegistry.state_of(ty, {"facing": "north"}) > 0, "block %s exists" % ty)
	t.check(Liquids.kind({"item": "log_trough", "water_l": 1.0, "liquid": Liming.LIQUID}) == Liming.LIQUID
		and Liming.dehaired("red_deer_hide_scraped") == "red_deer_hide_bare", "limewater is a liquid, and a scraped hide has its dehaired form")


static func _water() -> Dictionary:
	var water := Quality.make_stack("bark_container")
	water["water_l"] = 1.0
	return water


static func _slake(t, a: GameAuthority) -> void:
	t._clear_inv()
	a.give_stack(1, _water())
	a.give(1, "quicklime", 1)
	t._select("quicklime")
	t.check(Paint.wants_mix(a, 1, "quicklime", {}), "quicklime right-clicked with water carried slakes")
	var r := a.request_place(1, "", {})
	t.check(r.get("action", "") == "mix_water" and a.count_item(1, "lime_putty") == 1 and a.count_item(1, "quicklime") == 0,
		"quicklime dropped in water slakes into lime putty (%s)" % str(r.get("reason", "")))
	t._select("lime_putty")
	r = a.request_place(1, "", {})
	t.check(r.get("action", "") == "mix_water" and a.count_item(1, "limewash") == 4 and a.count_item(1, "lime_putty") == 0,
		"one lime putty stirred into more water makes 4 brushfuls of limewash (%s)" % str(r.get("reason", "")))
	t._clear_inv()


static func _walls(t, a: GameAuthority, site: Vector3i) -> void:
	var w := a.world
	var b := site + Vector3i(3, 1, 1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	w.set_block(b.x, b.y, b.z, BlockRegistry.state_of("daubed_wall", {"facing": "north"}))
	var face: Dictionary = t._side_target(b, Vector3i(0, 0, 1))
	a.give(1, "lime_plaster", 2)
	t.check(WallFinishes.wants(a, "lime_plaster", face), "lime plaster aimed at daubed wattle wants to finish it")
	var r := a.request_place(1, t._addr_of("lime_plaster"), face)
	var s := w.get_block(b.x, b.y, b.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "plastered_wall" and t._have("lime_plaster") == 0,
		"two lime plaster seal daubed wattle as a plastered wall (%s)" % str(r.get("reason", "")))
	t.check(VoxelDefs.insulation(s) >= VoxelDefs.insulation(BlockRegistry.state_of("daubed_wall", {"facing": "north"})),
		"plaster keeps at least as much heat in as daub")
	a.give(1, "limewash", 1)
	r = a.request_place(1, t._addr_of("limewash"), face)
	s = w.get_block(b.x, b.y, b.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "limewashed_wall" and LimeWash.is_washed(s),
		"a brushful of limewash whitens the plastered wall (%s)" % str(r.get("reason", "")))
	w.set_block(b.x, b.y, b.z, BlockRegistry.state_of("clay_packed_log_wall", {"facing": "north"}))
	a.give(1, "lime_plaster", 1)
	r = a.request_place(1, t._addr_of("lime_plaster"), face)
	t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(b.x, b.y, b.z)) == "plastered_log_wall",
		"lime plaster over a clay-packed log wall plasters it (%s)" % str(r.get("reason", "")))
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()


## Fireclay bricks laid in lime mortar (C, fitted): a brick wall that stands,
## breaks like stone into loose bricks, and takes limewash.
static func _bricks(t, a: GameAuthority, site: Vector3i) -> void:
	var w := a.world
	t._clear_inv()
	var b := site + Vector3i(5, 1, 1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	t.check(DryStone.fits("fireclay_brick") and DryStone.mortar_of("fireclay_brick") == "lime_mortar"
		and DryStone.mode_text("fireclay_brick", true).contains("lime mortar"), "fitted, a fireclay brick is laid in lime mortar")
	a.give(1, "fireclay_brick", 3)
	var ground := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 - 1, b.z * 2), "normal": Vector3i(0, 1, 0), "fitted": true}
	t.tick(5000)
	var r := a.request_place(1, t._addr_of("fireclay_brick"), ground)
	var c := Vector3i(b.x * 2, b.y * 2, b.z * 2)
	t.check(not r.get("ok", false) and w.get_micro(c.x, c.y, c.z) == VoxelDefs.AIR and t._have("fireclay_brick") == 3,
		"no brick is laid without lime mortar")
	a.give(1, "lime_mortar", 2)
	t.tick(5000)
	r = a.request_place(1, t._addr_of("fireclay_brick"), ground)
	var bw := BlockRegistry.state_of("brick_wall")
	t.check(r.get("ok", false) and w.get_micro(c.x, c.y, c.z) == bw and t._have("fireclay_brick") == 2 and t._have("lime_mortar") == 1,
		"a brick and a lime mortar lay a cell of brick wall (%s)" % str(r.get("reason", "")))
	t.tick(5000)
	r = a.request_place(1, t._addr_of("fireclay_brick"), {"kind": "voxel", "micro": c, "normal": Vector3i(0, 1, 0), "fitted": true})
	a.settle_all()
	t.check(r.get("ok", false) and w.get_micro(c.x, c.y + 1, c.z) == bw and w.get_micro(c.x, c.y, c.z) == bw and not VoxelDefs.falls(bw),
		"bricks go up in courses and stand")
	t.check(VoxelDefs.harvest_class(bw) == VoxelDefs.harvest_class(BlockRegistry.state_of("limestone"))
		and VoxelDefs.cell_yield(VoxelDefs.breaks_to(bw)) == "fireclay_brick" and VoxelDefs.insulation(bw) > VoxelDefs.insulation(BlockRegistry.state_of("dry_stone_granite")),
		"a brick wall breaks like stone into loose bricks that give the bricks back, and keeps more heat in than dry stone")
	t.tick(5000)
	r = a.request_place(1, t._addr_of("fireclay_brick"), {"kind": "voxel", "micro": c + Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)})
	t.check(BlockRegistry.type_name(w.get_micro(c.x, c.y + 2, c.z)) != "brick_wall", "not fitted, a brick isn't laid as wall")
	a.give(1, "limewash", 1)
	var face := {"kind": "voxel", "micro": c, "normal": Vector3i(0, 0, 1)}
	t.check(WallFinishes.wants(a, "limewash", face), "limewash aimed at a brick cell wants to whiten it")
	r = a.request_place(1, t._addr_of("limewash"), face)
	t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_micro(c.x, c.y, c.z)) == "limewashed_brick_wall" and LimeWash.is_washed(w.get_micro(c.x, c.y, c.z)),
		"limewash whitens a cell of brick wall (%s)" % str(r.get("reason", "")))
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._clear_inv()


## Q2036: the same brushful works on cob and every clay-packed stone,
## retaining their physical properties and the underlying material when dug.
static func _cell_walls(t, a: GameAuthority, site: Vector3i) -> void:
	var w := a.world
	var b := site + Vector3i(7, 1, 1)
	var saved := w.get_block_raw(b.x, b.y, b.z)
	var mc := b * 2 + Vector3i(0, 1, 1)
	var face := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 0, 1), "position": GameAuthority.micro_center(mc) + Vector3(0, 0, 0.25)}
	var stand := Vector3(b.x + 0.5, b.y, b.z + 2.0)
	t._stand(stand)
	t._clear_inv()
	a.give(1, "limewash", 12)
	var addr: String = t._addr_of("limewash")
	var materials := ["cob", "granite", "limestone", "sandstone", "shale", "basalt", "obsidian"]
	var tex := BlockTextures.mesh_table()
	var save_chunk := ChunkData.new()
	for mat in materials:
		var source := BlockRegistry.state_of("cob" if mat == "cob" else "clay_packed_dry_stone_" + mat)
		var washed := BlockRegistry.state_of("limewashed_cob" if mat == "cob" else "limewashed_dry_stone_" + mat)
		w.set_block(b.x, b.y, b.z, source)
		var n0 := a.count_item(1, "limewash")
		t.check(RightClick.sends(a, 1, "limewash", face) and WallFinishes.wants(a, "limewash", face)
			and str(WallFinishes.hint(a, "limewash", face)[1]).contains("Brush limewash"), "RMB and its hint offer limewash on %s" % mat)
		a.players[1]["pos"] = stand + Vector3(25, 0, 0)
		t.check(not a.request_place(1, addr, face).get("ok", false) and a.count_item(1, "limewash") == n0 and w.get_micro(mc.x, mc.y, mc.z) == source, "a distant %s cell refuses limewash without consuming it" % mat)
		a.players[1]["pos"] = stand
		var r := a.request_place(1, addr, face)
		t.check(r.get("ok", false) and w.get_micro(mc.x, mc.y, mc.z) == washed and a.count_item(1, "limewash") == n0 - 1
			and w.get_micro(mc.x + 1, mc.y, mc.z) == source, "one brushful whitens only the aimed %s cell" % mat)
		t.check(not a.request_place(1, addr, face).get("ok", false) and a.count_item(1, "limewash") == n0 - 1, "rewashing the %s cell consumes nothing" % mat)
		t.check(LimeWash.is_washed(washed) and Roofs.is_wall_top(washed) and VoxelDefs.solid(washed)
			and VoxelDefs.harvest_class(washed) == VoxelDefs.harvest_class(source) and VoxelDefs.cell_yield(washed) == VoxelDefs.cell_yield(source)
			and VoxelDefs.breaks_to(washed) == VoxelDefs.breaks_to(source) and VoxelDefs.falls(washed) == VoxelDefs.falls(source)
			and is_equal_approx(VoxelDefs.toughness(washed), VoxelDefs.toughness(source)) and is_equal_approx(VoxelDefs.insulation(washed), VoxelDefs.insulation(source)), "washed %s is still the same structural and harvest material" % mat)
		t.check(Roofs._onto_wall(w, b, {"normal": Vector3i.UP}) and Roofs._rests(w, b + Vector3i.UP, VoxelDefs.AIR), "a fully occupied mixed %s wall still accepts and supports a roof" % mat)
		var layer := tex[washed * BlockTextures.STRIDE]
		t.check(layer > 0 and BlockTextures.layer_name(layer) == "limewash", "washed %s reuses the existing limewash texture" % mat)
		save_chunk.set_state(materials.find(mat), washed)
		if mat != "cob":
			var material: String = mat + "_rubble"
			var have := a.count_item(1, material)
			for i in range(8):
				if w.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.AIR:
					break
				t._scoop(mc)
			t.check(w.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.AIR and a.count_item(1, material) == have + 1, "scooping washed %s recovers exactly one original rubble item" % mat)
			t.check(not Roofs.wall_top_at(w, b), "a %s wall missing a cell does not support a roof" % mat)
			a.take(1, material, 1)
	# Unsupported dry stone, even packed with moss, isn't a limewash surface.
	for ty in ["dry_stone_granite", "moss_packed_dry_stone_granite"]:
		var state := BlockRegistry.state_of(ty)
		w.set_block(b.x, b.y, b.z, state)
		var before := a.count_item(1, "limewash")
		t.check(not WallFinishes.wants(a, "limewash", face) and not a.request_place(1, addr, face).get("ok", false)
			and a.count_item(1, "limewash") == before and w.get_micro(mc.x, mc.y, mc.z) == state, "%s refuses limewash without item loss" % ty)
	var loaded := ChunkData.new()
	var unknown := loaded.from_save(save_chunk.to_save())
	var same := unknown.is_empty()
	for i in materials.size():
		same = same and loaded.state_at(i) == save_chunk.state_at(i)
	t.check(same, "all seven washable states survive a named-palette save/load")
	w.set_block(b.x, b.y, b.z, saved)
	t._clear_inv()


## A pit room dug into the ground: walled in limewash it is clean; in earth not.
static func _room(t, a: GameAuthority, site: Vector3i) -> void:
	var w := a.world
	var f := site.y - 6
	var b := Vector3i(site.x + 1, f, site.z + 1)
	var changed: Array = []
	for y in [f, f + 1]:
		changed.append([b + Vector3i(0, y - f, 0), w.get_block_raw(b.x, y, b.z)])
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var room0 := Shelters.room_at(w, b)
	t.check(bool(room0["closed"]) and float(room0.get("washed", -1.0)) == 0.0 and LimeWash.clean_of(room0) == 0.0,
		"an earth pit room is closed and not limewashed (washed %.2f)" % float(room0.get("washed", -1.0)))
	var pos := Vector3(b.x + 0.5, f, b.z + 0.5)
	t.check(is_equal_approx(LimeWash.spoil_mult(w, pos), 1.0) and is_equal_approx(LimeWash.raid_mult(w, pos), 1.0),
		"food in an unwashed room spoils and draws raiders as before")
	var sides := {Vector3i(1, 0, 0): "west", Vector3i(-1, 0, 0): "east", Vector3i(0, 0, 1): "north", Vector3i(0, 0, -1): "south"}
	for d in sides:
		for y in [f, f + 1]:
			var n: Vector3i = Vector3i(b.x, y, b.z) + d
			changed.append([n, w.get_block_raw(n.x, n.y, n.z)])
			w.set_block(n.x, n.y, n.z, BlockRegistry.state_of("limewashed_wall", {"facing": str(sides[d])}))
	var room1 := Shelters.room_at(w, b)
	var c := LimeWash.cfg()
	t.check(bool(room1["closed"]) and float(room1["washed"]) >= float(c["full_share"]) and is_equal_approx(LimeWash.clean_of(room1), 1.0),
		"walled in limewash the room is clean (washed share %.2f)" % float(room1["washed"]))
	t.check(is_equal_approx(LimeWash.spoil_mult(w, pos), 1.0 - float(c["spoil_cut"])) and is_equal_approx(LimeWash.raid_mult(w, pos), float(c["raid_mult"])),
		"food there spoils %.0f%% slower and raiders come %.1f times as often" % [float(c["spoil_cut"]) * 100.0, float(c["raid_mult"])])
	t.check(LimeWash.status_text(room1) != "", "the surroundings panel names the limewashed room")
	# A room built of ordinary cells can be whitened on just its interior
	# face; the other half of each block stays the original material.
	var cob := BlockRegistry.state_of("cob")
	var stone := BlockRegistry.state_of("clay_packed_dry_stone_granite")
	var wc := BlockRegistry.state_of("limewashed_cob")
	var ws := BlockRegistry.state_of("limewashed_dry_stone_granite")
	for d in sides:
		var mask := 1 if d.x != 0 else 2
		var near := 0 if d.x + d.z > 0 else mask
		for y in [f, f + 1]:
			var n: Vector3i = Vector3i(b.x, y, b.z) + d
			w.set_block(n.x, n.y, n.z, cob if y == f else stone)
			for ci in 8:
				if (ci & mask) == near:
					var cell := n * 2 + VoxelDefs.cell_coords(ci)
					w.set_micro(cell.x, cell.y, cell.z, wc if y == f else ws)
			t.check(is_equal_approx(LimeWash.face_share(w, n, d), 1.0) and is_zero_approx(LimeWash.face_share(w, n, -d)), "only the room-facing washed cells count, not hidden wash behind the opposite surface")
	var mixed := Shelters.room_at(w, b)
	t.check(bool(mixed["closed"]) and float(mixed["washed"]) >= float(c["full_share"]) and is_equal_approx(LimeWash.clean_of(mixed), 1.0), "a room with a limewashed inner face of cob and packed stone gets the existing clean-room benefit")
	t.check(is_equal_approx(LimeWash.spoil_mult(w, pos), 1.0 - float(c["spoil_cut"])) and is_equal_approx(LimeWash.raid_mult(w, pos), float(c["raid_mult"])), "the mixed-cell room gives the same storage and raider multipliers")
	# Strip wash from three of the four interior squares on one wall.
	var n := b + Vector3i.RIGHT
	for ci in [2, 4, 6]:
		var cell := n * 2 + VoxelDefs.cell_coords(ci)
		w.set_micro(cell.x, cell.y, cell.z, cob)
	t.check(is_equal_approx(LimeWash.face_share(w, n, Vector3i.RIGHT), 0.25), "one washed square counts as a quarter of this wall face")
	# A half-thickness wall may have its solid cells on the far half.
	w.set_block(n.x, n.y, n.z, wc)
	for ci in [0, 2, 4, 6]:
		var cell := n * 2 + VoxelDefs.cell_coords(ci)
		w.set_micro(cell.x, cell.y, cell.z, VoxelDefs.AIR)
	t.check(is_equal_approx(LimeWash.face_share(w, n, Vector3i.RIGHT), 1.0), "a washed half-thickness wall counts its visible far cells through the empty near half")

	changed.reverse()
	for ch in changed:
		var p: Vector3i = ch[0]
		w.set_block(p.x, p.y, p.z, int(ch[1]))


static func _trough(a: GameAuthority, at: Vector3, litres: float) -> int:
	var st := Quality.make_stack("log_trough")
	st["water_l"] = litres
	return a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)


static func _soak(t, a: GameAuthority, at: Vector3) -> void:
	var c := Liming.cfg()
	t._clear_inv()
	var vid := _trough(a, at, 12.0)
	var v := a.entities.get_entity(vid)
	var target := {"kind": "entity", "id": vid}
	var need := Liming.putty_needed(v)
	t.check(need == 2 and Liming.wants_stir("lime_putty", v), "12 litres of water takes %d lime putty to make limewater" % need)
	a.give(1, "lime_putty", need - 1)
	t._select("lime_putty")
	var r := a.request_place(1, t._addr_of("lime_putty"), target)
	t.check(not r.get("ok", false) and not Liming.is_limewater(v), "too little putty doesn't make limewater")
	a.give(1, "lime_putty", 1)
	r = a.request_place(1, t._addr_of("lime_putty"), target)
	t.check(r.get("action", "") == "make_limewater" and Liming.is_limewater(v) and t._have("lime_putty") == 0,
		"lime putty stirred into the trough makes limewater (%s)" % str(r.get("reason", "")))
	t.check(Liming.room(v) == 2, "12 litres of limewater has room for 2 hides")
	var hide := Quality.make_stack("red_deer_hide_scraped")
	hide["q"] = 50.0
	a.give_stack(1, hide)
	a.give_stack(1, hide.duplicate(true))
	a.give_stack(1, hide.duplicate(true))
	var soaked := 0
	for i in 3:
		t._select("red_deer_hide_scraped")
		r = a.request_place(1, t._addr_of("red_deer_hide_scraped"), target)
		if r.get("action", "") == "soak_hide":
			soaked += 1
	t.check(soaked == 2 and Liming.soaking(v).size() == 2 and t._have("red_deer_hide_scraped") == 1,
		"two hides go into the limewater, the third doesn't fit (%d soaked)" % soaked)
	HotStones.step_all(a, float(c["soak_h"]) * 0.5)
	r = a.request_interact(1, target)
	t.check(r.get("action", "") == "take_hide" and not bool(r.get("done", true)) and t._have("red_deer_hide_scraped") == 2,
		"lifted out early, a hide still has its hair")
	var early: Dictionary = {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "red_deer_hide_scraped" and pair[1].has("lime_h"):
			early = pair[1]
	t.check(float(early.get("lime_h", 0.0)) > 0.0, "it keeps the hours it soaked")
	HotStones.step_all(a, float(c["soak_h"]) * 0.6)
	t.check(Liming.describe(v).contains("1 ready"), "the trough says a hide is ready (%s)" % Liming.describe(v))
	var before := Liquids.amount(v["stack"])
	r = a.request_interact(1, target)
	var bare: Dictionary = {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "red_deer_hide_bare":
			bare = pair[1]
	t.check(r.get("action", "") == "take_hide" and bool(r.get("done", false)) and not bare.is_empty()
		and float(bare.get("q", 0.0)) > 50.0 and bool(bare.get("limed", false)),
		"after the soak it comes out dehaired, its grain better than scraping (q %.1f)" % float(bare.get("q", 0.0)))
	t.check(absf(before - Liquids.amount(v["stack"]) - float(c["l_taken"])) < 0.01 and not v.has("liming"),
		"the hide takes some of the limewater with it")
	a.entities.remove(vid)
	t._clear_inv()


static func _paste(t, a: GameAuthority, at: Vector3) -> void:
	var c := Liming.cfg()
	t._clear_inv()
	var hide := Quality.make_stack("roe_deer_hide_scraped")
	hide["q"] = 40.0
	var hid := a._spawn_item(hide, at + Vector3(0.6, 0.0, 0.3))
	var e := a.entities.get_entity(hid)
	t.check(Liming.wants_paste("lime_putty", e) and not Liming.wants_paste("limewash", e), "lime putty goes onto a scraped hide on the ground")
	a.give(1, "lime_putty", 1)
	t._select("lime_putty")
	var r := a.request_place(1, t._addr_of("lime_putty"), {"kind": "entity", "id": hid})
	t.check(r.get("action", "") == "lime_paste" and e.has("lime_paste_h") and t._have("lime_putty") == 0,
		"putty smeared on rolls the hide up (%s)" % str(r.get("reason", "")))
	t.check(not Liming.step_paste(e, float(c["paste_h"]) * 0.5) and str(e["item"]) == "roe_deer_hide_scraped", "half a day on, the hair still holds")
	t.check(Liming.step_paste(e, float(c["paste_h"]) * 0.6) and str(e["item"]) == "roe_deer_hide_bare" and float(e["q"]) > 40.0,
		"after %s rolled up it lies dehaired" % Fires.game_time(float(c["paste_h"])))
	a.entities.remove(hid)
