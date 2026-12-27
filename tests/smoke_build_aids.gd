extends RefCounted
## Smoke checks for the building review's round 2 aids (Block chose option B
## on question 95101, 2026-12-27): the open gaps of a leaking room are listed
## where they are (`Shelters.room_at` "gaps", drawn by `LeakMarkers`) and a
## placed beam says how much of its span it uses (`BuildHints.run_line`).
## Own file, found by the step finder: `t` is the smoke test.


static func run(t) -> void:
	print("-- building aids: leak marks and beam load")
	var site: Vector3i = t._find_flat_site(130, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the building aids")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_leaks(t, w, site)
	_beam_load(t, a, w, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


## A 4 x 4 earth hut with a flat roof and four one-block windows on four walls:
## a partial shelter whose four gaps are listed at the window blocks; shut, no
## marks.
static func _leaks(t, w: VoxelWorld, site: Vector3i) -> void:
	var f0 := site.y + 1
	for x in range(-3, 8):
		for z in range(-3, 8):
			for y in range(f0, f0 + 8):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var wall := VoxelDefs.CUT_DIRT
	for x in range(-1, 5):
		for z in range(-1, 5):
			var edge := x == -1 or x == 4 or z == -1 or z == 4
			for y in [f0, f0 + 1]:
				if edge:
					w.set_block(site.x + x, y, site.z + z, wall)
			w.set_block(site.x + x, f0 + 2, site.z + z, wall)
	var pos := Vector3(site.x + 1.5, f0, site.z + 1.5)
	var closed := Shelters.evaluate(w, pos)
	t.check(LeakMarkers.boxes_for(closed).is_empty(), "a closed room marks no gaps (%s)" % str(closed["class"]))
	var windows := [Vector3i(1, 1, -1), Vector3i(4, 1, 1), Vector3i(2, 1, 4), Vector3i(-1, 1, 2)]
	for p in windows:
		w.set_block(site.x + p.x, f0 + p.y, site.z + p.z, VoxelDefs.AIR)
	var st := Shelters.evaluate(w, pos)
	var gaps: Array = (st["room"] as Dictionary).get("gaps", [])
	t.check(st["class"] == "partial" and gaps.size() == 4 and int(st["room"]["openings"]) == 4,
		"four one-block windows leave a partial shelter with four listed gaps (%s, %d gaps)" % [st["class"], gaps.size()])
	var boxes := LeakMarkers.boxes_for(st)
	var at_windows := 0
	for p in windows:
		var cell := Vector3(site.x + p.x, f0 + p.y, site.z + p.z)
		for bx in boxes:
			if (bx as AABB).position == cell and (bx as AABB).size == Vector3.ONE:
				at_windows += 1
	t.check(boxes.size() == 4 and at_windows == 4, "the marks sit on the four window blocks (%d of 4)" % at_windows)
	t.check(str(st["next"]).contains("outlined in red"), "the HUD line says the gaps are outlined")
	for p in windows:
		w.set_block(site.x + p.x, f0 + p.y, site.z + p.z, wall)
	t.check(LeakMarkers.boxes_for(Shelters.evaluate(w, pos)).is_empty(), "shut again, the marks go")


## A beam between two piers: "held well" with room to spare, "near its limit"
## close to the span, "over its limit" beyond it.
static func _beam_load(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var f0 := site.y + 1
	for x in range(-2, 9):
		for z in range(-2, 4):
			for y in range(f0, f0 + 6):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var pa := Vector3i(site.x, f0 + 1, site.z)
	var pb := Vector3i(site.x + 4, f0 + 1, site.z)
	for y in [f0, f0 + 1]:
		w.set_block(pa.x, y, pa.z, VoxelDefs.CUT_DIRT)
		w.set_block(pb.x, y, pb.z, VoxelDefs.CUT_DIRT)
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
	var bm := w.get_block(b.x, b.y, b.z)
	var id := Beams.id_at(w, b)
	t.check(id >= 0 and a.beams.has(id), "the beam is a recorded run")
	if id < 0 or not a.beams.has(id):
		return
	var rec: Dictionary = a.beams[id]
	var line := BuildHints.run_line(a, bm, b)
	t.check(line.contains("spans") and line.ends_with("Held well"), "a beam well within its span reads 'held well' (%s)" % line)
	var span := float(rec["span_m"])
	rec["limit_m"] = span * 1.1
	t.check(BuildHints.run_line(a, bm, b).contains("Near its limit"), "a beam at 90% of its span is near its limit")
	rec["limit_m"] = span * 0.9
	t.check(BuildHints.run_line(a, bm, b).contains("Over its limit"), "a beam past its span is over its limit")
	t.check(BuildHints.run_line(a, VoxelDefs.DIRT, pa) == "", "ground and walls say nothing of spans")
