extends RefCounted
## Smoke checks for big things put up piece by piece where they will stand
## (BuildSites, BuildParts; Block, question 109104 and the plan of
## 2026-12-29): every one of them is started from its outline, set, worked
## and left standing the way it faces; taking parts back gives exactly what
## went in; half-built ones are saved and reach co-op players. A found step.

const H := preload("res://tests/smoke_hand_moves.gd")
const F := preload("res://tests/smoke_no_free_items.gd")
const Machines := preload("res://tests/smoke_build_machines.gd")
const THINGS := ["drying_rack", "clothes_rack", "tool_rack", "fish_frame_small", "fish_frame", "fish_frame_tall", "raised_cache", "compost_bin",
	"warp_loom", "hide_boat", "travois", "plank_sledge", "cart_bed"]
const TOOLS := {"carve": "chert_flake", "hew": "copper_adze", "knap": "hammerstone", "hammer": "copper_hammer", "saw": "bronze_saw"}


static func run(t) -> void:
	print("-- Big things piece by piece")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(150, 390)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the racks and boats")
	if site == Vector3i(-1, -1, -1):
		return
	var pos: Vector3 = a.players[1]["pos"]
	var skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.survival_frozen = true
	a.players[1]["skills"] = {}
	F._kept = {}
	for id in a.entities.entities:
		F._kept[id] = true
	var listed := (HandMoves.cfg()["recipes"] as Dictionary).keys().filter(func(rid: String) -> bool: return BuildSites.is_big(rid))
	var water := []   # the big water mill's, built in smoke_water_mill
	for g: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/hand_moves/water_mill.json")) as Dictionary)["groups"]:
		water.append_array(g["recipes"])
	var other := listed.filter(func(rid: String) -> bool: return not THINGS.has(rid) and not Machines.all().has(rid) and not water.has(rid))
	t.check(THINGS.all(func(rid: String) -> bool: return listed.has(rid)) and other.is_empty(), "every one put up piece by piece is built by a check here, in smoke_build_machines or in smoke_water_mill (left out: %s)" % str(other))
	for rid: String in THINGS:
		_whole(t, a, site, rid)
	_back(t, a, site)
	_loose(t, a, site)
	_refusals(t, a, site)
	_kept(t, a, site)
	_together(t, a, site)
	_clear(t, a, site)
	t._clear_inv()
	a.players[1]["skills"] = skills
	a.survival_frozen = false
	a.update_player_position(1, pos)


## The ground cleared and flat again, with nothing of these checks on it.
static func _clear(t, a: GameAuthority, site: Vector3i) -> void:
	for id in a.entities.entities.keys():
		if not F._kept.has(id) and (a.entities.get_entity(id)["pos"] as Vector3).distance_to(_ground(site)) < F.NEAR_M:
			a.entities.remove(id)
	F._clear_site(t, a, site)


static func _hand(a: GameAuthority, item: String, n := 1) -> void:
	var inv := a.inventory(1)
	inv["sel"] = 0
	if item == "":
		inv["hotbar"][0] = null
		return
	var st := H._stack(item)
	st["count"] = n
	inv["hotbar"][0] = st


static func _ground(site: Vector3i) -> Vector3:
	return Vector3(site) + Vector3(2.25, 1.0, 0.75)


static func _aim(site: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(site.x * 2 + 4, site.y * 2 + 1, site.z * 2 + 1), "normal": Vector3i(0, 1, 0)}


## Lays the first piece down, picks the thing, and starts it: the site's id.
static func _start(t, a: GameAuthority, site: Vector3i, rid: String) -> int:
	_clear(t, a, site)
	t._clear_inv()
	t._stand(_ground(site) + Vector3(0.0, 0.0, 1.9))
	var r := GameData.recipe(rid)
	_hand(a, str(r["input"]))
	t.tick(1000)
	var laid := a.request_place(1, "", _aim(site))
	if str(laid.get("action", "")) == "workpiece":
		t.tick(1000)
		laid = a.request_craft_choose(1, int(laid["id"]), rid)
	t.check(str(laid.get("action", "")) == "plan" and BuildSites.plan_of(a, 1) == rid and a.count_item(1, str(r["input"])) == 1,
		"%s: choosing it gives the %s back to start it with (%s)" % [rid, r["input"], str(laid)])
	_hand(a, str(r["input"]))
	t.tick(1000)
	var got := a.request_place(1, "", _aim(site))
	t.check(str(got.get("action", "")) == "site" and a.count_item(1, str(r["input"])) == 0, "%s: started where its outline stood (%s)" % [rid, str(got)])
	return int(got.get("id", -1))


