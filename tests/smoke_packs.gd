extends RefCounted
## Smoke checks for cattle, step three (Block, 2026-12-28: "Yes, after the
## sledge works": a pack saddle with two baskets on a led cow): the saddle goes
## on a tame one and comes back whole, a full basket lifted in both hands rides
## on each side and comes back with what was in it, its food spoils, the load
## slows it, and nothing is lost when it dies (Packs). A found step.

const Ox := preload("res://tests/smoke_ox_team.gd")


static func run(t) -> void:
	print("-- A pack saddle with two baskets")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(170, 310)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the pack tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var before := {}
	for ty in ["animal", "item", "carcass", "storage"]:
		for e in a.entities.typed(ty):
			before[int(e["id"])] = true
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 2.5, w.surface_block_y(site.x + 2, site.z + 2) + 1.0, site.z + 2.5)
	t._stand(at)
	for s in GameData.recipes()["pack_saddle"]["stages"]:
		t.check(str(s.get("tool", "")) == "" and not s.has("edge"), "the saddle is lashed with bare hands")
	_load(t, a, at)
	_death(t, a, at)
	for ty in ["animal", "item", "carcass", "storage"]:
		for e in a.entities.typed(ty):
			if not before.has(int(e["id"])):
				a.entities.remove(int(e["id"]))
	a.players[1].erase(Lifting.KEY)
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _basket(a: GameAuthority, at: Vector3, item: String, n: int) -> int:
	var st := Quality.make_stack("storage_basket")
	var e := {"type": "storage", "pos": at, "yaw": 0.0, "item": st}
	var id := a.entities.add(e)
	var ent := a.entities.get_entity(id)
	var grid: Array = []
	grid.resize(int(Storage.cdef("storage_basket")["slots"]))
	grid[0] = Quality.make_stack(item, n)
	ent["item"]["contents"] = grid
	return id


