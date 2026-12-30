extends RefCounted

const Joins = preload("res://tests/smoke_drive_joins.gd")


static func run(t) -> void:
	run_minimums(t)
	var a: GameAuthority = t.authority
	var last := 0.0
	for metal: String in ["copper", "bronze", "iron"]:
		var shaft := {"kind": "shaft", "stack": Quality.make_stack(metal + "_shaft")}
		var delivered := pow(DriveTrain.pass_share(shaft), 24)
		t.check(delivered > last, "24 %s shafts lose less than the previous tier" % metal)
		last = delivered
		for part: String in ["shaft", "gear_box", "clutch", "belt_pulley"]:
			var item := metal + "_" + part
			t.check(DriveTrain.is_drive_item(item) and not GameData.item(item).is_empty(), "drive kit " + item)
	var saved: Vector3 = a.players[1]["pos"]
	var site: Vector3i = t._find_flat_site(560, 300)
	t.check(site != Vector3i(-1, -1, -1), "flat ground for grease test")
	if site == Vector3i(-1, -1, -1):
		return
	var made := []
	t._clear_inv()
	t._stand(Vector3(site.x + 3.5, site.y + 1, site.z + 2.5))
	for i: int in 4:
		var item: String = ["treadwheel", "bronze_shaft", "bronze_shaft", "saw_mill"][i]
		Joins._put(t, a, item, site + Vector3i(i, 0, 0), made)
	t.check(made.size() == 4, "placed a bronze run")
	if made.size() == 4:
		_check_run(t, a, made)
	Joins._clear(a, made)
	t._clear_inv()
	t._stand(saved)


static func _check_run(t, a: GameAuthority, made: Array) -> void:
	var piece := a.entities.get_entity(made[1])
	var machine := a.entities.get_entity(made[3])
	machine["min_tier"] = "iron"
	a.drive_nets.clear()
	var net := DriveTrain.net_for(a, made[3])
	t.check(net["tier"] == 2 and float(net["eta"][made[3]]) == 0.0, "iron requirement stops a bronze drive")
	machine.erase("min_tier")
	a.drive_nets.clear()
	t.check(float(DriveTrain.net_for(a, made[3])["eta"][made[3]]) > 0.0, "machine turns again without iron requirement")
	var dry := DriveTrain.pass_share(piece)
	a.give(1, "tallow", 2)
	t._select("tallow")
	var result := a.request_place(1, "", {"kind": "entity", "id": made[1]})
	t.check(result.get("ok", false) and a.count_item(1, "tallow") == 1, "one tallow greases the joined run")
	for i: int in [1, 2]:
		var e := a.entities.get_entity(made[i])
		t.check(is_equal_approx(1.0 - DriveTrain.pass_share(e), (1.0 - dry) * 0.5), "half friction on shaft %d" % i)
		e["greased_until"] = a.clock.hours
		DriveParts.step(a, made[i], e, 1.0)
		t.check(DriveTrain.pass_share(e) == dry, "dry shaft has its usual loss")
	var oil := Quality.make_stack("bark_container")
	Liquids.add(oil, "linseed_oil", 0.05)
	a.give_stack(1, oil)
	t._select("bark_container")
	var target := {"kind": "entity", "id": made[3]}
	var before := float(DriveTrain.net_for(a, made[3])["eta"][made[3]])
	t.check(RightClick.sends(a, 1, "bark_container", target), "the client sends an oil use on a machine")
	result = a.request_place(1, "", target)
	var held: Dictionary = Inventory.held(a.inventory(1))
	var after := float(DriveTrain.net_for(a, made[3])["eta"][made[3]])
	t.check(result.get("ok", false) and is_equal_approx(1.0 - after, 0.5 * (1.0 - before)), "oil halves machine loss")
	t.check(is_equal_approx(Liquids.amount(held), 0.05 - float(WoodFinish.cfg()["l"])), "one dose leaves the vessel and remaining oil")
	for i: int in [2, 1]:
		TakeUp.route(a, 1, {"kind": "entity", "id": made[i]})
	t.check(a.count_item(1, "bronze_shaft") == 2 and a.count_item(1, "tallow") == 1, "only original shafts come back")


## Block, question 118603: only a machine too strong for wood needs a
## better drive, and wooden-only parts don't hold a metal run's tier back.
static func run_minimums(t) -> void:
	t.check(DriveTrain.minimum({"type": Machines.TYPE, "kind": "winch"}) == 0, "a winch turns on a wooden drive")
	t.check(DriveTrain.minimum({"type": Mills.TYPE, "kind": OvershotWheels.KIND}) == 0, "an overshot wheel feeds a wooden drive")
	t.check(DriveTrain.minimum({"type": Machines.TYPE, "kind": "winch", "min_tier": "iron"}) == 3, "a min_tier on the machine still wins")
	t.check(not DriveTrain.sets_tier({"kind": "crown", "stack": Quality.make_stack("crown_gear")}), "a crown gear doesn't set the run's tier")
	t.check(DriveTrain.sets_tier({"kind": "shaft", "stack": Quality.make_stack("bronze_shaft")}), "a bronze shaft sets the run's tier")
