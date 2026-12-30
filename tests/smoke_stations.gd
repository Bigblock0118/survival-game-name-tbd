extends RefCounted
## Smoke checks for the stations worked place by place (docs/design/
## stations-by-hand.md; Block, 2026-12-29): the mortar, crushing stone, quern
## and threshing floor (StationWork, StationMarks), tossing with the wind
## (WindToss) and the rest while spinning (SpinRhythm). Run from smoke_test.gd
## with `t` = the smoke test.

const SITE := Vector3(0, 0, 0)


static func run(t) -> void:
	print("-- stations worked place by place")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var kept: Dictionary = p.duplicate(true)
	var frozen := a.survival_frozen
	a.survival_frozen = true
	t._clear_inv()
	var at: Vector3 = p["pos"]
	_places(t)
	_mortar(t, a, at)
	_stone(t, a, at)
	_quern(t, a, at)
	_floor(t, a, at)
	_practice(t, a, at)
	_wind(t)
	_spin(t, a)
	_wheel(t, a, at)
	_looks(t)
	_hints(t)
	for k in kept:
		p[k] = kept[k]
	a.survival_frozen = frozen


static func _station(a: GameAuthority, at: Vector3, d: Dictionary) -> Dictionary:
	var e := {"type": Pounding.TYPE, "pos": at + Vector3(0, 0, 1.2), "yaw": 0.0, "stack": {}, "heap": [], "work": {}}
	e.merge(d, true)
	return a.entities.get_entity(a.entities.add(e, true))


static func _hold(t, a: GameAuthority, item: String) -> void:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack(item, 1))
	t._select(item)


static func _hit(t, a: GameAuthority, e: Dictionary, spot := -1) -> Dictionary:
	t.tick(3000)
	var target := {"kind": "entity", "id": int(e["id"]), "position": e["pos"]}
	if spot >= 0:
		target["spot"] = spot
	return a.request_swing(1, target)


static func _stack(item: String, n: int) -> Dictionary:
	return Quality.make_stack(item, n)


static func _count(heap: Array, item: String) -> int:
	var n := 0
	for st: Dictionary in heap:
		n += int(st["count"]) if st["item"] == item else 0
	return n


## Every station: each place can be reached in some order, and a round ends.
static func _places(t) -> void:
	var bad := []
	for s: String in StationWork.PLACES:
		for many: bool in [true, false]:
			var e := _loose(s, 8 if many else 1)
			var n := 0
			while not StationWork.open(e).is_empty() and n < 20:
				StationWork.mark(e)
				n += 1
			if n != StationWork.places(e).size() or n == 0:
				bad.append([s, many, n])
			StationWork.settle(e)
			if e.has("spots"):
				bad.append([s, "not settled"])
	t.check(bad.is_empty(), "on every station the places can all be worked and the round starts over (%s)" % str(bad))


static func _loose(s: String, n: int) -> Dictionary:
	if s == StationWork.MORTAR:
		return {"type": "mortar", "pos": SITE, "load": _stack("acorns", n), "done": [], "work": 0.0, "stack": _stack("mortar_stone", 1)}
	var item := str({Pounding.FLOOR: "einkorn_ears", Pounding.STONE: "rubble", Pounding.QUERN: "acorns"}[s])
	if s == Pounding.STONE:
		item = "bone"
	return {"type": Pounding.TYPE, "kind": s, "pos": SITE, "yaw": 0.0, "heap": [_stack(item, n)], "work": {},
		"stack": {} if s == Pounding.FLOOR else _stack(s, 1)}


static func _mortar(t, a: GameAuthority, at: Vector3) -> void:
	var e := _station(a, at, _loose(StationWork.MORTAR, 2).merged({"pos": at + Vector3(0, 0, 1.2)}, true))
	_hold(t, a, "hammerstone")
	var need := ceili(Mortars.work_needed("acorns") / Quality.tool_speed(float(Inventory.held(a.inventory(1)).get("q", 50.0))) - 0.001)
	var r := _hit(t, a, e, 2)
	t.check(r.get("ok", false) and StationWork.done(e) == [2], "a stroke at a lump breaks that lump (%s)" % str(r))
	var work := float(e["work"])
	r = _hit(t, a, e, 2)
	t.check(not r.get("ok", true) and str(r.get("reason", "")) == "spot" and float(e["work"]) == work, "a stroke at a broken lump does nothing")
	var n := 1
	while (e["done"] as Array).is_empty() and n < 40:
		_hit(t, a, e)
		n += 1
	t.check(n == need, "a portion of acorns takes as many strokes as ever (%d of %d)" % [n, need])
	while Mortars.loaded(e) > 0 and n < 80:
		_hit(t, a, e)
		n += 1
	t.check(not e.has("spots") and _count(e["done"], "acorn_grits") == 2, "two portions in, two out, and no lumps kept when it is empty")
	a.entities.remove(int(e["id"]))


