extends RefCounted
## Smoke checks for EntityManager.typed_shared (the efficiency audit,
## 2026-12-21): the same list as `typed`, kept until an entity of that type
## is added, removed or changes type, so animal scans many times a frame
## don't sort and copy every animal each time. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func _ids(list: Array) -> Array:
	var out := []
	for e in list:
		out.append(int(e["id"]))
	return out


static func run(t) -> void:
	print("-- typed_shared: one animal list kept until animals come or go")
	var em := EntityManager.new()
	var a := em.add({"type": "animal", "species": "deer", "pos": Vector3(1, 0, 1)})
	em.add({"type": "item", "item": "stick", "pos": Vector3(2, 0, 2)})
	var b := em.add({"type": "animal", "species": "boar", "pos": Vector3(3, 0, 3)})
	var first := em.typed_shared("animal")
	t.check(_ids(first) == _ids(em.typed("animal")) and _ids(first) == [a, b], "it lists the same animals as typed, in id order")
	em.add({"type": "item", "item": "stone", "pos": Vector3(4, 0, 4)})
	(em.get_entity(a) as Dictionary)["pos"] = Vector3(9, 0, 9)
	em.moved(a)
	em.changed(b)
	t.check(is_same(em.typed_shared("animal"), first), "other types coming, and animals moving or changing, keep the same list")
	var c := em.add({"type": "animal", "species": "hare", "pos": Vector3(5, 0, 5)})
	var second := em.typed_shared("animal")
	t.check(not is_same(second, first) and _ids(second) == [a, b, c], "a new animal makes a new list")
	t.check(_ids(first) == [a, b], "a list being read isn't changed under its reader")
	em.remove(a)
	t.check(_ids(em.typed_shared("animal")) == [b, c], "a removed animal leaves the list")
	em.put({"id": b, "type": "item", "item": "stick", "pos": Vector3(3, 0, 3)})
	t.check(_ids(em.typed_shared("animal")) == [c], "an animal turned into another type leaves the list")
	em.replace_all([{"id": 7, "type": "item", "item": "stick", "pos": Vector3()}], 8)
	t.check(em.typed_shared("animal").is_empty(), "replacing every entity leaves no stale animals")
	em.free()
