extends RefCounted
## What may share a slot or a pile, and what goes on ageing wherever it is
## carried (StackState, CarriedStacks; Block, 2026-12-28, from the code
## review; docs/design/stack-state.md): identical empty things with a stack
## limit of 1 pile up to 4 and nothing that holds something does, part-done
## work averages and flags keep apart, no container goes inside another by
## way of a belt, food and clay age in the other hand, on a belt that isn't
## worn, in a basket in the hotbar and in a jar carried or carted, people
## don't take a filled vessel in trade, and a firing or a lifted furnace
## shaft gives back all of what was in it. A found step.


static func run(t) -> void:
	print("-- what stacks and piles together, and what ages out of sight")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the stack checks")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_inv: Dictionary = a.players[1]["inv"]
	a.players[1]["inv"] = Inventory.create()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 0.7))
	_kinds(t)
	_piles(t, a, site)
	_nesting(t)
	_ageing(t, a)
	_slump(t)
	_trade(t, a)
	_hand_over(t, a, site)
	_shaft(t, a, site)
	a.players[1]["inv"] = saved_inv
	t._put_player(saved_pos)


static func _st(item: String, n := 1, more := {}) -> Dictionary:
	var st := Quality.make_stack(item, n)
	st.merge(more, true)
	return st


static func _kinds(t) -> void:
	var same := Inventory.same_kind
	t.check(same.call(_st("clay_pot"), _st("clay_pot")), "two empty pots are alike")
	for more: Dictionary in [{"water_l": 0.5}, {"cu_kg": 0.4}, {"dur": 40.0}, {"contents": [_st("hazelnuts")]}, {"burn_h": 2.0}, {"map": {"page": 1}}, {"dry": 0.4}, {"piece": {"rid": "x"}}, {"smith": {"back": -1}}]:
		t.check(not same.call(_st("clay_pot", 1, more), _st("clay_pot", 1, more.duplicate(true))), "two pots with %s stay apart, even when equal" % str(more.keys()[0]))
	t.check(same.call(_st("clay_pot", 1, {"water_l": 0.0, "lid": ""}), _st("clay_pot")), "a key left at nothing is no difference")
	for flag: String in ["plies", "limed", "fire_soft", "fire_hard", "some_new_key"]:
		t.check(not same.call(_st("wet_mud_brick", 3, {flag: 2}), _st("wet_mud_brick", 3)), "%s on one side only keeps stacks apart" % flag)
		t.check(same.call(_st("wet_mud_brick", 3, {flag: 2}), _st("wet_mud_brick", 3, {flag: 2})), "%s on both joins them" % flag)
	var dst := _st("wet_mud_brick", 3, {"dry": 0.8})
	t.check(same.call(dst, _st("wet_mud_brick", 1)), "bricks at different dryness join")
	Inventory.merge_stack(dst, _st("wet_mud_brick", 1), 1)
	t.check(int(dst["count"]) == 4 and is_equal_approx(float(dst["dry"]), 0.6), "and dry as the average of them (%.2f)" % float(dst["dry"]))
	var meat := _st("meat_raw", 1, {"brine_h": 6.0, "spoil": 0.4})
	Inventory.merge_stack(meat, _st("meat_raw", 2, {"spoil": 0.1}), 2)
	t.check(is_equal_approx(float(meat["brine_h"]), 2.0) and is_equal_approx(float(meat["spoil"]), 0.2), "hours in brine and freshness average by count too")
	var fish := _st("fish_raw", 1, {"smoke": 6.0, "smoke_q": 90.0})
	Inventory.merge_stack(fish, _st("fish_raw", 1, {"smoke": 2.0, "smoke_q": 50.0}), 1)
	t.check(is_equal_approx(float(fish["smoke"]), 4.0) and is_equal_approx(float(fish["smoke_q"]), 80.0), "smoke's quality is weighted by the hours smoked (%.1f)" % float(fish["smoke_q"]))


## Set down through the authority, on one spot.
static func _piles(t, a: GameAuthority, site: Vector3i) -> void:
	var at := Vector3(site.x + 0.25, site.y + 1.0, site.z + 0.25)
	var inv := a.inventory(1)
	var ids := {}
	for i in 5:
		inv["hotbar"][0] = _st("crucible")
		var r := a.request_drop(1, "hotbar:0", -1, at)
		ids[int(r.get("id", -1))] = true
	var counts := ids.keys().map(func(id: int) -> int: return int(a.entities.get_entity(id).get("count", 0)))
	counts.sort()
	t.check(counts == [1, 4], "four empty crucibles make one pile, the fifth starts another (%s)" % str(counts))
	for id in ids:
		a.entities.remove(id)
	ids.clear()
	for i in 2:
		inv["hotbar"][0] = _st("crucible", 1, {"cu_kg": 0.5 + i, "cu_q": 60.0})
		var r := a.request_drop(1, "hotbar:0", -1, at)
		ids[int(r.get("id", -1))] = true
	var kg := 0.0
	for id in ids:
		var e := a.entities.get_entity(id)
		kg += float(e.get("cu_kg", 0.0)) * int(e.get("count", 1))
		a.entities.remove(id)
	t.check(ids.size() == 2 and is_equal_approx(kg, 2.0), "two crucibles with copper in them lie apart, each with its own (%.1f kg)" % kg)


