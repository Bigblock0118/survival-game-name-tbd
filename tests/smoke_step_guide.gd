extends RefCounted
## Smoke checks for what the start steps show (StepNeeds, StepCard) and do in
## the world (StepGuide; Block, 2026-12-28: outlines on what the step needs,
## pictures and keys in the tip, a more exact tip for a stuck player). Found by
## tests/step_finder.gd.


static func run(t) -> void:
	print("-- start steps: pictures and keys, outlines on what is needed, where to look when stuck")
	_needs(t)
	_cards(t)
	_words(t)
	_shell(t)
	_world(t)


static func _stick(condition: String, n: int) -> Dictionary:
	return {"item": "stick", "count": n, "state": {"parts": [{"role": "stick", "material": "birch", "condition": condition}]}}


static func _cobble(material: String) -> Dictionary:
	return {"item": "chert_nodule", "count": 1, "state": {"parts": [{"role": "stone", "material": material, "condition": "sound"}]}}


static func _needs(t) -> void:
	t._clear_inv()
	var a: GameAuthority = t.authority
	var inv := a.inventory(1)
	var f := {"have": {}}
	t.check(StepNeeds.wants("stones", f, inv) == ["hard_cobble", "knap_stone"], "step 1 looks for a hard cobble and chert")
	t._give_raw("chert_nodule", "granite", "sound", 1)
	inv = a.inventory(1)
	t.check(StepNeeds.wants("stones", f, inv) == ["knap_stone"] and StepNeeds.wants("hammerstone", f, inv) == ["rock"],
		"with the cobble carried only chert is still wanted, and the next step wants solid rock")
	t.check(StepNeeds.matches("hard_cobble", _cobble("basalt").merged({"type": "item"}))
		and not StepNeeds.matches("hard_cobble", _cobble("limestone").merged({"type": "item"}))
		and StepNeeds.matches("knap_stone", _cobble("flint").merged({"type": "item"})), "a limestone cobble isn't outlined as a hard one")
	t.check(StepNeeds.matches("dry_stick", _stick("deadwood", 1).merged({"type": "item"}))
		and not StepNeeds.matches("dry_stick", _stick("punky", 1).merged({"type": "item"}))
		and not StepNeeds.matches("dry_stick", _stick("green", 1).merged({"type": "item"})), "only dry sticks are outlined for the fire")
	t.check(StepNeeds.wants("fire_kit", f, inv) == ["dry_stick", "birch"]
		and StepNeeds.wants("fire", {"have": {}, "fire": true}, inv) == ["dead_log"], "the fire steps want sticks and birch bark, then a dead log")
	t.check(StepNeeds.wants("", f, inv).is_empty(), "with no step nothing is wanted")
	t.check(StepNeeds.wants("shelter", f, inv) == ["shelter_stuff", "stick"]
		and StepNeeds.wants("shelter", {"have": {"sod_block": 8}}, inv) == ["shelter_stuff"], "earth blocks in hand: no sticks are asked for")
	var guide := StepGuide.new()
	guide.wants = ["shelter_stuff", "stick"]
	t.check(guide.where_line(Vector3.ZERO, Vector3.FORWARD).contains("sod or dirt with a wooden spade"), "a stuck player with nothing for a shelter is told the fastest way")
	guide._seen = {"sod_block": 8}
	t.check(guide.where_line(Vector3.ZERO, Vector3.FORWARD).contains("walls two high"), "and with blocks in hand, where they go")
	guide.free()
	t._clear_inv()


static func _cards(t) -> void:
	var f := {"have": {}}
	var missing := ""
	for s in StartTips.STEPS:
		var card := StepNeeds.card(str(s["id"]), f, {})
		if str(card.get("title", "")) == "" or (card.get("pics", []) as Array).is_empty() or (card.get("keys", []) as Array).is_empty():
			missing += " " + str(s["id"])
		for p in card.get("pics", []):
			if p.has("item") and StepCard.picture(str(p["item"]), str(p.get("stone", ""))) == null:
				missing += " %s:%s" % [s["id"], p["item"]]
	t.check(missing == "", "every start step has a name, pictures that exist and keys%s" % missing)
	t.check(str(StepNeeds.card("hammerstone", f, {})["keys"]).contains("Hold LMB") and not str(StepNeeds.card("hammerstone", f, {})["keys"]).contains("choose"),
		"the hammerstone card says to strike with the cobble in hand, with no pick list")
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var line := str(StartTips.STEPS[0]["text"])
	hud.set_step(line, StepNeeds.card("stones", f, {}), 1, 6)
	var words: String = hud._step_card.all_text()
	t.check(words.contains("Find 3 hard stones") and words.contains("Right-click") and words.contains("Chert stone\n0 / 2")
		and words.contains("1/6") and hud.step_text() == line, "the tip shows the step's name, the key to press and how many are carried")
	t.check(not words.contains("1. Look along"), "the line on the card drops its number, which the head already says")
	hud.set_step(line, StepNeeds.card("stones", f, {}), 1, 6, "A chert stone lies about 8 m to the east, ahead of you.")
	t.check(hud._step_card.all_text().contains("about 8 m to the east"), "a stuck player's line shows under it")
	hud.set_step("")
	t.check(hud.step_text() == "" and not hud._step_card.visible, "no step, no card")
	hud.queue_free()