static func _stone(t, a: GameAuthority, at: Vector3) -> void:
	var e := _station(a, at, _loose(Pounding.STONE, 6).merged({"pos": at + Vector3(0, 0, 1.2)}, true))
	_hold(t, a, "stone_maul")
	t.check(StationWork.open(e) == [0, 1], "the crushing stone starts with its big pieces")
	var r := _hit(t, a, e, 2)
	t.check(str(r.get("reason", "")) == "spot", "a small piece isn't there before the big one is split")
	_hit(t, a, e, 0)
	t.check(StationWork.open(e) == [1, 2, 3], "a big piece splits into two small ones (%s)" % str(StationWork.open(e)))
	var saved: Dictionary = bytes_to_var(var_to_bytes(e))
	t.check(StationWork.open(saved) == [1, 2, 3], "the split pieces are saved")
	saved.erase("spots")
	t.check(StationWork.open(saved) == [0, 1], "a stone from an older save starts with whole pieces")
	a.entities.remove(int(e["id"]))


static func _quern(t, a: GameAuthority, at: Vector3) -> void:
	var e := _station(a, at, _loose(Pounding.QUERN, 8).merged({"pos": at + Vector3(0, 0, 1.2)}, true))
	_hold(t, a, "rubbing_stone")
	var seen := []
	for i in 9:
		seen.append(int(StationWork.open(e)[0]))
		_hit(t, a, e, seen[-1])
	t.check(seen == [0, 1, 2, 3, 4, 5, 6, 7, 0], "the quern goes along the dish and back (%s)" % str(seen))
	var r := _hit(t, a, e, 5)
	t.check(str(r.get("reason", "")) == "spot", "and doesn't jump ahead")
	t.check(StationMarks.spot(e, 0).is_equal_approx(StationMarks.spot(e, 7)) and StationMarks.spot(e, 3).is_equal_approx(StationMarks.spot(e, 4)),
		"the way back lies over the way out")
	a.entities.remove(int(e["id"]))


static func _floor(t, a: GameAuthority, at: Vector3) -> void:
	var e := _station(a, at, _loose(Pounding.FLOOR, 3).merged({"pos": at + Vector3(0, 0, 1.2)}, true))
	_hold(t, a, "club")
	var n := 0
	while _count(e["heap"], "einkorn_ears") > 0 and n < 60:
		_hit(t, a, e, int(StationWork.open(e)[-1]))   # any order
		n += 1
	t.check(_count(e["heap"], "einkorn_threshed") == 3 and not e.has("spots"), "three ears are threshed into three, beaten in any order (%d blows)" % n)
	# Tossing has no places, only its beat.
	_hold(t, a, "winnowing_basket")
	t.check(not StationWork.applies(e, "winnowing_basket") and StationWork.step(e) == "", "tossing has no places to aim at")
	n = 0
	while _count(e["heap"], "einkorn_threshed") > 0 and n < 80:
		_hit(t, a, e)
		n += 1
	t.check(_count(e["heap"], "einkorn_grain") == 3, "and tossed into three of clean grain (%d tosses)" % n)
	a.entities.remove(int(e["id"]))


static func _practice(t, a: GameAuthority, at: Vector3) -> void:
	var p: Dictionary = a.players[1]
	var skills: Dictionary = (p.get("skills", {}) as Dictionary).duplicate(true)
	_hold(t, a, "club")
	var before := a.skill_level(1, StationWork.SKILL)
	var got := []
	var worn := []
	for xp: float in [0.0, 1000000.0]:
		p["skills"] = {}
		Skills.add(p, StationWork.SKILL, xp)
		var e := _station(a, at, _loose(Pounding.FLOOR, 8).merged({"pos": at + Vector3(0, 0, 1.2)}, true))
		var dur := float(Inventory.held(a.inventory(1)).get("dur", 0.0))
		_hit(t, a, e, 0)
		got.append(StationWork.done(e).size())
		worn.append(dur - float(Inventory.held(a.inventory(1)).get("dur", 0.0)))
		a.entities.remove(int(e["id"]))
	t.check(got == [1, 3], "a practised hand beats three ears a stroke (%s)" % str(got))
	t.check(is_equal_approx(worn[1], worn[0] * 3.0), "and each still wears the tool (%s)" % str(worn))
	p["skills"] = skills
	t.check(before >= 0.0 and Skills.kind_name(StationWork.SKILL) != StationWork.SKILL, "pounding has its own skill with a name")


## The wind's gusts: numbers only, no weather in the test world.
static func _wind(t) -> void:
	var w: Dictionary = Pounding.steps_of(Pounding.FLOOR)["toss"]["wind"]
	t.check(float(w["gust"]) > 1.0 and float(w["lull"]) < 1.0 and float(w["heap_s"]) > 1.2, "a toss in a gust counts more than one in a lull")
	# Tossing on steadily comes to about what it did; waiting for the gusts is no slower.
	var steady := 0.0
	var waits := 0.0
	var rested := 1.2
	var n := 600
	var fixed := Climate.is_fixed()
	Climate.set_fixed(false)   # the test world's own wind never gusts
	for i in n:
		var g := float(Wind.at(30.0 + i * 1.2 / 120.0)["gust"]) >= float(w["gust_from"])
		steady += float(w["gust"] if g else w["lull"])
		if g:
			waits += clampf(rested / 1.2, 1.0, float(w["heap_s"]) / 1.2) * float(w["gust"])
			rested = 1.2
		else:
			rested += 1.2
	Climate.set_fixed(fixed)
	t.check(steady / n > 0.7 and steady / n < 1.1, "tossing on without looking is near the old speed (%.2f)" % (steady / n))
	t.check(waits > steady * 1.15, "waiting for the gusts is quicker (%.2f to %.2f)" % [waits / n, steady / n])


