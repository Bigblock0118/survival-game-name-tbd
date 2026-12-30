extends RefCounted
## Carrying older saves forward (SaveMigrations; Block, 2026-12-28): a save
## loads when every step from its version is there, is refused when one is
## missing, and once a version is promised every later bump needs its step.


static func run(t) -> void:
	print("-- Save migrations: older saves carried forward")
	t.check(SaveMigrations.missing().is_empty(),
		"migrations: every promised save version has its step (missing %s: add it in SaveMigrations.steps)" % str(SaveMigrations.missing()))
	var cur := SaveSystem.VERSION
	t.check(SaveMigrations.loads(cur) and not SaveMigrations.can_migrate(cur) and not SaveMigrations.can_migrate(cur + 1),
		"migrations: this build's saves load as they are, a newer build's don't")
	t.check(not SaveMigrations.loads(cur - 2), "migrations: with no step, an older save is refused as before")
	var order := []
	Engine.set_meta(SaveMigrations.TEST_STEPS, {
		cur - 2: func(d: Dictionary) -> void:
			order.append(int(d["version"]))
			d["added"] = 1,
		cur - 1: func(d: Dictionary) -> void:
			order.append(int(d["version"]))
			d["added"] = int(d["added"]) + 1})
	var data := {"version": cur - 2}
	t.check(SaveMigrations.migrate(data) and int(data["version"]) == cur and int(data["added"]) == 2 and order == [cur - 2, cur - 1],
		"migrations: the steps run in order, one version at a time (%s)" % str(data))
	t.check(not SaveMigrations.can_migrate(cur - 3) and not SaveMigrations.migrate({"version": cur - 3}),
		"migrations: a gap in the chain refuses the save")

	# A real save two versions back loads, and the file as it was is kept.
	Engine.set_meta(SaveMigrations.TEST_STEPS, {cur - 1: func(_d: Dictionary) -> void: pass})
	var a: GameAuthority = t.authority
	var path := "user://test_migrate.sav"
	var view := {"pos": a.players[1]["pos"], "yaw": 0.0, "pitch": 0.0, "flying": false}
	SaveSystem.save_game(path, t.world, t.entities, a, t.clock, view)
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var saved: Dictionary = f.get_var()
	f.close()
	saved["version"] = cur - 1
	f = FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(saved)
	f.close()
	var copy := "%s.v%d" % [path, cur - 1]
	DirAccess.remove_absolute(copy)
	t.check(SaveSystem.peek_player_pos(path) != null, "migrations: the loading screen can read where the player stood")
	var r := SaveSystem.load_game(path, t.world, t.entities, a, t.clock)
	t.check(r["ok"], "migrations: a save one version back loads (%s)" % str(r.get("error", "")))
	t.check(FileAccess.file_exists(copy), "migrations: and a copy of it as it was is kept")
	Engine.remove_meta(SaveMigrations.TEST_STEPS)
	saved["version"] = cur - 2   # no step leads here (a real one may lead from cur - 1)
	f = FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(saved)
	f.close()
	var r2 := SaveSystem.load_game(path, t.world, t.entities, a, t.clock)
	t.check(not r2["ok"] and str(r2["error"]).contains("older build"), "migrations: without the step the same file is refused")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(copy)
