extends RefCounted
## Tips hidden with H are saved with each world, per player (HiddenHints;
## Block, question 136).


static func run(t) -> void:
	print("-- Hidden hints: saved with the world, per player")
	_every_line_can_be_hidden(t)
	_requests(t)
	_view(t)
	_save_and_load(t)
	_co_op(t)


## Every id ProgressHints shows is one the authority accepts.
static func _every_line_can_be_hidden(t) -> void:
	var src := (load("res://scripts/ui/progress_hints.gd") as GDScript).source_code
	var re := RegEx.create_from_string("(?:return |id = )\\[\"([a-z_]+)\", ")
	var ids := {}
	for m in re.search_all(src):
		var id := m.get_string(1)
		if not id.begins_with("hafted") and not id.begins_with("shelter"):   # the journal's lines
			ids[id] = true
	var unknown: Array = ids.keys().filter(func(id: String) -> bool: return not HiddenHints.known(id))
	t.check(ids.size() >= HiddenHints.IDS.size() and unknown.is_empty(),
		"hidden hints: every line in the tips box can be hidden (%d found, unknown %s)" % [ids.size(), str(unknown)])
	var tip := FirstTips.PREFIX + str(GameData.tips().keys()[0])
	t.check(HiddenHints.known(tip) and not HiddenHints.known("tip:no_such") and not HiddenHints.known("shelter")
		and not HiddenHints.known(""), "hidden hints: a first-time tip too, and nothing else")


static func _requests(t) -> void:
	var a := GameAuthority.new()
	a.add_player(1, Vector3.ZERO)
	a.add_player(2, Vector3.ZERO)
	t.check(a.request_hide_hint(1, "fish_keep")["ok"] and HiddenHints.of(a, 1).has("fish_keep"),
		"hidden hints: H is kept in the player's record")
	t.check(HiddenHints.of(a, 2).is_empty(), "hidden hints: another player in the world still sees it")
	t.check(not a.request_hide_hint(1, "nonsense")["ok"] and not a.request_hide_hint(9, "fish_keep")["ok"]
		and HiddenHints.of(a, 1).size() == 1, "hidden hints: an unknown id or player is refused")
	a.request_hide_hint(2, "night_load")
	t.check(a.request_show_hints(1)["ok"] and HiddenHints.of(a, 1).is_empty() and HiddenHints.of(a, 2).has("night_load"),
		"hidden hints: turning tips on again shows that player's own hidden ones")
	var fresh := GameAuthority.new()
	fresh.add_player(1, Vector3.ZERO)
	t.check(HiddenHints.of(fresh, 1).is_empty(), "hidden hints: a new world starts with none hidden")
	a.free()
	fresh.free()
	t.check(ReplicaAuthority.FORWARDED.get("request_hide_hint") == [TYPE_STRING] and ReplicaAuthority.FORWARDED.get("request_show_hints") == [],
		"hidden hints: a joined player asks the host")


## The tips box reads the player's list, and H closes the line at once.
static func _view(t) -> void:
	var f := {"have": {"fish_raw": 1, "hafted_stone_axe": 1, "billet": 1}, "held": "", "aim": "",
		"pos": Vector3(108, 40, 128), "fire": true, "sheltered": false, "hour": 12.0}
	var h := ProgressHints.new(false)
	t.check(str(h.hint(f).get("id", "")) == "fish_keep", "hidden hints: the fish line shows")
	var saved := f.duplicate()
	saved["hidden"] = {"fish_keep": true}
	t.check(str(h.hint(saved).get("id", "")) != "fish_keep", "hidden hints: not when the world says it was hidden")
	t.check(str(h.hint(f).get("id", "")) == "fish_keep", "hidden hints: and the next world shows it again")
	h.dismiss("fish_keep")
	t.check(str(h.hint(f).get("id", "")) != "fish_keep", "hidden hints: H closes it before the record arrives")
	h.forget()
	t.check(str(h.hint(f).get("id", "")) == "fish_keep", "hidden hints: a load goes by the loaded record only")
	var tips := FirstTips.new()
	tips.current = "seen"
	tips.dismissed("tip:seen")
	t.check(tips.current == "" and not tips.met.has("seen"),
		"hidden hints: H on a tip just up closes it without marking it met in every world")


static func _save_and_load(t) -> void:
	var a: GameAuthority = t.authority
	var path := "user://test_hidden_hints.sav"
	var view := {"pos": a.players[1]["pos"], "yaw": 0.0, "pitch": 0.0, "flying": false}
	a.request_show_hints(1)
	SaveSystem.save_game(path, t.world, t.entities, a, t.clock, view)
	a.request_hide_hint(1, "pelt_scrape")
	var r := SaveSystem.load_game(path, t.world, t.entities, a, t.clock)
	t.check(r["ok"] and HiddenHints.of(a, 1).is_empty(), "hidden hints: a save without the list loads with nothing hidden")
	a.request_hide_hint(1, "pelt_scrape")
	SaveSystem.save_game(path, t.world, t.entities, a, t.clock, view)
	a.request_show_hints(1)
	r = SaveSystem.load_game(path, t.world, t.entities, a, t.clock)
	t.check(r["ok"] and HiddenHints.of(a, 1).has("pelt_scrape"), "hidden hints: saved with the world and loaded back")
	t.check((ProgressHints.facts(a, 1, {}, {}).get("hidden", {}) as Dictionary).has("pelt_scrape"),
		"hidden hints: the facts carry them to the tips box")
	a.request_show_hints(1)
	DirAccess.remove_absolute(path)


## A guest keeps theirs through leaving and coming back, and the change
## reaches their screen in the player changes the host sends.
static func _co_op(t) -> void:
	var a := GameAuthority.new()
	a.add_player(1, Vector3.ZERO)
	var pid := NetSync.join_player(a, "Ada", Vector3.ZERO)
	var mirror: Dictionary = (a.players[pid] as Dictionary).duplicate(true)
	a.request_hide_hint(pid, "night_sleep")
	StateDelta.patch(mirror, StateDelta.diff(mirror, a.players[pid], 3))
	t.check((mirror.get(HiddenHints.KEY, {}) as Dictionary).has("night_sleep"), "hidden hints: the guest's copy gets the change")
	a.request_show_hints(pid)
	StateDelta.patch(mirror, StateDelta.diff(mirror, a.players[pid], 3))
	t.check(not mirror.has(HiddenHints.KEY), "hidden hints: and the reset")
	a.request_hide_hint(pid, "night_sleep")
	a.away[pid] = a.players[pid]
	a.players.erase(pid)
	t.check(NetSync.join_player(a, "Ada", Vector3.ZERO) == pid and HiddenHints.of(a, pid).has("night_sleep")
		and HiddenHints.of(a, 1).is_empty(), "hidden hints: a guest who comes back has their own list")
	a.free()
