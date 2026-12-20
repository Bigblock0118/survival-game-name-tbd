extends RefCounted
## Smoke checks for the finished deadfall (Block chose the full version,
## 2026-12-19): any heavy stone props it and a slab kills foxes, food on the
## bait stick draws its animals, the stone falls on a catch and stays down
## until E props it again, and the set, baited and fallen trap each look
## different. Block's answers 800-802: it sometimes falls on nothing, its
## trigger may crack in a fall (both less with a better trigger), and a
## short felled log can be the weight. Kept in their own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- deadfall: stones, bait, falling and propping it again")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the deadfall checks")
	var saved_hours: float = t.clock.hours
	var saved_pos: Vector3 = t.authority.players[1]["pos"]
	t.authority.survival_frozen = true
	t._put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	_stones(t, site)
	_bait(t, site)
	_falls(t, site)
	_false_springs_and_cracks(t, site)
	_logs(t, site)
	_looks(t)
	t._clear_inv()
	t.clock.hours = saved_hours
	t._put_player(saved_pos)


static func _set_one(t, at: Vector3i, stone: String) -> int:
	t._clear_inv()
	t.authority.give_stack(1, Quality.make_stack("deadfall"))
	if stone != "":
		t.authority.give_stack(1, Quality.make_stack(stone))
	t._select("deadfall")
	var r: Dictionary = t.authority.request_place(1, "", t._top_target(at))
	return int(r.get("id", -1)) if r.get("ok", false) else -1


static func _stones(t, site: Vector3i) -> void:
	var tid := _set_one(t, Vector3i(site.x + 1, site.y, site.z), "shale_rubble")
	var e: Dictionary = t.entities.get_entity(tid)
	t.check(tid >= 0 and str((e["kept"] as Array)[0]["item"]) == "shale_rubble", "shale rubble props a deadfall too, not only granite or limestone")
	var base: Dictionary = Traps.kind_cfg("deadfall")["catch"]
	t.check(Traps.weight_kg(e) < 5.0 and not Traps.weighted_catch(e, base).has("fox") and Traps.weighted_catch(e, base).has("hare"),
		"a lump of rubble kills hares and grouse but is too light for a fox")
	t.check(Traps.describe(e).begins_with("Deadfall, set under a shale rubble"), "it reads as a set deadfall under its stone (%s)" % Traps.describe(e))
	t.authority.request_interact(1, {"kind": "entity", "id": tid})
	var sid := _set_one(t, Vector3i(site.x + 1, site.y, site.z), "sandstone_slab")
	var se: Dictionary = t.entities.get_entity(sid)
	t.check(sid >= 0 and str((se["kept"] as Array)[0]["item"]) == "sandstone_slab" and Traps.weighted_catch(se, base).has("fox"),
		"a sandstone slab is heavy enough to kill a fox")
	t.authority.give_stack(1, Quality.make_stack("granite_rubble"))
	t.authority.give_stack(1, Quality.make_stack("deadfall"))
	t.authority.give_stack(1, Quality.make_stack("sandstone_slab"))
	t._select("deadfall")
	var r: Dictionary = t.authority.request_place(1, "", t._top_target(Vector3i(site.x + 3, site.y, site.z)))
	var e2: Dictionary = t.entities.get_entity(int(r.get("id", -1)))
	t.check(r.get("ok", false) and str((e2["kept"] as Array)[0]["item"]) == "sandstone_slab" and t.authority.count_item(1, "granite_rubble") == 1,
		"carrying both, the slab goes on before rubble")
	for id in [sid, int(r.get("id", -1))]:
		t.authority.request_interact(1, {"kind": "entity", "id": id})
	t.check(t.authority.count_item(1, "sandstone_slab") == 2 and t.authority.count_item(1, "deadfall") == 2, "taking them up gives back both slabs and triggers")


