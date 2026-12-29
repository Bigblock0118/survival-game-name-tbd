extends RefCounted
## Smoke checks for crafting by hand moves (HandMoves, HandMoveModels; asked
## for by Block, 2026-12-28, questions 109101 to 109103): a stage has as many
## places as hits, a stroke works the place it was aimed at, a skipped wrap
## only costs quality, practice covers more places a stroke, and the piece's
## look and marks follow. A found step (tests/step_finder.gd).


static func run(t) -> void:
	print("-- Crafting by hand moves")
	_rules(t)
	_looks(t)
	_ground(t)
	_hide(t)
	_clay_looks(t)
	_clay(t)
	_hands(t)


static func _stack(item: String, q := 60.0) -> Dictionary:
	var st := Quality.make_stack(item)
	st["q"] = q
	return st


static func _rules(t) -> void:
	var did := []
	t.check(HandMoves.stroke(did, 5, 0, 1, true) == 0 and did == [0], "a stroke works the place aimed at")
	t.check(HandMoves.stroke(did, 5, 2, 1, true) == 1 and did == [0, 2], "skipping a wrap leaves one loose")
	t.check(HandMoves.stroke(did, 5, -1, 1, true) == 0 and did == [0, 2, 1], "a stroke with no place works the one left out")
	t.check(HandMoves.loose_of(did) == [2], "the wrap wound too early is the loose one (%s)" % str(HandMoves.loose_of(did)))
	t.check(HandMoves.stroke(did, 5, 3, 3, true) == 0 and did == [0, 2, 1, 3, 4], "a longer stroke stops at the last place (%s)" % str(did))
	var cut := []
	t.check(HandMoves.stroke(cut, 4, 2, 2, false) == 0 and cut == [2, 3] and HandMoves.next_spot(cut, 4) == 0, "cutting has no order to get wrong")
	t.check(HandMoves.refused(cut, 4, 2) and HandMoves.refused(cut, 4, 9) and not HandMoves.refused(cut, 4, 0) and not HandMoves.refused(cut, 4, -1),
		"a place already worked, or not on the piece, takes no stroke")
	t.check(HandMoves.pace(0.0) == 1 and HandMoves.pace(30.0) == 2 and HandMoves.pace(80.0) == 3, "practice covers two, then three places a stroke")
	t.check(HandMoves.done({}, 2, 5) == [0, 1], "hits made without places count from the first on")
	t.check(HandMoves.spot_of({"spot": 3}) == 3 and HandMoves.spot_of({}) == -1 and HandMoves.spot_of({"spot": "x"}) == -1, "a swing's place is a number or none")
	var worst: Array = HandMoves.quality_line({"rough": 99}, 0.0)
	t.check(HandMoves.quality_line({}, 0.0).is_empty() and float(worst[1]) >= 0.85, "however badly worked, the quality keeps most of itself (%s)" % str(worst))


