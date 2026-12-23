extends RefCounted
## Smoke checks for the early building materials (asked for by Block,
## 2026-12-20, "All six now, log walls included"): boughs lopped from a tree
## and laid on a rafter or piled into a brush wall, pole uprights, tamping
## loose earth into packed earth, dry stone fitted from rubble, daub on wattle
## and log walls chinked with moss or daub. Own file; run from smoke_test.gd
## with `t` = the smoke test and `site` a flat grass site.


static func run(t, site: Vector3i) -> void:
	print("-- early building materials (boughs, brush walls, pole uprights, tamping, dry stone, daub, log walls)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the early building tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	_boughs(t, a, w, site)
	_pieces(t, a, w, site)
	_finishes(t, a, w, site)
	_tamping(t, a, w, site)
	_rammer(t, a, w, site)
	_dry_stone(t, a, w, site)
	_gravel_and_cob(t, a, w, site)
	_palette_refusals(t, a, w, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	var recipes := GameData.recipes()
	for rid in ["brush_wall", "pole_upright", "daub", "wall_log", "cob", "tamping_rammer"]:
		t.check(recipes.has(rid), "recipe %s exists" % rid)
	for item in ["boughs", "brush_wall", "pole_upright", "daub", "wall_log", "cob", "tamping_rammer"]:
		t.check(ResourceLoader.exists("res://assets/textures/items/%s.png" % item), "%s has an inventory icon" % item)
	for ty in ["bough_roof", "bough_cap", "brush_wall", "pole_post", "daubed_wall", "log_wall", "moss_packed_log_wall", "clay_packed_log_wall",
			"dry_stone_granite", "dry_stone_limestone", "dry_stone_sandstone", "dry_stone_shale", "dry_stone_basalt",
			"dry_stone_obsidian", "packed_gravel", "cob"]:
		t.check(not BlockRegistry.states_of_type(ty).is_empty(), "block type %s is registered" % ty)
	t.check(Roofs.cover_of("boughs").get("roof", "") == "bough", "boughs cover a roof as a bough roof")
	t.check(DryStone.fits("granite_rubble") and DryStone.fits("limestone_rubble") and DryStone.fits("obsidian_rubble") and not DryStone.fits("dirt"),
		"rock rubble (obsidian too) fits as dry stone; dirt doesn't")
	var cob_r: Dictionary = recipes["cob"]
	var uses := {}
	for stg in cob_r["stages"]:
		uses.merge(stg.get("uses", {}))
	t.check(uses.has("sand") and uses.has("cut_grass") and str(cob_r["input"]) == "clay", "cob is clay, sand and chopped grass")
	# GameData refuses early building data that names a block that isn't
	# there (the use would only do nothing in play), and accepts today's.
	var base := {"name": "X", "category": "material", "weight": 1.0, "stack": 1}
	var bad := {
		"dry_stone": {"dry_stone": "DRY_STONE_NOWHERE"},
		"finish onto": {"finish": [{"onto": "no_such_wall", "makes": "daubed_wall", "per_block": 1}]},
		"finish makes": {"finish": [{"onto": "wattle_wall", "makes": "no_such_wall", "per_block": 1}]},
		"finish per_block": {"finish": [{"onto": "wattle_wall", "makes": "daubed_wall", "per_block": 0}]},
		"tamp": {"tamp": {"swing": 0.9}},
		"lop": {"lop": {"per_tree": 6, "tools": []}},
	}
	for what in bad:
		var d: Dictionary = base.duplicate()
		d.merge(bad[what])
		var errs: Array[String] = []
		GameData._validate_item("x", d, GameData._db(), errs)
		t.check(errs.size() == 1, "data validation refuses a bad %s (%s)" % [what, str(errs)])
	for item in ["granite_rubble", "daub", "sphagnum", "pole", "boughs"]:
		var errs: Array[String] = []
		GameData._validate_item(item, GameData.item(item), GameData._db(), errs)
		t.check(GameData.has_item(item) and errs.is_empty(), "data validation accepts %s %s" % [item, str(errs)])


static func _boughs(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var trees: Array = a.entities.within_xz(Vector3(site), 200.0, ["tree"])
	t.check(not trees.is_empty(), "a tree to lop boughs from")
	if trees.is_empty():
		return
	var tid := int((trees[0] as Dictionary)["id"])
	var tr := a.entities.get_entity(tid)
	tr.erase("boughs")
	var per := int(Boughs.cfg().get("per_tree", 6))
	t.check(Boughs.left(a, tr) == per, "an untouched tree has %d boughs within reach" % per)
	t.check(Boughs.left(a, {"type": "log"}) == int(Boughs.cfg().get("per_log", 4)), "a felled log has its own count")
	t._stand((tr["pos"] as Vector3) + Vector3(1.2, 0, 0))
	t._hold(ToolDefs.HAND)
	t.tick(5000)
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(t._have("boughs") == 0, "bare hands don't lop boughs")
	t._hold("chert_flake")
	t.tick(5000)
	r = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("ok", false) and r.get("action", "") == "lop" and t._have("boughs") == 1 and Boughs.left(a, tr) == per - 1,
		"E on a tree with a flake lops a bough (%s)" % str(r.get("reason", "")))
	for i in per:
		t.tick(5000)
		r = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(not r.get("ok", true) and t._have("boughs") == per, "the boughs within reach run out (%d)" % t._have("boughs"))
	tr["boughs_h"] = float(tr["boughs_h"]) - float(Boughs.cfg().get("regrow_days", 12)) * 24.0 * 2.0
	t.check(Boughs.left(a, tr) == 2, "boughs grow back over time")
	tr.erase("boughs")
	tr.erase("boughs_h")
	var inv := a.inventory(1)
	var st = Inventory.get_slot(inv, t._addr_of("boughs"))
	t.check(st != null and str(st["state"]["parts"][0]["material"]) in [str(tr.get("species", "")), "spruce"], "a bough is of the tree's species")

	# A bough roof on a rafter.
	var b := site + Vector3i(0, 1, 2)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var raf := BlockRegistry.state_of("rafter", {"facing": "north", "pitch": "1_1", "part": "low"})
	w.set_block(b.x, b.y, b.z, raf)
	t._clear_inv()
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	a.give(1, "boughs", 2)
	var on := {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 1, 0)}
	r = a.request_place(1, t._addr_of("boughs"), on)
	t.check(not r.get("ok", false), "two boughs aren't enough for a block of bough roof")
	a.give(1, "boughs", 4)
	r = a.request_place(1, t._addr_of("boughs"), on)
	var s := w.get_block(b.x, b.y, b.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "bough_roof" and VoxelDefs.seals(s) and VoxelDefs.covers(s),
		"boughs laid on a rafter make a bough roof that keeps rain off (%s)" % str(r.get("reason", "")))
	var thatch := BlockRegistry.state_of("thatch_roof", {"facing": "north", "pitch": "1_1", "part": "low", "frame": "rafter"})
	t.check(VoxelDefs.insulation(s) < VoxelDefs.insulation(thatch), "a bough roof keeps less heat in than thatch")
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)


