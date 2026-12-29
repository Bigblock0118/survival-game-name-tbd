extends RefCounted
## Smoke checks for the start tips (StartTips; Block, 2026-12-25: the tips
## follow his outline straight to the first night, controls first, and "Each
## tip 1- should stay up until that task is completed, or skipped"). Found by
## tests/step_finder.gd.


static func run(t) -> void:
	print("-- start tips: controls, then each step held until done or skipped")
	_text(t)
	_done_checks(t)
	_hud(t)
	_starts(t)


## The words, in Block's order, with the pick list's recipe names.
static func _text(t) -> void:
	var text := ""
	for s in StartTips.STEPS:
		text += str(s["text"]) + "\n"
	var first := str(StartTips.CONTROLS[0])
	t.check(first.contains("WASD") and first.contains("Tab") and first.contains("F1") and float(StartTips.CONTROLS[1]) == HUD.TIP_S
		and StartTips.STEPS_AT == HUD.TIP_S, "the controls line shows alone and step 1 follows as it fades (Block)")
	var at := -1
	var in_order := true
	for w in ["granite, quartzite or basalt", "chert stones", "Hammerstone", "Stone hand axe", "Sharp flakes", "tinder", "Fire drill (2 dry sticks)", "Light your fire"]:
		var i := text.find(w, maxi(at, 0))
		if i < 0:
			in_order = false
			print("   missing or out of order: ", w)
		at = maxi(at, i)
	t.check(in_order, "the steps go stones, hammerstone, hand axe and flakes, tinder and drill, fire, and stop there (Block, 2026-12-28)")
	var numbered := true
	for i in StartTips.STEPS.size():
		numbered = numbered and str(StartTips.STEPS[i]["text"]).begins_with("%d. " % (i + 1))
	t.check(numbered, "the steps are numbered 1 to %d" % StartTips.STEPS.size())
	t.check(str(GameData.recipe("strike_hammerstone").get("name", "")).begins_with("Hammerstone")
		and str(GameData.recipe("hand_axe").get("name", "")) == "Stone hand axe"
		and str(GameData.recipe("sharp_flakes").get("name", "")).begins_with("Sharp flakes")
		and str(GameData.recipe("fire_drill_sticks").get("name", "")) == "Fire drill (2 dry sticks)",
		"the tips quote the pick list's recipe names")