static func _bait(t, site: Vector3i) -> void:
	var tid := _set_one(t, Vector3i(site.x + 1, site.y, site.z), "granite_rubble")
	var e: Dictionary = t.entities.get_entity(tid)
	var base: Dictionary = Traps.kind_cfg("deadfall")["catch"]
	var m := float(Traps.kind_cfg("deadfall")["unbaited_mult"])
	var un := Traps.odds_now(e, base)
	t.check(t._approx(float(un["hare"]), float(base["hare"]) * m, 0.0001) and m < 1.0, "an unbaited deadfall catches less often")
	t.authority.give_stack(1, Quality.make_stack("dandelion_greens", 2))
	var target := {"kind": "entity", "id": tid}
	t.check(not RightClick.eats(t.authority, 1, "dandelion_greens", target) and RightClick.sends(t.authority, 1, "dandelion_greens", target),
		"greens right-clicked at a deadfall go on its bait stick instead of being eaten")
	t._select("dandelion_greens")
	var r: Dictionary = t.authority.request_place(1, "", target)
	t.check(r.get("action", "") == "bait_trap" and str(e.get("bait", "")) == "dandelion_greens" and t.authority.count_item(1, "dandelion_greens") == 1,
		"right-clicking greens onto a set deadfall baits it with one")
	var odds := Traps.odds_now(e, base)
	t.check(t._approx(float(odds["hare"]), float(base["hare"]), 0.0001) and t._approx(float(odds["grouse"]), float(base["grouse"]), 0.0001),
		"greens draw hares and grouse at the full chance")
	e["bait"] = "meat_raw"
	odds = Traps.odds_now(e, base)
	t.check(t._approx(float(odds["hare"]), float(base["hare"]) * m, 0.0001) and t._approx(float(odds["grouse"]), float(base["grouse"]), 0.0001),
		"meat bait doesn't draw hares")
	var stale: Dictionary = e.duplicate(true)
	stale["rolled_h"] = float(e["bait_until_h"]) + 1.0
	t.check(t._approx(float(Traps.odds_now(stale, base)["grouse"]), float(base["grouse"]) * m, 0.0001), "bait goes stale after a couple of days")
	t.check(not Traps.takes_bait("snare", "dandelion_greens"), "a snare takes no bait")
	t.authority.request_interact(1, target)


static func _falls(t, site: Vector3i) -> void:
	var tid := _set_one(t, Vector3i(site.x + 1, site.y, site.z), "granite_rubble")
	var e: Dictionary = t.entities.get_entity(tid)
	e["bait"] = "dandelion_greens"
	e["bait_until_h"] = t.clock.hours + 10000.0
	var hours := 0
	while str(e["catch"]) == "" and hours < 600:
		t.clock.hours += 1.0
		Traps.step(t.authority, tid, e)
		hours += 1
		if Traps.is_sprung(e) and str(e["catch"]) == "":
			# It fell on nothing (question 800): prop it up and bait it again.
			e["sprung"] = false
			e["cracked"] = false
			e["bait"] = "dandelion_greens"
			e["bait_until_h"] = t.clock.hours + 10000.0
	e["cracked"] = false   # trigger cracking has its own checks below
	t.check(str(e["catch"]) != "" and Traps.is_sprung(e) and not e.has("bait"), "a deadfall falls on its catch and the bait is eaten (%d game hours)" % hours)
	t.check(WalkIns.trap_odds(t.authority, e, "hare", 12.0) == 0.0, "nothing walks into a fallen deadfall")
	var r: Dictionary = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	e = t.entities.get_entity(tid)
	t.check(r.get("action", "") == "take_catch" and Traps.is_sprung(e) and str(e["catch"]) == "", "E takes the catch, and the stone stays down")
	t.entities.remove(int(r.get("carcass", -1)))
	var rolled := float(e["rolled_h"])
	t.clock.hours += 200.0
	Traps.step(t.authority, tid, e)
	t.check(str(e["catch"]) == "" and float(e["rolled_h"]) > rolled, "a fallen deadfall catches nothing however long it lies")
	t.check(Traps.describe(e).begins_with("Deadfall, fallen"), "it reads as fallen")
	t.authority.give_stack(1, Quality.make_stack("dandelion_greens"))
	t._select("dandelion_greens")
	r = t.authority.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("prop"), "a fallen deadfall can't be baited until it is propped up")
	r = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "reset_trap" and not Traps.is_sprung(e) and t.entities.get_entity(tid).size() > 0, "E props the stone on the trigger again")
	r = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "take_trap" and t.authority.count_item(1, "deadfall") == 1 and t.authority.count_item(1, "granite_rubble") == 1,
		"E again takes it up, trigger and stone")
	# A hare walking in springs it too.
	tid = _set_one(t, Vector3i(site.x + 1, site.y, site.z), "granite_rubble")
	e = t.entities.get_entity(tid)
	var hare: Dictionary = t.entities.get_entity(t.entities.add(Animals.make("hare", e["pos"] + Vector3(0.3, 0, 0)), true))
	WalkIns.caught(t.authority, hare, e)
	e["cracked"] = false
	t.check(str(e["catch"]) == "hare" and Traps.is_sprung(e), "a hare walking into a deadfall springs it")
	# Hold E on a fallen deadfall: the catch out, the stone propped, all taken up.
	t.authority.request_take_up(1, {"kind": "entity", "id": tid})
	t.check(t.entities.get_entity(tid).is_empty() and t.authority.count_item(1, "deadfall") == 1 and t.authority.count_item(1, "granite_rubble") == 1,
		"holding E on a fallen deadfall takes out the catch and takes it up with its stone")
	for c in t.entities.near(e["pos"], 2.0, "carcass"):
		t.entities.remove(int(c["id"]))


