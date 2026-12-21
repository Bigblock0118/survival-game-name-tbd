extends RefCounted
## Smoke checks for Block's 2026-12-21 answers on the player and HUD:
## question 1062 (one life only: the first death ends a world), question 1112
## (a red mark at the screen edge toward what threw you) and question 1160
## (Shift+E takes one inventory stack off a pile). Kept in its own file; run
## from smoke_test.gd with `t` = the smoke test. Works in its own saves folder
## (SaveSlots.ROOT_META), so the player's worlds are never touched.

const TEST_ROOT := "user://smoke_player_hud_saves"


static func run(t) -> void:
	print("-- one life only, hit direction marks, Shift+E takes a stack")
	_stack_pickup(t)
	_hit_marks(t)
	_one_life(t)
	_one_life_worlds(t)


# --- question 1160: Shift+E ---------------------------------------------------

static func _stack_pickup(t) -> void:
	var a: GameAuthority = t.authority
	var pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	var lim := Inventory.stack_limit("chert")
	t.check(lim > 1, "chert stacks (%d to a stack)" % lim)
	var id: int = a._spawn_item({"item": "chert", "count": lim * 2 + 3}, pos + Vector3(0, 0, 0.5))
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "pickup" and int(r.get("count", 0)) == 1 and a.count_item(1, "chert") == 1,
		"a tap of E still takes one thing off a pile")
	r = a.request_interact(1, {"kind": "entity", "id": id, "stack": true})
	t.check(r.get("action", "") == "pickup" and int(r.get("count", 0)) == lim and a.count_item(1, "chert") == 1 + lim
		and int(t.entities.get_entity(id)["count"]) == lim * 2 + 3 - 1 - lim,
		"Shift+E takes one inventory stack's worth (%d) off the pile (%s)" % [lim, str(r.get("count", -1))])
	r = a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "pickup" and t.entities.get_entity(id).is_empty() and a.count_item(1, "chert") == lim * 2 + 3,
		"hold E still takes the whole pile that is left")
	# A pile smaller than a stack: Shift+E takes what is there.
	var id2: int = a._spawn_item({"item": "chert", "count": 2}, pos + Vector3(0, 0, 0.5))
	r = a.request_interact(1, {"kind": "entity", "id": id2, "stack": true})
	t.check(int(r.get("count", 0)) == 2 and t.entities.get_entity(id2).is_empty(), "Shift+E on a pile under a stack takes it all")
	t._clear_inv()
	t.check(Interactions.take_count({"item": "bone", "count": 9}, {}) == 1
		and Interactions.take_count({"item": "bone", "count": 9}, {"stack": true}) == Inventory.stack_limit("bone"),
		"the take count is 1 unless the target asks for a stack")
	t.check(ReplicaAuthority.FORWARDED.has("request_interact"), "the Shift+E target goes to the host in co-op like any E")


# --- question 1112: hit direction marks -----------------------------------------

