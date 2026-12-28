extends RefCounted
## Smoke checks for the ox cart (Block, 2026-12-28: "Bronze, carts: oxen pull
## them, so roads become worth building"): its wheels go on and come back
## whole, only a yoked ox pulls it, roads and mud set its pace, a whole
## block's step slows it to a crawl and two stop it (Carts, Draft). A found step.

const Team := preload("res://tests/smoke_ox_team.gd")


static func run(t) -> void:
	print("-- An ox cart, its wheels and the road under it")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the cart tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var before := {}
	for ty in ["animal", "item", "storage"]:
		for e in a.entities.typed(ty):
			before[int(e["id"])] = true
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 2.5, w.surface_block_y(site.x + 2, site.z + 2) + 1.0, site.z + 2.5)
	t._stand(at)
	_recipes(t)
	_wheels(t, a, at)
	_hitch(t, a, at)
	_ground(t, a, at)
	_steps(t, a, at)
	_look(t, a, at)
	for ty in ["animal", "item", "storage"]:
		for e in a.entities.typed(ty):
			if not before.has(int(e["id"])):
				a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _cart(a: GameAuthority, p: Vector3, wheels: int) -> Dictionary:
	var e := {"type": "storage", "pos": p, "yaw": 0.0, "item": Quality.make_stack("cart_bed")}
	var on := []
	for i in wheels:
		on.append(Quality.make_stack("cart_wheel"))
	if wheels > 0:
		e["wheels"] = on
	return a.entities.get_entity(a.entities.add(e))


static func _recipes(t) -> void:
	var r: Dictionary = GameData.recipes()["cart_wheels"]
	t.check(int(r["count"]) == 2, "wheels are made as a pair")
	t.check(Crafting.metal_ok(r, Quality.make_stack("copper_bar", 1, [{"material": "bronze", "condition": "annealed", "q": 60.0}]))
		and not Crafting.metal_ok(r, Quality.make_stack("copper_bar")), "their pins take bronze, not copper")
	var saw := false
	for s in r["stages"]:
		saw = saw or str(s.get("tool", "")) == "saw" and Crafting.tool_ok(s, "bronze_saw") and not Crafting.tool_ok(s, "copper_axe")
	t.check(saw, "and their boards a saw")


static func _wheels(t, a: GameAuthority, at: Vector3) -> void:
	var e := _cart(a, at + Vector3(1.8, 0, 0), 0)
	var hit := Team._hit(e)
	a.give(1, "cart_wheel", 2)
	t._select("cart_wheel")
	t.check(RightClick.sends(a, 1, "cart_wheel", hit), "right click with a wheel is sent to the host")
	var r := a.request_place(1, "", hit)
	t.check(r.get("ok", false) and Carts.wheels_of(e).size() == 1 and not Carts.is_whole(e) and a.count_item(1, "cart_wheel") == 1,
		"a wheel goes on, one (%s)" % str(r.get("reason", "")))
	r = a.request_place(1, "", hit)
	t.check(Carts.is_whole(e) and a.count_item(1, "cart_wheel") == 0 and Storage.used(e) == 0, "and the other, not into its load")
	t.check(not Carts.wants(a, "cart_wheel", hit), "a third isn't pinned on")
	var uid := int(e["id"])
	a.request_interact(1, hit)
	r = Storage.take_up(a, 1)
	t.check(not r.get("ok", true) and not a.entities.get_entity(uid).is_empty(), "it can't be picked up with its wheels on (%s)" % str(r.get("reason", "")))
	Storage.close(a, 1)
	var slots: Array = Storage.contents(e)
	slots[0] = Quality.make_stack("stick", 5)
	t.check(not TakeUp.holds(e) and Haulers.take_up_refusal(e).contains("Empty"), "nor its wheels taken from under a load")
	slots[0] = null
	t.check(TakeUp.holds(e) and TakeUp.label(e).contains("wheel"), "empty, hold E offers a wheel")
	a.request_take_up(1, hit)
	t.check(Carts.wheels_of(e).size() == 1 and a.count_item(1, "cart_wheel") == 1, "one comes off")
	a.request_take_up(1, hit)
	t.check(not e.has("wheels") and a.count_item(1, "cart_wheel") == 2, "then the other, two and no more")
	r = a.request_take_up(1, hit)
	t.check(r.get("ok", false) and a.entities.get_entity(uid).is_empty() and a.count_item(1, "cart_bed") == 1, "and the bed last (%s)" % str(r.get("reason", "")))
	t._clear_inv()


