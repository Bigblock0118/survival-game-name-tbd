extends RefCounted
## Smoke checks for the early-progression hints and the craft panel's
## "Leads to" line (Block, M6 playtest; ProgressHints, GuideBook.leads_to).
## Kept in their own file so parallel branches don't collide at the end of
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- progression hints and Leads to (M6 playtest)")
	_ladder(t)
	_instance(t)
	_world_facts(t)
	_from_authority(t)
	_building(t)
	_pelts(t)
	_fish(t)
	_hare_cloak(t)
	_cold_clothes(t)
	_goals(t)
	_hud(t)
	_leads_to(t)


static func _f(have: Dictionary, extra := {}) -> Dictionary:
	var f := {"have": have, "held": "", "aim": "", "pos": Vector3(108, 40, 128), "fire": false, "sheltered": false}
	f.merge(extra, true)
	return f


static func _next(f: Dictionary) -> String:
	return ProgressHints.next_step(ProgressHints.done_steps(f))


static func _ladder(t) -> void:
	t.check(_next(_f({})) == "sticks" and ProgressHints.text_for("sticks", _f({})).contains("sticks"),
		"with nothing carried, the hint is about fallen sticks")
	var stick := {"stick": 2}
	t.check(_next(_f(stick)) == "digging_stick", "with a stick, the next step is a digging stick")
	t.check(ProgressHints.text_for("digging_stick", _f(stick, {"held": "stick", "aim": "voxel"})).contains("right-click")
		and not ProgressHints.text_for("digging_stick", _f(stick)).contains("right-click"),
		"holding a stick and looking at the ground, the hint names right-click")
	t.check(_next(_f({"digging_stick_improvised": 1})) == "hammerstone"
		and ProgressHints.text_for("hammerstone", _f({})).contains("stream"), "a digging stick: hammerstones along the streams")
	var hs := {"digging_stick_improvised": 1, "hammerstone": 1}
	t.check(_next(_f(hs)) == "chert" and ProgressHints.text_for("chert", _f(hs)).contains("stream"), "a hammerstone: chert next, by the streams or on the hill")
	var ch := ProgressHints.text_for("chert", _f(hs))
	t.check(ch.ends_with("on a limestone hill.") and not ["north", "south", "east", "west"].any(func(w): return ch.contains(w)),
		"away from a hill the chert hint names no direction (Block, question 750) (%s)" % ch)
	var oc: Vector2 = WorldGenerator.OUTCROPS[0]
	t.check(ProgressHints.text_for("chert", _f(hs, {"pos": Vector3(oc.x + 3, 40, oc.y)})).contains("this limestone hill"),
		"standing on the hill, the chert hint says so")
	t.check(ProgressHints.direction_word(Vector3.ZERO, Vector2(0, -10)) == "north" and ProgressHints.direction_word(Vector3.ZERO, Vector2(10, 10)) == "south-east",
		"compass words: -z is north, +x east")
	t.check(_next(_f({"chert_nodule": 1})) == "edge", "skipping steps: a chert nodule alone moves the hint on to flakes")
	t.check(_next(_f({"chert_flake": 1})) == "tinder", "a sharp flake: tinder next")
	t.check(_next(_f({"chert_flake": 1, "tinder_bundle": 1})) == "drill"
		and ProgressHints.text_for("drill", _f({})).contains("2 dry sticks"),
		"tinder: a fire drill from two dry sticks next, no axe needed (Block, 2026-12-19)")
	t.check(_next(_f({"billet": 1, "tinder_bundle": 1})) == "drill", "raw timber without a fire doesn't skip the drill")
	t.check(_next(_f({"fire_drill": 1})) == "fire" and _next(_f({"pyrite": 1})) == "fire"
		and _next(_f({"fire_drill": 1, "billet": 1})) == "fire", "a drill or pyrite: lighting a fire next, timber or not")
	t.check(_next(_f({}, {"fire": true})) == "timber"
		and ProgressHints.text_for("timber", _f({"chert_flake": 1})).contains("axe")
		and ProgressHints.text_for("timber", _f({"stone_hand_axe": 1})).contains("your axe"),
		"a fire burning near: dry raw timber to keep it going next; without an axe the hint says an axe cuts it")
	t.check(_next(_f({"billet": 1}, {"fire": true})) == "hafted", "a fire and raw timber: a hafted tool next, the third thing night 3 asks for")
	_hafted(t)
	t.check(_next(_f({"billet": 1, "hafted_stone_axe": 1}, {"fire": true})) == "shelter"
		and _next(_f({"billet": 1, "stone_tipped_spear": 1}, {"fire": true})) == "shelter", "a fire, raw timber and any hafted tool: shelter next")
	t.check(_next(_f({}, {"sheltered": true})) == "hafted" and _next(_f({"clay_pot": 1}, {"sheltered": true})) == "hafted",
		"a shelter built first never skips the hafted tool night 3 asks for")
	t.check(_next(_f({"stone_tipped_spear": 1}, {"sheltered": true})) == "pottery", "standing in a shelter: the copper road starts with pottery (Block, 2026-12-18)")
	t.check(_next(_f({"clay_pot": 1, "hafted_stone_axe": 1}, {"sheltered": true})) == "copper" and ProgressHints.text_for("copper", _f({})).contains("dish")
		and ProgressHints.text_for("copper", _f({"panning_dish": 1})).contains("upstream"), "a fired pot: find copper next, with a panning dish")
	t.check(_next(_f({"malachite_grains": 3})) == "charcoal", "copper found: charcoal next")
	t.check(_next(_f({"charcoal": 6})) == "crucible" and ProgressHints.text_for("crucible", _f({})).contains("sherds")
		and ProgressHints.text_for("crucible", _f({"grog": 1})).contains("coiled"), "charcoal: a crucible next, from grog if there is none yet")
	t.check(_next(_f({"crucible": 1})) == "mould" and _next(_f({"axe_mould": 1})) == "casting", "a crucible: a mould next; a mould: casting next")
	t.check(_next(_f({"cast_axe_head": 1})) == "tin" and _next(_f({"copper_axe": 1})) == "tin", "a casting or a copper tool: tin is next, the way to bronze")
	_bronze(t)
	for s in ProgressHints.STEPS:
		var tx := ProgressHints.text_for(s, _f({}))
		t.check(tx != "" and tx.length() <= 110 and not tx.contains("\n"), "the %s hint is one short line" % s)


