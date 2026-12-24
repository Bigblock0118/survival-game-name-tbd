class_name Crumb
## ALL-PRs TEST BUILD ONLY (never merge): finds where the main thread is stuck.
## Every `while` loop writes its number to `n`; FrameTimes.lap writes the last
## finished stage to `s`; a watchdog thread writes both to user://stall.txt
## when no frame has been drawn for 10 seconds.
static var n := 0
static var s := ""
static var beat := 0
## Where in the frame the main thread is: 0 in the scripts' _process (from
## main's on), 1 drawing (the renderer and the graphics driver), 2 the frame
## is drawn (the engine's own work, window events, physics, or a script that
## runs before main's _process).
static var phase := 2
static var pos := Vector3.ZERO
static var hours := 0.0
static var since_load_ms := 0   # ticks when the last loading screen finished
const PHASES := ["in the game scripts' process step", "DRAWING the frame (renderer or graphics driver, not a script loop)", "between frames (engine, window events, physics, or a script before main)"]
static var _th: Thread
static var _stop := false

static func stop() -> void:
	if _th == null:
		return
	_stop = true
	_th.wait_to_finish()
	_th = null
	_stop = false

static func start() -> void:
	if _th != null:
		return
	_th = Thread.new()
	_th.start(_watch)


static func _watch() -> void:
	var last := -1
	var still := 0
	while not _stop:
		for i in 10:
			if _stop:
				return
			OS.delay_msec(500)
		if beat != last:
			last = beat
			still = 0
			continue
		still += 5
		if still < 10 or (still > 120 and still % 60 != 0):
			continue
		var path := "user://stall.txt"
		var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			continue
		f.seek_end()
		f.store_line("%s no frame for %d s; main thread is %s; last loop %d = %s; last finished stage: %s; loading: %s; %d s after the last loading screen; hours %.3f at (%d, %d, %d)" % [
			Time.get_datetime_string_from_system(), still, PHASES[clampi(phase, 0, 2)], n, str(LOOPS.get(n, "?")), s, str(LoadProgress.active()),
			(Time.get_ticks_msec() - since_load_ms) / 1000, hours, int(pos.x), int(pos.y), int(pos.z)])
		f.close()