static func _hitch(t, a: GameAuthority, at: Vector3) -> void:
	t._stand(at)
	var e := _cart(a, at + Vector3(0, 0, -2.0), 1)
	var r := a.request_drag(1, int(e["id"]))
	t.check(not r.get("ok", true) and not e.has("hitched"), "one wheel is not enough (%s)" % str(r.get("reason", "")))
	e["wheels"].append(Quality.make_stack("cart_wheel"))
	r = a.request_drag(1, int(e["id"]))
	t.check(not r.get("ok", true) and not e.has("hitched") and not a.players[1].has("hauling"), "nobody pulls a cart by hand (%s)" % str(r.get("reason", "")))
	var ox := Team._geared(a, at + Vector3(1.5, 0, 0), true)
	a.request_interact(1, Team._hit(ox))
	r = a.request_drag(1, int(e["id"]))
	t.check(r.get("action", "") == "hitch_ox" and ox.has("shafts") and Draft.load_of(a, ox) == e, "a yoked ox is put to it (%s)" % str(r.get("reason", "")))
	t.check(not Cattle.gear_of(ox)["pulling"], "between shafts it needs no rope traces")
	t.check(not TakeUp.holds(e), "no wheel comes off with the ox in the shafts")
	var from: Vector3 = e["pos"]
	Team._walk(a, ox, Vector3(0.3, 0, 0), 20)
	var gap := Leading._flat(ox["pos"], e["pos"])
	t.check(Leading._flat(from, e["pos"]) > 1.0 and gap <= float(Draft.ox_cfg(e)["rope_m"]) + 0.3, "led, it rolls along behind (%.1f m on, %.1f m back)" % [Leading._flat(from, e["pos"]), gap])
	t._stand((e["pos"] as Vector3) + Vector3(0, 0, 1.5))
	r = a.request_drag(1, int(e["id"]))
	t.check(r.get("action", "") == "unhitch_ox" and not ox.has("shafts") and not ox.has("pulls") and not e.has("ox"), "Shift+E takes it out again")
	a.request_drag(1, int(e["id"]))
	a.entities.remove(int(e["id"]))
	t.check(not ox.has("pulls") and not ox.has("shafts"), "a cart that goes lets the ox loose")
	a.entities.remove(int(ox["id"]))


static func _ground(t, a: GameAuthority, at: Vector3) -> void:
	var w: VoxelWorld = a.world
	var e := _cart(a, at, 2)
	var b := Vector3i(floori(at.x), floori(at.y) - 1, floori(at.z))
	var was := w.get_block(b.x, b.y, b.z)
	var who := Draft.ox_cfg(e)
	var pace := {}
	for bn in ["packed_gravel", "packed_earth", "grass", "mud"]:
		w.set_block(b.x, b.y, b.z, BlockRegistry.id(bn))
		pace[bn] = Haulers.pull_mult(a, e, who)
	t.check(is_equal_approx(pace["packed_gravel"], pace["packed_earth"]) and pace["packed_gravel"] > 0.95, "empty on a road it goes at the ox's own pace (%.2f)" % pace["packed_gravel"])
	t.check(pace["grass"] < pace["packed_gravel"] * 0.85 and pace["mud"] < pace["grass"] * 0.6, "open ground is slower (%.2f) and mud slower still (%.2f)" % [pace["grass"], pace["mud"]])
	t.check(Haulers.describe(a, e).contains("ground: mud"), "the box names the ground (%s)" % Haulers.describe(a, e))
	w.set_block(b.x, b.y, b.z, was)
	t.check(float(who["max_kg"]) > float(Draft.ox_cfg({"type": "storage", "item": Quality.make_stack("plank_sledge")})["max_kg"]), "it carries more than the sledge")
	var gone := Haulers.haul_cfg("cart_bed")
	for n in gone["cart"]["road"] + gone["cart"]["mud"]:
		t.check(BlockRegistry.state_of(n) > 0, "%s is a block" % n)
	a.entities.remove(int(e["id"]))