## Every listed craft, at every stage and every number of places done.
static func _looks(t) -> void:
	var bad := PackedStringArray()
	var slow := 0
	for rid in HandMoves.cfg()["recipes"]:
		if HandMoves.craft(rid).has("clay"):
			continue   # _clay_looks
		if BuildSites.is_big(rid):
			continue   # smoke_build_sites aims at every place of these
		var r := GameData.recipe(rid)
		var ss := Crafting.stages(r)
		var e := Crafting.make_workpiece(_stack(str(r["input"])), Vector3(3, 5, 7), "ground")
		e["type"] = "workpiece"
		e["id"] = 12
		e["recipe"] = rid
		var last := 0
		for i in ss.size():
			var n := int(ss[i]["hits"])
			e["stage"] = i
			e.erase("spots")
			for h in n:
				e["hits"] = h
				var pts := HandMoveModels.spots(e)
				var xf := HandMoveModels.place(e)
				var nxt := HandMoves.next_spot(HandMoves.done(e, h, n), n)
				if pts.size() != n:
					bad.append("%s stage %d has %d places for %d hits" % [rid, i, pts.size(), n])
					break
				for k in range(1, n):
					if pts[k].distance_to(pts[k - 1]) < 0.02:
						bad.append("%s stage %d: places %d and %d are on top of each other" % [rid, i, k - 1, k])
				var eye := Vector3(3.4, 6.6, 8.2)
				var to := (xf * pts[nxt] - eye).normalized()
				var got := HandMoveModels.aim(e, xf, eye, to)
				if int(got.get("spot", -1)) != nxt:
					bad.append("%s stage %d: looking at place %d aims at %s" % [rid, i, nxt, str(got.get("spot", -1))])
				if not HandMoveModels.aabb(e).grow(0.02).has_point(xf * pts[nxt]):
					bad.append("%s stage %d: place %d is outside what can be aimed at" % [rid, i, nxt])
				var t0 := Time.get_ticks_usec()
				var m := HandMoveModels.mesh(e)
				var took := Time.get_ticks_usec() - t0
				# a slow one is timed again: a busy machine's pause isn't the
				# piece's own cost, and a slow piece is slow every time
				for again in (3 if took >= 20000 else 0):
					t0 = Time.get_ticks_usec()
					HandMoveModels.mesh(e)
					took = mini(took, Time.get_ticks_usec() - t0)
				slow = maxi(slow, took)
				var now := hash(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]) + hash(m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]) if m.get_surface_count() > 0 else 0
				var hd := HandMoveModels.head(e)
				now += hash(hd.get("xf", Transform3D.IDENTITY))
				if h > 0 and now == last:
					bad.append("%s stage %d: place %d changes nothing to see" % [rid, i, h - 1])
				last = now
	t.check(bad.is_empty(), "every craft's places can be aimed at, and each one changes the piece (%s)" % "; ".join(bad.slice(0, 6)))
	print("   slowest piece to draw: %d us" % slow)
	t.check(slow < 20000, "a piece is redrawn quickly after a stroke (%d us)" % slow)


static func _ground(t) -> void:
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {})
	a.players[1]["skills"] = {}
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = _stack("chert_flake", 50.0)
	a.give_stack(1, _stack("birch_bark"))
	for i in 2:
		a.give_stack(1, _stack("spruce_pitch"))
	var id := _lay(a, "stick", "pitch_torch")
	var e := a.entities.get_entity(id)
	t.check(HandMoves.applies(e), "a pitch torch is worked by hand moves")
	var r := _swing(t, a, id, 1)
	t.check(r.get("ok", false) and e["spots"] == [1] and int(e["hits"]) == 1 and str(r.get("move", "")) == "cut", "the split starts where it was aimed (%s)" % str(r))
	t.tick(5000)
	var wear := Durability.fraction(inv["hotbar"][0])
	r = _swing(t, a, id, 1)
	t.check(str(r.get("reason", "")) == "spot" and int(e["hits"]) == 1 and Durability.fraction(inv["hotbar"][0]) == wear, "the same place again does nothing and wears nothing")
	_swing(t, a, id, 0)
	t.check(int(e["stage"]) == 1 and int(e["hits"]) == 0 and not e.has("spots"), "both places worked: on to the wrap")
	_swing(t, a, id, 0)
	_swing(t, a, id, 2)
	_swing(t, a, id, 1)
	t.check(int(e["stage"]) == 2 and int(e.get("rough", 0)) == 1, "a wrap skipped and gone back to is one loose place (%d)" % int(e.get("rough", 0)))
	var lines := Crafting.mod_lines(e, ToolDefs.HAND, -1.0)
	t.check(lines.any(func(l): return str(l[0]) == "1 loose, thin or uneven place" and float(l[1]) < 1.0 and float(l[1]) > 0.95), "it shows as a small loss in the quality (%s)" % str(lines))
	var back = bytes_to_var(var_to_bytes(e))
	t.check(int(back["rough"]) == 1 and HandMoves.applies(back), "a half-worked piece is saved with its loose place")
	for i in 3:
		r = _swing(t, a, id, -1)
	t.check(r.get("completed", false) and str(r.get("output", {}).get("item", "")) == "pitch_torch", "a swing with no place works the next one, and the torch is made (%s)" % str(r))

	# Practice: two places a stroke, each worn and practised for.
	a.players[1]["skills"] = {}
	var kind := Skills.kind_of(Crafting.stages(GameData.recipe("fire_drill"))[0])
	a.players[1]["skills"][kind] = 200.0
	t.check(a.skill_level(1, kind) >= 45.0, "practised (%s %.0f)" % [kind, a.skill_level(1, kind)])
	var st := _stack("stick")
	id = _lay(a, "stick", "fire_drill", st)
	e = a.entities.get_entity(id)
	inv["hotbar"][0] = _stack("chert_flake", 50.0)
	r = _swing(t, a, id, 0)
	t.check(e.get("spots", []) == [0, 1] and int(e["hits"]) == 2, "a practised stroke works two places (%s)" % str(e.get("spots", [])))
	r = _swing(t, a, id, -1)
	t.check(int(e["hits"]) == 3, "a swing with no place (a machine's) still works one")
	a.entities.remove(id)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


