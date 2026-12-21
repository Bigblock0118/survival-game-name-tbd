extends RefCounted
## Smoke checks for Block's 2026-12-21 answers on building and stone (own file;
## run from smoke_test.gd with `t` = the smoke test and `site` a flat site):
## - question 1143: a pole upright carries walls and light roofs, not a hewn
##   beam or a sod roof;
## - question 1145: moss or daub pressed into a dry stone cell chinks it;
## - question 1280: a double door is one doorway for the cellar's door count;
## - question 1221: path edges look across half-metre steps (the mesher);
## - questions 1040-1042: obsidian edges cut faster, only flint, chert,
##   quartzite and quartz strike sparks from pyrite, basalt and quartzite
##   cobbles are hammerstones.


static func run(t, site: Vector3i) -> void:
	print("-- building and stone answers (questions 1040-1042, 1143, 1145, 1221, 1280)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the building answer tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_pole_uprights(t, a, w, site)
	_packed_dry_stone(t, a, w, site)
	_double_door_count(t, a, w, site)
	_edge_steps(t)
	_stones(t, a)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _clear(w: VoxelWorld, site: Vector3i, w_x: int, w_z: int) -> void:
	for dx in range(-1, w_x):
		for dz in range(-1, w_z):
			w.set_block(site.x + dx, site.y, site.z + dz, VoxelDefs.GRASS)
			for dy in range(1, 5):
				w.set_block(site.x + dx, site.y + dy, site.z + dz, VoxelDefs.AIR)


static func _pole_uprights(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_clear(w, site, 7, 3)
	var pole := BlockRegistry.state_of("pole_post")
	var post := BlockRegistry.state_of("post")
	t.check(VoxelDefs.carries(pole) and VoxelDefs.light_only(pole) and VoxelDefs.carries(post) and not VoxelDefs.light_only(post),
		"a pole upright carries but only light things; a wooden post carries everything")
	# A beam one block long along x, ends on uprights at x = 0 and x = 2.
	var y := site.y + 1
	var rec := {"kind": "beam", "dir": Vector3i(1, 0, 0), "blocks": [Vector3i(site.x + 1, y + 1, site.z)],
		"limit_m": 8.0, "length_m": 1.0, "level": "middle"}
	w.set_block(site.x, y, site.z, pole)
	w.set_block(site.x, y + 1, site.z, pole)
	w.set_block(site.x + 2, y, site.z, pole)
	w.set_block(site.x + 2, y + 1, site.z, pole)
	var why := Beams.why_not(w, rec)
	t.check(why.contains("pole upright"), "a hewn beam can't rest on two pole uprights (%s)" % why)
	w.set_block(site.x, y, site.z, post)
	w.set_block(site.x, y + 1, site.z, post)
	w.set_block(site.x + 2, y, site.z, post)
	w.set_block(site.x + 2, y + 1, site.z, post)
	t.check(Beams.why_not(w, rec) == "", "the same beam rests on wooden posts (%s)" % Beams.why_not(w, rec))
	# A rafter on a pole upright is light: it bears.
	w.set_block(site.x, y, site.z, pole)
	w.set_block(site.x, y + 1, site.z, pole)
	var rafter := {"kind": "rafter", "dir": Vector3i(1, 0, 0), "blocks": [Vector3i(site.x, y + 2, site.z)], "pitch": "1_1",
		"limit_m": 8.0, "length_m": 1.4}
	t.check(Beams.why_not(w, rafter) == "", "a rafter pole can stand on a pole upright (%s)" % Beams.why_not(w, rafter))
	t.check(Beams.on_light_bearing(w, rafter) and not Beams.on_light_bearing(w, {"kind": "beam", "dir": Vector3i(1, 0, 0),
		"blocks": [Vector3i(site.x + 5, y, site.z)], "limit_m": 8.0}), "a run on a pole upright is known (it can't take sod)")
	# Walls are light: a wall panel stands on a pole upright's top as on any carrying piece.
	w.set_block(site.x, y + 2, site.z, BlockRegistry.state_of("bark_wall", {"facing": "north", "inset": "middle"}))
	t.check(Shapes.supported(w, Vector3i(site.x, y + 2, site.z)), "a wall panel is held up by a pole upright")
	t.check(not Shapes.supported(w, Vector3i(site.x, y + 2, site.z), -1, true), "but a hewn beam is not (heavy)")
	for dx in range(0, 3):
		for dy in range(0, 4):
			w.set_block(site.x + dx, y + dy, site.z, VoxelDefs.AIR)


static func _packed_dry_stone(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	t._clear_inv()
	for rock in ["granite", "limestone", "sandstone", "shale", "basalt", "obsidian"]:
		var plain := BlockRegistry.state_of("dry_stone_" + rock)
		for kind in ["moss", "clay"]:
			var packed := BlockRegistry.state_of("%s_packed_dry_stone_%s" % [kind, rock])
			t.check(packed >= 0 and VoxelDefs.insulation(packed) > VoxelDefs.insulation(plain)
				and VoxelDefs.solid(packed) and VoxelDefs.cell_yield(packed) == VoxelDefs.cell_yield(plain)
				and ResourceLoader.exists("res://assets/textures/blocks/dry_stone_%s_%s.png" % [kind, rock]),
				"%s-packed %s dry stone keeps more heat in, gives the same rubble and has its texture" % [kind, rock])
	var b := site + Vector3i(2, 1, 1)
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	w.set_block(b.x, b.y - 1, b.z, VoxelDefs.GRASS)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	var c := Vector3i(b.x * 2, b.y * 2, b.z * 2)
	for pair in [["sphagnum", "moss_packed_dry_stone_granite"], ["daub", "clay_packed_dry_stone_granite"]]:
		var item: String = pair[0]
		var made: String = pair[1]
		w.set_micro(c.x, c.y, c.z, BlockRegistry.state_of("dry_stone_granite"))
		a.give(1, item, 3)
		t.tick(5000)
		var target := {"kind": "voxel", "micro": c, "normal": Vector3i(0, 0, 1)}
		var r := a.request_place(1, t._addr_of(item), target)
		t.check(r.get("ok", false) and BlockRegistry.type_name(w.get_micro(c.x, c.y, c.z)) == made
			and t._have(item) == 2, "1 %s packs a dry stone cell's joints, making %s (%s)" % [item, made, str(r.get("reason", ""))])
		t.tick(5000)
		r = a.request_place(1, t._addr_of(item), target)
		t.check(not r.get("ok", false) or BlockRegistry.type_name(w.get_micro(c.x, c.y, c.z)) == made,
			"a packed cell can't be packed again")
		t._clear_inv()
	w.set_micro(c.x, c.y, c.z, VoxelDefs.AIR)
	# a save from before the split (chinked_dry_stone_<rock>) still loads, as moss-packed
	t.check(BlockRegistry.id_of_saved("chinked_dry_stone_shale") == BlockRegistry.state_of("moss_packed_dry_stone_shale"),
		"a dry stone cell saved under its old name loads as moss-packed")


static func _double_door_count(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_clear(w, site, 7, 3)
	var y := site.y + 1
	var left_lo := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower", "hinge": "left"})
	var left_up := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "upper", "hinge": "left"})
	var right_lo := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower", "hinge": "right"})
	var right_up := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "upper", "hinge": "right"})
	var put := func(x: int, lo: int, up: int) -> void:
		w.set_block(site.x + x, y, site.z, lo)
		w.set_block(site.x + x, y + 1, site.z, up)
	put.call(0, left_lo, left_up)
	put.call(1, right_lo, right_up)
	var pieces := {"doors": {}, "shutters": {}, "chimneys": {}}
	for x in [0, 1]:
		for dy in [0, 1]:
			Shelters._note_piece(w, Vector3i(site.x + x, y + dy, site.z), pieces)
	t.check((pieces["doors"] as Dictionary).size() == 1, "the two leaves of a double door count as one doorway (%d)" % (pieces["doors"] as Dictionary).size())
	# Two doors with a gap between them are two doorways.
	put.call(1, VoxelDefs.AIR, VoxelDefs.AIR)
	put.call(3, left_lo, left_up)
	pieces = {"doors": {}, "shutters": {}, "chimneys": {}}
	for x in [0, 3]:
		for dy in [0, 1]:
			Shelters._note_piece(w, Vector3i(site.x + x, y + dy, site.z), pieces)
	t.check((pieces["doors"] as Dictionary).size() == 2, "two doors apart are two doorways (%d)" % (pieces["doors"] as Dictionary).size())
	for x in range(0, 5):
		put.call(x, VoxelDefs.AIR, VoxelDefs.AIR)


