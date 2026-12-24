class_name SaveSystem
extends RefCounted
## Saves are the authoritative state: world seed + edited chunks + entities +
## authority state (players, workpieces) + clock. A co-op host would persist
## exactly this, and a joining player would receive the same data.

const VERSION := 85   # 85 = starfish, cockles, razor clams and shells on the beach (asked for by Kyle, 2026-12-24: four more generated shore species along the sea's coast shift generated entity ids there; it held 72, 75 and 77 before) (82 to 84 are held by other open pull requests); 81 = mountains break into ridges and valleys, their cliff ledges follow tilted rock beds with scree at their foot, and the high ground is a mix of bare rock, scree and meadow by slope (asked for by Kyle, 2026-12-23: generated terrain, soil and trees on the mountains change) (78 to 80 are held by other open pull requests); 77 = puffballs and parasols grow on the meadow (Block, question 2029; generated plants change; it held 72, then 75); 76 = rivers into the sea come down to its level before the shore (asked for by Kyle, 2026-12-23: a sea basin's rivers ran out two and three blocks above the sea, held by walls; generated rivers and the land beside them near a coast change; it held 68, then 72); 74 = the beech and linden wildwood (asked for by Kyle, 2026-12-23: generated trees, plants and the leaf litter floor change south of 4 degrees, outside the first 1024 m; two new block states shift the later states, which saves keep by name; it held 70 before the bronze stock change merged) (68, 69, 72 and 73 are held by other open pull requests); 71 = bronze stock melts back in a crucible with its tin (Block, question 3467): a charge row can carry copper and tin together, and bronze stacks keep their tin share ("tin"), which an older build would misread (Codex review of pull request 651) (65 and 68 to 70 are held by other open pull requests); 67 = the moor's heath is one block of turf on dirt (reported by Kyle, 2026-12-23: the soil under a heath top was heath too, so its green edge showed again on every block down a step; generated blocks under the heath change) (65 is held by another open pull request); 66 = river floodplains (asked for by Kyle, 2026-12-23, Block's biome list number 6: flat silt plains, oxbow ponds, alder carr and meadowsweet beside basin rivers outside the first 1024 m change generated terrain, trees and plants there; it held 61 before the moor merged) (65 is held by another open pull request); 64 = sea life (asked for by Kyle, 2026-12-23: kelp, dulse, sea lettuce, eelgrass, bladderwrack and shore crabs generated along the sea's coast add generated entities there; it held 59 before the moor merged) (65 and 66 are held by other open pull requests); 63 = the granite moor (Block's biome plan, 2026-12-23, built by Kyle: a granite dome or two beyond the first map change generated terrain and rock there, five more generated species shift generated entity ids, four new block states shift the later states, which saves keep by name); 62 = the first band camps a short walk from the first old camp, so its old bark map marks it (Block, question 3420), and the bands' fire pits marked as theirs (question 3423) (59, 60 and 61 are held by other open pull requests); 58 = banks fall away to meet a slope (asked for by Kyle, 2026-12-23: generated ground on the downhill side of ponds, lakes, streams and rivers changes); 57 = Stone Age band camps (settlements, first test version; Block, 2026-12-23: two lean-tos round a fire pit in most regions, a new generated entity per camp after every other, and "settlements" in the authority state: the bands' people, goods and goodwill) (53, 54 and 56 are held by other open pull requests); 55 = old work sites that teach a technique (Block, question 2212: a fallen-in charcoal mound, a fire-set adit, a slag heap and a ruined kiln as generated blocks and new generated entities, shifting generated entity ids and chunks); 52 = the sea (asked for by Kyle, 2026-12-23, questions 2450 and 2452: some basins outside the first 1024 m are sea, with a coast, beaches and river mouths, and the lakes beside them spill into it; generated terrain, lakes and rivers there change); 51 = mountain ranges with peaks near 200 m (Block, 2026-12-23, questions 3220 to 3224: generated terrain, rock, soil, trees, ponds and salt springs change outside the start's lowland); 50 = the world is 320 blocks tall (Block, 2026-12-23: "height 0-320"; it was 128): generated land is the same, but the generated world has 20 chunks a column, so the generation fingerprint and the chunks round the land change; 49 = cave camps (asked for by Kyle, 2026-12-23: a rock shelter cut bigger for a camp in some regions, and the camps' hearths and loot as new generated entities, shift generated chunks and entity ids); 48 = game and fish stocks by land square ("stocks" in the authority state; Block, question 2210); 47 = the map slot (Block, 2026-12-22: "map" in every inventory) and old bark maps found at abandoned camps (questions 2143, 2144: new generated entities shift generated entity ids); 46 = salt springs (Block chose salt, 2026-12-22: generated brine pools on region faults and their salt crust change generated chunks; two new block states shift the later states, which saves keep by name); 45 = mushrooms (Block, question 2020: eight more generated species shift generated entity ids) and food poisoning courses in the vitals ("ill", question 2024; an old "gut_h" becomes a pond water course); 44 = wild flax and milkweed (Block, question 1492: two more generated species shift generated entity ids); 43 = berry bushes (raspberry, blackberry, elderberry: Block, 2026-12-21; three more generated species shift generated entity ids); 42 = no generated plant stand on a tree's block or under a fallen log (asked for by Kyle, 2026-12-20: plants came up inside each other; fewer generated plants shift generated entity ids); 41 = volcanic fields of basalt and obsidian, and flint, quartzite, quartz, basalt and obsidian knapping stones (Block, 2026-12-20: generated terrain, rock and stones change; six new block states shift the later states, which saves keep by name); 40 = the outermost ring of every river, stream, pond and lake is 0.5 m deep, a bed half block with water over it (Block, question 920: generated terrain at the water's edge changes); 39 = plunge pools under waterfalls (decided by Kyle, question 644: the generated river bed at a fall's foot is deeper); 38 = banks taper into the water on a half block and stand at a waterfall's top beside its sheet (Block, 2026-12-19: generated terrain beside rivers, streams and ponds changes); 37 = cave pools and springs (Block, question 666: generated water in caves and spring streams from cave mouths change generated chunks); 36 = karst caves (world generation phase 3, Block: carved under the limestone hills, cave mouths lower the ground, formations and finds shift generated entity ids); 35 = lake outflows (Block: lakes spill into the next valley; generated terrain and rivers outside the first 1024 m change); 34 = drainage basins (Block, question 161: terrain, rivers, streams and lakes outside the first 1024 m change); 33 = beaver dams (generated dam and lodge blocks, their ponds); 32 = half-metre steps on bare rock and on river, stream and pond beds (Block, question 192: generated chunks change; nine new half states shift the later block states, which saves keep by name; 31 is the dams); 31 = dams' pools ("dams" in the authority state); 30 = yarrow and broadleaf plantain (new generated plants can shift generated entity ids); 29 = the map past its first 1024 m (west and north of the start too, "span" saved), the water network laid out per region; 28 = regions built on demand as players come near (saves keep changes to regions not built yet, no "generated" count); 27 = generated entities placed per chunk column with ids from the column, and folded and faulted rock with sandstone, shale and copper ore (world generation phase 2, step 3); 26 = terrain filled per chunk column on demand (the half-height top kept in the column data; generated chunk contents unchanged apart from ordering); 25 = great mullein (new generated plants shift generated entity ids); 24 = quarter-block terrain (half-height ground blocks: generated chunks, entity heights and ids change); 23 = abandoned camps (new generated entities: fire pits, loot, snares; Camps); 22 = 1024 m map in 512 m regions (Block, Q32: chunks, generated entity ids and layout change); 21 = wild einkorn and barley (new generated plants shift generated entity ids) and tilled plots (Farming); 20 = thicker tree trunks (Block, Q91: 0.2-0.45 m radius; generated trees, logs and stumps change size); 19 = co-op: players who left are kept aside ("away" in the authority state) with their name; 18 = trails (packed earth block, trails state); 17 = the off-hand slot ("offhand" in every inventory) and maps kept on their stacks; 16 = wear slots (worn clothing in the inventory, rough fibre starting clothes); 15 = plant growth stages and natural spread (plants placed in clumps shift generated entity ids); 14 = placed storage: the M4 food stores ("store" entities) folded into grid storage ("storage"); 13 = M4.1 hazel and willow coppice (new generated plants shift generated entity ids); 12 = world details (springs, fords, marsh plants change the generated entity ids); 11 = moving water (pending water flow, breath); 10 = block storage rework (chunk palettes saved as block names, per-block data); 9 = world generation phase 1 (512 m map; generated entities saved as changes only); 5 = M3 survival meters (vitals per player); 6 = M3.1 crafting (flaws, stages, skills); 7 = M4 fire (fire entities, dead fallen logs); 8 = M4 firewood (woodpiles; wood seasons only in a woodpile)
const QUICKSAVE := "user://saves/quicksave.sav"
const AUTOSAVE := "user://saves/autosave.sav"