## A hide: every patch scraped once is a clean hide; staying on a clean patch
## warns, then wears it thin, which costs a little quality (question 109103).
static func _hide(t) -> void:
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = _stack("scraper", 50.0)
	inv["hotbar"][1] = _stack("grass_brush", 50.0)
	var id := _lay(a, "hare_pelt", "scrape_hare")
	var e := a.entities.get_entity(id)
	t.check(HandMoves.applies(e) and str(HandMoves.stage_look(e)["look"]) == "scrape", "a hare pelt is scraped patch by patch")
	var said := []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	_swing(t, a, id, 0)
	var before := hash(HandMoveModels.mesh(e).surface_get_arrays(0)[Mesh.ARRAY_COLOR])
	_swing(t, a, id, 1, true)
	t.check(not e.has("over") and e["spots"] == [0, 1], "staying on a patch that isn't clean yet just scrapes it")
	_swing(t, a, id, 0, true)
	t.check(int(e.get("rough", 0)) == 0 and said.any(func(s): return str(s).contains("wears thin")), "a first stroke on a clean patch only warns (%s)" % str(said))
	_swing(t, a, id, 0, true)
	t.check(int(e.get("rough", 0)) == 1 and e.get("thin", []) == [0] and int(e["hits"]) == 2, "the next wears it thin (%s)" % str(e.get("thin", [])))
	t.check(hash(HandMoveModels.mesh(e).surface_get_arrays(0)[Mesh.ARRAY_COLOR]) != before, "and the thin patch shows")
	for i in 3:
		_swing(t, a, id, 0, true)
	t.check(int(e.get("rough", 0)) == 1, "a patch is worn thin only once (%d)" % int(e.get("rough", 0)))
	a.feedback.disconnect(hear)
	# The aim: open patches first, a clean one only when nothing else is near.
	var xf := HandMoveModels.place(e)
	var pts := HandMoveModels.spots(e)
	var eye: Vector3 = xf * pts[0] + Vector3(0.0, 1.5, 0.0)
	var got := HandMoveModels.aim(e, xf, eye, (xf * pts[0] - eye).normalized())
	t.check(int(got.get("spot", 0)) == -1 and int(got.get("over", -1)) == 0, "looking straight at a clean patch is staying on it (%s)" % str(got))
	for k in [2, 3]:
		_swing(t, a, id, k)
	inv["sel"] = 1
	t.check(int(e["stage"]) == 1 and not e.has("thin") and str(HandMoves.stage_look(e)["look"]) == "brush", "all scraped: on to brushing the fur")
	_swing(t, a, id, 0)
	_swing(t, a, id, 0, true)
	t.check(not e.has("over"), "brushing never wears it thin")
	var r := _swing(t, a, id, 1)
	t.check(r.get("completed", false), "and the pelt is done (%s)" % str(r.get("reason", "")))
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


