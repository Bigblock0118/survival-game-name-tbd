extends RefCounted
## The hands working a piece in first person (CraftStance; Block's animation
## notes, 2026-12-28): they reach in and go back, each move goes its own way
## and ends where it began, and the struck piece jolts and settles.


static func run(t) -> void:
	var cam := Camera3D.new()
	var fb := ActionFeedback.new()
	fb.setup(cam)
	var st: CraftStance = fb.stance
	var moves: Array = (GameData.motions()["fp_craft"]["moves"] as Dictionary).keys()
	for move in ["cut", "slice", "tie", "fit", "mix", "rub", "heat"]:
		t.check(moves.has(move), "the hands have a move for %s" % move)
	t.check(not st.has_move("strike") and not st.has_move(""), "a hammer keeps the tool's swing")
	var shapes := {}
	for move in moves:
		st.stroke(move, 0.4)
		st.step(0.1)
		var at := st.transform
		t.check(not at.is_equal_approx(Transform3D.IDENTITY) and st.moving() == move, "%s moves the hand" % move)
		shapes["%.3v %.3v" % [at.origin, at.basis.get_euler()]] = true
		for i in 20:
			st.step(0.1)
		t.check(st.transform.is_equal_approx(Transform3D.IDENTITY) and st.moving() == "", "%s ends where it began" % move)
	t.check(shapes.size() == moves.size(), "no two moves look the same")
	for i in 20:
		st.step(0.1)
	st.keep(0.3)
	st.step(0.2)
	fb.carry.step(0.0)
	t.check(st.reached() > 0.9 and fb.carry.position.z < -0.08 and st.position.x < -0.15, "working a piece brings the hands in to it")
	for i in 20:
		st.step(0.1)
	fb.carry.step(0.0)
	t.check(st.reached() == 0.0 and fb.carry.work == Vector3.ZERO, "and they go back when the work stops")
	st.stroke("cut", 0.3, Vector3.ZERO, Basis.IDENTITY, false)
	st.step(0.1)
	t.check(st.reached() == 0.0, "a piece held up is not reached in for")
	var piece := Node3D.new()
	piece.position = Vector3(1, 2, 3)
	st.jolt(func() -> Node3D: return piece)
	st.step(0.06)
	var low := piece.position.y
	t.check(low < 1.998 and low > 1.99, "the struck piece jolts a few millimetres (%.4f)" % (2.0 - low))
	st.step(0.2)
	t.check(piece.position.is_equal_approx(Vector3(1, 2, 3)), "and settles where it lay")
	var target := {"kind": "entity", "id": -1, "position": Vector3(0, 0, -1)}
	t.check(fb.craft_swing("tie", {"ok": true, "pending": true}, target, 0.4), "a co-op client's stroke plays at once")
	t.check(not fb.craft_swing("tie", {"ok": false}, target, 0.4), "a refused swing keeps the usual hands")
	t.check(not fb.craft_swing("strike", {"ok": true, "pending": true}, target, 0.4), "so does a hammer's")
	piece.free()
	fb.free()
	cam.free()