const LOOPS := {
	1: "audio/ambience.gd:523",
	2: "audio/music_player.gd:87",
	3: "core/bug_report.gd:192",
	4: "core/bug_report.gd:216",
	5: "core/bug_report.gd:227",
	6: "core/bug_report.gd:260",
	7: "core/calendar.gd:159",
	8: "data/guide_book.gd:398",
	9: "data/guide_book.gd:470",
	10: "data/guide_book.gd:1377",
	11: "data/guide_book.gd:1380",
	12: "data/guide_book.gd:1418",
	13: "entities/bridge_voxels.gd:82",
	14: "entities/bridge_voxels.gd:100",
	15: "entities/entity_views.gd:1066",
	16: "entities/entity_views.gd:1458",
	17: "entities/felling_views.gd:358",
	18: "entities/felling_views.gd:372",
	19: "entities/felling_views.gd:403",
	20: "entities/fire_meshes.gd:86",
	21: "entities/fire_meshes.gd:90",
	22: "entities/footprint_views.gd:97",
	23: "entities/ladder_voxels.gd:45",
	24: "entities/model_meshes.gd:111",
	25: "entities/model_nodes.gd:40",
	26: "entities/model_nodes.gd:42",
	27: "entities/rack_models.gd:353",
	28: "entities/tile_batches.gd:205",
	29: "entities/tree_bark.gd:100",
	30: "entities/tree_bark.gd:103",
	31: "entities/tree_models.gd:123",
	32: "entities/workpiece_models.gd:127",
	33: "entities/world_clues.gd:157",
	34: "gameplay/animal_falls.gd:216",
	35: "gameplay/animal_falls.gd:293",
	36: "gameplay/animals.gd:171",
	37: "gameplay/bee_forecast.gd:105",
	38: "gameplay/canoes.gd:99",
	39: "gameplay/charcoal.gd:92",
	40: "gameplay/crafting.gd:150",
	41: "gameplay/crafting.gd:588",
	42: "gameplay/digging.gd:143",
	43: "gameplay/digging.gd:185",
	44: "gameplay/drive_train.gd:192",
	45: "gameplay/drive_train.gd:286",
	46: "gameplay/dry_stone.gd:59",
	47: "gameplay/fall_damage.gd:90",
	48: "gameplay/fall_damage.gd:93",
	49: "gameplay/farming.gd:389",
	50: "gameplay/fire_spread.gd:208",
	51: "gameplay/fires.gd:453",
	52: "gameplay/fish_habits.gd:41",
	53: "gameplay/floating_items.gd:33",
	54: "gameplay/floating_items.gd:151",
	55: "gameplay/food_poisoning.gd:219",
	56: "gameplay/footprints.gd:77",
	57: "gameplay/game_authority.gd:727",
	58: "gameplay/game_authority.gd:736",
	59: "gameplay/ground_spots.gd:148",
	60: "gameplay/hive_raiders.gd:88",
	61: "gameplay/hoists.gd:138",
	62: "gameplay/hoists.gd:196",
	63: "gameplay/hoists.gd:213",
	64: "gameplay/hot_stones.gd:251",
	65: "gameplay/husbandry.gd:323",
	66: "gameplay/lightning.gd:135",
	67: "gameplay/lightning.gd:180",
	68: "gameplay/maps.gd:127",
	69: "gameplay/mills.gd:192",
	70: "gameplay/ownership.gd:45",
	71: "gameplay/paint.gd:211",
	72: "gameplay/panning.gd:45",
	73: "gameplay/panning.gd:48",
	74: "gameplay/player_survival.gd:47",
	75: "gameplay/player_survival.gd:69",
	76: "gameplay/raiders.gd:69",
	77: "gameplay/raiders.gd:162",
	78: "gameplay/roofs.gd:482",
	79: "gameplay/rope_bridges.gd:154",
	80: "gameplay/rope_ladders.gd:104",
	81: "gameplay/sap_taps.gd:153",
	82: "gameplay/sap_taps.gd:372",
	83: "gameplay/settling.gd:77",
	84: "gameplay/shaft_furnace.gd:191",
	85: "gameplay/shapes.gd:206",
	86: "gameplay/shelters.gd:140",
	87: "gameplay/shelters.gd:179",
	88: "gameplay/sluices.gd:119",
	89: "gameplay/smelting.gd:395",
	90: "gameplay/smokehouses.gd:145",
	91: "gameplay/tide_strand.gd:101",
	92: "gameplay/traps.gd:213",
	93: "gameplay/water_flow.gd:78",
	94: "gameplay/water_flow.gd:120",
	95: "gameplay/water_flow.gd:265",
	96: "gameplay/weather.gd:240",
	97: "gameplay/woodpiles.gd:130",
	98: "gameplay/workpieces.gd:490",
	99: "net/net_session.gd:710",
	100: "net/net_sync.gd:446",
	101: "player/swimming.gd:29",
	102: "save/far_entities.gd:146",
	103: "save/generated_entities.gd:87",
	104: "save/generated_entities.gd:103",
	105: "save/save_slots.gd:254",
	106: "save/save_slots.gd:388",
	107: "ui/chat_box.gd:134",
	108: "ui/craft_picker.gd:118",
	109: "ui/guide_panel.gd:441",
	110: "ui/guide_panel.gd:451",
	111: "ui/guide_panel.gd:486",
	112: "ui/hud.gd:647",
	113: "ui/hud.gd:695",
	114: "ui/hud.gd:725",
	115: "ui/hud.gd:1038",
	116: "ui/hud.gd:1084",
	117: "update/game_update.gd:231",
	118: "world/beaver_dams.gd:146",
	119: "world/beaver_dams.gd:199",
	120: "world/camps.gd:117",
	121: "world/carvings.gd:133",
	122: "world/carvings.gd:134",
	123: "world/chunk_culling.gd:91",
	124: "world/chunk_renderer.gd:137",
	125: "world/chunk_renderer.gd:157",
	126: "world/chunk_renderer.gd:555",
	127: "world/chunk_renderer.gd:623",
	128: "world/chunk_renderer.gd:1110",
	129: "world/chunk_visibility.gd:73",
	130: "world/chunk_visibility.gd:146",
	131: "world/chunk_visibility.gd:172",
	132: "world/dams.gd:144",
	133: "world/dams.gd:297",
	134: "world/dams.gd:336",
	135: "world/dams.gd:387",
	136: "world/floodplains.gd:38",
	137: "world/grass_tufts.gd:89",
	138: "world/sea.gd:45",
	139: "world/sea.gd:182",
	140: "world/sea.gd:199",
	141: "world/snow_view.gd:133",
	142: "world/snow_view.gd:135",
	143: "world/snow_view.gd:159",
	144: "world/tall_grass_view.gd:408",
	145: "world/tall_grass_view.gd:414",
	146: "world/tall_grass_view.gd:438",
	147: "world/tall_grass_view.gd:464",
	148: "world/tall_grass_view.gd:655",
	149: "world/tall_grass_view.gd:673",
	150: "world/tall_grass_view.gd:728",
	151: "world/tall_grass_view.gd:732",
	152: "world/tall_grass_view.gd:1432",
	153: "world/tall_grass_view.gd:1448",
	154: "world/tall_grass_view.gd:1453",
	155: "world/tall_grass_view.gd:1571",
	156: "world/tall_grass_view.gd:1577",
	157: "world/tall_grass_view.gd:2132",
	158: "world/tall_grass_view.gd:2136",
	159: "world/voxel_world.gd:396",
	160: "world/voxel_world.gd:779",
	161: "world/voxel_world.gd:1039",
	162: "world/voxel_world.gd:1198",
	163: "world/voxel_world.gd:1714",
	164: "world/water_power.gd:37"
}
