extends RefCounted
## Smoke checks for the start of copper working (M8, asked for by Block,
## 2026-12-18): placer copper in stream beds traced upstream (Panning.
## richness), panning with the panning dish, the plank sluice, native copper
## freed from copper ore rock, and the charcoal clamp on a woodpile
## (Charcoal). Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Copper working: placer copper, panning, the sluice, the charcoal clamp")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t.check(GameData.item("native_copper").get("quarried", {}).get("from", "") == "copper_ore", "breaking copper ore can free a native copper nugget (Block)")

	# Placer copper: stream beds downstream of copper ore hold colour, most
	# stream beds hold little or none, and still ponds less than running water.
	var rich := Vector2i(-1, -1)
	var poor := Vector2i(-1, -1)
	var flowing := 0
	var coloured := 0
	for z in range(0, 1024, 6):
		for x in range(0, 1024, 6):
			if w.flow_at(x, z).length() < 0.15:
				continue
			flowing += 1
			var r := Panning.richness(w, x, z)
			if r > 0.06:
				coloured += 1
			if r > 0.35 and rich.x < 0 and _bed_spot(w, x, z).y >= 0:
				rich = Vector2i(x, z)
			if r == 0.0 and poor.x < 0 and _bed_spot(w, x, z).y >= 0:
				poor = Vector2i(x, z)
	t.check(flowing > 100 and coloured > flowing / 10 and coloured < flowing * 0.8,
		"some stream beds show copper colour, most don't (%d of %d)" % [coloured, flowing])
	t.check(rich.x >= 0 and poor.x >= 0, "found a rich and a barren stream bed to pan (%s, %s)" % [rich, poor])
	if rich.x < 0 or poor.x < 0:
		return

	# Panning: swirls finish a panful; a barren bed gives nothing and says so.
	t._clear_inv()
	a.give(1, Panning.ITEM, 1)
	t._select(Panning.ITEM)
	var need := int(Panning.cfg()["swirls"])
	var res := _pan_full(t, a, w, poor, need)
	t.check(res.get("completed", false) and int(res.get("grains", -1)) == 0 and a.count_item(1, "malachite_grains") == 0,
		"a panful from a barren bed takes %d swirls and shows no colour" % need)
	var ok_dur := Durability.fraction(Inventory.held(a.inventory(1))) < 1.0
	t.check(ok_dur, "the panning dish wears with each panful")
	# A rich bed gives malachite grains, and working one spot makes it poorer.
	var r0 := Panning.pay_left(a, rich.x, rich.y)
	var grains := 0
	for k in 10:
		res = _pan_full(t, a, w, rich, need)
		grains += int(res.get("grains", 0))
	t.check(grains >= 8 and a.count_item(1, "malachite_grains") == grains, "ten panfuls from a rich bed give malachite grains (%d)" % grains)
	t.check(Panning.pay_left(a, rich.x, rich.y) < r0, "panning a spot works it poorer (%.2f -> %.2f)" % [r0, Panning.pay_left(a, rich.x, rich.y)])
	t.check(Panning.reading(0.5) != Panning.reading(0.0) and not Panning.reading(0.0).contains("0"), "the pan's tail reads differently rich and barren, in words")
	var deep := {"kind": "water", "micro": Vector3i(rich.x * 2, 200, rich.y * 2)}
	t.check(not a.request_place(1, "", deep).get("ok", true), "panning where there's no water is refused")
	var nug := Panning.roll(1.0, 0.0, 1.0, RandomNumberGenerator.new())
	t.check(nug == Vector2i(0, 1), "a nugget is rolled with chance nugget x richness")

	# The sluice: set in running water, fed gravel, washes it over game hours.
	t._clear_inv()
	a.give(1, Sluices.ITEM, 1)
	a.give(1, "gravel", 6)
	t._select(Sluices.ITEM)
	var spot := _bed_spot(w, rich.x, rich.y)
	t._stand(Vector3(rich.x + 0.5, spot.y * 0.5 + 0.5, rich.y + 0.5))
	res = a.request_place(1, "", _water_target(spot))
	var sid := int(res.get("id", -1))
	t.check(res.get("ok", false) and a.entities.get_entity(sid).get("type", "") == Sluices.TYPE and a.count_item(1, Sluices.ITEM) == 0,
		"the plank sluice is set in the stream (%s)" % res.get("reason", ""))
	if sid >= 0:
		t._select("gravel")
		for k in 6:
			a.request_place(1, "", {"kind": "entity", "id": sid})
		var se := a.entities.get_entity(sid)
		t.check(int(se["loads"]) == 6 and a.count_item(1, "gravel") == 0, "gravel is shovelled into the sluice (6 loads)")
		res = a.request_interact(1, {"kind": "entity", "id": sid})
		t.check(not res.get("ok", true), "nothing to take while the loads still wash")
		a.cure_now()
		a.clock.hours += 4.0
		a.cure_now()
		se = a.entities.get_entity(sid)
		t.check(int(se["loads"]) == 0 and int(se["grains"]) > 0, "the current washes the loads over game hours, leaving grains behind the riffles (%d)" % int(se["grains"]))
		var before := a.count_item(1, "malachite_grains")
		res = a.request_interact(1, {"kind": "entity", "id": sid})
		t.check(res.get("ok", false) and a.count_item(1, "malachite_grains") > before, "E takes the catch out of the sluice")
		res = a.request_interact(1, {"kind": "entity", "id": sid})
		t.check(res.get("ok", false) and a.entities.get_entity(sid).is_empty() and a.count_item(1, Sluices.ITEM) == 1, "an empty sluice comes back up with E")

	# The charcoal clamp: a woodpile covered with earth, lit, charred, opened.
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the charcoal clamp")
	if site == Vector3i(-1, -1, -1):
		a.players[1]["pos"] = saved_pos
		return
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	a.give_stack(1, _wood("firewood", "oak", "seasoned", 12))
	a.give_stack(1, _wood("firewood", "oak", "seasoned", 12))
	t._select("firewood")
	res = a.request_place(1, "", t._top_target(site))
	var pid := int(res.get("id", -1))
	t.check(pid >= 0 and a.entities.get_entity(pid).get("type", "") == "woodpile", "firewood starts a woodpile")
	if pid < 0:
		a.players[1]["pos"] = saved_pos
		return
	for k in 23:
		a.request_place(1, "", {"kind": "entity", "id": pid})
	var pile := a.entities.get_entity(pid)
	var need_loads := Charcoal.cover_need(a, pile)
	t.check(need_loads >= 2 and not Charcoal.in_pit(a, pile), "a pile on open ground needs %d loads of earth" % need_loads)
	a.give(1, "dirt", need_loads + 1)
	a.give_stack(1, _ember(a))
	t._select("smouldering_amadou")
	res = a.request_place(1, "", {"kind": "entity", "id": pid})
	t.check(not res.get("ok", true) and not Charcoal.lit(pile), "an uncovered pile won't be lit as a clamp")
	t._select("dirt")
	for k in need_loads:
		res = a.request_place(1, "", {"kind": "entity", "id": pid})
	t.check(res.get("ok", false) and Charcoal.cover_loads(pile) == need_loads, "dirt heaps over the pile until it's covered")
	t.check(not a.request_place(1, "", {"kind": "entity", "id": pid}).get("ok", true), "no more earth once it's covered")
	a.give_stack(1, _wood("firewood", "oak", "seasoned", 1))
	t._select("firewood")
	t.check(not a.request_place(1, "", {"kind": "entity", "id": pid}).get("ok", true), "no more wood goes on a clamp")
	res = a.request_interact(1, {"kind": "entity", "id": pid})
	t.check(res.get("ok", false) and res.get("item", "") == "dirt" and Charcoal.cover_loads(pile) == need_loads - 1, "E takes the top load of earth back before it's lit")
	t._select("dirt")
	a.request_place(1, "", {"kind": "entity", "id": pid})
	t._select("smouldering_amadou")
	res = a.request_place(1, "", {"kind": "entity", "id": pid})
	t.check(res.get("ok", false) and Charcoal.lit(pile) and a.count_item(1, "smouldering_amadou") == 0, "a carried ember lights the covered clamp (and is used up)")
	var hrs := float(pile["char_h"])
	t.check(hrs > 12.0 and hrs < 60.0, "it chars for a day or two of game time (%.0f h)" % hrs)
	res = a.request_interact(1, {"kind": "entity", "id": pid})
	t.check(not res.get("ok", true) and Charcoal.lit(pile), "a charring clamp can't be opened")
	a.clock.hours += hrs + 1.0
	a.cure_now()
	t.check(bool(pile.get("charred", false)) and not Charcoal.can_open(a, pile), "once charred it still has to cool")
	a.clock.hours += float(Charcoal.cfg()["cool_h"])
	var y := Charcoal.yield_of(a, pile)
	t._clear_inv()
	res = a.request_interact(1, {"kind": "entity", "id": pid})
	t.check(res.get("ok", false) and a.count_item(1, "charcoal") == int(y[0]) and int(y[0]) > 20 and a.entities.get_entity(pid).is_empty(),
		"the cooled clamp opens into charcoal (%d pieces, quality %d) and the earth comes back" % [int(y[0]), roundi(float(y[1]))])
	t.check(a.count_item(1, "dirt") == need_loads, "the earth comes back")
	# Wood matters: green pine chars slower into less, poorer charcoal than seasoned oak.
	var oak := {"pos": Vector3(site) + Vector3(0.5, 1, 0.5), "stacks": [_wood("firewood", "oak", "seasoned", 10)]}
	var pine := {"pos": Vector3(site) + Vector3(0.5, 1, 0.5), "stacks": [_wood("firewood", "pine", "green", 10)]}
	var yo := Charcoal.yield_of(a, oak)
	var yp := Charcoal.yield_of(a, pine)
	t.check(int(yp[0]) < int(yo[0]) and float(yp[1]) < float(yo[1]) and Charcoal.char_hours(pine) > Charcoal.char_hours(oak),
		"green pine gives less, poorer charcoal, slower, than seasoned oak (%d q%d vs %d q%d)" % [int(yp[0]), roundi(float(yp[1])), int(yo[0]), roundi(float(yo[1]))])
	a.players[1]["pos"] = saved_pos