## Clay formed the way a coil pot is (ClayForm): every piece of every craft can
## be aimed at from where a player stands, a click lays it and the next smooths
## it in, and each click changes what is seen.
static func _clay_looks(t) -> void:
	var bad := PackedStringArray()
	var slow := 0
	var eyes := [Vector3(3.3, 6.6, 8.1), Vector3(2.0, 6.6, 7.4), Vector3(3.2, 5.9, 5.8), Vector3(3.4, 6.6, 7.4)]   # standing, from another side, crouched, right over it
	for rid in HandMoves.cfg()["recipes"]:
		if not HandMoves.craft(rid).has("clay"):
			continue
		var r := GameData.recipe(rid)
		var e := Crafting.make_workpiece(_stack(str(r["input"])), Vector3(3, 5, 7), "ground")
		e.merge({"type": "workpiece", "id": 12, "recipe": rid}, true)
		for i in Crafting.stages(r).size():
			e.merge({"stage": i, "hits": 0, "lay": 0, "offs": []}, true)
			e.erase("side")
			if not ClayForm.applies(e):
				continue
			var n := ClayForm.total(e)
			var last := _seen(e)
			for k in n:
				var at := "%s stage %d piece %d" % [rid, i, k]
				e["hits"] = k
				e["lay"] = 0
				for eye: Vector3 in eyes:
					var c := ClayMoveModels.cell_at(e, eye, (ClayMoveModels.aim_point(e, eye) - eye).normalized())
					if ClayForm.refuse(e, c, true) != "" or ClayForm.off_of(c) != 0:
						bad.append("%s can't be laid from %s (piece %d, %d off)" % [at, str(eye), ClayForm.piece_of(c), ClayForm.off_of(c)])
					var lines := 0
					for m: Array in ClayMoveModels.marks(e, c, eye):
						lines += (m[0] as Array).size()
					if lines < 4 or lines > 170:
						bad.append("%s shows %d lines" % [at, lines])
				for lay in [1, 0]:
					if ClayForm.single(e) and lay == 1:
						continue
					e["lay"] = lay
					e["hits"] = k + 1 - lay
					var t0 := Time.get_ticks_usec()
					HandMoveModels.mesh(e)
					var took := Time.get_ticks_usec() - t0
					for again in (3 if took >= 40000 else 0):   # as in _pieces: not a busy machine's pause
						t0 = Time.get_ticks_usec()
						HandMoveModels.mesh(e)
						took = mini(took, Time.get_ticks_usec() - t0)
					slow = maxi(slow, took)
					var now := _seen(e)
					if now == last:
						bad.append("%s: %s changes nothing to see" % [at, "laying it" if lay == 1 else "smoothing it"])
					last = now
	t.check(bad.is_empty(), "every piece of clay can be laid and smoothed, and each click shows (%d wrong: %s)" % [bad.size(), "; ".join(bad.slice(0, 8))])
	t.check(slow < 40000, "clay is redrawn quickly after a click (%d us)" % slow)


static func _seen(e: Dictionary) -> int:
	var arr := HandMoveModels.mesh(e).surface_get_arrays(0)
	return hash([hash(arr[Mesh.ARRAY_VERTEX]), hash(arr[Mesh.ARRAY_COLOR])])


## Clay: a mud brick chopped, folded and pressed piece by piece, and a furnace
## lining built ring on ring, uneven where one is laid wide or not smoothed.
static func _clay(t) -> void:
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = _stack("chert_flake", 50.0)
	for it in ["clay", "sand", "cut_grass", "cut_grass"]:
		a.give_stack(1, _stack(it))
	var id := _lay(a, "clay", "wet_mud_brick")
	var e := a.entities.get_entity(id)
	t.check(ClayForm.applies(e) and ClayForm.single(e), "mud bricks are formed piece by piece, the grass chopped first")
	t.check(not _click(t, a, id, false).get("ok", false), "there is nothing to smooth while chopping")
	_click(t, a, id, true)
	_click(t, a, id, true)
	t.check(int(e["stage"]) == 1 and int(e["hits"]) == 0, "chopped with a click each: on to folding it together (stage %d)" % int(e["stage"]))
	t.check(not _click(t, a, id, false).get("ok", false), "nothing is laid yet, so right click does nothing")
	_click(t, a, id, true)
	t.check(int(e["lay"]) == 1 and int(e["hits"]) == 0, "left click folds it over")
	var r := _click(t, a, id, false)
	t.check(r.get("ok", false) and int(e["hits"]) == 1 and not e.has("lay"), "right click presses it down, and that is the hit (%s)" % str(r.get("reason", "")))
	for k in 3:
		_click(t, a, id, true)
		_click(t, a, id, false)
	t.check(int(e["stage"]) == 2 and int(e.get("rough", 0)) == 0, "four folds and it is one heap")
	r = {}
	for k in 2:
		_click(t, a, id, true)
		r = _click(t, a, id, false)
	t.check(r.get("completed", false) and str(r["output"]["item"]) == "wet_mud_brick",
		"pressed into bricks (%s)" % str(r.get("reason", "")))
	var fine := _lining(t, a, false)
	var poor := _lining(t, a, true)
	t.check(fine > 0.0 and poor > 0.0 and poor < fine and poor > fine * 0.7, "a wide ring and a seam make a poorer lining, never a lost one (%.1f, %.1f)" % [fine, poor])
	# A practised hand lays more with one click.
	a.players[1]["skills"] = {}
	t._clear_inv()
	for it in ["fireclay", "fireclay", "fireclay", "cut_grass", "cut_grass"]:
		a.give_stack(1, _stack(it))
	id = _lay(a, "fireclay", "unfired_furnace_lining")
	e = a.entities.get_entity(id)
	a.players[1]["skills"][Skills.kind_of(Crafting.current_stage(e))] = 100.0
	var many := HandMoves.pace(a.skill_level(1, Skills.kind_of(Crafting.current_stage(e))))
	_click(t, a, id, true)
	t.check(many > 1 and int(e.get("lay", 0)) == many, "practice lays %d pieces with one click (%d)" % [many, int(e.get("lay", 0))])
	a.entities.remove(id)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


