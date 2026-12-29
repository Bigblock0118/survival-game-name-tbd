extends RefCounted
## Smoke checks for pitch, tar, paint, bark vessels and glued shafts worked by
## hand (SlabMoveModels, VesselMoveModels, HaftMoveModels; plan approved by
## Block, 2026-12-28): resin needs the fire and scorches only when a shining
## lump is worked again, a place off the gold or skipped costs a little quality
## and never the piece, and each craft still gives what it gave. How every
## place looks and is aimed at: tests/smoke_hand_moves.gd. A found step.

const H := preload("res://tests/smoke_hand_moves.gd")


static func run(t) -> void:
	print("-- Pitch, paint, bark and glue by hand")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	_listed(t)
	_pitch(t, a)
	_turned(t)
	_paint(t, a)
	_tar(t, a)
	_bark(t, a)
	_arrow(t, a)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


static func _fresh(t, a: GameAuthority, items: Array) -> void:
	a.players[1]["skills"] = {}   # a beginner: one place a click
	t._clear_inv()
	a.inventory(1)["sel"] = 0
	a.inventory(1)["hotbar"][0] = H._stack("chert_flake", 50.0)
	for it in items:
		a.give_stack(1, H._stack(it))


static func _listed(t) -> void:
	var missing := PackedStringArray()
	for rid in ["spruce_pitch", "ochre_pitch", "wax_pitch", "resin_salve", "birch_tar", "white_paint", "red_paint", "green_paint", "black_paint",
			"bark_box", "bark_container", "bark_tub", "bark_bucket", "log_pail", "arrow", "dart", "sickle", "incisor_chisel"]:
		if HandMoves.craft(rid).is_empty():
			missing.append(rid)
	t.check(missing.is_empty(), "all 18 crafts are worked by hand (missing: %s)" % ", ".join(missing))
	t.check(ClayForm.how_to("red_paint") != ClayForm.how_to("cob") and ClayForm.how_to("red_paint").contains("stone"), "picking a paint tells how a stone is worked, not clay")


