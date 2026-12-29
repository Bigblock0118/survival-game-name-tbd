extends RefCounted
## Smoke checks for the last pass of the code review fixes (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): settings checked at
## startup, whose footprints a co-op client sees, the inventory's split and
## load line, a fan and bellows at one fire, the smith's mending, rotten
## food's leftovers and which thing comes off a rack first. A found step.


class Eyes extends Node3D:
	var player_id := 1


static func run(t) -> void:
	print("-- code review double-checks")
	_data(t)
	_views(t)
	_panel(t)
	_blowers(t)
	_stacks(t)
	_rack(t)


static func _errors_of(change: Callable) -> Array[String]:
	var db: Dictionary = {}
	for k in ["metal", "survival", "items", "materials"]:
		db[k] = GameData._db()[k]
	db["metal"] = (db["metal"] as Dictionary).duplicate(true)
	db["survival"] = {"power": (db["survival"]["power"] as Dictionary).duplicate(true), "remedies": (db["survival"]["remedies"] as Dictionary).duplicate(true)}
	var spots := GroundSpots.config().duplicate(true)
	change.call(db, spots)
	var out: Array[String] = []
	SectionChecks.validate(db, spots, out)
	return out


static func _data(t) -> void:
	var clean := _errors_of(func(_db, _s) -> void: pass)
	t.check(clean.is_empty(), "the metal working, grindstone, remedy and ground spot settings are whole %s" % str(clean))
	var breaks := {
		"bloomery bloom_item": func(db, _s) -> void: db["metal"]["bloomery"]["bloom_item"] = "iron_blom",
		"bloomery: missing 'bloom_c'": func(db, _s) -> void: db["metal"]["bloomery"].erase("bloom_c"),
		"bloomery charge": func(db, _s) -> void: db["metal"]["bloomery"]["charge"]["hematit"] = 0.1,
		"forge: missing": func(db, _s) -> void: db["metal"].erase("forge"),
		"iron_gate metals": func(db, _s) -> void: db["metal"]["iron_gate"]["metals"] = ["oak"],
		"iron_gate ores": func(db, _s) -> void: db["metal"]["iron_gate"]["ores"] = ["hematit"],
		"cold_work: missing": func(db, _s) -> void: db["metal"]["cold_work"].erase("anneal_s"),
		"grindstone powered: missing 'min_w'": func(db, _s) -> void: db["survival"]["power"]["grindstone"]["powered"].erase("min_w"),
		"remedies: missing 'eases'": func(db, _s) -> void: db["survival"]["remedies"].erase("eases"),
		"footprints: unknown item": func(_db, s) -> void: s["footprints"]["no_such_thing"] = [1, 2],
		"boxes": func(_db, s) -> void: s["boxes"][s["boxes"].keys()[0]] = [0, 0, 0],
	}
	for want in breaks:
		var got := _errors_of(breaks[want])
		t.check(got.size() == 1 and got[0].contains(want), "a mistake there is named at startup: %s %s" % [want, str(got)])
	# A mistake in another file no longer hides one in climate.json.
	var db2 := {"climate": (GameData._db()["climate"] as Dictionary).duplicate(true), "items": GameData._db()["items"], "plants": GameData._db()["plants"]}
	db2["climate"]["calendar"]["season_days"] = 0
	var errs: Array[String] = ["items.json: something else"]
	GameData._validate_climate(db2, errs)
	t.check(errs.size() == 2 and errs[1].contains("season_days"), "climate.json is checked even when another file has a mistake %s" % str(errs))


static func _views(t) -> void:
	var a: GameAuthority = t.authority
	var eyes := Eyes.new()
	t.root.add_child(eyes)
	WorldOrigin.place(eyes, a.players[1]["pos"])
	var fv := FootprintViews.new()
	t.root.add_child(fv)
	fv.setup(a, eyes, 1)
	eyes.player_id = 7   # a co-op client gets its id after the world is built
	fv._process(10.0)
	t.check(fv.viewer_pid == 7, "footprints are drawn for the player at this screen, also when the host names them later")
	fv.free()
	eyes.free()