## Sets every part of the stage: false when one was refused.
static func _set_all(t, a: GameAuthority, id: int) -> bool:
	var e := a.entities.get_entity(id)
	for k in 40:
		var j := BuildSites.next_part(e)
		if j < 0:
			return true
		var p: Dictionary = BuildParts.sets(BuildParts.key(e), int(e["stage"]))[j]
		_hand(a, str(p["item"]), int(p.get("n", 1)))
		t.tick(1000)
		var r := a.request_place(1, "", {"kind": "entity", "id": id})
		if str(r.get("action", "")) != "set_part" or Inventory.held(a.inventory(1)) != null:
			t.check(false, "%s: part %d of stage %d goes in (%s)" % [e["recipe"], j, int(e["stage"]), str(r)])
			return false
	return false


## Works the stage's places one by one, with its lashings in the pack.
static func _work(t, a: GameAuthority, id: int, most := 99) -> Dictionary:
	var e := a.entities.get_entity(id)
	var sg := BuildSites.rest(e, Crafting.current_stage(e))
	t._clear_inv()
	var tool: String = TOOLS.get(str(sg.get("tool", "")), "")
	if str(sg.get("edge", "")) == "metal" and str(sg["tool"]) == "carve":
		tool = "copper_knife"
	if tool != "":
		_hand(a, tool)
	a.inventory(1)["sel"] = 0
	for it: String in sg.get("uses", {}):
		a.give(1, it, int(sg["uses"][it]))
	var r := {}
	for k in mini(most, int(sg["hits"])):
		var open := BuildSites.open_marks(e)
		r = H._swing(t, a, id, int(BuildSites.tidy_marks(e, open, HandMoves.done(e, int(e["hits"]), int(sg["hits"])))[-1]) if not open.is_empty() else 0)
		if not r.get("ok", false) or r.get("completed", false) or r.get("stage_done", false):
			break
	return r


## The open places a player standing a step and a half out from it can't aim at.
static func _missed(e: Dictionary) -> Array:
	var out := []
	var xf := BuildParts.place(e)
	var pts := BuildParts.marks(BuildParts.key(e), int(e["stage"]))
	var box := BuildParts.worked_box(BuildParts.key(e))
	for k in BuildSites.open_marks(e):
		var off := pts[k] - box.get_center()
		var side := Vector3(signf(off.x), 0, 0) if box.size.z > box.size.x and absf(off.x) > 0.01 else Vector3(0, 0, 1.0 if off.z >= 0.0 else -1.0)
		var eye := xf * (Vector3(pts[k].x, 1.6, pts[k].z) + side * 1.4)
		var to := (xf * pts[k] - eye).normalized()
		var got := BuildParts.aim(e, eye, to)
		if int(got.get("spot", -1)) != k or BuildParts.ray_hit(e, eye, to) == null or not BuildParts.aabb(e).grow(0.02).has_point(xf * pts[k]):
			out.append([k, got.get("spot", -1)])
	return out


static func _whole(t, a: GameAuthority, site: Vector3i, rid: String) -> void:
	var id := _start(t, a, site, rid)
	if id < 0:
		return
	var yaw := float(a.entities.get_entity(id)["yaw"])
	if not _through(t, a, rid, id).get("completed", false):
		return
	var stood := {}
	for n: Dictionary in a.entities.entities.values():
		if not F._kept.has(int(n["id"])) and (n["pos"] as Vector3).distance_to(_ground(site)) < 1.5:
			stood = n
	t.check(not stood.is_empty() and str(stood.get("type", "")) != "item" and (stood["pos"] as Vector3).distance_to(_ground(site)) < 0.3 and absf(angle_difference(float(stood.get("yaw", 0.0)), yaw)) < 0.01,
		"%s stands where it was put up, facing the same way (%s)" % [rid, str({"type": stood.get("type"), "item": stood.get("item"), "pos": stood.get("pos"), "yaw": stood.get("yaw"), "want": yaw})])