static func _pieces(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var cases := [["brush_wall", "brush_wall"], ["pole_upright", "pole_post"], ["wall_log", "log_wall"]]
	var x := 0
	for c in cases:
		var b := site + Vector3i(x, 1, 0)
		x += 2
		for y in range(b.y, b.y + 3):
			w.set_block(b.x, y, b.z, VoxelDefs.AIR)
		t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
		t.tick(5000)
		a.give(1, str(c[0]), 1)
		var r := a.request_place(1, t._addr_of(str(c[0])), t._top_target(b - Vector3i(0, 1, 0)))
		var s := w.get_block(b.x, b.y, b.z)
		t.check(r.get("ok", false) and BlockRegistry.type_name(s) == str(c[1]),
			"a %s stands as a %s (%s)" % [c[0], c[1], str(r.get("reason", ""))])
		if str(c[1]) != "pole_post":
			t.check(VoxelDefs.seals(s), "a %s closes its block" % c[1])
		t.tick(5000)
		r = Shapes.take_down(a, 1, b * 2)
		t.check(r.get("ok", false) and t._have(str(c[0])) == 1 and w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR,
			"a %s comes down whole" % c[1])
		t._clear_inv()
	t.check(VoxelDefs.insulation(BlockRegistry.state_of("brush_wall", {"facing": "north"}))
		< VoxelDefs.insulation(BlockRegistry.state_of("log_wall", {"facing": "north"})), "a brush wall keeps less heat in than logs")


static func _finishes(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	# Daub on a wattle panel.
	var b := site + Vector3i(1, 1, 1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	a.give(1, "wattle_panel", 1)
	var r := a.request_place(1, t._addr_of("wattle_panel"), t._top_target(b - Vector3i(0, 1, 0)))
	t.check(r.get("ok", false), "a wattle panel to daub (%s)" % str(r.get("reason", "")))
	var wattle := w.get_block(b.x, b.y, b.z)
	var face: Dictionary = t._side_target(b, Vector3i(0, 0, 1))
	a.give(1, "daub", 1)
	t.check(WallFinishes.wants(a, "daub", face), "daub aimed at a wattle panel wants to finish it")
	r = a.request_place(1, t._addr_of("daub"), face)
	t.check(not r.get("ok", false) and w.get_block(b.x, b.y, b.z) == wattle, "one daub isn't enough for a panel")
	a.give(1, "daub", 1)
	r = a.request_place(1, t._addr_of("daub"), face)
	var s := w.get_block(b.x, b.y, b.z)
	t.check(r.get("ok", false) and BlockRegistry.type_name(s) == "daubed_wall" and t._have("daub") == 0
		and BlockRegistry.property(s, "facing") == BlockRegistry.property(wattle, "facing"),
		"two daub turn a wattle panel into daubed wattle, facing the same way (%s)" % str(r.get("reason", "")))
	t.check(VoxelDefs.insulation(s) > VoxelDefs.insulation(wattle) + 0.2,
		"daubed wattle keeps much more heat in (%.2f -> %.2f)" % [VoxelDefs.insulation(wattle), VoxelDefs.insulation(s)])
	t.tick(5000)
	r = Shapes.take_down(a, 1, b * 2)
	t.check(r.get("ok", false) and t._have("wattle_panel") == 1, "taking daubed wattle down gives the panel back")
	t._clear_inv()

	# Packing a log wall with moss or daub: two looks (Block, question 1772).
	t.check(BlockRegistry.id_of_saved("chinked_log_wall[facing=east,inset=flush]") == BlockRegistry.id("moss_packed_log_wall[facing=east,inset=flush]")
		and BlockRegistry.id_of_saved("chinked_log_wall[facing=east,inset=flush]") >= 0, "a log wall packed before the two looks loads as moss-packed")
	for item in ["sphagnum", "daub"]:
		var lb := site + Vector3i(3, 1, 1)
		for y in range(lb.y, lb.y + 3):
			w.set_block(lb.x, y, lb.z, VoxelDefs.AIR)
		t._stand(Vector3(lb.x + 0.5, lb.y, lb.z + 2.5))
		t.tick(5000)
		a.give(1, "wall_log", 1)
		r = a.request_place(1, t._addr_of("wall_log"), t._top_target(lb - Vector3i(0, 1, 0)))
		var logs := w.get_block(lb.x, lb.y, lb.z)
		var per := 2 if item == "sphagnum" else 1
		a.give(1, item, per)
		r = a.request_place(1, t._addr_of(item), t._side_target(lb, Vector3i(0, 0, 1)))
		s = w.get_block(lb.x, lb.y, lb.z)
		var want := "moss_packed_log_wall" if item == "sphagnum" else "clay_packed_log_wall"
		t.check(r.get("ok", false) and BlockRegistry.type_name(s) == want and t._have(item) == 0
			and VoxelDefs.insulation(s) > VoxelDefs.insulation(logs),
			"%d × %s packs a log wall (%s), which keeps more heat in (%s)" % [per, item, want, str(r.get("reason", ""))])
		t.tick(5000)
		r = Shapes.take_down(a, 1, lb * 2)
		t.check(r.get("ok", false) and t._have("wall_log") == 1, "a packed log wall gives its wall log back")
		t._clear_inv()


static func _tamping(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(0, 1, -1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.DIRT)
	var loose := BlockRegistry.state_of("loose_dirt")
	var packed := BlockRegistry.state_of("packed_earth")
	var mc := Vector3i(b.x * 2, b.y * 2, b.z * 2)
	w.set_micro(mc.x, mc.y, mc.z, loose)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	var target := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}
	t._hold("chert_flake")
	t.check(not Tamping.wants(a, 1, mc), "a flake doesn't tamp")
	t._hold("pole")
	t.check(Tamping.wants(a, 1, mc), "a pole tamps loose dirt")
	var swings := 0
	var r := {}
	while swings < 12 and w.get_micro(mc.x, mc.y, mc.z) == loose:
		t.tick(5000)
		r = a.request_swing(1, target)
		swings += 1
	var want := ceili(VoxelDefs.toughness(loose) / float(GameData.item("pole")["tamp"]["power"]) - 0.001)
	t.check(w.get_micro(mc.x, mc.y, mc.z) == packed and swings == want,
		"tamping loose dirt with a pole packs it into packed earth (%d swings, %d expected; %s)" % [swings, want, str(r.get("reason", ""))])
	t.check(not VoxelDefs.falls(packed), "packed earth doesn't slump")
	t.check(Tamping.wants(a, 1, mc) == false, "packed earth needs no more tamping")
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.GRASS)
	t._clear_inv()


static func _rammer(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	# The purpose-made rammer (Block, 2026-12-21, Q1144 b) packs faster than a pole or raw timber.
	t._clear_inv()
	var rec: Dictionary = GameData.recipes()["tamping_rammer"]
	var uses := {}
	for stg in rec["stages"]:
		uses.merge(stg.get("uses", {}))
	t.check(str(rec["input"]) == "billet" and uses.get("stick", 0) == 2 and uses.get("cordage", 0) == 2,
		"the rammer is raw timber with two sticks and two cordage lashed on")
	var rp := float(GameData.item("tamping_rammer")["tamp"]["power"])
	t.check(rp > float(GameData.item("billet")["tamp"]["power"]) and rp > float(GameData.item("pole")["tamp"]["power"]),
		"the rammer adds more per swing than raw timber or a pole")
	var vi = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/voxel_items.json"))
	t.check(vi is Dictionary and (vi as Dictionary).has("tamping_rammer"), "the rammer has a ground model")
	var b := site + Vector3i(0, 1, -1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.DIRT)
	var mc := Vector3i(b.x * 2, b.y * 2, b.z * 2)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	var target := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}
	t._hold("tamping_rammer")
	for pair in [["loose_dirt", "packed_earth"], ["loose_clay", "packed_earth"], ["loose_gravel", "packed_gravel"]]:
		var loose := BlockRegistry.state_of(str(pair[0]))
		var into := BlockRegistry.state_of(str(pair[1]))
		w.set_micro(mc.x, mc.y, mc.z, loose)
		t.check(Tamping.wants(a, 1, mc), "the rammer tamps %s" % str(pair[0]))
		var swings := 0
		while swings < 12 and w.get_micro(mc.x, mc.y, mc.z) == loose:
			t.tick(5000)
			a.request_swing(1, target)
			swings += 1
		var want := ceili(VoxelDefs.toughness(loose) / rp - 0.001)
		t.check(w.get_micro(mc.x, mc.y, mc.z) == into and swings == want,
			"the rammer packs %s into %s in %d swings (%d expected)" % [str(pair[0]), str(pair[1]), swings, want])
	t.check(ceili(VoxelDefs.toughness(BlockRegistry.state_of("loose_dirt")) / rp - 0.001) == 1, "the rammer packs loose dirt in one swing (Q1360)")
	for lz in ["loose_clay", "loose_gravel"]:
		t.check(ceili(VoxelDefs.toughness(BlockRegistry.state_of(lz)) / rp - 0.001) == 2, "the rammer packs %s in two swings (Q1360)" % lz)
	t.check(float(GameData.item("tamping_rammer")["weight"]) == 5.0 and not GameData.item("tamping_rammer").has("durability"), "the rammer stays 5 kg and never wears (Q1361, Q1362)")
	# A swing packs a 2 by 2 patch (Q1364): the aimed cell and three loose neighbours on its level.
	var lc := BlockRegistry.state_of("loose_dirt")
	var pe := BlockRegistry.state_of("packed_earth")
	for dx in range(-1, 3):
		for dz in range(-1, 3):
			w.set_micro(mc.x + dx, mc.y, mc.z + dz, lc)
	var aimed := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0), "position": Vector3((mc.x + 0.5) * 0.5 + 0.2, (mc.y + 1) * 0.5, (mc.z + 0.5) * 0.5 + 0.2)}
	var cells := Tamping.patch(a, 1, aimed)
	t.check(cells.size() == 4 and cells[0] == mc and (mc + Vector3i(1, 0, 1)) in cells and (mc + Vector3i(1, 0, 0)) in cells and (mc + Vector3i(0, 0, 1)) in cells,
		"the rammer's patch is the aimed cell and its three neighbours toward the look line")
	aimed["position"] = Vector3((mc.x + 0.5) * 0.5 - 0.2, (mc.y + 1) * 0.5, (mc.z + 0.5) * 0.5 - 0.2)
	cells = Tamping.patch(a, 1, aimed)
	t.check(cells.size() == 4 and (mc + Vector3i(-1, 0, -1)) in cells, "the patch follows the side of the cell the look line hit")
	t.tick(5000)
	var rp_res: Dictionary = a.request_swing(1, aimed)
	t.check(rp_res.get("ok", false) and int(rp_res.get("packed", 0)) == 4, "one dirt swing packs the whole 2 by 2 patch (%s)" % str(rp_res))
	var all_packed := true
	for c in cells:
		all_packed = all_packed and w.get_micro(c.x, c.y, c.z) == pe
	t.check(all_packed and w.get_micro(mc.x + 1, mc.y, mc.z + 1) == lc, "the patch is packed and the cell past it is still loose")
	# Neighbours that aren't loose are left alone, and a pole packs one cell only.
	for c in cells:
		w.set_micro(c.x, c.y, c.z, lc)
	w.set_micro(mc.x - 1, mc.y, mc.z, VoxelDefs.AIR)
	cells = Tamping.patch(a, 1, aimed)
	t.check(not ((mc + Vector3i(-1, 0, 0)) in cells) and cells.size() == 3, "a neighbour that isn't loose is left out of the patch (%s)" % str(cells))
	t._clear_inv()
	t._hold("pole")
	t.check(Tamping.patch(a, 1, aimed).size() == 1, "a pole still packs one cell")
	t._hold("tamping_rammer")
	for dx in range(-1, 3):
		for dz in range(-1, 3):
			w.set_micro(mc.x + dx, mc.y, mc.z + dz, VoxelDefs.AIR)
	w.set_micro(mc.x, mc.y, mc.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.GRASS)
	t._clear_inv()


