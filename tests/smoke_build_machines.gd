extends RefCounted
## Smoke checks for machines and mills put up piece by piece where they will
## stand, and for the small ones worked where they are laid (BuildSites,
## data/hand_moves/machines.json; Block, question 109104 and the plan of
## 2026-12-29): every one is built from its first piece to standing, where and
## how its own system would have set it down. A found step.

const B := preload("res://tests/smoke_build_sites.gd")
const F := preload("res://tests/smoke_no_free_items.gd")
const Mill := preload("res://tests/smoke_mills.gd")
const Noria := preload("res://tests/smoke_noria.gd")
## Set down like any item, not by a system of its own.
const FREE := ["spinning_wheel"]


static func all() -> Array:
	var out := []
	for g: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/hand_moves/machines.json")) as Dictionary)["groups"]:
		out.append_array(g["recipes"])
	return out


static func run(t) -> void:
	print("-- Machines piece by piece")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(420, 390)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the machines")
	if site == Vector3i(-1, -1, -1):
		return
	var pos: Vector3 = a.players[1]["pos"]
	var skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.survival_frozen = true
	a.players[1]["skills"] = {}
	F._kept = {}
	for id in a.entities.entities:
		F._kept[id] = true
	for rid: String in all():
		if BuildSites.on_bench(rid):
			_bench(t, a, site, rid)
		elif rid == Mills.WATER_ITEM:
			_water(t, a)
		elif rid == Norias.ITEM:
			_noria(t, a, site)
		else:
			_standing(t, a, site, rid)
	_refused(t, a, site)
	_other(t, a, site)
	_props(t)
	B._clear(t, a, site)
	t._clear_inv()
	a.players[1]["skills"] = skills
	a.survival_frozen = false
	a.update_player_position(1, pos)


## The first piece, of a metal the recipe takes.
static func _stock(a: GameAuthority, rid: String) -> void:
	var r := GameData.recipe(rid)
	B._hand(a, str(r["input"]))
	if r.has("metals"):
		a.inventory(1)["hotbar"][0] = Quality.make_stack(str(r["input"]), 1, [{"material": r["metals"][-1], "condition": "annealed", "q": 60.0}])


static func _aim(site: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(site.x * 2 + 4, site.y * 2 + 1, site.z * 2 + 1), "normal": Vector3i(0, 1, 0)}


## Where the finished thing would be set down by hand, taken straight from its
## system, against where the site stands and what stands there at the end.
static func _standing(t, a: GameAuthority, site: Vector3i, rid: String) -> void:
	var item := str(GameData.recipe(rid)["output"])
	t.check(Systems.plans(item) != FREE.has(rid), "%s: its system says where it may stand" % rid)
	var id := _started(t, a, site, rid, _aim(site))
	if id < 0:
		return
	_finished(t, a, rid, id)


static func _started(t, a: GameAuthority, site: Vector3i, rid: String, target: Dictionary) -> int:
	if site != Vector3i.ZERO:
		B._clear(t, a, site)
		t._stand(B._ground(site) + Vector3(0.0, 0.0, 2.4))
	t._clear_inv()
	if str(GameData.recipe(rid)["output"]) in ["mill_bellows", "fan_blower"]:
		a.entities.add({"type": "fire", "pos": Vector3(floorf(B._ground(site).x) + 0.5, B._ground(site).y, floorf(B._ground(site).z) - 0.5)})   # what it blows into
	a.players[1][BuildSites.PLAN] = rid
	var input := str(GameData.recipe(rid)["input"])
	_stock(a, rid)
	t.tick(1000)
	var r := a.request_place(1, "", target)
	t.check(str(r.get("action", "")) == "site" and a.count_item(1, input) == 0, "%s: started where its outline stood (%s)" % [rid, str(r)])
	return int(r.get("id", -1))