static func _hit_marks(t) -> void:
	var c := HitMarks.cfg()
	# A wolf to the north (-z) of the player pushes them south: the mark points north.
	var push := Knockback.push_for(Vector3(0, 5, 0), Vector3(0, 5, -2), 9.0)
	var dir := HitMarks.attacker_dir(push)
	t.check(dir.is_equal_approx(Vector3(0, 0, -1)), "the attacker lies the other way from the push (%s)" % str(dir))
	t.check(HitMarks.attacker_dir(Vector3(0, 2.2, 0)) == Vector3.ZERO and HitMarks.attacker_dir(Knockback.push_for(Vector3(1, 5, 0), Vector3(1, 8, 0), 30.0)) == Vector3.ZERO,
		"a hit with no side to it (from straight above) shows no mark")
	# Facing north (yaw 0, forward is -z), a hit from the north is ahead: up the screen.
	var ahead := HitMarks.screen_dir(Vector3(0, 0, -1), 0.0)
	var behind := HitMarks.screen_dir(Vector3(0, 0, 1), 0.0)
	var right := HitMarks.screen_dir(Vector3(1, 0, 0), 0.0)
	t.check(ahead.is_equal_approx(Vector2(0, -1)) and behind.is_equal_approx(Vector2(0, 1)) and right.is_equal_approx(Vector2(1, 0)),
		"ahead is the top of the screen, behind the bottom, east the right when facing north")
	# Turn to face east (yaw -90 degrees): north is now to the left.
	var left := HitMarks.screen_dir(Vector3(0, 0, -1), -PI * 0.5)
	t.check(left.is_equal_approx(Vector2(-1, 0)), "the mark follows the view as the player turns (%s)" % str(left))
	var hm := HitMarks.new()
	t.check(not hm.visible, "no marks without a hit")
	hm.add_push(push)
	t.check(hm.marks.size() == 1 and hm.visible, "a push shows a mark")
	# A mark from the north, facing north, sits at the top middle of a wide screen; from the west, on the left edge.
	var top := HitMarks.quads(hm.marks, Vector2(2000, 800), 0.0)
	var mid_x := 0.0
	var mid_y := 0.0
	for q in top:
		for pt in (q["pts"] as PackedVector2Array):
			mid_x += pt.x
			mid_y += pt.y
	mid_x /= top.size() * 4.0
	mid_y /= top.size() * 4.0
	t.check(absf(mid_x - 1000.0) < 5.0 and mid_y < 120.0, "a mark from ahead sits at the top middle of the screen (%.0f, %.0f)" % [mid_x, mid_y])
	hm.add_push(Vector3(0.3, 2, 5))   # another hit from about the same side renews it
	t.check(hm.marks.size() == 1, "a second hit from the same side renews the mark, not adds one")
	hm.add_push(Vector3(5, 2, 0))   # from the west
	t.check(hm.marks.size() == 2, "a hit from another side adds its own mark")
	for i in 8:
		hm.add_push(Vector3(cos(i * 0.8), 0, sin(i * 0.8)) * 3.0)
	t.check(hm.marks.size() <= int(c["mark_max"]), "at most %d marks show at once" % int(c["mark_max"]))
	t.check(HitMarks.strength(0.0) == 1.0 and HitMarks.strength(float(c["mark_s"])) == 0.0
		and HitMarks.strength(float(c["mark_s"]) * 0.5) > 0.0 and HitMarks.strength(float(c["mark_s"]) * 0.5) < 1.0,
		"a mark starts full and fades out over %.1f s" % float(c["mark_s"]))
	hm.step(0.3, 0.0)
	var qs := HitMarks.quads(hm.marks, Vector2(1600, 900), 0.0)
	t.check(qs.size() == hm.marks.size() * HitMarks.RINGS, "each mark is drawn in %d slices" % HitMarks.RINGS)
	for i in 20:
		hm.step(0.1, 0.0)
	t.check(hm.marks.is_empty() and not hm.visible, "the marks are gone after their second")
	hm.add_push(push)
	hm.reset()
	t.check(hm.marks.is_empty() and not hm.visible, "a respawn or a load clears the marks")
	hm.free()
	# The authority's own bite sends the push the mark needs.
	var pv: Dictionary = t.authority.vitals(1)
	var keep_h := Survival.health(pv)
	pv["health"] = 100.0
	var ppos: Vector3 = t.authority.players[1]["pos"]
	var pushes: Array = []
	var on_push := func(pid: int, p: Vector3) -> void:
		if pid == 1:
			pushes.append(p)
	t.authority.player_pushed.connect(on_push)
	Animals.bite(t.authority, 1, {"species": "wolf", "pos": ppos + Vector3(0, 0, 1.5)})
	t.authority.player_pushed.disconnect(on_push)
	t.check(pushes.size() == 1 and HitMarks.attacker_dir(pushes[0]).is_equal_approx(Vector3(0, 0, 1)),
		"a wolf's bite from the south gives a mark toward the south (%s)" % str(pushes))
	pv["health"] = keep_h


# --- question 1062: one life only -------------------------------------------------

