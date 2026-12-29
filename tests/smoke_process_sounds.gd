extends RefCounted
## Every hand job that works a material is heard (ProcessSounds; Block,
## 2026-12-28: "yes all processing sounds").


static func run(t) -> void:
	_sounds_exist(t)
	_actions_are_real(t)
	_moves(t)
	_heard_from_results(t)


static func _sounds_exist(t) -> void:
	var all: Array = ProcessSounds.ACTIONS.values() + ProcessSounds.PLAIN.values() + [ProcessSounds.DRILL]
	for by: Dictionary in ProcessSounds.MOVES.values():
		t.check(by.has(""), "every move has a sound for any other material")
		all += by.values()
	var missing := PackedStringArray()
	for p: Array in all:
		var name := str(p[0])
		for take in maxi(1, int(MaterialSounds.SOUNDS.get(name, 0))):
			if not MaterialSounds.has(name) or not ResourceLoader.exists(MaterialSounds.path(name, take)):
				missing.append(name)
	t.check(missing.is_empty(), "every hand job's sound is recorded (missing: %s)" % ", ".join(missing))
	for move: String in HandMoves.MOVES:
		t.check(ProcessSounds.MOVES.has(move), "the %s move has a sound" % move)


## A name in the table that no result carries would be a sound nobody hears.
static func _actions_are_real(t) -> void:
	var code := ""
	for f in DirAccess.get_files_at("res://scripts/gameplay"):
		if f.ends_with(".gd"):
			code += FileAccess.get_file_as_string("res://scripts/gameplay/" + f)
	var unknown := PackedStringArray()
	for a: String in ProcessSounds.ACTIONS:
		if not code.contains('"%s"' % a):
			unknown.append(a)
	t.check(unknown.is_empty(), "every hand job named is one the game answers with (unknown: %s)" % ", ".join(unknown))


static func _name(res: Dictionary, axe := false) -> String:
	var p := ProcessSounds.pick(res, axe)
	return "" if p.is_empty() else str(p[0])


static func _moves(t) -> void:
	var craft := func(move: String, of: String) -> Dictionary:
		return {"ok": true, "action": "craft", "move": move, "of": of}
	t.check(_name(craft.call("strike", "metal")) == "ring", "a hammer on copper rings")
	t.check(_name(craft.call("strike", "stone")) == "chip", "a chisel on stone chips")
	t.check(_name(craft.call("cut", "hide")) == "slice", "a blade through hide slices")
	t.check(_name(craft.call("cut", "wood")) == "carve", "a blade on wood carves")
	t.check(_name(craft.call("cut", "wood"), true) == "chop", "an axe on wood chops")
	t.check(_name(craft.call("rub", "stone")) == "grind", "rubbing stone grinds")
	t.check(_name({"ok": true, "action": "craft", "of": "fibre"}) == "rustle", "a counted stroke with no move is heard")
	t.check(_name({"ok": true, "action": "butcher"}) == "slice", "butchering is heard")
	t.check(_name({"ok": true, "action": "dig_plant"}) == "dig", "digging up a plant is heard")
	t.check(_name({"ok": true, "action": "pour", "output": "x"}) == "sizzle", "molten metal poured sizzles")
	t.check(_name({"ok": true, "action": "draw"}) == "", "drawing a tool from the belt pours nothing")
	t.check(_name({"ok": false, "action": "butcher"}) == "", "a refused job is silent")
	t.check(_name({"ok": true, "pending": true, "action": "butcher"}) == "", "a client waits for the host's answer")
	t.check(ProcessSounds.material_of({"src": {"item": "stick"}}) == "wood", "a stick is wood")
	t.check(ProcessSounds.material_of({"src": {"item": "x", "state": {"parts": [{"material": "wolf_hide"}]}}}) == "hide", "a hide piece is hide")


## The names of the sounds `fb` started while `say` ran.
static func _heard(fb: ActionFeedback, say: Callable) -> Array:
	var from := fb._next_player
	say.call()
	var out: Array = []
	for i in range(from, from + posmod(fb._next_player - from, fb._players.size())):
		var p: AudioStreamPlayer3D = fb._players[i % fb._players.size()]
		out.append(p.stream.resource_path.get_file().get_basename().rstrip("0123456789").trim_suffix("_"))
	return out


static func _heard_from_results(t) -> void:
	var camera := Camera3D.new()
	t.root.add_child(camera)
	var fb := ActionFeedback.new()
	camera.add_child(fb)
	fb.setup(camera)
	var at := {"position": Vector3.ZERO}
	var butcher := {"ok": true, "action": "butcher"}
	t.check(_heard(fb, func() -> void: fb.effects(butcher, at)) == ["slice"], "a butchering blow is heard as it lands")
	var ham := {"ok": true, "action": "craft", "move": "strike", "of": "metal"}
	t.check(_heard(fb, func() -> void: fb.effects(ham, at)) == ["ring"], "a hammer stroke on a piece is heard")
	var till := {"ok": true, "action": "till"}
	t.check(_heard(fb, func() -> void: ProcessSounds.acted(fb, till, Vector3.ZERO)) == ["dig"], "a right click job is heard")
	t.check(_heard(fb, func() -> void: ProcessSounds.acted(fb, ham, Vector3.ZERO)).is_empty(), "work on a piece is not heard twice")
	camera.queue_free()