static func _words(t) -> void:
	var north := Vector3(0, 0, -1)
	t.check(StepGuide.side(north, Vector2(0, -5)) == "ahead of you" and StepGuide.side(north, Vector2(5, 0)) == "on your right"
		and StepGuide.side(north, Vector2(-5, 0)) == "on your left" and StepGuide.side(north, Vector2(0, 5)) == "behind you",
		"looking north, east is on the right and west on the left")
	var w := StepGuide.where(Vector3.ZERO, north, Vector3(33, 0, 0))
	t.check(w.contains("east") and w.contains("on your right") and w.contains(Units.length(35.0, 0)), "the place is said as a distance, a compass way and a side: %s" % w)
	t.check(StepGuide.line_for("hard_cobble", "about 40 m to the east, ahead of you", true).begins_with("Look along the bank"),
		"a cobble by water sends the player along the bank (Block's example)")
	t.check(not StepGuide.gained({"stick": 3}, {"stick": 2}) and StepGuide.gained({"stick": 2}, {"stick": 3}), "only gaining something counts as progress")


static func _shell(t) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.1, 0.3)
	var shell := StepGuide.grown(box, 0.02)
	var size := shell.get_aabb().size
	t.check(size.is_equal_approx(Vector3(0.24, 0.14, 0.34)), "the outline's shell stands the same width out from every side: %s" % str(size))


## In the world: a cobble lying near is outlined, not once the option is off,
## and after STUCK_S without gaining anything the tip says where it lies.
static func _world(t) -> void:
	t._clear_inv()
	var ents: EntityManager = t.entities
	var a: GameAuthority = t.authority
	var at := Vector3(t.main_site) + Vector3(0.5, 1.0, 0.5)
	var st := _cobble("granite")
	st["type"] = "item"
	st["pos"] = at + Vector3(3, 0, 0)
	var id: int = ents.add(st)
	var views := EntityViews.new(ents)
	t.get_root().add_child(views)
	var guide := StepGuide.new()
	guide.setup(a, views, null)
	var f := {"have": {}}
	var was: bool = bool(GameSettings.get_value("gameplay", "step_help"))
	var off := true
	for o: Array in GameSettings.OPTIONS:
		if o[0] == "gameplay" and o[1] == "step_help":
			off = not bool(o[2])
	t.check(off, "tip help is off until the player switches it on")
	GameSettings.set_value("gameplay", "step_help", false)
	guide.update("stones", f, a.inventory(1))
	guide.show_near(at)
	t.check(_shown(guide) == 0, "with tip help off nothing is outlined")
	t.check(str(guide.card("stones", f, a.inventory(1)).get("note", "")).contains("Options → Gameplay"),
		"the tip says where to switch the help on")
	t.check(guide.card("", f, a.inventory(1)).is_empty(), "no note without a step")
	GameSettings.set_value("gameplay", "step_help", true)
	guide.update("stones", f, a.inventory(1))
	guide.show_near(at)
	t.check(_shown(guide) >= 1, "with tip help on a hard cobble lying near is outlined")
	t.check(not guide.card("stones", f, a.inventory(1)).has("note"), "and the note about switching it on is gone")
	var line := guide.where_line(at, Vector3(1, 0, 0))
	t.check(line.contains("hard cobble") and line.contains("ahead of you"), "the stuck line says where the nearest one lies: %s" % line)
	var p := Player.new()
	p.setup(a, t.world, ents)
	t.get_root().add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	p.position = at
	guide.player = p
	guide.stuck_s = StepGuide.STUCK_S + 1.0
	t.check(guide.update("stones", f, a.inventory(1)).contains("hard cobble"), "a stuck player with tip help on is told where to look")
	GameSettings.set_value("gameplay", "step_help", false)
	t.check(guide.update("stones", f, a.inventory(1)) == "", "and with it off is told nothing about where")
	GameSettings.set_value("gameplay", "step_help", was)
	guide.player = null
	p.free()
	t.check(StepGuide.STUCK_S >= 120.0, "the exact tip waits a few minutes")
	ents.remove(id)
	guide.free()
	views.queue_free()
	t._clear_inv()


static func _shown(guide: StepGuide) -> int:
	var n := 0
	for s: MeshInstance3D in guide._shells:
		n += 1 if s.visible else 0
	return n
