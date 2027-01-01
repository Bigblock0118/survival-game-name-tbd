class_name SaveSystem
extends RefCounted
## Saves are the authoritative state: world seed + edited chunks + entities +
## authority state (players, workpieces) + clock. A co-op host would persist
## exactly this, and a joining player would receive the same data.

## The save format's version: a save written at another version is refused.
## Bump it by one when the save format or what the seed generates changes. Hold
## no numbers for a branch: write main's next number in the last merge of main
## before the pull request is marked ready, and say why in the branch's report
## file, not here (Block, question 4600). Why each version up to 85 was bumped
## is in docs/design/save-versions.md. Keep the line below a bare number: two
## branches that both write the next number then merge without a conflict, and
## CI checks that a bump is exactly one above main's (save_version.py).
const VERSION := 125
const QUICKSAVE := "user://saves/quicksave.sav"
const AUTOSAVE := "user://saves/autosave.sav"


## `quick` (the autosave): compare only the generated entities where
## anything can have changed (GeneratedEntities.to_save). `before_swap` runs
## once the new save is written whole and before it takes `path`: the autosave
## moves the older ones along there, so a save that fails moves nothing.
static func save_game(path: String, world: VoxelWorld, entities: EntityManager,
		authority: GameAuthority, clock: GameClock, player_view: Dictionary, quick := false,
		before_swap := Callable()) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var data := snapshot(world, entities, authority, clock, quick)
	data["player_view"] = player_view
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	# Written beside the save and swapped in only once complete, so a crash
	# or power cut while saving leaves the last good save (or its backup).
	var tmp := path + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {"ok": false, "error": "Could not write %s" % path}
	f.store_var(data)
	var err := f.get_error()
	f.close()
	if err != OK or not SaveCheck.written_whole(tmp):   # a compressed file is only written as it closes
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "error": "Could not write %s" % path}
	if before_swap.is_valid():
		before_swap.call()
	var bak := path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(path, bak)
	if DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(bak):
			DirAccess.rename_absolute(bak, path)
		return {"ok": false, "error": "Could not write %s" % path}
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	var size := 0
	var rf := FileAccess.open(path, FileAccess.READ)
	if rf != null:
		size = rf.get_length()
		rf.close()
	return {"ok": true, "ms": (Time.get_ticks_usec() - t0) / 1000.0, "bytes": size, "chunks": (data["chunks"] as Dictionary).size()}


## Everything a save holds except the local camera: the co-op host sends this
## to a joining player (NetSession), and save_game writes it to disk.
static func snapshot(world: VoxelWorld, entities: EntityManager, authority: GameAuthority,
		clock: GameClock, quick := false) -> Dictionary:
	if authority != null:
		FireSpread.finish(authority)   # a minute's spread still rolling over frames is saved done
	var chunks := {}
	for c in world.chunks.values():
		if c.modified:
			chunks[c.coord] = c.to_save()
	# Changed chunks a load kept aside for land not made yet (`apply_snapshot`):
	# still the save's, as they were read.
	for cd in world.net_late:
		if not chunks.has(cd):
			chunks[cd] = world.net_late[cd]
	return {
		"version": VERSION,
		"seed": world.world_seed,
		"span": [world.min_chunks.x, world.min_chunks.z, world.size_chunks.x, world.size_chunks.z],
		"hours": clock.hours,
		"season_days": SeasonLength.current(),
		"chunks": chunks,
		"entities": GeneratedEntities.to_save(world, entities, authority if quick else null),
		"authority": authority.to_save(),
		"mods": Mods.for_save(),   # the mods it was made with (Block, question 82603)
	}


## Is the save's chunk `cc` kept for later (`apply_snapshot`) rather than
## written now: its column isn't filled, and on a co-op client or a host
## whose region there isn't made yet.
static func _late(world: VoxelWorld, cc: Vector3i, mirror: bool) -> bool:
	var col := Vector2i(cc.x, cc.z)
	if world.filled.has(col):
		return false
	return mirror or not world.region_ready(col)