## The bronze steps after the first copper casting (the spawn-to-bronze path
## page, 2026-12-24): tin, the shaft furnace, bronze, the smith's tools.
static func _bronze(t) -> void:
	var cu := {"copper_axe": 1}
	t.check(ProgressHints.text_for("tin", _f(cu)).contains("granite moor") and not ProgressHints.text_for("tin", _f(cu)).contains("swirl"),
		"after copper the hint sends the player to a granite moor for tin")
	t.check(_next(_f({"copper_axe": 1, "tin_sand": 2})) == "furnace" and ProgressHints.text_for("tin", _f({"tin_sand": 2})).contains("swirl"),
		"tin sand in the pack: the dish washes it down, and the furnace is next")
	t.check(_next(_f({"copper_axe": 1, "tin_stone": 1})) == "furnace", "washed tin stone: the shaft furnace next")
	var parts := {"furnace_lining": 1, "tuyere": 1, "furnace_shaft": 1, "tin_stone": 5}
	t.check(ProgressHints.text_for("furnace", _f({"tin_stone": 1})).contains("shaft furnace") and ProgressHints.text_for("furnace", _f(parts)).contains("bellows")
		and ProgressHints.text_for("furnace", _f(parts)) != ProgressHints.text_for("furnace", _f({"tin_stone": 1})), "the furnace hint says what to fire, then how to smelt")
	t.check(_next(_f({"copper_axe": 1, "tin_cake": 1})) == "bronze" and _next(_f({"copper_axe": 1, "tin_piece": 2})) == "bronze", "a tin ingot or a piece of one: bronze next")
	t.check(ProgressHints.text_for("bronze", _f({})).contains("9"), "the bronze hint gives the mix, one part tin to nine of copper")
	t.check(_next(_f({"copper_axe": 1, "tin_cake": 1}, {"bronze": true})) == "bronze_tools", "a bronze casting done: the smith's tools next")
	t.check(_next(_f({"bronze_sickle": 1})) == "iron_ore" and _next(_f({"socketed_axe": 1})) == "iron_ore" and _next(_f({"smith_tongs": 1})) == "iron_ore",
		"a bronze sickle, saw, socketed axe or smith's tongs: iron ore is next")
	t.check(ProgressHints.text_for("tin", _f(cu, {"worn_copper": true})).contains("smith"), "a worn copper tool: the hint points to the smith")
	var inv := Inventory.create()
	t.check(not ProgressHints.bronze_carried(inv), "nothing carried is no bronze")
	Inventory.add(inv, Quality.make_stack("copper_axe", 1, [{"material": "copper", "condition": "work_hardened", "q": 60.0}]))
	t.check(not ProgressHints.bronze_carried(inv), "a copper axe is not bronze")
	Inventory.add(inv, Quality.make_stack("copper_axe", 1, [{"material": "bronze", "condition": "work_hardened", "q": 60.0}]))
	t.check(ProgressHints.bronze_carried(inv), "a bronze axe in the pack is bronze")
	var h := ProgressHints.new(false)
	var d := h.hint(_f({"copper_axe": 1, "tin_stone": 1}))
	t.check(str(d.get("id", "")) == "furnace" and str(d.get("text", "")).contains("shaft furnace"), "the tips box shows the furnace hint (%s)" % str(d))
	h.dismiss("furnace")
	t.check(h.hint(_f({"copper_axe": 1, "tin_stone": 1})).is_empty(), "H hides the furnace hint")


## The hafted tool step in parts (the night-3 path review, 2026-12-24).
static func _hafted(t) -> void:
	var fire := {"fire": true}
	var base := {"billet": 1}
	var have := base.duplicate()
	t.check(ProgressHints.hafted_hint(have)[0] == "hafted_cordage" and ProgressHints.hafted_hint(have)[1].contains("a day"),
		"a hafted tool starts with cordage, since nettles ret for a day")
	have["nettle_stalks"] = 4
	t.check(ProgressHints.hafted_hint(have)[1].contains("press E"), "carrying nettle stalks: ret them, then twist them")
	have["cordage"] = 1
	t.check(ProgressHints.hafted_hint(have)[0] == "hafted_head" and ProgressHints.hafted_hint(have)[1].contains("axe head"), "cordage: a stone axe head next")
	have["stone_axe_head"] = 1
	t.check(ProgressHints.hafted_hint(have)[0] == "hafted_haft" and ProgressHints.hafted_hint(have)[1].contains("haft"), "an axe head: a haft next")
	have["haft"] = 1
	var bind: Array = ProgressHints.hafted_hint(have)
	t.check(bind[0] == "hafted_bind" and str(bind[1]).contains("hold R") and str(bind[1]).contains("off-hand") and not str(bind[1]).contains("press E"),
		"all three parts: join them in the hands, holding R (they can't be hafted on a workpiece)")
	var h := ProgressHints.new(false)
	t.check(h.hint(_f(have, fire))["id"] == "hafted_bind", "the hint helper names the hafted part that is missing")
	h.dismiss("hafted_cordage")
	t.check(h.hint(_f(base, fire)).is_empty() and h.hint(_f(have, fire))["id"] == "hafted_bind", "hiding one hafted line leaves the next ones")
	for txt in [ProgressHints.hafted_hint(base)[1], ProgressHints.hafted_hint({"cordage": 1})[1], ProgressHints.hafted_hint({"cordage": 1, "stone_axe_head": 1})[1],
			ProgressHints.hafted_hint({"cordage": 1, "stone_axe_head": 1, "haft": 1})[1], ProgressHints.hafted_hint({"nettle_stalks": 1})[1]]:
		t.check(str(txt).length() <= 110, "the hafted line is one short line (%s)" % txt)