static func _steps(t, a: GameAuthority, at: Vector3) -> void:
	var e := {"type": "storage", "pos": Vector3.ZERO, "item": Quality.make_stack("cart_bed")}
	t.check(not Carts.too_steep(e, Vector3.ZERO, Vector3(0.1, 1.0, 0)) and not Carts.too_steep(e, Vector3.ZERO, Vector3(0.1, -1.0, 0)), "it takes a whole step, up or down")
	t.check(Carts.too_steep(e, Vector3.ZERO, Vector3(0.1, 1.5, 0)) and Carts.too_steep(e, Vector3.ZERO, Vector3(0.1, -1.5, 0)), "not a higher one")
	var sledge := {"type": "storage", "pos": Vector3.ZERO, "item": Quality.make_stack("plank_sledge")}
	t.check(not Carts.too_steep(sledge, Vector3.ZERO, Vector3(0.1, 1.5, 0)), "a sledge still goes over it")
	var w: VoxelWorld = a.world
	var earth := BlockRegistry.id("packed_earth")
	var b := Vector3i(floori(at.x) + 1, floori(at.y), floori(at.z))
	var was := {}
	for y in 2:
		for x in 4:
			was[b + Vector3i(x, y, 0)] = w.get_block(b.x + x, b.y + y, b.z)
	# A bank one block high between the ox and its cart, then two.
	for x in 4:
		w.set_block(b.x + x, b.y, b.z, earth)
	var c := _cart(a, at - Vector3(0.3, 0, 0), 2)   # its wheels still short of the bank
	c["yaw"] = PI * 0.5
	var ox := _team(a, c, at + Vector3(2.0, 0, 0))
	var flat := Haulers.pull_mult(a, c, Draft.ox_cfg(c))
	t.check(not Carts.on_full_step(w, c), "a step still ahead doesn't slow it")
	var slow := 0
	var least := 1.0
	var drawn := []
	for i in 27:
		_pull(a, ox, 0.1)
		var m := Haulers.pull_mult(a, c, Draft.ox_cfg(c))
		if Haulers.ground_of(a, c) == "full_step":
			slow += 1
			least = minf(least, m)
			drawn.append(Carts.drawn_y(w, c))
	t.check(absf(float(c["pos"].y) - at.y - 1.0) < 0.01 and not ox.has("held"), "a whole block's step is climbed (%.2f m up)" % (float(c["pos"].y) - at.y))
	t.check(slow >= 8 and slow <= 14 and least < flat * 0.25, "at a crawl while it is astride it (%d of 27 steps, %.2f against %.2f)" % [slow, least, flat])
	t.check(Haulers.ground_of(a, c) != "full_step", "and at its own pace once it is over")
	var rises := drawn.size() > 2
	for i in range(1, drawn.size()):
		rises = rises and drawn[i] >= drawn[i - 1] - 0.001 and drawn[i] - drawn[i - 1] < 0.35
	t.check(rises, "it is drawn rising over the step, not jumping (%s)" % str(drawn))
	_part(a, c, ox)
	for x in 4:
		w.set_block(b.x + x, b.y + 1, b.z, earth)
	c = _cart(a, at, 2)
	ox = _team(a, c, at + Vector3(2.3, 0, 0))
	for i in 30:
		_pull(a, ox, 0.1)
	t.check(float((c["pos"] as Vector3).x) < b.x and ox.has("held") and absf(c["pos"].y - at.y) < 0.01, "two blocks stop the cart (%.2f m on)" % Leading._flat(at, c["pos"]))
	t.check(Leading._flat(ox["pos"], c["pos"]) < float(Draft.ox_cfg(c)["rope_m"]) + 0.2, "and the ox with it (%.2f m ahead)" % Leading._flat(ox["pos"], c["pos"]))
	for at_b: Vector3i in was:
		w.set_block(at_b.x, at_b.y, at_b.z, was[at_b])
	_pull(a, ox, 0.1)
	t.check(not ox.has("held"), "with the way clear it goes on")
	_part(a, c, ox)


## An ox put straight into a cart's shafts.
static func _team(a: GameAuthority, c: Dictionary, p: Vector3) -> Dictionary:
	var ox := Team._geared(a, p, true)
	ox["pulls"] = int(c["id"])
	ox["shafts"] = true
	c["ox"] = int(ox["id"])
	return ox


static func _pull(a: GameAuthority, ox: Dictionary, m: float) -> void:
	var from: Vector3 = ox["pos"]
	ox["pos"] = from + Vector3(m, 0, 0)
	Draft.follow(a, ox, from)


static func _part(a: GameAuthority, c: Dictionary, ox: Dictionary) -> void:
	a.entities.remove(int(c["id"]))
	a.entities.remove(int(ox["id"]))


static func _look(t, a: GameAuthority, at: Vector3) -> void:
	for n in 3:
		var m := CartModels.build(n, false)
		t.check((m as CartRoll).wheels.size() == n, "the cart is drawn with %d wheels" % n)
		m.free()
	var e := _cart(a, at, 2)
	Storage.contents(e)[0] = Quality.make_stack("stick", 5)
	e["cargo"] = [{"type": "storage", "item": Quality.make_stack("storage_basket")}]
	var root := CartModels.node(e) as CartRoll
	t.check(root.get_node("body").get_child_count() >= 6, "and with its load and a basket")
	var was := root.wheels[0].basis
	root.roll(0.4)
	t.check(not root.wheels[0].basis.is_equal_approx(was), "its wheels turn as it rolls")
	root.free()
	var bx := EntityManager.aabb_of(e)
	t.check(bx.size.y > 1.0 and bx.size.x > 1.2, "its box covers it")
	t.check(e.hash() != 0 and bytes_to_var(var_to_bytes(e))["wheels"].size() == 2, "its wheels save with it")
	a.entities.remove(int(e["id"]))
