extends RefCounted
## The smaller popups (Block, 2026-12-28): the crosshair prompt, messages and
## warnings, pickups, thoughts, the card bottom right and calm meters.


static func run(t) -> void:
	_prompt(t)
	_messages(t)
	_card(t)
	_meters(t)
	_refusals(t)


static func _prompt(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var acts := [["Hold LMB", "Chop", true], ["E", "Strip bark", true], ["RMB", "Hang it up", true], ["F", "Climb", false]]
	hud.set_target("Oak tree", "Standing\nDry enough to burn", acts)
	t.check(hud._target_sub.text == "Standing" and hud._more.visible, "the prompt shows the first state line and says there is more")
	t.check(hud._actions.get_child_count() == 1 and hud._actions.get_child(0).get_child_count() == 2,
		"two short actions share one line")
	t.check(HUD.compact_actions(acts).size() == 2, "without Shift, two actions at most")
	var none := [["Hold LMB", "Needs an axe", false], ["E", "Too heavy", false]]
	t.check(HUD.compact_actions(none) == [none[0]], "when nothing can be done, the first reason shows")
	hud.target_low = true
	hud.set_target("Oak tree", "Standing\nDry enough to burn", acts)
	t.check(hud._target_sub.text.contains("Dry enough") and not hud._more.visible, "working a piece shows everything")
	t.check(hud._progress.custom_minimum_size.x <= 110.0, "the work bar is short")
	hud.queue_free()


static func _messages(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	for i in 5:
		hud.message("Line %d" % i)
	t.check(hud.message_count() == HUD.MAX_MESSAGES, "only a few messages show at once")
	hud.message(GameAuthority.WARN_MARK + "Too far away.")
	var last := hud._messages[-1][0] as Label
	t.check(last.text == "Too far away." and last.get_theme_stylebox("normal") is StyleBoxFlat
		and (last.get_theme_stylebox("normal") as StyleBoxFlat).border_width_left > 0,
		"a co-op host's refusal arrives as a warning with its mark taken off")
	var before := hud.message_count()
	hud.thought("\u201cA good stone.\u201d")
	t.check(hud.thought_text() == "\u201cA good stone.\u201d" and hud.message_count() == before, "a thought is apart from the messages")
	hud._process(30.0)
	t.check(hud.thought_text() == "", "and fades away")
	# Pickups: counted from what you carry, never for moving it about.
	var inv := Inventory.create()
	inv["hotbar"][0] = {"item": "stick", "count": 3, "q": -1.0, "state": {}}
	hud.set_inventory(inv)
	t.check(hud._gains.words().is_empty(), "what you start with is not a pickup")
	inv["hotbar"][1] = inv["hotbar"][0]
	inv["hotbar"][0] = null
	hud._gains.count_now()
	t.check(hud._gains.words().is_empty(), "moving it to another slot shows nothing")
	inv["hotbar"][1]["count"] = 5
	hud._gains.count_now()
	inv["hotbar"][1]["count"] = 6
	hud._gains.count_now()
	t.check(hud._gains.words() == PackedStringArray(["+3 %s" % ItemDefs.stack_name(inv["hotbar"][1])]),
		"more of the same adds to its line (%s)" % [hud._gains.words()])
	hud.reset_gains()
	inv["hotbar"][2] = {"item": "stick", "count": 4, "q": -1.0, "state": {}}
	hud.set_inventory(inv)
	t.check(hud._gains.words().size() == 1 and hud._gains.words()[0].begins_with("+3 "), "after a load nothing counts as picked up")
	hud._process(30.0)
	t.check(hud._gains.words().is_empty(), "pickup lines fade away")
	hud.queue_free()


static func _card(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	hud.tip("First.")
	hud.tip("Second.")
	var shown := func() -> PackedStringArray:
		var out := PackedStringArray()
		for e in hud._tips:
			if (e[0] as Label).visible:
				out.append(str(e[2]))
		return out
	t.check(shown.call() == PackedStringArray(["First."]) and hud.tip_count() == 2, "one tip shows and the next waits")
	hud._process(HUD.TIP_S * GameSettings.message_mult() + 0.1)
	t.check(shown.call() == PackedStringArray(["Second."]), "then the waiting one")
	for i in 10:
		hud.tip("Tip %d" % i)
	t.check(hud.tip_count() == 1 + HUD.TIP_QUEUE and shown.call() == PackedStringArray(["Second."]),
		"a long queue drops waiting tips, not the one being read")
	hud.set_hint("Sticks lie under trees.")
	hud._process(0.2)
	var vs: Vector2 = hud._root.get_viewport_rect().size
	t.check(hud._tips_box.position.x + hud._tips_box.size.x >= vs.x - 20.0, "the card is on the right")
	hud.pin_box.show_view({"title": "Stone axe", "lines": ["Knap a head."], "icon": "stick"})
	hud._process(0.2)
	t.check(hud._tips_box.position.y + hud._tips_box.size.y <= hud.pin_box.position.y, "the card keeps above the pinned project")
	var card := StepCard.new(240.0)
	var both := {"title": "Knife", "pics": [{"item": "stick", "label": "Stick"}], "keys": [["E", "Make it"]]}
	card.show_step("1. Make a knife from the flake and a stick.", both, 1, 3, "")
	t.check(not card.all_text().contains("Make a knife from"), "pictures and keys say it, so the sentence is left off")
	card.show_step("1. Make a knife from the flake and a stick.", both, 1, 3, "Look under a tree.")
	t.check(card.all_text().contains("Make a knife from") and card.all_text().contains("Look under a tree."),
		"a stuck player gets the sentence and the extra line")
	card.show_step("2. Sleep until morning.", {"title": "Sleep", "keys": []}, 2, 3, "")
	t.check(card.all_text().contains("Sleep until morning."), "a step with no pictures keeps its sentence")
	card.free()
	hud.queue_free()


static func _meters(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var v := Survival.new_vitals()
	hud.set_vitals(v, 15.0, 15.0, {})
	var m: HudMeters = hud._vitals_panel
	var row := func(k: String) -> Control: return m.rows[k][3] as Control
	t.check(not row.call("Water").visible and (m._pips["Water"] as Control).visible, "a calm meter is its small picture")
	t.check(not (m.rows["Body"][1] as Label).visible, "a calm sign is its picture alone")
	v["water"] = float(v["water"]) - 10.0
	hud.set_vitals(v, 15.0, 15.0, {})
	t.check(row.call("Water").visible and (m.rows["Water"][2] as Label).text.ends_with("%"), "a jump brings the bar back with its number")
	m._until["Water"] = 0
	v["water"] = 5.0
	hud.set_vitals(v, 15.0, 15.0, {})
	m._until["Water"] = 0
	hud.set_vitals(v, 15.0, 15.0, {})
	t.check(row.call("Water").visible, "a meter at a stage stays up")
	hud.queue_free()


static func _refusals(t) -> void:
	var a := GameAuthority.new()
	var got := []
	a.feedback.connect(func(_pid, text): got.append([text, a.refusing]))
	a._fail(1, "Too far away.")
	t.check(got == [["Too far away.", true]] and not a.refusing, "a refusal says it is one while it is sent")
	a.free()