static func _pitch(t, a: GameAuthority) -> void:
	_fresh(t, a, ["spruce_resin", "wood_ash"])
	var id := H._lay(a, "spruce_resin", "spruce_pitch")
	var e := a.entities.get_entity(id)
	var r := H._click(t, a, id, true)
	t.check(not r.get("ok", false) and int(e["hits"]) == 0, "resin doesn't melt with no fire by it (%s)" % str(r.get("reason", "")))
	var fid := a.entities.add({"type": "fire", "pos": (e["pos"] as Vector3) + Vector3(0.7, 0, 0), "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [], "fuel": []}, true)
	e.erase("warm")
	r = H._click(t, a, id, true)
	t.check(r.get("ok", false) and int(e["hits"]) == 1 and str(r.get("move", "")) == "heat", "beside a fire a click pushes one lump to it (%s)" % str(r.get("reason", "")))
	var to_fire := HandMoveModels.place(e).basis.inverse() * Vector3(1, 0, 0)
	var warm := Vector3(0, 0, 1).rotated(Vector3.UP, -PI * 0.5 * int(e.get("warm", 0)))
	t.check(e.has("warm") and warm.dot(to_fire) > 0.65, "the stone's warm side is where the fire is (%.2f)" % warm.dot(to_fire))
	var said := []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	var shining := ClayForm.cell(0, 0)
	t.check(ClayForm.done_at(e, shining) == 0 and str(HandMoveHints.ground(e, shining)[2][0][1]).contains("scorches"), "looking at a shining lump, the box warns")
	t.tick(5000)
	a.request_craft_weave(1, id, shining, true)
	t.check(int(e.get("rough", 0)) == 0 and said.any(func(s): return str(s).contains("shines already")), "one click on it only warns (%s)" % str(said))
	t.tick(5000)
	a.request_craft_weave(1, id, shining, true)
	a.feedback.disconnect(hear)
	t.check(int(e.get("rough", 0)) == 1 and e.get("thin", []) == [0] and int(e["hits"]) == 1, "a second scorches it: a little quality, no lump lost")
	for k in 3:
		H._click(t, a, id, true)
	t.check(int(e["stage"]) == 1 and not e.has("thin"), "all four shine: on to the ash")
	a.entities.remove(fid)
	r = H._click(t, a, id, true)
	t.check(not r.get("ok", false) and int(e.get("lay", 0)) == 0, "with the fire gone it can't be stirred")
	fid = a.entities.add({"type": "fire", "pos": (e["pos"] as Vector3) + Vector3(0.7, 0, 0), "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [], "fuel": []}, true)
	for k in 3:
		H._click(t, a, id, true)
		r = H._click(t, a, id, false)
	t.check(r.get("completed", false) and str(r["output"]["item"]) == "spruce_pitch", "folded in, it is spruce pitch (%s)" % str(r.get("reason", "")))
	t.check(is_equal_approx(float(r.get("output", {}).get("poor", 0.0)), 0.1), "with a lump scorched it is a poor batch (%s)" % str(r.get("output", {}).get("poor")))
	a.entities.remove(fid)


## Every place can be aimed at whichever side the fire is on.
static func _turned(t) -> void:
	var bad := PackedStringArray()
	for rid in ["spruce_pitch", "resin_salve", "birch_tar"]:
		var r := GameData.recipe(rid)
		for warm in [1, 2, 3]:
			var e := Crafting.make_workpiece(H._stack(str(r["input"])), Vector3(3, 5, 7), "ground")
			e.merge({"type": "workpiece", "id": 12, "recipe": rid, "warm": warm}, true)
			for i in Crafting.stages(r).size():
				e["stage"] = i
				for k in ClayForm.total(e):
					e["hits"] = k
					var eye := Vector3(3.3, 6.6, 8.1)
					var c := ClayMoveModels.cell_at(e, eye, (ClayMoveModels.aim_point(e, eye) - eye).normalized())
					if ClayForm.refuse(e, c, true) != "" or ClayForm.off_of(c) != 0 or ClayForm.piece_of(c) != k:
						bad.append("%s warm %d stage %d piece %d" % [rid, warm, i, k])
	t.check(bad.is_empty(), "it can be worked with the fire on any side (%s)" % "; ".join(bad.slice(0, 6)))


static func _paint(t, a: GameAuthority) -> void:
	var made := []
	for off in [0, 3]:
		_fresh(t, a, ["animal_fat"])
		var id := H._lay(a, "ochre_powder", "red_paint")
		var e := a.entities.get_entity(id)
		for k in 3:
			H._click(t, a, id, true)
		t.check(int(e["hits"]) == 3 and int(e.get("rough", 0)) == 0, "three rounds ground on the ring")
		var r := H._click(t, a, id, true, off)   # the last round, on the ring or wide of it
		t.check(r.get("completed", false) and str(r["output"]["item"]) == "red_paint", "four rounds make paint (%s)" % str(r.get("reason", "")))
		made.append(r.get("output", {}))
	t.check(not made[0].has("poor") and float(made[1].get("poor", 0.0)) > 0.0, "the last round wide of the ring leaves streaks: a poor batch (%s)" % str(made[1].get("poor")))
	t.check(Inventory.label(made[1]).contains("poor batch") and not Inventory.label(made[0]).contains("poor batch"), "and its name says so (%s)" % Inventory.label(made[1]))
	t.check(not Inventory.same_kind(made[0], made[1]) and Inventory.same_kind(made[1], made[1].duplicate(true)), "poor and good paint stay in stacks of their own")
	_poor_uses(t, a, made)


## What a poor batch costs where it is used: never more than having none.
static func _poor_uses(t, a: GameAuthority, paints: Array) -> void:
	var good := {"item": "spruce_pitch", "count": 1}
	var fair := {"item": "spruce_pitch", "count": 1, "poor": 0.1}
	var worst := {"item": "spruce_pitch", "count": 1, "poor": 0.2}
	t.check(PoorBatch.glue(1.08, [good]) == 1.08 and PoorBatch.glue(1.08, [good, fair]) < 1.08 and PoorBatch.glue(1.08, [fair]) > 1.0
		and is_equal_approx(PoorBatch.glue(1.08, [worst]), 1.0), "poor pitch glues with less of its bonus, never worse than none")
	var healed := []
	for w in [1.0, PoorBatch.worth(worst)]:
		var v := {"health": 40.0}
		Remedies.use(v, "resin_salve", 50.0, w)
		healed.append(Remedies.mend_left(v))
	t.check(healed[1] < healed[0] and healed[1] > healed[0] * 0.7, "a poor salve heals a little less (%.1f, %.1f)" % [healed[0], healed[1]])
	var b := Vector3i((a.players[1]["pos"] as Vector3).floor()) + Vector3i(1, 1, 0)
	var was := a.world.get_block(b.x, b.y, b.z)
	var up := b + Vector3i.UP
	var was_up := a.world.get_block(up.x, up.y, up.z)
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.LIMESTONE)
	a.world.set_block(up.x, up.y, up.z, VoxelDefs.AIR)
	var shown := []
	for st in paints:
		t._clear_inv()
		a.inventory(1)["hotbar"][0] = (st as Dictionary).duplicate(true)
		var r := Paint.apply(a, 1, "hotbar:0", {"kind": "voxel", "micro": b * 2 + Vector3i(0, 1, 0), "normal": Vector3i.UP, "mark": "hand"})
		var m: Array = Paint.marks_at(a, b).get(str(Paint.face_of(Vector3i.UP)), Paint.marks_at(a, b).get(Paint.face_of(Vector3i.UP), []))
		shown.append(Paint.strength(a.world, b, Paint.face_of(Vector3i.UP), m, a.clock.hours + 500.0) if r.get("ok", false) else -1.0)
	t.check(shown[0] == 1.0 and shown[1] > 0.3 and shown[1] < 0.9, "streaky paint leaves a fainter mark that still lasts (%s)" % str(shown))
	a.world.set_block_data(b, "paint", {}, a.clock.hours)
	a.world.set_block(b.x, b.y, b.z, was)
	a.world.set_block(up.x, up.y, up.z, was_up)


static func _tar(t, a: GameAuthority) -> void:
	_fresh(t, a, ["birch_bark", "birch_bark", "birch_bark", "birch_bark", "birch_bark", "birch_bark", "birch_bark"])
	var id := H._lay(a, "birch_bark", "birch_tar")
	var e := a.entities.get_entity(id)
	var r := {}
	for k in 3:
		r = H._click(t, a, id, true)
	t.check(int(e["stage"]) == 1, "three rolls of bark, a click each (%s)" % str(r.get("reason", "")))
	r = H._click(t, a, id, true)
	t.check(not r.get("ok", false), "tar needs a fire")
	r = H._click(t, a, id, true, 3)
	t.check(int(e.get("rough", 0)) == 0 and not e.has("offs"), "and a refused click costs nothing")
	var fid := a.entities.add({"type": "fire", "pos": (e["pos"] as Vector3) + Vector3(0, 0, 0.7), "stage": "embers", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [], "fuel": []}, true)
	r = H._click(t, a, id, true, 3)
	t.check(r.get("ok", false) and int(e.get("rough", 0)) == 1 and e.get("offs", []) == [3], "a strip not scraped to its ends leaves tar behind (%s)" % str(e.get("offs")))
	for k in 9:
		r = H._click(t, a, id, true)
	t.check(r.get("completed", false) and str(r["output"]["item"]) == "birch_tar", "ten strips scraped are birch tar (%s)" % str(r.get("reason", "")))
	a.entities.remove(fid)


static func _bark(t, a: GameAuthority) -> void:
	var qs := []
	for sealed in [true, false]:
		_fresh(t, a, ["birch_bark", "root_lashing", "root_lashing"] + (["spruce_pitch"] if sealed else []))
		var id := H._lay(a, "birch_bark", "bark_container")
		var e := a.entities.get_entity(id)
		var r := {}
		for k in 3:
			r = H._swing(t, a, id, k)
		for k in 3:
			r = H._swing(t, a, id, k)
		t.check(int(e["stage"]) == 2 and int(e.get("rough", 0)) == 0, "folded up and pierced (stage %d, %s)" % [int(e["stage"]), str(r.get("reason", ""))])
		for k in ([0, 1, 2, 3] if sealed else [0, 2, 1, 3]):
			r = H._swing(t, a, id, k)
		if sealed:
			t.check(int(e["stage"]) == 3, "stitched round: on to the pitch")
			a.request_craft_orient(1, id, Workpieces.APPLY)   # yes to the optional sealing
			for k in 3:
				r = H._swing(t, a, id, k)
		else:
			t.check(not r.get("completed", false) and Workpieces.asks(a, 1, e), "with no pitch it still asks before the sealing is left out")
			for k in Workpieces.SKIP_N:
				r = H._swing(t, a, id, -1)
		t.check(r.get("completed", false) and str(r["output"]["item"]) == "bark_container", "a bark container%s (%s)" % [", sealed" if sealed else " with no pitch at hand", str(r.get("reason", ""))])
		qs.append(r.get("output", {}))
	t.check(float(qs[1].get("q", 0.0)) < float(qs[0].get("q", 0.0)) and float(qs[1].get("q", 0.0)) > float(qs[0].get("q", 0.0)) * 0.8,
		"a stitch skipped makes it a little poorer, never lost (%.1f, %.1f)" % [float(qs[0].get("q", 0.0)), float(qs[1].get("q", 0.0))])


## An arrow is put together held up in the hands, as the stone axe is.
static func _arrow(t, a: GameAuthority) -> void:
	_fresh(t, a, [])
	var inv := a.inventory(1)
	inv["hotbar"][0] = H._stack("withies", 60.0)
	inv["offhand"][0] = H._stack("arrowhead", 60.0)
	inv["hotbar"][3] = H._stack("chert_flake", 50.0)
	var p := HandAssembly.moving_piece(a, 1)
	t.check(str(p.get("recipe", "")) in ["arrow", "dart"] and HandMoveModels.spots(p).size() == int(p["n"]), "a shoot and an arrowhead are held up to be worked (%s)" % str(p.get("recipe", "")))
	var r := {}
	for k in int(p.get("n", 0)):
		r = H._work(t, a, k)
	p = HandAssembly.moving_piece(a, 1)
	t.check(int(p.get("stage", -1)) == 1 and p.get("spots", [0]) == [], "scraped straight: the head is seated next (%s)" % str(r))
