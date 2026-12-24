extends RefCounted
## Smoke checks for the bronze hoe (bronze step 6: "better hoes, larger plots
## and faster clearing"; Block, questions 4260 and 4261): cast in bronze from
## the copper hoe's mould, it tills and hoes weeds faster than the copper hoe,
## still one block a stroke, and each stroke wears it less (HoeEdge).
## Own file so parallel branches don't collide in smoke_test.gd.


static func run(t, site: Vector3i) -> void:
	print("-- Bronze hoe: tills and weeds faster, wears slower")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the bronze hoe")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var bm: Dictionary = GameData.item("copper_hoe").get("by_material", {}).get("bronze", {})
	var over: Dictionary = bm.get("tool", {}).get("till", {})
	var cu_power := float(ToolDefs.tool_data("copper_hoe")["till"]["power"])
	t.check(float(over.get("power", 0.0)) > cu_power * 1.4 and float(over.get("wear", 1.0)) < 1.0 and not over.has("across"),
		"the bronze hoe's till is about half again the copper hoe's power and wears less, one block a stroke (Q4260)")
	var b := _ground(t, a, site)
	t.check(b.y >= 0, "found untilled grass or dirt beside the site")
	if b.y < 0:
		a.update_player_position(1, saved_pos)
		return
	var old := a.world.get_block_raw(b.x, b.y, b.z)
	var strokes := {}
	var wear := {}
	for metal in ["copper", "bronze"]:
		t._clear_inv()
		var st := Quality.make_stack("copper_hoe", 1, [{"material": metal, "condition": "work_hardened", "q": 60.0}])
		a.give_stack(1, st)
		t._select("copper_hoe")
		t.check(ItemDefs.stack_name(Inventory.held(a.inventory(1))) == ("Bronze hoe" if metal == "bronze" else "Copper hoe"), "the %s hoe is named for its metal" % metal)
		t.check(is_equal_approx(HoeEdge.power(a, 1, "copper_hoe"), float(over.get("power", 0.0)) if metal == "bronze" else cu_power), "HoeEdge reads the held %s hoe's power" % metal)
		a.world.set_block(b.x, b.y, b.z, old)
		a.work.erase(GameAuthority.work_key("till", b))
		var n := 0
		var completed := false
		for i in 30:
			var r := Farming.till(a, 1, "copper_hoe", b)
			n += 1
			if not r.get("ok", false):
				print("   till refused: ", r.get("reason", ""))
				break
			if bool(r.get("completed", false)):
				completed = true
				break
		var held = Inventory.held(a.inventory(1))
		strokes[metal] = n if completed else 999
		wear[metal] = (float(Durability.max_of(held)) - float(held["dur"]) + float(held.get("wear_acc", 0.0))) / float(n) if held != null else 99.0
		# Only the aimed block was tilled: the blocks beside it are as they were.
		for side in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var s: Vector3i = b + side
			if Farming.is_tilled(a.world.get_block(s.x, s.y, s.z)):
				t.check(false, "the %s hoe tilled a block beside the aimed one" % metal)
	t.check(int(strokes["bronze"]) < int(strokes["copper"]), "the bronze hoe tills a block in fewer strokes (%d vs %d)" % [int(strokes["bronze"]), int(strokes["copper"])])
	t.check(float(wear["bronze"]) < float(wear["copper"]), "a bronze hoe stroke wears it less (%.2f vs %.2f a stroke)" % [float(wear["bronze"]), float(wear["copper"])])
	# Weeds (Q4261): the bronze hoe hoes with its own power (more a stroke)
	# and each hoeing stroke wears it less.
	var amount := {}
	var weed_wear := {}
	for metal in ["copper", "bronze"]:
		t._clear_inv()
		a.give_stack(1, Quality.make_stack("copper_hoe", 1, [{"material": metal, "condition": "work_hardened", "q": 60.0}]))
		t._select("copper_hoe")
		amount[metal] = HoeEdge.power(a, 1, "copper_hoe") * float(Weeds.cfg().get("hoe_mult", 1.25))
		var held = Inventory.held(a.inventory(1))
		var d0 := float(held["dur"]) - float(held.get("wear_acc", 0.0))
		var hoed := 0
		for i in 5:
			a.world.set_block(b.x, b.y, b.z, Farming.tilled_id())
			var p := Farming.plot(a, b)
			p["weed"] = 1.0
			p["weed_h"] = a.clock.hours
			a.world.set_block_data(b, Farming.KEY, p, a.clock.hours)
			if bool(Weeds.pull(a, 1, b, "copper_hoe").get("ok", false)):
				hoed += 1
		held = Inventory.held(a.inventory(1))
		weed_wear[metal] = (d0 - (float(held["dur"]) - float(held.get("wear_acc", 0.0)))) / float(maxi(1, hoed)) if held != null else 99.0
	t.check(float(amount["bronze"]) > float(amount["copper"]), "the bronze hoe hoes more weeds off a plot a stroke (%.2f vs %.2f)" % [float(amount["bronze"]), float(amount["copper"])])
	t.check(float(weed_wear["bronze"]) < float(weed_wear["copper"]), "hoeing weeds wears the bronze hoe less a stroke (%.2f vs %.2f)" % [float(weed_wear["bronze"]), float(weed_wear["copper"])])
	a.world.set_block(b.x, b.y, b.z, old)
	a.work.erase(GameAuthority.work_key("till", b))
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## An untilled grass or dirt block near the site with air over it, or y -1.
static func _ground(_t, a: GameAuthority, site: Vector3i) -> Vector3i:
	var w := a.world
	for dz in range(0, 4):
		for dx in range(-2, 3):
			var b := site + Vector3i(dx, 0, dz)
			for dy in [0, 1, -1]:
				var c: Vector3i = b + Vector3i(0, dy, 0)
				if Farming.tillable(w.ground_block(c.x, c.y, c.z)) and not w.is_half_block(c.x, c.y, c.z) \
						and w.get_block(c.x, c.y + 1, c.z) == VoxelDefs.AIR \
						and _clear(a, c):
					return c
	return Vector3i(0, -1, 0)


static func _clear(a: GameAuthority, c: Vector3i) -> bool:
	for ty in ["plant", "tree", "fire", "storage", "trap", "woodpile", "item"]:
		if not a.entities.near(Vector3(c.x + 0.5, c.y + 1.0, c.z + 0.5), 0.8, ty).is_empty():
			return false
	return true