static func _instance(t) -> void:
	var h := ProgressHints.new(false)
	t.check(h.hint(_f({"stick": 1})).is_empty() and h.hint(_f({"chert_flake": 1, "tinder_bundle": 1})).is_empty(),
		"before the first fire the ladder shows no hint: the start steps teach it (Block, 2026-12-26)")
	var lit := {"fire": true}
	t.check(h.hint(_f({}, lit))["id"] == "timber", "the hint helper gives the next step's hint once a fire burns")
	h.dismiss("timber")
	t.check(h.hint(_f({}, lit)).is_empty(), "H hides that step's hint")
	GameSettings.set_value("gameplay", "hints", false, false)
	t.check(h.hint(_f({}, lit)).is_empty(), "hints off in Options: none shown")
	GameSettings.set_value("gameplay", "hints", true, false)
	h.show_hidden()
	t.check(h.hint(_f({}, lit))["id"] == "timber", "turning hints on again shows hidden ones again")
	h = ProgressHints.new(false)
	t.check(str(h.hint(_f({}, {"fire": true}))["id"]) == "timber", "a fire nearby moves the hint to raw timber for it")
	t.check(str(h.hint(_f({}))["id"]) == "timber", "lighting a fire is remembered after walking away from it")
	t.check(str(h.hint(_f({"billet": 1}, {"fire": true}))["id"]).begins_with("hafted"), "a fire and raw timber move the hint to a hafted tool")
	t.check(str(h.hint(_f({"hafted_stone_axe": 1}, {"fire": true}))["id"]).begins_with("shelter") and str(h.hint(_f({}))["id"]).begins_with("shelter"),
		"a hafted tool moves it on to shelter, and that is remembered after the tool is gone")
	_first_night(t)


## Direct lines, "Before dark", and the first night (Block, 2026-12-19).
static func _first_night(t) -> void:
	var h := ProgressHints.new(false)
	t.check(h.hint(_f({"chert_flake": 1, "tinder_bundle": 1}, {"hour": 12.0})).is_empty() and h.hint(_f({"chert_flake": 1, "tinder_bundle": 1}, {"hour": 16.5})).is_empty(),
		"the steps to a fire are the start steps' job: no ladder hint before it, even in the afternoon")
	t.check(not ProgressHints.new(false).hint(_f({"billet": 1, "clay_pot": 1}, {"hour": 17.0, "fire": true, "sheltered": true}))["text"].begins_with("Before dark"),
		"later steps don't")
	h = ProgressHints.new(false)
	t.check(h.hint(_f({"fire_drill": 1}, {"hour": 22.0})).get("id", "") == "", "no fire yet at night: no ladder hint and no night lines")
	var by := h.hint(_f({}, {"hour": 22.0, "fire": true, "fire_h": 0.5}))
	t.check(by["id"] == "night_load" and by["text"].contains("sleep") and by["text"].contains("Shift") and not by["text"].contains("spade"),
		"first night by a fire low on wood: load it before you sleep, Shift for a whole stack")
	var banked := h.hint(_f({"wooden_spade": 1}, {"hour": 22.0, "fire": true, "fire_h": 0.5}))
	t.check(banked["id"] == "night_load" and banked["text"].contains("bank"), "with a spade, the night line also says to bank the embers")
	var full := h.hint(_f({}, {"hour": 2.0, "fire": true, "fire_h": 6.0}))
	t.check(full["id"] == "night_sleep" and full["text"].contains("(Z)") and full["text"].contains("leaf litter"),
		"first night by a well-fed fire: sleep beside it, on leaf litter or the ground (Z)")
	t.check(h.hint(_f({}, {"hour": 23.0}))["id"] == "night_back", "first night away from the fire: go back to it")
	t.check(h.hint(_f({}, {"hour": 9.0}))["id"] == "timber", "morning: back to the ladder")
	h.hint(_f({}, {"sheltered": true}))
	var sh_back := h.hint(_f({}, {"hour": 23.0, "day": 2, "sheltered": true}))
	t.check(sh_back["id"] == "night_shelter_back" and str(sh_back["text"]).contains("shelter") and str(sh_back["text"]).length() <= 110,
		"with a shelter and no fire at night: show the shelter fire line (%s)" % str(sh_back))
	var sh_low := h.hint(_f({}, {"hour": 23.0, "day": 2, "sheltered": true, "fire": true, "fire_h": 0.5}))
	t.check(sh_low["id"] == "night_shelter_load" and str(sh_low["text"]).contains("shelter") and str(sh_low["text"]).contains("load it") and str(sh_low["text"]).length() <= 110,
		"with a shelter and a low fire at night: show the low-fire line (%s)" % str(sh_low))
	t.check(h.hint(_f({}, {"hour": 23.0, "day": 2, "sheltered": true, "fire": true, "fire_h": 0.5}))["id"] == "night_shelter_load",
		"while the fire stays low, the post-shelter line stays visible")
	t.check(not str(h.hint(_f({}, {"hour": 23.0, "day": 2, "sheltered": true, "fire": true, "fire_h": 6.0})).get("id", "")).begins_with("night"),
		"with a shelter and a well-fed fire at night: no night line")
	t.check(not str(h.hint(_f({}, {"hour": 1.0, "day": 3, "sheltered": true, "fire": true, "fire_h": 0.5})).get("id", "")).begins_with("night"),
		"after loading the fire, the low-fire line doesn't re-show the same night")
	t.check(str(h.hint(_f({}, {"hour": 23.0, "day": 3, "sheltered": true, "fire": true, "fire_h": 0.5})).get("id", "")) == "night_shelter_load",
		"the next night, the post-shelter low-fire line can show again")
	var h_sh := ProgressHints.new(false)
	h_sh.hint(_f({}, {"fire": true, "sheltered": true}))
	h_sh.dismiss("night_shelter_load")
	t.check(not str(h_sh.hint(_f({}, {"hour": 23.0, "day": 4, "sheltered": true, "fire": true, "fire_h": 0.5})).get("id", "")).begins_with("night"),
		"H hides a post-shelter night line like any other")
	var pot_tx := ProgressHints.text_for("pottery", _f({}))
	t.check((pot_tx.contains("pond") or pot_tx.contains("stream")) and pot_tx.length() <= 110
		and not ["north", "south", "east", "west"].any(func(w): return pot_tx.contains(w)),
		"the pottery hint says where clay is found, under 110 chars, with no compass direction (%s)" % pot_tx)
	var h2 := ProgressHints.new(false)
	h2.hint(_f({}, {"fire": true}))
	h2.dismiss("night_back")
	t.check(h2.hint(_f({}, {"hour": 23.0}))["id"] == "timber", "H hides a night line like any other")
	var fe := Fires.make_fire(Vector3.ZERO)
	fe["stage"] = "fuel"
	fe["burn_h"] = 1.5
	fe["lay"] = [{"item": "billet", "material": "oak", "condition": "seasoned"}]
	t.check(Fires.hours_left(fe) > 1.5 + 1.0 and Fires.hours_left(Fires.make_fire(Vector3.ZERO)) == 0.0,
		"a fire's hours of wood count what burns and what lies on it (%.1f h)" % Fires.hours_left(fe))