static func _panel(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	var inv: Dictionary = a.inventory(1)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = Quality.make_stack("clay_bowl")
	var ip := InventoryPanel.new()
	ip.persist_goals = false
	ip.goals = ProgressGoals.new()
	t.root.add_child(ip)
	ip.setup(a, null)
	var logs := Quality.make_stack("stick", 4)
	var to := InventoryPanel._free_slot(inv, "hotbar", logs)
	t.check(to == "" or Inventory.refuse(inv, to, logs) == "", "splitting a stack looks only for a slot that takes it (%s)" % to)
	var bark := Quality.make_stack("birch_bark", 2)
	inv["hotbar"][3] = null
	t.check(InventoryPanel._free_slot(inv, "hotbar", bark) == "hotbar:3", "and takes a free one in the same row first")
	# Tired is not heavy.
	t._clear_inv()
	var v: Dictionary = a.vitals(1)
	var was := v.duplicate(true)
	for k in ["energy", "stamina", "fatigue"]:
		if v.has(k):
			v[k] = 100.0 if k == "fatigue" else 0.0
	ip.open()
	t.check(a.can_sprint_load(1) and not ip._load.text.contains("too heavy"), "too tired to run isn't called too heavy (%s; can sprint: %s)" % [ip._load.text, a.can_sprint(1)])
	v.clear()
	v.merge(was)
	ip.free()


static func _blowers(t) -> void:
	var fire := {"id": 1}
	var bellows := {"kind": "bellows"}
	var fan := {"kind": "fan"}
	t.check(Machines._keep_blown(bellows, fire, 5.0) and not fire.has("hot_until"), "mill bellows keep the blast up, no hotter than hand bellows")
	t.check(Machines._keep_blown(fan, fire, 5.0) and float(fire.get("hot_until", 0.0)) == 5.0, "a fan at the same fire still brings its own heat")
	t.check(not Machines._keep_blown(fan, fire, 5.0), "and nothing is sent when nothing moved")


static func _stacks(t) -> void:
	var knife := Quality.make_stack("copper_knife", 1, [{"q": 90.0}, {"q": 90.0}, {"q": 90.0}])
	knife["q"] = 90.0
	Durability.init(knife)
	t.check(Smithies.mended_piece(knife).is_empty(), "a sound knife needs no smith")
	knife["work"] = 12
	ColdWork.metal_part(knife)["condition"] = "brittle"
	var back := Smithies.mended_piece(knife)
	t.check(not back.is_empty() and not back.has("work") and str(ColdWork.metal_part(back)["condition"]) == "work_hardened"
		and str(ColdWork.metal_part(knife)["condition"]) == "brittle", "one hammered brittle comes back from the smith sound, its blows forgotten")
	var fish := Quality.make_stack("fish_raw", 2)
	fish[Salting.KEY] = true
	fish["dry"] = 3.0
	fish["smoke"] = 1.0
	fish["species"] = "perch"
	fish["spoil"] = 2.0
	Spoilage.rot(fish)
	var plain := Quality.make_stack("fish_raw", 1)
	Spoilage.rot(plain)
	t.check(int(fish["count"]) == 2 and Inventory.same_kind(fish, plain) and fish.keys().size() == plain.keys().size(),
		"rotten salted fish is plain rot, and piles with other rot (%s)" % str(fish))
	# On the ground the thing itself is the stack: it keeps its place in the world.
	var a: GameAuthority = t.authority
	var at: Vector3 = a.players[1]["pos"]
	var id := a.entities.add({"type": "item", "item": "fish_raw", "count": 2, "q": 50.0, "state": {}, "spoil": 2.0, Salting.KEY: true, "pos": at, "yaw": 1.0, "spot": true})
	Spoilage.rot(a.entities.get_entity(id))
	var lying: Dictionary = a.entities.get_entity(id)
	t.check(str(lying.get("type", "")) == "item" and lying.get("pos") == at and int(lying.get("id", -1)) == id and bool(lying.get("spot", false)) and not lying.has(Salting.KEY),
		"food that rots on the ground stays where it lies (%s)" % str(lying))
	a.entities.remove(id)
	a.debug_set_block_prank(1, true)
	BlockPrank.step(a, 0.1)
	a.debug_set_block_prank(1, false)
	BlockPrank.step(a, 1000.0)
	t.check(not a.has_meta(BlockPrank.TIMERS), "switched off, the Block prank counts nothing")


static func _rack(t) -> void:
	var soaked := Quality.make_stack("fur_cloak")
	soaked["wet"] = 90.0
	var damp := Quality.make_stack("fur_cloak")
	damp["wet"] = 10.0
	var fish := Quality.make_stack("fish_raw")
	fish["dry"] = DryingRacks.need_hours(fish) * 0.5
	t.check(DryingRacks._driest({"stacks": [soaked, fish]}) == 1, "a half dried fish comes off the rack before a soaked cloak")
	t.check(DryingRacks._driest({"stacks": [soaked, fish, damp]}) == 2, "a nearly dry cloak before both")
	var dry := Quality.make_stack("fur_cloak")
	t.check(DryingRacks._driest({"stacks": [damp, dry]}) == 1, "and a dry one first of all")
	var both := ""
	for id in GameData.items():
		if both == "" and DryingRacks.dries(id) and Smoking.smokes(id):
			both = id
	if both != "":
		var smoked := Quality.make_stack(both)
		smoked["smoke"] = Smoking.smoke_hours(both) * 0.9
		var half := Quality.make_stack(both)
		half["dry"] = DryingRacks.need_hours(half) * 0.5
		t.check(DryingRacks._driest({"stacks": [half, smoked]}) == 1, "what is nearly smoked counts by its smoking (%s)" % both)