## The mesher's look at a neighbour's top across a half-metre step.
static func _edge_steps(t) -> void:
	var P := ChunkMesher.P
	var P2 := ChunkMesher.P2
	var count: int = VoxelDefs.state_count()
	var worn := PackedByteArray()
	worn.resize(count)
	var grass := VoxelDefs.GRASS
	var trail := BlockRegistry.state_of("trail_earth")
	worn[grass] = 1
	worn[trail] = 3
	var op := PackedByteArray()
	op.resize(count)
	for s in count:
		op[s] = 1
	op[VoxelDefs.AIR] = 0
	var pad := PackedInt32Array()
	pad.resize(P * P * P)
	var coff := PackedInt32Array()
	coff.resize(P * P * P)
	coff.fill(-1)
	var halfp := PackedByteArray()
	halfp.resize(P * P * P)
	var cells := PackedInt32Array()
	var p := 5 + 5 * P + 5 * P2
	# A whole grass block at p; beside it (+x) a half-height trail block (0.5 m lower).
	pad[p] = grass
	var q := p + 1
	pad[q] = ChunkMesher.SUBDIV
	halfp[q] = 1
	coff[q] = cells.size()
	for i in 8:
		cells.append(trail if i < 4 else VoxelDefs.AIR)
	t.check(ChunkMesher._near_top(pad, coff, cells, halfp, op, worn, q, false) == trail,
		"beside a whole block's top, a half block's top 0.5 m lower counts")
	# -x: a whole trail block with a half block of grass on it (0.5 m higher).
	var q2 := p - 1
	pad[q2] = trail
	var up := q2 + P2
	pad[up] = ChunkMesher.SUBDIV
	halfp[up] = 1
	coff[up] = cells.size()
	for i in 8:
		cells.append(grass if i < 4 else VoxelDefs.AIR)
	t.check(ChunkMesher._near_top(pad, coff, cells, halfp, op, worn, q2, false) == grass,
		"and a half block standing on the neighbour 0.5 m higher")
	# +z: a plain whole block at the same height, as before.
	pad[p + P] = trail
	t.check(ChunkMesher._near_top(pad, coff, cells, halfp, op, worn, p + P, false) == trail, "the level neighbour is as before")
	# One block up is a 1 m step: not looked at.
	var tall := p + 1 - P
	pad[tall] = trail
	pad[tall + P2] = trail
	t.check(ChunkMesher._near_top(pad, coff, cells, halfp, op, worn, tall, false) == -1, "a neighbour with a block on it (1 m up) isn't")
	# From a half block (at ph): a whole block beside it is 0.5 m higher.
	var ph := 9 + 9 * P + 9 * P2
	halfp[ph] = 1
	pad[ph] = ChunkMesher.SUBDIV
	coff[ph] = cells.size()
	for i in 8:
		cells.append(grass if i < 4 else VoxelDefs.AIR)
	pad[ph + 1] = trail
	t.check(ChunkMesher._near_top(pad, coff, cells, halfp, op, worn, ph + 1, true) == trail,
		"beside a half block's top, a whole block's top 0.5 m higher counts")
	# ... and a whole block under the air beside it is 0.5 m lower.
	pad[ph - 1 - P2] = trail
	t.check(ChunkMesher._near_top(pad, coff, cells, halfp, op, worn, ph - 1, true) == trail,
		"and a whole block's top 0.5 m lower")
	# The edge code now sees them: a grass top beside a lower trail half gets a non-zero code.
	var code := ChunkMesher._edge_code(pad, coff, cells, halfp, op, worn, p, grass, false)
	t.check(code > 0.0, "a grass top beside a trail across a half step gets a path edge")