static func _one_life(t) -> void:
	var a: GameAuthority = t.authority
	var saved_p: Dictionary = a.players[1].duplicate(true)
	var saved_state: Dictionary = a.one_life.duplicate(true)
	var saved_h: float = t.clock.hours
	a.players[1]["inv"] = Inventory.create()
	t.check(not OneLife.is_on(a) and not OneLife.is_over(a) and OneLife.reload_refusal(a) == "", "an ordinary world is not one life")
	PlayerSurvival.die(a, 1, "thirst")
	t.check(not OneLife.is_over(a), "a death in an ordinary world ends nothing")
	OneLife.set_on(a, true)
	t.check(OneLife.is_on(a) and not OneLife.is_over(a) and OneLife.reload_refusal(a) != "", "a one-life world is on, and refuses Load last save")
	a.players[1]["name"] = "Ada"
	PlayerSurvival.die(a, 1, "hypothermia")
	var ended := OneLife.ended(a)
	t.check(OneLife.is_over(a) and ended["cause"] == "hypothermia" and ended["name"] == "Ada" and int(ended["pid"]) == 1,
		"the first death ends a one-life world and records who and how (%s)" % str(ended))
	var hours: float = ended["hours"]
	t.clock.hours += 5.0
	PlayerSurvival.die(a, 1, "thirst")
	t.check(OneLife.ended(a)["cause"] == "hypothermia" and OneLife.ended(a)["hours"] == hours, "only the first death counts")
	# It is kept in the save, and in what a co-op client mirrors.
	var d := a.to_save()
	var keep := a.one_life.duplicate(true)
	a.one_life = {}
	a.from_save(d)
	t.check(a.one_life == keep, "an ended one-life world keeps its end in the save")
	var d2 := a.to_save()
	d2.erase("one_life")
	a.from_save(d2)
	t.check(a.one_life.is_empty() and not OneLife.is_on(a), "a save from before one life loads as an ordinary world")
	a.one_life = keep.duplicate(true)
	var sync := NetSync.new(t.world, t.entities, a, t.clock)
	var part := sync.shared_part("one_life")
	a.one_life = {}
	OneLife.mirror(a, part)
	t.check(OneLife.is_over(a) and NetSync.STATE_EVERY_MS.has("one_life"), "co-op clients get the end of the world from the host's shared state")
	# The words.
	var mine := OneLife.end_texts(OneLife.ended(a).merged({"mine": true}), PlayerSurvival.cause_text("hypothermia"))
	t.check(mine["title"] == "You died" and str(mine["body"]).contains("ended") and str(mine["cause"]).contains("cold"),
		"the screen for the player who died says the world has ended (%s)" % str(mine))
	var theirs := OneLife.end_texts(OneLife.ended(a).merged({"mine": false}), PlayerSurvival.cause_text("hypothermia"))
	t.check(theirs["title"] == "The world has ended" and str(theirs["cause"]).begins_with("Ada died"), "the others are told who died (%s)" % str(theirs["cause"]))
	var ds := DeathScreen.new()
	ds.open({"cause": "hypothermia", "at": Vector3.ZERO, "can_load": true, "one_life_over": OneLife.ended(a).merged({"mine": true})})
	t.check(ds.visible and ds._wake_btn.visible and ds._wake_btn.text == "Look around" and not ds._load_btn.visible and ds._menu_btn.visible and not ds._tip.visible,
		"the end screen offers looking around (question 1391) and the main menu, never Load last save")
	ds.open({"cause": "thirst", "at": Vector3.ZERO, "spawn": Vector3.ZERO, "lived_h": 2.0, "deaths": 1, "can_load": true})
	t.check(ds._wake_btn.visible and ds._load_btn.visible, "an ordinary death still offers Get up and Load last save")
	ds.free()
	t.clock.hours = saved_h
	a.one_life = saved_state
	a.players[1] = saved_p


## Worlds on disk: the setting, the end, and what the start screen can load.
static func _one_life_worlds(t) -> void:
	_wipe(TEST_ROOT)
	Engine.set_meta(SaveSlots.ROOT_META, TEST_ROOT)
	var w := SaveSlots.create("Hard", SaveSlots.DEFAULT_SEED, true)
	var plain := SaveSlots.create("Easy", SaveSlots.DEFAULT_SEED)
	_touch(SaveSlots.save_path(w["id"]))
	_touch(SaveSlots.autosave_path(w["id"]))
	var info := SaveSlots.info(w["id"])
	t.check(bool(w["one_life"]) and not bool(plain["one_life"]) and bool(info["loadable"]) and SaveSlots.describe(info).contains("one life"),
		"a new world remembers it is one life, and says so in the list")
	SaveSlots.note_saved(w["id"], 100.0, 60.0)
	t.check(bool(SaveSlots.info(w["id"])["one_life"]), "saving keeps the one-life setting")
	SaveSlots.mark_ended(w["id"], {"name": "Ada", "cause": "thirst", "hours": 130.0})
	info = SaveSlots.info(w["id"])
	t.check(bool(info["ended"]) and not bool(info["loadable"]) and SaveSlots.latest().get("id", "") != w["id"],
		"a one-life world that ended can't be loaded or continued")
	var line := SaveSlots.describe(info)
	t.check(line.contains("Ended:") and line.contains("Ada died of thirst") and line.contains("can't be played again"),
		"its line says how it ended (%s)" % line.replace("\n", " / "))
	SaveSlots.note_saved(w["id"], 140.0, 5.0)
	t.check(bool(SaveSlots.info(w["id"])["ended"]), "a save made after it ended doesn't undo that")
	SaveSlots.rename(w["id"], "Hardest")
	t.check(bool(SaveSlots.info(w["id"])["ended"]) and bool(SaveSlots.info(w["id"])["one_life"]), "renaming keeps it")
	# The start screen's New game page has the switch and starts the world with it.
	var m := StartMenu.new()
	m.change_scene = false
	t.get_root().add_child(m)
	m.options.persist = false
	m.show_page("new")
	var sw := m._box.find_child("OneLife", true, false) as CheckButton
	t.check(sw != null and not sw.button_pressed, "New game has a One life only switch, off to start with")
	if sw != null:
		sw.button_pressed = true
	m.new_game("Iron", m.one_life_on)
	t.check(bool(m.started.get("one_life", false)) and bool(SaveSlots.info(str(m.started["world"]))["one_life"]),
		"starting a world with the switch on makes a one-life world")
	m.new_game("Soft", false)
	t.check(not bool(m.started.get("one_life", true)), "and with it off an ordinary one")
	m.free()
	SaveSlots.clear_launch()
	_wipe(TEST_ROOT)
	Engine.remove_meta(SaveSlots.ROOT_META)


static func _touch(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_8(0)
	f.close()


static func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_wipe(dir + "/" + sub)
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)