## Works site `id` from its first part to its last peg: what the last stroke gave.
static func _through(t, a: GameAuthority, rid: String, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	var stages := Crafting.stages(GameData.recipe(rid))
	var r := {}
	for i in stages.size():
		if BuildSites.next_part(e) >= 0:
			_hand(a, "chert_flake")
			var last := H._swing(t, a, id, int(stages[i]["hits"]) - 1)
			t.check(not last.get("ok", false), "%s stage %d: its last place can't be worked before its parts are set" % [rid, i])
		if not _set_all(t, a, id):
			return {}
		t.check(BuildSites.open_marks(e).size() == int(stages[i]["hits"]), "%s stage %d: then all %d places are open (%d)" % [rid, i, int(stages[i]["hits"]), BuildSites.open_marks(e).size()])
		var lost := _missed(e)
		t.check(lost.is_empty(), "%s stage %d: every place can be aimed at from beside it %s" % [rid, i, str(lost)])
		r = _work(t, a, id)
		t.check(int(e.get("rough", 0)) == 0, "%s stage %d: joint after joint, nothing sits loose" % [rid, i])
		if not (r.get("stage_done", false) or r.get("completed", false)):
			t.check(false, "%s stage %d is worked (%s)" % [rid, i, str(r)])
			return {}
		t.check(a.inventory(1)["hotbar"].all(func(s: Variant) -> bool: return s == null or (TOOLS.values() + ["copper_knife"]).has(str(s["item"])) or s["item"] == GameData.recipe(rid)["output"]), "%s stage %d uses up just what it needs" % [rid, i])
	t.check(r.get("completed", false) and a.entities.get_entity(id).is_empty(), "%s is finished (%s)" % [rid, str(r.get("reason", ""))])
	return r


## Parts come out one by one, exactly as they went in, down to the first.
static func _back(t, a: GameAuthority, site: Vector3i) -> void:
	for rid: String in ["warp_loom", "plank_sledge", "hide_boat"]:
		_clear(t, a, site)
		t._clear_inv()
		var put := F.ledger(a, _ground(site))
		var lay := put.duplicate()
		var id := _start(t, a, site, rid)
		var e := a.entities.get_entity(id)
		if e.is_empty():
			continue
		put[str(GameData.recipe(rid)["input"])] = int(put.get(str(GameData.recipe(rid)["input"]), 0)) + 1
		for i in 2:
			for p in BuildParts.sets(rid, i):
				if not bool(p.get("first", false)):
					put[str(p["item"])] = int(put.get(str(p["item"]), 0)) + int(p.get("n", 1))
			_set_all(t, a, id)
			if i == 0:
				var uses: Dictionary = BuildSites.rest(e, Crafting.current_stage(e)).get("uses", {})
				for k: String in uses:
					put[k] = int(put.get(k, 0)) + int(uses[k])
				_work(t, a, id)
		t._clear_inv()
		t.check(F.ledger(a, _ground(site)) == lay, "%s: nothing else lies about" % rid)
		var steps := 0
		while not a.entities.get_entity(id).is_empty() and steps < 60:
			t.tick(1000)
			if not a.request_interact(1, {"kind": "entity", "id": id}).get("ok", false):
				break
			steps += 1
		var got := F.ledger(a, _ground(site))
		t.check(a.entities.get_entity(id).is_empty() and got == put, "%s: E gives every part back, one at a time (%d presses, %s of %s)" % [rid, steps, str(got), str(put)])


## Half a joint left for another, or a jump along a seam, costs a little.
static func _loose(t, a: GameAuthority, site: Vector3i) -> void:
	var q := []
	for bad in [false, true]:
		a.players[1]["skills"] = {}   # a beginner: one place a stroke
		var id := _start(t, a, site, "drying_rack")
		var e := a.entities.get_entity(id)
		_set_all(t, a, id)
		_hand(a, "")
		if bad:
			H._swing(t, a, id, 0)
			var second := H._swing(t, a, id, 2)
			t.check(second.has("untidy") and int(e.get("rough", 0)) == 1, "leaving a leg half set leaves it loose (%s)" % str(second))
			H._swing(t, a, id, 3)
			H._swing(t, a, id, 1)
			t.check(int(e.get("rough", 0)) == 1, "once, however it goes on (%d)" % int(e.get("rough", 0)))
		else:
			_work(t, a, id)
		_set_all(t, a, id)
		q.append(float(_work(t, a, id).get("output", {}).get("q", 0.0)))
	t.check(q[1] > 0.0 and q[1] < q[0] and q[1] > q[0] * 0.9, "the loose rack is a little worse, not lost (%.1f, %.1f)" % [q[0], q[1]])


static func _refusals(t, a: GameAuthority, site: Vector3i) -> void:
	var id := _start(t, a, site, "drying_rack")
	_hand(a, "plank")
	t.check(not a.request_place(1, "", {"kind": "entity", "id": id}).get("ok", false) and a.count_item(1, "plank") == 1, "a part that doesn't belong stays in the hand")
	a.players[1][BuildSites.PLAN] = "clothes_rack"
	_hand(a, "stake")
	t.tick(1000)
	t.check(not a.request_place(1, "", _aim(site)).get("ok", false) and a.count_item(1, "stake") == 1, "nothing can be started where something is going up")
	var lay := _aim(site)
	a.players[1].erase(BuildSites.PLAN)
	t.tick(1000)
	t.check(not BuildSites.starts(a, 1, "stake", lay), "with nothing chosen a right click starts nothing")


## A half-built one keeps its parts through a save, and a joined player sees it.
static func _kept(t, a: GameAuthority, site: Vector3i) -> void:
	var id := _start(t, a, site, "fish_frame")
	_set_all(t, a, id)
	_work(t, a, id)
	var e := a.entities.get_entity(id)
	_hand(a, "pole")
	t.tick(1000)
	a.request_place(1, "", {"kind": "entity", "id": id})
	var saved: Dictionary = bytes_to_var(var_to_bytes(a.entities.to_save()))
	var again := {}
	for n: Dictionary in saved["list"]:
		if int(n["id"]) == id:
			again = n
	t.check(not again.is_empty() and again["set"] == e["set"] and again["logs"] == e["logs"] and BuildSites.next_words(again) == BuildSites.next_words(e), "a half-built frame is saved with every part")
	var look := BuildSiteViews.shown(again, [])
	t.check(look.has("done"), "and drawn from what was saved")


## A second player sets parts and ties joints on the same one, and is told when
## what they put in is taken out again.
static func _together(t, a: GameAuthority, site: Vector3i) -> void:
	var id := _start(t, a, site, "drying_rack")
	var e := a.entities.get_entity(id)
	a.add_player(2, _ground(site) + Vector3(0.6, 0.0, 1.6))
	a.players[2]["name"] = "Kyle"
	var heard: Array = []
	var listen := func(pid: int, text: String) -> void: heard.append([pid, text])
	a.feedback.connect(listen)
	var target := {"kind": "entity", "id": id}
	a.inventory(2)["sel"] = 0
	a.inventory(2)["hotbar"][0] = H._stack("stick")
	t.tick(1000)
	var theirs := a.request_place(2, "", target)
	t.check(theirs.get("ok", false) and a.count_item(2, "stick") == 0 and (e["set"] as Array).size() == 2, "player 2 sets a stick into player 1's rack (%s)" % str(theirs))
	t.check(a.players[1].get(BuildSites.PLAN, "") == "" and not NetSync.PLAYER_SKIP.has(BuildSites.PLAN), "what each player chose is their own, and is sent to them")
	a.inventory(1)["hotbar"][0] = null
	t.tick(5000)
	var one := a.request_swing(1, {"kind": "entity", "id": id, "spot": int(BuildSites.open_marks(e)[0])})
	var other := a.request_swing(2, {"kind": "entity", "id": id, "spot": int(BuildSites.open_marks(e)[0])})
	t.check(one.get("ok", false) and other.get("ok", false) and int(e["hits"]) >= 2, "both work on it at the same moment (%s, %s)" % [str(one), str(other)])
	t.tick(1000)
	a.request_interact(1, target)
	t.check(a.count_item(1, "stick") == 1 and heard.any(func(h: Array) -> bool: return int(h[0]) == 2 and str(h[1]).contains("took back a part you put into the drying rack")),
		"player 2 is told their stick was taken out (%s)" % str(heard))
	a.feedback.disconnect(listen)
	a.players.erase(2)
