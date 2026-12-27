extends RefCounted
## Smoke checks for the "what would fall" prediction (WhatIf; the building
## review's round 2, option A): it names what a take-down brings down, agrees
## with what really falls, and leaves the world as it was.
## Own file, found by the step finder: `t` is the smoke test.


static func run(t) -> void:
	print("-- what would fall")
	var site: Vector3i = t._find_flat_site(130, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the what-if checks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_stack(t, a, w, site)
	_beam(t, a, w, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


## What taking a block away does: every cell of it is looked at again.
static func _disturb(a: GameAuthority, b: Vector3i) -> void:
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))


static func _flatten(w: VoxelWorld, site: Vector3i, x0: int, x1: int, z0: int, z1: int, h: int) -> void:
	for x in range(x0, x1):
		for z in range(z0, z1):
			for y in range(site.y + 1, site.y + 1 + h):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)


## Three stone blocks stacked: the bottom one taken away would bring the two
## above down; the top one alone brings nothing. The prediction is read-only.
static func _stack(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_flatten(w, site, -3, 10, -3, 5, 8)
	a.settle_all()
	var stone := BlockRegistry.states_of_type("stone_block")[0]
	var base := Vector3i(site.x + 8, site.y + 1, site.z)
	for i in 3:
		w.set_block(base.x, base.y + i, base.z, stone)
	var edits := w.edit_count
	var before := w.get_block(base.x, base.y + 1, base.z)
	var low := WhatIf.fall_if_removed(a, base)
	t.check(int(low["tally"].get("stone_block", 0)) == 2, "taking the bottom stone block down also brings down the two above (%s)" % str(low["tally"]))
	t.check(WhatIf.line(low).contains("stone block"), "the line names them (%s)" % WhatIf.line(low))
	var top := WhatIf.fall_if_removed(a, base + Vector3i(0, 2, 0))
	t.check((top["tally"] as Dictionary).is_empty() and WhatIf.line(top) == "", "the top block alone brings nothing down")
	t.check(w.edit_count == edits and w.get_block(base.x, base.y + 1, base.z) == before, "the prediction changed nothing in the world")
	# The real thing agrees.
	w.set_block(base.x, base.y, base.z, VoxelDefs.AIR)
	_disturb(a, base)
	for _i in 6:
		a.settle_all()
	var left := 0
	for i in range(1, 3):
		if w.get_block(base.x, base.y + i, base.z) == stone:
			left += 1
	t.check(left == 0, "really taking it down does bring the two above down (%d left)" % left)
	for i in 3:
		w.set_block(base.x, base.y + i, base.z, VoxelDefs.AIR)


## A beam between two piers: either pier taken away brings the beam down; a
## pier that is not under it brings nothing.
static func _beam(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_flatten(w, site, -2, 9, -2, 4, 6)
	var f0 := site.y + 1
	var pa := Vector3i(site.x, f0 + 1, site.z)
	var pb := Vector3i(site.x + 4, f0 + 1, site.z)
	for y in [f0, f0 + 1]:
		w.set_block(pa.x, y, pa.z, VoxelDefs.CUT_DIRT)
		w.set_block(pb.x, y, pb.z, VoxelDefs.CUT_DIRT)
	w.set_block(site.x + 7, f0, site.z + 2, VoxelDefs.CUT_DIRT)
	a.settle_all()
	t._clear_inv()
	t._stand(Vector3(site.x + 2.5, f0, site.z + 2.5))
	a.give_stack(1, t._beam_stack("hewn_beam", 8, "oak", "seasoned"))
	t._select("hewn_beam")
	var side: Dictionary = t._side_target(pa, Vector3i(1, 0, 0), 0.85)
	side["beam_pitch"] = ""
	var r := a.request_place(1, t._addr_of("hewn_beam"), side)
	t.check(r.get("ok", false), "laid a beam between the piers (%s)" % str(r.get("reason", "")))
	var b := Vector3i(pa.x + 1, pa.y, pa.z)
	var id := Beams.id_at(w, b)
	if id < 0 or not a.beams.has(id):
		t.check(false, "the beam is a recorded run")
		return
	var count := (a.beams[id]["blocks"] as Array).size()
	var n_beams := a.beams.size()
	var res := WhatIf.fall_if_removed(a, pa + Vector3i(0, 0, 0))
	t.check(int(res["tally"].get("hewn_beam", 0)) >= 1, "taking a pier away would bring the beam down (%s)" % str(res["tally"]))
	t.check(a.beams.size() == n_beams and Beams.id_at(w, b) == id and count > 0, "the prediction left the beam where it was")
	var away := WhatIf.fall_if_removed(a, Vector3i(site.x + 7, f0, site.z + 2))
	t.check((away["tally"] as Dictionary).is_empty(), "a block that holds nothing up brings nothing down")
	var shown := WhatIf.fall_if_removed(a, b)
	t.check((shown["tally"] as Dictionary).is_empty(), "the beam itself, taken down, brings nothing more (%s)" % str(shown["tally"]))
	_load_colours(t, a, w, id, b, Vector3(site.x + 2.5, f0, site.z + 2.5))
	# The target line comes from the same prediction, once for each edit.
	var bm := w.get_block(pa.x, pa.y, pa.z)
	t.check(BuildHints.fall_line(a, bm, pa).contains("hewn beam") or BuildHints.fall_line(a, bm, pa).contains("Hewn beam"), "the target box says the pier holds the beam up (%s)" % BuildHints.fall_line(a, bm, pa))
	t.check(BuildHints.fall_line(a, VoxelDefs.DIRT, pa) == "", "plain ground says nothing")
	# The real thing agrees.
	w.set_block(pa.x, pa.y, pa.z, VoxelDefs.AIR)
	_disturb(a, pa)
	for _i in 6:
		a.settle_all()
	t.check(not a.beams.has(id), "really taking the pier away brings the beam down")


## The load colours: green well within the span, amber near it, red past it;
## the aimed run, or every run near you while you hold a beam.
static func _load_colours(t, a: GameAuthority, w: VoxelWorld, id: int, b: Vector3i, near: Vector3) -> void:
	var rec: Dictionary = a.beams[id]
	var span := float(rec["span_m"])
	var limit := float(rec["limit_m"])
	var aim := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2, b.z * 2)}
	var marks := LoadMarkers.plan(a, "", aim, near)
	t.check(marks.size() == (rec["blocks"] as Array).size() and marks[0][1] == "ok", "aiming at a beam marks its blocks, green when well within its span (%d marks)" % marks.size())
	t.check(LoadMarkers.plan(a, "", {}, near).is_empty(), "no aim and nothing held marks nothing")
	t.check(LoadMarkers.plan(a, "hewn_beam", {}, near).size() == marks.size(), "holding a beam marks the beams near you")
	t.check(LoadMarkers.plan(a, "hewn_beam", {}, near + Vector3(100, 0, 0)).is_empty(), "and not the ones far away")
	t.check(LoadMarkers.plan(a, "stick", {}, near).is_empty(), "holding something else marks nothing")
	rec["limit_m"] = span * 1.1
	t.check(LoadMarkers.level_of(rec) == "amber", "at 90% of its span it is amber")
	rec["limit_m"] = span * 0.9
	t.check(LoadMarkers.level_of(rec) == "red", "past its span it is red")
	rec["limit_m"] = limit
