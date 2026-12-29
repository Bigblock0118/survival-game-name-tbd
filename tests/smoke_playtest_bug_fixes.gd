extends RefCounted
## Plain bugs from the Stone Age playtest (2026-12-24) that nobody had taken:
## finding 9 (laying on a block's side says to aim at its top), 14 (the F6
## spawner names raw timber's wood "Wood"), 19 (food aimed at a fire says how
## to eat it), 22 (Esc in the guide's search box closes the guide), 25 (the
## goals list is filled before the inventory shows) and 27 (debug items that
## don't fit land in front of the player, spread out and away from fires).


static func run(t) -> void:
	_side_laying(t)
	_timber_label(t)
	_food_at_fire(t)
	_guide_search_esc(t)
	_goals_on_open(t)
	_debug_drops(t)


## Finding 9: a stick aimed at a block's side is refused with "aim at the top".
static func _side_laying(t) -> void:
	var a: GameAuthority = t.authority
	var p: Vector3 = a.players[1]["pos"]
	var mc := Vector3i(floori(p.x * 2.0), floori(p.y * 2.0) - 1, floori(p.z * 2.0))
	var r := Workpieces.surface_at(a, {"kind": "voxel", "normal": Vector3i(1, 0, 0), "micro": mc})
	var err := str(r.get("error", ""))
	t.check(err.contains("Aim at the top") and err.contains("not at a side"),
		"laying on a block's side says to aim at its top (%s)" % err)


## Finding 14: raw timber's one part reads "Wood"; the spade keeps "Spade blade".
static func _timber_label(t) -> void:
	var timber: Array = GameData.item("billet").get("parts", [])
	t.check(timber.size() == 1 and str(timber[0].get("label", "")) == "Wood",
		"the F6 spawner labels raw timber's part Wood, not Spade blade")
	var spade: Array = GameData.item("wooden_spade").get("parts", [])
	t.check(not spade[0].has("label") and str(GameData.role(str(spade[0]["role"]))["name"]) == "Spade blade",
		"the wooden spade's part is still called Spade blade")
	var bad := []
	for id in ["plank", "wooden_post", "wooden_wedge", "wooden_mallet", "plank_door", "plank_shutter", "box_trap"]:
		if str(GameData.item(id)["parts"][0].get("label", "")) != "Wood":
			bad.append(id)
	t.check(bad.is_empty(), "other plain wooden things are labelled Wood too %s" % str(bad))


## Finding 19: cooked meat aimed at a fire says to hold right click to eat it, in the
## right-click line and in the message; a stone still just won't help.
static func _food_at_fire(t) -> void:
	var a: GameAuthority = t.authority
	var pid := 7330
	var site: Vector3 = a.players[1]["pos"]
	a.add_player(pid, site)
	var fe := Fires.make_fire(site + Vector3(1.0, 0.0, 0.0))
	var id := a.entities.add(fe, true)
	var e := a.entities.get_entity(id)
	var inv := a.inventory(pid)
	inv["hotbar"][0] = Quality.make_stack("meat_cooked", 2)
	var r := Fires.add(a, pid, id, e, "hotbar:0")
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("Hold right click to eat it"),
		"right-clicking cooked meat on a fire says how to eat it (%s)" % str(r.get("reason", "")))
	t.check(Inventory.count_item(inv, "meat_cooked") == 2, "the cooked meat stays in hand")
	var c := HintCtx.new()
	c.authority = a
	c.entities = a.entities
	c.world = a.world
	c.clock = a.clock
	c.pid = pid
	var target := {"kind": "entity", "id": id}
	var line = FireHints.rmb(c, target, inv["hotbar"][0], "meat_cooked", "cooked meat")
	t.check(line is Array and str(line[0]) == "Hold RMB" and str(line[1]).begins_with("Eat the cooked meat") and bool(line[2]),
		"the right-click line at a fire says to hold to eat it (%s)" % str(line))
	var basket = FireHints.rmb(c, target, Quality.make_stack("bark_basket"), "bark_basket", "bark basket")
	t.check(basket is Array and not str(basket[1]).contains("eat"), "something that isn't food isn't offered for eating (%s)" % str(basket))
	a.entities.remove(id)
	a.players.erase(pid)


## Finding 22: Esc while the search box has the keys asks to close the guide.
static func _guide_search_esc(t) -> void:
	var gp := GuidePanel.new()
	t.get_root().add_child(gp)
	gp.setup()
	gp.open_on("entry:fire")
	var asked := [0]
	gp.close_requested.connect(func(): asked[0] += 1)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	gp._on_search_key(esc)
	t.check(asked[0] == 1, "Esc in the guide's search box asks to close the guide")
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.pressed = true
	gp._on_search_key(up)
	t.check(asked[0] == 1, "the arrow keys in the search box still move in the list, not close it")
	gp.queue_free()


## Finding 25: the goals list is filled when the inventory opens.
static func _goals_on_open(t) -> void:
	var a: GameAuthority = t.authority
	var p := InventoryPanel.new()
	p.persist_goals = false
	p.goals = ProgressGoals.new()
	t.get_root().add_child(p)
	p.setup(a, null)
	p.goals_open = true
	p.refresh_goals()
	p.goals.done["stone_tool"] = true
	p.goals.done["hafted"] = true
	p.goals.done["fire"] = true
	p.open()
	t.check(p.goals_text().contains("3 of %d" % ProgressGoals.GOALS.size()),
		"opening the inventory shows the goals as they are now (%s)" % p.goals_text())
	p.close()
	p.queue_free()


## Finding 27: what doesn't fit lands in front of the player, spread out, and
## not on a fire.
static func _debug_drops(t) -> void:
	var a: GameAuthority = t.authority
	var pid := 7331
	var site: Vector3 = a.players[1]["pos"] + Vector3(6.0, 0.0, 6.0)
	site.y = a.world.ground_height_at(site.x, site.z, site.y + 4.0)
	a.add_player(pid, site)
	a.update_player_facing(pid, 0.0)   # looking down -Z
	var inv := a.inventory(pid)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = Quality.make_stack("hammerstone", 1)
	var before := {}
	for it in a.entities.near(site, 8.0, "item"):
		before[int(it["id"])] = true
	var fire := a.entities.add(Fires.make_fire(site + Vector3(0.0, 0.0, -1.5)), true)
	for item in ["wooden_post", "hewn_beam", "rafter"]:
		a.debug_give_stack(pid, Quality.make_stack(item, 4))
	var spots: Array[Vector3] = []
	for it in a.entities.near(site, 8.0, "item"):
		if not before.has(int(it["id"])):
			spots.append(it["pos"])
	var fire_pos: Vector3 = a.entities.get_entity(fire)["pos"]
	var bad := []
	for s in spots:
		var flat := Vector2(s.x - site.x, s.z - site.z)
		if flat.length() < 1.0 or Vector2(s.x - fire_pos.x, s.z - fire_pos.z).length() < 1.5:
			bad.append(s)
	var apart := spots.size() == 3 and spots[0].distance_to(spots[1]) > 0.4 and spots[1].distance_to(spots[2]) > 0.4 \
		and spots[0].distance_to(spots[2]) > 0.4
	t.check(spots.size() == 3 and bad.is_empty() and apart,
		"debug items that don't fit land in front, apart and off the fire (%s, bad %s)" % [str(spots), str(bad)])
	for it in a.entities.near(site, 8.0, "item"):
		if not before.has(int(it["id"])):
			a.entities.remove(int(it["id"]))
	a.entities.remove(fire)
	a.players.erase(pid)
