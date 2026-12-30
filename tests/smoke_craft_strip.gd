extends RefCounted
## Smoke checks for the craft key strip (Block, 2026-12-28;
## docs/design/craft-key-strip.md): a piece's keys show in the strip above the
## item boxes and not in the crosshair box, the join cue lives there too, and a
## key that changes flashes. A found step (tests/step_finder.gd).


static func run(t) -> void:
	print("-- Craft key strip")
	_split(t)
	_hud(t)
	_piece_rows(t)
	_flash(t)


static func _split(t) -> void:
	var rows := [["Hold E", "Pick it up", true], CraftKeys.row("R", "Craft another stake", true)]
	var s := CraftKeys.split(rows)
	t.check(s[0].size() == 1 and s[0][0][0] == "R" and s[1].size() == 1 and s[1][0][0] == "Hold E",
		"craft keys are told apart from the box's other rows (%s)" % [s])
	CraftKeys.tag(rows)
	t.check(rows.all(func(r: Array) -> bool: return r.size() == 4), "marking a piece's rows marks each once")


static func _hud(t) -> void:
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var acts := CraftKeys.tag([["Hold LMB", "Grind", true], ["E", "What to make", true]])
	hud.set_target("Stone axe head", "step 1 of 2", acts + [["Hold RMB", "Eat", true]])
	t.check(hud.craft_keys() == [["Hold LMB", true], ["E", true]], "the piece's keys show in the strip (%s)" % [hud.craft_keys()])
	t.check(hud._actions.get_child_count() == 1 and hud._actions.get_child(0).get_child_count() == 1,
		"and the box keeps only the rest")
	t.check(hud.set_craft_progress(0.5, "Hold LMB"), "work fills the bar under its key")
	t.check(not hud.set_craft_progress(0.5, "Hold R"), "a key the strip hasn't got takes no bar")
	hud.craft_box = true
	hud._process(0.3)
	t.check(hud._target_box.position.y + hud._target_box.size.y <= hud._strip.position.y,
		"the piece's box sits above the strip (%s over %s)" % [hud._target_box.position, hud._strip.position])
	t.check(hud._strip.position.y + hud._strip.size.y <= hud._hotbar_plate.position.y,
		"and the strip above the item boxes")
	hud.set_target("Oak tree", "Standing", [["E", "Strip bark", true]])
	t.check(hud.craft_keys().is_empty(), "nothing to craft, no strip")
	hud.set_join_cue("Join with haft")
	t.check(hud.craft_keys().is_empty(), "with a box up the cue is the box's own row, not the idle one")
	hud.set_target("", "", [])
	t.check(hud.craft_keys() == [["Hold R", true]], "with no box the join cue shows in the strip (%s)" % [hud.craft_keys()])
	hud.set_join_cue("")
	t.check(hud.craft_keys().is_empty(), "and goes with the cue")
	hud.set_target("Stone axe head", "", acts)
	hud.set_play_parts_visible(false)
	t.check(hud.craft_keys().is_empty(), "a player out of a one-life world sees no strip")
	# A narrow window wraps the keys onto more lines.
	var long := CraftKeys.tag([["LMB", "Strike this cell (0.9 s)", true], ["RMB", "Move outline", true],
		["R", "Turn", true], ["Shift+R", "Mirror", true], ["E", "Change", true], ["G", "Guide", true]])
	hud.set_target("Hand axe", "", long)
	hud._strip.set_max_width(440.0)
	t.check(hud._strip._lines.get_child_count() > 1 and hud.craft_keys().size() == 6,
		"a narrow strip wraps and keeps every key (%d lines)" % hud._strip._lines.get_child_count())
	t.check(CraftKeyStrip.width_for(Vector2(1920, 1080), 230.0, 274.0) == CraftKeyStrip.MAX_W
		and CraftKeyStrip.width_for(Vector2(1280, 720), 230.0, 274.0) < 800.0,
		"the strip keeps clear of the date box and the tip card")
	hud.queue_free()


## Every row at a knapped piece is a craft key, mirroring one of its own.
static func _piece_rows(t) -> void:
	var a: GameAuthority = t.authority
	var wp := Crafting.make_workpiece(Quality.make_stack("chert_nodule"), Vector3.ZERO, "ground")
	Crafting.choose(wp, "hand_axe")
	var box := CraftInWorld.pattern_target(a, 1, wp, -1)
	var keys: Array = box[2].map(func(r: Array) -> String: return str(r[0]))
	t.check(keys == ["LMB", "RMB", "R", "Shift+R", "E", "G"], "knapping's keys, turn and mirror apart (%s)" % [keys])
	var mirror: Array = box[2][3]
	t.check(CraftKeys.is_craft(mirror) and bool(mirror[3].get("no_pad", false)), "mirror stays off a gamepad for now")


static func _flash(t) -> void:
	var was := [{"key": "LMB", "ok": true}, {"key": "RMB", "ok": true}, {"key": "R", "ok": true}]
	t.check(CraftKeyStrip.changed_keys(was, [["LMB", "", true]]) == ["LMB"],
		"when move and turn leave after the first strike, strike flashes")
	var lay := [{"key": "LMB", "ok": true}, {"key": "RMB", "ok": false}]
	t.check(CraftKeyStrip.changed_keys(lay, [["LMB", "", false], ["RMB", "", true]]) == ["RMB"],
		"a coil laid, smoothing lights up and flashes")
	var aim := [{"key": "LMB", "ok": false}, {"key": "E", "ok": true}]
	t.check(CraftKeyStrip.changed_keys(aim, [["LMB", "", true], ["E", "", true]]) == [],
		"a key that only lights with the aim doesn't flash")
