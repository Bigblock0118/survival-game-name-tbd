extends RefCounted
## Smoke checks for Block's 2026-12-19 playtest asks "pick up placed items
## easier" and "a way to choose what to pull from a woodpile" (Block chose
## hold E + a woodpile list on a card): hold E (request_take_up, TakeUp)
## picks a placed thing up whole with what is in it, as far as it fits; E on
## a woodpile of mixed wood opens the list, and request_woodpile_take takes
## the chosen wood. Kept in its own file; run from smoke_test.gd with `t` =
## the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- hold E to pick up placed things, and the woodpile list")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the take-up tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var saved_back = a.inventory(1)["back"][0]
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.2))
	var top: Dictionary = t._top_target(site)

	# Co-op: clients can use both.
	t.check(ReplicaAuthority.FORWARDED.has("request_take_up") and ReplicaAuthority.FORWARDED.has("request_woodpile_take"),
		"hold E and the woodpile list are forwarded for co-op clients")

	# Which things hold E works on.
	t.check(TakeUp.holds({"type": "storage", "item": {"item": "bark_basket"}}) and TakeUp.holds({"type": "workpiece"})
		and TakeUp.holds({"type": "fire", "stage": "laid", "lay": [{"item": "stick"}]}) and not TakeUp.holds({"type": "fire", "stage": "fuel"})
		and not TakeUp.holds({"type": "fire", "stage": "out", "lay": [], "tinder": {}, "cook": []})
		and not TakeUp.holds({"type": "item"}) and not TakeUp.holds({"type": "animal"})
		and not TakeUp.holds({"type": "woodpile", "stacks": [], "cover": [{"item": "loose_dirt"}]}),
		"hold E takes up set-down things, an unlit fire's wood, never a burning fire, a bare pit, a charcoal mound or an animal")

	# --- Woodpile with two kinds: the list.
	t._give_raw("firewood", "birch", "seasoned", 3)
	t._give_raw("billet", "oak", "green", 2)
	t._select("firewood")
	var r: Dictionary = a.request_place(1, "", top)
	var pid_: int = r.get("id", -1)
	var pile := ents.get_entity(pid_)
	t.check(not pile.is_empty(), "firewood starts a woodpile for the list test (%s)" % r.get("reason", ""))
	if pile.is_empty():
		_done(t, a, saved_pos)
		return
	a.request_place(1, "", {"kind": "entity", "id": pid_})
	a.request_place(1, "", {"kind": "entity", "id": pid_})
	t._select("billet")
	a.request_place(1, "", {"kind": "entity", "id": pid_})
	a.request_place(1, "", {"kind": "entity", "id": pid_})
	t.check(Woodpiles.piece_count(pile) == 5 and (pile["stacks"] as Array).size() == 2, "the pile holds 3 firewood and 2 raw timber")
	t.check(str(Woodpiles.by_dryness(pile)[0]["item"]) == "firewood", "the list shows the dry firewood first")
	r = a.request_interact(1, {"kind": "entity", "id": pid_})
	t.check(r.get("action", "") == "open_woodpile" and int(r.get("id", -1)) == pid_, "E on a pile of two kinds opens the list")
	t.check(a.count_item(1, "billet") == 0 and a.count_item(1, "firewood") == 0, "opening the list takes nothing")
	# Take the raw timber, though it isn't the driest. Never substitute a
	# different stack if the row no longer matches.
	var billet_key := Woodpiles.selection_key(pile["stacks"][1])
	r = a.request_woodpile_take(1, pid_, 0, billet_key, 1)
	t.check(not r.get("ok", true) and Woodpiles.piece_count(pile) == 5, "a stale index takes nothing")
	r = a.request_woodpile_take(1, pid_, 1, billet_key, 1)
	t.check(r.get("ok", false) and a.count_item(1, "billet") == 1 and Woodpiles.piece_count(pile) == 4,
		"the list takes one green raw timber, not the driest piece (%s)" % r.get("reason", ""))
	var firewood_key := Woodpiles.selection_key(pile["stacks"][0])
	r = a.request_woodpile_take(1, pid_, 5, firewood_key, -1)
	t.check(not r.get("ok", true) and Woodpiles.piece_count(pile) == 4, "an out-of-range row takes nothing")
	r = a.request_woodpile_take(1, pid_, 0, firewood_key, -1)
	t.check(r.get("ok", false) and a.count_item(1, "firewood") == 3 and int(r.get("count", 0)) == 3, "Take all takes every firewood")
	r = a.request_woodpile_take(1, pid_, 0, firewood_key, 1)
	t.check(not r.get("ok", true), "asking for wood that isn't on the pile is refused (%s)" % r.get("reason", ""))
	# One kind left: E takes a piece straight away.
	r = a.request_interact(1, {"kind": "entity", "id": pid_})
	t.check(r.get("action", "") == "take" and a.count_item(1, "billet") == 2 and ents.get_entity(pid_).is_empty(),
		"with one kind left, E takes a piece; the empty pile goes")

	# --- Hold E on a woodpile: the whole pile, as far as it fits.
	t._clear_inv()
	t._give_raw("firewood", "pine", "green", 4)
	t._give_raw("kindling", "pine", "seasoned", 3)
	t._select("firewood")
	r = a.request_place(1, "", top)
	pid_ = r.get("id", -1)
	for i in 3:
		a.request_place(1, "", {"kind": "entity", "id": pid_})
	t._select("kindling")
	for i in 3:
		a.request_place(1, "", {"kind": "entity", "id": pid_})
	t.check(Woodpiles.piece_count(ents.get_entity(pid_)) == 7, "a second pile of 4 firewood and 3 kindling")
	_fill_inv(a, 1)
	r = a.request_take_up(1, {"kind": "entity", "id": pid_})
	t.check(not r.get("ok", true) and Woodpiles.piece_count(ents.get_entity(pid_)) == 7, "with no room, hold E takes nothing and says so (%s)" % r.get("reason", ""))
	t._clear_inv()
	r = a.request_take_up(1, {"kind": "entity", "id": pid_})
	t.check(r.get("ok", false) and ents.get_entity(pid_).is_empty() and a.count_item(1, "firewood") == 4 and a.count_item(1, "kindling") == 3,
		"hold E takes the whole pile into the inventory")

	# --- Big storage with things in it: emptied into the inventory, then picked up.
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = Quality.make_stack("storage_basket")
	a.request_select(1, 0)
	r = a.request_place(1, "", top)
	var sid: int = r.get("id", -1)
	t.check(not ents.get_entity(sid).is_empty(), "a coiled storage basket is set down (%s)" % r.get("reason", ""))
	t._give_raw("stick", "hazel", "seasoned", 5)
	t._select("stick")
	a.request_place(1, "", {"kind": "entity", "id": sid})
	t.check(Storage.used(ents.get_entity(sid)) == 1 and a.count_item(1, "stick") == 0, "the sticks go into it")
	r = a.request_take_up(1, {"kind": "entity", "id": sid})
	t.check(r.get("ok", false) and ents.get_entity(sid).is_empty() and a.count_item(1, "stick") == 5 and a.count_item(1, "storage_basket") == 1,
		"hold E empties the big basket into your inventory and picks it up (%s)" % r.get("reason", ""))

	# --- A small basket comes up with its contents inside.
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = Quality.make_stack("bark_basket")
	a.request_select(1, 0)
	r = a.request_place(1, "", top)
	sid = r.get("id", -1)
	t._give_raw("stick", "hazel", "seasoned", 2)
	t._select("stick")
	a.request_place(1, "", {"kind": "entity", "id": sid})
	r = a.request_take_up(1, {"kind": "entity", "id": sid})
	var bk = null
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "bark_basket" and Storage.used({"type": "storage", "item": pair[1]}) > 0:
			bk = pair[1]   # wherever it went (a free back slot wears it)
	t.check(r.get("ok", false) and ents.get_entity(sid).is_empty() and bk != null and Storage.used({"type": "storage", "item": bk}) == 1,
		"a bark basket comes up with the sticks still in it")

	# --- An untouched workpiece comes straight back.
	t._clear_inv()
	t._give_raw("stick", "hazel", "seasoned", 1)
	t._select("stick")
	r = a.request_place(1, "", top)
	var wid := -1
	for e in ents.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 1.5, "workpiece"):
		wid = int(e["id"])
	t.check(wid >= 0 and TakeUp.holds(ents.get_entity(wid)), "a stick laid on the ground is a workpiece hold E works on (%s)" % r.get("reason", ""))
	if wid >= 0:
		r = a.request_take_up(1, {"kind": "entity", "id": wid})
		t.check(r.get("ok", false) and ents.get_entity(wid).is_empty() and a.count_item(1, "stick") == 1, "hold E picks the laid stick back up (%s)" % r.get("reason", ""))

	# --- A drying rack: the bark on it, then the rack.
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = Quality.make_stack("drying_rack")
	a.request_select(1, 0)
	r = a.request_place(1, "", top)
	var rid: int = r.get("id", -1)
	t._give_raw("birch_bark", "birch_bark", "fresh", 3)
	t._select("birch_bark")
	for i in 3:
		a.request_place(1, "", {"kind": "entity", "id": rid})
	t.check(DryingRacks.piece_count(ents.get_entity(rid)) == 3, "three pieces of bark hang on a rack (%s)" % r.get("reason", ""))
	r = a.request_take_up(1, {"kind": "entity", "id": rid})
	t.check(r.get("ok", false) and ents.get_entity(rid).is_empty() and a.count_item(1, "birch_bark") == 3 and a.count_item(1, "drying_rack") == 1,
		"hold E takes the bark and the rack down together")

	# --- An unlit fire: its tinder and wood come back.
	t._clear_inv()
	t._give_raw("wood_scraps", "pine", "seasoned", 2)
	t._select("wood_scraps")
	r = a.request_place(1, "", top)
	var fid: int = r.get("id", -1)
	var f := ents.get_entity(fid)
	if not f.is_empty():
		a.request_place(1, "", {"kind": "entity", "id": fid})
		r = a.request_take_up(1, {"kind": "entity", "id": fid})
		t.check(r.get("ok", false) and (f["lay"] as Array).is_empty() and (f["tinder"] as Dictionary).is_empty() and a.count_item(1, "wood_scraps") == 2
			and a.count_item(1, "tinder_bundle") == 0,
			"hold E on an unlit fire takes back all its tinder and wood: scraps laid as tinder come back as scraps (%s)" % r.get("reason", ""))
		ents.remove(fid)
	else:
		t.check(false, "dry scraps lay a fire for the take-up test (%s)" % r.get("reason", ""))
	a.inventory(1)["back"][0] = saved_back
	_done(t, a, saved_pos)


## Fill every free slot with a full stack of something that isn't wood.
static func _fill_inv(a: GameAuthority, pid: int) -> void:
	var inv := a.inventory(pid)
	for addr in Inventory.addresses(inv):
		if addr != "back:0" and addr != "offhand:0" and Inventory.get_slot(inv, addr) == null:
			Inventory._put(inv, addr, Quality.make_stack("chert_flake", Inventory.stack_limit("chert_flake")))


static func _done(t, a: GameAuthority, saved_pos: Vector3) -> void:
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