static func _looks(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var rub := [Quality.make_stack("granite_rubble")]
	var set_id := ents.add({"type": "trap", "kind": "deadfall", "pos": Vector3(1, 0, 1), "stack": Quality.make_stack("deadfall"), "kept": rub,
		"rolled_h": 0.0, "catch": "", "caught_h": -1.0}, false)
	var bait_id := ents.add({"type": "trap", "kind": "deadfall", "pos": Vector3(3, 0, 1), "stack": Quality.make_stack("deadfall"), "kept": rub,
		"rolled_h": 0.0, "catch": "", "caught_h": -1.0, "bait": "meat_raw", "bait_until_h": 100.0}, false)
	var down_id := ents.add({"type": "trap", "kind": "deadfall", "pos": Vector3(5, 0, 1), "stack": Quality.make_stack("deadfall"),
		"kept": [Quality.make_stack("sandstone_slab")], "rolled_h": 0.0, "catch": "hare", "caught_h": 0.0, "sprung": true}, false)
	# Traps are voxel models since question 961 (Block, 2026-12-20): one
	# shared mesh per look (TrapVoxels), the stone filled in at its slant.
	var heights := []
	var keys := []
	for id in [set_id, bait_id, down_id]:
		var node: Node3D = views._nodes.get(id)
		var body: MeshInstance3D = _body(node, ents.get_entity(id)) if node != null else null
		heights.append(body.mesh.get_aabb().end.y if body != null else -9.0)
		keys.append(TrapVoxels.key(ents.get_entity(id)))
	t.check(float(heights[0]) > 0.2 and float(heights[2]) < float(heights[0]) - 0.05,
		"a set deadfall's stone is propped up; a fallen one lies low (%.2f, %.2f m)" % [float(heights[0]), float(heights[2])])
	t.check(str(keys[1]).ends_with(".bait_meat") and TrapVoxels.mesh(ents.get_entity(bait_id)) != TrapVoxels.mesh(ents.get_entity(set_id)),
		"bait shows on the bait stick (%s)" % keys[1])
	var slab_set := TrapVoxels.mesh({"kind": "deadfall", "kept": [Quality.make_stack("sandstone_slab")]})
	var rub_set := TrapVoxels.mesh({"kind": "deadfall", "kept": rub})
	t.check(str(keys[2]).contains(".slab") and slab_set.get_aabb().size.x > rub_set.get_aabb().size.x + 0.1, "a slab is drawn bigger than rubble")
	var log_id := ents.add({"type": "trap", "kind": "deadfall", "pos": Vector3(7, 0, 1), "stack": Quality.make_stack("deadfall"), "kept": [],
		"log": {"species": "pine", "condition": "green", "pos": Vector3(7, 0, 1), "dir": Vector3(1, 0, 0), "length": 2.0, "radius": 0.12},
		"rolled_h": 0.0, "catch": "", "caught_h": -1.0}, false)
	var ln: Node3D = views._nodes.get(log_id)
	var lg: MeshInstance3D = ln.get_node_or_null("Log") as MeshInstance3D if ln != null else null
	var lb := lg.mesh.get_aabb() if lg != null and lg.mesh != null else AABB()
	var lbody: MeshInstance3D = _body(ln, ents.get_entity(log_id)) if ln != null else null
	t.check(lg != null and lb.size.x > 1.8 and lb.size.y < 0.6 and lbody != null and lbody.mesh.get_aabb().end.y < 0.3,
		"a log-weighted deadfall is drawn with its log propped, no stone (log %.2f m long)" % lb.size.x)
	views.queue_free()
	ents.queue_free()


## The trap's own voxel mesh in its view node.
static func _body(node: Node3D, e: Dictionary) -> MeshInstance3D:
	var want := TrapVoxels.mesh(e)
	for c in node.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh == want:
			return c
	return null


static func _false_springs_and_cracks(t, site: Vector3i) -> void:
	var kc: Dictionary = Traps.kind_cfg("deadfall")
	var good := {"kind": "deadfall", "stack": {"q": 90.0}}
	var poor := {"kind": "deadfall", "stack": {"q": 10.0}}
	t.check(Traps.trigger_mult(poor) > 1.0 and Traps.trigger_mult(good) < 1.0, "a poor trigger falls empty and cracks more often than a good one")
	t.check(float(kc["false_spring_h"]) > 0.005 and float(kc["false_spring_h"]) < 0.02, "it falls on nothing about once in a hundred game hours")
	var cracked := [0, 0]
	for i in 400:
		for j in 2:
			var e := {"id": 9000 + i, "kind": "deadfall", "stack": {"q": 90.0 if j == 0 else 10.0}}
			Traps._fall(e, float(i * 7), false)
			if bool(e.get("cracked", false)):
				cracked[j] += 1
	t.check(int(cracked[1]) > int(cracked[0]) * 2 and int(cracked[1]) > 0, "poor triggers crack far more often in a fall (%d vs %d of 400)" % [cracked[1], cracked[0]])
	# With nothing to catch, it still falls now and then, empty, and the bait is gone.
	var tid := _set_one(t, Vector3i(site.x + 1, site.y, site.z), "granite_rubble")
	var e: Dictionary = t.entities.get_entity(tid)
	e["bait"] = "dandelion_greens"
	e["bait_until_h"] = t.clock.hours + 10000.0
	var saved: Dictionary = kc["catch"]
	kc["catch"] = {}
	var hours := 0
	while not Traps.is_sprung(e) and hours < 2000:
		t.clock.hours += 1.0
		Traps.step(t.authority, tid, e)
		hours += 1
	kc["catch"] = saved
	t.check(Traps.is_sprung(e) and str(e["catch"]) == "" and bool(e.get("fell_empty", false)) and not e.has("bait"),
		"with nothing caught it still falls on nothing in time, and the bait is gone (%d game hours)" % hours)
	t.check(Traps.describe(e).contains("on nothing"), "it reads as fallen on nothing")
	e["cracked"] = false
	var r: Dictionary = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "reset_trap" and not Traps.is_sprung(e) and not e.has("fell_empty"), "E props an empty-fallen deadfall up again")
	# A trigger that cracked in the fall is spent: E gives back only the stone.
	Traps._fall(e, t.clock.hours, true)
	e["cracked"] = true
	t._clear_inv()
	r = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "trap_spent" and t.entities.get_entity(tid).is_empty()
		and t.authority.count_item(1, "deadfall") == 0 and t.authority.count_item(1, "granite_rubble") == 1,
		"a cracked trigger is spent: E gives back the stone and not the trigger")
	# Cracked on a catch: E takes the catch and the stone, the trigger is gone.
	tid = _set_one(t, Vector3i(site.x + 1, site.y, site.z), "granite_rubble")
	e = t.entities.get_entity(tid)
	Traps.caught(e, "hare", t.clock.hours)
	e["cracked"] = true
	r = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "take_catch" and r.get("spent", false) and t.entities.get_entity(tid).is_empty()
		and t.authority.count_item(1, "granite_rubble") == 1, "cracked on a catch: E takes the catch and the stone back, the trigger is spent")
	t.entities.remove(int(r.get("carcass", -1)))