## Builds a furnace lining and gives its quality; `badly` lays one ring wide
## and builds over it unsmoothed.
static func _lining(t, a: GameAuthority, badly: bool) -> float:
	a.players[1]["skills"] = {}
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = _stack("chert_flake", 50.0)
	for it in ["fireclay", "fireclay", "fireclay", "cut_grass", "cut_grass"]:
		a.give_stack(1, _stack(it))
	var id := _lay(a, "fireclay", "unfired_furnace_lining")
	var e := a.entities.get_entity(id)
	var r := {}
	var clicks := 0
	while a.entities.entities.has(id) and clicks < 60:
		clicks += 1
		var ring := str(HandMoves.stage_look(e)["look"]) == "raise"
		if badly and ring and int(e["hits"]) == 0 and ClayForm.waiting(e) == 0:
			r = _click(t, a, id, true, 3)
			t.check(r.get("mistake", false) and int(e["rough"]) == 1 and ClayForm.off_at(e, 0) == 3, "a ring laid wide of the gold is uneven (%s)" % str(r))
			_click(t, a, id, true)
			t.check(int(e["rough"]) == 2 and e["seams"] == [0] and int(e["hits"]) == 1 and int(e["lay"]) == 1, "laid over before it was smoothed, a seam stays (%s)" % str(e.get("seams")))
		if ring and ClayForm.waiting(e) == 1 and ClayForm.next(e) == ClayForm.total(e):
			t.check(_click(t, a, id, true).get("ok", false) == false, "with every ring laid only smoothing is left")
		r = _click(t, a, id, ClayForm.waiting(e) == 0)
		if a.entities.entities.has(id) and str(HandMoves.stage_look(e)["look"]) == "arch" and int(e.get("lay", 0)) == 1:
			t.check(e.has("side"), "the hole stays on the side it was cut from")
	return float(r.get("output", {}).get("q", 0.0)) if r.get("completed", false) else 0.0


## One click on clay, on the gold line or `off` columns wide of it.
static func _click(t, a: GameAuthority, id: int, lay: bool, off := 0) -> Dictionary:
	t.tick(5000)
	return a.request_craft_weave(1, id, ClayForm.cell(ClayForm.next(a.entities.get_entity(id)), off), lay)


static func _lay(a: GameAuthority, item: String, rid: String, st := {}) -> int:
	var pos: Vector3 = a.players[1]["pos"] + Vector3(0.8, 0.0, 0.0)
	var wp := Crafting.make_workpiece(_stack(item) if st.is_empty() else st, pos, "ground")
	wp["recipe"] = rid
	wp["type"] = "workpiece"
	return a.entities.add(wp)


static func _swing(t, a: GameAuthority, id: int, spot: int, over := false) -> Dictionary:
	t.tick(5000)
	var tgt := {"kind": "entity", "id": id}
	if over:
		tgt["over"] = true
	if spot >= 0:
		tgt["spot"] = spot
	return a.request_swing(1, tgt)