static func _belt(hung: Array) -> Dictionary:
	var b := _st("leather_belt")
	var h := Belt.hangs_of(b)
	for i in hung.size():
		h[i] = hung[i]
	return b


static func _pouch(first: Variant) -> Dictionary:
	var p := _st("leather_pouch")
	p["contents"] = [first, null, null, null]
	return p


static func _nesting(t) -> void:
	var inv := Inventory.create()
	inv["back"][0] = _st("bark_basket")
	inv["back"][0]["contents"] = [null, null, null, null, null, null]
	inv["worn"][Inventory.WORN_SLOTS.find("belt")] = _belt([_pouch(null)])
	var full := _belt([_pouch(_st("hazelnuts"))])
	t.check(Inventory.refuse(inv, "pack:0", full) != "", "a belt with a pouch on it doesn't go in the basket")
	t.check(Inventory.refuse(inv, "pack:0", _belt([_st("flint_knife")])) != "" and Inventory.refuse(inv, "pack:0", _belt([])) == "", "nor one with a knife on it (Block, 2026-12-28); a bare one does")
	t.check(Inventory.refuse(inv, "pouch:0", _st("cord_belt")) == "" or Inventory.unit_weight("cord_belt") > Belt.pouch_max_kg("leather_pouch"), "a bare cord belt goes in a pouch if it is light enough")
	t.check(Inventory.refuse(inv, "pouch:0", _belt([_st("flint_knife")])) != "", "a belt with something on it goes in no pouch")
	t.check(Inventory.refuse(inv, "pouch:0", _st("hazelnuts", 1, {"water_l": 1.0})) != "", "a thing is weighed for the pouch with what is in it")


static func _ageing(t, a: GameAuthority) -> void:
	var inv := a.inventory(1)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null
	var basket := _st("bark_basket")
	basket["contents"] = [_st("meat_raw"), null, null, null, null, null]
	var bare := _st("storage_jar")
	bare["contents"] = [_st("meat_raw"), null, null, null, null, null]
	var tight := bare.duplicate(true)
	tight["sealed"] = true
	inv["hotbar"][0] = basket
	inv["hotbar"][1] = _belt([_pouch(_st("raspberries", 4))])
	inv["hotbar"][2] = _st("meat_raw")
	inv["offhand"][0] = _st("meat_raw")
	a.players[1][Lifting.KEY] = {"type": "storage", "item": tight}
	Spoilage.step_players(a, 2.0, a.clock.hours)
	var open := Spoilage.frac(inv["hotbar"][2])
	t.check(open > 0.0 and is_equal_approx(Spoilage.frac(inv["offhand"][0]), open), "meat in the other hand spoils like meat in the hotbar")
	t.check(is_equal_approx(Spoilage.frac(basket["contents"][0]), open), "so does meat in a basket in the hotbar")
	t.check(Spoilage.frac(inv["hotbar"][1]["hangs"][0]["contents"][0]) > 0.0, "and berries in a pouch on a belt you aren't wearing")
	var seal := float(Storage.cdef("storage_jar")["sealed_mult"])
	t.check(is_equal_approx(Spoilage.frac(tight["contents"][0]), open * seal), "a sealed jar carried in both arms keeps it as well as one set down (%.4f of %.4f)" % [Spoilage.frac(tight["contents"][0]), open])
	a.players[1].erase(Lifting.KEY)

	# On a sledge: the sealed jar keeps better than the plain one, and that better than the open deck.
	var pos: Vector3 = a.players[1]["pos"]
	var sledge := _st("plank_sledge")
	sledge["contents"] = [_st("meat_raw")]
	var jars := [bare.duplicate(true), tight.duplicate(true)]
	for j in jars:
		j["contents"] = [_st("meat_raw")]
	var e := {"type": "storage", "pos": pos, "item": sledge, "id": -1, Lifting.CARGO: [{"type": "storage", "item": jars[0]}, {"type": "storage", "item": jars[1]}]}
	Storage.step(a, e, 2.0, a.clock.hours)
	var deck := Spoilage.frac(sledge["contents"][0])
	var plain := Spoilage.frac(jars[0]["contents"][0])
	var kept := Spoilage.frac(jars[1]["contents"][0])
	t.check(kept > 0.0 and kept < plain and plain < deck, "on a sledge a jar keeps food better than the open deck, and a sealed one better still (%.4f, %.4f, %.4f)" % [deck, plain, kept])


