extends RefCounted
## Saves that fail or are damaged cost nothing more (Block, 2026-12-28): the
## older autosaves move along only once the new one is written, a one-life
## world is closed only once its last save worked, and a damaged inventory
## refuses the save before anything changes.

const TEST_ROOT := "user://smoke_save_safety_saves"


static func run(t) -> void:
	print("-- Save safety: failed and damaged saves")
	var had_root := Engine.has_meta(SaveSlots.ROOT_META)
	var root = Engine.get_meta(SaveSlots.ROOT_META) if had_root else null
	_wipe(TEST_ROOT)
	Engine.set_meta(SaveSlots.ROOT_META, TEST_ROOT)
	_autosaves(t)
	_one_life(t)
	_damaged(t)
	_wipe(TEST_ROOT)
	if had_root:
		Engine.set_meta(SaveSlots.ROOT_META, root)
	else:
		Engine.remove_meta(SaveSlots.ROOT_META)


static func _autosaves(t) -> void:
	var a: GameAuthority = t.authority
	var id: String = SaveSlots.create("Autosaves", SaveSlots.DEFAULT_SEED)["id"]
	var path := SaveSlots.autosave_path(id)
	var second := SaveSlots.autosave_n_path(id, 2)
	var view := {"pos": a.players[1]["pos"], "yaw": 0.0, "pitch": 0.0, "flying": false}
	var shift := SaveSlots.rotate_autosaves.bind(id)
	var r := SaveSystem.save_game(path, t.world, t.entities, a, t.clock, view, true, shift)
	t.check(r["ok"] and FileAccess.file_exists(path) and not FileAccess.file_exists(second),
		"autosave: the first is written, with nothing to move along")
	var first := FileAccess.get_md5(path)
	DirAccess.make_dir_absolute(path + ".tmp")   # nothing can be written there
	r = SaveSystem.save_game(path, t.world, t.entities, a, t.clock, view, true, shift)
	t.check(not r["ok"] and FileAccess.get_md5(path) == first and not FileAccess.file_exists(second),
		"autosave: one that can't be written moves no older autosave")
	DirAccess.remove_absolute(path + ".tmp")
	r = SaveSystem.save_game(path, t.world, t.entities, a, t.clock, view, true, shift)
	t.check(r["ok"] and FileAccess.file_exists(path) and FileAccess.get_md5(second) == first,
		"autosave: once written, the one before it moves to autosave_2")


static func _one_life(t) -> void:
	var a: GameAuthority = t.authority
	var was: Dictionary = a.one_life.duplicate(true)
	var id: String = SaveSlots.create("One life", SaveSlots.DEFAULT_SEED, true)["id"]
	a.one_life = {"on": true, "ended": {"cause": "thirst", "name": "Ada", "hours": 30.0}}
	var tries := [0]
	var fails := func() -> bool:
		tries[0] += 1
		return false
	var works := func() -> bool:
		tries[0] += 1
		return true
	t.check(not OneLife.close_world(a, id, fails) and not bool(SaveSlots.info(id)["ended"]),
		"one life: a last save that fails leaves the world's folder open")
	t.check(OneLife.close_world(a, id, works) and bool(SaveSlots.info(id)["ended"]) and tries[0] == 2,
		"one life: the next try that works closes it")
	t.check(OneLife.close_world(a, id, fails) and tries[0] == 2, "one life: and a closed world is not saved again")
	a.one_life = was


static func _damaged(t) -> void:
	var a: GameAuthority = t.authority
	var data: Dictionary = SaveSystem.snapshot(t.world, t.entities, a, t.clock).duplicate(true)
	t.check(SaveCheck.refusal(data) == "", "damaged save: a whole one passes (%s)" % SaveCheck.refusal(data))
	for bad in [["offhand", []], ["map", []], ["back", []], ["offhand", [7]], ["hotbar", "gone"], ["worn", [{}]]]:
		var d: Dictionary = data.duplicate(true)
		d["authority"]["players"][1]["inv"][bad[0]] = bad[1]
		t.check(SaveCheck.refusal(d) == SaveCheck.DAMAGED, "damaged save: %s as %s is refused" % [bad[0], str(bad[1])])
	var older: Dictionary = data.duplicate(true)
	older["authority"]["players"][1]["inv"].erase("offhand")
	older["authority"]["players"][1]["inv"].erase("map")
	t.check(SaveCheck.refusal(older) == "", "damaged save: an inventory with no off-hand or map slot at all still loads")
	var inv := {"hotbar": [], "offhand": []}
	Inventory.ensure_areas(inv)
	t.check(inv["map"] == [null], "damaged save: filling in the slots reads an empty off-hand without failing")


static func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_wipe("%s/%s" % [dir, sub])
		d.remove(sub)
	DirAccess.remove_absolute(dir)