static func _load(t, a: GameAuthority, at: Vector3) -> void:
	var e: Dictionary = Ox._ox(a, at + Vector3(1.5, 0, 0), 0.3)
	var id := int(e["id"])
	var hit := {"kind": "entity", "id": id}
	a.give(1, "pack_saddle", 1)
	t._select("pack_saddle")
	t.check(Leading.refusal(e, "pack_saddle").contains("halter"), "a halter comes first")
	e["halter"] = Quality.make_stack("rope_halter")
	e["tie_at"] = e["pos"]
	var r := a.request_place(1, "", hit)
	t.check(not r.get("ok", true) and a.count_item(1, "pack_saddle") == 1, "a barely tame one won't take a saddle (%s)" % str(r.get("reason", "")))
	e["tame"] = 0.5
	t.check(Ox._keys(a, id).has("RMB Put the pack saddle on it"), "the box offers the saddle in hand")
	r = a.request_place(1, "", hit)
	t.check(r.get("ok", false) and e.has("saddle") and a.count_item(1, "pack_saddle") == 0, "a tamer one does (%s)" % str(r.get("reason", "")))
	t.check(Leading.refusal({"species": "goat", "tame": 1.0, "halter": {}}, "pack_saddle").contains("too small"), "a goat is too small for packs")
	# Two baskets on, a third refused.
	var ids: Array[int] = []
	for i in 3:
		ids.append(_basket(a, at + Vector3(-1.0, 0, -1.0 + i), "raspberries" if i == 0 else "acorns", 10))
	for i in 3:
		r = a.request_lift(1, ids[i])
		t.check(r.get("ok", false), "basket %d is lifted (%s)" % [i + 1, str(r.get("reason", ""))])
		var c := HintCtx.new()
		c.bind(a, a.entities, a.world, a.clock, 1)
		t.check(bool(StorageHints.rmb_lifted(c, hit)[2]) == (i < 2), "the right-click line says whether it fits")
		r = a.request_lift_down(1, hit)
		t.check(bool(r.get("ok", false)) == (i < 2), "basket %d %s (%s)" % [i + 1, "goes on" if i < 2 else "doesn't fit", str(r.get("reason", ""))])
	a.request_lift(1, -1)
	t.check(not Lifting.is_lifting(a, 1), "the third is set down again")
	t.check(Lifting.cargo_of(e).size() == 2 and Leading.describe(1, e).contains("carrying"), "it carries two (%s)" % Leading.describe(1, e))
	var m := Packs.speed_mult(e)
	t.check(m < 1.0 and m > float(Packs.cfg()["full_mult"]), "the load slows it a little (x%.2f)" % m)
	var key := AnimalModels.look_key(e)
	t.check(key.contains("storage_basket"), "and it is drawn with its baskets")
	var model := AnimalModels.build(e, 3)
	t.check(model != null, "the model is built")
	model.free()
	# Its food spoils on the way, and it saves and loads as plain fields.
	var berries: Dictionary = Lifting.cargo_of(e)[0]["item"]["contents"][0]
	var s0 := str(berries)
	Packs.step(a, e, 24.0)
	t.check(str(berries) != s0, "a day on its back ages the berries")
	t.check(not (Lifting.cargo_of(e)[0] as Dictionary).has("pos"), "with no place of their own kept")
	t.check(bytes_to_var(var_to_bytes(e)) == e, "what it carries saves whole")
	# Hold E: the last one on comes off first, into both hands.
	t.check(TakeUp.label(e).begins_with("Lift the"), "hold E lifts one off (%s)" % TakeUp.label(e))
	r = a.request_take_up(1, hit)
	t.check(r.get("ok", false) and Lifting.is_lifting(a, 1) and Lifting.cargo_of(e).size() == 1, "one comes off (%s)" % str(r.get("reason", "")))
	var got: Array = Lifting.held(a, 1)["item"]["contents"]
	t.check(int(got[0]["count"]) == 10 and str(got[0]["item"]) == "acorns", "with what was in it")
	r = a.request_take_up(1, hit)
	t.check(not r.get("ok", true) and Lifting.cargo_of(e).size() == 1, "not two at once")
	Lifting.drop(a, 1, at)
	a.request_take_up(1, hit)
	Lifting.drop(a, 1, at)
	t.check(not e.has(Lifting.CARGO), "then the other")
	r = a.request_take_up(1, hit)
	t.check(r.get("ok", false) and not e.has("saddle") and a.count_item(1, "pack_saddle") == 1, "then the saddle, once (%s)" % str(r.get("reason", "")))
	t.check(e.has("halter"), "and the halter last")
	for k in ["request_lift", "request_lift_down", "request_take_up"]:
		t.check(ReplicaAuthority.FORWARDED.has(k), "co-op clients forward %s" % k)
	a.entities.remove(id)
	t._clear_inv()


static func _death(t, a: GameAuthority, at: Vector3) -> void:
	var e: Dictionary = Ox._ox(a, at + Vector3(1.5, 0, 0), 0.9)
	e["halter"] = Quality.make_stack("rope_halter")
	e["saddle"] = Quality.make_stack("pack_saddle")
	var bid := _basket(a, at + Vector3(-1.0, 0, 0), "acorns", 7)
	a.request_lift(1, bid)
	a.request_lift_down(1, {"kind": "entity", "id": int(e["id"])})
	t.check(Lifting.cargo_of(e).size() == 1, "one basket on for the death check")
	var n0 := a.entities.typed("storage").size()
	var i0 := a.entities.typed("item").size()
	var c := Butchery.make(e)
	a.entities.remove(int(e["id"]))
	var carc := a.entities.get_entity(a.entities.add(c))
	t.check(Packs.shed(a, carc) and not Packs.shed(a, carc), "a carcass gives up its packs once")
	t.check(a.entities.typed("storage").size() == n0 + 1 and a.entities.typed("item").size() == i0 + 2, "one basket, one saddle, one halter")
	var back := {}
	for s in a.entities.near(at, 4.0, "storage"):
		if int(s["id"]) > int(carc["id"]):
			back = s
	t.check(not back.is_empty() and int(back["item"]["contents"][0]["count"]) == 7, "with all that was in it")