## `quick` (the autosave): compare only the generated entities where
## anything can have changed (GeneratedEntities.to_save).
static func save_game(path: String, world: VoxelWorld, entities: EntityManager,
		authority: GameAuthority, clock: GameClock, player_view: Dictionary, quick := false) -> Dictionary:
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
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "error": "Could not write %s" % path}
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
		"chunks": chunks,
		"entities": GeneratedEntities.to_save(world, entities, authority if quick else null),
		"authority": authority.to_save(),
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
	var r := apply_snapshot(data, world, entities, authority, clock)
	if r["ok"]:
		r["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
		r["player_view"] = data["player_view"]
	return r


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
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != VERSION:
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
## is now (question 5110; asked for by Kyle, 2026-12-24, "faster save
## loading"). Reading any block there fills the column, which makes the
## region and writes them first, so nothing reads the land without them.
## `mirror` (a co-op client): the same for every column not filled here,
## made or not, since the host's world is not this one's.
## `near`: where to make the land when the world is made again from the
## snapshot's seed (a client's own player); empty makes it round the start.
static func apply_snapshot(data, world: VoxelWorld, entities: EntityManager,
		authority: GameAuthority, clock: GameClock, mirror := false, near: Array = []) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "The save file is damaged."}
	if int(data.get("version", 0)) != VERSION:
		return {"ok": false, "error": version_error(int(data.get("version", 0)))}
	var saved: Dictionary = data["chunks"]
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
	if not mirror:
		Workpieces.drop_unknown(authority)   # a recipe that was taken out (question 1485)
		WaterFlow.drain_stranded(world, saved.keys())   # slabs a drained dam pool left (2026-12-23)
		world.take_edits()
	if not unknown.is_empty():
		push_warning("SaveSystem: blocks this game doesn't know were loaded as placeholders: %s" % ", ".join(unknown))
	return {"ok": true, "unknown_blocks": unknown}