## The file the loader can open for a save slot.
## If the swap was cut off between renames, the last good file is its backup.
static func recoverable_path(path: String) -> String:
	if FileAccess.file_exists(path):
		return path
	if FileAccess.file_exists(path + ".bak"):
		return path + ".bak"
	return ""


static func load_game(path: String, world: VoxelWorld, entities: EntityManager,
		authority: GameAuthority, clock: GameClock) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var actual := recoverable_path(path)
	if actual == "":
		return {"ok": false, "error": "No save at %s" % path}
	path = actual
	var data = _take_peeked(path)
	if data == null:
		var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if f == null:
			return {"ok": false, "error": "Could not read %s" % path}
		data = f.get_var()
		f.close()
	# An earlier version with a way forward is brought up to date before it is
	# checked, and the file as it was is kept (SaveMigrations).
	var was := int(data.get("version", 0)) if typeof(data) == TYPE_DICTIONARY else 0
	if SaveMigrations.migrate(data):
		SaveMigrations.keep_original(path, was)
	if typeof(data) == TYPE_DICTIONARY and not _view_ok((data as Dictionary).get("player_view")):
		return {"ok": false, "error": SaveCheck.DAMAGED}
	var r := apply_snapshot(data, world, entities, authority, clock)
	if r["ok"]:
		r["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
		r["player_view"] = data["player_view"]
		r["mods_note"] = Mods.save_note(data.get("mods", []))   # warn when the mods changed (question 82603)
	return r


## The camera a save keeps says at least where the player stood.
static func _view_ok(pv: Variant) -> bool:
	return pv is Dictionary and (pv as Dictionary).get("pos") is Vector3


## Where the local player stands in the save at `path`, or null when the
## save can't be read or is from another build (the loading pass, asked for
## by Kyle, 2026-12-24). Starting a world that is about to load a save asks
## this first and makes the land there, not round the world's start: a save
## far from the start made the start's eight regions, their ground and their
## trees, and then the same again where the player was. The file's contents
## are kept (`PEEK_META`) for the `load_game` of the same path that follows,
## so the file is read once.
const PEEK_META := "save_system_peek"


static func peek_player_pos(path: String) -> Variant:
	if Engine.has_meta(PEEK_META):
		Engine.remove_meta(PEEK_META)   # an earlier look nothing loaded
	var actual := recoverable_path(path)
	if actual == "":
		return null
	var f := FileAccess.open_compressed(actual, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return null
	var data = f.get_var()
	f.close()
	if typeof(data) != TYPE_DICTIONARY or not SaveMigrations.loads(int(data.get("version", 0))):
		return null
	var pv = data.get("player_view")
	if typeof(pv) != TYPE_DICTIONARY or not (pv.get("pos") is Vector3):
		return null
	Engine.set_meta(PEEK_META, {"path": actual, "data": data})
	return pv["pos"]


## The contents `peek_player_pos` read from `path`, handed over once.
static func _take_peeked(path: String) -> Variant:
	if not Engine.has_meta(PEEK_META):
		return null
	var kept: Dictionary = Engine.get_meta(PEEK_META)
	Engine.remove_meta(PEEK_META)
	return kept["data"] if str(kept["path"]) == path else null


## Why a save from `version` can't load, for the player (code review,
## 2026-12-18): while the game is in development a save loads only in a
## build with the same VERSION, and many updates change it (question 734).
static func version_error(version: int) -> String:
	if version > VERSION:
		return "This save is from a newer build of the game (save version %d, this build reads %d): update the game to load it." % [version, VERSION]
	return "This save is from an older build of the game (save version %d, this build reads %d). While the game is in development, an update that changes the world or the save format can't load older saves: start a new game." % [version, VERSION]


## Load a snapshot (a save file's contents, or what a co-op host sent).
## Edited chunks in a region not made yet are kept for when their column is
## filled (`VoxelWorld.net_take_chunk`) instead of making every region the
## save has changed something in before play starts: 2 to 3 s a region on
## the 4-core test machine, behind the loading screen, wherever the player
## is now (question 93301; asked for by Kyle, 2026-12-24, "faster save
## loading"). Reading any block there fills the column, which makes the
## region and writes them first, so nothing reads the land without them.
## `mirror` (a co-op client): the same for every column not filled here,
## made or not, since the host's world is not this one's.
## `near`: where to make the land when the world is made again from the
## snapshot's seed (a client's own player); empty makes it round the start.
static func apply_snapshot(data, world: VoxelWorld, entities: EntityManager,
		authority: GameAuthority, clock: GameClock, mirror := false, near: Array = []) -> Dictionary:
	var why := SaveCheck.refusal(data)   # before anything is changed
	if why != "":
		return {"ok": false, "error": why}
	var saved: Dictionary = data["chunks"]
	SeasonLength.apply(int(data.get("season_days", 0)))   # the world's calendar, before its land and dates
	# The pools standing now give their water back before the world is
	# rebuilt: on F9 a pool made since the save left its water surface
	# (and spill) in the column data, though its water blocks were gone.
	var pool_rect := Dams.clear_pools(authority)
	# The map's span (world generation phase 2): the save's, before the world
	# is made again from its seed.
	var sp: Array = data.get("span", [])
	var span_changed := false
	if sp.size() == 4:
		var lo := Vector3i(int(sp[0]), 0, int(sp[1]))
		var hi := Vector3i(int(sp[2]), world.size_chunks.y, int(sp[3]))
		if lo != world.min_chunks or hi != world.size_chunks:
			world.min_chunks = lo
			world.size_chunks = hi
			world.min_blocks = lo * VoxelDefs.CHUNK
			world.size_blocks = hi * VoxelDefs.CHUNK
			span_changed = true
	# Game trails are laid again on every chunk column the generator fills
	# (Trails.restamp), so the save's trails come first.
	authority.trails = Trails.from_save((data["authority"] as Dictionary).get("trails"))
	var remade := int(data["seed"]) != world.world_seed or span_changed
	if remade:
		world.generate(int(data["seed"]), true, near)
	else:
		# Rebuild only columns that are edited now or in the save.
		var cols := {}
		for c in world.chunks.values():
			if c.modified:
				cols[Vector2i(c.coord.x, c.coord.z)] = true
		for cc in saved:
			if not _late(world, cc, mirror):
				cols[Vector2i(cc.x, cc.z)] = true
		world.regenerate_columns(cols.keys())
	world.net_late.clear()
	world.load_regions.clear()
	var unknown := PackedStringArray()
	for cc in saved:
		if _late(world, cc, mirror):
			world.net_take_chunk(cc, saved[cc])
			if not mirror:   # a client doesn't make the host's far land (2026-12-20)
				world.load_regions[WorldGenerator.region_of_column(Vector2i(cc.x, cc.z))] = true
			continue
		var c := world.chunk_at(cc)
		for n in c.from_save(saved[cc]):
			if not unknown.has(n):
				unknown.append(n)
		world._mark_edit(c, cc.x * 16, cc.y * 16, cc.z * 16)
		world._mark_edit(c, cc.x * 16 + 15, cc.y * 16 + 15, cc.z * 16 + 15)
	clock.hours = float(data["hours"])
	if not GeneratedEntities.from_save(world, entities, data["entities"], remade):
		return {"ok": false, "error": "Save was made from a different world."}
	authority.from_save(data["authority"])
	if authority.far_entities:
		for pid in authority.players:   # far regions stay let go (from_save): the ones round each player come back now
			FarEntities.arrive(world, entities, authority.players[pid]["pos"])
	pool_rect = Dams.pools_rect(authority, pool_rect)
	if pool_rect.size != Vector2i.ZERO:
		world.mark_flow_changed(pool_rect)
	if not mirror:
		Workpieces.drop_unknown(authority)   # a recipe that was taken out (question 1485)
		WaterFlow.drain_stranded(world, saved.keys(), Norias.spout_cols(entities))   # slabs a drained dam pool left (2026-12-23); not what a water lifter pours
		world.take_edits()
	world.edit_count += 1   # what is kept while no block changes (cellars, shelters, pens) looks again
	if not unknown.is_empty():
		push_warning("SaveSystem: blocks this game doesn't know were loaded as placeholders: %s" % ", ".join(unknown))
	return {"ok": true, "unknown_blocks": unknown}