static func _finished(t, a: GameAuthority, rid: String, id: int) -> void:
	var e := a.entities.get_entity(id)
	var pos: Vector3 = e["pos"]
	var yaw := float(e["yaw"])
	var item := str(GameData.recipe(rid)["output"])
	a.update_player_position(1, a.players[1]["pos"] + Vector3(0.7, 0, 0.3))   # a builder who moved about
	if not B._through(t, a, rid, id).get("completed", false):
		return
	var stood := {}
	for n: Dictionary in a.entities.entities.values():
		if not F._kept.has(int(n["id"])) and (n["pos"] as Vector3).distance_to(pos) < 0.3:
			stood = n
	t.check(not stood.is_empty() and str(stood.get("type", "")) != "item", "%s stands where it was put up (%s)" % [rid, str(stood.get("type"))])
	if stood.is_empty() or not Systems.plans(item):
		return
	var way := float(stood["yaw"]) if str(stood["type"]) in [Mills.TYPE, PoleLathes.TYPE] or Chutes.is_piece(stood) else DriveViews.turn_of(stood)
	t.check(absf(angle_difference(way, yaw)) < 0.01, "%s faces the way it was put up (%.2f, %.2f)" % [rid, way, yaw])


## A small one is worked where its piece was laid and goes to the hands.
static func _bench(t, a: GameAuthority, site: Vector3i, rid: String) -> void:
	B._clear(t, a, site)
	t._clear_inv()
	t._stand(B._ground(site) + Vector3(0.0, 0.0, 1.9))
	var r := GameData.recipe(rid)
	_stock(a, rid)
	t.tick(1000)
	var target := _aim(site)
	target["lay"] = true
	var laid := a.request_place(1, "", target)
	var id := int(laid.get("id", -1))
	if str(a.entities.get_entity(id).get("recipe", "")) != rid:
		if not (r["surfaces"] as Dictionary).has("ground"):
			a.entities.get_entity(id)["surface"] = (r["surfaces"] as Dictionary).keys()[0]   # metal is hammered on something hard
		t.tick(1000)
		laid = a.request_craft_choose(1, id, rid)
	t.check(laid.get("ok", false) and BuildSites.is_site(a.entities.get_entity(id)) and BuildSites.plan_of(a, 1) == "", "%s is worked where its piece lies (%s)" % [rid, str(laid)])
	if not laid.get("ok", false):
		return
	var had := a.count_item(1, str(r["output"]))
	if B._through(t, a, rid, id).get("completed", false):
		t.check(a.count_item(1, str(r["output"])) == had + int(r.get("count", 1)), "%s goes to the hands, %d of it" % [rid, int(r.get("count", 1))])


## Before anything is set, something else can still be made of the same stock;
## after that it is finished or taken apart.
static func _other(t, a: GameAuthority, site: Vector3i) -> void:
	B._clear(t, a, site)
	t._clear_inv()
	t._stand(B._ground(site) + Vector3(0.0, 0.0, 1.9))
	a.give(1, "leather", 1)
	a.give(1, "plank", 2)
	t._select("leather")
	t.tick(1000)
	var target := _aim(site)
	target["lay"] = true
	var id := int(a.request_place(1, "", target).get("id", -1))
	a.request_craft_choose(1, id, "leather_bellows")
	var e := a.entities.get_entity(id)
	var tap := a.request_interact(1, {"kind": "entity", "id": id})
	var other := ""
	for rid: String in GameData.recipes_for_input("leather"):
		if not BuildSites.is_big(rid) and CraftChoices.choosable(e, rid):
			other = rid
			break
	t.check(BuildSites.is_site(e) and str(tap.get("action", "")) == "workpiece" and other != "", "E on bellows with nothing set yet opens the list again (%s, %s)" % [str(tap), other])
	var r := a.request_craft_choose(1, id, other)
	t.check(r.get("ok", false) and str(e["recipe"]) == other and not BuildSites.is_site(e) and not e.has("set"), "the leather becomes an ordinary piece for %s (%s)" % [other, str(r)])
	a.request_craft_choose(1, id, "leather_bellows")
	load("res://tests/build_helper.gd").set_parts(a, id)
	r = a.request_craft_choose(1, id, other)
	t.check(not r.get("ok", false) and str(e["recipe"]) == "leather_bellows" and a.count_item(1, "plank") == 0, "with a board set it stays bellows (%s)" % str(r))
	a.request_craft_take_back(1, id)
	t.check(a.count_item(1, "plank") == 2 and a.count_item(1, "leather") == 1, "taken apart, the boards and the leather come back")