static func _dry_stone(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(4, 1, -1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	a.give(1, "granite_rubble", 4)
	var ground := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 - 1, b.z * 2), "normal": Vector3i(0, 1, 0)}
	var fitted := ground.duplicate()
	fitted["fitted"] = true
	t.tick(5000)
	var r := a.request_place(1, t._addr_of("granite_rubble"), fitted)
	var c := Vector3i(b.x * 2, b.y * 2, b.z * 2)
	var ds := BlockRegistry.state_of("dry_stone_granite")
	t.check(r.get("ok", false) and w.get_micro(c.x, c.y, c.z) == ds and t._have("granite_rubble") == 3,
		"rubble fitted by hand sets a dry stone cell (%s)" % str(r.get("reason", "")))
	# A second fitted on top, then a third over the edge: dry stone stands.
	t.tick(5000)
	var top := {"kind": "voxel", "micro": c, "normal": Vector3i(0, 1, 0), "fitted": true}
	r = a.request_place(1, t._addr_of("granite_rubble"), top)
	t.check(r.get("ok", false) and w.get_micro(c.x, c.y + 1, c.z) == ds, "fitted stones stack")
	a.settle_all()
	t.check(w.get_micro(c.x, c.y, c.z) == ds and w.get_micro(c.x, c.y + 1, c.z) == ds and not VoxelDefs.falls(ds),
		"a stack of dry stone stands without slumping")
	# Tipped (not fitted) rubble is loose rubble, as before.
	t.tick(5000)
	var side := {"kind": "voxel", "micro": c + Vector3i(1, 0, 0) - Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)}
	r = a.request_place(1, t._addr_of("granite_rubble"), side)
	t.check(BlockRegistry.type_name(w.get_micro(c.x + 1, c.y, c.z)) == "granite_rubble", "tipped rubble is still loose rubble")
	# Hold E collects a dry stone cell back as rubble.
	t.tick(5000)
	var before: int = t._have("granite_rubble")
	r = a.request_scoop(1, {"kind": "voxel", "micro": c + Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)})
	var n := 0
	while n < 20 and w.get_micro(c.x, c.y + 1, c.z) == ds:
		t.tick(5000)
		r = a.request_scoop(1, {"kind": "voxel", "micro": c + Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)})
		n += 1
	t.check(w.get_micro(c.x, c.y + 1, c.z) == VoxelDefs.AIR and t._have("granite_rubble") == before + 1,
		"hold E takes a dry stone cell back as rubble (%s)" % str(r.get("reason", "")))
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
		w.set_block(b.x + 1, y, b.z, VoxelDefs.AIR)
	t._clear_inv()