## The hints' claims hold in the generated world.
static func _world_facts(t) -> void:
	var w: VoxelWorld = t.world
	var near_water := 0
	var stones := 0
	var near_hill := 0
	var nodules := 0
	# Marker stones and ore lumps lie on open ground over their own rock, not
	# by water or on hills (Block, 2026-12-27; MarkerStones): leave them out.
	var markers := {}
	for m in MarkerStones.place(w.gen, Rect2i(0, 0, w.size_blocks.x, w.size_blocks.z)):
		markers[m["pos"]] = true
	for e in w.generated_entities:
		if str(e.get("type", "")) != "item":
			continue
		var p: Vector3 = e["pos"]
		if markers.has(p):
			continue
		if e["item"] == "chert_nodule" and ItemDefs.stone_of(e) in ["granite", "limestone"]:   # bank cobbles (Block, 2026-12-25)
			stones += 1
			if w.wdist(int(p.x), int(p.z)) <= 6.0:
				near_water += 1
		elif e["item"] == "chert_nodule":
			nodules += 1
			if ProgressHints.nearest_outcrop(p, w.outcrops).distance_to(Vector2(p.x, p.z)) <= WorldGenerator.OUTCROP_RADIUS * 1.5 \
					or w.wdist(int(p.x), int(p.z)) <= 6.0 or Caves.in_cave(w, floori(p.x), floori(p.y), floori(p.z)) \
					or GenPlacement.field_at(w.gen, floori(p.x), floori(p.z)) > 0.0:
				near_hill += 1
	t.check(stones > 20 and near_water >= stones * 0.98, "generated granite and limestone cobbles lie by water (%d of %d)" % [near_water, stones])
	t.check(nodules > 20 and near_hill == nodules, "every generated knapping stone lies on a limestone hill, by water, in a cave or on a volcanic field (%d of %d)" % [near_hill, nodules])


