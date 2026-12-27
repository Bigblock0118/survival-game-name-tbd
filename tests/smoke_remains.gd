extends RefCounted
## Smoke checks for your remains where you fell (Remains; Block, question
## 95501): dying leaves your body with everything you carried heaped beside
## it as one entity; E takes the next stack, hold E takes all that fits and
## the body goes with the last; nothing is lost or doubled; the heap's food
## spoils; after remains_fade_days the gear is left lying loose. Own file, a
## found step; sets up all it needs itself.


static func run(t) -> void:
	print("-- Remains: your body and gear heaped where you fell")
	var a: GameAuthority = t.authority
	var saved_p: Dictionary = a.players[1].duplicate(true)
	var site: Vector3i = t._find_flat_site(160, 120)
	var at := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	t._stand(at)
	t._clear_inv()
	a.inventory(1)["back"][0] = null
	a.give_stack(1, Quality.make_stack("chert_flake", 1))
	a.give_stack(1, Quality.make_stack("stick", 5))
	a.give_stack(1, Quality.make_stack("raspberries", 6))
	# Dressed in something other than the starting clothes, so the body
	# must show this character's own clothes (Block, 2026-12-27).
	var worn_inv: Array = a.inventory(1)["worn"]
	worn_inv[Inventory.WORN_SLOTS.find("shirt")] = Quality.make_stack("hunter_vest", 1)
	worn_inv[Inventory.WORN_SLOTS.find("jacket")] = Quality.make_stack("cloth_cloak", 1)
	var items_before: int = a.entities.items_near(at, 3.0).size()
	PlayerSurvival.die(a, 1, "thirst")
	var found: Array = a.entities.near(at, 3.0, Remains.TYPE)
	t.check(found.size() == 1, "dying leaves one set of remains where you fell (%d)" % found.size())
	if found.size() != 1:
		a.players[1] = saved_p
		return
	var e: Dictionary = found[0]
	var id := int(e["id"])
	t.check(a.entities.items_near(at, 3.0).size() == items_before, "nothing you carried lies loose: it is all in the heap")
	t.check(Remains.gear(e).size() == 3 and Remains.count(e) == 12, "the heap holds the 3 stacks you carried, 12 things (%d, %d)" % [Remains.gear(e).size(), Remains.count(e)])
	t.check(Ownership.owner_of(e) == 1 and e.has("look") and str(e.get("body", "")) in PlayerModel.BODIES, "the remains are yours, with your look and body")
	var ew: Dictionary = e["worn"]
	t.check(str(ew.get("shirt", "")) == "hunter_vest" and str(ew.get("jacket", "")) == "cloth_cloak" and not ew.has("back"),
		"the body wears what you wore when you fell, not the starting clothes (%s)" % str(ew))
	t.check(Systems.owns(Remains.TYPE) and EntityManager.aabb_of(e).has_point((e["pos"] as Vector3) + Vector3(0, 0.1, 0)), "the remains are aimed at through the registry")
	t.check(TakeUp.holds(e), "hold E works on the remains")

	# The target box names whose remains they are.
	var c := HintCtx.new()
	c.pid = 1
	var b := HintBox.new()
	RemainsHints.fill(c, e, b)
	t.check(b.title == "Your remains" and b.info.contains("12 things") and b.acts.size() == 2, "the target box says they are yours and what lies there (%s / %s)" % [b.title, b.info])
	c.pid = 2
	b = HintBox.new()
	RemainsHints.fill(c, e, b)
	t.check(b.title.begins_with("Remains of "), "another player sees whose remains they are (%s)" % b.title)

	# The look: the body lying, the heap beside it.
	var node := RemainsMeshes.build(e, StandardMaterial3D.new())
	var heap := node.get_node_or_null("Heap")
	t.check(node.get_node_or_null("Body") != null and heap != null and heap.get_child_count() >= 2,
		"the remains are drawn as the body with the gear heaped beside it (%d pieces)" % (0 if heap == null else heap.get_child_count()))
	var plain := e.duplicate(true)
	plain["worn"] = Inventory.worn_ids({"worn": Inventory.starting_clothes(), "back": [null]})
	var node2 := RemainsMeshes.build(plain, StandardMaterial3D.new())
	t.check(_nodes(node.get_node("Body")) != _nodes(node2.get_node("Body")),
		"the body is drawn in its own clothes: it differs from one in the starting clothes")
	node.free()
	node2.free()

	# The heap lies out: food spoils in it.
	var berries: Dictionary = {}
	for st in Remains.gear(e):
		if str(st["item"]) == "raspberries":
			berries = st
	var spoil0 := Spoilage.frac(berries)
	Remains.step(a, id, e, 24.0)
	t.check(Spoilage.frac(berries) > spoil0 and not berries.has("pos"), "food in the heap spoils as on the ground (%.3f -> %.3f)" % [spoil0, Spoilage.frac(berries)])

	# Saved with the world.
	var d: Dictionary = bytes_to_var(var_to_bytes(a.entities.to_save()))   # as SaveSystem stores it (store_var)
	var back := {}
	for se in d["list"]:
		if int(se["id"]) == id:
			back = se
	t.check(not back.is_empty() and Remains.count(back) == 12 and back["look"] == e["look"], "the remains and their heap are saved and loaded")

	# E takes the next stack; hold E the rest; the body goes with the last.
	t._stand(at + Vector3(1.0, 0, 0))
	var r := a.request_interact(1, {"kind": "entity", "id": id})
	t.check(bool(r.get("ok", false)) and Remains.gear(e).size() == 2 and t._addr_of("chert_flake") != "", "E takes the first stack, the flake (%s)" % str(r))
	r = a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(bool(r.get("ok", false)) and a.entities.get_entity(id).is_empty(), "hold E takes the rest, and the body goes with the last of it (%s)" % str(r))
	t.check(a.count_item(1, "stick") == 5 and a.count_item(1, "raspberries") == 6 and a.count_item(1, "chert_flake") == 1,
		"every thing came back once: no more, no less (no free items)")

	# Too far: refused.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("stick", 3))
	t._stand(at)
	PlayerSurvival.die(a, 1, "thirst")
	found = a.entities.near(at, 3.0, Remains.TYPE)
	t.check(found.size() == 1, "a second death leaves its own remains")
	if found.size() == 1:
		e = found[0]
		id = int(e["id"])
		t._stand(at + Vector3(12, 0, 0))
		r = a.request_interact(1, {"kind": "entity", "id": id})
		t.check(not bool(r.get("ok", false)) and Remains.count(e) == 3, "out of reach, nothing is taken")
		# No room: refused, nothing lost.
		t._stand(at + Vector3(1.0, 0, 0))
		var inv := a.inventory(1)
		for i in Inventory.hotbar_size(inv):
			inv["hotbar"][i] = Quality.make_stack("chert_flake", 1)
		for i in Inventory.pack(inv).size():
			Inventory.pack(inv)[i] = Quality.make_stack("chert_flake", 1)
		r = a.request_take_up(1, {"kind": "entity", "id": id})
		t.check(not bool(r.get("ok", false)) and Remains.count(e) == 3 and not a.entities.get_entity(id).is_empty(), "with no room nothing is taken and the remains stay")
		# The body fades: the gear is left lying loose.
		t._clear_inv()
		e["left_h"] = a.clock.hours - Remains.fade_days() * 24.0 - 1.0
		var loose0: int = a.entities.items_near(at, 3.0).size()
		Remains.step(a, id, e, 1.0)
		var sticks := 0
		for iid in a.entities.items_near(at, 3.0):
			var ie := a.entities.get_entity(int(iid))
			if str(ie.get("item", "")) == "stick":
				sticks += int(ie.get("count", 1))
		t.check(a.entities.get_entity(id).is_empty() and a.entities.items_near(at, 3.0).size() == loose0 + 1 and sticks >= 3,
			"after %d days the body is gone and the gear lies loose where it was" % int(Remains.fade_days()))
		for iid in a.entities.items_near(at, 3.0):
			if str(a.entities.get_entity(int(iid)).get("item", "")) == "stick":
				a.entities.remove(int(iid))

	# Nothing carried: no remains.
	t._clear_inv()
	PlayerSurvival.die(a, 1, "thirst")
	t.check(a.entities.near(at, 3.0, Remains.TYPE).is_empty(), "dying with nothing carried leaves no remains")
	a.players[1] = saved_p


static func _nodes(n: Node) -> int:
	var k := 1
	for ch in n.get_children():
		k += _nodes(ch)
	return k