static func _stones(t, a: GameAuthority) -> void:
	# Question 1041: only flint, chert, quartzite and quartz strike useful sparks.
	var sparks := {}
	for stone in ["chert", "flint", "quartzite", "quartz", "basalt", "obsidian"]:
		sparks[stone] = Sparks.strikes_sparks("pyrite", Gathering.stack_of("chert_nodule", stone, "sound"))
	t.check(sparks["chert"] and sparks["flint"] and sparks["quartzite"] and sparks["quartz"] and not sparks["basalt"] and not sparks["obsidian"],
		"flint, chert, quartzite and quartz strike sparks from pyrite; basalt and obsidian don't (%s)" % str(sparks))
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("chert_nodule", "obsidian", "sound"))
	t.check(not Sparks.has_striker(a, 1, "pyrite"), "an obsidian lump in the pack is no striker")
	a.give_stack(1, Quality.make_stack("chert_flake"))
	t.check(Sparks.has_striker(a, 1, "pyrite"), "a chert flake is")
	t._clear_inv()
	# Question 1040: obsidian edges cut faster; the other stones don't.
	var obs := Gathering.stack_of("chert_flake", "obsidian", "sound")
	var chert := Gathering.stack_of("chert_flake", "chert", "sound")
	t.check(is_equal_approx(ToolDefs.cut_speed(obs), 1.25) and is_equal_approx(ToolDefs.cut_speed(chert), 1.0)
		and ToolDefs.cut_speed(null) == 1.0, "an obsidian flake cuts 1.25 times faster, a chert one as before")
	var carve := {"tool": "carve", "seconds": 1.0}
	t.check(Crafting.strike_seconds(carve, "chert_flake", 50.0, 1.25) < Crafting.strike_seconds(carve, "chert_flake", 50.0),
		"carving or cutting cord goes faster with an obsidian edge")
	var knap := {"tool": "knap", "seconds": 1.0}
	t.check(is_equal_approx(Crafting.strike_seconds(knap, "hammerstone", 50.0, 1.25), Crafting.strike_seconds(knap, "hammerstone", 50.0)),
		"knapping isn't a cutting action: the edge speed doesn't apply")
	t.check(Butchery.swing_seconds("chert_flake", 50.0, 1.25) < Butchery.swing_seconds("chert_flake", 50.0),
		"butchery swings come quicker with an obsidian edge")
	var held := a.held_tool(1)
	t.check(held.size() == 3, "held_tool names the tool, its quality and its cut speed")
	# Question 1042: basalt and quartzite cobbles are hammerstones as good as granite ones.
	var granite := Quality.make_stack("hammerstone", 1, [{"material": "granite", "condition": "sound"}])
	for stone in ["basalt", "quartzite"]:
		var hs := Quality.make_stack("hammerstone", 1, [{"material": stone, "condition": "sound"}])
		t.check(float(hs["q"]) > 0.0 and absf(float(hs["q"]) - float(granite["q"])) < 15.0,
			"a %s cobble makes a hammerstone close to a granite one (%.0f against %.0f)" % [stone, float(hs["q"]), float(granite["q"])])
	var found := {}
	for k in 400:
		found[GenPlacement.cobble_stone(t.world.gen, "granite", k, 56, 1, 0, 0)] = true
	t.check(found.has("granite") and found.has("quartzite"), "some granite-share bank cobbles come up as quartzite (%s)" % str(found.keys()))
	t.check(GenPlacement.cobble_stone(t.world.gen, "limestone", 7, 56, 1, 0, 0) in ["limestone", "basalt"], "limestone cobbles stay limestone off the volcanic fields")