static func _spin(t, a: GameAuthority) -> void:
	var q := []
	var fibre := []
	for rest_at: int in [0, -1, 1]:   # at the mark, straight on, far too early
		t._clear_inv()
		a.give_stack(1, _stack("drop_spindle", 1))
		t._select("drop_spindle")
		a.give_stack(1, _stack("raw_wool", 2))
		var st: Dictionary = Inventory.held(a.inventory(1))
		var need := Spinning.strokes_needed(st)
		var turn := int(float(Spinning.spindle_cfg("drop_spindle")["stroke_s"]) * 1000.0)
		a.players[1].erase("spin_work")
		a.players[1]["skills"] = {}
		var at := SpinRhythm.mark(need) if rest_at == 0 else rest_at
		var r := {}
		for i in need:
			t.tick(turn + (500 if i == at else 0))
			r = a.request_spin(1)
		t.check(r.get("action", "") == "spun", "%d turns spin a thread whenever you rest (%s)" % [need, str(r)])
		q.append(float(r.get("q", 0.0)))
		fibre.append(a.count_item(1, "raw_wool"))
	t.check(q[0] > q[1] and is_equal_approx(q[1], q[2]), "letting go at the mark makes a better thread than spinning on or resting too soon (%s)" % str(q))
	t.check(fibre[0] == fibre[1], "and no fibre is lost either way")
	t.check(SpinRhythm.mark(2) == 1 and SpinRhythm.in_window(1, 2, 0.0) and not SpinRhythm.in_window(2, 2, 0.0), "a thread of two turns still has its mark")
	t.check(not SpinRhythm.in_window(3, 8, 0.0) and SpinRhythm.in_window(3, 8, 25.0), "with practice the rest may come earlier")


static func _wheel(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	a.give_stack(1, _stack("raw_wool", 2))
	var id := a.entities.add({"type": "storage", "pos": at + Vector3(0, 0, 1.2), "yaw": 0.0, "item": _stack("spinning_wheel", 1),
		"slots": [null, null, null, null]}, true)
	var e := a.entities.get_entity(id)
	a.request_select(1, Inventory.hotbar_size(a.inventory(1)) - 1)
	a.players[1]["skills"] = {}
	var need := SpinningWheels.strokes_needed(e, false)
	var turn := int(float(SpinningWheels.cfg(e)["stroke_s"]) * 1000.0)
	var q := []
	for rest: bool in [true, false]:
		var r := {}
		for i in need:
			t.tick(turn + (500 if rest and i == SpinRhythm.mark(need) else 0))
			r = a.request_wheel_spin(1, id)
		q.append(float(r.get("q", 0.0)))
		if not r.has("q"):
			q.append(r)
	t.check(q.size() == 2 and q[0] > q[1], "the wheel's thread is even after a rest at the mark too (%s)" % str(q))
	a.entities.remove(id)


## What is drawn: the places near the look line, and a model that changes.
static func _looks(t) -> void:
	var missed := []
	for s: String in StationWork.PLACES:
		for turned: bool in [false, true]:
			var e := _loose(s, 8)
			e["yaw"] = PI * 0.5 if turned else 0.0
			var eye := Vector3(0.3, 1.6, 1.1)
			for k: int in StationWork.open(e):
				var to := StationMarks.place(e) * StationMarks.spot(e, k)
				if int(StationMarks.aim(e, eye, (to - eye).normalized()).get("spot", -1)) != k:
					missed.append([s, turned, k])
			var was := _verts(e)
			StationWork.mark(e)
			if was == 0 or _verts(e) == was:
				missed.append([s, "looks the same"])
	t.check(missed.is_empty(), "each open place can be aimed at and working one changes the heap (%s)" % str(missed))
	var empty := _loose(Pounding.FLOOR, 1)
	empty["heap"] = []
	t.check(StationMarks.lumps(empty) == null and StationMarks.slot(empty) == -1, "an empty floor shows nothing to work")


static func _verts(e: Dictionary) -> int:
	var mi := StationMarks.lumps(e)
	if mi == null:
		return 0
	var arr := mi.mesh.surface_get_arrays(0)
	var h := hash(arr[Mesh.ARRAY_VERTEX]) + hash(arr[Mesh.ARRAY_COLOR])
	mi.free()
	return h


static func _hints(t) -> void:
	for s: String in StationWork.PLACES:
		t.check(StationWork.words(_loose(s, 8)) != "", "%s says what to aim at" % s)
	var e := _loose(Pounding.STONE, 6)
	t.check(StationWork.applies(e, "stone_maul") and not StationWork.applies(e, "club"), "only the right tool shows the marks")