static func _log_at(t, site: Vector3i, length: float) -> int:
	var gy: float = t.world.ground_height_at(site.x + 2.0, site.z + 1.5, site.y + 3.0)
	return t.entities.add({"type": "log", "species": "pine", "condition": "green", "pos": Vector3(site.x + 2.0, gy + 0.12, site.z + 1.4),
		"dir": Vector3(1, 0, 0), "length": length, "radius": 0.12}, false)


static func _logs(t, site: Vector3i) -> void:
	t.check(Traps.takes_log("deadfall") and not Traps.takes_log("snare"), "a deadfall can take a log as its weight; a snare can't")
	# A short log lying right beside it is propped on it instead of a stone.
	var lid := _log_at(t, site, 2.0)
	var tid := _set_one(t, Vector3i(site.x + 2, site.y, site.z + 1), "")
	var e: Dictionary = t.entities.get_entity(tid)
	t.check(tid >= 0 and e.has("log") and (e["kept"] as Array).is_empty() and t.entities.get_entity(lid).is_empty(),
		"set beside a short felled log, the deadfall props the log, no stone needed")
	t.check(Traps.weight_kg(e) >= float(Traps.kind_cfg("deadfall")["heavy_kg"]) and Traps.weighted_catch(e, Traps.kind_cfg("deadfall")["catch"]).has("fox"),
		"a log is heavy enough to kill a fox (%.0f kg)" % Traps.weight_kg(e))
	t.check(Traps.describe(e).contains("pine log"), "it reads as set under a pine log (%s)" % Traps.describe(e))
	var r: Dictionary = t.authority.request_interact(1, {"kind": "entity", "id": tid})
	var back: Array = t.entities.near(Vector3(site.x + 3.0, site.y + 1.0, site.z + 1.4), 3.0, "log")
	t.check(r.get("action", "") == "take_trap" and t.authority.count_item(1, "deadfall") == 1 and back.size() == 1
		and float((back[0] as Dictionary)["length"]) == 2.0, "taking it up gives back the trigger and leaves the log where it lay")
	for lg in back:
		t.entities.remove(int(lg["id"]))
	# A long log must be cut short first.
	lid = _log_at(t, site, 6.0)
	tid = _set_one(t, Vector3i(site.x + 2, site.y, site.z + 1), "")
	t.check(tid < 0 and t.entities.get_entity(lid).size() > 0, "a long log can't be lifted onto a trigger")
	t.entities.remove(lid)
	# Right-clicking the trigger onto a log sets it beside the log.
	lid = _log_at(t, site, 1.5)
	t._clear_inv()
	t.authority.give_stack(1, Quality.make_stack("deadfall"))
	t._select("deadfall")
	r = t.authority.request_place(1, "", {"kind": "entity", "id": lid})
	e = t.entities.get_entity(int(r.get("id", -1)))
	t.check(r.get("ok", false) and e.has("log") and t.entities.get_entity(lid).is_empty(), "right-clicking the trigger onto a log props the log on it")
	if r.get("ok", false):
		t.authority.request_interact(1, {"kind": "entity", "id": int(r["id"])})
	for lg in t.entities.near(Vector3(site.x + 3.0, site.y + 1.0, site.z + 1.4), 4.0, "log"):
		t.entities.remove(int(lg["id"]))