## The water mill goes up on a bank, its wheel where the water is.
static func _water(t, a: GameAuthority) -> void:
	var w: VoxelWorld = t.world
	for z in range(180, 420, 7):
		for side in [1, -1]:
			var b := Mill._bank(w, z, side)
			if b.y < 0:
				continue
			t._stand(Vector3(b.x + 0.5 + side * 2.0, b.y + 1, b.z + 0.5))
			if str(Systems.plan_item(a, 1, Mills.WATER_ITEM, t._top_target(b))["why"]) != "":
				continue
			var id := _started(t, a, Vector3i.ZERO, Mills.WATER_ITEM, t._top_target(b))
			if id < 0:
				return
			var e := a.entities.get_entity(id)
			t.check(BuildParts.key(e) != Mills.WATER_ITEM and BuildParts.stage(BuildParts.key(e), 1) != BuildParts.stage(Mills.WATER_ITEM, 1), "the mill's wheel hangs where this bank's water is (%s)" % BuildParts.key(e))
			_finished(t, a, Mills.WATER_ITEM, id)
			for n: Dictionary in a.entities.entities.values().duplicate():
				if not F._kept.has(int(n["id"])):
					a.entities.remove(int(n["id"]))
			return
	t.check(false, "found a bank for the water mill")


## The water lifter stands over a channel: one dug at the site (smoke_noria).
static func _noria(t, a: GameAuthority, site: Vector3i) -> void:
	B._clear(t, a, site)
	var was: Dictionary = Noria.dig(a.world, site)
	t._stand(Vector3(site.x + 2.5, site.y + 1, site.z + 1.5))
	var id := _started(t, a, Vector3i.ZERO, Norias.ITEM, t._top_target(Vector3i(site.x + 4, site.y, site.z)))
	if id >= 0:
		_finished(t, a, Norias.ITEM, id)
	for n: Dictionary in a.entities.entities.values().duplicate():
		if not F._kept.has(int(n["id"])):
			a.entities.remove(int(n["id"]))
	Noria.undig(a.world, was)


## What the machine's own system refuses can't be started either.
static func _refused(t, a: GameAuthority, site: Vector3i) -> void:
	B._clear(t, a, site)
	t._clear_inv()
	a.players[1][BuildSites.PLAN] = Mills.WATER_ITEM
	B._hand(a, "plank")
	t.tick(1000)
	var r := a.request_place(1, "", _aim(site))
	t.check(not r.get("ok", false) and a.count_item(1, "plank") == 1, "a water mill can't be started on dry ground (%s)" % str(r.get("reason", "")))
	a.players[1].erase(BuildSites.PLAN)


## The stands under a piece go when what carries it is there, and what is
## finished has nothing in it that the machine hasn't.
static func _props(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	for rid: String in ["line_shaft", "bucket_elevator"]:
		var keys := BuildPieces.pieces(views, rid).keys()
		var stages := Crafting.stages(GameData.recipe(rid)).size()
		var e := {"type": "workpiece", "id": 5, "recipe": rid, "site": true, "yaw": 0.0, "pos": Vector3.ZERO, "stage": 0, "hits": 0, "set": [0, 1, 2], "src": {"item": "pole"}}
		var first: Dictionary = BuildSiteViews.shown(e, keys)
		var gone := func(s: Dictionary) -> bool: return not (s["done"] + s["next"] + s["later"]).any(func(k: String) -> bool: return k.begins_with("x:") or (rid == "bucket_elevator" and k in ["p:0:1", "p:0:2"]))
		t.check(not gone.call(first), "%s: its first piece rests on something" % rid)
		e["stage"] = stages - 1
		e["set"] = range(BuildParts.sets(rid, stages - 1).size())
		e["hits"] = int(Crafting.stages(GameData.recipe(rid))[-1]["hits"]) - 1
		if rid == "line_shaft":
			e["hits"] = 0
			e["stage"] = stages
		t.check(gone.call(BuildSiteViews.shown(e, keys)), "%s: and at the end that is gone" % rid)
	views.free()
	ents.free()