## Gravel tamped into a gravel path (stands, quick underfoot); cob placed as a
## cell that stands where it is set and breaks back to loose clay (Block,
## 2026-12-20: give sand and gravel a building use).
static func _gravel_and_cob(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(2, 1, -1)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.DIRT)
	var loose := BlockRegistry.state_of("loose_gravel")
	var path := BlockRegistry.state_of("packed_gravel")
	var mc := Vector3i(b.x * 2, b.y * 2 - 1, b.z * 2)
	w.set_micro(mc.x, mc.y, mc.z, loose)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	t._hold("billet")
	var target := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}
	var n := 0
	while n < 12 and w.get_micro(mc.x, mc.y, mc.z) == loose:
		t.tick(5000)
		a.request_swing(1, target)
		n += 1
	t.check(w.get_micro(mc.x, mc.y, mc.z) == path and not VoxelDefs.falls(path),
		"tamping loose gravel with raw timber makes a gravel path cell that stands (%d swings)" % n)
	var plain := Trails.ground_speed(a, Vector3(site.x + 5.5, site.y + 1.0, site.z + 1.5))
	var on_path := Trails.ground_speed(a, Vector3(b.x + 0.25, (mc.y + 1) * 0.5, b.z + 0.25))
	t.check(on_path > plain, "a gravel path is quicker underfoot than grass (%.2f > %.2f)" % [on_path, plain])
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.GRASS)
	t._clear_inv()

	# Cob: a cell that stands, stacks, and digs back to loose clay.
	var cb := site + Vector3i(5, 1, 1)
	for y in range(cb.y, cb.y + 3):
		w.set_block(cb.x, y, cb.z, VoxelDefs.AIR)
	t._stand(Vector3(cb.x + 0.5, cb.y, cb.z + 2.5))
	a.give(1, "cob", 3)
	var cob := BlockRegistry.state_of("cob")
	var c := Vector3i(cb.x * 2, cb.y * 2, cb.z * 2)
	t.tick(5000)
	var r := a.request_place(1, t._addr_of("cob"), {"kind": "voxel", "micro": c - Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)})
	t.tick(5000)
	a.request_place(1, t._addr_of("cob"), {"kind": "voxel", "micro": c, "normal": Vector3i(0, 1, 0)})
	t.tick(5000)
	a.request_place(1, t._addr_of("cob"), {"kind": "voxel", "micro": c + Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)})
	a.settle_all()
	t.check(r.get("ok", false) and w.get_micro(c.x, c.y, c.z) == cob and w.get_micro(c.x, c.y + 1, c.z) == cob
		and w.get_micro(c.x, c.y + 2, c.z) == cob and not VoxelDefs.falls(cob),
		"cob cells stack into a column that stands without slumping (%s)" % str(r.get("reason", "")))
	t.check(VoxelDefs.insulation(cob) > VoxelDefs.insulation(BlockRegistry.state_of("loose_clay")) - 0.01,
		"cob keeps heat in at least as well as loose clay")
	t.check(BlockRegistry.type_name(VoxelDefs.breaks_to(cob)) == "loose_clay", "broken cob is loose clay again")
	for y in range(cb.y, cb.y + 3):
		w.set_block(cb.x, y, cb.z, VoxelDefs.AIR)

	# Obsidian rubble fits as dry stone too.
	var ob := site + Vector3i(0, 1, 1)
	for y in range(ob.y, ob.y + 3):
		w.set_block(ob.x, y, ob.z, VoxelDefs.AIR)
	t._stand(Vector3(ob.x + 0.5, ob.y, ob.z + 2.5))
	a.give(1, "obsidian_rubble", 1)
	t.tick(5000)
	r = a.request_place(1, t._addr_of("obsidian_rubble"), {"kind": "voxel", "micro": Vector3i(ob.x * 2, ob.y * 2 - 1, ob.z * 2), "normal": Vector3i(0, 1, 0), "fitted": true})
	t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_micro(ob.x * 2, ob.y * 2, ob.z * 2)) == "dry_stone_obsidian",
		"obsidian fragments fit as dry stone (%s)" % str(r.get("reason", "")))
	for y in range(ob.y, ob.y + 3):
		w.set_block(ob.x, y, ob.z, VoxelDefs.AIR)
	t._clear_inv()

