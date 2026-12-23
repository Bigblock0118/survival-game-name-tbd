extends RefCounted
## Smoke checks for the repository review fixes (2026-12-18): game trails
## laid without marking chunks as changed by a player and laid again when a
## column is filled from the generator, a faster surface scan, trails and the
## curing pass spread over frames, cold empty fire pits skipped, saves swapped
## in whole, and co-op animal updates kept under the packet limit. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- Review fixes: trails, curing pass, fire pits, saves, co-op packets")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var p: Vector3 = a.players[1]["pos"]

	# The surface scan skips empty chunks but finds the same block.
	var same := true
	for i in 64:
		var x := floori(p.x) - 40 + (i % 8) * 11
		var z := floori(p.z) - 40 + (i / 8) * 11
		var slow := 0
		for y in range(w.size_blocks.y - 1, -1, -1):
			var m := w.get_block(x, y, z)
			if m == VoxelDefs.SUBDIV or VoxelDefs.solid(m):
				slow = y
				break
		if w.surface_block_y(x, z) != slow:
			same = false
	t.check(same, "the faster surface scan finds the same top block as reading every block")

	# Game trails: laid on fresh cells without marking chunks as player-changed.
	# A fresh trail state, laid around a spot far from the other tests' sites.
	var kept_trails: Dictionary = a.trails
	a.trails = Trails.new_state()
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = Vector3(800.5, w.gen_height(800, 800) + 1.0, 800.5)
	var mod_before := {}
	for k in w.chunks:
		mod_before[k] = (w.chunks[k] as ChunkData).modified
	var laid := Trails.seed_game_trails(a, ActiveArea.cells(a))
	var newly_modified := 0
	for k in w.chunks:
		if (w.chunks[k] as ChunkData).modified and not bool(mod_before.get(k, false)):
			newly_modified += 1
	t.check(laid > 0 and newly_modified == 0, "laying game trails marks no chunk as changed by a player (%d trails, %d chunks marked)" % [laid, newly_modified])
	# A column with a laid trail, in a chunk nobody changed: dropped and filled
	# again from the generator, it gets its trail back.
	var bare := Trails.stage_at("bare")
	var col := Vector2i(-1, -1)
	var spot := Vector2i.ZERO
	var why := {"low": 0, "touched": 0, "not_trail": 0}
	for k in a.trails["wear"]:
		if Trails.wear_at(a, k) < bare:
			why["low"] += 1
			continue
		var y := w.surface_block_y(k.x, k.y)
		var cc := Vector2i(k.x >> 4, k.y >> 4)
		var touched := false
		for cy in w.size_chunks.y:
			if w.chunk_at(Vector3i(cc.x, cy, cc.y)).modified:
				touched = true
		if touched:
			why["touched"] += 1
		elif w.ground_block(k.x, y, k.y) != Trails.trail_earth():
			why["not_trail"] += 1
		else:
			col = cc
			spot = k
			break
	var all_mod := 0
	for k in w.chunks:
		if (w.chunks[k] as ChunkData).modified:
			all_mod += 1
	t.check(col != Vector2i(-1, -1), "a laid trail lies in a chunk column nobody changed (%d trail columns, %s, %d chunks edited)" % [(a.trails["wear"] as Dictionary).size(), str(why), all_mod])
	if col != Vector2i(-1, -1):
		w._reset_column(col)
		var y2 := w.surface_block_y(spot.x, spot.y)
		t.check(w.ground_block(spot.x, y2, spot.y) == Trails.trail_earth() and not w.chunk_at(Vector3i(col.x, y2 >> 4, col.y)).modified,
			"filled again from the generator, the column gets its worn trail back, still unchanged")
	# Grass creeping back over a faded trail doesn't mark the chunk either.
	if col != Vector2i(-1, -1):
		var y3 := w.surface_block_y(spot.x, spot.y)
		a.trails["wear"].erase(spot)
		var kept_bare: Dictionary = a.grass["bare"]
		a.grass["bare"] = {spot: a.clock.hours}
		var c3 := w.chunk_at(Vector3i(col.x, y3 >> 4, col.y))
		var turned := 0
		for i in 200:
			turned += PlantSpread.creep_grass(a, 24.0)
			a.clock.hours += 1.0
			if w.ground_block(spot.x, y3, spot.y) == VoxelDefs.GRASS:
				break
		a.grass["bare"] = kept_bare
		t.check(w.ground_block(spot.x, y3, spot.y) == VoxelDefs.GRASS and not c3.modified,
			"grass creeping back over a faded trail leaves the chunk unchanged (%d turned)" % turned)
	a.trails = kept_trails
	# Spread over frames: one new cell a call.
	var done: Dictionary = a.trails["seeded_cells"]
	var n0 := done.size()
	a.players[1]["pos"] = saved_pos + Vector3(1500, 0, 0)
	Trails.seed_some(a, 1)
	var n1 := done.size()
	t.check(n1 == n0 + 1, "trails are laid on at most one new cell a frame (%d -> %d)" % [n0, n1])

	# The curing pass, spread: cells owe the pass's hours until stepped.
	a.players[1]["pos"] = saved_pos
	a.cure_now()
	a.clock.hours += 0.5
	a._cure_pass(true)
	var owed := 0
	for c in ActiveArea.cells(a):
		if a.cure_total - float(a.cell_cured.get(c, a.cure_total)) > 0.0:
			owed += 1
	var stepped := Gathering.cure_some(a, 2)
	t.check(owed > 2 and stepped == 2, "a spread curing pass steps a few cells a frame (%d owed, %d stepped)" % [owed, stepped])
	while Gathering.cure_some(a, 3) > 0:
		pass
	var left := 0
	for c in ActiveArea.cells(a):
		if a.cure_total - float(a.cell_cured.get(c, a.cure_total)) > 0.0:
			left += 1
	t.check(left == 0, "every cell catches up on the hours it was owed")
	# A dropped item still cures through the spread pass.
	var stalks := Quality.make_stack("nettle_stalks", 1)
	stalks["type"] = "item"
	stalks["pos"] = saved_pos + Vector3(2, 0, 2)
	var fid := a.entities.add(stalks)
	var cond0 := _cond(a.entities.get_entity(fid))
	a.clock.hours += 30.0
	a._cure_pass(true)
	while Gathering.cure_some(a, 3) > 0:
		pass
	var cond1 := _cond(a.entities.get_entity(fid))
	t.check(cond0 != cond1, "nettle stalks left on the ground still ret through the spread pass (%s -> %s)" % [cond0, cond1])
	a.entities.remove(fid)

	# Cold, empty fire pits are not stepped.
	var pit := Fires.make_fire(Vector3.ZERO)
	pit["id"] = 1
	pit["ash"] = 0.6
	t.check(Fires.idle(pit), "a cold, empty fire pit with ash is idle")
	var busy := pit.duplicate(true)
	busy["stones"] = [{}]
	var lit := pit.duplicate(true)
	lit["stage"] = "embers"
	var laid_pit := pit.duplicate(true)
	laid_pit["lay"] = [{"item": "stick"}]
	t.check(not Fires.idle(busy) and not Fires.idle(lit) and not Fires.idle(laid_pit),
		"a pit with stones, embers or wood laid in it is still stepped")

	# Saves are written beside the old one and swapped in whole.
	var old_root = Engine.get_meta(SaveSlots.ROOT_META) if Engine.has_meta(SaveSlots.ROOT_META) else null
	Engine.set_meta(SaveSlots.ROOT_META, "user://smoke_review_saves")
	var slot := SaveSlots.create("Interrupted save", w.world_seed)
	var slot_id: String = slot["id"]
	var path := SaveSlots.save_path(slot_id)
	var r1 := SaveSystem.save_game(path, w, a.entities, a, a.clock, {"pos": saved_pos})
	var r2 := SaveSystem.save_game(path, w, a.entities, a, a.clock, {"pos": saved_pos})
	t.check(r1.get("ok", false) and r2.get("ok", false) and FileAccess.file_exists(path)
		and not FileAccess.file_exists(path + ".tmp") and not FileAccess.file_exists(path + ".bak"),
		"saving twice leaves only the save, no temp or backup file")
	DirAccess.rename_absolute(path, path + ".bak")
	var selected := SaveSlots.newest_save(slot_id)
	t.check(selected == path and bool(SaveSlots.info(slot_id)["loadable"]), "the world menu finds the real backup left by the interrupted swap")
	var lr := SaveSystem.load_game(selected, w, a.entities, a, a.clock)
	t.check(lr.get("ok", false) and lr.get("player_view", {}).get("pos") == saved_pos,
		"a save cut off while swapping loads its saved view from the menu-selected backup (%s)" % lr.get("error", ""))
	SaveSlots.delete(slot_id)
	if old_root != null:
		Engine.set_meta(SaveSlots.ROOT_META, old_root)
	else:
		Engine.remove_meta(SaveSlots.ROOT_META)

	# Co-op: animal updates are packed, near the player and under the MTU.
	var ids: Array[int] = []
	for i in 100:
		ids.append(a.entities.add({"type": "animal", "species": "hare", "pos": saved_pos + Vector3(i % 10, 0, i / 10), "yaw": 0.5, "state": "wander"}))
	var far_id := a.entities.add({"type": "animal", "species": "hare", "pos": saved_pos + Vector3(3000, 0, 0), "yaw": 0.0, "state": "wander"})
	var sync := NetSync.new(w, a.entities, a, a.clock)
	sync.note_animals()
	var packets := sync.fast(1)
	var biggest := 0
	var sent := 0
	var has_far := false
	for d in packets:
		biggest = maxi(biggest, var_to_bytes(d).size())
		var pid_ids: PackedInt64Array = d.get("a_id", PackedInt64Array())
		sent += pid_ids.size()
		if pid_ids.has(far_id):
			has_far = true
	t.check(biggest < 1392 and sent == 100 and not has_far,
		"co-op animal updates: %d near animals in %d packets, the biggest %d bytes (MTU 1392), far ones left out" % [sent, packets.size(), biggest])
	a.entities.get_entity(ids[0])["state"] = "flee"
	sync.note_animals()
	t.check(sync._dirty.has(ids[0]) and not sync._dirty.has(ids[1]), "an animal whose state changed is sent whole, reliably")
	for id in ids:
		a.entities.remove(id)
	a.entities.remove(far_id)
	a.players[1]["pos"] = saved_pos


static func _cond(e: Dictionary) -> String:
	var parts: Array = e.get("state", {}).get("parts", [])
	return "" if parts.is_empty() else str(parts[0].get("condition", ""))
