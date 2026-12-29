extends RefCounted
## Smoke checks for the third fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): what is in or on a thing isn't lost
## when the thing is used, stacked, stored or taken up: a full pot is no part,
## a twine snare keeps apart from a cord one, a belt goes in a basket or a box
## bare, and a craft whose recipe
## is gone gives back what was put in, and a coil pot that collapses says what
## is lost. Found by itself.


static func run(t) -> void:
	print("-- what is in and on things is kept")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_inv: Dictionary = a.players[1]["inv"]
	a.players[1]["inv"] = Inventory.create()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 0.7))
	_pots(t, a, site)
	_plies(t)
	_belts(t, a)
	_gone_recipe(t, a, site)
	_collapse(t, a, site)
	a.players[1]["inv"] = saved_inv
	t._put_player(saved_pos)


static func _pot(l := 0.0) -> Dictionary:
	var st := Quality.make_stack("clay_pot")
	if l > 0.0:
		st["water_l"] = l
		st["liquid"] = "water"
	return st


## Near `p`, how many of an item lie on the ground; they are swept up.
static func _lying(a: GameAuthority, p: Vector3, item: String) -> int:
	var n := 0
	for e in a.entities.near(p, 3.0, "item"):
		if str(e.get("item", "")) == item:
			n += int(e.get("count", 1))
			a.entities.remove(int(e["id"]))
	return n


static func _pots(t, a: GameAuthority, site: Vector3i) -> void:
	var inv := a.inventory(1)
	inv["hotbar"][0] = _pot(1.5)
	inv["hotbar"][1] = _pot()
	t.check(a.count_item(1, "clay_pot") == 2 and Inventory.count_free(inv, "clay_pot") == 1, "of a full and an empty pot, one is free to be used up")
	t.check(int(RecipeRequirements.carried(a, 1).get("clay_pot", 0)) == 1, "and the crafting list counts one")
	var got := Inventory.take_item(inv, "clay_pot", 2)
	t.check(got.size() == 1 and not StackState.filled(got[0]) and inv["hotbar"][0] != null and is_equal_approx(float(inv["hotbar"][0]["water_l"]), 1.5),
		"using pots up takes the empty one and leaves the full one its water")
	t.check(Workpieces.missing(a, 1, {"clay_pot": 1}).contains("fired clay pot") and not a.take(1, "clay_pot", 1), "with only the full one left, a pot is missing")
	inv["sel"] = 0
	var on := Workpieces.surface_at(a, t._top_target(site))
	t.check(Workpieces.lay_refusal(a, 1, _pot(1.0), on).contains("Empty the") and Workpieces.lay_refusal(a, 1, _pot(), on) == "", "only an empty pot is stock to break or build on")
	inv["offhand"][0] = Quality.make_stack("leather", 2)
	var p := HandAssembly.plan(a, 1, "pot_bellows")
	t.check(not p.get("ok", false) and (not HandAssembly.suits(GameData.recipe("pot_bellows")) or str(p["why"]).contains("Empty the")), "nor joined in the hands (%s)" % p.get("why", ""))
	a.players[1]["inv"] = Inventory.create()


static func _snare(plies := 0) -> Dictionary:
	var st := Quality.make_stack("snare")
	if plies > 0:
		st["state"]["plies"] = plies
	return st


static func _plies(t) -> void:
	t.check(Inventory.same_kind(_snare(), _snare()) and Inventory.same_kind(_snare(2), _snare(2)), "snares tied from the same cord are alike")
	t.check(not Inventory.same_kind(_snare(2), _snare()) and not Inventory.same_kind(_snare(), _snare(2)), "one tied from twine stays apart from one of cord")
	var inv := Inventory.create()
	Inventory.add(inv, _snare(2))
	Inventory.add(inv, _snare())
	var n := Inventory.stacks(inv).map(func(p: Array) -> int: return Cords.plies(p[1]))
	n.sort()
	t.check(n == [1, 2], "and each keeps its strength in the pack (%s)" % str(n))


static func _belts(t, a: GameAuthority) -> void:
	var inv := a.inventory(1)
	inv["back"][0] = Quality.make_stack("grass_basket")
	inv["store"] = [null, null]
	var b := Quality.make_stack("leather_belt")
	t.check(Inventory.refuse(inv, "pack:0", b) == "" and Inventory.refuse(inv, "store:0", b) == "", "a bare belt goes in a basket and a box")
	Belt.hangs_of(b)[0] = Quality.make_stack("flint_knife")
	for addr: String in ["pack:0", "store:0"]:
		var why := Inventory.refuse(inv, addr, b)
		t.check(why.contains("Take the tools off"), "with a knife on it, not in the %s (%s)" % [addr.get_slice(":", 0), why])
	Belt.hangs_of(b)[1] = Quality.make_stack("leather_pouch")
	t.check(Inventory.refuse(inv, "pack:0", b).contains("tools and pouches"), "it says what hangs on it")
	t.check(Inventory.refuse(inv, "hotbar:0", b) == "", "it can still be carried in the hand")
	inv.erase("store")
	a.players[1]["inv"] = Inventory.create()


static func _gone_recipe(t, a: GameAuthority, site: Vector3i) -> void:
	var p := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	var wid := a.entities.add({"type": "workpiece", "pos": p, "recipe": "a_recipe_no_more", "src": Quality.make_stack("stick", 1),
		"taken": {"cordage": [Quality.make_stack("cordage", 2)], "leather": [Quality.make_stack("leather", 1)]}}, false)
	Workpieces.drop_unknown(a)
	var n := [_lying(a, p, "stick"), _lying(a, p, "cordage"), _lying(a, p, "leather")]
	t.check(a.entities.get_entity(wid).is_empty() and n == [1, 2, 1], "a craft whose recipe is gone lays down its stock and every part put in (%s)" % str(n))


## A coil pot that collapses gives back its clay; the filler kneaded in is lost
## (Coiling), and the message says so.
static func _collapse(t, a: GameAuthority, site: Vector3i) -> void:
	a.give(1, "clay", 12)
	a.give(1, "grog", 4)
	t._select("clay")
	t.tick(2000)
	var wid := int(a.request_place(1, "", t._top_target(site).merged({"lay": true}, true)).get("id", -1))
	a.request_craft_choose(1, wid, "unfired_pot")
	var said: Array[String] = []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	var r := {}
	for i in 40:
		var e := a.entities.get_entity(wid)
		if e.is_empty():
			break
		t.tick(5000)
		r = a.request_craft_weave(1, wid, Coiling.row_of(e, Coiling.laid_count(e)) * int(e["w"]), true)   # every coil out to the edge
	a.feedback.disconnect(hear)
	t.check(r.get("ruined", false) and said.any(func(x: String) -> bool: return x.contains("kneaded into it is lost")), "a coil pot that collapses says its filler is lost (%s)" % (said.back() if not said.is_empty() else str(r)))
	if not a.entities.get_entity(wid).is_empty():
		a.entities.remove(wid)