static func _from_authority(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	a.give(1, "stick", 2)
	a.debug_give_stack(1, Quality.make_stack("hammerstone"))
	var f := ProgressHints.facts(a, 1, {"kind": "voxel"}, {"class": "none"})
	t.check(int(f["have"].get("stick", 0)) == 2 and f["have"].has("hammerstone") and f["aim"] == "voxel" and not f["fire"],
		"hint facts read the player's own inventory and target")
	var inv := a.inventory(1)
	inv["offhand"][0] = Quality.make_stack("chert_flake")
	t.check(ProgressHints.carried(inv).has("chert_flake"), "the off-hand counts as carried")
	inv["offhand"][0] = null
	var pos: Vector3 = a.players[1]["pos"]
	var fire := Fires.make_fire(pos + Vector3(2, 0, 0))
	fire["stage"] = "fuel"
	var fid: int = t.entities.add(fire, true)
	t.check(ProgressHints.facts(a, 1, {}, {})["fire"], "a burning fire beside the player counts")
	t.entities.remove(fid)
	t.check(ProgressHints.facts(a, 1, {}, {"class": "shelter"})["sheltered"], "standing in a shelter counts")
	t._clear_inv()


static func _building(t) -> void:
	var h := ProgressHints.new(false)
	var fire := {"fire": true}
	h.hint(_f({"billet": 1, "hafted_stone_axe": 1}, fire))   # a fire, raw timber and a hafted tool: the shelter comes next
	var earth := h.hint(_f({"sod_block": 8}, fire))
	t.check(earth["id"] == "shelter_earth" and earth["text"].contains("sod or dirt blocks") and earth["text"].length() <= 110,
		"holding sod blocks: they place straight as walls and roof")
	t.check(h.hint(_f({}, fire))["id"] == "shelter_poles" and h.hint(_f({}, fire))["text"].contains("willow rods")
		and h.hint(_f({}, fire))["text"].contains("wooden spade") and h.hint(_f({}, fire))["text"].length() <= 110,
		"after a fire, the shelter hint names the cheap shelter and willow rods for wattle")
	t.check(h.hint(_f({"withies": 12, "pole": 3}, fire))["id"] == "shelter_wattle", "poles and willow rods: a wattle panel next")
	var tc := h.hint(_f({"wattle_panel": 2}, fire))
	t.check(tc["id"] == "shelter_cover" and tc["text"].contains("thatch") and tc["text"].contains("rushes") and tc["text"].contains("pole upright")
		and tc["text"].contains("no rafters") and not tc["text"].contains("cordage"),
		"walls: boughs or reed thatch straight onto a wall or upright next, no rafters or cordage asked for (guide, Roofs)")
	t.check(h.hint(_f({"wattle_panel": 2, "rafter": 1}, fire))["id"] == "shelter_cover", "rafters alone don't skip the covering")
	var close := h.hint(_f({"wattle_panel": 2, "thatch_bundle": 4}, fire))
	t.check(close["id"] == "shelter" and close["text"].contains("doorway is fine") and close["text"].length() <= 110
		and not close["text"].contains("cordage"), "walls and a covering: close the sides; a door is a later upgrade")
	t.check(h.hint(_f({"wall_log": 4}, fire))["id"] == "shelter_cover" and h.hint(_f({"cob": 8}, fire))["id"] == "shelter_cover"
		and h.hint(_f({"mud_brick_block": 2}, fire))["id"] == "shelter_cover",
		"wall logs, cob and whole wall blocks count as walls for the shelter hint (shelter path review)")
	var brush := h.hint(_f({"brush_wall": 4}, fire))
	t.check(brush["id"] == "shelter_brush" and brush["text"].contains("three sides") and brush["text"].contains("boughs")
		and brush["text"].contains("from outside") and brush["text"].length() <= 110,
		"holding brush walls: stand them on three sides and roof their tops with boughs (Block, question 95103)")
	t.check(h.hint(_f({"boughs": 6, "pole_upright": 4}, fire))["id"] == "shelter_brush", "boughs and pole uprights point at the same cheap shelter")
	var first: String = ProgressHints.shelter_hint({})[1]
	t.check(first.contains("sod or dirt blocks") and first.contains("Brush walls") and first.length() <= 110,
		"the first shelter line names earth blocks, then the cheap brush walls (Block, questions 95103 and 105101)")
	h.dismiss("shelter_poles")
	t.check(h.hint(_f({"withies": 1, "pole": 1}, fire))["id"] == "shelter_wattle", "hiding one shelter hint leaves the next ones")
	var clay := h.hint(_f({}, {"held": "clay", "aim": "voxel"}))
	t.check(clay["id"] == "lay_clay" and clay["text"].contains("Shift+right-click") and clay["text"].contains("pot")
		and clay["text"].contains("chimney") and clay["text"].length() <= 110,
		"holding clay at the ground: Shift+right-click lays it to coil a pot, and later a chimney (held-item review)")
	t.check(h.hint(_f({}, {"held": "limestone_rubble", "aim": "voxel"}))["text"].contains("fat lamp"), "limestone rubble: a fat lamp")
	t.check(GuideBook.leads_to("wattle_panel").contains("shelter walls") and GuideBook.leads_to("rafter").contains("roof frame")
		and GuideBook.leads_to("hewn_beam").contains("roof frame") and GuideBook.leads_to("thatch_bundle_grass").contains("a roof")
		and GuideBook.leads_to("chimney").contains("smokehouse"), "building parts say what they make of a shelter in Leads to")
	t.check(GuideBook.leads_to("cordage").contains("thatch") or GuideBook.leads_to_names("cordage").has("thatch bundle"),
		"cordage leads to thatch")


## Pelts and hides point at their next step once a fire is lit (the
## pelt-to-clothes review, 2026-12-24).
static func _pelts(t) -> void:
	var lit := {"fire": true}
	t.check(ProgressHints.pelt_hint(_f({"hare_pelt": 1}), {}).is_empty(), "before the first fire, a pelt gives no hint")
	var bare_hands := ProgressHints.pelt_hint(_f({"hare_pelt": 1}), lit)
	var with_scraper := ProgressHints.pelt_hint(_f({"hare_pelt": 1, "scraper": 1}), lit)
	t.check(str(bare_hands[0]) == "pelt_scrape" and str(bare_hands[1]).contains("knap a stone scraper")
		and str(with_scraper[0]) == "pelt_scrape" and str(with_scraper[1]).contains("scrape the flesh"),
		"a fresh pelt: scrape it, knapping a scraper first when none is carried")
	t.check(str(ProgressHints.pelt_hint(_f({"hare_pelt_scraped": 1}), lit)[0]) == "pelt_tan"
		and str(ProgressHints.pelt_hint(_f({"red_deer_hide_bare": 1}), lit)[0]) == "pelt_tan",
		"a scraped pelt or dehaired hide: dry it into rawhide or brain-tan it")
	t.check(str(ProgressHints.pelt_hint(_f({"hide_brained": 1}), lit)[0]) == "pelt_smoke"
		and str(ProgressHints.pelt_hint(_f({"hare_pelt_brained": 1, "wolf_pelt": 1}), lit)[0]) == "pelt_scrape",
		"a brain-tanned pelt: smoke it by a fire; a fresh pelt carried too comes first, since it rots")
	t.check(ProgressHints.pelt_hint(_f({"hare_fur": 1, "hare_rawhide": 1, "fur_cloak": 1}), lit).is_empty(),
		"finished fur, rawhide and clothes give no pelt hint")
	var h := ProgressHints.new(false)
	var f := _f({"hare_pelt": 1, "scraper": 1}, {"fire": true, "hour": 12.0})
	t.check(str(h.hint(f).get("id", "")) == "pelt_scrape", "the tips box shows the pelt's hint over the road's next step")
	h.dismiss("pelt_scrape")
	t.check(str(h.hint(f).get("id", "")) != "pelt_scrape", "H hides the pelt hint")

## Six hare furs lace into a hare-skin cloak, less warm than a wolf fur cloak
## (Block, question 4530).
## Raw fish points at the drying rack once a fire is lit, and the field guide,
## thoughts and pick message no longer send the player wrong (the fish,
## shelter and seed-to-bread path reviews, 2026-12-24).
static func _fish(t) -> void:
	var lit := {"fire": true}
	t.check(ProgressHints.fish_hint(_f({"fish_raw": 1}), {}).is_empty(), "before the first fire, raw fish gives no hint")
	var fh := ProgressHints.fish_hint(_f({"fish_raw": 1}), lit)
	t.check(fh.size() == 2 and fh[0] == "fish_keep" and str(fh[1]).contains("drying rack") and str(fh[1]).length() <= 110,
		"after the first fire, raw fish carried: hang it on a drying rack (%s)" % [fh])
	t.check(ProgressHints.fish_hint(_f({"fish_dried": 2}), lit).is_empty(), "dried fish gives no hint")
	var h := ProgressHints.new(false)
	h.hint(_f({"billet": 1, "hafted_stone_axe": 1}, lit))
	t.check(h.hint(_f({"billet": 1, "hafted_stone_axe": 1, "fish_raw": 2}, lit))["id"] == "fish_keep", "the fish line shows in the tips box")
	h.dismiss("fish_keep")
	t.check(h.hint(_f({"billet": 1, "hafted_stone_axe": 1, "fish_raw": 2}, lit))["id"] != "fish_keep", "H hides the fish line")
	var names: Array = []
	for u in WorldUses.leads("fish_raw"):
		names.append(str(u["name"]))
	t.check(names.has(ItemDefs.item_name("fish_dried").to_lower()) and names.has(ItemDefs.item_name("fish_smoked").to_lower()),
		"raw fish's Leads to names drying and smoking on the rack (%s)" % [names])
	t.check(WorldUses.leads("hare_pelt_scraped").size() > 0, "a scraped pelt's Leads to names the rack too")
	var tip := str(GameData.plant("wild_einkorn").get("tip", ""))
	t.check(not tip.contains("mortar") and tip.contains("beat"), "wild grain's pick message threshes by beating, not in a mortar (%s)" % tip)
	var food := ""
	for ch in GameData.guide_chapters():
		for e in ch.get("entries", []):
			if str(e.get("id", "")) == "first_day":
				food = " ".join(e.get("text", []))
	t.check(food.contains("wooden_spear") and food.contains("drying_rack") and food.contains("make camp"),
		"the first-day page names a spear for fish, the drying rack and making camp")


static func _hare_cloak(t) -> void:
	var r := GameData.recipe("fur_cloak_hare")
	var furs := 1
	for st in r.get("stages", []):
		furs += int((st as Dictionary).get("uses", {}).get("hare_fur", 0))
	t.check(str(r.get("input", "")) == "hare_fur" and str(r.get("output", "")) == "fur_cloak" and furs == 6,
		"six tanned hare furs make a fur cloak (%d)" % furs)
	var hare := Quality.make_stack("fur_cloak", 1, [{"material": "hare_hide"}, {}])
	var wolf := Quality.make_stack("fur_cloak")
	hare["q"] = 50.0
	wolf["q"] = 50.0
	t.check(ItemDefs.stack_name(hare) == "Hare-skin cloak" and ItemDefs.stack_name(wolf) == "Fur cloak"
		and Clothing.warmth(hare, 0.0) > 0.0 and Clothing.warmth(hare, 0.0) < Clothing.warmth(wolf, 0.0),
		"a hare-skin cloak is named so and keeps less warmth than a wolf fur cloak (%s vs %s)" % [Clothing.warmth(hare, 0.0), Clothing.warmth(wolf, 0.0)])


## Feeling cold in starting clothes after a shelter points at warm clothes
## (Block, question 4531).
static func _cold_clothes(t) -> void:
	var built := {"shelter": true}
	t.check(ProgressHints.cold_hint(_f({}, {"cold": true}), {}).is_empty()
		and ProgressHints.cold_hint(_f({}, {"cold": false}), built).is_empty()
		and ProgressHints.cold_hint(_f({}, {"cold": true, "dressed": true}), built).is_empty(),
		"no warm clothes hint before a shelter, while warm enough, or once dressed warmly")
	var c := ProgressHints.cold_hint(_f({}, {"cold": true}), built)
	t.check(str(c[0]) == "cold_clothes" and str(c[1]).contains("Clothing"), "cold in starting clothes after a shelter: hides make warm clothes")
	var wolf := Quality.make_stack("fur_cloak")
	t.check(not ProgressHints.dressed_warm({"worn": Inventory.starting_clothes()}) and ProgressHints.dressed_warm({"worn": [wolf]}),
		"starting clothes don't count as dressed warmly; a fur cloak does")
	var h := ProgressHints.new(false)
	h.reached["shelter"] = true
	var cold := _f({}, {"cold": true, "fire": true, "sheltered": true, "hour": 12.0})
	var warm := _f({}, {"cold": false, "fire": true, "sheltered": true, "hour": 12.0})
	t.check(str(h.hint(cold).get("id", "")) == "cold_clothes" and str(h.hint(warm).get("id", "")) == "cold_clothes",
		"once shown, the warm clothes hint stays after warming up")
	var dressed := _f({}, {"cold": true, "dressed": true, "fire": true, "sheltered": true, "hour": 12.0})
	t.check(str(h.hint(dressed).get("id", "")) != "cold_clothes", "warm clothes worn: the hint goes")



static func _goals(t) -> void:
	var g := ProgressGoals.new()
	g.observe(_f({}))
	var cur := g.current()
	t.check(cur.size() == 3 and str(cur[0][0]) == "Make a stone tool" and str(cur[1][0]) == "Make a hafted tool",
		"a new player's goals: the first three early goals")
	t.check(ProgressGoals.is_hafted("hafted_stone_axe") and ProgressGoals.is_hafted("stone_knife")
		and not ProgressGoals.is_hafted("stone_hand_axe") and not ProgressGoals.is_hafted("pole"), "hafted tools: a haft and a binding")
	g.observe(_f({"chert_flake": 1}))
	t.check(str(g.current()[0][0]) == "Make a hafted tool" and g.done_count() == 1, "a sharp flake ticks off the stone tool")
	g.observe(_f({"hafted_stone_axe": 1}))
	g.observe(_f({}))
	t.check(str(g.current()[0][0]) == "Light a fire", "a hafted axe ticks off the hafted tool, and it stays done")
	g.observe(_f({}, {"fire": true, "fire_ids": [7], "hour": 15.0}))
	t.check(str(g.current()[0][0]) == "Keep a fire going through the night", "a fire nearby ticks off lighting one")
	g.observe(_f({}, {"fire": true, "fire_ids": [7], "hour": 7.0}))
	t.check(str(g.current()[0][0]) == "Keep a fire going through the night", "a fire only seen by day doesn't count as kept through the night")
	g.observe(_f({}, {"fire": true, "fire_ids": [7], "hour": 23.0}))
	g.observe(_f({}, {"fire": false, "fire_ids": [], "hour": 2.0}))
	g.observe(_f({}, {"fire": true, "fire_ids": [8], "hour": 6.0}))
	t.check(str(g.current()[0][0]) == "Keep a fire going through the night", "a different fire in the morning doesn't count")
	g.observe(_f({}, {"fire": true, "fire_ids": [7], "hour": 6.5}))
	t.check(str(g.current()[0][0]) == "Build an enclosed shelter",
		"the same fire burning at night and in the morning: kept through the night")
	g.observe(_f({}, {"sheltered": true}))
	t.check(str(g.current()[0][0]) == "Build a Solid shelter" and str(g.current()[1][0]) == "Make a water container"
		and str(g.current()[2][0]) == "Make a snare for food",
		"after the first closed room the goals ask for a Solid shelter (Block, question 85702), then water and food")
	g.observe(_f({}, {"sheltered": true, "solid": false}))
	t.check(str(g.current()[0][0]) == "Build a Solid shelter", "a plain shelter doesn't tick off the Solid shelter")
	g.observe(_f({}, {"sheltered": true, "solid": true}))
	t.check(str(g.current()[0][0]) == "Make a water container" and str(g.current()[2][0]) == "Wear warm clothes",
		"standing in a Solid shelter ticks it off; then water, food and warm clothes (the spawn-to-bronze path page)")
	var g2 := ProgressGoals.new()
	g2.observe(_f({}, {"sheltered": true, "solid": true}))
	t.check(g2.done.has("shelter") and g2.done.has("solid_shelter"), "a Solid shelter also counts as the enclosed shelter")
	g.observe(_f({"bark_container": 1, "snare": 1}, {"dressed": true}))
	t.check(str(g.current()[0][0]) == "Fire a clay pot", "a water vessel, a snare and warm clothes tick off three goals, and the goals go on toward copper")
	g.observe(_f({"clay_pot": 1, "native_copper": 1, "charcoal": 6}))
	t.check(g.current().size() == 3 and str(g.current()[0][0]) == "Cast a copper tool" and str(g.current()[1][0]) == "Raise a timber house with a copper chisel"
		and str(g.current()[2][0]) == "Find tin on a granite moor",
		"a pot, copper and charcoal tick off three copper goals, and the timber house and tin goals follow")
	g.observe(_f({"cast_axe_head": 1}))
	t.check(str(g.current()[0][0]) == "Raise a timber house with a copper chisel" and str(g.current()[1][0]) == "Find tin on a granite moor", "a first casting leaves the timber house and the bronze goals")
	g.observe(_f({"tin_cake": 1}, {"bronze": true, "timber_house": true}))
	t.check(g.current().size() == 2 and str(g.current()[0][0]) == "Pull an iron bloom" and str(g.current()[1][0]) == "Forge an iron bar or tool",
		"tin, a furnace smelt and a bronze casting leave the iron goals")
	g.observe(_f({"iron_bloom": 1}, {"iron": true}))
	t.check(g.current().is_empty() and g.text().contains("Every early goal"), "an iron bloom and forged iron finish the goals")
	var a: GameAuthority = t.authority
	var f := ProgressHints.facts(a, 1, {}, {})
	t.check(f.has("hour") and f.has("fire_ids"), "hint facts carry the hour and the fires nearby for the goals")
	t.check(ProgressHints.facts(a, 1, {}, {"class": "solid_shelter"})["solid"] and not ProgressHints.facts(a, 1, {}, {"class": "shelter"})["solid"],
		"hint facts say when the player stands in a Solid shelter")
	var p := InventoryPanel.new()
	p.persist_goals = false
	p.goals = ProgressGoals.new()
	t.get_root().add_child(p)
	p.setup(a, null)
	p.goals_open = true
	p.refresh_goals()
	t.check(p.goals_text().contains("Make a stone tool"), "Tab shows the current goals under Surroundings")
	p._goals_btn.pressed.emit()
	t.check(p.goals_text() == "" and not p.goals_open, "the goals header folds the list away")
	p.queue_free()


static func _hud(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	hud.set_target("", "", [])
	hud.set_hint("Fallen sticks lie around the tree trunks.")
	t.check(hud.hint_text() != "" and hud._tips_box.visible and not hud._target_box.visible,
		"a hint shows in the tips box, not the crosshair box")
	hud.set_target("Oak tree", "", [["E", "Inspect", true]])
	t.check(hud._target_box.visible and hud.hint_text() != "" and not hud._target_box.is_ancestor_of(hud._hint),
		"the hint stays out of the target box under the crosshair")
	hud._process(0.0)
	var vs: Vector2 = hud._root.get_viewport_rect().size
	var r: Rect2 = hud._tips_box.get_global_rect()
	t.check(r.end.x >= vs.x - 30.0 and r.position.y <= 30.0, "the tips box sits in the top right corner (%s in %s)" % [r, vs])
	hud.set_minimap({"tier": 1, "side": 64.0})
	hud._process(0.0)
	t.check(hud._tips_box.position.y >= hud._minimap.position.y + hud._minimap.size.y,
		"with the minimap up, the tips box sits under it")
	hud.set_minimap({})
	hud.set_hint("")
	hud.set_target("", "", [])
	hud._process(0.0)
	t.check(not hud._target_box.visible and not hud._tips_box.visible, "no target and no hint: both boxes hide")
	hud.tip("Nights are near freezing.", 5.0)
	hud.tip("Nights are near freezing.", 5.0)
	t.check(hud.tip_count() == 1 and hud._tips_box.visible and hud.message_count() == 0,
		"a help tip shows once in the tips box, not with the messages")
	hud._process(60.0)
	t.check(hud.tip_count() == 0 and not hud._tips_box.visible, "a tip fades out and the empty box hides")
	t.check(HUD.HELP.contains("H hides") and not GameSettings.option("gameplay", "hints").is_empty(), "F1 help names the H key; Options has the hints switch")
	# Badge tooltips: hoverable when the mouse is free, and spelled out in Tab
	# (the night-3 path review, 2026-12-24: they could never be hovered).
	hud.set_status([["Losing heat", HudStatus.COLD, "Find a fire or shelter."]])
	var chip: Control = hud._status_box.get_child(hud._status_box.get_child_count() - 1)
	t.check(chip.mouse_filter != Control.MOUSE_FILTER_IGNORE and chip.tooltip_text != "", "a status badge can be hovered for its tooltip")
	var said := HudStatus.explained([["Losing heat", HudStatus.COLD, "Find a fire or shelter."], ["Heavy load", HudStatus.WARN, "Your load slows you."]])
	t.check(said.contains("Losing heat: Find a fire") and said.contains("\n") and HudStatus.explained([]) == "", "each badge is spelled out on its own line")
	var a: GameAuthority = t.authority
	t.check(str(HudStatus.of(a, 1)) == str(HudStatus.badges(a.vitals(1), a.felt_c(1), a.warmth_breakdown(1), a.load_speed_factor(1), a.can_sprint_load(1),
		Inventory.worn_stacks(a.inventory(1)), false, PlayerSurvival.cold_causes(a, 1))), "the badges read from the authority match the HUD's")
	hud.queue_free()


static func _leads_to(t) -> void:
	var lf := GuideBook.leads_to("sharp_flakes")
	t.check(lf.begins_with("Leads to: ") and lf.contains("digging stick") and lf.contains("birch bark"),
		"sharp flakes lead to birch bark and a digging stick (%s)" % lf)
	t.check(GuideBook.leads_to("hand_axe").contains("raw timber"), "a hand axe leads to raw timber")
	t.check(GuideBook.leads_to("tinder_from_grass") == "Leads to: fire", "tinder leads to fire")
	t.check(GuideBook.leads_to("axe_head") == "Leads to: hafted stone axe, ground axe head", "an axe head leads to the hafted axe, then grinding it (%s)" % GuideBook.leads_to("axe_head"))
	var bad := []
	for rid in GameData.recipes():
		var l := GuideBook.leads_to(rid)
		if l.contains("\n") or GuideBook.leads_to_names(rid).slice(0, GuideBook.LEADS_SHOWN).has(""):
			bad.append(rid)
	t.check(bad.is_empty(), "every recipe's Leads to is one line (%s)" % str(bad))