## Finish one panful at stream column c with the held dish.
static func _pan_full(t, a: GameAuthority, w: VoxelWorld, c: Vector2i, need: int) -> Dictionary:
	var spot := _bed_spot(w, c.x, c.y)
	t._stand(Vector3(c.x + 0.5, spot.y * 0.5 + 0.5, c.y + 0.5))
	var res := {}
	for k in need:
		res = a.request_place(1, "", _water_target(spot))
	return res


## The top water micro cell over column (x, z) when its bed is pannable and
## shallow enough, else y = -1.
static func _bed_spot(w: VoxelWorld, x: int, z: int) -> Vector3i:
	var h := w.gen_height(x, z)
	if h < 0:
		return Vector3i(-1, -1, -1)
	var top := -1
	for my in range(h * 2 + 2, h * 2 + 8):
		if w.get_micro(x * 2, my, z * 2) == VoxelDefs.WATER:
			top = my
	if top < 0:
		return Vector3i(-1, -1, -1)
	var bd := Panning.bed_under(w, Vector3i(x * 2, top, z * 2))
	var bed: Vector3i = bd[0]
	if bed.y < 0 or float(bd[1]) > float(Panning.cfg()["max_depth_m"]) or not Panning.pannable(w.get_micro(bed.x, bed.y, bed.z), Panning.cfg()["beds"]):
		return Vector3i(-1, -1, -1)
	return Vector3i(x * 2, top, z * 2)


static func _water_target(spot: Vector3i) -> Dictionary:
	return {"kind": "water", "micro": spot, "normal": Vector3i(0, 1, 0)}


static func _wood(item: String, sp: String, cond: String, n: int) -> Dictionary:
	return Quality.make_stack(item, n, [{"material": sp, "condition": cond}])


static func _ember(a: GameAuthority) -> Dictionary:
	var st := Quality.make_stack("smouldering_amadou", 1)
	st["ember_until"] = a.clock.hours + 3.0
	return st