## A live full palette (not simply unused historical entries) is the
## actual world-write failure. Use a temporary chunk to keep the fixture
## away from the rest of the generated test site.
static func _full_palette(cc: Vector3i, b: Vector3i, existing: int, excluded: Array) -> ChunkData:
	var ch := ChunkData.new(cc)
	var i := (b.x & 15) + (b.z & 15) * 16 + (b.y & 15) * 256
	ch.set_state(i, existing)
	var cell := 0
	for state in BlockRegistry.count():
		if state == ChunkData.SUBDIV or excluded.has(state) or ch.palette.has(state):
			continue
		ch.set_state(cell, state)
		cell += 1
		if ch.palette.size() == ChunkData.SUBDIV:
			break
	return ch


static func _palette_refusals(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	t.tick(5000)
	var cc := Vector3i(site.x >> 4, site.y >> 4, site.z >> 4)
	var b := cc * 16 + Vector3i(8, 8, 8)
	var old := w.chunk_at(cc)
	var raf := BlockRegistry.state_of("rafter", {"facing": "north", "pitch": "1_1", "part": "low"})
	var roof := BlockRegistry.state_of("bough_roof", Roofs._geometry(raf, "rafter"))
	var on := {"kind": "voxel", "micro": b * 2, "normal": Vector3i.UP}
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	a.give(1, "boughs", 6)
	var full := _full_palette(cc, b, raf, [roof])
	w.chunks[cc] = full
	t.check(full.palette.size() == ChunkData.SUBDIV and not full.palette.has(roof), "building refusal: full live palette excludes the roof state")
	t.check(Roofs.plan_lay(a, 1, "boughs", on, t._addr_of("boughs")).get("ok", false), "building refusal: roof otherwise has a valid placement")
	var res := Roofs.lay(a, 1, t._addr_of("boughs"), "boughs", on)
	t.check(not res.get("ok", true) and t._have("boughs") == 6 and w.get_block(b.x, b.y, b.z) == raf
		and w.get_block_data(b, Shapes.DATA_KEY).is_empty(), "building refusal: failed roof placement pays nothing and records no covering")
	# Removing an occupied palette entry makes an otherwise valid write possible.
	full.set_state(0, VoxelDefs.AIR)
	t.check(Shapes.can_write(w, [[b, roof]]), "building refusal: unused palette entries can still make room")
	w.chunks[cc] = old
	t.tick(5000)
	t._clear_inv()
	full = _full_palette(cc, b, roof, [raf])
	w.chunks[cc] = full
	var covering := Quality.make_stack("boughs", 6)
	w.set_block_data(b, Shapes.DATA_KEY, covering, a.clock.hours)
	t.check(not full.palette.has(raf), "building refusal: the underlying rafter state is absent")
	res = Roofs.take_down(a, 1, b * 2)
	t.check(not res.get("ok", true) and t._have("boughs") == 0 and w.get_block(b.x, b.y, b.z) == roof
		and w.get_block_data(b, Shapes.DATA_KEY)[0] == covering, "building refusal: failed dismantling preserves the roof and does not duplicate its covering")
	w.chunks[cc] = old