static func _slump(t) -> void:
	var inv := Inventory.create()
	inv["offhand"][0] = _st("unfired_bowl")
	var basket := _st("bark_basket")
	basket["contents"] = [_st("unfired_pot"), null]
	inv["hotbar"][3] = basket
	var wet := CarriedStacks.all(inv).filter(func(st: Dictionary) -> bool: return Pottery.is_greenware(str(st["item"])))
	t.check(wet.size() == 2, "unfired clay is found in the other hand and in a basket in the hotbar, where deep water reaches it (%d)" % wet.size())


static func _trade(t, a: GameAuthority) -> void:
	var inv := a.inventory(1)
	var seen := 0
	for id: String in GameData.items():
		var vessel := WaterContainers.holds_water(id) or GameData.item(id).has("container")
		if not vessel or Settlements.unit_worth(_st(id)) <= 0.0:
			continue
		seen += 1
		var full := _st(id, 1, {"water_l": 0.5} if WaterContainers.holds_water(id) else {"contents": [_st("hazelnuts")]})
		inv["hotbar"][0] = full
		var got := Settlements.given(a, 1, [["hotbar:0", 1, Storage.selection_key(full)]])
		inv["hotbar"][0] = _st(id)
		var empty := Settlements.given(a, 1, [["hotbar:0", 1, Storage.selection_key(inv["hotbar"][0])]])
		t.check(got.has("why") and empty.has("stacks"), "people take %s in trade empty, not filled" % id)
	inv["hotbar"][0] = null
	t.check(seen > 0, "some vessels are worth something to people (%d)" % seen)


static func _hand_over(t, a: GameAuthority, site: Vector3i) -> void:
	var inv := a.inventory(1)
	var lim := Inventory.stack_limit("potsherd")
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = _st("clay_pot")
	inv["back"][0] = null
	inv["hotbar"][0] = _st("potsherd", lim - 1)
	var before := a.entities.of_type("item").map(func(e: Dictionary) -> int: return int(e["id"]))
	t.check(Pottery.hand_over(a, 1, _st("potsherd", 3)), "three potsherds with room for one are handed over")
	var lying := 0
	for e in a.entities.of_type("item").duplicate():
		if not int(e["id"]) in before and str(e["item"]) == "potsherd":
			lying += int(e.get("count", 1))
			a.entities.remove(int(e["id"]))
	t.check(int(inv["hotbar"][0]["count"]) == lim and lying == 2, "one in the hand and two at your feet, none lost (%d)" % lying)
	t.check(not Pottery.hand_over(a, 1, _st("potsherd", 3)), "with no room at all nothing is taken out")
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null


static func _shaft(t, a: GameAuthority, site: Vector3i) -> void:
	var inv := a.inventory(1)
	var shaft := ""
	for id: String in GameData.items():
		if ShaftFurnace.is_shaft(id):
			shaft = id
	var pos := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	a.players[1]["pos"] = pos + Vector3(0, 0, -1.2)
	var e := {"type": "fire", "stage": "out", "pos": pos, "furnace": {"lined": true, "tuyere": true, "shaft": {
		"st": _st(shaft), "charge": [], "pool": 0.3, "pool_q": 70.0, "cakes": 0, "cake_q": 50.0, "t": 10.0, "metal": "tin"}}}
	var id := a.entities.add(e)
	e = a.entities.get_entity(id)
	t.check(ShaftFurnace.interact(a, 1, id, e).get("ok", false), "an emptied shaft with a little metal left in it lifts off")
	var addr := ""
	for pair in Inventory.stacks(inv):
		if str(pair[1]["item"]) == shaft:
			addr = str(pair[0])
	t.check(addr != "", "the shaft is carried")
	if addr != "":
		t.check(Settlements.given(a, 1, []).has("stacks") and StackState.filled(Inventory.get_slot(inv, addr)), "and counts as holding metal")
		var r := ShaftFurnace._stack_on(a, 1, id, e, addr)
		var sh := ShaftFurnace.shaft_of(e)
		t.check(r.get("ok", false) and is_equal_approx(float(sh.get("pool", 0.0)), 0.3) and ShaftFurnace.metal_in(sh) == "tin",
			"set back on, the metal is still in it (%s, %.2f kg)" % [ShaftFurnace.metal_in(sh), float(sh.get("pool", 0.0))])
	a.entities.remove(id)