static func _hands(t) -> void:
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}   # a beginner: one place a stroke, whatever the steps before taught
	t._clear_inv()
	var inv := a.inventory(1)
	inv["offhand"][0] = _stack("stone_axe_head", 70.0)
	inv["hotbar"][0] = _stack("haft", 60.0)
	inv["sel"] = 0
	inv["hotbar"][3] = _stack("chert_flake", 50.0)
	var p := HandAssembly.moving_piece(a, 1)
	t.check(str(p.get("recipe", "")) == "hafted_stone_axe" and int(p["n"]) == 4 and str(p["tool"]) == "chert_flake" and str(p["src"]["item"]) == "stone_axe_head",
		"the head and haft held show as the axe being carved (%s)" % str(p.get("recipe", "")))
	t.check(HandAssembly.hint_text(a, 1).contains("Look over the marks"), "the hint says how to move the hand (\"%s\")" % HandAssembly.hint_text(a, 1))
	var r := _work(t, a, 2)
	t.check(r.get("ok", false) and HandAssembly.moving_piece(a, 1)["spots"] == [2], "the third notch is cut first (%s)" % str(r))
	t.check(str(_work(t, a, 2).get("reason", "")) == "spot", "the same notch again does nothing")
	for k in [0, 1, 3]:
		_work(t, a, k)
	p = HandAssembly.moving_piece(a, 1)
	t.check(int(p["stage"]) == 1 and p["spots"] == [] and p["worked"] == [0], "then the head is seated (%s)" % str(p))
	_work(t, a, 0)
	r = _work(t, a, 1)
	t.check(r.has("piece"), "seated: an unfinished axe (%s)" % str(r))
	inv["offhand"][0] = _stack("cordage", 55.0)
	p = HandAssembly.moving_piece(a, 1)
	t.check(int(p["stage"]) == 3 and int(p["n"]) == 5 and p["worked"] == [0, 1], "with cordage it is bound, the glue left out (%s)" % str(p))
	for k in [0, 1, 3]:
		_work(t, a, k)
	var box := HandMoveHints.hands(HandAssembly.moving_piece(a, 1))
	t.check(str(box[0]).contains("step 4 of 4") and str(box[1]).contains("1 loose") and (box[2] as Array).size() == 1,
		"the box over the hands is short and tells of the loose wrap (%s)" % str(box))
	for k in [2, 4]:
		r = _work(t, a, k)
	t.check(r.get("completed", false) and str(r["output"]["item"]) == "hafted_stone_axe", "five turns of cord finish the axe (%s)" % str(r.get("reason", "")))
	t._clear_inv()
	# The same axe with no wrap skipped comes out a little better.
	inv["offhand"][0] = _stack("stone_axe_head", 70.0)
	inv["hotbar"][0] = _stack("haft", 60.0)
	inv["hotbar"][3] = _stack("chert_flake", 50.0)
	for k in [0, 1, 2, 3, 0, 1]:
		_work(t, a, k)
	inv["offhand"][0] = _stack("cordage", 55.0)
	var good := {}
	for k in 5:
		good = _work(t, a, k)
	t.check(good.get("completed", false) and float(good["output"]["q"]) > float(r["output"]["q"]) and float(r["output"]["q"]) > float(good["output"]["q"]) * 0.9,
		"wound in order it is a little better (%.1f, skipped %.1f)" % [float(good.get("output", {}).get("q", 0.0)), float(r["output"]["q"])])

	# The view that holds the piece up: the hand starts on the work and moves.
	var v := HandJoinView.new()
	var fb := ActionFeedback.new()
	var cam := Camera3D.new()
	t.root.add_child(cam)
	cam.add_child(fb)
	fb.setup(cam)
	cam.add_child(v)
	t._clear_inv()
	inv["offhand"][0] = _stack("stone_axe_head", 70.0)
	inv["hotbar"][0] = _stack("haft", 60.0)
	inv["hotbar"][3] = _stack("chert_flake", 50.0)
	v.step(a, 1, true, fb, 0.02)
	t.check(v.working() and v.spot() == 0, "holding R holds the piece up with the hand on the first place (%d)" % v.spot())
	var xf := v.place()
	var pts := HandMoveModels.spots(v.piece)
	var seen := {}
	for i in 60:
		var here := v.hand_at()
		v.nudge(Vector2(0.004, 0.0))
		v.step(a, 1, true, fb, 0.02)
		seen[v.spot()] = here
	t.check(seen.has(1) and seen.has(2) and seen.has(3), "moving the hand along the haft crosses the other places (%s, %s)" % [str(seen.keys()), str(xf * pts[3])])
	v.step(a, 1, false, fb, 0.02)
	t.check(not v.working() and v.spot() == -1, "letting go of R puts it away")
	cam.queue_free()
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


static func _work(t, a: GameAuthority, spot: int) -> Dictionary:
	t.tick(5000)
	return a.request_hand_work(1, spot)