## Each step is done by what it asks for, carried.
static func _done_checks(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	var f := ProgressHints.facts(a, 1, {}, {})
	var inv := a.inventory(1)
	t.check(not StartTips.done("stones", f, inv), "with nothing carried, step 1 isn't done")
	t._give_raw("chert_nodule", "granite", "sound", 1)
	t._give_raw("chert_nodule", "chert", "sound", 1)
	inv = a.inventory(1)
	t.check(not StartTips.has_stones(inv), "a cobble and one chert stone aren't step 1's three stones")
	t._give_raw("chert_nodule", "limestone", "sound", 1)
	inv = a.inventory(1)
	t.check(not StartTips.has_stones(inv), "limestone counts as neither the hard cobble nor a chert stone")
	t._give_raw("chert_nodule", "flint", "sound", 1)
	inv = a.inventory(1)
	f = ProgressHints.facts(a, 1, {}, {})
	t.check(StartTips.done("stones", f, inv), "a granite cobble and two stones that knap finish step 1")
	t._clear_inv()
	t._give_raw("hammerstone", "granite", "sound", 1)
	inv = a.inventory(1)
	f = ProgressHints.facts(a, 1, {}, {})
	t.check(StartTips.done("stones", f, inv) and StartTips.done("hammerstone", f, inv) and not StartTips.done("knap", f, inv),
		"a hammerstone finishes steps 1 and 2, not 3")
	f = {"have": {"stone_hand_axe": 1}}
	t.check(not StartTips.done("knap", f, inv), "a hand axe alone isn't step 3: it wants a flake or knife too")
	f = {"have": {"stone_hand_axe": 1, "chert_flake": 2}}
	t.check(StartTips.done("knap", f, inv), "a hand axe and sharp flakes finish step 3")
	t.check(not StartTips.done("fire_kit", {"have": {"tinder_bundle": 1}}, inv)
		and StartTips.done("fire_kit", {"have": {"tinder_bundle": 1, "fire_drill": 1}}, inv)
		and StartTips.done("fire_kit", {"have": {}, "fire": true}, inv), "tinder and a drill, or a fire lit, finish step 4")
	t.check(not StartTips.done("fire", {"have": {}}, inv) and StartTips.done("fire", {"have": {}, "fire": true}, inv),
		"step 5 is done once a fire is lit")
	t._clear_inv()


## The tips box: the controls first, then one step at a time that stays
## until done or skipped, and the step kept per world.
static func _hud(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var st := StartTips.new(false)
	st.start(hud, "", true, false)
	t.check(hud.tip_count() == 1 and str(hud._tips[0][2]) == str(StartTips.CONTROLS[0]) and st.update({}, {}) == "" and not st.showing(),
		"with Tips at the start off only the controls show")
	t.paused = true
	hud._process_step(HUD.TIP_S * 4.0)
	t.paused = false
	t.check(hud.tip_count() == 1, "the controls line isn't used up while the game is paused (the character creator)")
	hud.queue_free()
	hud = HUD.new()
	t.get_root().add_child(hud)
	st = StartTips.new(false)
	st.start(hud, "", true, true)
	t.check(st.update({}, {}) == "", "no step shows while the controls line has its time")
	st.begin()
	var none := {"have": {}}
	var text := st.update(none, {})
	t.check(text == str(StartTips.STEPS[0]["text"]), "step 1 shows once the controls are over")
	# It stays however long it takes: no timer takes it away.
	for i in 30:
		hud._process(10.0)
	text = st.update(none, {})
	hud.set_step(text)
	t.check(text == str(StartTips.STEPS[0]["text"]) and hud.step_text() == text, "step 1 still shows five minutes on, the task not done")
	st.skip()
	text = st.update(none, {})
	t.check(text == str(StartTips.STEPS[1]["text"]), "H skips step 1 and step 2 shows")
	text = st.update({"have": {"hammerstone": 1}}, {})
	t.check(text == str(StartTips.STEPS[2]["text"]), "carrying a hammerstone moves on to step 3")
	text = st.update({"have": {"stone_hand_axe": 1, "chert_flake": 1, "tinder_bundle": 1, "fire_drill": 1}}, {})
	t.check(text == str(StartTips.STEPS[4]["text"]), "steps done before they show are passed at once (here 3 and 4)")
	var before := hud.tip_count()
	text = st.update({"have": {}, "fire": true}, {})
	hud.set_step(text)
	t.check(text == "" and not st.showing() and not st.pending() and hud.step_text() == "", "lighting the fire ends the steps (Block, 2026-12-28)")
	t.check(hud.tip_count() == before + 1 and str(hud._tips[-1][2]).contains("Press I") and str(hud._tips[-1][2]).contains("journal"),
		"and one line points at I and G")
	st.skip()
	t.check(st.update(none, {}) == "", "H with no step showing does nothing to the steps")
	# A loaded world carries on at its kept step; one with none shows no steps.
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	var had: bool = cf.has_section_key(StartTips.SECTION, "smoke_world")
	var kept_before = cf.get_value(StartTips.SECTION, "smoke_world") if had else null
	var w := StartTips.new(true)
	w.start(hud, "smoke_world", true, true)
	w.begin()
	w.update(none, {})
	w.skip()
	t.check(StartTips.kept("smoke_world") == 1, "the step reached is kept for the world")
	var back := StartTips.new(false)
	back.start(hud, "smoke_world", false, true)
	t.check(back.update(none, {}) == str(StartTips.STEPS[1]["text"]), "loading the world shows its kept step at once")
	var old := StartTips.new(false)
	old.start(hud, "smoke_no_such_world", false, true)
	t.check(old.update(none, {}) == "", "a world with no kept step (made before them) shows none")
	cf = ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	if had:
		cf.set_value(StartTips.SECTION, "smoke_world", kept_before)
	elif cf.has_section_key(StartTips.SECTION, "smoke_world"):
		cf.erase_section_key(StartTips.SECTION, "smoke_world")
	cf.save(Units.SETTINGS_PATH)
	hud.queue_free()


## The steps start in every new world and for a new player joining a host
## (Block, 2026-12-25: "The hints start with every new world [or] new player
## joining"): main starts them where a world opens, and again where a join
## lands, new when the player has no look chosen in that world yet.
static func _starts(t) -> void:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var joined := src.get_slice("func _on_net_joined", 1).get_slice("\nfunc ", 0)
	t.check(joined.contains("start_tips.start(hud, \"\", PlayerLook.needs_choice(authority, pid)"),
		"a player joining a host starts the tips when new to that world (no look chosen yet)")
	t.check(src.contains("if launch[\"mode\"] != \"join\":\n\t\tstart_tips.start(hud, world_id, not loaded"),
		"every new world starts the tips; a join waits for the host's answer")
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var st := StartTips.new(false)
	st.start(hud, "", false, true)
	st.begin()
	t.check(st.update({"have": {}}, {}) == "", "a player who has played the host's world before gets no steps")
	st.start(hud, "", true, true)
	t.check(st.pending() and st.update({"have": {}}, {}) == "", "while the controls line shows the steps are pending though none shows")
	st.begin()
	t.check(st.update({"have": {}}, {}) == str(StartTips.STEPS[0]["text"]), "a new player joining gets step 1 after the controls")
	st.start(hud, "", true, false)
	t.check(not st.pending(), "with the start steps turned off the older hints are not held back")
	st.start(hud, "", true, true)
	var held := st.hint_now(ProgressHints.new(false), {"have": {}, "fire": true, "hour": 22.0}, "")
	t.check(src.contains("start_tips.hint_now(hints, hf, step)") and held.is_empty(),
		"the warnings and tips wait while the start steps are pending (Block's playtest, 2026-12-26)")
	hud.queue_free()
