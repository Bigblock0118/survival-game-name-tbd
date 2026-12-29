extends SceneTree
## Headless smoke test + CPU measurements (Milestone 3: survival meters, on
## top of the M2 gathering, crafting and curing and the M1 data, quality and
## inventory checks).
## Run:  godot --headless --path . -s res://tests/smoke_test.gd
## Exit code 0 = all checks passed.
## `-- --fast` is the fast tier (Block, 2026-12-28): it makes no world and runs
## only the steps in tests/fast_steps.txt, for before a push and for draft pull
## requests. The full run is still the gate.

const SEED := 20261215
## Where each CI shard after the first begins, by step name (see _steps()).
## CI runs one job per shard (.github/workflows/smoke-test.yml): keep its
## matrix in step with SHARD_STARTS.size() + 1. Balance them by the
## "[step ...]" times a run prints.
## Rebalanced 2026-12-18 (asked for by Block) by the mean step times of three
## main runs: about 150-165 s of steps each (was 127 to 198 s).
## Rebalanced 2026-12-25 (asked for by Block): the sea and region steps had
## grown one shard to 780 s of steps beside 117, 218 and 482 s; cut at
## smoke_sea and smoke_region_jobs they are about 330, 365, 420 and 480 s.
## Rebalanced 2026-12-27: the sea steps had grown shard 2 to 871 s of steps
## beside 420, 434 and 397, and its CI job hit the 25 minute cap once on a
## slower runner. Cut at smoke_sea_waves, smoke_storm_surge and smoke_moor they
## are about 560, 560, 490 and 500 s (found steps included).
## A fifth shard 2026-12-29 (Block), cut at smoke_sea, smoke_seabirds,
## smoke_region_jobs and smoke_summer_heat. With the sea places pack in, four
## shards were about 780, 1070, 790 and 1160 s; these five are about 630, 830,
## 830, 600 and 910 s. Only shard 1 makes the world twice.
const SHARD_STARTS: Array[String] = ["smoke_sea", "smoke_seabirds", "smoke_region_jobs", "smoke_summer_heat"]

var fails: Array[String] = []
var passes := 0
var report := {}
var fake_ms := [0]

## These steps need a new player's skills and time, clear placement sites,
## or seed entities untouched by other steps, including in the default order.
const FRESH_STEPS := [
	"test_m4_foraging_plants", "smoke_player_hud_answers", "smoke_litter_trails",
	"smoke_ground_raids", "smoke_canoes", "smoke_herding",
	"test_digging", "test_m41_animals", "smoke_pounding", "smoke_night3_rain",
	"test_spade_and_place", "test_loose_placement", "test_items", "test_water_world",
	"test_m2_crafting", "test_m3_survival", "test_m4_firewood", "test_m4_food_drying",
	"test_m41_coppice", "test_answered_trails", "smoke_quick_save", "smoke_torch_lighting",
	"smoke_settlements", "smoke_m5_weir", "smoke_weir_wood", "smoke_camps",
	"smoke_flake_blades", "smoke_one_life_coop", "smoke_m5_farming", "smoke_long_beds",
	"smoke_regions", "test_save_load",
	# Found steps that the fifth shard put behind steps which change the shared world.
	"smoke_mud_topsoil", "smoke_settlement_growth",
	"smoke_flat_bough_roof", "smoke_seals", "smoke_sea_places",
]

var fixture_world: VoxelWorld
var spare_world: VoxelWorld   # the determinism check's second world, kept as the first fixture world
var world: VoxelWorld
var entities: EntityManager
var renderer: ChunkRenderer
var authority: GameAuthority
var clock: GameClock
var banked := {}   # items the test moved out of the inventory to keep slots free
var main_site := Vector3i(-1, -1, -1)   # the main flat grass test site (setup)
var gen_fingerprint := PackedStringArray()   # of the world as generated, before any step touches it (smoke_gen_fingerprint)
var script_errors := ScriptErrors.new()   # every SCRIPT ERROR fails the run (see ScriptErrors)
const STEP_FINDER := preload("res://tests/step_finder.gd")   # finds the steps no row of _steps() names


## Collects the engine's script errors (parse errors in a loaded test file,
## calls on null, missing functions). A script error stops only the function
## it happens in, so a step can lose its checks without any check failing;
## each step's errors are turned into a failed check instead.
## An engine error raised by a call from game code (get_meta on a missing key,
## a bad argument to a built-in) counts too: the call goes on with an empty
## value, which hides the bug in a test but shows in the real game's debugger
## (wild_fires' get_meta, 2026-12-19). Those are told apart by a GDScript
## frame in their backtrace that is not this test runner's own code.
class ScriptErrors extends Logger:
	var _mutex := Mutex.new()
	var _errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var where := ""
		if error_type != ERROR_TYPE_SCRIPT:
			where = _game_frame(script_backtraces)
			if where == "":
				return
		_mutex.lock()
		_errors.append("%s:%d %s: %s%s" % [file, line, function, rationale if rationale != "" else code, where])
		_mutex.unlock()

	## " (from FILE:LINE)" for the innermost game-script frame, or "".
	static func _game_frame(bts: Array[ScriptBacktrace]) -> String:
		for bt in bts:
			if bt.get_language_name() != "GDScript" or bt.get_frame_count() == 0:
				continue
			var f := bt.get_frame_file(0)
			if f.begins_with("res://scripts/"):
				return " (from %s:%d)" % [f, bt.get_frame_line(0)]
		return ""

	## The errors since the last call.
	func take() -> Array[String]:
		_mutex.lock()
		var out := _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return out


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  ok    ", msg)
	else:
		fails.append(msg)
		print("  FAIL  ", msg)


func _initialize() -> void:
	_run.call_deferred()


func tick(ms: int) -> void:
	fake_ms[0] += ms


func _run() -> void:
	OS.add_logger(script_errors)
	Mods.use_root("user://smoke_no_mods")   # a developer's own mods don't change a run (smoke_mods makes its own)
	print("== Milestone 3 smoke test (Godot %s) ==" % Engine.get_version_info()["string"])
	print("CPU: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()])
	var shard := _shard_arg()
	if shard.x > 0:
		print("== shard %d of %d ==" % [shard.x, shard.y])
	# -- --only=NAME,NAME runs just those steps (after the shared setup), for
	# checking one system locally; CI never passes it.
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	var fast := OS.get_cmdline_user_args().has("--fast")
	var setup_t0 := Time.get_ticks_msec()
	if fast:
		print("== fast tier: the steps in tests/fast_steps.txt, with no world; the full run is the gate ==")
		# An empty world, never generated, so the authority and the player's
		# inventory work.
		world = VoxelWorld.new()
		root.add_child(world)
		entities = EntityManager.new()
		root.add_child(entities)
		_setup_authority()
	else:
		# Setup every shard needs: the world, its meshes, the authority, a test
		# site. Making the world a second time on one thread, to show the
		# generator is deterministic, takes about a minute, so only shard 1 and
		# a whole run do it (Block, 2026-12-28).
		_test_generation(shard.x == 1 or (shard.x == 0 and only.is_empty()))
		_test_meshing()
		_setup_authority()
		main_site = _find_flat_site()
		check(main_site != Vector3i(-1, -1, -1), "found a flat grass test site")
		# Every step starts from somewhere real: the test player stands on the
		# main site, not where it was added (the map's corner, under the ground),
		# so a step run alone (`--only`) or first in a shard finds the ground it
		# expects around it (bug check, 2026-12-21).
		_stand(Vector3(main_site.x + 0.5, main_site.y + 1, main_site.z + 0.5))
	# Most checks set things up on grass sites; placing on tall grass being
	# refused (Kyle, 2026-12-20) is checked on its own in smoke_plant_room.
	TallGrass.cfg()["clear_to_place"] = false
	print("  [setup: %.1f s]" % ((Time.get_ticks_msec() - setup_t0) / 1000.0))
	_check_script_errors("setup")
	# The rows of _steps() in this shard, then the tests/smoke_*.gd files no
	# row names that tests/step_finder.gd gives this shard (see there).
	var steps: Array = STEP_FINDER.plan(self, shard.x)
	if fast:
		var quick := STEP_FINDER.fast_names()
		steps = steps.filter(func(s: Array) -> bool: return quick.has(s[0]))
		check(not steps.is_empty(), "tests/fast_steps.txt names steps to run")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shuffle="):
			var value := arg.trim_prefix("--shuffle=")
			if value.is_valid_int():
				_shuffle_steps(steps, int(value))
			else:
				check(false, "--shuffle needs an integer seed")
	# Reuse the placement fixtures for their recovery checks. Full runs
	# and CI shards already run each fixture once.
	if only.has("smoke_no_free_items"):
		for step in ["hoists", "juicing", "mills", "oven", "rope_ladders", "rope_bridges", "trail_markers", "power"]:
			only.append("smoke_" + step)
	for step in steps:
		if not only.is_empty() and not only.has(step[0]):
			continue
		var t0 := Time.get_ticks_msec()
		if FRESH_STEPS.has(step[0]):
			_run_fixture(step[0], step[1])
		else:
			(step[1] as Callable).call()
		# All steps run in one frame. Queued views still receive signals from
		# later steps after their clocks or players have gone away.
		for child in root.get_children():
			if is_instance_valid(child) and child.is_queued_for_deletion():
				child.free()
		print("  [step %s: %.1f s]" % [step[0], (Time.get_ticks_msec() - t0) / 1000.0])
		_check_script_errors(str(step[0]))
	for w: VoxelWorld in [fixture_world, spare_world]:
		if w != null:
			w.free()
	fixture_world = null
	spare_world = null
	report["memory_static_mb"] = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	print("")
	print("== Measurements ==")
	for k in report:
		print("  %s: %s" % [k, str(report[k])])
	print("")
	_stop_renderers()
	_check_script_errors("the end of the run")
	OS.remove_logger(script_errors)
	if fast:
		print("== fast tier: %d steps with no world; this is not the full smoke test ==" % steps.size())
	print("== %d passed, %d failed ==" % [passes, fails.size()])
	for f in fails:
		print("  FAILED: ", f)
	# Last: let go of the cached meshes and materials while the renderer is
	# still there, so the run doesn't end in thousands of engine errors.
	load("res://tests/exit_cleanup.gd").free_cached_resources()
	quit(1 if fails.size() > 0 else 0)


## Local only. A private generator leaves the game's random stream alone.
func _shuffle_steps(steps: Array, order_seed: int) -> void:
	print("== --shuffle=%d ==" % order_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = order_seed
	for i in range(steps.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Array = steps[i]
		steps[i] = steps[j]
		steps[j] = tmp
	# This recovery check consumes the fixtures listed beside --only.
	for i in steps.size():
		if steps[i][0] == "smoke_no_free_items":
			steps.append(steps[i])
			steps.remove_at(i)
			break


## A failed check for each script error since the last call.
func _check_script_errors(where: String) -> void:
	for e in script_errors.take():
		check(false, "no script error in %s (%s)" % [where, e])


## Stops every chunk renderer from starting mesh jobs in the frames before
## quitting, and lets the jobs already on worker threads finish: quitting
## while one runs crashes the engine at exit (a smoke shard can end with
## chunks still queued).
func _stop_renderers() -> void:
	for n in root.find_children("*", "ChunkRenderer", true, false):
		var r := n as ChunkRenderer
		r.set_process(false)
		var guard := 0
		while not r._in_flight.is_empty() and guard < 20000:
			r._upload(1000)
			OS.delay_msec(1)
			guard += 1


## "--shard=I/N" after "--" runs only the I-th of the N step groups (CI runs
## them as parallel jobs); without it every step runs. Returns (I, N), or
## (0, 0) for a full run.
func _shard_arg() -> Vector2i:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shard="):
			var parts := a.trim_prefix("--shard=").split("/")
			var i := int(parts[0])
			var n := SHARD_STARTS.size() + 1
			if parts.size() > 1 and int(parts[1]) != n:
				check(false, "smoke test has %d shards, not %s" % [n, parts[1]])
			if i >= 1 and i <= n:
				return Vector2i(i, n)
			check(false, "no shard %s" % a)
	return Vector2i(0, 0)


const SMOKE_SALT := preload("res://tests/smoke_salt.gd")   # salt springs, brine and salting (one load for its three steps)

## Every check after setup, in order: [name, callable]. Shards are contiguous
## runs of these, split at SHARD_STARTS. A new check doesn't need a row: a
## tests/smoke_*.gd file with `static func run(t)` that no row names is found
## and run as a step of its own (tests/step_finder.gd).
func _steps() -> Array:
	return [
		["test_textures", func() -> void: _test_textures()],
		["mesh_thread_scaling", func() -> void: report["mesh_thread_scaling"] = Benchmark.thread_scaling(world, 96)],
		["test_data", func() -> void: _test_data()],
		["test_guide", func() -> void: _test_guide()],
		["smoke_data_parts", func() -> void: load("res://tests/smoke_data_parts.gd").run(self)],
		["smoke_mods", func() -> void: load("res://tests/smoke_mods.gd").run(self)],
		["smoke_question_numbers", func() -> void: load("res://tests/smoke_question_numbers.gd").run(self)],
		["smoke_pad_input", func() -> void: load("res://tests/smoke_pad_input.gd").run(self)],
		["smoke_capture_shots", func() -> void: load("res://tests/smoke_capture_shots.gd").run(self)],
		["smoke_bench_report", func() -> void: load("res://tests/smoke_bench_report.gd").run(self)],
		["smoke_bench_coop", func() -> void: load("res://tests/smoke_bench_coop.gd").run(self)],
		["smoke_exit_cleanup", func() -> void: load("res://tests/exit_cleanup.gd").run(self)],
		["smoke_first_preset", func() -> void: load("res://tests/smoke_first_preset.gd").run(self)],
		["test_units", func() -> void: _test_units()],
		["test_hud", func() -> void: _test_hud()],
		["test_hurt_effects", func() -> void: _test_hurt_effects()],
		["test_player_model", func() -> void: _test_player_model()],
		["test_wear_slots", func() -> void: _test_wear_slots()],
		["test_quality", func() -> void: _test_quality()],
		["test_inventory", func() -> void: _test_inventory()],
		["smoke_request_edges", func() -> void: load("res://tests/smoke_request_edges.gd").run(self)],
		["smoke_refusals", func() -> void: load("res://tests/smoke_refusals.gd").run(self)],
		["test_durability_rules", func() -> void: _test_durability_rules()],
		["test_wear_death", func() -> void: _test_wear_death()],
		["test_death_screen", func() -> void: _test_death_screen()],
		["report_tool_times", func() -> void: _report_tool_times()],
		["test_raycast", func() -> void: _test_raycast(main_site)],
		["test_digging", func() -> void: _test_digging(main_site)],
		["test_spade_and_place", func() -> void: _test_spade_and_place(main_site)],
		["test_loose_placement", func() -> void: _test_loose_placement(main_site)],
		["test_slumping", func() -> void: _test_slumping(_find_flat_site(110, 20))],
		["test_stone", func() -> void: _test_stone()],
		["test_trees", func() -> void: _test_trees()],
		["test_items", func() -> void: _test_items(main_site)],
		["test_m2_crafting", func() -> void: _test_m2_crafting(_find_flat_site(150, 60))],
		["test_crafting_depth", func() -> void: _test_crafting_depth()],
		["test_loose_waste", func() -> void: _test_loose_waste()],
		["test_m2_gathering", func() -> void: _test_m2_gathering()],
		["test_m2_curing", func() -> void: _test_m2_curing()],
		["smoke_curing_skips", func() -> void: load("res://tests/smoke_curing_skips.gd").run(self)],
		["smoke_cure_steppers", func() -> void: load("res://tests/smoke_cure_steppers.gd").run(self)],
		["test_tall_grass", func() -> void: _test_tall_grass(_find_flat_site(60, 160))],
		["test_m3_survival", func() -> void: _test_m3_survival()],
		["test_m4_fire", func() -> void: _test_m4_fire(_find_flat_site(180, 120))],
		["test_m4_firewood", func() -> void: _test_m4_firewood(_find_flat_site(200, 140))],
		["test_m4_fire_pit", func() -> void: _test_m4_fire_pit(_find_flat_site(200, 140))],
		["test_m4_water_containers", func() -> void: _test_m4_water_containers(_find_flat_site(200, 140))],
		["test_m4_boiling", func() -> void: _test_m4_boiling(_find_flat_site(200, 140))],
		["test_m4_hot_stones", func() -> void: _test_m4_hot_stones(_find_flat_site(206, 146))],
		["test_m4_drying_rack", func() -> void: _test_m4_drying_rack(_find_flat_site(212, 152))],
		["test_m4_fire_hardening", func() -> void: _test_m4_fire_hardening(_find_flat_site(218, 158))],
		["test_m4_resin_glue", func() -> void: _test_m4_resin_glue(_find_flat_site(224, 164))],
		["test_m4_stone_knife", func() -> void: _test_m4_stone_knife(_find_flat_site(230, 170))],
		["test_m4_foraging_plants", func() -> void: _test_m4_foraging_plants()],
		["test_m4_cattail", func() -> void: _test_m4_cattail()],
		["test_plant_growth", func() -> void: _test_plant_growth()],
		["test_m4_spoilage", func() -> void: _test_m4_spoilage(_find_flat_site(236, 176))],
		["test_m4_food_drying", func() -> void: _test_m4_food_drying(_find_flat_site(242, 182))],
		["test_m4_acorns", func() -> void: _test_m4_acorns(_find_flat_site(248, 188))],
		["test_m4_mortar", func() -> void: _test_m4_mortar(_find_flat_site(254, 194))],
		["test_m4_ochre_glue", func() -> void: _test_m4_ochre_glue()],
		["test_m4_sparks", func() -> void: _test_m4_sparks(_find_flat_site(242, 200))],
		["test_m4_heat_treating", func() -> void: _test_m4_heat_treating(_find_flat_site(236, 206))],
		["test_m4_smoking", func() -> void: _test_m4_smoking(_find_flat_site(230, 212))],
		["test_m4_bowls_storage", func() -> void: _test_m4_bowls_storage(_find_flat_site(224, 218))],
		["test_m4_embers", func() -> void: _test_m4_embers(_find_flat_site(236, 176))],
		["test_m41_animals", func() -> void: _test_m41_animals(_find_flat_site(300, 300))],
		["test_m41_coppice", func() -> void: _test_m41_coppice()],
		["test_m41_traps", func() -> void: _test_m41_traps(_find_flat_site(320, 260))],
		["smoke_deadfall", func() -> void: load("res://tests/smoke_deadfall.gd").run(self, _find_flat_site(320, 260))],
		["test_m41_weaving", func() -> void: _test_m41_weaving(_find_flat_site(326, 250))],
		["test_storage", func() -> void: _test_storage(_find_flat_site(300, 260))],
		["test_planks_and_frames", func() -> void: _test_planks_and_frames(_find_flat_site(310, 280))],
		["test_offhand_and_maps", func() -> void: _test_offhand_and_maps(_find_flat_site(340, 300))],
		["test_wild_foods", func() -> void: _test_wild_foods()],
		["smoke_hints", func() -> void: load("res://tests/smoke_hints.gd").run(self)],
		["smoke_target_hints", func() -> void: load("res://tests/smoke_target_hints.gd").run(self, _find_flat_site(270, 110))],
		["smoke_first_day", func() -> void: load("res://tests/smoke_first_day.gd").run(self, _find_flat_site(270, 110))],
		["smoke_stone_age_fixes", func() -> void: load("res://tests/smoke_stone_age_fixes.gd").run(self)],
		["smoke_playtest_2_fixes", func() -> void: load("res://tests/smoke_playtest_2_fixes.gd").run(self)],
		["smoke_playtest_bug_fixes", func() -> void: load("res://tests/smoke_playtest_bug_fixes.gd").run(self)],
		["smoke_fire_clear", func() -> void: load("res://tests/smoke_fire_clear.gd").run(self)],
		["smoke_camp_respawn", func() -> void: load("res://tests/smoke_camp_respawn.gd").run(self, _find_flat_site(330, 150))],
		["smoke_discovery", func() -> void: load("res://tests/smoke_discovery.gd").run(self)],
		["smoke_camps", func() -> void: load("res://tests/smoke_camps.gd").run(self)],
		["smoke_camp_decay", func() -> void: load("res://tests/smoke_camp_decay.gd").run(self, _find_flat_site(360, 170))],
		["smoke_journal", func() -> void: load("res://tests/smoke_journal.gd").run(self)],
		["smoke_tech_tree", func() -> void: load("res://tests/smoke_tech_tree.gd").run(self)],
		["smoke_teaching", func() -> void: load("res://tests/smoke_teaching.gd").run(self)],
		["smoke_carvings_clues", func() -> void: load("res://tests/smoke_carvings_clues.gd").run(self)],
		["smoke_cave_camps", func() -> void: load("res://tests/smoke_cave_camps.gd").run(self)],
		["smoke_old_sites", func() -> void: load("res://tests/smoke_old_sites.gd").run(self)],
		["test_m41_hides", func() -> void: _test_m41_hides(_find_flat_site(330, 240))],
		["test_m41_tool_forms", func() -> void: _test_m41_tool_forms(_find_flat_site(334, 232))],
		["test_m41_bone_working", func() -> void: _test_m41_bone_working(_find_flat_site(346, 244))],
		["test_m41_fat_and_marrow", func() -> void: _test_m41_fat_and_marrow(_find_flat_site(346, 244))],
		["test_m41_raiders", func() -> void: _test_m41_raiders(_find_flat_site(346, 244))],
		["test_m41_species", func() -> void: _test_m41_species(_find_flat_site(330, 260))],
		["test_m41_bows", func() -> void: _test_m41_bows(_find_flat_site(300, 300))],
		["test_m41_net_and_pit", func() -> void: _test_m41_net_and_pit(_find_flat_site(312, 288))],
		["test_m41_clothes", func() -> void: _test_m41_clothes(_find_flat_site(330, 240))],
		["smoke_rain_gear", func() -> void: load("res://tests/smoke_rain_gear.gd").run(self, _find_flat_site(330, 240))],
		["test_m41_antler_and_more", func() -> void: _test_m41_antler_and_more(_find_flat_site(330, 240))],
		["test_m41_camp_and_drive", func() -> void: _test_m41_camp_and_drive(_find_flat_site(330, 240))],
		["test_m41_last_bits", func() -> void: _test_m41_last_bits()],
		["test_tool_wear", func() -> void: _test_tool_wear()],
		["test_mover", func() -> void: _test_mover(_find_flat_site(20, 150))],
		["test_swimming", func() -> void: _test_swimming()],
		["test_water_world", func() -> void: _test_water_world()],
		["test_world_details", func() -> void: _test_world_details()],
		["smoke_world_regions", func() -> void: load("res://tests/smoke_world_regions.gd").run(self)],
		["smoke_world_fill", func() -> void: load("res://tests/smoke_world_fill.gd").run(self)],
		["smoke_world_height", func() -> void: load("res://tests/smoke_world_height.gd").run(self)],
		["smoke_mountains", func() -> void: load("res://tests/smoke_mountains.gd").run(self)],
		["smoke_floodplain", func() -> void: load("res://tests/smoke_floodplain.gd").run(self)],
		["smoke_quarter_terrain", func() -> void: load("res://tests/smoke_quarter_terrain.gd").run(self)],
		["smoke_half_steps", func() -> void: load("res://tests/smoke_half_steps.gd").run(self)],
		["smoke_geology", func() -> void: load("res://tests/smoke_geology.gd").run(self)],
		["smoke_caves", func() -> void: load("res://tests/smoke_caves.gd").run(self)],
		["smoke_cave_sound", func() -> void: load("res://tests/smoke_cave_sound.gd").run(self)],
		["smoke_animal_sounds", func() -> void: load("res://tests/smoke_animal_sounds.gd").run(self)],
		["smoke_footsteps", func() -> void: load("res://tests/smoke_footsteps.gd").run(self)],
		["smoke_music", func() -> void: load("res://tests/smoke_music.gd").run(self)],
		["smoke_regions", func() -> void: load("res://tests/smoke_regions.gd").run(self)],
		["smoke_pack_columns", func() -> void: load("res://tests/smoke_pack_columns.gd").run(self)],
		["smoke_far_entities", func() -> void: load("res://tests/smoke_far_entities.gd").run(self)],
		["smoke_map_span", func() -> void: load("res://tests/smoke_map_span.gd").run(self)],
		["smoke_map_signs", func() -> void: load("res://tests/smoke_map_signs.gd").run(self, _find_flat_site(340, 300))],
		["smoke_map_slot", func() -> void: load("res://tests/smoke_map_slot.gd").run(self, _find_flat_site(340, 300))],
		["smoke_map_coverage", func() -> void: load("res://tests/smoke_map_coverage.gd").run(self, _find_flat_site(340, 300))],
		["smoke_basins", func() -> void: load("res://tests/smoke_basins.gd").run(self)],
		["smoke_sea", func() -> void: load("res://tests/smoke_sea.gd").run(self)],
		["smoke_sea_waves", func() -> void: load("res://tests/smoke_sea_waves.gd").run(self)],
		["smoke_sea_life", func() -> void: load("res://tests/smoke_sea_life.gd").run(self)],
		["smoke_coast_finds", func() -> void: load("res://tests/smoke_coast_finds.gd").run(self)],
		["smoke_islands", func() -> void: load("res://tests/smoke_islands.gd").run(self)],
		["smoke_seabirds", func() -> void: load("res://tests/smoke_seabirds.gd").run(self)],
		["smoke_sea_animals", func() -> void: load("res://tests/smoke_sea_animals.gd").run(self)],
		["smoke_seals", func() -> void: load("res://tests/smoke_seals.gd").run(self)],
		["smoke_squid_eels", func() -> void: load("res://tests/smoke_squid_eels.gd").run(self)],
		["smoke_cold_water", func() -> void: load("res://tests/smoke_cold_water.gd").run(self)],
		["smoke_storm_surge", func() -> void: load("res://tests/smoke_storm_surge.gd").run(self)],
		["smoke_sea_fog", func() -> void: load("res://tests/smoke_sea_fog.gd").run(self)],
		["smoke_tide_pools", func() -> void: load("res://tests/smoke_tide_pools.gd").run(self)],
		["smoke_river_fish", func() -> void: load("res://tests/smoke_river_fish.gd").run(self)],
		["smoke_sea_dangers", func() -> void: load("res://tests/smoke_sea_dangers.gd").run(self)],
		["smoke_sea_poisons", func() -> void: load("res://tests/smoke_sea_poisons.gd").run(self)],
		["smoke_chum", func() -> void: load("res://tests/smoke_chum.gd").run(self)],
		["smoke_fish_ponds", func() -> void: load("res://tests/smoke_fish_ponds.gd").run(self)],
		["smoke_tidal_weir", func() -> void: load("res://tests/smoke_tidal_weir.gd").run(self)],
		["smoke_region_jobs", func() -> void: load("res://tests/smoke_region_jobs.gd").run(self)],
		["smoke_lag_pass", func() -> void: load("res://tests/smoke_lag_pass.gd").run(self, _find_flat_site(420, 300))],
		["smoke_frame_budget", func() -> void: load("res://tests/smoke_frame_budget.gd").run(self)],
		["smoke_water_power", func() -> void: load("res://tests/smoke_water_power.gd").run(self)],
		["smoke_dams", func() -> void: load("res://tests/smoke_dams.gd").run(self)],
		["smoke_water_wait", func() -> void: load("res://tests/smoke_water_wait.gd").run(self)],
		["smoke_mills", func() -> void: load("res://tests/smoke_mills.gd").run(self, _find_flat_site(520, 380))],
		["smoke_power", func() -> void: load("res://tests/smoke_power.gd").run(self, _find_flat_site(560, 440))],
		["smoke_spin_parts", func() -> void: load("res://tests/smoke_spin_parts.gd").run(self)],
		["smoke_power_cache", func() -> void: load("res://tests/smoke_power_cache.gd").run(self)],
		["smoke_systems", func() -> void: load("res://tests/smoke_systems.gd").run(self)],
		["smoke_placed_things", func() -> void: load("res://tests/smoke_placed_things.gd").run(self, _find_flat_site(260, 330))],
		["smoke_beaver_dams", func() -> void: load("res://tests/smoke_beaver_dams.gd").run(self)],
		["smoke_streaming", func() -> void: load("res://tests/smoke_streaming.gd").run(self, _find_flat_site(150, 150))],
		["test_save_load", func() -> void: _test_save_load(main_site)],
		["smoke_quick_save", func() -> void: load("res://tests/smoke_quick_save.gd").run(self)],
		["test_block_storage", func() -> void: _test_block_storage(_find_flat_site(90, 200))],
		["test_shapes", func() -> void: _test_shapes(_find_flat_site(120, 230))],
		["test_walls", func() -> void: _test_walls(_find_flat_site(150, 260))],
		["smoke_double_doors", func() -> void: load("res://tests/smoke_double_doors.gd").run(self, _find_flat_site(190, 260))],
		["smoke_m5_stakes", func() -> void: load("res://tests/smoke_m5_stakes.gd").run(self, _find_flat_site(170, 280))],
		["smoke_m5_weir", func() -> void: load("res://tests/smoke_m5_weir.gd").run(self)],
		["smoke_fish_frames", func() -> void: load("res://tests/smoke_fish_frames.gd").run(self)],
		["smoke_weir_wood", func() -> void: load("res://tests/smoke_weir_wood.gd").run(self)],
		["smoke_m5_pigments", func() -> void: load("res://tests/smoke_m5_pigments.gd").run(self, _find_flat_site(350, 300))],
		["smoke_m5_farming", func() -> void: load("res://tests/smoke_m5_farming.gd").run(self, _find_flat_site(230, 330))],
		["smoke_sickle", func() -> void: load("res://tests/smoke_sickle.gd").run(self, _find_flat_site(250, 350))],
		["smoke_winter_grain", func() -> void: load("res://tests/smoke_winter_grain.gd").run(self, _find_flat_site(390, 270))],
		["test_rooms", func() -> void: _test_rooms(_find_flat_site(200, 300))],
		["test_beams", func() -> void: _test_beams(_find_flat_site(260, 330))],
		["test_answered_trails", func() -> void: _test_answered_trails(_find_flat_site(420, 300))],
		["test_roofs", func() -> void: _test_roofs(_find_flat_site(300, 380))],
		["test_cellars", func() -> void: _test_cellars(_find_flat_site(340, 140))],
		["smoke_store_rooms", func() -> void: load("res://tests/smoke_store_rooms.gd").run(self, _find_flat_site(340, 140))],
		["test_smokehouses", func() -> void: _test_smokehouses(_find_flat_site(380, 200))],
		["smoke_m5_husbandry", func() -> void: load("res://tests/smoke_m5_husbandry.gd").run(self, _find_flat_site(60, 380))],
		["smoke_husbandry_answers", func() -> void: load("res://tests/smoke_husbandry_answers.gd").run(self, _find_flat_site(90, 410))],
		["smoke_herding", func() -> void: load("res://tests/smoke_herding.gd").run(self, _find_flat_site(200, 440))],
		["smoke_pen_pass", func() -> void: load("res://tests/smoke_pen_pass.gd").run(self, _find_flat_site(200, 440))],
		["smoke_animal_ai", func() -> void: load("res://tests/smoke_animal_ai.gd").run(self, _find_flat_site(140, 440))],
		["smoke_typed_shared", func() -> void: load("res://tests/smoke_typed_shared.gd").run(self)],
		["smoke_animal_ai2", func() -> void: load("res://tests/smoke_animal_ai2.gd").run(self, _find_flat_site(100, 470))],
		["smoke_wild_stocks", func() -> void: load("res://tests/smoke_wild_stocks.gd").run(self, _find_flat_site(160, 470))],
		["smoke_settlements", func() -> void: load("res://tests/smoke_settlements.gd").run(self)],
		["smoke_lights", func() -> void: load("res://tests/smoke_lights.gd").run(self, _find_flat_site(420, 220))],
		["smoke_held_light_shadows", func() -> void: load("res://tests/smoke_held_light_shadows.gd").run(self)],
		["smoke_guide", func() -> void: load("res://tests/smoke_guide.gd").run(self)],
		["smoke_ui_style", func() -> void: load("res://tests/smoke_ui_style.gd").run(self)],
		["smoke_item_uses", func() -> void: load("res://tests/smoke_item_uses.gd").run(self)],
		["smoke_storage_place", func() -> void: load("res://tests/smoke_storage_place.gd").run(self, _find_flat_site(440, 160))],
		["smoke_racks", func() -> void: load("res://tests/smoke_racks.gd").run(self, _find_flat_site(460, 120))],
		["smoke_take_up", func() -> void: load("res://tests/smoke_take_up.gd").run(self, _find_flat_site(470, 140))],
		["smoke_dispatch_paths", func() -> void: load("res://tests/smoke_dispatch_paths.gd").run(self, _find_flat_site(490, 170))],
		["smoke_player_hud_answers", func() -> void: load("res://tests/smoke_player_hud_answers.gd").run(self)],
		["smoke_one_life_coop", func() -> void: load("res://tests/smoke_one_life_coop.gd").run(self, _find_flat_site(340, 160))],
		["smoke_bundles", func() -> void: load("res://tests/smoke_bundles.gd").run(self, _find_flat_site(480, 160))],
		["smoke_m5_haulers", func() -> void: load("res://tests/smoke_m5_haulers.gd").run(self, _find_flat_site(300, 420))],
		["smoke_m5_ground_stone", func() -> void: load("res://tests/smoke_m5_ground_stone.gd").run(self, _find_flat_site(380, 250))],
		["smoke_m5_mullein", func() -> void: load("res://tests/smoke_m5_mullein.gd").run(self)],
		["smoke_uproot", func() -> void: load("res://tests/smoke_uproot.gd").run(self, _find_flat_site(150, 200))],
		["smoke_remedies", func() -> void: load("res://tests/smoke_remedies.gd").run(self)],
		["smoke_m5_roof_corners", func() -> void: load("res://tests/smoke_m5_roof_corners.gd").run(self, _find_flat_site(200, 420))],
		["smoke_roof_layers", func() -> void: load("res://tests/smoke_roof_layers.gd").run(self, _find_flat_site(200, 420))],
		["smoke_woodwork_answers", func() -> void: load("res://tests/smoke_woodwork_answers.gd").run(self, _find_flat_site(300, 420))],
		["smoke_early_building", func() -> void: load("res://tests/smoke_early_building.gd").run(self, _find_flat_site(400, 420))],
		["smoke_place_ghost", func() -> void: load("res://tests/smoke_place_ghost.gd").run(self, _find_flat_site(430, 440))],
		["smoke_wall_blocks", func() -> void: load("res://tests/smoke_wall_blocks.gd").run(self, _find_flat_site(440, 450))],
		["smoke_building_answers", func() -> void: load("res://tests/smoke_building_answers.gd").run(self, _find_flat_site(430, 440))],
		["smoke_farming_art", func() -> void: load("res://tests/smoke_farming_art.gd").run(self)],
		["smoke_nest_art", func() -> void: load("res://tests/smoke_nest_art.gd").run(self)],
		["smoke_fire_art", func() -> void: load("res://tests/smoke_fire_art.gd").run(self)],
		["smoke_cook_views", func() -> void: load("res://tests/smoke_cook_views.gd").run(self, _find_flat_site(370, 170))],
		["smoke_tree_pack", func() -> void: load("res://tests/smoke_tree_pack.gd").run(self)],
		["smoke_video_memory", func() -> void: load("res://tests/smoke_video_memory.gd").run(self)],
		["smoke_pack_containers", func() -> void: load("res://tests/smoke_pack_containers.gd").run(self)],
		["smoke_pack_items", func() -> void: load("res://tests/smoke_pack_items.gd").run(self)],
		["smoke_piece_models", func() -> void: load("res://tests/smoke_piece_models.gd").run(self)],
		["smoke_building_joins", func() -> void: load("res://tests/smoke_building_joins.gd").run(self)],
		["smoke_water_curtain", func() -> void: load("res://tests/smoke_water_curtain.gd").run(self)],
		["smoke_craft_look", func() -> void: load("res://tests/smoke_craft_look.gd").run(self)],
		["smoke_craft_world", func() -> void: load("res://tests/smoke_craft_world.gd").run(self)],
		["smoke_hand_work", func() -> void: load("res://tests/smoke_hand_work.gd").run(self, _find_flat_site(170, 80))],
		["smoke_water_look", func() -> void: load("res://tests/smoke_water_look.gd").run(self)],
		["smoke_water_edges", func() -> void: load("res://tests/smoke_water_edges.gd").run(self)],
		["smoke_shallow_edges", func() -> void: load("res://tests/smoke_shallow_edges.gd").run(self)],
		["smoke_felling_look", func() -> void: load("res://tests/smoke_felling_look.gd").run(self)],
		["smoke_animal_look", func() -> void: load("res://tests/smoke_animal_look.gd").run(self)],
		["smoke_voxel_look", func() -> void: load("res://tests/smoke_voxel_look.gd").run(self)],
		["smoke_placed_tone", func() -> void: load("res://tests/smoke_placed_tone.gd").run(self)],
		["smoke_voxel_pieces", func() -> void: load("res://tests/smoke_voxel_pieces.gd").run(self)],
		["smoke_knap_stones", func() -> void: load("res://tests/smoke_knap_stones.gd").run(self, _find_flat_site(244, 206))],
		["smoke_moor", func() -> void: load("res://tests/smoke_moor.gd").run(self)],
		["smoke_moor_gives", func() -> void: load("res://tests/smoke_moor_gives.gd").run(self, _find_flat_site(150, 236))],
		["smoke_playtest_fixes", func() -> void: load("res://tests/smoke_playtest_fixes.gd").run(self, _find_flat_site(440, 260))],
		["smoke_spear_thrust", func() -> void: load("res://tests/smoke_spear_thrust.gd").run(self, _find_flat_site(360, 300))],
		["smoke_harpoon_line", func() -> void: load("res://tests/smoke_harpoon_line.gd").run(self, _find_flat_site(360, 300))],
		["smoke_strikes", func() -> void: load("res://tests/smoke_strikes.gd").run(self, _find_flat_site(360, 300))],
		["smoke_ground_raids", func() -> void: load("res://tests/smoke_ground_raids.gd").run(self, _find_flat_site(360, 300))],
		["smoke_tap_bark", func() -> void: load("res://tests/smoke_tap_bark.gd").run(self, Vector3i(-1, -1, -1))],
		["smoke_weather", func() -> void: load("res://tests/smoke_weather.gd").run(self, _find_flat_site(460, 320))],
		["smoke_latitude_food", func() -> void: load("res://tests/smoke_latitude_food.gd").run(self)],
		["smoke_wind", func() -> void: load("res://tests/smoke_wind.gd").run(self, _find_flat_site(460, 320))],
		["smoke_local_weather", func() -> void: load("res://tests/smoke_local_weather.gd").run(self, _find_flat_site(460, 320))],
		["smoke_winter", func() -> void: load("res://tests/smoke_winter.gd").run(self, _find_flat_site(460, 320))],
		["smoke_summer_heat", func() -> void: load("res://tests/smoke_summer_heat.gd").run(self, _find_flat_site(460, 320))],
		["smoke_mountain_snow", func() -> void: load("res://tests/smoke_mountain_snow.gd").run(self)],
		["smoke_season_look", func() -> void: load("res://tests/smoke_season_look.gd").run(self, _find_flat_site(460, 320))],
		["smoke_pottery", func() -> void: load("res://tests/smoke_pottery.gd").run(self, _find_flat_site(260, 160))],
		["smoke_pottery_answers", func() -> void: load("res://tests/smoke_pottery_answers.gd").run(self, _find_flat_site(280, 200))],
		["smoke_crucible", func() -> void: load("res://tests/smoke_crucible.gd").run(self, _find_flat_site(290, 220))],
		["smoke_juicing", func() -> void: load("res://tests/smoke_juicing.gd").run(self, _find_flat_site(306, 246))],
		["smoke_fruit_uses", func() -> void: load("res://tests/smoke_fruit_uses.gd").run(self, _find_flat_site(306, 246))],
		["smoke_press_seeds", func() -> void: load("res://tests/smoke_press_seeds.gd").run(self, _find_flat_site(324, 264))],
		["smoke_flax_uses", func() -> void: load("res://tests/smoke_flax_uses.gd").run(self, _find_flat_site(332, 272))],
		["smoke_dyes", func() -> void: load("res://tests/smoke_dyes.gd").run(self, _find_flat_site(312, 252))],
		["smoke_berry_preserves", func() -> void: load("res://tests/smoke_berry_preserves.gd").run(self, _find_flat_site(318, 258))],
		["smoke_grog", func() -> void: load("res://tests/smoke_crucible.gd").run_grog(self, _find_flat_site(290, 220))],
		["smoke_pounding", func() -> void: load("res://tests/smoke_pounding.gd").run(self, _find_flat_site(300, 240))],
		["smoke_fireclay_pieces", func() -> void: load("res://tests/smoke_fireclay_pieces.gd").run(self, _find_flat_site(290, 220))],
		["smoke_kiln", func() -> void: load("res://tests/smoke_kiln.gd").run(self, _find_flat_site(330, 260))],
		["smoke_lime", func() -> void: load("res://tests/smoke_lime.gd").run(self, _find_flat_site(336, 268))],
		["smoke_soaking_jars", func() -> void: load("res://tests/smoke_soaking_jars.gd").run(self, _find_flat_site(336, 268))],
		["smoke_oven", func() -> void: load("res://tests/smoke_oven.gd").run(self, _find_flat_site(342, 276))],
		["smoke_spinning", func() -> void: load("res://tests/smoke_spinning.gd").run(self, _find_flat_site(240, 260))],
		["smoke_cordage", func() -> void: load("res://tests/smoke_cordage.gd").run(self, _find_flat_site(250, 270))],
		["smoke_wildwood", func() -> void: load("res://tests/smoke_wildwood.gd").run(self, _find_flat_site(250, 270))],
		["smoke_taiga", func() -> void: load("res://tests/smoke_taiga.gd").run(self)],
		["smoke_litter_trails", func() -> void: load("res://tests/smoke_litter_trails.gd").run(self, _find_flat_site(262, 282))],
		["smoke_flax_crop", func() -> void: load("res://tests/smoke_flax_crop.gd").run(self, _find_flat_site(256, 276))],
		["smoke_soil_nutrients", func() -> void: load("res://tests/smoke_soil_nutrients.gd").run(self, _find_flat_site(470, 400))],
		["smoke_weeds_fallow", func() -> void: load("res://tests/smoke_weeds_fallow.gd").run(self, _find_flat_site(520, 430))],
		["smoke_weed_tufts", func() -> void: load("res://tests/smoke_weed_tufts.gd").run(self, _find_flat_site(540, 450))],
		["smoke_rope_ladders", func() -> void: load("res://tests/smoke_rope_ladders.gd").run(self, _find_flat_site(256, 290))],
		["smoke_canoes", func() -> void: load("res://tests/smoke_canoes.gd").run(self, _find_flat_site(360, 300))],
		["smoke_boats", func() -> void: load("res://tests/smoke_boats.gd").run(self, _find_flat_site(360, 300))],
		["smoke_star_sky", func() -> void: load("res://tests/smoke_star_sky.gd").run(self)],
		["smoke_sea_sighting", func() -> void: load("res://tests/smoke_star_sky.gd").sea_sighting(self)],
		["smoke_hand_lines", func() -> void: load("res://tests/smoke_hand_lines.gd").run(self, _find_flat_site(380, 320))],
		["smoke_steer_refusals", func() -> void: load("res://tests/smoke_steer_refusals.gd").run(self)],
		["smoke_rope_bridges", func() -> void: load("res://tests/smoke_rope_bridges.gd").run(self, _find_flat_site(300, 330))],
		["smoke_forwarding_all", func() -> void: load("res://tests/smoke_forwarding_all.gd").run(self)],
		["smoke_hoists", func() -> void: load("res://tests/smoke_hoists.gd").run(self, _find_flat_site(330, 300))],
		["smoke_trail_markers", func() -> void: load("res://tests/smoke_trail_markers.gd").run(self, _find_flat_site(340, 310))],
		["smoke_jimbo", func() -> void: load("res://tests/smoke_jimbo.gd").run(self, _find_flat_site(345, 320))],
		["smoke_block_prank", func() -> void: load("res://tests/smoke_block_prank.gd").run(self, _find_flat_site(345, 320))],   # PRANK: remove before release (Kyle, 2026-12-24)
		["smoke_god_mode", func() -> void: load("res://tests/smoke_god_mode.gd").run(self, Vector3i(-1, -1, -1))],
		["smoke_bug_report", func() -> void: load("res://tests/smoke_bug_report.gd").run(self)],
		["smoke_playtest_log", func() -> void: load("res://tests/smoke_playtest_log.gd").run(self)],
		["smoke_long_beds", func() -> void: load("res://tests/smoke_long_beds.gd").run(self, _find_flat_site(250, 280))],
		["smoke_copper_charcoal", func() -> void: load("res://tests/smoke_copper_charcoal.gd").run(self, _find_flat_site(300, 120))],
		["smoke_mining", func() -> void: load("res://tests/smoke_mining.gd").run(self, _find_flat_site(320, 140))],
		["smoke_cold_work", func() -> void: load("res://tests/smoke_cold_work.gd").run(self, _find_flat_site(330, 150))],
		["smoke_copper_stock", func() -> void: load("res://tests/smoke_copper_stock.gd").run(self, _find_flat_site(330, 150))],
		["smoke_antler_working", func() -> void: load("res://tests/smoke_antler_working.gd").run(self, _find_flat_site(335, 160))],
		["smoke_place_in_water", func() -> void: load("res://tests/smoke_place_in_water.gd").run(self, _find_flat_site(352, 160))],
		["smoke_smelting", func() -> void: load("res://tests/smoke_smelting.gd").run(self, _find_flat_site(340, 170))],
		["smoke_copper_tools", func() -> void: load("res://tests/smoke_copper_tools.gd").run(self, _find_flat_site(350, 190))],
		["smoke_tin_smelting", func() -> void: load("res://tests/smoke_tin_smelting.gd").run(self, _find_flat_site(350, 190))],
		["smoke_bronze", func() -> void: load("res://tests/smoke_bronze.gd").run(self, _find_flat_site(360, 210))],
		["smoke_bronze_working", func() -> void: load("res://tests/smoke_bronze_working.gd").run(self, _find_flat_site(360, 210))],
		["smoke_bronze_stock", func() -> void: load("res://tests/smoke_bronze_stock.gd").run(self, _find_flat_site(360, 210))],
		["smoke_bronze_chain", func() -> void: load("res://tests/smoke_bronze_chain.gd").run(self, _find_flat_site(360, 210))],
		["smoke_socketed_axe", func() -> void: load("res://tests/smoke_socketed_axe.gd").run(self, _find_flat_site(360, 210))],
		["smoke_pot_bellows", func() -> void: load("res://tests/smoke_pot_bellows.gd").run(self, _find_flat_site(380, 210))],
		["smoke_bronze_hoe", func() -> void: load("res://tests/smoke_bronze_hoe.gd").run(self, _find_flat_site(400, 210))],
		["smoke_smith_tongs", func() -> void: load("res://tests/smoke_smith_tongs.gd").run(self, _find_flat_site(420, 210))],
		["smoke_copper_path", func() -> void: load("res://tests/smoke_copper_path.gd").run(self, _find_flat_site(360, 200))],
		["smoke_copper_polish", func() -> void: load("res://tests/smoke_copper_polish.gd").run(self)],
		["smoke_material_advice", func() -> void: load("res://tests/smoke_material_advice.gd").run(self)],
		["smoke_ground_items", func() -> void: load("res://tests/smoke_ground_items.gd").run(self)],
		["smoke_item_pick", func() -> void: load("res://tests/smoke_item_pick.gd").run(self)],
		["smoke_plant_room", func() -> void: load("res://tests/smoke_plant_room.gd").run(self)],
		["smoke_ground_spots", func() -> void: load("res://tests/smoke_ground_spots.gd").run(self, _find_flat_site(410, 120))],
		["smoke_fire_spread", func() -> void: load("res://tests/smoke_fire_spread.gd").run(self, _find_flat_site(360, 160))],
		["smoke_fire_embers", func() -> void: load("res://tests/smoke_fire_embers.gd").run(self, _find_flat_site(360, 160))],
		["smoke_fire_burns", func() -> void: load("res://tests/smoke_fire_burns.gd").run(self, _find_flat_site(370, 150))],
		["smoke_fall_damage", func() -> void: load("res://tests/smoke_fall_damage.gd").run(self, _find_flat_site(370, 150))],
		["smoke_animal_falls", func() -> void: load("res://tests/smoke_animal_falls.gd").run(self, _find_flat_site(430, 300))],
		["smoke_held_stop", func() -> void: load("res://tests/smoke_held_stop.gd").run(self, _find_flat_site(450, 320))],
		["smoke_fire_upkeep", func() -> void: load("res://tests/smoke_fire_upkeep.gd").run(self, _find_flat_site(370, 150))],
		["smoke_fire_heat", func() -> void: load("res://tests/smoke_fire_heat.gd").run(self, _find_flat_site(370, 150))],
		["smoke_torch_lighting", func() -> void: load("res://tests/smoke_torch_lighting.gd").run(self, _find_flat_site(380, 140))],
		["smoke_woodpile_bulk", func() -> void: load("res://tests/smoke_woodpile_bulk.gd").run(self, _find_flat_site(372, 156))],
		["smoke_lightning", func() -> void: load("res://tests/smoke_lightning.gd").run(self, _find_flat_site(380, 180))],
		["smoke_lightning_fires", func() -> void: load("res://tests/smoke_lightning.gd").run_fires(self, _find_flat_site(380, 180))],
		["smoke_spike_pass", func() -> void: load("res://tests/smoke_spike_pass.gd").run(self, main_site)],
		["smoke_grass_creep_far", func() -> void: load("res://tests/smoke_grass_creep_far.gd").run(self)],
		["smoke_water_carriers", func() -> void: load("res://tests/smoke_water_carriers.gd").run(self, _find_flat_site(340, 160))],
		["smoke_sap", func() -> void: load("res://tests/smoke_sap.gd").run(self, _find_flat_site(150, 200))],
		["smoke_liquids_paint", func() -> void: load("res://tests/smoke_liquids_paint.gd").run(self, _find_flat_site(180, 230))],
		["smoke_stews", func() -> void: load("res://tests/smoke_stews.gd").run(self)],
		["smoke_souring", func() -> void: load("res://tests/smoke_souring.gd").run(self)],
		["smoke_dairy", func() -> void: load("res://tests/smoke_dairy.gd").run(self, _find_flat_site(316, 256))],
		["smoke_bee_nests", func() -> void: load("res://tests/smoke_bee_nests.gd").run(self)],
		["smoke_bear_honey_pit", func() -> void: load("res://tests/smoke_bear_honey_pit.gd").run(self, _find_flat_site(200, 440))],
		["smoke_jar_lids", func() -> void: load("res://tests/smoke_pickling.gd").run_lids(self)],
		["smoke_pickling", func() -> void: load("res://tests/smoke_pickling.gd").run(self, _find_flat_site(300, 200))],
		["smoke_salt_springs", func() -> void: SMOKE_SALT.run_springs(self)],
		["smoke_salt_brine", func() -> void: SMOKE_SALT.run_brine(self)],
		["smoke_salting", func() -> void: SMOKE_SALT.run_salting(self)],
		["smoke_salted_food", func() -> void: SMOKE_SALT.run_salted_food(self)],
		["smoke_salt_licks", func() -> void: load("res://tests/smoke_salt_licks.gd").run(self, _find_flat_site(600, 200))],
		["remesh_typical_chunk_ms", func() -> void: report["remesh_typical_chunk_ms"] = Benchmark.edit_test(world, Vector3(main_site) + Vector3(40, 0, 40), 200)],
		["test_heavy_digging", func() -> void: _test_heavy_digging(main_site)],
		["test_async_remesh", func() -> void: _test_async_remesh(main_site)],
		["test_answered_pouch", func() -> void: _test_answered_pouch()],
		["test_debug_time", func() -> void: _test_debug_time()],
		["test_answered_world", func() -> void: _test_answered_world()],
		["test_review_fixes", func() -> void: _test_review_fixes()],
		["test_trails", func() -> void: _test_trails(_find_flat_site(360, 360))],
		["smoke_fen", func() -> void: load("res://tests/smoke_fen.gd").run(self)],
		["smoke_soft_ground", func() -> void: load("res://tests/smoke_soft_ground.gd").run(self)],
		["smoke_footprints", func() -> void: load("res://tests/smoke_footprints.gd").run(self, _find_flat_site(160, 470))],
		["smoke_trail_look", func() -> void: load("res://tests/smoke_trail_look.gd").run(self)],
		["test_answered_grass", func() -> void: _test_answered_grass()],
		["smoke_grass_scatter", func() -> void: load("res://tests/smoke_grass_scatter.gd").run(self)],
		["smoke_grass_tufts", func() -> void: load("res://tests/smoke_grass_tufts.gd").run(self)],
		["smoke_grass_far", func() -> void: load("res://tests/smoke_grass_far.gd").run(self)],
		["smoke_grass_cells", func() -> void: load("res://tests/smoke_grass_cells.gd").run(self)],
		["smoke_grass_tone", func() -> void: load("res://tests/smoke_grass_tone.gd").run(self)],
		["smoke_grass_vary", func() -> void: load("res://tests/smoke_grass_vary.gd").run(self)],
		["smoke_grass_distance", func() -> void: load("res://tests/smoke_grass_distance.gd").run(self)],
		["smoke_low_trims", func() -> void: load("res://tests/smoke_low_trims.gd").run(self)],
		["smoke_grass_detail", func() -> void: load("res://tests/smoke_grass_detail.gd").run(self)],
		["smoke_grass_give_way", func() -> void: load("res://tests/smoke_grass_give_way.gd").run(self)],
		["smoke_plant_fade", func() -> void: load("res://tests/smoke_plant_fade.gd").run(self)],
		["smoke_entity_materials", func() -> void: load("res://tests/smoke_entity_materials.gd").run(self)],
		["smoke_draw_calls", func() -> void: load("res://tests/smoke_draw_calls.gd").run(self)],
		["smoke_ground_groups", func() -> void: load("res://tests/smoke_ground_groups.gd").run(self)],
		["smoke_chunk_culling", func() -> void: load("res://tests/smoke_chunk_culling.gd").run(self)],
		["smoke_far_nodes", func() -> void: load("res://tests/smoke_far_nodes.gd").run(self)],
		["smoke_plant_looks", func() -> void: load("res://tests/smoke_plant_looks.gd").run(self)],
		["smoke_stump_shoots", func() -> void: load("res://tests/smoke_stump_shoots.gd").run(self)],
		["smoke_berries", func() -> void: load("res://tests/smoke_berries.gd").run(self)],
		["smoke_mushrooms", func() -> void: load("res://tests/smoke_mushrooms.gd").run(self)],
		["smoke_mushroom_follow_ups", func() -> void: load("res://tests/smoke_mushroom_follow_ups.gd").run(self)],
		["smoke_far_art", func() -> void: load("res://tests/smoke_far_art.gd").run(self)],
		["test_answered_crafting", func() -> void: _test_answered_crafting(_find_flat_site(400, 100))],
		["test_coop", func() -> void: _test_coop(_find_flat_site(380, 380))],
		["smoke_coop_workpieces", func() -> void: load("res://tests/smoke_coop_workpieces.gd").run(self, _find_flat_site(390, 140))],
		["smoke_coop_sync", func() -> void: load("res://tests/smoke_coop_sync.gd").run(self)],
		["smoke_no_free_items", func() -> void: load("res://tests/smoke_no_free_items.gd").run(self, _find_flat_site(150, 390))],
		["smoke_piece_stacks", func() -> void: load("res://tests/smoke_piece_stacks.gd").run(self, _find_flat_site(150, 390))],
		["smoke_join_help", func() -> void: load("res://tests/smoke_join_help.gd").run(self)],
		["smoke_coop_joining", func() -> void: load("res://tests/smoke_coop_joining.gd").run(self)],
		["smoke_coop_land", func() -> void: load("res://tests/smoke_coop_land.gd").run(self)],
		["smoke_coop_invite", func() -> void: load("res://tests/smoke_coop_invite.gd").run(self)],
		["smoke_craft_choices", func() -> void: load("res://tests/smoke_craft_choices.gd").run(self, _find_flat_site(430, 160))],
		["smoke_emotes", func() -> void: load("res://tests/smoke_emotes.gd").run(self)],
		["smoke_chat", func() -> void: load("res://tests/smoke_chat.gd").run(self)],
		["smoke_options_sound", func() -> void: load("res://tests/smoke_options_sound.gd").run(self)],
		["smoke_outline_colours", func() -> void: load("res://tests/smoke_outline_colours.gd").run(self)],
		["smoke_widescreen", func() -> void: load("res://tests/smoke_widescreen.gd").run(self)],
		["smoke_loading_screen", func() -> void: load("res://tests/smoke_loading_screen.gd").run(self)],
		["smoke_loading_speed", func() -> void: load("res://tests/smoke_loading_speed.gd").run(self)],
		["smoke_start_menu", func() -> void: load("res://tests/smoke_start_menu.gd").run(self)],
		["smoke_text_size", func() -> void: load("res://tests/smoke_text_size.gd").run(self)],
		["smoke_updates", func() -> void: load("res://tests/smoke_updates.gd").run(self)],
		["smoke_user_data_move", func() -> void: load("res://tests/smoke_user_data_move.gd").run(self)],
		["smoke_world_lighting", func() -> void: load("res://tests/smoke_world_lighting.gd").run(self)],
		["smoke_motions", func() -> void: load("res://tests/smoke_motions.gd").run(self)],
		["smoke_motion_pack", func() -> void: load("res://tests/smoke_motion_pack.gd").run(self)],
		["smoke_review_fixes", func() -> void: load("res://tests/smoke_review_fixes.gd").run(self)],
		["smoke_review_two", func() -> void: load("res://tests/smoke_review_two.gd").run(self, _find_flat_site(420, 300))],
		["smoke_review_answers", func() -> void: load("res://tests/smoke_review_answers.gd").run(self, _find_flat_site(360, 160))],
		["smoke_player_look", func() -> void: load("res://tests/smoke_player_look.gd").run(self)],
		["smoke_character_look", func() -> void: load("res://tests/smoke_character_look.gd").run(self)],
		["smoke_classes", func() -> void: load("res://tests/smoke_classes.gd").run(self)],
		["smoke_hitches", func() -> void: load("res://tests/smoke_hitches.gd").run(self, _find_flat_site(420, 300))],
		["smoke_gen_fingerprint", func() -> void: load("res://tests/smoke_gen_fingerprint.gd").run(self)],
	]


# ---------------------------------------------------------------------------

## `twice` also makes the world on one thread, compares the two and keeps the
## second as the first fixture world (_run_fixture).
func _test_generation(twice: bool) -> void:
	print("-- world generation")
	var t0 := Time.get_ticks_usec()
	world = VoxelWorld.new()
	root.add_child(world)
	world.generate(SEED, true)
	report["gen_threaded_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	report["gen_stats"] = world.gen_stats
	var t1 := Time.get_ticks_usec()
	var w2: VoxelWorld = null
	if twice:
		w2 = VoxelWorld.new()
		w2.generate(SEED, false)
		report["gen_single_thread_ms"] = (Time.get_ticks_usec() - t1) / 1000.0
	# Blocks are filled per column on demand (world generation phase 2): fill
	# both whole, on all threads and on one, to compare them.
	var t2 := Time.get_ticks_usec()
	world.fill_all(true)
	report["fill_threaded_ms"] = (Time.get_ticks_usec() - t2) / 1000.0
	if twice:
		w2.fill_all(false)
		var same := world.chunks.size() == w2.chunks.size()
		for k in world.chunks:
			if not w2.chunks.has(k) or world.chunks[k].blocks != w2.chunks[k].blocks:
				same = false
				break
		check(same, "threaded and single-thread generation are identical (deterministic)")
		check(world.generated_entities.size() == w2.generated_entities.size(), "same entity count both runs")
	gen_fingerprint = load("res://tests/smoke_gen_fingerprint.gd").fingerprint(world)
	var counts := {}
	for m in VoxelDefs.BUILTIN.size():
		counts[VoxelDefs.material_name(m)] = 0
	for c in world.chunks.values():
		for m in VoxelDefs.BUILTIN.size():
			counts[VoxelDefs.material_name(m)] += c.blocks.count(m)
	report["block_counts"] = counts
	for name in ["Granite", "Limestone", "Chert", "Dirt", "Grass", "Sand", "Gravel", "Clay", "Water"]:
		check(counts[name] > 0, "world contains %s" % name)
	check(counts["Loose dirt"] + counts["Sod block"] == 0, "no harvested materials in a fresh world")
	var species := {}
	var kinds := {}
	for e in world.generated_entities:
		var k: String = e["type"] if e["type"] != "item" else e["item"]
		kinds[k] = int(kinds.get(k, 0)) + 1
		if e["type"] == "tree":
			species[e["species"]] = true
	report["scatter"] = kinds
	check(int(kinds.get("tree", 0)) > 300, "forest has trees (%d)" % int(kinds.get("tree", 0)))
	# Beech and linden grow only in the wildwood, south of the first map (smoke_wildwood), alders only in the floodplains' carr (smoke_floodplain), larches only in the taiga (smoke_taiga).
	var missing: Array[String] = []
	for sp in ["pine", "spruce", "yew", "oak", "birch", "elm"]:
		if not species.has(sp):
			missing.append(sp)
	check(missing.is_empty(), "every tree species of the first map is present, the bow woods elm and yew too (%s)" % ", ".join(species.keys()))
	check(int(kinds.get("stick", 0)) > 100, "fallen sticks lie under the trees (%d)" % int(kinds.get("stick", 0)))
	# Block, 2026-12-25: hammerstones are struck from bank cobbles, knapping stones; only an old knapping camp leaves one.
	check(int(kinds.get("chert_nodule", 0)) > 30 and int(kinds.get("hammerstone", 0)) * 20 < int(kinds.get("chert_nodule", 0)),
		"cobbles (knapping stones; hammerstones only at old camps) along the stream (%d, %d)" % [int(kinds.get("chert_nodule", 0)), int(kinds.get("hammerstone", 0))])
	check(int(kinds.get("chert_nodule", 0)) > 10, "chert nodules on the limestone hill (%d)" % int(kinds.get("chert_nodule", 0)))
	check(int(kinds.get("plant", 0)) > 20, "nettle patches in the valley (%d)" % int(kinds.get("plant", 0)))
	if twice:
		var same_scatter := true
		for i in world.generated_entities.size():
			if (world.generated_entities[i]["pos"] as Vector3) != (w2.generated_entities[i]["pos"] as Vector3):
				same_scatter = false
				break
		check(same_scatter, "scatter is deterministic")
		spare_world = w2
	entities = EntityManager.new()
	root.add_child(entities)
	GeneratedEntities.spawn_all(world, entities)
	_test_world_layout()


## World generation phase 1 (decided by Block): bigger map, biomes, a river,
## streams joining it and ponds, each at its own still water level.
func _test_world_layout() -> void:
	print("-- world layout (generation phase 1)")
	check(world.size_blocks == Vector3i(1024, 384, 1024), "the map is 1024 x 384 x 1024 blocks (Block, Q32; 384 tall, Block, question 3830)")
	var gs: Dictionary = world.gen_stats
	check(int(gs.get("streams", 0)) >= 3 and int(gs.get("ponds", 0)) >= 3,
		"%d streams join the river and %d ponds lie in hollows" % [int(gs.get("streams", 0)), int(gs.get("ponds", 0))])
	# Water surface levels: the river steps down, streams and ponds add more.
	var levels := {}
	var spills := 0
	var hmax := 0
	var hmin := 999
	var w := world.size_blocks.x
	for z in range(0, world.size_blocks.z, 2):
		for x in range(0, w, 2):
			var h: int = world.gen_height(x, z)
			hmax = maxi(hmax, h)
			hmin = mini(hmin, h)
			if world.get_block(x, h + 1, z) != VoxelDefs.WATER:
				continue
			var top := h + 1
			while world.get_block(x, top + 1, z) == VoxelDefs.WATER:
				top += 1
			levels[top] = true
			# Still water must never stand beside open air (it doesn't flow).
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var nz: int = z + d.y
				# A step down to lower water is a small fall, which is fine (the
				# lower water's shallow ring stands on a bed half block, question 920).
				if nx >= 0 and nz >= 0 and nx < w and nz < world.size_blocks.z and world.get_block(nx, top, nz) == VoxelDefs.AIR \
						and world.get_block(nx, top - 1, nz) != VoxelDefs.WATER and not world.is_wet_half(nx, top - 1, nz):
					spills += 1
					if spills <= 5:
						print("    spill at ", Vector3i(x, top, z), " -> ", Vector2i(nx, nz))
	check(levels.size() >= 4, "water lies at %d different levels %s" % [levels.size(), str(levels.keys())])
	check(spills == 0, "no water stands beside open air (%d spots)" % spills)
	check(hmax - hmin >= 35, "hills rise well above the river (ground %d to %d)" % [hmin, hmax])
	var trees := 0
	var conifers := 0
	for e in world.generated_entities:
		if e["type"] == "tree":
			trees += 1
			if e["species"] == "pine" or e["species"] == "spruce":
				conifers += 1
	check(conifers > trees / 5 and conifers < trees, "pine and spruce on the hills, oak and birch below (%d of %d trees)" % [conifers, trees])
	var ids_ok := true
	for k in world.generated_entities.size():
		var gid := int(world.generated_entities[k]["id"])
		if not GeneratedEntities.is_generated_id(gid) or entities.get_entity(gid).is_empty() \
				or is_same(entities.get_entity(gid), world.generated_entities[k]):
			ids_ok = false
			break
	check(ids_ok, "generated entities have ids from their chunk column, and the manager holds copies")
	var sv := GeneratedEntities.to_save(world, entities)
	check((sv["list"] as Array).is_empty() and (sv["removed"] as PackedInt64Array).is_empty(), "an untouched world saves no generated entities")


func _test_meshing() -> void:
	print("-- meshing")
	renderer = ChunkRenderer.new(world)
	root.add_child(renderer)
	var st := renderer.build_all_now()
	report["mesh_all"] = st
	report["mesh_all_per_chunk_cpu_ms"] = st["cpu_ms_total"] / maxf(1.0, st["chunks_meshed"])
	check(st["tris"] > 10000, "terrain meshed (%d triangles in %d chunks)" % [st["tris"], st["chunks_meshed"]])
	var bad := 0
	var total := 0
	for cc in [Vector3i(6, 1 + (Basins.LIFT >> 4), 8), Vector3i(10, 1 + (Basins.LIFT >> 4), 10), Vector3i(4, 1 + (Basins.LIFT >> 4), 4)]:
		var res := ChunkMesher.build(world.snapshot_for_mesh(cc))
		var a: Array = res["opaque"]
		if a.is_empty():
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var cr := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]])
			total += 1
			if cr.dot(n[idx[t]]) >= 0.0:
				bad += 1
	check(total > 0 and bad == 0, "all %d sampled triangles wound clockwise for their normal" % total)


func _test_textures() -> void:
	print("-- block textures (textures.json, texture array, mesh layers)")
	check(BlockTextures.errors().is_empty(), "textures.json validates with no errors %s" % str(BlockTextures.errors()))
	var n := BlockTextures.layer_count()
	check(n >= 23 and BlockTextures.layer_name(0) == "(white)", "%d texture layers, layer 0 is plain white" % n)
	var arr := BlockTextures.texture_array()
	check(arr.get_layers() == n and arr.get_width() == BlockTextures.tile_size() and arr.get_height() == BlockTextures.tile_size(),
		"texture array has %d layers of %dx%d" % [arr.get_layers(), arr.get_width(), arr.get_height()])
	var pages := BlockTextures.entity_texture_pages()
	var en := BlockTextures.entity_layer_count()
	var page_n := BlockTextures.ENTITY_PAGE_LAYERS
	var in_pages := 0
	var pages_ok := pages.size() == BlockTextures.ENTITY_PAGE_PARAMS.size()
	for i in pages.size():
		var want := clampi(en - i * page_n, 0, page_n)
		pages_ok = pages_ok and pages[i].get_width() == BlockTextures.tile_size() and pages[i].get_layers() == maxi(want, 1)
		in_pages += want
	check(pages_ok and in_pages == en and BlockTextures.entity_layer_name(0) == "(white)",
		"the %d entity texture layers fill %d pages of %d in order, layer 0 plain white, an empty page one white layer"
		% [en, ceili(float(en) / page_n), page_n])
	# Direct3D 12 crashes on a texture of more than 4096 layers x mip levels
	# (600 layers in one array crashed every Windows run, 2026-12-24); CI runs
	# Vulkan on Linux and would never see it. Every open pull request merged
	# together would have put 643 layers in one entity array (Kyle,
	# 2026-12-24), so the entity textures come in pages.
	var subres := BlockTextures.subresource_counts()
	var subres_ok := subres.size() >= 2 and arr.has_mipmaps() and subres[0] > arr.get_layers() and subres[1] > mini(en, page_n)
	for c in subres:
		subres_ok = subres_ok and c <= BlockTextures.MAX_SUBRESOURCES
	check(subres_ok and page_n * ((BlockTextures._db()["entity_images"][0] as Image).get_mipmap_count() + 1) <= BlockTextures.MAX_SUBRESOURCES,
		"every texture array's layers x mip levels (%s), and a full entity page's, stay within Direct3D 12's %d" % [str(subres), BlockTextures.MAX_SUBRESOURCES])
	# The shaders find a layer's page by the same page size and page count.
	var inc := FileAccess.get_file_as_string("res://scripts/entities/entity_pages.gdshaderinc")
	var inc_ok := inc.contains("#define ENTITY_PAGE %d.0" % page_n)
	for pname in BlockTextures.ENTITY_PAGE_PARAMS:
		inc_ok = inc_ok and inc.contains("uniform sampler2DArray %s :" % pname)
	inc_ok = inc_ok and not inc.contains("uniform sampler2DArray textures_%d " % (BlockTextures.ENTITY_PAGE_PARAMS.size() + 1))
	check(inc_ok, "entity_pages.gdshaderinc pages by %d layers and has one uniform per page (%d)" % [page_n, BlockTextures.ENTITY_PAGE_PARAMS.size()])
	# No shader reads the entity array but through the pages.
	var lone: Array[String] = []
	for dir in ["res://scripts/entities/", "res://scripts/player/", "res://scripts/world/", "res://scripts/ui/"]:
		for fname in DirAccess.get_files_at(dir):
			if fname.ends_with(".gdshader"):
				var src := FileAccess.get_file_as_string(dir + fname)
				if src.contains("uniform sampler2DArray textures ") or src.contains("texture(textures,") or src.contains("textureGrad(textures,"):
					lone.append(fname)
	check(lone.is_empty(), "every shader reads the entity textures through entity_pages.gdshaderinc %s" % str(lone))
	# Cutting into pages keeps the order: 1,100 layers make pages of 512, 512 and 76.
	var many: Array[Image] = []
	for i in 1100:
		many.append(BlockTextures._db()["entity_images"][i % en])
	var cut := BlockTextures._pages(many)
	check(cut.size() == 3 and (cut[0] as Array).size() == page_n and (cut[2] as Array).size() == 1100 - 2 * page_n
		and (cut[1] as Array)[0] == many[page_n] and (cut[2] as Array)[0] == many[2 * page_n],
		"entity layers are cut into pages in order (%s)" % str(cut.map(func(c: Array) -> int: return c.size())))
	var diag := BlockTextures.entity_layer("pathdiag.trail_earth")
	var bark := BlockTextures.entity_layer("bark.oak")
	check(diag > 0 and diag < n and BlockTextures.layer_name(diag) == "trail_earth_1_diag"
		and bark > 0 and BlockTextures.entity_layer_name(bark) == "bark_oak",
		"the diagonal path drawings are in the block array the ground shader reads, bark in the entity array")
	check(BlockTextures.is_textured(VoxelDefs.GRASS, 0) and BlockTextures.is_textured(VoxelDefs.GRASS, 1)
		and BlockTextures.is_textured(VoxelDefs.DIRT, 1) and BlockTextures.is_textured(VoxelDefs.GRANITE, 0),
		"grass, dirt and granite are textured")
	var missing := []
	for m in range(1, VoxelDefs.BUILTIN.size()):
		for fi in 3:
			if m != VoxelDefs.WATER and not BlockTextures.is_textured(m, fi) and not missing.has(VoxelDefs.material_name(m)):
				missing.append(VoxelDefs.material_name(m))
	check(missing.is_empty() and not BlockTextures.is_textured(VoxelDefs.WATER, 0),
		"every solid block has art on every face; water is drawn on its own %s" % str(missing))
	var t := BlockTextures.mesh_table()
	var s := BlockTextures.STRIDE
	check(t[VoxelDefs.GRASS * s + 4] == t[VoxelDefs.DIRT * s] and t[VoxelDefs.GRASS * s + 5] == t[VoxelDefs.DIRT * s + 1],
		"grass bottom shares the dirt layers (one copy per image list)")
	# Meshes carry a valid layer per vertex; upward grass faces use grass-top layers.
	var top0: int = t[VoxelDefs.GRASS * s]
	var top1: int = top0 + t[VoxelDefs.GRASS * s + 1]
	var bad := 0
	var verts := 0
	var grass_up := 0
	var grass_shades := {}
	for cc in [Vector3i(6, 1 + (Basins.LIFT >> 4), 8), Vector3i(10, 1 + (Basins.LIFT >> 4), 10), Vector3i(4, 1 + (Basins.LIFT >> 4), 4)]:
		var a: Array = ChunkMesher.build(world.snapshot_for_mesh(cc))["opaque"]
		if a.is_empty():
			continue
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		if uv.size() != v.size():
			bad += 1
			continue
		for i in uv.size():
			verts += 1
			var l := int(uv[i].x)
			# After the point: the face's look in 32nds and how near water it lies (blocks.gdshader).
			if l < 0 or l >= n or fposmod(uv[i].x * 128.0, 1.0) != 0.0 or int((uv[i].x - l) * 128.0) % 4 > 2:
				bad += 1
			if nrm[i].y > 0.5 and l >= top0 and l < top1:
				grass_up += 1
				var gc: Color = (a[Mesh.ARRAY_COLOR] as PackedColorArray)[i]
				grass_shades[snappedf(gc.r, 0.001)] = true
	check(verts > 0 and bad == 0, "all %d sampled vertices carry a layer index in 0-%d and whole look bits" % [verts, n - 1])
	check(grass_up > 0, "upward grass faces use the grass-top layers (%d vertices)" % grass_up)
	# Textured faces carry no per-block brightness tint (Kyle, 2026-12-21: open
	# ground showed light and dark squares), so open grass tops all share one
	# shade, darkened only at corners something crowds (corner shading; Block, 2026-12-28).
	var odd: Array = grass_shades.keys().filter(func(g: float) -> bool: return not ChunkMesher.CORNER_SHADE.any(func(c: float) -> bool: return absf(c - g) < 0.002))
	check(grass_shades.has(1.0) and odd.is_empty(), "every open grass top is drawn at one shade but for its corner shading %s" % str(grass_shades.keys()))
	# Without a table (old snapshot) the mesher falls back to flat colours.
	var snap := world.snapshot_for_mesh(Vector3i(6, 1, 8))
	snap.erase("tex")
	var plain: Array = ChunkMesher.build(snap)["opaque"]
	var all_zero := true
	if not plain.is_empty():
		for u in (plain[Mesh.ARRAY_TEX_UV] as PackedVector2Array):
			if u.x != 0.0:
				all_zero = false
				break
	check(all_zero, "a snapshot without a texture table meshes untextured")
	check(BlockTextures.entity_layer("bark.oak") > 0 and BlockTextures.entity_layer("foliage.spruce") > 0
		and BlockTextures.entity_layer("plant.nettle") > 0 and BlockTextures.entity_layer("bark.nothing") == -1,
		"trees and nettles have texture layers; unknown species fall back to flat colour")
	var no_icon: Array[String] = []
	for iid in GameData.items():
		if BlockTextures.icon(String(iid)) == null:
			no_icon.append(String(iid))
	check(no_icon.is_empty() and BlockTextures.icon("no_such_item") == null,
		"every item has a painted icon; unknown items keep the drawn placeholder (missing: %s)" % ", ".join(no_icon))
	var no_wood: Array[String] = []
	for sp in TreeLogic.SPECIES:
		if BlockTextures.entity_layer("bark." + sp) <= 0 or BlockTextures.entity_layer("endgrain." + sp) <= 0:
			no_wood.append(String(sp))
	check(no_wood.is_empty(), "every tree species has bark and end grain for logs and stumps (missing: %s)" % ", ".join(no_wood))
	var no_surf: Array[String] = []
	for k in ["surface.wood", "surface.char", "surface.ash", "surface.tinder", "surface.stone", "detail.stone", "detail.wood", "detail.fibre", "detail.soft"]:
		if BlockTextures.entity_layer(k) <= 0:
			no_surf.append(k)
	check(no_surf.is_empty(), "built pieces and items on the ground have their surface and detail textures (missing: %s)" % ", ".join(no_surf))
	check(EntityViews.ground_detail("chert_nodule") == "stone" and EntityViews.ground_detail("stick") == "wood"
		and EntityViews.ground_detail("cordage") == "fibre" and EntityViews.ground_detail("meat_raw") == "soft",
		"items on the ground pick a stone, wood, fibre or soft detail texture")
	var gd := EntityViews.tex_data("detail.wood", 2, 1.25)
	check(gd.r > 0.0 and is_equal_approx(gd.g, 2.0), "ground items use the tinted three-sided texture mode")
	var no_sprite: Array[String] = []
	for sp in GameData.plants_cfg("species"):
		if BlockTextures.entity_layer("plant." + String(sp)) <= 0:
			no_sprite.append(String(sp))
	check(no_sprite.is_empty(), "every wild plant species has a sprite (missing: %s)" % ", ".join(no_sprite))
	var bad_models: Array[String] = []
	var flat := func(_look: Array) -> Material: return StandardMaterial3D.new()
	for tid in ["digging_stick_improvised", "digging_stick_basic", "digging_stick_refined", "wooden_spade", "hammerstone",
			"stone_hand_axe", "hafted_stone_axe", "stone_knife", "tongs", "fire_drill", "bow_drill",
			"wooden_mallet", "club", "throwing_stick", "wooden_spear", "leister", "scraper", "grass_brush",
			"stone_tipped_spear", "bow", "spear_thrower", "bone_awl", "bone_needle", "pressure_flaker", "chert_flake", "mussel_shell", "pyrite"]:
		var hm := HeldModels.build(tid, flat)
		if hm == null or hm.get_child_count() == 0:
			bad_models.append(tid)
		if hm != null:
			hm.free()
	check(bad_models.is_empty() and HeldModels.build("stick", flat) == null,
		"every hand tool has a jointed held model; other items fall back (missing: %s)" % ", ".join(bad_models))
	var no_pack: Array[String] = []
	for tid in HeldModels.PACK:
		var pm := HeldModels.pack_model(String(tid))
		if pm == null or pm.find_children("*", "MeshInstance3D", true, false).is_empty() or not GameData.items().has(tid):
			no_pack.append(String(tid))
		if pm != null:
			pm.free()
	check(no_pack.is_empty(), "every tool in Block's tool pack loads its model for a real item (failed: %s)" % ", ".join(no_pack))
	check(load(EntityViews.FLAME_SHADER) is Shader and load(EntityViews.SURFACE_SHADER) is Shader,
		"the fire flame and built-piece shaders load")
	# Mortars, bark boxes and lined pits are drawn textured (stone, birch bark, grass).
	var em := EntityManager.new()
	var ev := EntityViews.new(em)
	var placed: Array[int] = [
		em.add({"type": "mortar", "pos": Vector3.ZERO, "stack": {"item": "stone_mortar"}, "load": {}, "work": 0.0, "done": []}),
		em.add({"type": "storage", "pos": Vector3.ZERO, "item": {"item": "bark_box", "count": 1, "sealed": true, "contents": [null, null, null, null, null, null]}}),
		em.add({"type": "storage", "pos": Vector3.ZERO, "pit": "cut_grass", "contents": [{"item": "acorns", "count": 3}, null, null]})]
	var flat_pieces: Array[int] = []
	for pid in placed:
		var node: Node3D = ev._nodes.get(pid)
		# The body mesh is added last, after its parts.
		var body: MeshInstance3D = null
		if node != null and node.get_child_count() > 0:
			body = node.get_child(node.get_child_count() - 1) as MeshInstance3D
		if body == null or not (body.material_override is ShaderMaterial):
			flat_pieces.append(pid)
	check(flat_pieces.is_empty(), "mortar, bark box and storage pit are drawn with textures")
	# Traps and the food, pelts and hides on a drying rack are textured too.
	var tex_bad: Array[String] = []
	for kind in ["snare", "deadfall", "fish_trap", "gorge_line", "fishing_net", "pit_cover"]:
		var tid := em.add({"type": "trap", "kind": kind, "pos": Vector3.ZERO, "stack": {"item": kind}, "kept": [], "catch": "hare" if kind == "snare" else ""})
		var tn: Node3D = ev._nodes.get(tid)
		var tb: MeshInstance3D = null
		if tn != null and tn.get_child_count() > 0:
			tb = tn.get_child(tn.get_child_count() - 1) as MeshInstance3D
		if tb == null or not (tb.material_override is ShaderMaterial):
			tex_bad.append(kind)
		if kind == "snare" and (tn == null or tn.find_child("Animal_hare", true, false) == null):
			tex_bad.append("snare catch model")
	for item in ["fish_raw", "meat_smoked", "cattail_root_dried", "nettle_tops", "hare_pelt_scraped", "wolf_pelt_scraped", "wolf_hide_bare", "birch_bark"]:
		if not (StorageMeshes._rack_look(ev, item)[1] is ShaderMaterial):
			tex_bad.append(item)
	check(tex_bad.is_empty(), "traps, caught game and drying-rack pieces are textured (flat: %s)" % ", ".join(tex_bad))
	# Kept beehives (log and bark) are textured, with bees about an occupied one.
	var hive_bad: Array[String] = []
	for hv in ["log_hive", "bark_hive"]:
		var hid := em.add({"type": "beehive", "pos": Vector3.ZERO, "stack": Quality.make_stack(hv), "bees": true})
		var hn: Node3D = ev._nodes.get(hid)
		var hb: MeshInstance3D = null
		if hn != null and hn.get_child_count() > 0:
			hb = hn.get_child(hn.get_child_count() - 1) as MeshInstance3D
		# Drawn from Block's item pack (his hive model, then the bees) or,
		# without one, built and textured.
		var from_pack := not BlockTextures.model("item." + hv).is_empty() or VoxelItems.has_model(hv)
		if from_pack:
			if hn == null or hn.get_child_count() < 8:
				hive_bad.append(hv)
		elif hb == null or not (hb.material_override is ShaderMaterial) or hn.get_child_count() < 8:
			hive_bad.append(hv)
	check(hive_bad.is_empty(), "kept log and bark hives are drawn from Block's pack or textured, with bees (flat: %s)" % ", ".join(hive_bad))
	# Every species has a jointed, textured wildlife model, alive and as a carcass.
	var no_model: Array[String] = []
	for sp in Animals.cfg("species"):
		var alive := AnimalModels.build({"type": "animal", "species": sp, "id": 1})
		var dead := AnimalModels.build({"type": "carcass", "species": sp, "step": 1, "spoil": 1.5}, 3)
		var parts := 2 if ShoreLifeModels.has(String(sp)) or SeaModels.has(String(sp)) else 5   # a small voxel fish is two whole meshes, front and tail
		if not (alive is AnimalRig) or dead == null or alive.get_node("Body").get_child_count() < parts:
			no_model.append(String(sp))
		for tex_name in ["fur_hare", "fur_wolf", "feathers_grouse", "skin_trout", "flesh"]:
			if BlockTextures.entity_layer("surface." + tex_name) < 0:
				no_model.append("surface." + tex_name)
		if alive != null:
			alive.free()
		if dead != null:
			dead.free()
	check(no_model.is_empty() and AnimalModels.build({"type": "animal", "species": "unicorn"}) == null,
		"every animal species has a textured model, alive and as a carcass (missing: %s)" % ", ".join(no_model))
	ev.free()
	em.free()


func _approx(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps


func _test_data() -> void:
	print("-- data files (materials.json, items.json)")
	check(GameData.errors().is_empty(), "data validates with no errors %s" % str(GameData.errors()))
	check(GameData.items().size() >= 17 and GameData.materials().size() >= 14, "%d items, %d materials loaded" % [GameData.items().size(), GameData.materials().size()])
	var bad := []
	for id in GameData.items():
		var st := Quality.make_stack(id)
		if ToolDefs.is_tool_item(id) and not (float(st["q"]) >= 1.0 and float(st["q"]) <= 100.0):
			bad.append(id)
	check(bad.is_empty(), "every tool gets a default quality in 1-100 %s" % str(bad))
	check(GameData.voxel_id("LOOSE_DIRT") == VoxelDefs.LOOSE_DIRT and ItemDefs.places_cell("dirt") == VoxelDefs.LOOSE_DIRT,
		"items map to voxel materials by name")


func _test_quality() -> void:
	print("-- quality rule")
	var c := Quality.combine([{"q": 90.0, "weight": 0.5}, {"q": 20.0, "weight": 0.5}])
	check(_approx(c["mean"], 55.0) and _approx(c["base"], 40.0) and c["capped"], "weakest part caps the item: mean 55, weakest 20 -> 40")
	check(_approx(Quality.modifier([0.5])["value"], 0.6) and _approx(Quality.modifier([1.5])["value"], 1.1)
		and _approx(Quality.modifier([0.9, 0.9])["value"], 0.81), "process modifiers multiply, clamped to 0.6-1.1")
	check(_approx(Quality.compute([{"q": 100.0, "weight": 1.0}], [1.1], "improvised")["final"], 40.0)
		and _approx(Quality.compute([{"q": 100.0, "weight": 1.0}], [1.1], "basic")["final"], 70.0)
		and _approx(Quality.compute([{"q": 95.0, "weight": 1.0}], [1.0], "refined")["final"], 95.0), "stage ceilings 40 / 70 / 100")
	check(_approx(Quality.compute([{"q": 0.0, "weight": 1.0}], [], "refined")["final"], 1.0), "quality never drops below 1")
	check(Quality.tier(24.9) == "Poor" and Quality.tier(25) == "Crude" and Quality.tier(45) == "Fair"
		and Quality.tier(65) == "Good" and Quality.tier(85) == "Fine", "tier boundaries 25/45/65/85")
	check(_approx(Quality.tool_speed(0), 0.8) and _approx(Quality.tool_speed(50), 1.0) and _approx(Quality.tool_speed(100), 1.2),
		"tool speed x0.8 at 0, x1.0 at 50, x1.2 at 100")
	check(_approx(ToolDefs.swing_time("wooden_spade", VoxelDefs.DIRT, false, 100.0) * 1.2, ToolDefs.swing_time("wooden_spade", VoxelDefs.DIRT, false, 50.0)),
		"a quality-100 spade swings 1.2x as fast as a quality-50 one")
	check(Quality.suitability("oak", "seasoned", "cutting_edge") == 0.0, "wood scores 0 as a stone cutting edge (wrong category)")
	check(Quality.suitability("oak", "green", "haft") < Quality.suitability("oak", "seasoned", "haft"), "green wood makes a worse haft than seasoned")
	var good := Quality.make_stack("hafted_stone_axe")
	var poor := Quality.make_stack("hafted_stone_axe", 1, [{}, {"material": "pine", "condition": "punky"}], [0.9, 0.5])
	var pr := Quality.compute([{"q": poor["state"]["parts"][0]["q"], "weight": 0.5}, {"q": poor["state"]["parts"][1]["q"], "weight": 0.3},
		{"q": poor["state"]["parts"][2]["q"], "weight": 0.2}], [0.9, 0.5], "refined")
	check(pr["capped"] and _approx(pr["mod"], 0.6) and float(poor["q"]) < float(good["q"]) - 20.0,
		"rotting pine haft + bad work: %s %d vs default %s %d" % [Quality.tier(poor["q"]), roundi(poor["q"]), Quality.tier(good["q"]), roundi(good["q"])])
	var lines := Quality.describe(poor)
	check(lines.size() >= 5 and "\n".join(lines).to_lower().contains("rotting"), "inspect text explains parts, cap and modifiers (%d lines)" % lines.size())
	var axe := Quality.make_stack("hafted_stone_axe", 1, [{"material": "flint", "condition": "sound"}, {"material": "oak", "condition": "seasoned"}, {"material": "sinew", "condition": "retted"}])
	var made := Quality.made_from(axe)
	check(made == "Made from: flint head, oak haft, sinew binding" and Quality.describe(axe).has(made), "inspect shows the actual stone, haft and binding, not the recipe defaults")
	var bronze := Quality.make_stack("copper_axe", 1, [{"material": "bronze", "condition": "work_hardened"}])
	check(Quality.made_from(bronze).begins_with("Made from: bronze head") and not Quality.made_from(bronze).contains("malachite"), "a bronze tool shows bronze without inventing its ore origin")
	check(Quality.made_from(Quality.make_stack("hammerstone")) == "Made from: granite", "a single-part tool names the material alone")
	check(Quality.made_from(Quality.make_stack("arrow")).is_empty() and Quality.made_from(Quality.make_stack("haft")).is_empty(), "stock, parts and ammo do not gain tool summary lines")
	check(Quality.made_from({"item": "copper_axe", "state": {}}).is_empty(), "an item without recorded parts does not invent a material")
	report["default_tool_quality"] = {}
	for id in GameData.items():
		if ToolDefs.is_tool_item(id):
			var st := Quality.make_stack(id)
			report["default_tool_quality"][id] = "%s %d" % [Quality.tier(st["q"]), roundi(st["q"])]


func _test_inventory() -> void:
	print("-- hotbar + basket inventory")
	var inv := Inventory.create()
	check(Inventory.hotbar_size(inv) == 8 and inv["back"][0] == null and Inventory.held(inv) == null, "8 hotbar slots, an empty back slot, bare hands")
	var six := Inventory.create()
	(six["hotbar"] as Array).resize(6)
	six["hotbar"][5] = Quality.make_stack("wooden_spade")
	check(Inventory.ensure_areas(six) and Inventory.hotbar_size(six) == 8 and six["hotbar"][5]["item"] == "wooden_spade"
		and six["hotbar"][6] == null and six["hotbar"][7] == null and not Inventory.ensure_areas(six),
		"a 6-slot hotbar from an older save grows to 8 on load, keeping what it held, the new slots empty")
	check(Inventory.add(inv, Quality.make_stack("bark_basket")) == 1 and inv["back"][0] != null and Inventory.pack(inv).size() == 6,
		"a basket goes on the back and opens 6 basket slots")
	check(Inventory.stack_limit("dirt") == 64 and Inventory.stack_limit("sand") == 64 and Inventory.stack_limit("dirt_block") == 16
		and Inventory.stack_limit("sod_block") == 16 and Inventory.stack_limit("wooden_spade") == 1, "stacks: partial blocks 64, full blocks 16, tools 1")
	# New things fill the hotbar first until it is full, then the basket (asked for by Kyle, 2026-12-20).
	check(Inventory.add(inv, Quality.make_stack("dirt", 100)) == 100 and int(inv["hotbar"][0]["count"]) == 64
		and int(inv["hotbar"][1]["count"]) == 36 and Inventory.get_slot(inv, "pack:0") == null, "100 loose dirt: 64 + 36 in the hotbar first, not the basket")
	check(Inventory.add(inv, Quality.make_stack("dirt_block", 20)) == 20 and int(inv["hotbar"][2]["count"]) == 16
		and int(inv["hotbar"][3]["count"]) == 4, "20 full blocks: 16 + 4 in the next hotbar slots")
	check(Inventory.add(inv, Quality.make_stack("wooden_spade")) == 1 and inv["hotbar"][4]["item"] == "wooden_spade", "a tool goes to the next hotbar slot")
	check(Inventory.add(inv, Quality.make_stack("sand", 10)) == 10 and inv["hotbar"][5]["item"] == "sand", "sand fills the sixth hotbar slot")
	check(Inventory.add(inv, Quality.make_stack("clay", 4)) == 4 and inv["hotbar"][6]["item"] == "clay"
		and Inventory.add(inv, Quality.make_stack("cut_grass", 4)) == 4 and inv["hotbar"][7]["item"] == "cut_grass",
		"clay and cut grass fill the seventh and eighth (last) hotbar slots (8 slots: Block, 2026-12-24)")
	check(Inventory.add(inv, Quality.make_stack("gravel", 10)) == 10 and Inventory.get_slot(inv, "pack:0")["item"] == "gravel",
		"with the hotbar full, the basket takes the next new thing")
	check(Inventory.add(inv, Quality.make_stack("sand", 5)) == 5 and int(inv["hotbar"][5]["count"]) == 15 and Inventory.get_slot(inv, "pack:1") == null,
		"a stack already carried is topped up before a new slot is used")
	check(Inventory.refuse(inv, "pack:5", Quality.make_stack("bark_basket")) != "", "a basket doesn't go in a basket")
	check(Inventory.refuse(inv, "back:0", Quality.make_stack("dirt")) != "", "only a basket can be worn")
	check(Inventory.move(inv, "hotbar:4", "pack:4") == "" and Inventory.get_slot(inv, "pack:4")["item"] == "wooden_spade",
		"the spade goes in the basket like anything else (no two-handed carrying)")
	check(Inventory.quick_move(inv, "hotbar:0") == "" and inv["hotbar"][0] == null and int(Inventory.get_slot(inv, "pack:1")["count"]) == 64,
		"shift-click sends a hotbar stack to the basket")
	check(Inventory.quick_move(inv, "pack:1") == "" and Inventory.get_slot(inv, "pack:1") == null and int(inv["hotbar"][1]["count"]) == 64
		and int(inv["hotbar"][0]["count"]) == 36 and Inventory.count_item(inv, "dirt") == 100, "and back again (topping up the 36 first)")
	var p1 = Inventory.get_slot(inv, "pack:0")
	check(Inventory.move(inv, "hotbar:1", "pack:5", 10) == "" and int(Inventory.get_slot(inv, "pack:5")["count"]) == 10, "split 10 off a stack")
	check(Inventory.move(inv, "pack:5", "hotbar:1") == "" and Inventory.get_slot(inv, "pack:5") == null and Inventory.count_item(inv, "dirt") == 100,
		"merge them back")
	check(p1 != null and Inventory.move(inv, "back:0", "pack:2") != "", "the basket can't go inside itself")
	# Capacity comes from slots and stack sizes, not weight.
	var full := Inventory.create()
	Inventory.add(full, Quality.make_stack("bark_basket"))
	var added := Inventory.add(full, Quality.make_stack("dirt", 2000))
	check(added == 896, "hotbar + basket hold 14 stacks: 896 cells of dirt (%d added, %.0f kg, never refused for weight)" % [added, Inventory.weight(full)])
	var mixed := Inventory.create()
	Inventory.add(mixed, Quality.make_stack("bark_basket"))
	var all_in := true
	for k in ["dirt", "sand", "gravel", "clay", "granite_rubble", "chert", "limestone_rubble", "sod_block", "dirt_block"]:
		all_in = all_in and Inventory.add(mixed, Quality.make_stack(k, 10)) == 10
	check(all_in and Inventory.stacks(mixed).size() == 10, "nine different materials carried at once (one slot each)")
	# Stacking by tier with count-weighted average. No current item has both
	# quality and a stack > 1 without durability, so fake one for this check.
	var hd := GameData.item("hammerstone")
	var old_stack: int = hd["stack"]
	hd["stack"] = 4
	var inv2 := Inventory.create()
	var stones := []
	for q in [50.0, 60.0, 70.0]:
		var st := Quality.make_stack("hammerstone")
		st.erase("dur")
		st["q"] = q
		stones.append(st)
		Inventory.add(inv2, st)
	var s0 = inv2["hotbar"][0]
	check(s0 != null and int(s0["count"]) == 2 and _approx(s0["q"], 55.0), "same-tier items stack with the averaged quality (Fair 50 + Fair 60 = 2 x 55)")
	check(Inventory.count_item(inv2, "hammerstone") == 3 and Inventory.stacks(inv2).size() == 2, "a Good one starts a separate stack")
	var other := Quality.make_stack("hammerstone", 1, [{"material": "limestone"}]); other.erase("dur"); other["q"] = 55.0
	check(not Inventory.same_kind(s0, other), "different materials don't stack even in the same tier")
	hd["stack"] = old_stack
	check(not Inventory.same_kind(Quality.make_stack("digging_stick_basic"), Quality.make_stack("digging_stick_basic")), "tools with durability never stack")

	_test_nested_inventory_moves()


## A move must not remove the container that defines its other address.
## Exercise the same authority entry point used by a co-op client's move.
func _test_nested_inventory_moves() -> void:
	var saved_inv: Dictionary = authority.inventory(1)
	for belt_id in ["cord_belt", "leather_belt"]:
		var inv := Inventory.create()
		authority.players[1]["inv"] = inv
		var belt_addr := Inventory.worn_addr(belt_id)
		inv["hotbar"][0] = Quality.make_stack(belt_id)
		check(authority.request_move(1, "hotbar:0", belt_addr).get("ok", false), "wear the %s" % belt_id)
		var pouch_id := "bark_pouch" if belt_id == "cord_belt" else "leather_pouch"
		inv["hotbar"][0] = Quality.make_stack(pouch_id)
		check(authority.request_move(1, "hotbar:0", "belt:1").get("ok", false), "hang a %s" % pouch_id)
		inv["hotbar"][0] = Quality.make_stack("chert_flake")
		inv["hotbar"][0]["dur"] = 3
		check(authority.request_move(1, "hotbar:0", "pouch:0").get("ok", false), "store a worn flake in the pouch")
		inv["hotbar"][0] = Quality.make_stack("stone_knife")
		check(authority.request_move(1, "hotbar:0", "belt:0").get("ok", false), "hang a knife beside the pouch")
		var before := inv.duplicate(true)
		for child in ["belt:0", "belt:1", "pouch:0", "pouch:1"]:
			check(not authority.request_move(1, belt_addr, child).get("ok", true) and inv == before,
				"refusing %s into its own %s preserves the belt, pouch and tools" % [belt_id, child])
			check(not authority.request_move(1, child, belt_addr).get("ok", true) and inv == before,
				"refusing the reverse %s move also preserves the inventory" % child)
		var alias := "worn:0%d" % Inventory.index_of(belt_addr)
		check(not authority.request_move(1, alias, "pouch:1").get("ok", true) and inv == before,
			"a noncanonical source cannot bypass the belt guard")
		# A legitimate unequip and re-equip must retain the exact nested stacks.
		check(authority.request_move(1, belt_addr, "hotbar:0").get("ok", false)
			and Inventory.get_slot(inv, belt_addr) == null and inv["hotbar"][0] == before["worn"][Inventory.index_of(belt_addr)],
			"taking the belt off keeps its knife, pouch and worn flake")
		check(authority.request_move(1, "hotbar:0", belt_addr).get("ok", false) and inv == before,
			"wearing the belt again restores every nested slot unchanged")
	var inv := Inventory.create()
	authority.players[1]["inv"] = inv
	inv["hotbar"][0] = Quality.make_stack("stick", 5)
	inv["hotbar"][1] = Quality.make_stack("stick", 2)
	var before := inv.duplicate(true)
	for count in [0, -2]:
		for to in ["hotbar:1", "hotbar:2"]:
			check(not authority.request_move(1, "hotbar:0", to, count).get("ok", true) and inv == before,
				"a nonpositive move of %d leaves the bundle and destination unchanged" % count)
	for bad in ["hotbar", "hotbar:00", "hotbar:garbage", "hotbar:0:1", "hotbar:-1", "hotbar:99"]:
		check(not authority.request_move(1, bad, "hotbar:2").get("ok", true) and inv == before,
			"invalid source %s never aliases a real slot" % bad)
		check(not authority.request_move(1, "hotbar:0", bad).get("ok", true) and inv == before,
			"invalid destination %s never aliases a real slot" % bad)
	check(authority.request_move(1, "hotbar:0", "hotbar:2", 2).get("ok", false)
		and int(inv["hotbar"][2]["count"]) == 2 and int(inv["hotbar"][0]["count"]) == 3,
		"a positive split still moves the exact requested two sticks")
	var merged := authority.request_move(1, "hotbar:2", "hotbar:0")
	var after := inv.duplicate(true)
	# Bundle quality is an average; allow only floating-point rounding, not
	# a count, material, condition or other metadata change.
	var q_ok := false
	if after["hotbar"][0] != null:
		q_ok = is_equal_approx(float(after["hotbar"][0]["q"]), float(before["hotbar"][0]["q"]))
		after["hotbar"][0]["q"] = before["hotbar"][0]["q"]
	check(merged.get("ok", false) and q_ok and after == before,
		"a whole-stack merge back restores the counts and metadata")
	authority.players[1]["inv"] = saved_inv
	authority.inventory_changed.emit(1)


func _test_durability_rules() -> void:
	print("-- durability rules")
	var st := Quality.make_stack("digging_stick_refined")
	var mx := Durability.max_of(st)
	check(int(st["dur"]) == mx and mx > 0, "a new tool starts at full durability (%d)" % mx)
	st["q"] = 50.0
	check(Durability.max_of(st) == 400, "quality 50 = the data's 400 uses")
	st["q"] = 100.0
	var hi := Durability.max_of(st)
	st["q"] = 0.0
	var lo := Durability.max_of(st)
	check(hi == 600 and lo == 200, "quality scales durability x0.5 to x1.5 (%d / %d)" % [lo, hi])
	st["q"] = 50.0
	st["dur"] = 10
	Durability.wear(st, 1.0)
	check(int(st["dur"]) == 9, "one use costs 1")
	Durability.wear(st, Durability.wear_cost("digging_stick_refined", VoxelDefs.LOOSE_DIRT))
	Durability.wear(st, Durability.wear_cost("digging_stick_refined", VoxelDefs.LOOSE_DIRT))
	check(int(st["dur"]) == 8, "loose material costs half (two scoops = 1)")
	check(_approx(Durability.wear_cost("hammerstone", VoxelDefs.LIMESTONE), 1.5), "stone costs x1.5")
	st["dur"] = 1
	check(Durability.wear(st, 1.0), "the last point breaks it")
	check(Quality.make_stack("dirt").has("dur") == false, "materials have no durability")
	check("\n".join(Quality.describe(Quality.make_stack("hafted_stone_axe"))).contains("Durability"), "inspect shows durability")


func _setup_authority() -> void:
	clock = GameClock.new()
	root.add_child(clock)
	authority = GameAuthority.new()
	root.add_child(authority)
	authority.setup(world, entities, clock)
	authority.wildlife = false   # animals spawn only where a test asks (M4.1)
	authority.people = false   # the bands' people come out only where a test asks (tests/smoke_settlements.gd)
	authority.fire_spread = false   # fires spread only where a test asks (tests/smoke_fire_spread.gd)
	FireSpread.set_budget_us(authority, 0)   # a minute's spread rolls at once here; smoke_review_answers checks the frame budget
	Dams.set_budget_us(authority, -1)   # beaver ponds fill at once here; smoke_beaver_dams checks the frame budget
	FloatingItems.set_budget_us(authority, -1)   # every item looked at, at each step, here
	WaterFlow.set_budget_us(authority, -1)   # every edit looked at once here; smoke_spike_pass checks the budget
	Climate.set_fixed(true)   # seasons and weather only where a test asks (tests/smoke_weather.gd)
	authority.now_ms = func() -> int: return fake_ms[0]
	authority.add_player(1, Vector3.ZERO)
	authority.debug_give_stack(1, Quality.make_stack("bark_basket"))
	check(Inventory.has_pack(authority.inventory(1)), "test player wears a bark basket")


## Seconds for one step on one cell of material m.
func _step_s(tool: String, m: int) -> float:
	var h := ToolDefs.hits_per_cell(tool, m)
	return h * (ToolDefs.swing_time(tool, m, false, 50.0) if h > 0 else 0.0)


## Seconds to dig a 1 m block cell by cell: loosen each cell with `tool`,
## then scoop it with the tool if it can, otherwise by hand.
func _cell_route_s(tool: String, top: int, bottom: int) -> float:
	var t := 0.0
	for m in [top, top, top, top, bottom, bottom, bottom, bottom]:
		t += _step_s(tool, m)
		var loose: int = VoxelDefs.breaks_to(m)
		t += _step_s(tool if not ToolDefs.profile_for(tool, loose).is_empty() else ToolDefs.HAND, loose)
	return t


func _report_tool_times() -> void:
	var times := {}
	for tool in GameData.items():
		if ToolDefs.is_tool_item(tool) and ToolDefs.hits_per_cell(tool, VoxelDefs.DIRT) > 0:
			times[tool] = "dirt %.1f s, grass %.1f s per block (loosen + scoop)" % [
				_cell_route_s(tool, VoxelDefs.DIRT, VoxelDefs.DIRT), _cell_route_s(tool, VoxelDefs.GRASS, VoxelDefs.DIRT)]
	var cut_dirt := ToolDefs.cut_swings("wooden_spade", VoxelDefs.DIRT) * 0.8
	var cut_grass := ToolDefs.cut_swings("wooden_spade", VoxelDefs.GRASS) * 0.8
	times["wooden_spade whole-block cut"] = "dirt %.1f s, grass %.1f s" % [cut_dirt, cut_grass]
	var lime := 8.0 * (_step_s("hammerstone", VoxelDefs.LIMESTONE) + _step_s(ToolDefs.HAND, VoxelDefs.LIMESTONE_RUBBLE))
	times["hammerstone (limestone, break + scoop)"] = "%.1f s/block" % lime
	report["block_times"] = times
	check(ToolDefs.hits_per_cell("digging_stick_refined", VoxelDefs.LOOSE_DIRT) == 0, "a digging stick cannot collect loose dirt")
	check(ToolDefs.hits_per_cell(ToolDefs.HAND, VoxelDefs.LOOSE_DIRT) == 1, "hands scoop a loose dirt cell in 1 swing")
	# Playtest rule: cell by cell = equal to or mildly slower than a whole-block
	# cut with a tool of the same quality (wooden spade and refined stick).
	for tool in ["wooden_spade", "digging_stick_refined"]:
		var rd := _cell_route_s(tool, VoxelDefs.DIRT, VoxelDefs.DIRT) / cut_dirt
		var rg := _cell_route_s(tool, VoxelDefs.GRASS, VoxelDefs.DIRT) / cut_grass
		check(rd >= 1.0 and rd <= 1.2 and rg >= 1.0 and rg <= 1.2,
			"%s cell by cell is 1.0-1.2x the spade's whole-block cut (dirt x%.2f, grass x%.2f)" % [tool, rd, rg])


## Grass column whose +x neighbours (1..4) are grass at the same height and
## with no trees nearby.
func _find_flat_site(x0 := 100, z0 := 100) -> Vector3i:
	for z in range(z0, z0 + 200):   # 200: quarter-block terrain leaves fewer flat whole-block sites
		for x in range(x0, x0 + 100):
			var y := world.surface_block_y(x, z)
			var ok := true
			for dx in range(-1, 6):
				for dz in range(-1, 3):
					if world.surface_block_y(x + dx, z + dz) != y or world.get_block(x + dx, y, z + dz) != VoxelDefs.GRASS:
						ok = false
			if not ok:
				continue
			var p := Vector3(x + 2.5, y + 1, z + 0.5)
			var clear := true
			for a in entities.colliders_near(p):
				if (a as AABB).grow(4.0).has_point(p):
					clear = false
			if clear:
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


## Like _find_flat_site, the nearest such site within max_m of p (or none).
func _find_flat_site_near(p: Vector3, max_m: float) -> Vector3i:
	var best := Vector3i(-1, -1, -1)
	var best_d := max_m
	var m := int(max_m)
	for z in range(int(p.z) - m, int(p.z) + m):
		for x in range(int(p.x) - m, int(p.x) + m):
			var d := Vector2(x + 2.5, z + 0.5).distance_to(Vector2(p.x, p.z))
			if d >= best_d or d < 4.0:
				continue
			var y := world.surface_block_y(x, z)
			var ok := true
			for dx in range(-1, 6):
				for dz in range(-1, 3):
					if ok and (world.surface_block_y(x + dx, z + dz) != y or world.get_block(x + dx, y, z + dz) != VoxelDefs.GRASS):
						ok = false
			if not ok:
				continue
			var c := Vector3(x + 2.5, y + 1, z + 0.5)
			var clear := true
			for a in entities.colliders_near(c):
				if (a as AABB).grow(4.0).has_point(c):
					clear = false
			if clear:
				best = Vector3i(x, y, z)
				best_d = d
	return best


## The player's speed factor without the ground underfoot (trails, tall grass).
func _body_speed() -> float:
	return authority.speed_factor(1) / Trails.ground_speed(authority, authority.players[1]["pos"])


## Drop the boughs a test lopped by the way, so later counts aren't thrown off.
func _clear_boughs() -> void:
	var inv := authority.inventory(1)
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == "boughs":
			Inventory._put(inv, addr, null)


func _stand(p: Vector3) -> void:
	authority.update_player_position(1, p)


## Put a fresh quality-50 `tool` (or nothing, for "hands") in hotbar slot 1
## and select it. Whatever was there is discarded.
func _hold(tool: String) -> void:
	var inv := authority.inventory(1)
	inv["sel"] = 0
	if tool == ToolDefs.HAND:
		inv["hotbar"][0] = null
		return
	var st := Quality.make_stack(tool)
	st["q"] = 50.0
	Durability.init(st)
	inv["hotbar"][0] = st


## Shift-click every hotbar stack of `item` into the worn basket (new things
## fill the hotbar first: Kyle, 2026-12-20).
func _into_basket(item: String) -> void:
	var inv := authority.inventory(1)
	for i in Inventory.hotbar_size(inv):
		var st = inv["hotbar"][i]
		if st != null and st["item"] == item:
			Inventory.quick_move(inv, "hotbar:%d" % i)


## Empty every slot except the worn basket.
func _clear_inv() -> void:
	var inv := authority.inventory(1)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null
	var pk := Inventory.pack(inv)
	for i in pk.size():
		pk[i] = null
	if inv.has("offhand"):
		inv["offhand"][0] = null
	if inv.has("map"):
		inv["map"][0] = null


func _swing(tool: String, target: Dictionary) -> Dictionary:
	_hold(tool)
	tick(5000)
	return authority.request_swing(1, target)


func _bank_stack(st: Dictionary) -> void:
	banked[st["item"]] = int(banked.get(st["item"], 0)) + int(st["count"])


## Move every bulk item out of the inventory (the test's stand-in for carrying
## loads away), so collecting is never blocked by full slots.
func _bank_all() -> void:
	var inv := authority.inventory(1)
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and GameData.item(st["item"])["category"] == "bulk":
			_bank_stack(st)
			Inventory._put(inv, addr, null)


## Items held plus items banked.
func _have(item: String) -> int:
	return authority.count_item(1, item) + int(banked.get(item, 0))


## Slot address holding `item`, or "".
func _addr_of(item: String) -> String:
	var inv := authority.inventory(1)
	for addr in Inventory.addresses(inv) + [Inventory.MAP_SLOT]:
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == item:
			return addr
	return ""


## Place one `item` from the inventory (taken from the bank, or fresh).
func _place(item: String, target: Dictionary) -> Dictionary:
	if _addr_of(item) == "":
		if int(banked.get(item, 0)) > 0:
			banked[item] -= 1
		authority.give(1, item, 1)
	return authority.request_place(1, _addr_of(item), target)


func _top_target(b: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}


## Topmost remaining solid cell of a block, struck from above.
func _solid_cell_target(b: Vector3i) -> Dictionary:
	var cells := world.get_cells(b.x, b.y, b.z)
	for ci in range(7, -1, -1):
		if VoxelDefs.solid(cells[ci]):
			return {"kind": "voxel", "micro": b * 2 + VoxelDefs.cell_coords(ci), "normal": Vector3i(0, 1, 0)}
	return {}


func _test_raycast(site: Vector3i) -> void:
	print("-- raycast")
	var r := VoxelRaycast.cast(world, Vector3(site.x + 0.6, site.y + 2.6, site.z + 0.4), Vector3.DOWN, 5.0)
	check(r.get("hit", false), "ray down hits ground")
	check(r.get("micro", Vector3i.ZERO).y == site.y * 2 + 1 and r.get("normal") == Vector3i(0, 1, 0),
		"hit is the top 0.5 m cell layer with an upward normal")
	check(absf(r.get("distance", 0.0) - 1.6) < 0.01, "hit distance is exact (%.3f m)" % r.get("distance", 0.0))


func _cell(mc: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}


func _scoop(mc: Vector3i) -> Dictionary:
	tick(5000)
	return authority.request_scoop(1, _cell(mc))


func _test_digging(site: Vector3i) -> void:
	print("-- two-stage digging: loosen, then collect")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	var b := site + Vector3i(1, 0, 0)
	var top := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	var hits := 0
	while world.get_micro(top.x, top.y, top.z) == VoxelDefs.GRASS and hits < 20:
		_swing(ToolDefs.HAND, _cell(top))
		hits += 1
	check(hits == 5, "hands: a grass cell loosens after 5 swings (%d)" % hits)
	check(world.get_micro(top.x, top.y, top.z) == VoxelDefs.LOOSE_DIRT, "the cell turned into loose dirt in place")
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.SUBDIV, "block is now subdivided")
	check(_have("dirt") == 0, "loosening gives no item")
	var r := _swing("digging_stick_refined", _cell(top))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("scoop"), "a digging stick can't collect loose dirt (says to scoop)")
	r = _scoop(top)
	check(r.get("completed", false) and world.get_micro(top.x, top.y, top.z) == VoxelDefs.AIR, "hand scoop (E) collects it in 1 swing")
	check(_have("dirt") == 1, "1 loose dirt collected")
	var other := top + Vector3i(1, 0, 0)
	r = _swing(ToolDefs.HAND, _cell(other))
	check(r.get("removed", -1) == 0 and absf(r.get("progress", 0.0) - 0.25 / 1.2) < 0.01, "a partial hit stores damage on the cell")
	var rr := authority.request_swing(1, _cell(other))
	check(rr.get("reason", "") == "rate", "authority rejects swings faster than the tool allows")
	# Finish the block: refined stick loosens, hands scoop; slumping runs between actions.
	var loosen := 0
	var scoops := 0
	var guard := 0
	while world.get_block(b.x, b.y, b.z) != VoxelDefs.AIR and guard < 60:
		guard += 1
		var t := _solid_cell_target(b)
		var mc: Vector3i = t["micro"]
		if VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
			_scoop(mc)
			_bank_all()
			scoops += 1
		else:
			_swing("digging_stick_refined", t)
			loosen += 1
		authority.settle_all()
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "stick + hands clear the block; it collapses back to plain air")
	check(_have("dirt") == 8, "one block = 8 loose dirt (%d)" % _have("dirt"))
	check(loosen == 1 + 2 * 2 + 4 and scoops == 7, "remaining cells: %d stick swings, %d scoops" % [loosen, scoops])


func _test_spade_and_place(site: Vector3i) -> void:
	print("-- spade cut, interruption, cut-block placement")
	_stand(Vector3(site.x + 2.5, site.y + 1, site.z + 1.5))
	var b := site + Vector3i(3, 0, 0)
	var other := site + Vector3i(3, 0, 1)
	var needed := ToolDefs.cut_swings("wooden_spade", VoxelDefs.GRASS)
	check(needed == 12, "grass needs 12 spade swings (roots), ~9.6 s")
	var r := {}
	for i in needed - 1:
		r = _swing("wooden_spade", _top_target(b))
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.GRASS and absf(r.get("progress", 0.0) - (needed - 1.0) / needed) < 0.01,
		"%d/%d spade swings: block intact" % [needed - 1, needed])
	_swing("wooden_spade", _top_target(other))
	r = _swing("wooden_spade", _top_target(b))
	check(r.get("completed", false) and world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "progress kept after working another block; last swing completes the cut")
	var inv := authority.inventory(1)
	check(not r.has("item_entity") and authority.count_item(1, "sod_block") == 1,
		"the cut sod block goes straight into the inventory (no putting the spade down)")
	check(Inventory.held(inv) != null and Inventory.held(inv)["item"] == "wooden_spade", "still holding the spade")
	var below := {"kind": "voxel", "micro": Vector3i(b.x * 2, (b.y - 1) * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}
	r = authority.request_place(1, _addr_of("sod_block"), below)
	check(r.get("ok", false), "sod block placed back into the hole")
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.CUT_SOD, "it places as CUT sod, not natural grass")
	_stand(Vector3(b.x + 0.5, b.y + 1, b.z + 0.5))
	var up := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}
	r = _place("dirt_block", up)
	check(not r.get("ok", true), "cannot place a block where the player stands")
	authority.take(1, "dirt_block", 1)


func _test_loose_placement(site: Vector3i) -> void:
	print("-- loose cell placement and falling")
	var b := site + Vector3i(3, 0, 0)   # cut sod block from the previous test
	_stand(Vector3(site.x + 1.5, site.y + 1, site.z + 1.5))
	# Run alone, nothing has cut the sod or dug dirt yet: set both up as the
	# digging and spade steps leave them.
	if world.get_block(b.x, b.y, b.z) != VoxelDefs.CUT_SOD:
		world.set_block(b.x, b.y, b.z, VoxelDefs.CUT_SOD)
	if _have("dirt") == 0:
		authority.give(1, "dirt", 1)
	var before := _have("dirt")
	var r := _place("dirt", _top_target(b))
	var c := Vector3i(b.x * 2, b.y * 2 + 2, b.z * 2)
	check(r.get("ok", false) and world.get_micro(c.x, c.y, c.z) == VoxelDefs.LOOSE_DIRT, "loose dirt places as a LOOSE dirt cell")
	check(_have("dirt") == before - 1, "one loose dirt used")
	# Loosen, then remove the supporting cell: the loose cell drops into its place.
	var support := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	_swing("digging_stick_refined", _cell(support))
	check(world.get_micro(support.x, support.y, support.z) == VoxelDefs.LOOSE_DIRT, "cut sod loosens into loose dirt (1 refined-stick swing)")
	authority.settle_all()
	check(world.get_micro(c.x, c.y, c.z) == VoxelDefs.LOOSE_DIRT, "loose cell still resting on the loosened support")
	_scoop(support)
	check(world.get_micro(c.x, c.y, c.z) == VoxelDefs.LOOSE_DIRT, "nothing moves until the next slump wave")
	authority.tick(Settling.WAVE_SECONDS)
	check(world.get_micro(c.x, c.y, c.z) == VoxelDefs.AIR and world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.LOOSE_DIRT,
		"one wave later the loose cell has fallen into the gap")
	authority.settle_all()
	# Placing in mid-air: it drops to the ground.
	r = _place("dirt", {"kind": "voxel", "micro": Vector3i(b.x * 2 + 2, b.y * 2 + 3, b.z * 2), "normal": Vector3i(0, 1, 0)})
	check(r.get("ok", false) and r.get("cell", Vector3i.ZERO) == Vector3i(b.x * 2 + 2, b.y * 2 + 2, b.z * 2)
		and world.get_micro(b.x * 2 + 2, b.y * 2 + 2, b.z * 2) == VoxelDefs.LOOSE_DIRT,
		"a cell placed 1 m above the ground drops to rest on it")
	# Re-collecting placed loose dirt gives loose dirt back (1 scoop).
	var lc := Vector3i(c.x, c.y - 1, c.z)
	var have := _have("dirt")
	var hits := 0
	while world.get_micro(lc.x, lc.y, lc.z) == VoxelDefs.LOOSE_DIRT and hits < 10:
		_swing(ToolDefs.HAND, _cell(lc))
		hits += 1
	check(hits == 1 and _have("dirt") == have + 1, "placed loose dirt scoops back up in 1 hand swing")
	check(not authority.request_place(1, _addr_of("dirt"), {}).get("ok", true), "placing needs a voxel target")


func _count(m: int, lo: Vector3i, hi: Vector3i) -> Dictionary:
	var n := 0
	var top := -1
	var per_y := {}
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				if world.get_micro(x, y, z) == m:
					n += 1
					top = maxi(top, y)
					per_y[y] = int(per_y.get(y, 0)) + 1
	return {"n": n, "top": top, "per_y": per_y}


func _clear(lo: Vector3i, hi: Vector3i) -> void:
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				world.set_micro(x, y, z, VoxelDefs.AIR)


func _test_slumping(s: Vector3i) -> void:
	print("-- slumping (angle of repose)")
	check(s != Vector3i(-1, -1, -1), "found a second flat site")
	var g := s.y * 2 + 2                     # first empty cell layer above the grass
	var px := (s.x + 2) * 2
	var pz := s.z * 2 + 1
	var lo := Vector3i(px - 3, g, pz - 3)
	var hi := Vector3i(px + 3, g + 3, pz + 3)
	_stand(Vector3(s.x + 0.5, s.y + 1, s.z + 0.5))
	# 3-cell (1.5 m) pillar of loose dirt spreads out to a single layer.
	for k in 3:
		world.set_micro(px, g + k, pz, VoxelDefs.LOOSE_DIRT)
		authority.disturb(Vector3i(px, g + k, pz))
	authority.settle_all()
	var c := _count(VoxelDefs.LOOSE_DIRT, lo, hi)
	check(c["n"] == 3 and c["top"] == g, "loose dirt pillar slumps flat, nothing lost (%d cells, top layer %d)" % [c["n"], c["top"] - g])
	_clear(lo, hi)
	# Loose clay is cohesive: a 1 m (2-cell) column stands, the 3rd cell slides.
	for k in 3:
		world.set_micro(px, g + k, pz, VoxelDefs.LOOSE_CLAY)
		authority.disturb(Vector3i(px, g + k, pz))
	authority.settle_all()
	c = _count(VoxelDefs.LOOSE_CLAY, lo, hi)
	check(c["n"] == 3 and c["top"] == g + 1 and int(c["per_y"].get(g + 1, 0)) == 1, "loose clay holds a 1 m step; only the top cell slides")
	_clear(lo, hi)
	# Natural sand holds its shape until disturbed, then slumps.
	var sb := Vector3i(s.x + 2, s.y + 1, s.z)
	world.set_block(sb.x, sb.y, sb.z, VoxelDefs.SAND)
	authority.disturb(Vector3i(sb.x * 2, g + 2, sb.z * 2))   # unrelated nearby change
	authority.settle_all()
	check(world.get_block(sb.x, sb.y, sb.z) == VoxelDefs.SAND, "an undisturbed natural sand block keeps its shape")
	var r := _scoop(Vector3i(sb.x * 2, g, sb.z * 2))
	check(r.get("completed", false) and _have("sand") >= 1, "natural sand is scooped directly (no loosening)")
	var waves := authority.settle_all()
	c = _count(VoxelDefs.SAND, lo - Vector3i(1, 0, 1), hi + Vector3i(1, 0, 1))
	check(c["n"] == 7 and int(c["per_y"].get(g + 1, 0)) < 4,
		"the disturbed sand block slumps: %d of 4 top cells left, %d waves" % [int(c["per_y"].get(g + 1, 0)), waves])
	check(waves >= 2, "the collapse cascades over several waves (%d)" % waves)
	_clear(lo - Vector3i(1, 0, 1), hi + Vector3i(1, 0, 1))


func _test_stone() -> void:
	print("-- stone")
	var x := int(WorldGenerator.OUTCROP_CENTER.x)
	var z := int(WorldGenerator.OUTCROP_CENTER.y)
	var y := world.surface_block_y(x, z)
	var m := world.ground_block(x, y, z)
	check(m == VoxelDefs.LIMESTONE or m == VoxelDefs.CHERT, "outcrop centre is bare limestone/chert (%s)" % VoxelDefs.material_name(m))
	# Bare rock can end on a half block (question 192): these checks want a
	# whole block's top cell.
	if world.is_half_block(x, y, z):
		world.set_block(x, y, z, m)
	_stand(Vector3(x + 1.5, y + 1, z + 0.5))
	var r := _swing(ToolDefs.HAND, _top_target(Vector3i(x, y, z)))
	check(not r.get("ok", true), "hands cannot break stone")
	r = _swing("digging_stick_refined", _top_target(Vector3i(x, y, z)))
	check(not r.get("ok", true), "digging stick cannot break stone")
	var hits := 0
	var tc := Vector3i(x * 2, y * 2 + 1, z * 2)
	while world.get_micro(tc.x, tc.y, tc.z) == m and hits < 20:
		r = _swing("hammerstone", _cell(tc))
		hits += 1
	check(hits == ToolDefs.hits_per_cell("hammerstone", m), "hammerstone breaks a %s cell in %d hits" % [VoxelDefs.material_name(m), hits])
	var rubble: int = VoxelDefs.breaks_to(m)
	check(world.get_micro(tc.x, tc.y, tc.z) == rubble, "the cell turns into %s in place" % VoxelDefs.material_name(rubble).to_lower())
	var item := "chert" if m == VoxelDefs.CHERT else "limestone_rubble"
	_bank_all()
	check(authority.count_item(1, item) == 0, "breaking gives no item yet")
	r = _swing("hammerstone", _cell(tc))
	check(not r.get("ok", true), "a hammerstone can't collect rubble")
	r = _scoop(tc)
	check(r.get("completed", false) and authority.count_item(1, item) == 1, "rubble picked up by hand gives %s" % item)
	r = authority.request_place(1, _addr_of(item), _top_target(Vector3i(x, y, z) + Vector3i(1, 0, 0)))
	var placed: int = world.get_micro(r.get("cell", Vector3i.ZERO).x, r.get("cell", Vector3i.ZERO).y, r.get("cell", Vector3i.ZERO).z)
	check(r.get("ok", false) and (placed == VoxelDefs.LIMESTONE_RUBBLE or placed == VoxelDefs.CHERT_RUBBLE),
		"stone places back as rubble, not solid rock (%s)" % VoxelDefs.material_name(placed))
	_stand(Vector3(x + 1.5, 1.0, z + 0.5))
	r = _swing("hammerstone", {"kind": "voxel", "micro": Vector3i(x * 2, 1, z * 2), "normal": Vector3i(0, 1, 0)})
	check(not r.get("ok", true), "bedrock is unbreakable")


func _chop_until_felled(tree: Dictionary, sides: Array) -> Dictionary:
	var id: int = tree["id"]
	var tp: Vector3 = tree["pos"]
	var r := {}
	var i := 0
	while entities.entities.has(id) and i < 200:
		var s: int = sides[mini(i, sides.size() - 1)] if sides.size() > 0 else 0
		var off := Vector3(cos(TreeLogic.side_angle(s)), 0, sin(TreeLogic.side_angle(s))) * 1.2
		_stand(tp + off)
		r = _swing("stone_hand_axe", {"kind": "entity", "id": id})
		i += 1
	return r


func _test_trees() -> void:
	print("-- tree felling technique")
	var trees := entities.of_type("tree")
	var t0: Dictionary = trees[0]
	_stand((t0["pos"] as Vector3) + Vector3(1.2, 0, 0))
	check(not _swing(ToolDefs.HAND, {"kind": "entity", "id": t0["id"]}).get("ok", true), "need an axe to fell a tree")
	# Clean: notch on the east side, back cut from the west -> falls east.
	var need: int = TreeLogic.notch_needed(t0)
	var sides := []
	for i in need:
		sides.append(0)
	for i in 100:
		sides.append(4)
	var r := _chop_until_felled(t0, sides)
	check(r.get("completed", false) and r.get("quality", "") == "clean", "notch E + back cut W = clean fell (%s)" % r.get("quality", ""))
	check((r.get("dir", Vector3.ZERO) as Vector3).dot(Vector3(1, 0, 0)) > cos(deg_to_rad(9.0)), "clean fell lands within 9 deg of the notch")
	check(not r.get("toward_player", true), "clean fell goes away from the feller")
	var lg := entities.get_entity(r.get("log", -1))
	check(not lg.is_empty() and lg["species"] == t0["species"] and lg["condition"] == "green", "log keeps species and is green")
	check(not entities.get_entity(r.get("stump", -1)).is_empty(), "stump left behind")
	# E with the axe still in hand lops a bough off the crown (early building,
	# Block 2026-12-20); with empty hands it describes the log.
	tick(5000)
	r = authority.request_interact(1, {"kind": "entity", "id": lg["id"]})
	check(r.get("action", "") == "lop", "E on a fresh log with an axe lops a bough (%s)" % r.get("reason", ""))
	var held_axe = authority.inventory(1)["hotbar"][0]
	_hold(ToolDefs.HAND)
	tick(5000)
	r = authority.request_interact(1, {"kind": "entity", "id": lg["id"]})
	check(r.get("action", "") == "inspect", "log can be inspected")
	authority.inventory(1)["hotbar"][0] = held_axe
	_clear_boughs()
	# One-sided: every chop from the south -> falls roughly south, toward you.
	var t1: Dictionary = trees[1]
	r = _chop_until_felled(t1, [2])
	check(r.get("quality", "") == "one-sided", "chopping from one side only is 'one-sided'")
	check((r.get("dir", Vector3.ZERO) as Vector3).dot(Vector3(0, 0, 1)) > cos(deg_to_rad(56.0)), "one-sided fell goes toward the cut side")
	check(r.get("toward_player", false) or (r.get("dir", Vector3.ZERO) as Vector3).dot(Vector3(0, 0, 1)) < 0.6, "warned when it comes down toward you")
	# Uncontrolled: chop all the way round, never reaching a notch.
	var t2: Dictionary = trees[2]
	var ring := []
	for i in 200:
		ring.append(i % 8)
	r = _chop_until_felled(t2, ring)
	check(r.get("quality", "") == "uncontrolled", "chopping all round with no notch is 'uncontrolled'")
	# Same state -> same result (deterministic for a future co-op host).
	var probe := TreeLogic.make_tree("oak", Vector3(5, 20, 5), 10.0, 0.2, 1.0, 5.0)
	probe["id"] = 999
	for i in 9:
		TreeLogic.chop(probe, Vector3(6.2, 20, 5))
	var a := TreeLogic.fall_direction(probe.duplicate(true))
	var b := TreeLogic.fall_direction(probe.duplicate(true))
	check(a[0] == b[0] and a[1] == b[1], "fall direction is deterministic for the same cuts")
	report["tree_chops_t0"] = t0["required"]


func _test_items(site: Vector3i) -> void:
	print("-- items")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	_bank_all()
	_hold(ToolDefs.HAND)
	check(authority.give(1, "dirt", 4) == 4, "4 loads of dirt fit in the basket")
	var before := authority.count_item(1, "dirt")
	var r := authority.request_drop(1, _addr_of("dirt"), 4, Vector3(site.x + 1.5, site.y + 1, site.z + 1.5))
	check(r.get("ok", false) and r.get("count", 0) == 4, "dropped the 4 dirt as one item")
	var id: int = r.get("id", -1)
	check(authority.count_item(1, "dirt") == before - 4, "inventory reduced")
	var e := entities.get_entity(id)
	check(absf((e["pos"] as Vector3).y - (site.y + 1)) < 0.01, "item rests on the ground")
	var under := Vector3i(site.x + 1, site.y, site.z + 1)
	for i in ToolDefs.cut_swings("wooden_spade", VoxelDefs.GRASS):
		_swing("wooden_spade", _top_target(under))
	check((entities.get_entity(id)["pos"] as Vector3).y < site.y + 0.99, "item falls when the ground under it is removed")
	r = authority.request_take_up(1, {"kind": "entity", "id": id})   # hold E: the whole pile
	check(r.get("action", "") == "pickup" and authority.count_item(1, "dirt") == before, "picked the item back up")
	# A dropped basket keeps its contents.
	_bank_all()
	var inv := authority.inventory(1)
	authority.give(1, "dirt", 3)
	_into_basket("dirt")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 2.5)
	r = authority.request_drop(1, "back:0", -1, at)
	var bid: int = r.get("id", -1)
	check(r.get("ok", false) and not Inventory.has_pack(inv) and authority.count_item(1, "dirt") == 0, "dropping the basket drops what's in it")
	r = authority.request_interact(1, {"kind": "entity", "id": bid})
	check(r.get("action", "") == "pickup" and Inventory.has_pack(inv) and authority.count_item(1, "dirt") == 3, "picking it up puts it back on and brings the 3 dirt")
	# Slots, not weight, limit what you carry; partial pickup into a stack.
	_bank_all()
	_clear_inv()
	authority.give(1, "dirt", 4)
	r = authority.request_drop(1, _addr_of("dirt"), 4, at)
	var did: int = r.get("id", -1)
	_hold("wooden_spade")
	check(authority.give(1, "sand", 832) == 832, "13 stacks of 64 sand fill the basket and hotbar (%.0f kg: weight never refuses)" % authority.carry_kg(1))
	r = authority.request_interact(1, {"kind": "entity", "id": did})
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("No room"), "with every slot full, nothing more fits")
	check(not authority.can_sprint(1) and _approx(_body_speed(), 0.5), "that much is heavy: no sprint, slowest speed (x%.2f)" % _body_speed())
	# Full inventory: a spade-cut block is left in its hole.
	var cutb := site + Vector3i(2, 0, 1)
	var rc := {}
	for i in ToolDefs.cut_swings("wooden_spade", world.get_block(cutb.x, cutb.y, cutb.z)):
		rc = _swing("wooden_spade", _top_target(cutb))
	var ce: int = rc.get("item_entity", -1)
	check(rc.get("completed", false) and entities.get_entity(ce).get("item", "") in ["sod_block", "dirt_block"],
		"with no room, a cut block is left lying in its hole")
	entities.remove(ce)
	authority.take(1, "sand", 64)     # frees one basket slot
	authority.give(1, "dirt", 62)     # which now holds 62 of 64 dirt
	r = authority.request_take_up(1, {"kind": "entity", "id": did})
	check(r.get("ok", false) and authority.count_item(1, "dirt") == 64 and int(entities.get_entity(did).get("count", 0)) == 2,
		"partial pickup: 2 of 4 top up the stack, 2 left on the ground")
	entities.remove(did)
	_clear_inv()
	authority.give(1, "dirt", 64)
	check(_approx(_body_speed(), 1.0) and authority.can_sprint(1), "a full stack of 64 dirt (%.1f kg) is still light" % authority.carry_kg(1))
	_clear_inv()
	_place("dirt_block", {"kind": "voxel", "micro": Vector3i(under.x * 2, (under.y - 1) * 2 + 1, under.z * 2), "normal": Vector3i(0, 1, 0)})
	check(world.get_block(under.x, under.y, under.z) == VoxelDefs.CUT_DIRT, "refilled the hole with a cut dirt block")


func _test_tool_wear() -> void:
	print("-- tool wear in play")
	var s := _find_flat_site(60, 60)
	_stand(Vector3(s.x + 0.5, s.y + 1, s.z + 0.5))
	var inv := authority.inventory(1)
	_clear_inv()
	var stick := Quality.make_stack("digging_stick_refined")
	stick["dur"] = 2
	inv["hotbar"][0] = stick
	inv["sel"] = 0
	var b := s + Vector3i(1, 0, 0)
	var top := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	tick(5000)
	var r := authority.request_swing(1, _cell(top))
	check(r.get("ok", false) and int(stick["dur"]) == 1, "a working swing costs the held tool 1 durability")
	tick(5000)
	r = authority.request_swing(1, _cell(top))
	check(r.get("broke", "") == "digging_stick_refined" and inv["hotbar"][0] == null, "at 0 the tool breaks and its slot empties")
	tick(5000)
	r = authority.request_swing(1, _cell(top + Vector3i(1, 0, 0)))
	check(r.get("ok", false) and not r.has("broke"), "bare hands carry on (no durability)")
	var spade := Quality.make_stack("wooden_spade")
	var full: int = spade["dur"]
	inv["hotbar"][1] = spade
	authority.request_select(1, 1)
	var loose := _solid_cell_target(b)
	var lm: Vector3i = loose["micro"]
	world.set_micro(lm.x, lm.y, lm.z, VoxelDefs.LOOSE_DIRT)
	tick(5000)
	authority.request_swing(1, _cell(lm))
	world.set_micro(lm.x, lm.y, lm.z, VoxelDefs.LOOSE_DIRT)
	tick(5000)
	authority.request_swing(1, _cell(lm))
	check(int(spade["dur"]) == full - 1, "two spade scoops of loose dirt cost 1 together")
	var saved := var_to_str(inv)
	check(saved.contains("\"dur\""), "durability is part of the saved inventory")
	_clear_inv()


## Water column top (block y) at (x, z), or -1 if the column is dry.
func _water_top(x: int, z: int) -> int:
	var h := world.surface_block_y(x, z)
	if world.get_block(x, h + 1, z) != VoxelDefs.WATER:
		return -1
	var top := h + 1
	while world.get_block(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	return top


## Whether any cell of block `b` is water (a shallow ring block is half bed, half water).
func _has_water(b: Vector3i) -> bool:
	for c in world.get_cells(b.x, b.y, b.z):
		if c == VoxelDefs.WATER:
			return true
	return false


## Run Swimming.step for `secs` seconds at 60 steps a second.
func _swim(mover: VoxelMover, st: Dictionary, wish: Vector3, up: bool, down: bool, secs: float) -> Dictionary:
	for i in int(secs * 60.0):
		if Swimming.is_swimming(Swimming.surface_at(world, st["pos"]), st["pos"], st["on_floor"]):
			st = Swimming.step(mover, world, st["pos"], st["vel"], st["on_floor"], wish, up, down, 1.0, 1.0 / 60.0)
		else:
			var v: Vector3 = st["vel"]
			v.y -= Player.GRAVITY / 60.0
			if up and st["on_floor"]:
				var cv := Swimming.climb_velocity(mover, world, st["pos"], wish)
				v.y = maxf(Player.JUMP, cv)
				if cv > 0.0:
					st["climbed"] = true
			var r := mover.move(st["pos"], v / 60.0 + wish * Player.WALK / 60.0, st["on_floor"])
			if r["on_floor"] and v.y < 0.0:
				v.y = 0.0
			var was_climbed: bool = st.get("climbed", false)
			st = {"pos": r["pos"], "vel": v, "on_floor": r["on_floor"], "climbed": was_climbed}
	return st


## Moving water and swimming (asked for by Block, first draft).
func _test_swimming() -> void:
	print("-- moving water and swimming")
	var c := Swimming.cfg()
	var mover := VoxelMover.new(world, entities)
	var w := world.size_blocks.x
	# A deep, flowing column (the river) and a still, deep one (a pond).
	var river := Vector3i(-1, -1, -1)
	var pond := Vector3i(-1, -1, -1)
	for z in range(40, world.size_blocks.z - 40, 3):
		for x in range(20, w - 20, 3):
			var top := _water_top(x, z)
			if top < 0 or top - world.surface_block_y(x, z) < 3:
				continue
			var f: Vector2 = world.flow_at(x, z)
			if river.x < 0 and f.length() > 0.5:
				river = Vector3i(x, top, z)
			elif pond.x < 0 and f == Vector2.ZERO:
				pond = Vector3i(x, top, z)
	check(river.x >= 0 and pond.x >= 0, "found deep river water %s and a deep pond %s" % [river, pond])
	if river.x < 0 or pond.x < 0:
		return
	var rf: Vector2 = world.flow_at(river.x, river.z)
	check(rf.y > 0.3, "the river runs south, downhill (%s m/s)" % str(rf))
	var dry := _find_flat_site(60, 60)
	check(world.flow_at(dry.x, dry.z) == Vector2.ZERO, "dry ground has no current")
	var stream_ok := false
	for x in range(2, w - 2):
		for z in range(0, world.size_blocks.z, 4):
			var f: Vector2 = world.flow_at(x, z)
			if f.length() > 0.2 and absf(f.x) > absf(f.y) * 2.0:
				stream_ok = true
				break
		if stream_ok:
			break
	check(stream_ok, "streams run across the map toward the river")
	# Floating: from the river bed, with no input, you rise to float.
	var surf := river.y + 1.0
	var st := {"pos": Vector3(river.x + 0.5, float(world.surface_block_y(river.x, river.z) + 1), river.z + 0.5),
		"vel": Vector3.ZERO, "on_floor": true}
	check(Swimming.is_swimming(Swimming.surface_at(world, st["pos"]), st["pos"], true), "standing on a deep river bed you swim, not walk")
	var z0: float = (st["pos"] as Vector3).z
	st = _swim(mover, st, Vector3.ZERO, false, false, 3.0)
	var chest: float = (st["pos"] as Vector3).y + float(c["chest_m"])
	check(absf(chest - surf) < 0.35 and not st["on_floor"], "you float up with your chest at the surface (%.2f m off)" % (chest - surf))
	var moved: float = (st["pos"] as Vector3).z - z0
	check(moved > 1.0, "the current carries you downstream (%.1f m in 3 s)" % moved)
	# Diving.
	var y0: float = (st["pos"] as Vector3).y
	var dive := _swim(mover, st.duplicate(), Vector3.ZERO, false, true, 0.6)
	check((dive["pos"] as Vector3).y < y0 - 0.4, "Ctrl dives (%.2f m)" % ((dive["pos"] as Vector3).y - y0))
	# Swimming in still water: slower than walking.
	var pst := {"pos": Vector3(pond.x + 0.5, float(pond.y) - 0.6, pond.z + 0.5), "vel": Vector3.ZERO, "on_floor": false}
	pst = _swim(mover, pst, Vector3.ZERO, false, false, 2.0)
	var p0: Vector3 = pst["pos"]
	var still := _swim(mover, pst.duplicate(), Vector3.ZERO, false, false, 2.0)
	check(Vector2((still["pos"] as Vector3).x - p0.x, (still["pos"] as Vector3).z - p0.z).length() < 0.05, "a pond has no current")
	# Pull out at the bank: swim toward the nearest dry column in +x/-x/+z/-z.
	var bank_dir := Vector3.ZERO
	var best := 99
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		for k in range(1, 20):
			if _water_top(pond.x + d.x * k, pond.z + d.z * k) < 0:
				if k < best:
					best = k
					bank_dir = Vector3(d)
				break
	var t0: Vector3 = pst["pos"]
	var sw := _swim(mover, pst.duplicate(), bank_dir, false, false, 1.0)
	var speed := Vector2((sw["pos"] as Vector3).x - t0.x, (sw["pos"] as Vector3).z - t0.z).length() / 1.0
	check(speed < Player.WALK and speed > 0.8, "swimming (%.1f m/s) is slower than walking (%.1f m/s)" % [speed, Player.WALK])
	var out := _swim(mover, pst.duplicate(), bank_dir, true, false, float(best) / 1.5 + 3.0)
	out = _swim(mover, out, Vector3.ZERO, false, false, 2.0)   # time to land: the shallow ring (question 920) lets you out sooner, further up the bank
	var op: Vector3 = out["pos"]
	check(out.get("climbed", false) or op.y > float(pond.y) + 1.5, "Space at the bank pulls you out")
	check(out["on_floor"] and Swimming.surface_at(world, op) == -INF and op.y >= float(pond.y) + 1.5,
		"standing on the bank, out of the water (feet %.1f, surface %.1f)" % [op.y, pond.y + 1.0])
	# Wading: a share of the current.
	var drift := Swimming.wading_drift(world, Vector3(river.x + 0.5, float(river.y), river.z + 0.5), 1.0)
	check(drift.z > 0.0 and drift.length() < rf.length(), "wading, you feel part of the current")
	check(Swimming.wading_drift(world, Vector3(dry.x + 0.5, dry.y + 1.0, dry.z + 0.5), 1.0) == Vector3.ZERO, "no drift on dry ground")


## Water filling holes, breath and drowning, floating items (asked for by
## Block with moving water, first drafts).
func _test_world_details() -> void:
	print("-- world details: fords, springs, marsh edges, cold water")
	var w := world.size_blocks.x
	var gs: Dictionary = world.gen_stats
	# Fords: wide shallow crossings with gravel bars beside the channel.
	var ford_z: Array = gs.get("ford_z", [])
	check(ford_z.size() >= 2, "the river has %d fords" % ford_z.size())
	var ford_x: Array = gs.get("ford_x", [])
	for fi in ford_z.size():
		var z: int = ford_z[fi]
		var shallow := 0
		var deep := 0
		var bars := 0
		# Only across this ford's river (a 1024 m map has a river per region column).
		var fx: int = ford_x[fi]
		for x in range(maxi(1, fx - 14), mini(w - 1, fx + 15)):
			if world.flow_at(x, z).length() < 0.05:
				var h := world.surface_block_y(x, z)
				if world.get_block(x, h, z) == VoxelDefs.GRAVEL and world.get_block(x, h + 1, z) == VoxelDefs.AIR \
						and world.wdist(x, z) <= 4.0:
					bars += 1
				continue
			var top := _water_top(x, z)
			if top < 0:
				continue
			var depth := top - world.surface_block_y(x, z)
			if depth <= 1:
				shallow += 1
			else:
				deep += 1
		check(shallow >= 6 and deep == 0 and bars >= 2,
			"ford at z %d: knee-deep all the way across (%d shallow, %d deep columns) with %d gravel bar blocks" % [z, shallow, deep, bars])
	var cobbles := 0
	for e in world.generated_entities:
		if e["type"] == "item" and e["item"] == "chert_nodule":   # the bank cobbles (Block, 2026-12-25)
			var p: Vector3 = e["pos"]
			for fz in ford_z:
				if absf(p.z - float(fz)) <= 6.0 and world.get_block(int(floor(p.x)), int(floor(p.y)) - 1, int(floor(p.z))) == VoxelDefs.GRAVEL:
					cobbles += 1
	check(cobbles >= 4, "cobbles lie on the gravel bars at the fords (%d)" % cobbles)
	# Springs: a pool at the head of every stream, up in the hills.
	# Cave springs (question 666) are springs too, each with its own stream.
	var cave_springs := 0
	for r in world.gen.cave_springs:
		cave_springs += (world.gen.cave_springs[r] as Array).size()
	check(world.springs.size() == int(gs.get("streams", 0)) + cave_springs, "every stream starts at a spring (%d springs, %d at cave mouths)" % [world.springs.size(), cave_springs])
	var springs_ok := 0
	for sp in world.springs:
		var wet := false
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				if _water_top(int(sp.x) + dx, int(sp.z) + dz) >= 0:
					wet = true
		var river_y := WorldGenerator.river_level(clampi(int(sp.z), 0, world.size_blocks.z - 1))
		if wet and sp.y > river_y + 3.0:
			springs_ok += 1
	check(springs_ok == world.springs.size() and springs_ok > 0, "springs hold water well above the river (%d of %d)" % [springs_ok, world.springs.size()])
	# Marsh edges: reeds, rushes and sphagnum in a ring around ponds, cattails in their shallows.
	var marsh := {"reeds": 0, "rushes": 0, "sphagnum": 0}
	var far := 0
	var pond_cattails := 0
	for e in world.generated_entities:
		if e["type"] != "plant":
			continue
		var p: Vector3 = e["pos"]
		if marsh.has(e["species"]):
			marsh[e["species"]] += 1
			if world.wdist(int(floor(p.x)), int(floor(p.z))) > WorldGenerator.MARSH_M + WorldGenerator.STREAM_HALF_WIDTH + 1.5:
				far += 1
		elif e["species"] == "cattail" and world.flow_at(int(floor(p.x)), int(floor(p.z))) == Vector2.ZERO:
			pond_cattails += 1
	check(int(marsh["reeds"]) >= 10 and int(marsh["rushes"]) >= 10 and int(marsh["sphagnum"]) >= 10,
		"marsh plants ring the ponds %s" % str(marsh))
	check(far == 0, "marsh plants stay near the water (%d too far of %s)" % [far, str(marsh)])
	check(pond_cattails >= 5, "cattails stand in pond shallows (%d)" % pond_cattails)
	for id in ["reeds", "rushes", "sphagnum"]:
		check(GameData.item(id).size() > 0 and BlockTextures.icon(id) != null and BlockTextures.entity_layer("plant." + id) >= 0, "%s is an item with an icon and a plant sprite" % id)
	# Cold water: an hour chest-deep cools you far faster than the same air.
	var dry := Survival.new_vitals()
	var wet_v := Survival.new_vitals()
	for k in 60:
		Survival.step(dry, Survival.STEP_HOURS, {"air_c": 15.0})
		Survival.step(wet_v, Survival.STEP_HOURS, {"air_c": 15.0, "water_depth_m": 1.4})
	check(float(dry["core"]) > 36.9 and float(wet_v["core"]) < 35.0,
		"an hour in cold water brings on hypothermia (core %.1f wet vs %.1f dry)" % [float(wet_v["core"]), float(dry["core"])])
	check(Survival.water_chill_per_hour(0.3) < Survival.water_chill_per_hour(1.0), "wading shallow chills less than standing deep")
	# Unsafe water: still pond water can make you ill; springs, river and streams can't.
	var w2 := world.size_blocks.x
	var pond_col := Vector2i(-1, -1)
	var river_col := Vector2i(-1, -1)
	for z in range(8, world.size_blocks.z - 8, 3):
		for x in range(8, w2 - 8, 3):
			if _water_top(x, z) < 0:
				continue
			if world.flow_at(x, z).length() > 0.3 and river_col.x < 0:
				river_col = Vector2i(x, z)
			elif pond_col.x < 0 and UnsafeWater.is_unsafe(world, x, z):
				pond_col = Vector2i(x, z)
	check(pond_col.x >= 0 and river_col.x >= 0 and not UnsafeWater.is_unsafe(world, river_col.x, river_col.y),
		"pond water %s is unsafe, running water %s is safe" % [pond_col, river_col])
	var spring_safe := true
	for sp in world.springs:
		if UnsafeWater.is_unsafe(world, int(sp.x), int(sp.z)):
			spring_safe = false
	check(spring_safe, "spring water is safe")
	var safe_v := Survival.new_vitals()
	var pond_v := Survival.new_vitals()
	var ill_at := -1
	for k in 400:
		UnsafeWater.sip(safe_v, false)
		if UnsafeWater.sip(pond_v, true) and ill_at < 0:
			ill_at = k
	check(not UnsafeWater.is_ill(safe_v) and ill_at >= 0, "safe sips never make you ill; pond sips sometimes do (first at sip %d)" % ill_at)
	# Since question 2024 the sickness comes some hours after the sip (FoodPoisoning).
	var ill_v := Survival.new_vitals()
	FoodPoisoning.start(ill_v, "pond_water", 1.0)
	var h0 := Survival.health(ill_v)
	var settled := false
	for k in 60 * 11:
		for ev in Survival.step(ill_v, Survival.STEP_HOURS, {"air_c": 15.0}):
			if ev.get("kind", "") == "ill_over":
				settled = true
	check(settled and not UnsafeWater.is_ill(ill_v) and Survival.health(ill_v) < h0 - 20.0 and Survival.health(ill_v) > 30.0,
		"an upset stomach costs health over its hours, then settles (health %.0f -> %.0f)" % [h0, Survival.health(ill_v)])
	var pot := {"item": "bark_container", "water_l": 0.5}
	UnsafeWater.on_fill(pot, true)
	var marked := bool(pot.get("unsafe", false))
	UnsafeWater.on_fill(pot, false)
	var still_marked := bool(pot.get("unsafe", false))
	UnsafeWater.on_boil(pot)
	check(marked and still_marked and not pot.has("unsafe"), "pond water in a container stays unsafe when topped up, and boiling makes it safe")


func _test_water_world() -> void:
	print("-- water fills holes, breath, floating items")
	var w := world.size_blocks.x
	# A still pond's edge: water at the top level with solid ground beside it.
	var edge := Vector3i(-1, -1, -1)
	var out_dir := Vector3i.ZERO
	for z in range(40, world.size_blocks.z - 40, 2):
		for x in range(20, w - 20, 2):
			var top := _water_top(x, z)
			if top < 0 or world.flow_at(x, z) != Vector2.ZERO:
				continue
			for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var dv: Vector3i = d
				var b: Vector3i = Vector3i(x, top, z) + dv
				var b2: Vector3i = b + dv
				if VoxelDefs.solid(world.get_block(b.x, b.y, b.z)) and VoxelDefs.solid(world.get_block(b2.x, b2.y, b2.z)) \
						and world.get_block(b.x, b.y + 1, b.z) != VoxelDefs.WATER:
					edge = Vector3i(x, top, z)
					out_dir = dv
					break
			if edge.x >= 0:
				break
		if edge.x >= 0:
			break
	if edge.x < 0:
		# Ponds taper to a 0.5 m ring now (question 920), so no natural bank
		# is a whole block at the water's level: a step that ran earlier used
		# to leave one. Build the bank a player would, two dirt blocks out
		# from still water with dry ground round the far one.
		for z in range(40, world.size_blocks.z - 40, 2):
			for x in range(20, w - 20, 2):
				var top := _water_top(x, z)
				if top < 0 or world.flow_at(x, z) != Vector2.ZERO:
					continue
				for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
					var dv: Vector3i = d
					var b: Vector3i = Vector3i(x, top, z) + dv
					var b2: Vector3i = b + dv
					var side := Vector3i(dv.z, 0, dv.x)
					var dry := world.get_block(b.x, b.y, b.z) != VoxelDefs.WATER
					for q in [b + Vector3i(0, 1, 0), b2, b2 + Vector3i(0, 1, 0), b2 + side, b2 - side, b2 + dv]:
						dry = dry and not _has_water(q)
					if dry:
						world.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)
						world.set_block(b2.x, b2.y, b2.z, VoxelDefs.DIRT)
						edge = Vector3i(x, top, z)
						out_dir = dv
						break
				if edge.x >= 0:
					break
			if edge.x >= 0:
				break
	check(edge.x >= 0, "found a pond's bank at its water level %s" % edge)
	if edge.x >= 0:
		var b1 := edge + out_dir
		var b2 := b1 + out_dir
		var above := b1 + Vector3i(0, 1, 0)
		world.set_block(b1.x, b1.y, b1.z, VoxelDefs.AIR)
		world.set_block(b2.x, b2.y, b2.z, VoxelDefs.AIR)
		world.set_block(above.x, above.y, above.z, VoxelDefs.AIR)
		authority.tick(0.0)
		check(authority.flow.has(b1) and not authority.flow.has(b2) and not authority.flow.has(above),
			"digging out the bank: water will flow in beside it, not into the hole beyond yet, never above its level")
		check(world.get_block(b1.x, b1.y, b1.z) == VoxelDefs.AIR, "it takes a moment to flow in")
		clock.hours += 1.0 / 60.0
		authority.tick(0.0)
		check(world.get_block(b1.x, b1.y, b1.z) == VoxelDefs.WATER, "half a game minute later the gap is water")
		clock.hours += 1.0 / 60.0
		authority.tick(0.0)
		authority.tick(0.0)
		clock.hours += 1.0 / 60.0
		authority.tick(0.0)
		check(world.get_block(b2.x, b2.y, b2.z) == VoxelDefs.WATER, "and it keeps flowing along the trench")
		check(world.get_block(above.x, above.y, above.z) == VoxelDefs.AIR, "water never rises above its level")
		var sd := authority.to_save()
		check(sd.has("flow") and sd.has("floated_until"), "pending water flow is saved")
		# Natural air over lower water (a fall) never fills: only opened ground does.
		var h0: int = world.gen_height(edge.x, edge.z)
		check(not WaterFlow.feeds(world, Vector3i(edge.x, edge.y + 1, edge.z)) and h0 < edge.y,
			"air over natural water never fills")
	# Breath and drowning.
	var wc := _find_water_column()
	var v: Dictionary = Survival.new_vitals()
	check(_approx(float(v["breath"]), 100.0), "you start with full breath")
	var events := []
	for i in 19:
		events.append_array(Survival.step(v, Survival.STEP_HOURS, {"head_under": true, "air_c": 15.0}))
	check(float(v["breath"]) > 0.0 and float(v["breath"]) < 10.0, "19 game minutes under water: breath almost gone (%.0f%%)" % float(v["breath"]))
	var warned := false
	for ev in events:
		if ev["kind"] == "breath":
			warned = true
	check(warned, "you're warned when breath runs low")
	var cause := ""
	for i in 10:
		for ev in Survival.step(v, Survival.STEP_HOURS, {"head_under": true, "air_c": 15.0}):
			if ev["kind"] == "death":
				cause = ev["cause"]
		if cause != "":
			break
	check(cause == "drowning", "out of breath for a few minutes, you drown (%s)" % cause)
	var v2: Dictionary = Survival.new_vitals()
	v2["breath"] = 10.0
	for i in 3:
		Survival.step(v2, Survival.STEP_HOURS, {"head_under": false, "air_c": 15.0})
	check(float(v2["breath"]) >= 99.9, "a few breaths of air and it's back (%.0f%%)" % float(v2["breath"]))
	if wc.x >= 0:
		var bed := float(world.surface_block_y(wc.x, wc.z) + 1)
		_stand(Vector3(wc.x + 0.5, bed, wc.z + 0.5))
		var deep := (wc.y + 2.0) - bed >= 2.0   # _find_water_column gives the block under the surface
		check(not deep or PlayerSurvival.head_under(authority, 1), "standing on a deep bed, your head is under")
		_stand(Vector3(wc.x + 0.5, float(wc.y) + 2.0 - 1.1, wc.z + 0.5))
		check(not PlayerSurvival.head_under(authority, 1), "floating with your chest at the surface, you can breathe")
	# Floating items.
	var stick := Gathering.stack_of("stick", "pine", "deadwood")
	var stone := Gathering.stack_of("hammerstone", "granite", "sound")
	check(FloatingItems.floats(stick) and not FloatingItems.floats(stone), "wood floats, stone sinks")
	var river := Vector3i(-1, -1, -1)
	for z in range(60, world.size_blocks.z - 60, 3):
		for x in range(20, w - 20, 1):
			var top := _water_top(x, z)
			if top >= 0 and top - world.surface_block_y(x, z) >= 2 and world.flow_at(x, z).length() > 0.5:
				river = Vector3i(x, top, z)
				break
		if river.x >= 0:
			break
	if river.x >= 0:
		var bed := float(world.surface_block_y(river.x, river.z) + 1)
		var sid := authority._spawn_item(stick, Vector3(river.x + 0.5, bed, river.z + 0.5))
		var tid := authority._spawn_item(stone, Vector3(river.x + 0.5, bed, river.z + 0.6))
		var p0: Vector3 = entities.get_entity(sid)["pos"]
		authority.floated_until = clock.hours
		for i in 8:
			clock.hours += 0.25 / 60.0
			authority.tick(0.0)
		var p1: Vector3 = entities.get_entity(sid)["pos"]
		check(absf(p1.y - (river.y + 1.0 - FloatingItems.SINK)) < 0.01, "a dropped stick rises to the surface (%.2f)" % p1.y)
		check(p1.z - p0.z > 1.0, "and drifts downstream with the current (%.1f m)" % (p1.z - p0.z))
		check(absf((entities.get_entity(tid)["pos"] as Vector3).y - bed) < 0.01, "a stone stays on the bed")
		entities.remove(sid)
		entities.remove(tid)


func _test_mover(site: Vector3i) -> void:
	print("-- movement")
	var mover := VoxelMover.new(world, entities)
	var ground := float(site.y + 1)
	var pos := Vector3(site.x + 0.5, ground + 3.0, site.z + 0.5)
	var vel := Vector3.ZERO
	var on_floor := false
	for i in 120:
		vel.y -= Player.GRAVITY / 60.0
		var r := mover.move(pos, vel / 60.0, on_floor)
		pos = r["pos"]
		on_floor = r["on_floor"]
		if on_floor:
			vel.y = 0.0
	check(on_floor and absf(pos.y - ground) < 0.01, "falls and lands on the surface (y=%.3f, expected %.1f)" % [pos.y, ground])
	var wall := Vector3i(site.x + 3, site.y + 1, site.z)
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.DIRT)
	var p := Vector3(site.x + 1.5, ground, site.z + 0.5)
	for i in 90:
		p = mover.move(p, Vector3(4.0 / 60.0, -0.1, 0), true)["pos"]
	check(p.x < wall.x - 0.29 and p.x > wall.x - 0.31, "1 m block blocks walking (x=%.3f)" % p.x)
	# Jump onto it: walk into the block and jump when blocked.
	var apex: float = Player.JUMP * Player.JUMP / (2.0 * Player.GRAVITY)
	check(apex > 1.1, "jump apex %.2f m clears a 1 m block" % apex)
	p = Vector3(site.x + 1.5, ground, site.z + 0.5)
	vel = Vector3.ZERO
	on_floor = true
	var jumped := false
	var frames := 0
	while p.x < wall.x + 0.5 and frames < 300:
		frames += 1
		vel.y -= Player.GRAVITY / 60.0
		var r := mover.move(p, Vector3(4.0 / 60.0, vel.y / 60.0, 0), on_floor)
		p = r["pos"]
		on_floor = r["on_floor"]
		if on_floor:
			vel.y = 0.0
			if r["blocked_h"]:
				vel.y = Player.JUMP
				jumped = true
	for i in 30:
		p = mover.move(p, Vector3(0, -0.1, 0), true)["pos"]
	check(jumped and p.x > wall.x + 0.3 and absf(p.y - (ground + 1.0)) < 0.01,
		"player jumps up onto the 1 m block and stands on it (x=%.2f, y=%.2f)" % [p.x, p.y])
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.AIR)
	# 0.5 m ledge (one cell layer) is stepped over without jumping.
	for cz in 2:
		for cx in 2:
			world.set_micro(wall.x * 2 + cx, wall.y * 2, wall.z * 2 + cz, VoxelDefs.DIRT)
	p = Vector3(site.x + 1.5, ground, site.z + 0.5)
	for i in 45:
		p = mover.move(p, Vector3(4.0 / 60.0, -0.1, 0), true)["pos"]
	for i in 15:
		p = mover.move(p, Vector3(0, -0.1, 0), true)["pos"]
	check(p.x > wall.x + 1.0 and absf(p.y - ground) < 0.01, "0.5 m ledge is stepped over (x=%.2f, y=%.2f)" % [p.x, p.y])
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.AIR)
	var tree: Dictionary = entities.of_type("tree")[0]
	var tp: Vector3 = tree["pos"]
	var q := tp + Vector3(-2.0, 0.05, 0)
	q.y = world.ground_height_at(q.x, q.z, tp.y + 2.0)
	for i in 60:
		q = mover.move(q, Vector3(4.0 / 60.0, -0.1, 0), true)["pos"]
	check(q.x < tp.x - float(tree["radius"]) - 0.25, "tree trunk blocks movement")


## Keep tests of untouched ground, generated entities and first-time player
## actions independent of the shared building sites and progression.
func _run_fixture(step: String, run_step: Callable) -> void:
	var shared_world := world
	var shared_entities := entities
	var shared_authority := authority
	var shared_clock := clock
	var shared_ms := int(fake_ms[0])
	var fixed := Climate.is_fixed()
	var shared_seed := Climate.weather_seed()
	var shared_bank := banked
	banked = {}
	fake_ms[0] = 0
	if fixture_world == null and spare_world != null:
		fixture_world = spare_world
		spare_world = null
		root.add_child(fixture_world)
	if fixture_world == null:
		fixture_world = VoxelWorld.new()
		root.add_child(fixture_world)
		fixture_world.generate(SEED, true)
		fixture_world.fill_all()
	world = fixture_world
	# Other steps generate maps with other seeds. Reusing our terrain
	# skips generate(), which normally sets this global weather seed.
	Climate.set_seed(world.world_seed)
	world.pop_dirty()
	entities = EntityManager.new()
	root.add_child(entities)
	GeneratedEntities.spawn_all(world, entities)
	_setup_authority()
	_stand(Vector3(main_site) + Vector3(0.5, 1.0, 0.5))
	run_step.call()
	world.on_filled = Callable()
	authority.free()
	clock.free()
	entities.free()
	# Reuse the seed, rebuilding columns touched by edits or natural wear.
	# A load can replace the whole world, including its generation caches.
	if step == "test_save_load" or step == "smoke_regions":
		world.free()
		fixture_world = null
	else:
		var columns := {}
		for coord: Vector3i in world.pop_dirty():
			columns[Vector2i(coord.x, coord.z)] = true
		if not columns.is_empty():
			world.regenerate_columns(columns.keys())
		world.water_over.clear()
		world.spills.clear()
		world.wave_open.clear()
		world.wave_beds.clear()
		world.wave_depths.clear()
		# Old edits would consume the next player's water and growth budgets.
		world.edit_log.clear()
		world.growth_log.clear()
	world = shared_world
	entities = shared_entities
	authority = shared_authority
	clock = shared_clock
	fake_ms[0] = shared_ms
	banked = shared_bank
	Climate.set_seed(shared_seed)
	Climate.set_fixed(fixed)


func _test_save_load(site: Vector3i) -> void:
	print("-- save / load")
	# Include a real edit in the save as well as the one made after it.
	world.set_block(site.x + 4, site.y, site.z, VoxelDefs.GRANITE)
	var path := "user://test_save.sav"
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	_swing(ToolDefs.HAND, _top_target(site + Vector3i(0, 0, 1)))   # leaves damage on a cell
	var dmg_key := GameAuthority.work_key("cell", _top_target(site + Vector3i(0, 0, 1))["micro"])
	check(authority.work.has(dmg_key), "partial cell damage is recorded")
	authority.settle_all()   # saving settles pending slumps first
	var sum_before := world.checksum()
	var ents_before := var_to_str(entities.to_save())
	var inv_before := var_to_str(authority.inventory(1))
	var work_before := var_to_str(authority.work)
	var hours_before := clock.hours
	var modified_before := 0
	for c in world.chunks.values():
		if c.modified:
			modified_before += 1
	var r := SaveSystem.save_game(path, world, entities, authority, clock, {"pos": Vector3.ZERO})
	check(r["ok"], "saved")
	report["save"] = r
	for i in 3:
		_swing(ToolDefs.HAND, _top_target(site + Vector3i(0, 0, 2)))
	world.set_block(10, 40 + Basins.LIFT, 10, VoxelDefs.GRANITE)
	entities.remove(entities.of_type("tree")[5]["id"])
	clock.hours += 5.0
	check(world.checksum() != sum_before, "world changed after save")
	var gsv := GeneratedEntities.to_save(world, entities)
	check((gsv["list"] as Array).size() < world.generated_entities.size() / 10,
		"the save keeps only changed generated entities (%d of %d)" % [(gsv["list"] as Array).size(), world.generated_entities.size()])
	check((gsv["removed"] as PackedInt64Array).size() >= 1, "a removed generated tree is saved as removed")
	# A load into the same world changes only the entities that differ from
	# the save, each with its own signal, and resets nothing (the 2026-12-19
	# bug test: making all of them and their views again took seconds).
	var load_sig := {"reset": 0, "reloaded": 0, "touched": 0}
	var on_reset := func() -> void: load_sig["reset"] += 1
	var on_reloaded := func() -> void: load_sig["reloaded"] += 1
	var on_touch := func(_id: int) -> void: load_sig["touched"] += 1
	var on_add := func(_id: int, _animate: bool) -> void: load_sig["touched"] += 1
	var on_gen := func(ids: Array) -> void: load_sig["touched"] += ids.size()
	entities.entities_reset.connect(on_reset)
	entities.entities_reloaded.connect(on_reloaded)
	entities.entity_changed.connect(on_touch)
	entities.entity_removed.connect(on_touch)
	entities.entity_added.connect(on_add)
	entities.generated_added.connect(on_gen)
	var l := SaveSystem.load_game(path, world, entities, authority, clock)
	entities.entities_reset.disconnect(on_reset)
	entities.entities_reloaded.disconnect(on_reloaded)
	entities.entity_changed.disconnect(on_touch)
	entities.entity_removed.disconnect(on_touch)
	entities.entity_added.disconnect(on_add)
	entities.generated_added.disconnect(on_gen)
	check(l["ok"], "loaded")
	report["load_ms"] = l.get("ms", -1)
	check(load_sig["reset"] == 0 and load_sig["reloaded"] == 1 and load_sig["touched"] >= 1
		and load_sig["touched"] < entities.entities.size() / 10,
		"the load touched only the entities that differed (%d of %d), with no reset" % [load_sig["touched"], entities.entities.size()])
	# Making every entity again from the same save (as after another seed) leaves the same.
	var next_before := entities.next_id
	var same_save := GeneratedEntities.to_save(world, entities).duplicate(true)
	check(GeneratedEntities.from_save(world, entities, same_save, true) and var_to_str(entities.to_save()) == ents_before
		and entities.next_id == next_before, "and making every entity again from the save gives the same entities")
	# The entities the generator didn't make are indexed by type (PlantSpread
	# counts the stands born of spread there, not among every plant).
	var made_next := entities.next_id
	var made_before := entities.made_ids("plant").size()
	var made_id := entities.add(Gathering.make_plant("nettle", Vector3(site) + Vector3(0.5, 1.0, 6.5)))
	var made_ok := entities.made_ids("plant").has(made_id) and entities.made_ids("plant").size() == made_before + 1
	for id in entities.made_ids("tree"):
		if GeneratedEntities.is_generated_id(int(id)):
			made_ok = false
	entities.remove(made_id)
	entities.next_id = made_next
	check(made_ok and entities.made_ids("plant").size() == made_before and made_before < entities.ids_of_type("plant").size() / 10,
		"made_ids lists a type's entities that aren't generated, and forgets a removed one")
	check(world.checksum() == sum_before, "edited chunks restored exactly")
	check(world.get_block(10, 40 + Basins.LIFT, 10) == VoxelDefs.AIR, "chunk edited after the save was reverted to generator output")
	check(var_to_str(entities.to_save()) == ents_before, "entities restored exactly (incl. tree cut state)")
	check(var_to_str(authority.inventory(1)) == inv_before, "inventory restored")
	check(var_to_str(authority.work) == work_before, "cell damage and cut progress restored")
	check(is_equal_approx(clock.hours, hours_before), "clock restored")
	var modified_after := 0
	for c in world.chunks.values():
		if c.modified:
			modified_after += 1
	check(modified_after == modified_before, "same set of edited chunks (%d)" % modified_after)
	var fresh := VoxelWorld.new()
	fresh.generate(SEED, true)
	fresh.fill_all()
	world.fill_all()
	var mismatch := 0
	var trail_chunks := 0
	for k in world.chunks:
		if not world.chunks[k].modified and world.chunks[k].blocks != fresh.chunks[k].blocks:
			if _only_trail_earth(world.chunks[k], fresh.chunks[k]):
				trail_chunks += 1
			else:
				if mismatch == 0:
					print("  first unedited chunk differing from fresh generation: ", k)
				mismatch += 1
	check(mismatch == 0, "every unedited chunk matches a fresh generation (apart from game trails worn to trail earth, in %d)" % trail_chunks)
	fresh.free()


## True when chunk `c` differs from the generator's `g` only where game
## trails wore the ground into trail earth (laid by `Trails.lay_generated`
## without marking the chunk edited). Game trails are laid as cells are
## seeded, so whether any are here depends on which steps ran before: the
## check allows them either way (a full run failed when only grass to dirt
## was allowed, after trails got their own trail earth, 2026-12-20).
static func _only_trail_earth(c: ChunkData, g: ChunkData) -> bool:
	var full := [VoxelDefs.GRASS, VoxelDefs.DIRT, VoxelDefs.CUT_SOD, VoxelDefs.CUT_DIRT]
	var half := [BlockRegistry.id("grass_half"), BlockRegistry.id("dirt_half")]
	var te := Trails.trail_earth()
	var te_half := BlockRegistry.id("trail_earth_half")
	for i in VoxelDefs.CHUNK_VOLUME:
		var a := c.state(c.blocks[i])
		var b := g.state(g.blocks[i])
		if a != b and not ((a == te and full.has(b)) or (a == te_half and half.has(b))):
			return false
	return true


## Block storage rework: block states from data/blocks.json, chunk palettes,
## uniform chunks, per-block data and saves by block name.
func _test_block_storage(site: Vector3i) -> void:
	print("-- block storage (states, palettes, per-block data)")
	var t := BlockRegistry.tables()
	var names: PackedStringArray = t["names"]
	var builtin_ok := true
	for i in VoxelDefs.BUILTIN.size():
		builtin_ok = builtin_ok and names[i] == VoxelDefs.BUILTIN[i]
	check(builtin_ok and BlockRegistry.id("loose_dirt") == VoxelDefs.LOOSE_DIRT and BlockRegistry.errors().is_empty(),
		"blocks.json keeps today's blocks as states 0-%d, in VoxelDefs order" % (VoxelDefs.BUILTIN.size() - 1))
	check(BlockRegistry.id("unknown") >= 0 and VoxelDefs.solid(BlockRegistry.id("unknown")), "an 'unknown' placeholder block exists")
	var gc := VoxelDefs.make_cells(VoxelDefs.GRASS)
	check(gc[0] == VoxelDefs.DIRT and gc[3] == VoxelDefs.DIRT and gc[4] == VoxelDefs.GRASS and gc[7] == VoxelDefs.GRASS
		and VoxelDefs.make_cells(VoxelDefs.GRANITE)[5] == VoxelDefs.GRANITE, "subdividing grass gives dirt below and grass on top (blocks.json)")
	check(VoxelDefs.toughness(VoxelDefs.GRANITE) == 6.0 and VoxelDefs.breaks_to(VoxelDefs.GRANITE) == VoxelDefs.GRANITE_RUBBLE
		and VoxelDefs.cell_yield(VoxelDefs.CHERT_RUBBLE) == "chert" and VoxelDefs.falls(VoxelDefs.SAND)
		and VoxelDefs.repose(VoxelDefs.LOOSE_CLAY) == 2 and not VoxelDefs.solid(VoxelDefs.WATER),
		"block properties come from blocks.json unchanged")

	# Expansion of properties into states, past the reserved 255.
	var errs: Array[String] = []
	var test_data := {"properties": {"facing": ["north", "east", "south", "west"], "species": ["oak", "birch", "spruce"], "n": range(300)},
		"blocks": [{"name": "air", "harvest": "none"}, {"name": "unknown", "solid": true},
			{"name": "post", "solid": true, "properties": ["facing", "species"]}, {"name": "big", "properties": ["n"]}]}
	var tt := BlockRegistry.build(test_data, errs)
	var tn: PackedStringArray = tt["names"]
	check(errs.is_empty() and int(tt["count"]) == 2 + 12 + 300 + 1 and tn[2] == "post[facing=north,species=oak]"
		and tn[3] == "post[facing=north,species=birch]" and tn[13] == "post[facing=west,species=spruce]",
		"block properties expand into numbered states, first property slowest")
	check(tn[255] == "(subdivided)" and (tt["solid"] as PackedByteArray)[255] == 0 and (tt["identity"] as PackedInt32Array).size() == BlockRegistry.IDENTITY_MAX,
		"state 255 is reserved for the subdivided marker; identity palette is the first %d states" % BlockRegistry.IDENTITY_MAX)

	# Uniform chunks share one array; an edit copies it first.
	var shared := 0
	var air_chunks: Array[ChunkData] = []
	for c in world.chunks.values():
		if c.blocks_shared:
			shared += 1
			if c.state_at(0) == VoxelDefs.AIR and air_chunks.size() < 2:
				air_chunks.append(c)
	report["uniform_shared_chunks"] = shared
	check(shared > 0 and air_chunks.size() == 2, "uniform generated chunks share one block array (%d of %d)" % [shared, world.chunks.size()])
	if air_chunks.size() == 2:
		var ac := air_chunks[0].coord * 16
		world.set_block(ac.x + 3, ac.y + 3, ac.z + 3, VoxelDefs.GRANITE)
		var other := air_chunks[1].coord * 16
		check(world.get_block(ac.x + 3, ac.y + 3, ac.z + 3) == VoxelDefs.GRANITE and world.get_block(other.x + 3, other.y + 3, other.z + 3) == VoxelDefs.AIR
			and not air_chunks[0].blocks_shared, "editing a shared chunk copies its array first (other chunks unchanged)")
		world.set_block(ac.x + 3, ac.y + 3, ac.z + 3, VoxelDefs.AIR)

	# A non-identity palette changes nothing that reads the world.
	var b := site + Vector3i(0, 2, 0)
	var cc := Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)
	var ch := world.chunk_at(cc)
	var nb := b + Vector3i(-1 if (b.x & 15) == 15 else 1, 0, 0)   # same chunk
	world.set_block(nb.x, nb.y, nb.z, VoxelDefs.GRANITE)
	world.set_micro(nb.x * 2, nb.y * 2 + 1, nb.z * 2, VoxelDefs.AIR)   # a subdivided block too
	var before := PackedInt32Array()
	for i in 32768:
		before.append(world.get_micro(cc.x * 32 + (i & 31), cc.y * 32 + ((i >> 5) & 31), cc.z * 32 + (i >> 10)))
	var tris_before: int = ChunkMesher.build(world.snapshot_for_mesh(cc))["tris"]
	var sum_before := world.checksum()
	var rev := PackedInt32Array()
	for i in range((t["identity"] as PackedInt32Array).size() - 1, -1, -1):
		rev.append(i)
	ch.use_palette(rev)
	var after := PackedInt32Array()
	for i in 32768:
		after.append(world.get_micro(cc.x * 32 + (i & 31), cc.y * 32 + ((i >> 5) & 31), cc.z * 32 + (i >> 10)))
	check(ch.identity == 0 and after == before and int(ChunkMesher.build(world.snapshot_for_mesh(cc))["tris"]) == tris_before
		and world.get_cells(nb.x, nb.y, nb.z)[7] == VoxelDefs.GRANITE and world.get_cells(nb.x, nb.y, nb.z)[4] == VoxelDefs.AIR,
		"a reordered chunk palette reads and meshes the same (%d tris)" % tris_before)
	ch.use_palette(t["identity"])
	check(ch.identity == (t["identity"] as PackedInt32Array).size() and world.checksum() == sum_before, "back to the identity palette, same blocks")

	# States past the identity range, with a test registry installed.
	var real := t
	var f := FileAccess.open(BlockRegistry.PATH, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	(data["properties"] as Dictionary)["n"] = range(600)
	(data["blocks"] as Array).append({"name": "test_post", "label": "Test post", "solid": true, "harvest": "stone",
		"breaks_to": "granite_rubble", "toughness": 1.0, "color": [0.6, 0.4, 0.2], "properties": ["n"]})
	errs.clear()
	BlockRegistry.install(BlockRegistry.build(data, errs))
	world.refresh_tables()
	var p0 := BlockRegistry.state_of("test_post", {"n": 300})   # past state 255 too
	var p7 := BlockRegistry.state_of("test_post", {"n": 307})
	check(errs.is_empty() and p0 > 255 and BlockRegistry.property(p7, "n") == "307" and BlockRegistry.type_name(p7) == "test_post"
		and BlockRegistry.states_of_type("test_post").size() == 600, "test registry: post states like %d lie past the identity palette" % p0)
	var pal_before := ch.palette.size()
	world.set_block(b.x, b.y, b.z, p0)
	world.set_micro(b.x * 2 + 1, b.y * 2, b.z * 2, p7)
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.SUBDIV and world.get_micro(b.x * 2, b.y * 2, b.z * 2) == p0
		and world.get_micro(b.x * 2 + 1, b.y * 2, b.z * 2) == p7 and world.is_solid_micro(b.x * 2 + 1, b.y * 2, b.z * 2)
		and ch.palette.size() == pal_before + 2, "16-bit states get chunk palette entries and read back")
	var mesh := ChunkMesher.build(world.snapshot_for_mesh(cc))
	check(int(mesh["tris"]) > tris_before, "the mesher draws states past the identity palette")
	var saved := ch.to_save()
	var copy := ChunkData.new(cc)
	var unknown := copy.from_save(saved)
	var bi := (b.x & 15) + (b.z & 15) * 16 + (b.y & 15) * 256
	check(unknown.is_empty() and copy.state(copy.micro[bi][0]) == p0 and copy.state(copy.micro[bi][1]) == p7,
		"a chunk saves its palette as block names and loads back")
	# Fill a palette to 255 entries; the next new state is refused until some are unused.
	var full := ChunkData.new(Vector3i.ZERO)
	for k in 255 - BlockRegistry.IDENTITY_MAX:
		full.set_state(k, p0 + k)
	check(full.palette.size() == 255 and full.index_of(p0 + 200) == -1, "a full chunk palette (255 states) refuses a new state")
	var said := script_errors.take()   # the refusal is reported as an error on purpose
	check(said.size() == 1 and said[0].contains("palette full"), "the full palette says so as an error (%s)" % [said])
	full.set_state(0, VoxelDefs.AIR)
	check(full.index_of(p0 + 200) >= 0 and full.state_at(1) == p0 + 1, "unused palette entries are dropped to make room")
	# Clean up while the test states still exist, then put the real registry back.
	world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	world.set_block(nb.x, nb.y, nb.z, VoxelDefs.AIR)
	check(ch.compact() >= 2 and ch.palette.size() == pal_before, "compacting drops the palette entries nothing uses")
	BlockRegistry.install(real)
	world.refresh_tables()
	var copy2 := ChunkData.new(cc)
	var unknown2 := copy2.from_save(saved)
	check(unknown2.size() == 2 and copy2.state(copy2.micro[bi][0]) == BlockRegistry.id("unknown"),
		"blocks a save has that blocks.json lacks load as the 'unknown' placeholder and are reported")

	# Per-block data.
	var db := site + Vector3i(1, 0, 0)
	world.set_block_data(db, "moisture", 0.4, clock.hours)
	world.set_block_data(db, "growth", 2, clock.hours, 5)
	var md := world.get_block_data(db, "moisture")
	check(md.size() == 2 and is_equal_approx(float(md[0]), 0.4) and is_equal_approx(float(md[1]), clock.hours)
		and int(world.get_block_data(db, "growth", 5)[0]) == 2 and world.get_block_data(db, "growth").is_empty(),
		"per-block data keeps a value and the game time it was set, per block or per cell")
	var path := "user://test_block_storage.sav"
	var r := SaveSystem.save_game(path, world, entities, authority, clock, {"pos": Vector3.ZERO})
	world.set_block_data(db, "moisture", 0.9, clock.hours)
	var l := SaveSystem.load_game(path, world, entities, authority, clock)
	check(r["ok"] and l["ok"] and (l["unknown_blocks"] as PackedStringArray).is_empty()
		and is_equal_approx(float(world.get_block_data(db, "moisture")[0]), 0.4), "per-block data is saved and loaded")
	world.set_micro(db.x * 2 + 1, db.y * 2, db.z * 2 + 1, VoxelDefs.AIR)   # cell (1,0,1) = 3
	world.set_micro(db.x * 2 + 1, db.y * 2 + 1, db.z * 2, VoxelDefs.AIR)   # cell (1,1,0) = 5
	check(world.get_block_data(db, "growth", 5).is_empty() and not world.get_block_data(db, "moisture").is_empty(),
		"replacing a cell clears that cell's data only")
	world.set_block(db.x, db.y, db.z, VoxelDefs.LOOSE_DIRT)
	check(world.get_block_data(db, "moisture").is_empty(), "replacing a block clears its data")
	check(SaveSystem.VERSION >= 10, "save version bumped for the block storage rework (10, or later)")


## Block shapes (M5 step 2): posts and bedding drawn, collided with, aimed
## at, placed, taken down, and falling when their support goes.
func _test_walls(site: Vector3i) -> void:
	print("-- walls, doors and shutters (M5 PR 1)")
	var ww := BlockRegistry.states_of_type("wattle_wall")
	var north := BlockRegistry.state_of("wattle_wall", {"facing": "north"})
	var east := BlockRegistry.state_of("wattle_wall", {"facing": "east"})
	var nb := VoxelDefs.shape_boxes(north)[0]
	var eb := VoxelDefs.shape_boxes(east)[0]
	check(ww.size() == 8 and is_equal_approx(nb.size.z, 0.125) and is_equal_approx(nb.size.x, 1.0)
		and is_equal_approx(eb.size.x, 0.125) and is_equal_approx(eb.size.z, 1.0),
		"a wall panel has one state per facing and inset, turned a quarter at a time")
	# A type's state with no values given is its first state, whatever other
	# types name a property the same way (`BlockRegistry._first_value`).
	var bt := BlockRegistry.tables()
	var off_first: Array = []
	for ti in (bt["type_names"] as PackedStringArray).size():
		var tn: String = bt["type_names"][ti]
		if BlockRegistry.state_of(tn) != int(bt["type_first"][ti]):
			off_first.append(tn)
	check(off_first.is_empty() and BlockRegistry.state_of("plank_door", {"open": "true"}) == BlockRegistry.id(
		BlockRegistry.state_name(BlockRegistry.state_of("plank_door")).replace("open=false", "open=true")),
		"a state asked for with values left out takes each type's first value for them %s" % str(off_first))
	var shut := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower", "open": "false"})
	var opened := Doors.swung(shut, true)
	check(BlockRegistry.states_of_type("plank_door").size() == 64 and VoxelDefs.seals(shut) and not VoxelDefs.seals(opened)
		and VoxelDefs.seals(north) and not VoxelDefs.covers(north) and VoxelDefs.seals(VoxelDefs.GRANITE)
		and VoxelDefs.covers(VoxelDefs.GRANITE) and not VoxelDefs.seals(BlockRegistry.id("post"))
		and BlockRegistry.property(opened, "open") == "true" and BlockRegistry.property(opened, "half") == "lower",
		"panels and shut doors seal their block, open ones don't; full blocks seal and cover")
	_clear_inv()
	# A panel faces away from the player: looking north it spans x.
	var b := site + Vector3i(1, 1, 0)
	_stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
	authority.give(1, "wattle_panel", 2)
	var r := authority.request_place(1, _addr_of("wattle_panel"), _top_target(b - Vector3i(0, 1, 0)))
	check(r.get("ok", false) and world.get_block(b.x, b.y, b.z) == north, "a wattle panel is placed across your view (%s)" % str(r.get("reason", "")))
	var b2 := site + Vector3i(3, 1, 0)
	_stand(Vector3(b2.x - 1.5, b2.y, b2.z + 0.5))
	r = authority.request_place(1, _addr_of("wattle_panel"), _top_target(b2 - Vector3i(0, 1, 0)))
	check(r.get("ok", false) and world.get_block(b2.x, b2.y, b2.z) == east, "looking east it spans z")
	var mover := VoxelMover.new(world, entities)
	check(mover.collides(Vector3(b.x + 0.5, b.y, b.z + 0.5)) and not mover.collides(Vector3(b.x + 0.5, b.y, b.z + 0.05)),
		"a panel blocks only its thin middle")
	# Flush (Block, question 82): the key's choice rides in the target; the panel
	# sits against the far face of its block, lining up with a full wall.
	var b3 := site + Vector3i(1, 1, -2)
	world.set_block(b3.x, b3.y - 1, b3.z, VoxelDefs.GRASS)   # outside the flat site: may be half-height ground
	_stand(Vector3(b3.x + 0.5, b3.y, b3.z + 2.5))
	authority.give(1, "wattle_panel", 1)
	var ft := _top_target(b3 - Vector3i(0, 1, 0))
	ft["inset"] = "flush"
	r = authority.request_place(1, _addr_of("wattle_panel"), ft)
	var fl := world.get_block(b3.x, b3.y, b3.z)
	var fb := VoxelDefs.shape_boxes(fl)[0] if r.get("ok", false) else AABB()
	check(r.get("ok", false) and BlockRegistry.property(fl, "inset") == "flush" and BlockRegistry.property(fl, "facing") == "north"
		and is_equal_approx(fb.position.z, 0.0) and is_equal_approx(fb.size.z, 0.125) and VoxelDefs.seals(fl)
		and mover.collides(Vector3(b3.x + 0.5, b3.y, b3.z + 0.05)) and not mover.collides(Vector3(b3.x + 0.5, b3.y, b3.z + 0.5)),
		"a flush panel stands against the far face of its block (%s)" % str(r.get("reason", "")))
	var fe := BlockRegistry.state_of("wattle_wall", {"facing": "east", "inset": "flush"})
	check(is_equal_approx(VoxelDefs.shape_boxes(fe)[0].end.x, 1.0) and is_equal_approx(VoxelDefs.shape_boxes(fe)[0].size.x, 0.125),
		"facing east, flush is against the east face")
	var fdoor := BlockRegistry.state_of("plank_door", {"facing": "north", "half": "lower", "inset": "flush"})
	check(BlockRegistry.property(Shapes.partner_state(fdoor), "inset") == "flush" and BlockRegistry.property(Doors.swung(fdoor, true), "inset") == "flush"
		and BlockRegistry.property(Doors.swung(Doors.swung(fdoor, true), false), "inset") == "flush",
		"a flush door keeps flush on its other half and when it opens and shuts")
	check(BlockRegistry.id_of_saved("wattle_wall[facing=east]") == east and BlockRegistry.id_of_saved("plank_door[facing=north,half=lower,open=false]") == shut
		and BlockRegistry.id_of_saved("wattle_wall[facing=up]") == -1, "a piece saved before it had an inset loads across the middle")
	world.set_block(b3.x, b3.y, b3.z, VoxelDefs.AIR)
	# A door is two blocks tall and keeps its item on the lower half.
	var d := site + Vector3i(1, 1, 2)
	_stand(Vector3(d.x + 0.5, d.y, d.z + 2.5))
	var st := Quality.make_stack("plank_door", 1)
	st["q"] = 44.0
	authority.give_stack(1, st)
	r = authority.request_place(1, _addr_of("plank_door"), _top_target(d - Vector3i(0, 1, 0)))
	var up := d + Vector3i.UP
	check(r.get("ok", false) and world.get_block(d.x, d.y, d.z) == shut
		and BlockRegistry.property(world.get_block(up.x, up.y, up.z), "half") == "upper", "a plank door stands two blocks tall")
	check(mover.collides(Vector3(d.x + 0.5, d.y, d.z + 0.5)), "a shut door blocks the doorway")
	# E opens both halves; you can then walk through the middle.
	tick(1000)
	r = authority.request_interact(1, {"kind": "voxel", "micro": up * 2, "normal": Vector3i(0, 0, 1)})
	check(r.get("ok", false) and r.get("action", "") == "open" and Doors.is_open(world.get_block(d.x, d.y, d.z))
		and Doors.is_open(world.get_block(up.x, up.y, up.z)) and not mover.collides(Vector3(d.x + 0.5, d.y, d.z + 0.5))
		and not VoxelDefs.seals(world.get_block(d.x, d.y, d.z)), "E on either half opens the whole door")
	check(not world.get_block_data(d, Shapes.DATA_KEY).is_empty(), "opening keeps the door's item data")
	# It won't shut on someone standing in the doorway.
	_stand(Vector3(d.x + 0.5, d.y, d.z + 0.5))
	r = authority.request_interact(1, {"kind": "voxel", "micro": d * 2, "normal": Vector3i(0, 0, 1)})
	check(not r.get("ok", false) and Doors.is_open(world.get_block(d.x, d.y, d.z)), "a door won't shut on you (%s)" % r.get("reason", ""))
	_stand(Vector3(d.x + 0.5, d.y, d.z + 2.5))
	r = authority.request_interact(1, {"kind": "voxel", "micro": d * 2, "normal": Vector3i(0, 0, 1)})
	check(r.get("ok", false) and world.get_block(d.x, d.y, d.z) == shut, "E shuts it again")
	# A swing at the upper half takes the whole door down: one item, quality kept.
	_hold(ToolDefs.HAND)
	tick(5000)
	r = authority.request_swing(1, {"kind": "voxel", "micro": up * 2, "normal": Vector3i(0, 0, 1)})
	var got = null
	for addr in Inventory.addresses(authority.inventory(1)):
		var s2 = Inventory.get_slot(authority.inventory(1), addr)
		if s2 != null and s2["item"] == "plank_door":
			got = s2
	check(r.get("ok", false) and world.get_block(d.x, d.y, d.z) == VoxelDefs.AIR and world.get_block(up.x, up.y, up.z) == VoxelDefs.AIR
		and got != null and int(got["count"]) == 1 and is_equal_approx(float(got.get("q", 0.0)), 44.0),
		"taking down either half takes down the door and gives it back once")
	# A door with the ground dug from under it falls as one item.
	authority.give(1, "hurdle_door", 1)
	r = authority.request_place(1, _addr_of("hurdle_door"), _top_target(d - Vector3i(0, 1, 0)))
	check(r.get("ok", false) and VoxelDefs.drops(world.get_block(up.x, up.y, up.z)) == "hurdle_door", "a hurdle door is placed")
	authority.settle_all()
	var before := entities.items_near(Vector3(d) + Vector3(0.5, 0, 0.5), 3.0).size()
	var g := d - Vector3i(0, 1, 0)
	var keep := world.get_block(g.x, g.y, g.z)
	world.set_block(g.x, g.y, g.z, VoxelDefs.AIR)
	for ci in VoxelDefs.MICRO_CELLS:
		authority.disturb(g * 2 + VoxelDefs.cell_coords(ci))
	authority.settle_all()
	var near := entities.items_near(Vector3(d) + Vector3(0.5, 0, 0.5), 3.0)
	check(world.get_block(d.x, d.y, d.z) == VoxelDefs.AIR and world.get_block(up.x, up.y, up.z) == VoxelDefs.AIR
		and near.size() - before == 1, "a door with nothing under it falls as one item")
	for id in near:
		if entities.get_entity(id).get("item", "") == "hurdle_door":
			entities.remove(id)
	world.set_block(g.x, g.y, g.z, keep)
	# A shutter is one block and opens the same way.
	var w := site + Vector3i(3, 1, 2)
	_stand(Vector3(w.x + 0.5, w.y, w.z + 2.5))
	authority.give(1, "plank_shutter", 1)
	r = authority.request_place(1, _addr_of("plank_shutter"), _top_target(w - Vector3i(0, 1, 0)))
	var ws := world.get_block(w.x, w.y, w.z)
	tick(1000)
	var r2 := authority.request_interact(1, {"kind": "voxel", "micro": w * 2, "normal": Vector3i(0, 0, 1)})
	check(r.get("ok", false) and BlockRegistry.property(ws, "half") == "" and r2.get("ok", false)
		and Doors.is_open(world.get_block(w.x, w.y, w.z)) and world.get_block(w.x, w.y + 1, w.z) == VoxelDefs.AIR,
		"a plank shutter is one block and opens with E")
	# Recipes: wattle and the hurdle door are woven; bark panels, plank doors and shutters are made in steps.
	check(GameData.recipe("wattle_panel").get("kind", "") == "weave" and GameData.recipe("hurdle_door").get("kind", "") == "weave"
		and GameData.recipe("bark_panel").get("kind", "") == "steps" and GameData.recipe("plank_door").get("kind", "") == "steps"
		and GameData.recipe("plank_shutter").get("output", "") == "plank_shutter", "wall pieces, doors and shutters have recipes")
	# One weave makes 4 wattle panels from 4 panels' rods and poles (Block, question 2103).
	var wr := GameData.recipe("wattle_panel")
	var wx: Dictionary = wr.get("extras", {})
	check(int(wr.get("count", 1)) == 4 and int(wx.get("withies", 0)) + 1 == 32 and int(wx.get("pole", 0)) == 8,
		"one wattle weave makes 4 panels from 32 willow rods and 8 poles, a pen hurdle's rods for each panel")
	# Saves keep the facing and open state by name.
	var c := world.chunk_at(Vector3i(w.x >> 4, w.y >> 4, w.z >> 4))
	var saved: Dictionary = c.to_save()
	var back := ChunkData.new(c.coord)
	back.from_save(saved)
	check(back.state_at((w.x & 15) + (w.z & 15) * 16 + (w.y & 15) * 256) == world.get_block(w.x, w.y, w.z), "a save keeps the shutter's facing and open state")
	for p in [b, b2, w]:
		world.set_block(p.x, p.y, p.z, VoxelDefs.AIR)
	_clear_inv()


func _test_rooms(site: Vector3i) -> void:
	print("-- rooms and shelter classes (M5 PR 2)")
	var w := world
	var changed: Array = []
	var put := func(x: int, y: int, z: int, m: int) -> void:
		changed.append([Vector3i(x, y, z), w.get_block_raw(x, y, z)])
		w.set_block(x, y, z, m)
	var f0 := site.y + 1                       # floor level (feet)
	# Clear a space, then build a 4 x 4 hut of cut dirt: walls 2 high, a flat roof.
	for x in range(-3, 8):
		for z in range(-3, 8):
			for y in range(f0, f0 + 14):
				if w.get_block(site.x + x, y, site.z + z) != VoxelDefs.AIR:
					put.call(site.x + x, y, site.z + z, VoxelDefs.AIR)
			put.call(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var wall := VoxelDefs.CUT_DIRT
	for x in range(-1, 5):
		for z in range(-1, 5):
			var edge := x == -1 or x == 4 or z == -1 or z == 4
			for y in [f0, f0 + 1]:
				if edge:
					put.call(site.x + x, y, site.z + z, wall)
			put.call(site.x + x, f0 + 2, site.z + z, wall)
	var pos := Vector3(site.x + 1.5, f0, site.z + 1.5)
	var st := Shelters.evaluate(w, pos)
	check(st["class"] == "solid_shelter" and int(st["room"]["area"]) == 16 and int(st["room"]["openings"]) == 0
		and int(st["room"]["ceiling"]) == 2, "a closed 4 x 4 hut of earth is a solid shelter (%s, %s)" % [st["class"], str(st.get("room", {}))])
	# A doorway (2 blocks) is one opening; it costs some insulation.
	put.call(site.x + 1, f0, site.z - 1, VoxelDefs.AIR)
	put.call(site.x + 1, f0 + 1, site.z - 1, VoxelDefs.AIR)
	var s1 := Shelters.evaluate(w, pos)
	check(int(s1["room"]["openings"]) == 1 and String(s1["class"]).ends_with("shelter") and s1["class"] != "partial"
		and float(s1["room"]["insulation"]) < float(st["room"]["insulation"]), "an open doorway is one opening and lets heat out (%s)" % s1["class"])
	# Question 81 (Block): a gap counts once per 2 open blocks, so a window two
	# blocks wide is one opening and a 2 x 2 one is two.
	put.call(site.x + 2, f0 + 1, site.z + 4, VoxelDefs.AIR)
	put.call(site.x + 3, f0 + 1, site.z + 4, VoxelDefs.AIR)
	var s1w := int(Shelters.evaluate(w, pos)["room"]["openings"])
	put.call(site.x + 2, f0, site.z + 4, VoxelDefs.AIR)
	put.call(site.x + 3, f0, site.z + 4, VoxelDefs.AIR)
	var s1b := int(Shelters.evaluate(w, pos)["room"]["openings"])
	check(s1w == 2 and s1b == 3, "a window 2 blocks wide is one opening, a 2 x 2 gap two (%d, %d with the doorway)" % [s1w, s1b])
	for p in [Vector3i(2, 0, 4), Vector3i(3, 0, 4), Vector3i(2, 1, 4), Vector3i(3, 1, 4)]:
		put.call(site.x + p.x, f0 + p.y, site.z + p.z, wall)
	# Three windows more: four openings drop it to a partial shelter.
	for k in 3:
		put.call(site.x + 4, f0 + 1, site.z + k, VoxelDefs.AIR)
		put.call(site.x + 4, f0 + 1, site.z + k + 0, VoxelDefs.AIR)
	put.call(site.x + 4, f0 + 1, site.z + 1, wall)   # two separate windows on that side...
	put.call(site.x - 1, f0 + 1, site.z + 2, VoxelDefs.AIR)   # ...and one on the far side
	var s2 := Shelters.evaluate(w, pos, true)
	check(int(s2["room"]["openings"]) == 4 and s2["class"] == "partial" and str(s2["next"][1]).contains("4"),
		"four open gaps drop it to a partial shelter, and the panel says how many (%d)" % int(s2["room"]["openings"]))
	# Shutters and a door seal the gaps again.
	for p in [Vector3i(4, 1, 0), Vector3i(4, 1, 2), Vector3i(-1, 1, 2)]:
		put.call(site.x + p.x, f0 + p.y, site.z + p.z, BlockRegistry.state_of("plank_shutter", {"facing": "east"}))
	put.call(site.x + 1, f0, site.z - 1, BlockRegistry.state_of("plank_door", {"half": "lower"}))
	put.call(site.x + 1, f0 + 1, site.z - 1, BlockRegistry.state_of("plank_door", {"half": "upper"}))
	var s3 := Shelters.evaluate(w, pos)
	check(int(s3["room"]["openings"]) == 0 and String(s3["class"]).ends_with("shelter"), "a shut door and shutters close the room (%s)" % s3["class"])
	var sh := BlockRegistry.state_of("plank_shutter", {"facing": "east"})
	put.call(site.x + 4, f0 + 1, site.z, Doors.swung(sh, true))
	check(int(Shelters.evaluate(w, pos)["room"]["openings"]) == 1, "an open shutter is an opening")
	put.call(site.x + 4, f0 + 1, site.z, sh)
	# A granite hut keeps less heat in: a shelter, not a solid one.
	for x in range(-1, 5):
		for z in range(-1, 5):
			for y in [f0, f0 + 1, f0 + 2]:
				if w.get_block(site.x + x, y, site.z + z) == wall:
					put.call(site.x + x, y, site.z + z, VoxelDefs.GRANITE)
	var s4 := Shelters.evaluate(w, pos)
	check(s4["class"] == "shelter" and str(s4["next"][0]).begins_with("Solid shelter"), "a stone hut is a shelter; the next tier asks for better insulation")
	# Question 90 (Block): walls two blocks thick keep more heat in.
	var thin_ins := float(s4["room"]["insulation"])
	var thick_put: Array[Vector3i] = []
	for x in range(-2, 6):
		for z in range(-2, 6):
			if x == -2 or x == 5 or z == -2 or z == 5:
				for y in [f0, f0 + 1]:
					if w.get_block(site.x + x, y, site.z + z) == VoxelDefs.AIR:
						put.call(site.x + x, y, site.z + z, VoxelDefs.GRANITE)
						thick_put.append(Vector3i(site.x + x, y, site.z + z))
	var s5 := Shelters.evaluate(w, pos)
	check(float(s5["room"]["insulation"]) > thin_ins and s5["class"] == "solid_shelter",
		"a stone hut with walls two blocks thick keeps more heat in (%d%% from %d%%: %s)" % [roundi(float(s5["room"]["insulation"]) * 100.0), roundi(thin_ins * 100.0), s5["class"]])
	for p in thick_put:
		w.set_block(p.x, p.y, p.z, VoxelDefs.AIR)
	# Warmth: the shelter adds heat that builds up over time; a fire inside adds more.
	var old: Vector3 = authority.players[1]["pos"]
	authority.players[1]["pos"] = pos
	authority.players[1]["room_heat_c"] = 0.0
	var base := Shelters.target_c(authority, 1)
	Shelters.step(authority, 1, 0.05)
	var early := Shelters.warmth_for(authority, 1)
	Shelters.step(authority, 1, 5.0)
	check(base > 0.0 and early > 0.0 and early < base and _approx(Shelters.warmth_for(authority, 1), base, 0.01)
		and authority.warmth_breakdown(1).has("shelter"), "a shelter warms you (%s), building up over time" % Units.temp_diff(base))
	var fire := Fires.make_fire(Vector3(site.x + 2.5, f0, site.z + 2.5))
	fire["stage"] = "fuel"
	fire["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var fid := entities.add(fire, true)
	var with_fire := Shelters.target_c(authority, 1)
	check(with_fire > base, "a fire inside the room adds warmth (%s more)" % Units.temp_diff(with_fire - base))
	entities.remove(fid)
	# Outside, it's open air.
	authority.players[1]["pos"] = Vector3(site.x - 2.5, f0, site.z - 2.5)
	check(Shelters.evaluate(w, authority.players[1]["pos"])["class"] == "none" and Shelters.target_c(authority, 1) == 0.0, "outside the hut is open air, no shelter warmth")
	authority.players[1]["pos"] = old
	authority.players[1]["room_heat_c"] = 0.0
	changed.reverse()
	for c in changed:
		var b: Vector3i = c[0]
		w.set_block(b.x, b.y, b.z, int(c[1]))


func _test_shapes(site: Vector3i) -> void:
	print("-- block shapes (posts, bedding, support)")
	var post := BlockRegistry.id("post")
	var bed := BlockRegistry.id("leaf_bedding")
	check(VoxelDefs.is_shape(post) and not VoxelDefs.solid(post) and VoxelDefs.carries(post) and VoxelDefs.drops(post) == "wooden_post"
		and VoxelDefs.is_shape(bed) and not VoxelDefs.carries(bed) and VoxelDefs.shape_boxes(post).size() == 1
		and is_equal_approx(VoxelDefs.shape_boxes(bed)[0].size.y, 0.125), "posts and bedding are shapes from blocks.json (boxes in 1/16 m)")
	_clear_inv()
	_stand(Vector3(site.x + 2.5, site.y + 1, site.z + 0.5))
	var b := site + Vector3i(0, 1, 0)
	var st := Quality.make_stack("wooden_post", 1)
	st["q"] = 37.0
	authority.give_stack(1, st)
	var r := authority.request_place(1, _addr_of("wooden_post"), _top_target(site))
	check(r.get("ok", false) and world.get_block(b.x, b.y, b.z) == post and _have("wooden_post") == 0,
		"a post is placed on the ground as a 1 m shape block %s" % str(r.get("reason", "")))
	# Mesh: the post adds faces; the ground under it stays hidden only where covered.
	var cc := Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)
	var mesh := ChunkMesher.build(world.snapshot_for_mesh(cc))
	check(int(mesh["tris"]) > 0, "the mesher draws shapes")
	# Collision: you can stand beside the post in the same block, not in it.
	var mover := VoxelMover.new(world, entities)
	check(mover.collides(Vector3(b.x + 0.5, b.y, b.z + 0.5)) and not mover.collides(Vector3(b.x + 0.07, b.y, b.z + 0.5)),
		"a post blocks movement only where it stands, not in the rest of its block")
	var p := Vector3(b.x - 1.5, b.y, b.z + 0.5)
	for i in 90:
		p = mover.move(p, Vector3(3.0 / 60.0, -0.1, 0), true)["pos"]
	check(absf(p.x - (b.x + 6.0 / 16.0 - 0.3)) < 0.02, "walking into a post stops at its side (x=%.3f)" % p.x)
	# Aim: a ray past the post's side misses it; one at it hits its face.
	var miss := VoxelRaycast.cast(world, Vector3(b.x + 0.1, b.y + 0.5, b.z - 2.0), Vector3(0, 0, 1), 4.0)
	var hit := VoxelRaycast.cast(world, Vector3(b.x + 0.5, b.y + 0.5, b.z - 2.0), Vector3(0, 0, 1), 4.0)
	check(not (miss.get("hit", false) and miss.get("material", -1) == post) and hit.get("hit", false) and hit["material"] == post
		and hit["normal"] == Vector3i(0, 0, -1) and absf(float(hit["distance"]) - (2.0 + 6.0 / 16.0)) < 0.01,
		"a ray hits the post's face, and passes beside it")
	# A second post stacks on the first (posts carry); bedding needs ground.
	var b2 := b + Vector3i(0, 1, 0)
	authority.give(1, "wooden_post", 1)
	r = authority.request_place(1, _addr_of("wooden_post"), {"kind": "voxel", "micro": b * 2 + Vector3i(1, 1, 1), "normal": Vector3i(0, 1, 0)})
	check(r.get("ok", false) and world.get_block(b2.x, b2.y, b2.z) == post, "a post stands on a post")
	authority.give(1, "leaf_litter", 1)
	var air := site + Vector3i(4, 3, 0)
	r = authority.request_place(1, _addr_of("leaf_litter"), {"kind": "voxel", "micro": air * 2, "normal": Vector3i(0, 1, 0)})
	check(not r.get("ok", false) and world.get_block(air.x, air.y, air.z) == VoxelDefs.AIR, "bedding can't float in the air (%s)" % r.get("reason", ""))
	var bb := site + Vector3i(1, 0, 1)
	_stand(Vector3(bb.x + 0.5, bb.y + 1, bb.z + 2.5))
	r = authority.request_place(1, _addr_of("leaf_litter"), _top_target(bb))
	check(r.get("ok", false) and BlockRegistry.type_name(world.get_block(bb.x, bb.y + 1, bb.z)) == "leaf_bed"
		and BlockRegistry.type_name(world.get_block(bb.x, bb.y + 1, bb.z - 1)) == "leaf_bed", "leaf-litter bedding is laid on the ground, two blocks long")
	# Sleeping on it spares the bare-ground warmth penalty.
	var v := authority.vitals(1)
	v["asleep"] = true
	var bare := Survival.comfort_c(v)
	v["bedding"] = Shapes.on_bedding(authority, Vector3(bb.x + 0.5, bb.y + 1.125, bb.z + 0.5))
	var bedded := Survival.comfort_c(v)
	v["asleep"] = false
	v.erase("bedding")
	check(is_equal_approx(bare - bedded, float(Survival.cfg("body")["sleep_comfort_penalty_c"])),
		"sleeping on bedding needs %s less warmth than the bare ground" % Units.temp_diff(bare - bedded))
	# Gravity: dig out the ground under the posts; both fall as items.
	authority.settle_all()
	var ents_before := entities.items_near(Vector3(b) + Vector3(0.5, 0, 0.5), 3.0).size()
	world.set_block(site.x, site.y, site.z, VoxelDefs.AIR)
	for ci in VoxelDefs.MICRO_CELLS:
		authority.disturb(site * 2 + VoxelDefs.cell_coords(ci))
	authority.settle_all()
	var near := entities.items_near(Vector3(b) + Vector3(0.5, 0, 0.5), 3.0)
	var posts := 0
	var kept_q := false
	for id in near:
		var e := entities.get_entity(id)
		if e.get("item", "") == "wooden_post":
			posts += 1
			kept_q = kept_q or is_equal_approx(float(e.get("q", 0.0)), 37.0)
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR and world.get_block(b2.x, b2.y, b2.z) == VoxelDefs.AIR and posts == 2
		and near.size() - ents_before == 2 and kept_q, "with the ground dug away both posts fall and land as items (quality kept)")
	# Natural terrain doesn't fall: the dirt beside the hole stays.
	check(VoxelDefs.solid(world.get_block(site.x + 1, site.y, site.z)), "natural ground beside the hole stays put")
	# Taking bedding down by hand gives it back.
	_hold(ToolDefs.HAND)
	tick(5000)
	r = authority.request_swing(1, {"kind": "voxel", "micro": (bb + Vector3i(0, 1, 0)) * 2, "normal": Vector3i(0, 1, 0)})
	check(r.get("ok", false) and r.get("action", "") == "take_down" and world.get_block(bb.x, bb.y + 1, bb.z) == VoxelDefs.AIR
		and world.get_block(bb.x, bb.y + 1, bb.z - 1) == VoxelDefs.AIR and _have("leaf_litter") == 1, "a swing takes bedding down whole and gives it back")
	world.set_block(site.x, site.y, site.z, VoxelDefs.DIRT)
	for id in near:
		if entities.get_entity(id).get("item", "") == "wooden_post":
			entities.remove(id)
	_clear_inv()
	# Getting them: a post is hewn from raw timber with an axe; litter is
	# gathered under broadleaf trees and builds up again over game days.
	var rp := GameData.recipe("wooden_post")
	var stg: Array = Crafting.stages(rp)
	check(rp.get("input", "") == "billet" and stg.size() == 2 and Crafting.tool_ok(stg[0], "stone_hand_axe")
		and Crafting.tool_ok(stg[0], "hafted_stone_axe") and not Crafting.tool_ok(stg[0], "chert_flake"),
		"a post is hewn from raw timber with a hand axe or hafted axe (not a flake)")
	var oak := {}
	for id in entities.entities:
		var e: Dictionary = entities.entities[id]
		if e["type"] == "tree" and e.get("species", "") == "oak":
			oak = e
			break
	var got := false
	var raked := Vector3i.ZERO
	if not oak.is_empty():
		var tp: Vector3 = oak["pos"]
		for off in [Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 0, 2), Vector3i(0, 0, -2)]:
			var gx: int = floori(tp.x) + off.x
			var gz: int = floori(tp.z) + off.z
			var g := Vector3i(gx, world.surface_block_y(gx, gz), gz)
			if not LeafLitter.under_trees(authority, g):
				continue
			_stand(Vector3(g.x + 0.5, g.y + 1, g.z + 1.5))
			for k in 2:   # the first E may pull tall grass
				var rr := authority.request_interact(1, _top_target(g))
				if rr.get("item", "") == "leaf_litter":
					got = true
					raked = g
					break
			if got:
				break
	check(got and _have("leaf_litter") == 1, "E on the ground under an oak gathers leaf litter")
	if got:
		var again := authority.request_interact(1, _top_target(raked))
		world.set_block_data(raked, LeafLitter.DATA_KEY, true, clock.hours - float(LeafLitter.cfg()["regrow_days"]) * 24.0 - 1.0)
		var later := authority.request_interact(1, _top_target(raked))
		check(not again.get("ok", false) and later.get("item", "") == "leaf_litter", "raked ground gives litter again only after it builds up (%s)" % again.get("reason", ""))
		# The same ground as a half-height step (a hillside) gives litter too,
		# aimed at as the game does, on its lower cell; the bed of the shallows doesn't.
		var whole := world.get_block_raw(raked.x, raked.y, raked.z)
		world.set_block(raked.x, raked.y, raked.z, BlockRegistry.id("grass_half"))
		world.set_block_data(raked, LeafLitter.DATA_KEY, true, clock.hours - float(LeafLitter.cfg()["regrow_days"]) * 24.0 - 1.0)
		var on_step := authority.request_interact(1, {"kind": "voxel", "micro": raked * 2, "normal": Vector3i(0, 1, 0)})
		check(world.is_half_block(raked.x, raked.y, raked.z) and LeafLitter.under_trees(authority, raked) and on_step.get("item", "") == "leaf_litter",
			"a half-height step under an oak gives leaf litter too (%s)" % str(on_step.get("reason", on_step.get("action", ""))))
		world.set_block(raked.x, raked.y, raked.z, whole)
	_clear_inv()
	# Benchmark: a built-up chunk (posts and bedding in every other block of
	# the upper half, a worst case for the shape pass).
	var bc := Vector3i(site.x >> 4, (site.y >> 4) + 1, site.z >> 4)
	var o := bc * 16
	var placed := 0
	for y in range(8, 16):
		for z in 16:
			for x in 16:
				if (x + y + z) % 2 == 0 and world.get_block(o.x + x, o.y + y, o.z + z) == VoxelDefs.AIR:
					world.set_block(o.x + x, o.y + y, o.z + z, post if (x + z) % 4 == 0 else bed)
					placed += 1
	var times := []
	for k in 5:
		var t0 := Time.get_ticks_usec()
		var res := ChunkMesher.build(world.snapshot_for_mesh(bc))
		times.append((Time.get_ticks_usec() - t0) / 1000.0)
		if k == 0:
			report["built_up_chunk_tris"] = res["tris"]
	times.sort()
	report["built_up_chunk_mesh_ms"] = times[2]
	check(placed > 900 and float(times[2]) < 60.0, "a built-up chunk (%d shapes) meshes in %.1f ms (median of 5, one thread)" % [placed, times[2]])
	for y in range(8, 16):
		for z in 16:
			for x in 16:
				var cur := world.get_block(o.x + x, o.y + y, o.z + z)
				if cur == post or cur == bed:
					world.set_block(o.x + x, o.y + y, o.z + z, VoxelDefs.AIR)


func _test_heavy_digging(site: Vector3i) -> void:
	print("-- heavy digging stress")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var t0 := Time.get_ticks_usec()
	var edits := 0
	for i in 5000:
		var bx := site.x + rng.randi_range(-24, 24)
		var bz := site.z + rng.randi_range(-24, 24)
		var by := world.surface_block_y(bx, bz) - rng.randi_range(0, 1)
		if world.set_micro(bx * 2 + rng.randi_range(0, 1), by * 2 + rng.randi_range(0, 1), bz * 2 + rng.randi_range(0, 1), VoxelDefs.AIR):
			edits += 1
	report["stress_edits"] = edits
	report["stress_edit_apply_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	var subdiv := 0
	for c in world.chunks.values():
		subdiv += c.micro.size()
	report["stress_subdivided_blocks"] = subdiv
	report["stress_remesh"] = renderer.build_all_now()
	report["stress_save"] = SaveSystem.save_game("user://stress.sav", world, entities, authority, clock, {})
	report["stress_load_ms"] = SaveSystem.load_game("user://stress.sav", world, entities, authority, clock).get("ms", -1)
	var e := Benchmark.edit_test(world, Vector3(site), 200)
	report["remesh_worst_case_chunk_ms"] = e
	# Judged by the median, not the average: a few samples slowed by a busy
	# machine (four shards on four cores) pushed the average over the limit
	# while the chunk meshed as fast as ever (Block, question 3453).
	check(e["samples"] == 200 and float(e["median"]) < 50.0, "worst-case (heavily dug) chunk remesh median %.2f ms (avg %.2f, one thread)" % [e["median"], e["avg"]])


func _test_async_remesh(site: Vector3i) -> void:
	print("-- async remesh path")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	renderer.build_all_now()
	var lat: Array[float] = []
	for i in 10:
		var b := site + Vector3i(i % 5, 0, 1 + i / 5)
		_swing("digging_stick_refined", _solid_cell_target(b))
		_swing("digging_stick_refined", _solid_cell_target(b))
		var t0 := Time.get_ticks_usec()
		var guard := 0
		renderer._collect_dirty()
		if renderer.pending_count() == 0:
			continue   # swing changed nothing (out of reach / already loose)
		while renderer.pending_count() > 0 and guard < 2000:
			renderer._dispatch()
			renderer._upload(1000)
			OS.delay_usec(200)
			guard += 1
		lat.append((Time.get_ticks_usec() - t0) / 1000.0)
	report["edit_to_mesh_samples"] = lat.size()
	var avg := 0.0
	for v in lat:
		avg += v
	avg /= lat.size()
	report["edit_to_mesh_ms_avg"] = avg
	check(renderer.pending_count() == 0, "worker remesh queue drains (avg %.1f ms per edit incl. neighbours)" % avg)
	# A mesh snapshot owns its block arrays: an edit made while a worker is
	# meshing must not change what the worker reads.
	var sb := site + Vector3i(0, 0, 3)
	var scc := Vector3i(floori(sb.x / 16.0), floori(sb.y / 16.0), floori(sb.z / 16.0))
	var snap := world.snapshot_for_mesh(scc)
	var center_before: PackedByteArray = (snap["center"] as PackedByteArray).duplicate()
	var micro_before: int = (snap["micro"] as Dictionary).size()
	_swing("digging_stick_refined", _solid_cell_target(sb))
	_swing("digging_stick_refined", _solid_cell_target(sb))
	check(snap["center"] == center_before and (snap["micro"] as Dictionary).size() == micro_before
		and world.chunk_at(scc).version != int(snap["version"]),
		"a mesh snapshot is a copy: later edits don't reach the worker's arrays")
	renderer._in_flight[scc] = true
	renderer._deliver({"coord": scc}, {})   # what a failed mesher returns
	renderer._upload(1000)
	check(not renderer._in_flight.has(scc), "a failed mesh job is re-queued, not left in flight")
	renderer.build_all_now()


# --- Milestone 2 -------------------------------------------------------------

func _give_raw(item: String, material: String, condition: String, n := 1) -> void:
	authority.give_stack(1, Gathering.stack_of(item, material, condition, n))


## Select the hotbar slot holding `item` (moving it there if needed).
func _select(item: String) -> void:
	var addr := _addr_of(item)
	if addr.begins_with("pack") or addr == Inventory.MAP_SLOT:
		authority.request_quick_move(1, addr)   # a map picked up goes in the map slot first
		addr = _addr_of(item)
	authority.request_select(1, Inventory.index_of(addr))


## Put `tool` in the last hotbar slot and hold it (keeps slot 1 for stock).
func _hold_last(tool: String) -> void:
	var inv := authority.inventory(1)
	var last := Inventory.hotbar_size(inv) - 1
	if tool == ToolDefs.HAND:
		inv["hotbar"][last] = null
	else:
		# "copper_hammer:bronze" is the copper hammer cast in bronze.
		var metal := tool.get_slice(":", 1) if tool.contains(":") else ""
		var st := Quality.make_stack(tool.get_slice(":", 0)) if metal == "" \
			else Quality.make_stack(tool.get_slice(":", 0), 1, [{"material": metal, "condition": "work_hardened", "q": 50.0}])
		st["q"] = 50.0
		Durability.init(st)
		inv["hotbar"][last] = st
	inv["sel"] = last


func _workpieces() -> Array:
	return entities.of_type("workpiece")


## Strike every cell that must go, edge first, picking the cell least likely
## to cost the outline (as a careful player would). Returns the last result.
func _finish_pattern(id: int) -> Dictionary:
	var last := {}
	for guard in 400:
		var e := entities.get_entity(id)
		if e.is_empty():
			break
		var hit := -1
		var best := 2.0
		var tq: float = authority.held_tool(1)[1]
		for y in int(e["h"]):
			for x in int(e["w"]):
				if Crafting.cell(e, x, y) == "#" and Crafting.outline(e, x, y) == "." and Crafting.on_edge(e, x, y):
					var risk := float(Crafting.strike_risk(e, y * int(e["w"]) + x, tq)["outline"])
					if risk < best:
						best = risk
						hit = y * int(e["w"]) + x
		if hit < 0:
			break
		tick(5000)
		last = authority.request_craft_strike(1, id, hit)
	return last


## The skill level a just-finished piece was made with (the finish bonus
## comes after the piece is made).
func _skill_used(kind: String) -> float:
	return Skills.level_for_xp(Skills.xp(authority.players[1], kind) - float(Skills.cfg()["xp_per_finish"]))


func _test_m2_crafting(site: Vector3i) -> void:
	print("-- M2 crafting: workpieces, carving, knapping, assembly")
	authority.players[1]["skills"] = {}
	check(GameData.recipes().size() >= 11, "recipes loaded (%d)" % GameData.recipes().size())
	for rid in GameData.recipes():
		var r := GameData.recipe(rid)
		if r["kind"] == "pattern":
			check(Crafting.total_to_remove(r) > 0, "%s: pattern removes %d cells" % [rid, Crafting.total_to_remove(r)])
	_clear_inv()
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var top := _top_target(site)
	# Carving: oak deadwood stick on the ground -> basic digging stick.
	_give_raw("stick", "oak", "deadwood", 3)
	_select("stick")
	var said: Array[String] = []
	var listen := func(_p: int, t: String): said.append(t)
	authority.feedback.connect(listen)
	var r := authority.request_place(1, "", top)
	authority.feedback.disconnect(listen)
	var last_said: String = said[-1] if said.size() > 0 else "nothing"
	check(last_said.contains("on the ground") and last_said.contains("Press E on it to choose what to make"),
		"laying stock down says what to press next (\"%s\")" % last_said)
	# Raw timber now has two pattern recipes (spade, bowl), so the one-recipe message is checked with the spade alone.
	var t_spade := Workpieces.next_step_text("billet", "on the stump", ["wooden_spade"])
	check(t_spade.contains("gold outline") and t_spade.contains("to make: Wooden spade"), "one pattern recipe: the message names it and says to strike it where it lies (\"%s\")" % t_spade)
	var t_two := Workpieces.next_step_text("billet", "on the stump", GameData.recipes_for_input("billet"))
	check(t_two.contains("Press E on it to choose what to make"), "raw timber (spade, bowl) asks which to make (\"%s\")" % t_two)
	# Nettle stalks are twisted turn by turn since question 1493 (Block), so the one steps recipe is checked with moss.
	var t_moss := Workpieces.next_step_text("sphagnum", "on the ground", GameData.recipes_for_input("sphagnum"))
	check(t_moss.contains("Hold left mouse on it"), "one steps recipe: the message says to hold left mouse (\"%s\")" % t_moss)
	var t_cord := Workpieces.next_step_text("nettle_stalks", "on the ground", GameData.recipes_for_input("nettle_stalks"))
	check(t_cord.contains("left click twists"), "a twist recipe: the message says to click each twist (\"%s\")" % t_cord)
	check(r.get("ok", false) and r.get("surface", "") == "ground", "a stick lays on grass as a workpiece on 'ground'")
	check(authority.count_item(1, "stick") == 2, "one stick used for it")
	var id: int = r.get("id", -1)
	check(entities.get_entity(id).get("recipe", "x") == "", "a stick has several recipes: nothing chosen yet")
	r = authority.request_place(1, "", top)
	check(not r.get("ok", true), "no second workpiece on the same spot")
	r = authority.request_craft_choose(1, id, "hand_axe")
	check(not r.get("ok", true), "can't choose a stone recipe for a stick")
	r = authority.request_craft_choose(1, id, "basic_digging_stick")
	var e := entities.get_entity(id)
	check(r.get("ok", false) and (e["grid"] as String).length() == 36, "choosing a pattern lays out the 12x3 stick blank")
	_hold_last(ToolDefs.HAND)
	tick(5000)
	r = authority.request_craft_strike(1, id, 11)
	check(not r.get("ok", true), "carving needs a cutting tool, not bare hands")
	_hold_last("chert_flake")
	tick(5000)
	r = authority.request_craft_strike(1, id, 12 + 5)
	check(not r.get("ok", true), "an inner cell can't be struck (work from the edge)")
	r = _finish_pattern(id)
	check(r.get("completed", false) and authority.count_item(1, "digging_stick_basic") == 1, "carving the outline makes a basic digging stick")
	var made: Dictionary = r.get("output", {})
	var expect := Quality.suitability("oak", "deadwood", "digging_point") * 0.9 * Skills.quality_mod(_skill_used("carve"))
	check(_approx(float(made.get("q", 0)), minf(expect, 70.0), 0.1), "quality = oak deadwood digging point x0.9 ground surface x carving skill (%.1f vs %.1f)" % [float(made.get("q", 0)), expect])
	check(entities.get_entity(id).is_empty(), "the finished workpiece is gone")
	# Mistakes: 3 outline cells off a haft (2 allowed) ruins it.
	_select("stick")
	r = authority.request_place(1, "", top)
	id = r.get("id", -1)
	authority.request_craft_choose(1, id, "haft")
	_hold_last("chert_flake")
	var outline_edge := [1, 2, 13]
	var mistakes := 0
	for c in outline_edge:
		tick(5000)
		r = authority.request_craft_strike(1, id, c)
		mistakes += int(r.get("mistake", 0))
	check(mistakes == 3 and r.get("ruined", false) and entities.get_entity(id).is_empty(), "3 outline cells cut off a haft (2 allowed): ruined")
	# Take back before work starts.
	_select("stick")
	r = authority.request_place(1, "", top)
	id = r.get("id", -1)
	r = authority.request_craft_take_back(1, id)
	check(r.get("action", "") == "take" and authority.count_item(1, "stick") == 1, "an untouched workpiece can be picked back up")
	# Steps by hand: improvised digging stick.
	_select("stick")
	r = authority.request_place(1, "", top)
	id = r.get("id", -1)
	authority.request_craft_choose(1, id, "improvised_digging_stick")
	_hold_last(ToolDefs.HAND)
	var target := {"kind": "entity", "id": id}
	for i in 3:
		tick(5000)
		r = authority.request_swing(1, target)
	check(r.get("completed", false) and authority.count_item(1, "digging_stick_improvised") == 1, "3 swings by hand snap a stick into an improvised digging stick")
	check(float(r.get("output", {}).get("q", 100)) <= 40.0, "improvised stage caps it at 40")
	# Knapping on stone at the outcrop.
	_clear_inv()
	var x := int(WorldGenerator.OUTCROP_CENTER.x) + 3
	var z := int(WorldGenerator.OUTCROP_CENTER.y) + 3
	var y := world.surface_block_y(x, z)
	_stand(Vector3(x + 0.5, y + 1, z + 1.8))
	_give_raw("chert_nodule", "chert", "sound", 3)
	_select("chert_nodule")
	r = authority.request_place(1, "", _top_target(Vector3i(x, y, z)))
	check(r.get("ok", false) and r.get("surface", "") == "stone", "a nodule on the limestone lies on 'stone' (%s)" % r.get("surface", r.get("reason", "")))
	id = r.get("id", -1)
	authority.request_craft_choose(1, id, "hand_axe")
	_hold_last("hammerstone")
	r = _finish_pattern(id)
	check(r.get("completed", false) and authority.count_item(1, "stone_hand_axe") == 1, "knapping the outline makes a stone hand axe (mistakes from fracture allowed)")
	var wp_probe := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", "sound"), Vector3.ZERO, "stone")
	var flawed := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", "flawed"), Vector3.ZERO, "stone")
	check(Crafting.fracture_chance(flawed, 50.0) > 4.0 * Crafting.fracture_chance(wp_probe, 50.0), "flawed chert strays far more often than sound chert (%.3f vs %.3f)" % [
		Crafting.fracture_chance(flawed, 50.0), Crafting.fracture_chance(wp_probe, 50.0)])
	# Steps with a tool: sharp flakes.
	_select("chert_nodule")
	r = authority.request_place(1, "", _top_target(Vector3i(x + 1, world.surface_block_y(x + 1, z), z)))
	id = r.get("id", -1)
	authority.request_craft_choose(1, id, "sharp_flakes")
	_hold_last(ToolDefs.HAND)
	tick(5000)
	check(not authority.request_swing(1, {"kind": "entity", "id": id}).get("ok", true), "striking flakes needs a hammerstone")
	_hold_last("hammerstone")
	for i in 4 + Workpieces.SKIP_N:   # the last ones leave the optional pressure flaking out
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": id})
	check(r.get("completed", false) and authority.count_item(1, "chert_flake") == 3, "4 hammerstone strikes give 3 sharp flakes")
	# Cordage from 4 stalks; retted beats fresh.
	_clear_inv()
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var cq := {}
	for cond in ["fresh", "retted"]:
		_give_raw("nettle_stalks", "nettle", cond, 4)
		_select("nettle_stalks")
		r = authority.request_place(1, "", top)
		id = r.get("id", -1)
		check(entities.get_entity(id).get("recipe", "") == "cordage", "stalks have one recipe: chosen automatically")
		r = _twist(id)   # twisted a turn at a time where it lies (question 1493)
		cq[cond] = float(r.get("output", {}).get("q", 0))
		check(r.get("completed", false) and authority.count_item(1, "nettle_stalks") == 0, "%d turns twist 4 %s stalks into cordage" % [Weaving.total(GameData.recipe("cordage")), cond])
	check(cq["retted"] > cq["fresh"], "cordage from retted nettle beats fresh (%.0f vs %.0f)" % [cq["retted"], cq["fresh"]])
	# Assembly: the hafted axe keeps its components' qualities. It is put
	# together part by part in the hands (Block, 2026-12-26; HandAssembly).
	_clear_inv()
	var inv_m2 := authority.inventory(1)
	var head := Quality.make_stack("stone_axe_head")
	head["q"] = 80.0
	var haft := Quality.make_stack("haft")
	haft["q"] = 60.0
	inv_m2["offhand"][0] = head
	inv_m2["hotbar"][0] = haft
	inv_m2["sel"] = 0
	tick(5000)
	r = authority.request_hand_work(1)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("cutting tool"), "carving the socket needs a cutting tool on you (%s)" % r.get("reason", ""))
	var flake := Quality.make_stack("chert_flake")
	flake["q"] = 50.0
	inv_m2["hotbar"][3] = flake
	for i in 6:
		tick(5000)
		r = authority.request_hand_work(1)
	check(r.has("piece") and HandAssembly.is_piece(inv_m2["hotbar"][0]) and authority.count_item(1, "haft") == 0,
		"6 swings carve the socket and seat the head; the haft is taken then")
	check(HandAssembly.match_recipe(authority, 1) == "" and HandAssembly.hint_text(authority, 1).contains("cordage"), "it can't be bound without cordage in the off-hand")
	var cord := Quality.make_stack("cordage")
	cord["q"] = 50.0
	inv_m2["offhand"][0] = cord
	for i in 5:
		tick(5000)
		r = authority.request_hand_work(1)
	var axe: Dictionary = r.get("output", {})
	var calc := Quality.compute([{"q": 80.0, "weight": 0.5}, {"q": 60.0, "weight": 0.3}, {"q": 50.0, "weight": 0.2}],
		[0.95, 1.0, Skills.quality_mod(_skill_used(""))], "refined")
	check(r.get("completed", false) and _approx(float(axe.get("q", 0)), float(calc["final"]), 0.1),
		"hafted axe = weighted head 80 / haft 60 / cordage 50, x0.95 in the hands, flake q50 x1.0, x assembly skill (%.1f vs %.1f)" % [float(axe.get("q", 0)), float(calc["final"])])
	check(authority.count_item(1, "haft") == 0 and authority.count_item(1, "cordage") == 0, "haft and cordage used up")
	_clear_inv()
	var top_m2 := _top_target(site)
	authority.give_stack(1, Quality.make_stack("stone_axe_head"))
	_select("stone_axe_head")
	r = authority.request_place(1, "", top_m2)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("in your hands"), "an axe head isn't laid on the ground to haft (%s)" % r.get("reason", ""))
	_clear_inv()
	# Stump is a 'wood' surface.
	var stumps := entities.of_type("stump")
	if not stumps.is_empty():
		var sp: Dictionary = stumps[0]
		_stand((sp["pos"] as Vector3) + Vector3(1.0, 0, 0))
		_give_raw("stick", "birch", "seasoned", 1)
		_select("stick")
		r = authority.request_place(1, "", {"kind": "entity", "id": sp["id"]})
		check(r.get("ok", false) and r.get("surface", "") == "wood", "a stump is a 'wood' work surface")


## Grid cells covered by the outline (as indices), under the current placement.
func _outline_cells(wp: Dictionary) -> Array:
	var out := []
	for y in int(wp["h"]):
		for x in int(wp["w"]):
			if Crafting.outline(wp, x, y) == "#":
				out.append(y * int(wp["w"]) + x)
	return out


func _nodule_wp(cond: String, rid: String, id: int) -> Dictionary:
	var wp := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", cond), Vector3.ZERO, "stone")
	wp["id"] = id
	Crafting.choose(wp, rid)
	return wp


## Waste cut free of the outline falls away by itself (Kyle, 2026-12-18), in
## knapping and carving alike: the work ends once the shape is free.
func _test_loose_waste() -> void:
	print("-- pattern work: loose waste falls away")
	var knap := _nodule_wp("sound", "hand_axe", 7300)
	knap["flaws"] = []
	_check_loose_waste(knap, "knapping")
	var carve := Crafting.make_workpiece(Gathering.stack_of("stick", "oak", "seasoned"), Vector3.ZERO, "wood")
	carve["id"] = 7301
	Crafting.choose(carve, "basic_digging_stick")
	carve["flaws"] = []
	_check_loose_waste(carve, "carving")


## Clear all waste but one cell beside the outline (a) and its waste
## neighbour b, joined to the piece only through a, then strike a.
func _check_loose_waste(wp: Dictionary, what: String) -> void:
	var w := int(wp["w"])
	var h := int(wp["h"])
	var g: String = wp["grid"]
	var a := -1
	var b := -1
	for y in h:
		for x in w:
			if g[y * w + x] != "#" or Crafting.outline(wp, x, y) != ".":
				continue
			var by_outline := false
			for n in Crafting.NEIGHBOURS:
				if Crafting.cell(wp, x + n.x, y + n.y) == "#" and Crafting.outline(wp, x + n.x, y + n.y) == "#":
					by_outline = true
			if not by_outline:
				continue
			for n in Crafting.NEIGHBOURS:
				var q := Vector2i(x + n.x, y + n.y)
				if a >= 0 or Crafting.cell(wp, q.x, q.y) != "#" or Crafting.outline(wp, q.x, q.y) != ".":
					continue
				var free := true
				for m in Crafting.NEIGHBOURS:
					if Crafting.cell(wp, q.x + m.x, q.y + m.y) == "#" and Crafting.outline(wp, q.x + m.x, q.y + m.y) == "#":
						free = false
				if free:
					a = y * w + x
					b = q.y * w + q.x
	if a < 0 or b < 0:
		check(false, "%s: test stock has a waste cell by the outline and one clear of it" % what)
		return
	var g2 := ""
	for i in g.length():
		if g[i] == "#" and Crafting.outline(wp, i % w, i / w) == "." and i != a and i != b:
			g2 += "."
		else:
			g2 += g[i]
	wp["grid"] = g2
	var keep := _outline_cells(wp).size()
	check(Crafting.remaining(wp) == 2, "%s: two waste cells left before the last strike" % what)
	var res := Crafting.strike(wp, a, 100.0)
	var fell := int(res["loose"]) + (1 if int(res["extra"]) == b else 0)
	check(int(res["mistake"]) == 0 and bool(res["done"]) and fell >= 1,
		"%s: the last strike finishes the piece, and the waste cut free falls away (%d fell)" % [what, fell])
	check(Crafting.remaining(wp) == 0 and (wp["grid"] as String).count("#") == keep,
		"%s: only the outline is left" % what)
	# Waste still joined to the outline stays put.
	var still := wp.duplicate(true)
	still["grid"] = g
	check(Crafting.drop_loose(still) == 0, "%s: untouched stock loses nothing" % what)


func _test_crafting_depth() -> void:
	print("-- M3.1 crafting depth: flaws, outline placement, risk, salvage, stages, repair, skill")
	var player_before: Dictionary = authority.players[1].duplicate(true)   # restored at the end
	check(SaveSystem.VERSION >= 6, "save version 6 or later for crafting depth (7 since M4 fire)")
	# Flaws: how many depends on the stone's condition; where is fixed per workpiece.
	for cond in ["sound", "weathered", "flawed"]:
		var fr := GameData.flaw_range("stone", cond)
		var ok := true
		for k in 16:
			var wp := _nodule_wp(cond, "hand_axe", 500 + k)
			var n := (wp["flaws"] as Array).size()
			for i in wp["flaws"]:
				ok = ok and (wp["grid"] as String)[int(i)] == "#"
			ok = ok and n >= int(fr[0]) and n <= int(fr[1])
		check(ok, "%s chert has %d-%d visible flaws, all on the stock" % [cond, int(fr[0]), int(fr[1])])
	var fa := _nodule_wp("flawed", "hand_axe", 4242)
	var fb := _nodule_wp("flawed", "hand_axe", 4242)
	check(fa["flaws"] == fb["flaws"], "the same workpiece always has the same flaws (co-op safe)")
	Crafting.choose(fa, "axe_head")
	check(fa["flaws"] == fb["flaws"], "changing the recipe on the same blank keeps the flaws")
	# Placing the outline.
	var wp := _nodule_wp("sound", "hand_axe", 900)
	var need := 0
	for row in GameData.recipe("hand_axe")["pattern"]:
		need += (row as String).count("#")
	var start := _outline_cells(wp)
	var fits := true
	var moved := 0
	for op in Crafting.ORIENT_OPS:
		var c := wp.duplicate(true)
		if Crafting.orient(c, op) == "":
			moved += 1
			var cells := _outline_cells(c)
			fits = fits and cells.size() == need
			for i in cells:
				fits = fits and (c["grid"] as String)[int(i)] == "#"
	check(moved >= 3 and fits, "the outline can be moved, turned or flipped (%d of %d moves fit), always whole on the stock" % [moved, Crafting.ORIENT_OPS.size()])
	var lft := wp.duplicate(true)
	Crafting.orient(lft, "left")
	check(_outline_cells(lft) != start, "moving the outline changes which cells are kept")
	var pushes := 0
	while Crafting.orient(lft, "left") == "" and pushes < 20:
		pushes += 1
	check(pushes < 8 and _outline_cells(lft).size() == need, "the outline can't be pushed off the stock (stopped after %d more moves)" % pushes)
	var spun := wp.duplicate(true)
	for i in 4:
		Crafting.orient(spun, "turn")
	check(_outline_cells(spun) == start, "four turns bring the outline back")
	var struck := wp.duplicate(true)
	Crafting.strike(struck, 0 * 8 + 2, 50.0)
	check(Crafting.orient(struck, "flip") != "", "the outline is fixed after the first strike")
	# Flaws raise the fracture chance; skill lowers it.
	var clean := _nodule_wp("sound", "hand_axe", 901)
	clean["flaws"] = []
	var nearf := clean.duplicate(true)
	nearf["flaws"] = [1 * 8 + 3]   # under the top-edge cell (3, 0)
	var p0 := Crafting.fracture_at(clean, 3, 0, 50.0)
	var p1 := Crafting.fracture_at(nearf, 3, 0, 50.0)
	check(_approx(p1 - p0, float(GameData.craft_cfg()["flaw_fracture"]), 0.001), "a flaw next to the struck cell adds %.0f%% fracture chance (%.3f -> %.3f)" % [
		100.0 * float(GameData.craft_cfg()["flaw_fracture"]), p0, p1])
	check(_approx(Crafting.fracture_at(nearf, 3, 0, 50.0, 100.0), p1 * Skills.fracture_mult(100.0), 0.001), "knapping skill 100 halves the fracture chance")
	var rk := Crafting.strike_risk(nearf, 3, 50.0)
	check(rk["mistake"] and float(rk["outline"]) <= float(rk["fracture"]), "risk preview: (3, 0) is outline, and outline risk <= fracture risk")
	var off := Crafting.strike_risk(nearf, 2, 50.0)
	check(not off["mistake"] and float(off["fracture"]) > 0.0, "risk preview: (2, 0) is waste with a fracture chance (%.2f)" % float(off["fracture"]))
	# A fracture runs into the flaw when one is next to the strike.
	var into := 0
	for k in 40:
		var t := _nodule_wp("flawed", "hand_axe", 1000 + k)
		t["flaws"] = [1 * 8 + 2]
		var res := Crafting.strike(t, 2, 0.0)
		if int(res["extra"]) >= 0:
			into += 1 if int(res["extra"]) == 1 * 8 + 2 else -100
	check(into > 0, "fractures break off along the flaw next to the struck cell (%d)" % into)
	# A flaw left inside the outline costs quality; the preview matches the result.
	var inside := clean.duplicate(true)
	inside["flaws"] = [3 * 8 + 3]
	var mod_clean := 1.0
	for m in Crafting.mods_for(clean, "hammerstone", 50.0):
		mod_clean *= float(m)
	var mod_flaw := 1.0
	for m in Crafting.mods_for(inside, "hammerstone", 50.0):
		mod_flaw *= float(m)
	check(_approx(mod_flaw, mod_clean * (1.0 - float(GameData.craft_cfg()["flaw_penalty"])), 0.001), "a flaw inside the outline costs x%.2f (x%.3f vs x%.3f)" % [
		1.0 - float(GameData.craft_cfg()["flaw_penalty"]), mod_flaw, mod_clean])
	var weak := _nodule_wp("flawed", "hand_axe", 902)
	weak["flaws"] = []
	var q_clean: float = Crafting.output_stack(weak, {}, "hammerstone", 50.0)["q"]
	weak["flaws"] = [3 * 8 + 3]
	var q_flaw: float = Crafting.output_stack(weak, {}, "hammerstone", 50.0)["q"]
	check(q_flaw < q_clean, "below the stage limit, a flaw left inside lowers the result (%.1f vs %.1f)" % [q_flaw, q_clean])
	var pv := Crafting.preview(inside, "hammerstone", 50.0, [0.9], 40.0)
	check(_approx(float(pv["final"]), float(Crafting.output_stack(inside, {}, "hammerstone", 50.0, [0.9], 40.0)["q"]), 0.001)
		and pv["lines"].size() >= 3, "the quality preview matches the finished piece and lists its causes (%d lines)" % pv["lines"].size())
	# Skill: the curve, mistake cost and the quality bonus, which never lifts a stage limit.
	check(_approx(Skills.level_for_xp(float(Skills.cfg()["half_xp"])), 50.0), "skill 50 at half_xp experience")
	var mis := clean.duplicate(true)
	mis["mistakes"] = 2
	var m0: float = Crafting.mods_for(mis, "hammerstone", 50.0, 0.0)[1]
	var m100: float = Crafting.mods_for(mis, "hammerstone", 50.0, 100.0)[1]
	check(_approx(1.0 - m100, (1.0 - m0) * Skills.mistake_mult(100.0)), "skill 100 cuts the cost of mistakes (x%.2f -> x%.2f)" % [m0, m100])
	var imp := Crafting.make_workpiece(Gathering.stack_of("stick", "oak", "seasoned"), Vector3.ZERO, "wood")
	Crafting.choose(imp, "improvised_digging_stick")
	check(float(Crafting.output_stack(imp, {}, ToolDefs.HAND, -1.0, [], 100.0)["q"]) <= 40.0, "skill never lifts the improvised limit of 40")
	# Salvage from a ruined knap.
	var sv := GameData.salvage("chert_nodule")
	var ruin := clean.duplicate(true)
	var g: String = ruin["grid"]
	var gone := 0
	for i in g.length():
		if g[i] == "#" and gone < 17:
			g = g.substr(0, i) + "." + g.substr(i + 1)
			gone += 1
	ruin["grid"] = g
	var got := Crafting.salvage_stacks(ruin)
	check(got.size() == 2 and got[0]["item"] == sv["flake"] and int(got[0]["count"]) == 17 / int(sv["cells_per_flake"]) and got[1]["item"] == sv["core"],
		"17 cells struck: %d flakes plus a core" % (17 / int(sv["cells_per_flake"])))
	# In the world: ruin an axe head on purpose, keep the core, strike flakes off it.
	_clear_inv()
	var x := int(WorldGenerator.OUTCROP_CENTER.x) + 3
	var z := int(WorldGenerator.OUTCROP_CENTER.y) - 2
	var y := world.surface_block_y(x, z)
	_stand(Vector3(x + 0.5, y + 1, z + 1.8))
	_give_raw("chert_nodule", "chert", "flawed", 1)
	_select("chert_nodule")
	var r := authority.request_place(1, "", _top_target(Vector3i(x, y, z)))
	var id: int = r.get("id", -1)
	authority.request_craft_choose(1, id, "axe_head")
	r = authority.request_craft_orient(1, id, "flip_v")
	check(r.get("ok", false), "request_craft_orient flips the outline before work starts (%s)" % r.get("reason", ""))
	_hold_last("hammerstone")
	var xp0 := Skills.xp(authority.players[1], "knap")
	for guard in 10:
		var e := entities.get_entity(id)
		if e.is_empty():
			break
		var hit := -1
		for i in (e["grid"] as String).length():
			if hit < 0 and Crafting.refuse_strike(e, i) == "" and Crafting.outline(e, i % 8, i / 8) == "#":
				hit = i
		tick(5000)
		r = authority.request_craft_strike(1, id, hit)
	check(r.get("ruined", false) and authority.count_item(1, "chert_core") == 1, "a ruined knap leaves a chert core (salvage %s)" % str(r.get("salvage", [])).left(60))
	check(Skills.xp(authority.players[1], "knap") > xp0, "knapping practice counts even when it fails")
	_select("chert_core")
	r = authority.request_place(1, "", _top_target(Vector3i(x, y, z)))
	id = r.get("id", -1)
	check(entities.get_entity(id).get("recipe", "") == "core_flakes", "a core has one recipe: chosen automatically")
	_hold_last("hammerstone")
	var flakes0 := authority.count_item(1, "chert_flake")
	for i in 3 + Workpieces.SKIP_N:   # the last ones leave the optional pressure flaking out
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": id})
	check(r.get("completed", false) and authority.count_item(1, "chert_flake") == flakes0 + 2, "3 strikes take 2 sharp flakes off the core")
	# Repair: a sharp tool can't be laid down; a worn one comes back at full, 10% worse.
	_clear_inv()
	var flake := Quality.make_stack("chert_flake")
	flake["q"] = 60.0
	Durability.init(flake)
	authority.give_stack(1, flake)
	_select("chert_flake")
	# A sharp flake can be laid down only to knap a spear point (M4.1 tool forms), never to re-edge.
	var sharp_choices := GameData.recipes_for_input("chert_flake").filter(func(rid: String): return GameData.recipe(rid)["kind"] != "repair")
	sharp_choices.sort()
	check(Crafting.refuse_lay(flake) == "" and sharp_choices == ["arrowhead", "burin", "spear_point"], "a sharp flake laid down offers a spear point, an arrowhead or a burin, not re-edging")
	authority.inventory(1)["hotbar"][Inventory.selected(authority.inventory(1))]["dur"] = 1
	r = authority.request_place(1, "", _top_target(Vector3i(x, y, z)))
	id = r.get("id", -1)
	authority.request_craft_choose(1, id, "reedge_flake")
	check(r.get("ok", false) and entities.get_entity(id).get("recipe", "") == "reedge_flake", "a worn flake can be re-edged")
	_hold_last("hammerstone")
	for i in 2:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": id})
	var fixed: Dictionary = r.get("output", {})
	check(r.get("completed", false) and _approx(float(fixed.get("q", 0)), 54.0) and int(fixed.get("dur", 0)) == Durability.max_of(fixed),
		"re-edged: quality 60 -> %.1f, durability back to full (%d)" % [float(fixed.get("q", 0)), int(fixed.get("dur", 0))])
	var stick := Quality.make_stack("digging_stick_basic")
	var wps := Crafting.make_workpiece(stick, Vector3.ZERO, "wood")
	check(Crafting.choose(wps, "repoint_basic_stick").contains("still sharp"), "re-pointing a stick that isn't worn is refused")
	# Skill is kept through death and saved.
	authority.players[1]["skills"]["carve"] = 123.0
	var d := authority.to_save()
	authority.players[1]["skills"]["carve"] = 0.0
	authority.from_save(d)
	check(_approx(Skills.xp(authority.players[1], "carve"), 123.0), "skills are saved with the player")
	var death_at: Vector3 = authority.players[1]["pos"]
	authority._die(1, "test")
	check(_approx(Skills.xp(authority.players[1], "carve"), 123.0), "skills are kept through death")
	for eid in entities.items_near(death_at, 2.0):
		entities.remove(eid)
	for rem in entities.near(death_at, 3.0, Remains.TYPE):   # what was carried lies in the remains (Remains)
		entities.remove(int(rem["id"]))
	authority.debug_refill(1)
	# Guide pages for the new rules.
	var axe_page := GuideBook.plain("recipe:hafted_stone_axe")
	check(axe_page.contains("1.  Carve a socket") and axe_page.contains("3.  Glue") and axe_page.contains("Optional") and axe_page.contains("4.  Bind"),
		"the hafted axe page lists its steps in order, with the optional glue step (M4 resin glue)")
	check(GuideBook.plain("item:chert_flake").contains("When it wears"), "the sharp flake page says how to re-edge it")
	for entry in ["flaws", "salvage", "repair", "skill"]:
		check(GuideBook.plain("entry:" + entry).length() > 200, "guide entry '%s' is written" % entry)
	authority.players[1] = player_before
	authority.inventory_changed.emit(1)


func _test_m2_gathering() -> void:
	print("-- M2 gathering: sticks, nettles, bark, raw timber")
	_clear_inv()
	var green := 0
	for e in entities.of_type("item"):
		if e["item"] == "stick" and e["state"]["parts"][0]["condition"] == "green":
			green += 1
	if green == 0:
		# Run alone, no step has felled a tree yet: fell one here (not one of
		# the first three, which the felling step uses, and not a birch,
		# which this step barks standing).
		var standing := entities.of_type("tree")
		for i in range(3, standing.size()):
			if standing[i]["species"] != "birch":
				_chop_until_felled(standing[i], [0])
				break
		_clear_boughs()
		_clear_inv()
		for e in entities.of_type("item"):
			if e["item"] == "stick" and e["state"]["parts"][0]["condition"] == "green":
				green += 1
	check(green > 0, "felled trees dropped green sticks from their crowns (%d piles)" % green)
	var lying: Dictionary = {}
	for e in entities.of_type("item"):
		if e["item"] == "stick" and e["state"]["parts"][0]["condition"] == "deadwood":
			lying = e
			break
	_stand(lying["pos"])
	var r := authority.request_interact(1, {"kind": "entity", "id": lying["id"]})
	check(r.get("action", "") == "pickup" and authority.count_item(1, "stick") >= 1, "a fallen stick is picked up with E")
	var plant: Dictionary = {}
	for pe in entities.of_type("plant"):
		if pe["species"] == "nettle" and PlantGrowth.ready(pe, clock.hours):
			plant = pe
			break
	_stand(plant["pos"])
	r = authority.request_interact(1, {"kind": "entity", "id": plant["id"]})
	# M4 foraging: the patch also gives nettle tops, and stays (picked) to regrow.
	check(authority.count_item(1, "nettle_stalks") == 4 and authority.count_item(1, "nettle_tops") == 2 and Gathering.plant_picked(entities.get_entity(plant["id"])),
		"E on a nettle patch gathers 4 stalks and 2 tops; the patch stays, picked")
	var stalks = Inventory.get_slot(authority.inventory(1), _addr_of("nettle_stalks"))
	check(stalks != null and stalks["state"]["parts"][0]["condition"] == "fresh", "gathered stalks are fresh")
	# Bark from a standing birch with a flake.
	var birch: Dictionary = {}
	var other: Dictionary = {}
	var oak: Dictionary = {}
	for t in entities.of_type("tree"):
		if birch.is_empty() and t["species"] == "birch":
			birch = t
		if other.is_empty() and not Gathering.strips(t) and not Resin.scrapes(t):
			other = t
		if oak.is_empty() and t["species"] == "oak":
			oak = t
	_stand((other["pos"] as Vector3) + Vector3(1.0, 0, 0))
	_hold_last("chert_flake")
	tick(5000)
	check(not authority.request_swing(1, {"kind": "entity", "id": other["id"]}).get("ok", true), "%s bark isn't usable" % str(other["species"]))
	# Oak bark peels for tanning (question 3534 (b), SoakingJars).
	_stand((oak["pos"] as Vector3) + Vector3(1.0, 0, 0))
	var oak_swings := SoakingJars.bark_swings(3, authority.clock.hours)   # twice out of season (question 3903 (b))
	for i in oak_swings:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": oak["id"]})
	check(r.get("completed", false) and authority.count_item(1, "oak_bark") == 1, "%d flake swings peel a slab of oak bark" % oak_swings)
	_stand((birch["pos"] as Vector3) + Vector3(1.0, 0, 0))
	for i in 3:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": birch["id"]})
	check(r.get("completed", false) and authority.count_item(1, "birch_bark") == 1, "3 flake swings peel a sheet of birch bark")
	check(Gathering.bark_left(birch) == Gathering.BARK_ON_TREE - 1, "the tree has less bark left")
	# Raw timber (item ID "billet") from a felled log.
	var lg: Dictionary = entities.of_type("log")[0]
	var len0: float = lg["length"]
	_stand(TreeLogic.log_aabb(lg).get_center() + Vector3(0, 0, 0.8))
	_hold_last("stone_hand_axe")
	var need := Gathering.buck_needed(lg)
	var cut_said: Array[String] = []
	var cut_listen := func(_p: int, t: String): cut_said.append(t)
	authority.feedback.connect(cut_listen)
	for i in need:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": lg["id"]})
	authority.feedback.disconnect(cut_listen)
	check(r.get("completed", false) and authority.count_item(1, "billet") == Gathering.buck_pieces(lg), "%d axe swings cut raw timber off the log (%d pieces)" % [need, Gathering.buck_pieces(lg)])
	check(_approx(float(lg["length"]), len0 - 0.5, 0.01), "the log is 0.5 m shorter")
	var bil = Inventory.get_slot(authority.inventory(1), _addr_of("billet"))
	check(bil != null and bil["state"]["parts"][0]["material"] == lg["species"], "the raw timber is the log's species")
	# Raw timber replaced the billet: the player reads "raw timber", never "billet" (the item ID stays "billet").
	var cut_msg: String = cut_said[-1] if cut_said.size() > 0 else "nothing"
	check(ItemDefs.item_name("billet") == "Raw timber" and cut_msg.contains("raw timber") and not cut_msg.to_lower().contains("billet"),
		"the item is called Raw timber, and cutting it says so (\"%s\")" % cut_msg)
	var help_text: String = (load("res://scripts/ui/hud.gd") as GDScript).get_script_constant_map().get("HELP", "")
	check(help_text.contains("raw timber") and not help_text.to_lower().contains("billet"), "the F1 help says raw timber, not billet")
	var billet_pages := []
	for p in GuideBook.all_pages():
		if GuideBook.title(p).to_lower().contains("billet") or GuideBook.plain(p).to_lower().contains("billet"):
			billet_pages.append(p)
	check(billet_pages.is_empty() and GuideBook.title("item:billet") == "Raw timber",
		"no field guide page says billet %s; the item page is titled %s" % [str(billet_pages), GuideBook.title("item:billet")])


## The debug menu's time skips (F6 -> Time, and T): forward only, through
## the authority, and "next 06:00" style targets.
func _test_guide() -> void:
	print("-- field guide (guide.json + generated pages)")
	var pages := GuideBook.all_pages()
	var missing := []
	for rid in GameData.recipes():
		if not GuideBook.exists("recipe:" + rid):
			missing.append(rid)
	for iid in GameData.items():
		if not GuideBook.exists("item:" + iid):
			missing.append(iid)
	check(missing.is_empty(), "every recipe and every item has a guide page %s" % str(missing))
	var no_source := []
	for iid in GameData.items():
		if GameData.recipes_making(iid).is_empty() and GameData.source(iid) == "":
			no_source.append(iid)
	check(no_source.is_empty(), "every item says where it comes from (a recipe or a source line) %s" % str(no_source))
	var re := RegEx.new()
	re.compile("\\[url=([^\\]]+)\\]")
	var broken := []
	var empty := []
	var raw := []
	for p in pages:
		var t := GuideBook.text(p)
		if GuideBook.plain(p).strip_edges() == "":
			empty.append(p)
		if t.contains("{"):
			raw.append(p)
		for m in re.search_all(t):
			if not GuideBook.exists(m.get_string(1)):
				broken.append("%s -> %s" % [p, m.get_string(1)])
	check(broken.is_empty(), "every link in the guide (%d pages) opens a page %s" % [pages.size(), str(broken)])
	check(empty.is_empty(), "no guide page is empty %s" % str(empty))
	check(raw.is_empty(), "no guide page shows an unexpanded {token} %s" % str(raw))
	for id in ["first_day", "workpieces", "quality", "curing", "climate", "temperature", "food", "water", "death"]:
		check(GuideBook.exists("entry:" + id), "the guide has a page on %s" % id)
	# Shelter was the last planned page; M5 built it (the guide update rewrote it).
	check(not GuideBook.planned("entry:first_day") and not GuideBook.planned("entry:fire") and not GuideBook.planned("entry:shelter"),
		"built systems read as built (M4 fire and M5 shelter included)")
	check(not GuideBook.plain("entry:shelter").begins_with("Not in the game yet") and not GuideBook.plain("entry:fire").begins_with("Not in the game yet"),
		"built pages don't open with the 'not in the game yet' banner")
	check(GuideBook.search("wet").has("entry:temperature"), "searching 'wet' finds the temperature page")
	var b := Survival.cfg("body")
	check(GuideBook.plain("entry:temperature").contains("below %.0f °C" % float(b["fatal_below"])), "the body temperature page takes its death threshold from survival.json")
	check(GuideBook.plain("entry:water").contains("+%d" % int(Survival.cfg("hydration")["sip_amount"])), "the water page takes the sip size from survival.json")
	var foods_ok := true
	var food_pages := 0
	for iid in GameData.items():
		if Survival.is_food(iid):
			food_pages += 1
			foods_ok = foods_ok and GuideBook.plain("item:" + iid).contains("%d kcal" % int(Survival.food_of(iid)["kcal"])) \
				and GuideBook.plain("entry:food").contains(GuideBook.title("item:" + iid))
	check(food_pages > 0 and foods_ok, "every food (%d) has a page with its kcal and is listed on the food page" % food_pages)
	check(GuideBook.purpose("fish_cooked").contains("eat"), "the HUD tells you held food is eaten with right-click")
	var stages := GuideBook.auto("stages")
	var ok_stages := true
	for sid in ["improvised", "basic", "refined"]:
		ok_stages = ok_stages and stages.contains(str(int(GameData.stage_ceiling(sid))))
	check(ok_stages, "the guide's stage ceilings come from the data")
	var pat_rid := ""
	for rid in GameData.recipes():
		if GameData.recipe(rid)["kind"] == "pattern":
			pat_rid = rid
			break
	check(pat_rid != "" and not (GuideBook.pattern("recipe:" + pat_rid)["pattern"] as Array).is_empty(),
		"pattern recipes have a pattern preview (%s)" % pat_rid)
	check(GuideBook.plain("recipe:" + pat_rid).contains("Start with"), "a recipe page says what to start with")
	check(GuideBook.purpose("hammerstone") != "" and GuideBook.purpose("stick") != "", "the HUD has a purpose line for held items")
	check(GuideBook.purpose("").contains("scoop"), "the HUD tells empty hands what they can do")


func _test_units() -> void:
	print("-- display units (metric / US)")
	var was := Units.imperial()
	Units.set_imperial(false, false)
	check(Units.temp(37.0, 1) == "37.0 °C" and Units.mass(6.5) == "6.5 kg" and Units.length(1.3) == "1.3 m" and Units.small(24.0) == "24 cm",
		"metric: %s, %s, %s, %s" % [Units.temp(37.0, 1), Units.mass(6.5), Units.length(1.3), Units.small(24.0)])
	var body_page := GuideBook.plain("entry:temperature")
	check(body_page.contains("37 °C") and not body_page.contains("{c:"), "guide text tokens become metric numbers")
	Units.set_imperial(true, false)
	check(Units.temp(37.0, 1) == "98.6 °F" and Units.temp(0.0) == "32 °F", "US: 37.0 °C reads %s, 0 °C reads %s" % [Units.temp(37.0, 1), Units.temp(0.0)])
	check(Units.temp_diff(10.0, 0, true) == "+18 °F", "US: a +10 °C difference reads %s" % Units.temp_diff(10.0, 0, true))
	check(Units.mass(10.0) == "22.0 lb" and Units.length(1.0, 0) == "3 ft" and Units.small(2.54) == "1 in",
		"US: %s, %s, %s" % [Units.mass(10.0), Units.length(1.0, 0), Units.small(2.54)])
	body_page = GuideBook.plain("entry:temperature")
	check(body_page.contains("98.6 °F") and body_page.contains("96.8 °F") and not body_page.contains("°C"), "guide body page shows only °F in US units")
	var all_c := []
	for p in GuideBook.all_pages():
		if GuideBook.plain(p).contains("°C") or GuideBook.plain(p).contains(" kg"):
			all_c.append(p)
	check(all_c.is_empty(), "no guide page shows °C or kg in US units %s" % str(all_c))
	Units.set_imperial(was, false)


## Getting hurt (asked for by Kyle, 2026-12-20): a hit flashes and flinches,
## slow harm and healing don't, low health beats.
func _test_hurt_effects() -> void:
	print("-- hurt effects: hit flash, flinch, low-health heartbeat")
	var c := HurtEffects.cfg()
	var fx := HurtEffects.new()
	var hits: Array = []
	var beats: Array = []
	fx.hurt.connect(func(lost): hits.append(lost))
	fx.heartbeat.connect(func(share): beats.append(share))
	fx.step(100.0, false, 0.016)
	check(hits.is_empty() and not fx.visible, "the first health seen is no hit")
	var h := 100.0
	for i in 600:   # ten seconds of slow harm, 0.3 health a second (hunger, bad water)
		h -= 0.3 * 0.016
		fx.step(h, false, 0.016)
	check(hits.is_empty() and fx.flash == 0.0, "slow harm under leak_per_s never flashes (%d hits)" % hits.size())
	fx.step(h - 12.0, false, 0.016)
	check(hits.size() == 1 and absf(float(hits[0]) - 12.0) < 0.1, "a 12 health bite is one hit of 12 (%s)" % str(hits))
	check(fx.visible and fx.flash >= HurtEffects.flash_for(12.0) - 0.05, "a hit flashes the screen rim (%.2f)" % fx.flash)
	check(HurtEffects.flash_for(40.0) > HurtEffects.flash_for(5.0) and HurtEffects.flash_for(1000.0) == 1.0, "a bigger hit flashes harder, up to full")
	check(HurtEffects.kick_deg(12.0) > 0.0 and HurtEffects.kick_deg(1000.0) == float(c["kick_max_deg"]), "the flinch grows with the hit, up to kick_max_deg")
	for i in int(float(c["fade_s"]) / 0.016) + 2:
		fx.step(h - 12.0, false, 0.016)
	check(fx.flash == 0.0 and not fx.visible, "the flash fades within fade_s")
	fx.step(100.0, false, 0.016)
	check(hits.size() == 1, "healing is no hit")
	fx.step(60.0, true, 0.016)
	check(hits.size() == 1 and fx.flash == 0.0, "harm while asleep shows no hit")
	fx.step(80.0, false, 0.016)
	fx.reset()
	fx.step(50.0, false, 0.016)
	check(hits.size() == 1, "after reset (load, respawn) a lower health is no hit")
	# Burns come as steps each game minute: each one is a hit.
	fx.step(40.0, false, 0.016)
	check(hits.size() == 2, "a burn step of 10 is a hit")
	check(HurtEffects.low_share(float(c["low_health"]) + 1.0) == 0.0 and HurtEffects.low_share(0.0) == 1.0, "low health share runs 0..1 below low_health")
	check(HurtEffects.beat_s(1.0) < HurtEffects.beat_s(float(c["low_health"]) - 1.0), "the heartbeat quickens as health falls")
	var lowh := float(c["low_health"]) * 0.4
	fx.reset()
	fx.step(lowh, false, 0.016)
	var t := 0.0
	while t < HurtEffects.beat_s(lowh) + 0.1:
		fx.step(lowh, false, 0.016)
		t += 0.016
	check(beats.size() >= 1 and fx.low > 0.0 and fx.visible, "low health beats and keeps a red rim (%d beats, %.2f)" % [beats.size(), fx.low])
	fx.step(100.0, false, 0.016)
	check(fx.low == 0.0, "healthy again: no low-health rim")
	fx.free()
	# Knockback (Kyle): thrown away from what hurt you, harder for a bigger hit.
	var away := Knockback.push_for(Vector3(10, 5, 0), Vector3(8, 5, 0), 12.0)
	check(away.x > 0.0 and absf(away.z) < 0.001 and is_equal_approx(away.y, float(c["push_up"])), "a bite from the west throws you east, with a hop (%s)" % str(away))
	var big := Knockback.push_for(Vector3(10, 5, 0), Vector3(8, 5, 0), 1000.0)
	check(Vector2(big.x, big.z).length() == float(c["push_max"]) and Vector2(away.x, away.z).length() < float(c["push_max"]), "a bigger hit throws harder, up to push_max")
	check(Knockback.push_for(Vector3(10, 5, 0), Vector3(10, 8, 0), 30.0) == Vector3.ZERO, "harm from straight above (a cave-in) doesn't throw you")
	var pv := authority.vitals(1)
	var keep_h := Survival.health(pv)
	pv["health"] = 100.0
	var ppos: Vector3 = authority.players[1]["pos"]
	var wolf := {"species": "wolf", "pos": ppos + Vector3(0, 0, 1.5)}
	var pushes: Array = []
	var on_push := func(pid: int, push: Vector3) -> void:
		if pid == 1:
			pushes.append(push)
	authority.player_pushed.connect(on_push)
	Animals.bite(authority, 1, wolf)
	authority.player_pushed.disconnect(on_push)
	check(pushes.size() == 1 and (pushes[0] as Vector3).z < -0.5, "a wolf biting from the south throws you north, away from it (%s)" % str(pushes))
	pv["health"] = keep_h


func _test_hud() -> void:
	print("-- HUD: status badges, faded meters, help pages, stacked messages")
	var was := Units.imperial()
	Units.set_imperial(false, false)
	var v := Survival.new_vitals()
	var need := Survival.comfort_c(v)
	check(HUD.load_text(12.44, 1.0, true, 30.0) == "Load 12.4 kg / 30 kg  (light)", "the load bar's label shows the exact weight and the heaviest load (Q2)")
	Units.set_imperial(true, false)
	check(HUD.load_text(10.0, 0.8, false, 30.0).begins_with("Load 22.0 lb / 66 lb") and HUD.load_text(10.0, 0.8, false, 30.0).contains("no sprint"),
		"the load label follows the units setting (%s)" % HUD.load_text(10.0, 0.8, false, 30.0))
	Units.set_imperial(false, false)
	var cold := HudStatus.badges(v, need - 5.0, {})
	check(cold.size() == 1 and str(cold[0][0]) == "Losing heat" and str(cold[0][2]).contains(Units.temp(need, 0)),
		"felt air below what you need shows a Losing heat badge with the needed temperature (%s)" % str(cold))
	var by_fire := HudStatus.badges(v, need + 5.0, {"fire": 8.0}, 0.8, false)
	var texts := []
	for b in by_fire:
		texts.append(str(b[0]))
	check(texts.has("Fire +8 °C") and texts.has("Heavy load") and not texts.has("Losing heat"),
		"a fire's warmth and a heavy load show as badges (%s)" % str(texts))
	Units.set_imperial(true, false)
	var us := HudStatus.badges(v, need + 5.0, {"fire": 10.0})
	check(str(us[0][0]) == "Fire +18 °F", "badges follow the units setting (%s)" % str(us[0][0]))
	Units.set_imperial(false, false)
	var low := v.duplicate(true)
	low["groups"]["fat"] = 0.0
	var low_texts := []
	for b in HudStatus.badges(low, need + 1.0, {}):
		low_texts.append(str(b[0]))
	check(low_texts.has("Low fat"), "a low nutrient group shows a badge (%s)" % str(low_texts))
	check(HudStatus.badges(v, need + 1.0, {}).is_empty(), "nothing acting on you: no badges")
	var hud := HUD.new()
	get_root().add_child(hud)
	hud.set_vitals(v, need + 1.0, need + 1.0, {})
	check(hud.vital_faded("Water") and hud.vital_faded("Health"), "meters at their normal stage fade back")
	var thirsty := v.duplicate(true)
	thirsty["water"] = 5.0
	hud.set_vitals(thirsty, need + 1.0, need + 1.0, {})
	check(not hud.vital_faded("Water") and hud.vital_faded("Health"), "a meter that reaches a stage lights up; the others stay faded")
	hud.set_status(cold)
	check(hud.status_count() == 1, "the HUD shows the badges it is given")
	var pages := HUD.help_pages()
	var all_text := ""
	for pg in pages:
		all_text += str(pg[1])
	check(pages.size() >= 4 and all_text.contains("tinder bundle") and all_text.contains("Inventory"),
		"the F1 help splits into %d pages and keeps every topic" % pages.size())
	for i in pages.size():
		hud.toggle_help()
	check(hud.help_page() == pages.size() - 1, "F1 steps through the pages")
	hud.toggle_help()
	check(hud.help_page() == -1, "F1 after the last page closes the help")
	var before := hud.message_count()
	hud.message("Too heavy to lift.")
	hud.message("Too heavy to lift.")
	hud.message("Too heavy to lift.")
	check(hud.message_count() == before + 1, "the same message three times stacks into one line")
	check(GameClock.daylight_at(12.5) > 0.95 and GameClock.daylight_at(2.0) == 0.0, "the day bar's daylight is bright at noon and dark at night")
	hud.queue_free()
	Units.set_imperial(was, false)


func _test_player_model() -> void:
	print("-- player model: body, joints, worn bags and belt")
	var bare := PlayerModel.build({})
	var joints := ["hips", "hips/torso", "hips/torso/neck", "hips/torso/shoulder_l/elbow_l", "hips/torso/shoulder_r/elbow_r",
		"hips/hip_l/knee_l", "hips/hip_r/knee_r"]
	var missing := []
	for j in joints:
		if not bare.has_node(j):
			missing.append(j)
	check(missing.is_empty(), "the body has every joint pivot (missing %s)" % str(missing))
	var box := PeopleRig.bounds(bare)   # the bodies are skinned (PeopleRig)
	var lo := box.position.y
	var hi := box.end.y
	check(absf(lo) < 0.02 and absf(hi - PlayerModel.HEIGHT) < 0.06, "the body stands on its feet and is about %s tall (%.2f..%.2f)" % [Units.length(PlayerModel.HEIGHT), lo, hi])
	var dressed := PlayerModel.build({"back": "bark_basket", "belt": "belt"})
	check(dressed.has_node("hips/torso/back_item") and dressed.has_node("hips/belt") and not bare.has_node("hips/torso/back_item"),
		"a worn basket and belt show on the body; the bare body has neither")
	var furred := PlayerModel.build({"jacket": "fur_cloak", "shoes": "foot_wraps", "gloves": "fur_mitts"})
	check(PeopleRig.worn_layer(furred, "cloak_fur") != null and PeopleRig.worn_layer(furred, "wraps_fur") != null and PeopleRig.worn_layer(furred, "mitts") != null,
		"the fur cloak, foot wraps and mitts show on the body")
	furred.free()
	var no_layer := []
	for k in ["surface.skin", "surface.hair", "surface.hide", "surface.rough_fibre"]:
		if BlockTextures.entity_layer(k) < 0:
			no_layer.append(k)
	check(no_layer.is_empty(), "the body's skin, hair, hide and rough fibre surfaces are in the texture array (missing %s)" % str(no_layer))
	var worn_items := []
	for id in GameData.items():
		if str(GameData.item(id).get("wear", "")) == "back" and not PlayerModel.has_model(id):
			worn_items.append(id)
	check(worn_items.is_empty(), "every item worn on the back has a model on the body (missing %s)" % str(worn_items))
	bare.free()
	dressed.free()


## Every mesh under a node.
func _meshes(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_meshes(c))
	return out


## A node's transform relative to the model root (works outside the tree).
func _model_xform(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D and p.get_parent() != null:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _test_wear_slots() -> void:
	print("-- wear slots: starting clothes, putting clothing on and off, death")
	var inv := Inventory.create()
	var worn := Inventory.worn_ids(inv)
	check(worn.get("shirt", "") == "rough_fibre_tunic" and worn.get("pants", "") == "rough_fibre_leggings" and worn.get("shoes", "") == "rough_fibre_wraps",
		"a new player wears the rough fibre starting clothes (%s)" % str(worn))
	var low := true
	for st in Inventory.worn_stacks(inv):
		if float(st["q"]) > 5.0 or float(st["q"]) < 0.0:
			low = false
	check(low and Quality.tier(5.0) == "Poor", "the starting clothes are of the lowest quality (5, Poor)")
	check(Inventory.count_item(inv, "rough_fibre_tunic") == 0 and Inventory.take_item(inv, "rough_fibre_tunic", 1).is_empty(),
		"worn clothing is never counted or taken for crafting")
	check(Inventory.weight(inv) > 0.9, "worn clothing counts toward the load (%s)" % Units.mass(Inventory.weight(inv)))
	var shirt := "worn:%d" % Inventory.WORN_SLOTS.find("shirt")
	var pants := "worn:%d" % Inventory.WORN_SLOTS.find("pants")
	check(Inventory.move(inv, shirt, pants) != "", "a tunic can't be worn as pants")
	check(Inventory.quick_move(inv, shirt) == "" and Inventory.worn_ids(inv).get("shirt", "") == "" and Inventory.count_item(inv, "rough_fibre_tunic") == 1,
		"shift-click takes the tunic off into what you carry")
	var where := ""
	for pair in Inventory.stacks(inv):
		if pair[1]["item"] == "rough_fibre_tunic":
			where = pair[0]
	check(Inventory.quick_move(inv, where) == "" and Inventory.worn_ids(inv).get("shirt", "") == "rough_fibre_tunic",
		"shift-click on carried clothing puts it back on")
	inv["hotbar"][0] = Quality.make_stack("stick")
	check(Inventory.move(inv, "hotbar:0", "worn:0") != "", "a stick can't be worn")
	check(Inventory.worn_addr("rough_fibre_wraps") == "worn:%d" % Inventory.WORN_SLOTS.find("shoes") and Inventory.worn_addr("stick") == "",
		"each piece of clothing has its slot")
	var same := true
	for sl in Inventory.WORN_SLOTS:
		same = same and GameData.WEAR_SLOTS.has(sl)
	check(same and GameData.WEAR_SLOTS.size() == Inventory.WORN_SLOTS.size() + 1, "the worn area has every wear slot (and back)")
	var vv := Survival.new_vitals()
	vv["wet"] = 0.0
	var inv2 := Inventory.create()
	var base_need := Survival.comfort_c(vv, Inventory.worn_stacks(inv2))
	check(_approx(base_need, Survival.comfort_c(vv)), "with no clothes given, the comfort temperature assumes the starting clothes")
	var naked := Survival.comfort_c(vv, [])
	check(naked > base_need and naked - base_need <= 1.5, "the starting clothes give a very small amount of warmth (%s)" % Units.temp_diff(naked - base_need, 1))
	inv2["worn"][Inventory.WORN_SLOTS.find("jacket")] = {"item": "fur_cloak", "count": 1, "q": 60.0}
	check(Survival.comfort_c(vv, Inventory.worn_stacks(inv2)) < base_need - 3.0, "a worn fur cloak lowers the warmth you need")
	var body := PlayerModel.build(Inventory.worn_ids(Inventory.create()))
	check(PeopleRig.worn_layer(body, "tunic_fibre") != null and PeopleRig.worn_layer(body, "leggings_fibre") != null and PeopleRig.worn_layer(body, "wraps_fibre") != null,
		"the starting clothes are drawn on the body")
	body.free()
	var ev := EquipmentView.new()
	var made := []
	ev.build(func(addr: String, hint: String) -> ItemSlot:
		made.append(addr)
		return ItemSlot.new().setup(addr, true, hint))
	ev.refresh(Inventory.create(), "male", EquipmentView.totals_text(vv, Inventory.worn_stacks(Inventory.create())))
	check(made.size() == Inventory.WORN_SLOTS.size() + 3 and ev.model() != null, "the equipment view lays out every wear slot and belt loop and shows the body")
	check(ev.belt_slots_shown() == 0, "with no belt on, no belt loops show")
	check(ev.totals().contains("Mobility") and ev.totals().contains("warmth"), "the equipment view shows the clothing totals (%s)" % ev.totals().replace("\n", " / "))
	ev.refresh(Inventory.create(), "female")
	check(ev.model() != null and str(ev.model().get_meta("body", "")) == "female", "the female body is drawn when it is the player's (chosen on the character creator)")
	ev.free()
	# The female body (Block, Q62): loincloth, bra and long hair, a little shorter.
	var fem := PlayerModel.build({}, Callable(), "female")
	var fhi := PeopleRig.bounds(fem).end.y
	var fhair := PeopleRig.worn_layer(fem, "hair")
	check(PeopleRig.worn_layer(fem, "bra") != null and fhair != null and fhair.mesh == PeopleRig.layer("female", "hair_long")["mesh"] and fhi < PlayerModel.HEIGHT - 0.05 and fhi > 1.55,
		"the female body wears a bra, has long hair and is about %s tall" % Units.length(fhi))
	check(fem.has_node("hips/torso/shoulder_l/elbow_l") and fem.has_node("hips/hip_r/knee_r"), "the female body has the same joints")
	fem.free()
	# Clothing condition and mobility (Block, Q57).
	var cloak := Quality.make_stack("fur_cloak")
	check(cloak.has("dur") and Clothing.mobility([cloak]) < 1.0 and Clothing.mobility(Inventory.worn_stacks(Inventory.create())) == 1.0,
		"a fur cloak has a condition and slows you a little; the starting clothes don't")
	var thin := cloak.duplicate(true)
	thin["dur"] = maxi(1, int(Durability.max_of(thin) / 5))
	check(Clothing.warmth(thin, 0.0) < Clothing.warmth(cloak, 0.0), "worn-thin clothing keeps less warmth")
	var lines := Clothing.describe(cloak, 0.0)
	check(lines.size() >= 2 and " ".join(lines).contains("Mobility"), "clothing details show its warmth and mobility")


## The death screen (Kyle, 2026-12-20): how long that life lasted, what
## killed you, where your things lie, advice for next time.
func _test_death_screen() -> void:
	print("-- death screen: cause, time lived, where your things lie")
	var saved_p: Dictionary = authority.players[1].duplicate(true)
	var saved_h := clock.hours
	authority.players[1]["inv"] = Inventory.create()
	authority.players[1].erase("life_start_h")
	authority.players[1]["deaths"] = 0
	clock.hours = GameClock.START_HOUR + 24.0 * 2.0 + 5.5
	PlayerSurvival.die(authority, 1, "hypothermia")
	var p: Dictionary = authority.players[1]
	check(absf(float(p["last_life_h"]) - 53.5) < 0.01 and float(p["life_start_h"]) == clock.hours,
		"a death records how long that life lasted, from the start of the game (%s h)" % str(p.get("last_life_h")))
	clock.hours += 3.0
	PlayerSurvival.die(authority, 1, "thirst")
	check(absf(float(p["last_life_h"]) - 3.0) < 0.01, "the next life counts from the last respawn (%s h)" % str(p.get("last_life_h")))
	check(DeathScreen.lived_text(53.5) == "You lasted 2 days and 5 hours." and DeathScreen.lived_text(0.4) == "You lasted less than an hour."
		and DeathScreen.lived_text(24.2) == "You lasted 1 day.", "the time lived reads in days and hours (%s)" % DeathScreen.lived_text(53.5))
	var was := Units.imperial()
	Units.set_imperial(false, false)
	var where := DeathScreen.where_text(Vector3(100, 5, -100), Vector3(0, 5, 0))
	check(where == "about 140 m to the north-east of where you wake", "where your things lie is a distance and a direction from where you wake (%s)" % where)
	check(DeathScreen.where_text(Vector3(3, 5, 2), Vector3.ZERO) == "right by where you wake", "a death beside the spawn says so")
	var t := DeathScreen.texts({"cause": "burns", "at": Vector3(0, 5, 300), "spawn": Vector3.ZERO, "lived_h": 30.0, "deaths": 3})
	check(t["title"] == "You died" and t["cause"] == "Of burns (you stood in a fire)." and str(t["body"]).contains("to the south")
		and str(t["body"]).contains("1 day and 6 hours") and str(t["body"]).contains("Deaths in this world: 3") and str(t["tip"]).contains("fire"),
		"the death screen names the cause, time lived, where your things are, the death count and a tip (%s)" % str(t))
	var unknown := DeathScreen.texts({"cause": "test", "at": Vector3.ZERO, "lived_h": -1.0, "deaths": 1})
	check(not str(unknown["body"]).contains("lasted") and unknown["tip"] == "", "an unknown time lived or cause leaves those lines out")
	Units.set_imperial(was, false)
	for cause in ["hypothermia", "thirst", "starvation", "illness", "drowning", "burns"]:
		check(DeathScreen.TIPS.has(cause) and not PlayerSurvival.cause_text(cause).is_empty(), "every cause of death has its words and a tip: %s" % cause)
	var ds := DeathScreen.new()
	ds.open({"cause": "drowning", "at": Vector3.ZERO, "spawn": Vector3.ZERO, "lived_h": 2.0, "deaths": 1, "can_load": false})
	check(ds.visible and ds._cause.text == "Of drowning." and not ds._load_btn.visible, "the screen opens with its words, and no Load button without a save")
	ds.free()
	clock.hours = saved_h
	authority.players[1] = saved_p


func _test_wear_death() -> void:
	print("-- wear slots: death, wear and spilling, body choice")
	# Death (Block, Q60): worn clothes never drop; you respawn wearing them.
	var saved_p: Dictionary = authority.players[1].duplicate(true)
	authority.players[1]["inv"] = Inventory.create()
	authority.players[1]["inv"]["worn"][Inventory.WORN_SLOTS.find("jacket")] = Quality.make_stack("fur_cloak")
	var before: int = authority.entities.entities.size()
	PlayerSurvival.die(authority, 1, "test")
	var after_worn := Inventory.worn_ids(authority.inventory(1))
	check(after_worn.get("shirt", "") == "rough_fibre_tunic" and after_worn.get("jacket", "") == "fur_cloak", "after death you still wear your clothes, the fur cloak too")
	check(authority.entities.entities.size() == before, "worn clothes aren't dropped where you died")
	# Clothing wears with time worn, faster when working; at 0 it falls apart.
	var inv := authority.inventory(1)
	var ji := Inventory.WORN_SLOTS.find("jacket")
	var full := int(inv["worn"][ji]["dur"])
	GearWear.step(authority, 1, 10.0, 0.0)
	var idle := full - int(inv["worn"][ji]["dur"])
	GearWear.step(authority, 1, 10.0, 1.0)
	var busy := full - idle - int(inv["worn"][ji]["dur"])
	check(idle >= 9 and busy > idle, "a worn cloak wears with time, faster while you work (%d vs %d hours)" % [busy, idle])
	inv["worn"][ji]["dur"] = 1
	GearWear.step(authority, 1, 2.0, 0.0)
	check(inv["worn"][ji] == null, "worn-out clothing falls apart")
	check(inv["worn"][Inventory.WORN_SLOTS.find("shirt")] != null and not inv["worn"][Inventory.WORN_SLOTS.find("shirt")].has("dur"),
		"the starting clothes never wear out")
	# A worn basket wears too, and spills when it breaks (Block, Q44).
	var basket := Quality.make_stack("grass_basket")
	basket["contents"] = []
	basket["contents"].resize(int(GameData.item("grass_basket")["container"]["slots"]))
	basket["contents"][0] = Quality.make_stack("stick")
	inv["back"][0] = basket
	var grass_life := Durability.max_of(basket)
	check(grass_life < Durability.max_of(Quality.make_stack("bark_basket")) and Durability.max_of(Quality.make_stack("bark_basket")) < Durability.max_of(Quality.make_stack("pack_frame")),
		"a grass basket wears out before a bark basket, and that before a pack frame")
	var n0: int = authority.entities.entities.size()
	basket["dur"] = 1
	GearWear.step(authority, 1, 2.0, 0.0)
	check(inv["back"][0] == null and authority.entities.entities.size() == n0 + 1, "a worn-out basket breaks and spills what was in it")
	_test_belt(inv)
	_test_surroundings()
	# The body choice is the player's own and goes through the authority.
	authority.request_set_body(1, "female")
	check(authority.body_of(1) == "female" and authority.request_set_body(1, "elf").get("ok", false) == false, "you can pick the female body; unknown bodies are refused")
	for k in saved_p:
		authority.players[1][k] = saved_p[k]
	authority.inventory_changed.emit(1)
	PlayerSurvival.update_time_scale(authority)


## Belt hang points and quick-draw (Block, Q41-42), HUD size (Q43).
func _test_belt(inv: Dictionary) -> void:
	print("-- belt: hang points, quick-draw, death; HUD size")
	check(Belt.hang_count("cord_belt") == 2 and Belt.hang_count("leather_belt") == 3, "a cord belt has two loops, a leather belt three")
	var bi := Inventory.WORN_SLOTS.find("belt")
	inv["worn"][bi] = null
	check(not Inventory.valid_address(inv, "belt:0") and Belt.quick_draw(inv) != "", "with no belt on there are no loops to hang on or draw from")
	inv["worn"][bi] = Quality.make_stack("cord_belt")
	check(Inventory.valid_address(inv, "belt:1") and not Inventory.valid_address(inv, "belt:2"), "a worn cord belt gives two loops (belt:0, belt:1)")
	var stick := Quality.make_stack("stick")
	check(Inventory.refuse(inv, "belt:0", stick) != "", "only tools hang on a belt (a stick is refused)")
	var spade := Quality.make_stack("wooden_spade")
	check(Inventory.refuse(inv, "belt:0", spade) != "", "a tool too heavy for the belt is refused")
	var sel := Inventory.selected(inv)
	var saved_hand = inv["hotbar"][sel]
	inv["hotbar"][sel] = Quality.make_stack("stone_knife")
	var w0 := Inventory.weight(inv)
	check(Inventory.move(inv, "hotbar:%d" % sel, "belt:0") == "" and Inventory.get_slot(inv, "belt:0")["item"] == "stone_knife", "a knife moves onto a belt loop")
	check(_approx(Inventory.weight(inv), w0), "a hung tool still counts in what you carry")
	Belt.hangs(inv)[1] = Quality.make_stack("hammerstone")
	check(Belt.quick_draw(inv) == "" and inv["hotbar"][sel]["item"] == "stone_knife", "X draws the knife into your empty hand")
	check(Belt.quick_draw(inv) == "" and inv["hotbar"][sel]["item"] == "hammerstone" and Belt.hung_ids(inv).has("stone_knife"),
		"X again hangs the knife back and draws the hammerstone")
	inv["hotbar"][sel] = stick
	check(Belt.quick_draw(inv) != "" and inv["hotbar"][sel] == stick, "a draw with a non-tool in hand is refused and changes nothing")
	inv["hotbar"][sel] = null
	var body := PlayerModel.build({"belt": "leather_belt", "hangs": ["stone_knife", "", "hammerstone"]})
	check(body.has_node("hips/hang_0/tool") and body.has_node("hips/hang_2/tool") and body.has_node("hips/hang_1") and not body.has_node("hips/hang_1/tool"),
		"hung tools show on the body at their loops")
	body.free()
	# Death: hung tools drop; the belt stays on.
	var saved_p: Dictionary = authority.players[1].duplicate(true)
	var n0: int = authority.entities.entities.size()
	var hung := 0
	for x in Belt.hangs(inv):
		if x != null:
			hung += 1
	authority.players[1]["inv"] = inv
	PlayerSurvival.die(authority, 1, "test")
	var after := authority.inventory(1)
	check(Inventory.worn_ids(after).get("belt", "") == "cord_belt" and Belt.hung_ids(after).count("") == 2 and authority.entities.entities.size() >= n0 + hung,
		"after death the belt stays on and its tools lie where you fell")
	for k in saved_p:
		authority.players[1][k] = saved_p[k]
	inv = authority.inventory(1)
	inv["hotbar"][sel] = saved_hand
	# The request goes through the authority.
	inv["worn"][bi] = Quality.make_stack("leather_belt")
	Belt.hangs(inv)[0] = Quality.make_stack("tongs")
	var held_before = inv["hotbar"][sel]
	inv["hotbar"][sel] = null
	check(authority.request_quick_draw(1).get("ok", false) and inv["hotbar"][sel] != null and inv["hotbar"][sel]["item"] == "tongs", "request_quick_draw draws through the authority")
	inv["hotbar"][sel] = held_before
	inv["worn"][bi] = null
	# HUD size (a player setting; tests never persist it).
	var was := UiScale.value()
	UiScale.set_value(1.3, false)
	UiScale.apply(get_root())
	check(_approx(get_root().content_scale_factor, 1.3) and UiScale.setting_name() == "130%", "the HUD size setting scales the interface (130%)")
	check(_approx(UiScale.next_step(), 1.5), "the HUD size button steps to the next size")
	UiScale.set_value(was, false)
	UiScale.apply(get_root())


## Structure class and the Surroundings panel (Block's shelter decisions,
## "Player feedback"): a quick roof and wall check, first draft.
func _test_surroundings() -> void:
	print("-- surroundings: structure class, weather, date, region")
	var w: VoxelWorld = authority.world
	var bx := 300
	var bz := 300
	var feet := w.surface_block_y(bx, bz) + 1
	var pos := Vector3(bx + 0.5, feet, bz + 0.5)
	var changed: Array = []
	var put := func(x: int, y: int, z: int, m: int) -> void:
		changed.append([Vector3i(x, y, z), w.get_block_raw(x, y, z)])
		w.set_block(x, y, z, m)
	# Clear the air around the spot first (within the 12 m scan).
	for dx in range(-13, 14):
		for dz in range(-13, 14):
			for dy in range(0, 15):
				if w.get_block(bx + dx, feet + dy, bz + dz) != VoxelDefs.AIR:
					put.call(bx + dx, feet + dy, bz + dz, VoxelDefs.AIR)
	var s0 := Shelters.evaluate(w, pos)
	check(s0["class"] == "none" and s0["name"] == "Open air" and not (s0["next"] as Array).is_empty(), "standing in the open is open air, and the next tier (a roof) is listed")
	put.call(bx, feet + 3, bz, VoxelDefs.LIMESTONE)
	var s1 := Shelters.evaluate(w, pos)
	check(s1["class"] == "covered" and int(s1["roof_m"]) == 3, "a roof overhead makes it covered")
	put.call(bx + 2, feet, bz, VoxelDefs.LIMESTONE)
	put.call(bx - 2, feet + 1, bz, VoxelDefs.LIMESTONE)
	check(Shelters.evaluate(w, pos)["class"] == "covered", "a roof with two walls is still only covered")
	put.call(bx, feet, bz + 2, VoxelDefs.LIMESTONE)
	var s3 := Shelters.evaluate(w, pos, true)
	check(s3["class"] == "partial" and int(s3["walls"]) == 3 and str(s3["next"][0]).begins_with("Shelter"), "a roof and three walls make a partial shelter; the next tier asks for sealed walls")
	check(str(s3.get("cellar", "")).begins_with("Cellar") and str(s3["smokehouse"]).begins_with("Smokehouse"), "cellar and smokehouse requirements are listed")
	check(Shelters.evaluate(w, pos + Vector3(0, 13, 0))["class"] == "none", "a roof more than 12 m up doesn't count")
	var old: Vector3 = authority.players[1]["pos"]
	authority.players[1]["pos"] = pos
	var r := Surroundings.report(authority, 1)
	var t := Surroundings.text(r)
	check(r["season"] == "Early spring" and r["weather"] != "" and Surroundings.BIOME_NAMES.has(r["biome"]) and int(r["day"]) >= 1,
		"the surroundings report gives weather, season, day and biome")
	check(t.contains("Partial shelter") and t.contains("Weather") and t.contains("Region"), "the surroundings text names the structure, weather and region")
	authority.players[1]["pos"] = old
	changed.reverse()
	for c in changed:
		var b: Vector3i = c[0]
		w.set_block(b.x, b.y, b.z, int(c[1]))


func _test_debug_time() -> void:
	print("-- debug menu: time skips")
	_clear_inv()
	var h0 := clock.hours
	authority.debug_skip_hours(1, 5.0)
	check(_approx(clock.hours, h0 + 5.0), "a debug skip moves the clock forward 5 hours")
	authority.debug_skip_hours(1, -3.0)
	check(_approx(clock.hours, h0 + 5.0), "a debug skip never moves the clock back")
	_give_raw("nettle_stalks", "nettle", "fresh", 4)
	authority.debug_skip_hours(1, 30.0)
	var st = Inventory.get_slot(authority.inventory(1), _addr_of("nettle_stalks"))
	check(st != null and _approx(float(st.get("cure", 0.0)), 0.0), "stalks in the inventory don't ret during a skip (only on the ground)")
	_give_raw("stick", "pine", "green", 1)
	authority.debug_skip_hours(1, 48.0)
	st = Inventory.get_slot(authority.inventory(1), _addr_of("stick"))
	check(st != null and st["state"]["parts"][0]["condition"] == "green" and _approx(float(st.get("cure", 0.0)), 0.0),
		"green wood carried through a 48-hour skip stays green (wood dries only in a woodpile)")
	var keep := clock.hours
	clock.hours = 30.0   # day 2, 06:00
	check(_approx(clock.hours_until(6.0), 24.0), "at 06:00 the next dawn is a whole day ahead")
	check(_approx(clock.hours_until(18.0), 12.0), "at 06:00 the next dusk is 12 hours ahead")
	clock.hours = 47.5   # day 2, 23:30
	check(_approx(clock.hours_until(0.0), 0.5), "at 23:30 the next midnight is half an hour ahead")
	clock.hours = keep
	_clear_inv()


## Tall grass (asked for by Block): stands on grass blocks, pulled with E,
## regrowth over game time, twine and tinder, save round trip.
func _test_tall_grass(site: Vector3i) -> void:
	print("-- tall grass: stands, pulling, regrowth, twine and tinder")
	check(site != Vector3i(-1, -1, -1), "found a flat grass site for the tall grass tests")
	var grass_cols := 0
	var stands := 0
	var wrong := 0
	var expected := 0.0
	var open_share := 0.0
	for z in range(0, 256, 3):
		for x in range(0, 256, 3):
			var y := world.surface_block_y(x, z)
			var top := world.ground_block(x, y, z)   # half-height grass carries stands too
			var sy := TallGrass.stand_y(world, x, z)
			if top == VoxelDefs.GRASS and world.get_block(x, y + 1, z) == VoxelDefs.AIR:
				grass_cols += 1
				expected += TallGrass.site_density(world, x, z)
				open_share += TallGrass.local_density(world.world_seed, x, z)
				if sy >= 0:
					stands += 1
			elif sy >= 0:
				wrong += 1
	var share := float(stands) / maxf(1.0, float(grass_cols))
	expected /= maxf(1.0, float(grass_cols))
	open_share /= maxf(1.0, float(grass_cols))
	report["tall_grass_share"] = share
	check(wrong == 0, "tall grass grows only on exposed grass blocks")
	# The swaths and clumps swing the share far either way and are clamped,
	# so the mean sits a little under the "density" setting (Kyle, question
	# 460: about 70% of grass blocks), and tree shade thins it further here.
	check(absf(open_share - float(TallGrass.cfg()["density"])) < 0.1, "about the density share of open grass blocks grows tall grass (%.2f)" % open_share)
	check(absf(share - expected) < 0.05, "the share of grass blocks with tall grass follows the site density, shade and water included (%.2f, expected %.2f)" % [share, expected])
	var b := Vector3i(-1, -1, -1)
	for dz in range(0, 3):
		for dx in range(0, 6):
			if b.x < 0 and TallGrass.stand_y(world, site.x + dx, site.z + dz) == site.y:
				b = Vector3i(site.x + dx, site.y, site.z + dz)
	check(b.x >= 0, "the grass site has a tall grass stand")
	if b.x < 0:
		return
	_clear_inv()
	_stand(Vector3(b.x + 0.5, b.y + 1, b.z + 1.5))
	var t := _top_target(b)
	check(TallGrass.at_block(authority, b) == 1.0, "an untouched stand is fully grown")
	var r := authority.request_interact(1, t)
	var full := int(TallGrass.cfg()["yield"])
	check(r.get("action", "") == "gather_grass" and authority.count_item(1, "cut_grass") == full, "E on tall grass pulls %d cut grass by hand" % full)
	var st = Inventory.get_slot(authority.inventory(1), _addr_of("cut_grass"))
	check(st != null and st["state"]["parts"][0]["material"] == "grass" and st["state"]["parts"][0]["condition"] == "fresh", "pulled grass is fresh grass")
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.GRASS, "pulling grass leaves the grass block")
	r = authority.request_interact(1, t)
	check(not r.get("ok", true) and authority.count_item(1, "cut_grass") == full, "a pulled stand can't be pulled again straight away")
	var regrow := float(TallGrass.cfg()["regrow_hours"])
	clock.hours += regrow * 0.25
	check(TallGrass.yield_at(TallGrass.at_block(authority, b)) == 0, "a quarter grown back is still too short")
	clock.hours += regrow * 0.3
	var g := TallGrass.at_block(authority, b)
	check(_approx(g, 0.55), "the stand grows back over game time (%.2f)" % g)
	r = authority.request_interact(1, t)
	check(r.get("ok", false) and int(r.get("count", 0)) == TallGrass.yield_at(g) and int(r.get("count", 0)) < full, "a half-grown stand gives fewer handfuls (%d)" % int(r.get("count", 0)))
	# Save round trip, and saves from before tall grass.
	authority.from_save(authority.to_save())
	check(int(authority.grass["strain"].get(Vector2i(b.x, b.z), 0)) == 1, "pulling a stand before it grew back strains it, and the strain is saved (Q21)")
	var saved := authority.to_save()
	var b2 := Vector3i(b.x + 7, b.y, b.z)
	authority.grass["cut"][Vector2i(b2.x, b2.z)] = clock.hours
	authority.from_save(saved)
	check(authority.grass["cut"].has(Vector2i(b.x, b.z)) and not authority.grass["cut"].has(Vector2i(b2.x, b2.z)), "pulled stands are saved and loaded")
	saved.erase("grass")
	authority.from_save(saved)
	check(authority.grass["cut"].is_empty(), "a save without grass state loads with every stand grown")
	authority.from_save(authority.to_save())
	clock.hours += TallGrass.regrow_hours(authority.grass, b.x, b.z)
	check(TallGrass.at_block(authority, b) == 1.0, "a pulled stand grows back fully")
	# Digging away the grass top takes the stand with it.
	world.set_micro(b.x * 2, b.y * 2 + 1, b.z * 2, VoxelDefs.AIR)
	check(TallGrass.at_block(authority, b) < 0.0, "no tall grass on a dug grass block")
	world.set_block(b.x, b.y, b.z, VoxelDefs.GRASS)
	# Crafting: twine (cordage with a grass part) and tinder; dried grass lights easier.
	_clear_inv()
	var top := _top_target(site)
	var cq := {}
	for cond in ["fresh", "retted"]:
		_give_raw("cut_grass", "grass", cond, 4)
		_select("cut_grass")
		r = authority.request_place(1, "", top)
		var id: int = r.get("id", -1)
		authority.request_craft_choose(1, id, "grass_twine")
		r = _twist(id)   # twisted a turn at a time where it lies (question 1493)
		cq[cond] = float(r.get("output", {}).get("q", 0))
		check(r.get("completed", false) and authority.count_item(1, "cut_grass") == 0, "twisting turns 4 %s cut grass into twine" % cond)
	var cord = Inventory.get_slot(authority.inventory(1), _addr_of("cordage"))
	check(cord != null and cord["state"]["parts"][0]["material"] == "grass", "grass twine is cordage made of grass")
	check(cq["retted"] > cq["fresh"], "twine from dried grass beats fresh (%.0f vs %.0f)" % [cq["retted"], cq["fresh"]])
	_clear_inv()
	_give_raw("nettle_stalks", "nettle", "retted", 4)
	_select("nettle_stalks")
	r = authority.request_place(1, "", top)
	var nid: int = r.get("id", -1)
	r = _twist(nid)
	check(float(r.get("output", {}).get("q", 0)) > cq["retted"], "nettle cordage beats grass twine (%.0f vs %.0f)" % [float(r.get("output", {}).get("q", 0)), cq["retted"]])
	_clear_inv()
	_give_raw("cut_grass", "grass", "retted", 2)
	_select("cut_grass")
	r = authority.request_place(1, "", top)
	var tid: int = r.get("id", -1)
	authority.request_craft_choose(1, tid, "tinder_from_grass")
	_hold_last(ToolDefs.HAND)
	for i in 3:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": tid})
	check(r.get("completed", false) and authority.count_item(1, "tinder_bundle") == 1 and authority.count_item(1, "cut_grass") == 0, "2 cut grass make a tinder bundle")
	check(Fires.tinder_dryness("grass", "retted") > Fires.tinder_dryness("grass", "fresh"), "dried grass is drier tinder than fresh")
	_clear_inv()


func _test_m2_curing() -> void:
	print("-- M2 curing: seasoning and retting in game time")
	_clear_inv()
	_give_raw("stick", "pine", "green", 2)
	var st = Inventory.get_slot(authority.inventory(1), _addr_of("stick"))
	var q_green: float = st["q"]
	Gathering.cure_all(authority, 60.0)
	st = Inventory.get_slot(authority.inventory(1), _addr_of("stick"))
	check(st["state"]["parts"][0]["condition"] == "green" and _approx(float(st.get("cure", 0)), 0.0), "carried green sticks don't season, even in 60 game hours")
	# Seasoning happens in a woodpile (Woodpiles keeps the same stacks).
	var pile := Woodpiles.make_pile(Vector3.ZERO)
	Woodpiles._put(pile, st.duplicate(true))
	var pst: Dictionary = pile["stacks"][0]
	Woodpiles.cure(pile, 47.0)
	pst = pile["stacks"][0]
	check(pst["state"]["parts"][0]["condition"] == "green" and _approx(float(pst.get("cure", 0)), 47.0), "in a woodpile, after 47 game hours the stick is still green")
	Woodpiles.cure(pile, 2.0)
	pst = pile["stacks"][0]
	check(pst["state"]["parts"][0]["condition"] == "seasoned" and not pst.has("cure"), "after 48 hours in the woodpile it is seasoned")
	check(float(pst["q"]) > q_green, "seasoned pine scores higher as a digging point (%.0f vs %.0f)" % [float(pst["q"]), q_green])
	check(int(pst["count"]) == 2, "count kept")
	var fw := Gathering.stack_of("firewood", "pine", "green", 1)
	var fpile := Woodpiles.make_pile(Vector3.ZERO)
	Woodpiles._put(fpile, fw)
	Woodpiles.cure(fpile, 48.0 / Curing.speed("firewood") + 0.01)
	check(fpile["stacks"][0]["state"]["parts"][0]["condition"] == "seasoned" and Curing.speed("firewood") > 1.0,
		"split firewood seasons faster: %.0f game hours in a woodpile" % (48.0 / Curing.speed("firewood")))
	_give_raw("nettle_stalks", "nettle", "fresh", 4)
	Gathering.cure_all(authority, 30.0)
	st = Inventory.get_slot(authority.inventory(1), _addr_of("nettle_stalks"))
	check(st["state"]["parts"][0]["condition"] == "fresh", "stalks don't ret in the inventory")
	var p: Vector3 = authority.players[1]["pos"]
	r_drop(_addr_of("nettle_stalks"), p)
	var lying := {}
	for e in entities.items_near(p, 3.0):
		if entities.get_entity(e)["item"] == "nettle_stalks":
			lying = entities.get_entity(e)
	Gathering.cure_all(authority, 24.0)
	check(not lying.is_empty() and lying["state"]["parts"][0]["condition"] == "retted", "lying on the ground for a day, they ret")
	# Merging averages progress.
	_clear_inv()
	var a := Gathering.stack_of("stick", "birch", "green", 1)
	a["cure"] = 10.0
	var b := Gathering.stack_of("stick", "birch", "green", 1)
	b["cure"] = 30.0
	authority.give_stack(1, a)
	authority.give_stack(1, b)
	st = Inventory.get_slot(authority.inventory(1), _addr_of("stick"))
	check(int(st["count"]) == 2 and _approx(float(st["cure"]), 20.0), "merging green sticks averages their seasoning (%.1f h)" % float(st.get("cure", 0)))
	var logs := entities.of_type("log").filter(func(l: Dictionary) -> bool: return not l["condition"] in ["deadwood", "punky"])
	if not logs.is_empty():
		check(logs[0]["condition"] == "green", "logs lying out don't season (%s)" % logs[0]["condition"])
	# Clock-driven: authority.cure_now applies elapsed game time (retting on the ground).
	_clear_inv()
	_give_raw("nettle_stalks", "nettle", "fresh", 1)
	r_drop(_addr_of("nettle_stalks"), authority.players[1]["pos"])
	var ly := {}
	for e in entities.items_near(authority.players[1]["pos"], 3.0):
		var ent := entities.get_entity(e)
		if ent["item"] == "nettle_stalks" and ent["state"]["parts"][0]["condition"] == "fresh":
			ly = ent
	authority.cure_now()
	clock.hours += 24.0
	authority.cure_now()
	check(not ly.is_empty() and ly["state"]["parts"][0]["condition"] == "retted", "cure_now follows the game clock")
	_clear_inv()


func r_drop(addr: String, at: Vector3) -> void:
	authority.request_drop(1, addr, -1, at + Vector3(0.5, 0, 0))


# --------------------------------------------------------------------------
# M3: survival meters
# --------------------------------------------------------------------------

## Step a copy of fresh vitals through `hours` from game hour `start` with a
## fixed context, the way the authority does. Returns [vitals, death cause].
## Hours asleep, in a warm spot on the bare ground, until from_h hours of
## exhaustion are gone. With cut_at > 0 the sleeper gets up then and lies
## down again: the hours of the second sleep only.
func _hours_to_rest(from_h: float, cut_at: float) -> float:
	var v := Survival.new_vitals()
	v["awake"] = from_h
	v["asleep"] = true
	var ctx := {"air_c": 20.0, "warmth_c": 10.0, "activity": 0.0, "water_depth_m": 0.0}
	var h := 0.0
	if cut_at > 0.0:
		while h < cut_at - 0.0001:
			Survival.step(v, Survival.STEP_HOURS, ctx)
			h += Survival.STEP_HOURS
		v["asleep"] = true   # got up and lay straight back down
		v.erase("sleep_from")
		h = 0.0
	while bool(v["asleep"]) and float(v["awake"]) > 0.0 and h < 48.0:   # asleep past 0 h now: stop when rested
		Survival.step(v, Survival.STEP_HOURS, ctx)
		h += Survival.STEP_HOURS
	return h


func _sim(start: float, hours: float, activity: float, wet := 0.0, warmth := 0.0) -> Array:
	var v := Survival.new_vitals()
	v["wet"] = wet
	var cause := ""
	for i in int(round(hours / Survival.STEP_HOURS)):
		var t := start + (i + 0.5) * Survival.STEP_HOURS
		for ev in Survival.step(v, Survival.STEP_HOURS, {"air_c": Survival.air_c(t), "warmth_c": warmth,
				"activity": activity, "water_depth_m": 0.0}):
			if ev["kind"] == "death" and cause == "":
				cause = ev["cause"]
		if cause != "":
			break
	return [v, cause]


## A water column at least 2 blocks deep; returns the block just under its
## surface (world generation phase 1 has many water levels, not one).
func _find_water_column() -> Vector3i:
	for z in range(0, world.size_blocks.z, 2):
		for x in range(0, world.size_blocks.x, 2):
			var h := world.surface_block_y(x, z)
			if world.get_block(x, h + 1, z) == VoxelDefs.WATER and world.get_block(x, h + 2, z) == VoxelDefs.WATER:
				var top := h + 2
				while world.get_block(x, top + 1, z) == VoxelDefs.WATER:
					top += 1
				return Vector3i(x, top - 1, z)
	return Vector3i(-1, -1, -1)


func _fire_at(id: int) -> Dictionary:
	return {"kind": "entity", "id": id}


## Advance game time by `h` hours through the authority (fires and meters).
func _pass_hours(h: float) -> void:
	clock.hours += h
	authority.survive_now()


func _test_m4_fire(site: Vector3i) -> void:
	print("-- M4 fire: drill, tinder, kindling, fuel, heat, embers, cooking")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the fire tests")
	var saved_hours := clock.hours
	var saved_pos: Vector3 = authority.players[1]["pos"]
	var fc := GameData.fire_cfg()
	check(not fc.is_empty() and GameData.errors().is_empty(), "data/fire.json loaded and valid")
	check(Fires.wood_dry("seasoned") and Fires.wood_dry("deadwood") and not Fires.wood_dry("green") and not Fires.wood_dry("punky"),
		"seasoned and deadwood count as dry; green and rotting don't")

	# Dead fallen logs (Kyle's decision): dry wood exists on day 1.
	var dead := entities.of_type("log").filter(func(l: Dictionary) -> bool: return l["condition"] == "deadwood")
	report["dead_fallen_logs"] = dead.size()
	check(dead.size() >= 20, "the world has dead fallen logs (%d dry ones)" % dead.size())

	_clear_inv()
	authority.survival_frozen = true
	authority.debug_refill(1)
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var top := _top_target(site)

	# A fire drill needs dry wood.
	_give_raw("stick", "birch", "green", 1)
	_select("stick")
	var r := authority.request_place(1, "", top)
	var wid: int = r.get("id", -1)
	r = authority.request_craft_choose(1, wid, "fire_drill")
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("dry"), "a green stick can't become a fire drill (%s)" % r.get("reason", ""))
	authority.request_craft_take_back(1, wid)
	_clear_inv()
	_give_raw("stick", "birch", "deadwood", 1)
	_give_raw("billet", "oak", "green", 1)
	_select("stick")
	r = authority.request_place(1, "", top)
	wid = r.get("id", -1)
	check(authority.request_craft_choose(1, wid, "fire_drill").get("ok", false), "a dry stick can: it's the spindle")
	_hold_last("chert_flake")
	for i in 4:
		tick(5000)
		r = authority.request_swing(1, _fire_at(wid))
	tick(5000)
	r = authority.request_swing(1, _fire_at(wid))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("dry raw timber"), "the hearth board needs dry raw timber, not green (%s)" % r.get("reason", ""))
	_give_raw("billet", "spruce", "deadwood", 1)
	for i in 7:
		tick(5000)
		r = authority.request_swing(1, _fire_at(wid))
	var drill_st: Dictionary = r.get("output", {})
	check(r.get("completed", false) and drill_st.get("item", "") == "fire_drill", "3 carving steps make a fire drill (q %.0f)" % float(drill_st.get("q", 0)))
	check(authority.count_item(1, "billet") == 1 and Fires.stack_dry(drill_st), "the dry billet was used, the green one kept")
	var parts: Array = drill_st.get("state", {}).get("parts", [])
	check(parts.size() == 2 and parts[0]["material"] == "spruce" and parts[1]["material"] == "birch", "hearth board from the billet, spindle from the stick")

	# Tinder from bark.
	_clear_inv()
	_give_raw("birch_bark", "birch_bark", "retted", 1)
	_select("birch_bark")
	r = authority.request_place(1, "", top)
	wid = r.get("id", -1)
	authority.request_craft_choose(1, wid, "tinder_from_bark")
	_hold_last(ToolDefs.HAND)
	for i in 3:
		tick(5000)
		r = authority.request_swing(1, _fire_at(wid))
	check(r.get("completed", false) and authority.count_item(1, "tinder_bundle") == 1, "3 swings shred bark into a tinder bundle")

	# Lay a fire: tinder, then a green stick and nothing dry.
	var b1 := site + Vector3i(2, 0, 0)
	var t1 := _top_target(b1)
	_stand(Vector3(b1.x + 0.5, b1.y + 1, b1.z + 1.8))
	_select("tinder_bundle")
	r = authority.request_place(1, "", t1)
	var fid: int = r.get("id", -1)
	var f := entities.get_entity(fid)
	check(r.get("ok", false) and f.get("type", "") == "fire" and f["stage"] == "laid", "right-click tinder onto the ground: a fire lay")
	check(_approx(Fires.tinder_dryness("birch_bark", "retted"), 95.0), "dried birch bark tinder is 95% dry")
	var drill := Quality.make_stack("fire_drill")
	drill["q"] = 50.0
	Durability.init(drill)
	var need := Fires.strokes_needed(f, "fire_drill", 50.0)
	check(need == ceili(24.0 / 0.95 - 0.0001), "a fire drill needs %d strokes with 95%% dry tinder" % need)
	var damp := Fires.make_fire(Vector3.ZERO)
	damp["tinder"] = {"material": "birch_bark", "condition": "fresh"}
	var need_damp := Fires.strokes_needed(damp, "fire_drill", 50.0)
	check(need_damp > need, "fresh (damper) tinder needs more strokes (%d), it never fails by chance" % need_damp)
	check(Fires.strokes_needed(f, "bow_drill", 50.0) < need, "a bow drill needs fewer strokes (%d)" % Fires.strokes_needed(f, "bow_drill", 50.0))
	check(Fires.strokes_needed(f, "fire_drill", 50.0, 0.8) > need, "cold or tired hands need more strokes")
	_give_raw("stick", "oak", "green", 1)
	_select("stick")
	authority.request_place(1, "", _fire_at(fid))
	check((f["lay"] as Array).size() == 1, "a green stick goes on the lay")
	authority.inventory(1)["hotbar"][Inventory.hotbar_size(authority.inventory(1)) - 1] = drill.duplicate(true)
	authority.inventory(1)["sel"] = Inventory.hotbar_size(authority.inventory(1)) - 1
	for i in need:
		tick(5000)
		r = authority.request_swing(1, _fire_at(fid))
	check(r.get("lit", false) and f["stage"] == "tinder", "%d strokes always light it" % need)
	check(authority.work_progress(1, _fire_at(fid)) == 0.0, "the drill progress resets once lit")
	tick(5000)
	check(not authority.request_swing(1, _fire_at(fid)).get("ok", true), "can't drill a fire that's already burning")
	_give_raw("billet", "oak", "seasoned", 1)
	_select("billet")
	r = authority.request_place(1, "", _fire_at(fid))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("smother"), "a billet on burning tinder is refused: it would smother it")
	authority.survived_until = clock.hours
	_pass_hours(float(fc["tinder_minutes"]) / 60.0 + 0.02)
	check(f["stage"] == "out", "with only green kindling, the tinder burns out (%s)" % f["stage"])

	# A proper fire: tinder, 2 dry sticks, 3 seasoned oak billets. Inside the flat
	# site (x -1..5, z -1..2 are level grass), 3 blocks from the first fire.
	_clear_inv()
	var b2 := site + Vector3i(5, 0, 0)
	_stand(Vector3(b2.x + 0.5, b2.y + 1, b2.z + 1.8))
	authority.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "retted"))
	_select("tinder_bundle")
	r = authority.request_place(1, "", _top_target(b2))
	fid = r.get("id", -1)
	f = entities.get_entity(fid)
	check(not f.is_empty(), "a second fire lay (%s)" % r.get("reason", "ok"))
	if f.is_empty():
		return
	_give_raw("stick", "birch", "deadwood", 3)   # logs need 3 kindling first (fire.json min_kindling; Block, 2026-12-26)
	_select("stick")
	for i in 3:
		authority.request_place(1, "", _fire_at(fid))
	_give_raw("billet", "oak", "seasoned", 3)
	_select("billet")
	for i in 3:
		authority.request_place(1, "", _fire_at(fid))
	check((f["lay"] as Array).size() == 6 and authority.count_item(1, "billet") == 0, "3 sticks and 3 billets laid on the tinder")
	authority.inventory(1)["hotbar"][Inventory.hotbar_size(authority.inventory(1)) - 1] = drill.duplicate(true)
	authority.inventory(1)["sel"] = Inventory.hotbar_size(authority.inventory(1)) - 1
	for i in Fires.strokes_needed(f, "fire_drill", 50.0):
		tick(5000)
		r = authority.request_swing(1, _fire_at(fid))
	check(f["stage"] == "kindling" and (f["lay"] as Array).size() == 3, "lit: the dry kindling catches at once, the billets wait")
	var stick_h := Fires.piece_hours({"item": "stick", "material": "birch", "condition": "deadwood"})
	var oak_h := Fires.piece_hours({"item": "billet", "material": "oak", "condition": "seasoned"})
	var pine_h := Fires.piece_hours({"item": "billet", "material": "pine", "condition": "seasoned"})
	report["fuel_hours_oak_pine_stick"] = [snappedf(oak_h, 0.01), snappedf(pine_h, 0.01), snappedf(stick_h, 0.01)]
	check(oak_h > pine_h * 1.5, "fuel table: an oak billet burns much longer than pine (%.2f h vs %.2f h)" % [oak_h, pine_h])
	authority.survived_until = clock.hours
	check(_approx(Fires.catch_minutes(f), float(fc["catch_minutes"]) / float(fc["kindling_efficiency"]["stick"])),
		"whole sticks get fuel going more slowly than split kindling (%.0f min vs %.0f)" % [Fires.catch_minutes(f), float(fc["catch_minutes"])])
	_pass_hours(float(fc["catch_minutes"]) / 60.0 + 0.02)
	check(f["stage"] == "kindling" and (f["lay"] as Array).size() == 3, "with only sticks, the billets haven't caught after %d minutes" % int(fc["catch_minutes"]))
	_pass_hours(Fires.catch_minutes(f) / 60.0 - float(fc["catch_minutes"]) / 60.0 + 0.02)
	check(f["stage"] == "fuel" and (f["lay"] as Array).is_empty(), "after a few more minutes of kindling the billets catch")
	var at_fire: Vector3 = f["pos"] + Vector3(1.0, 0.0, 0.0)
	var hot := Fires.warmth_at(f, at_fire)
	check(_approx(hot, float(fc["peak_c"]) * clampf(float(f["heat_v"]) / float(fc["ref_heat_value"]), float(fc["heat_min"]), float(fc["heat_max"])), 0.01),
		"burning well: +%.1f °C at 1 m" % hot)
	check(Fires.warmth_at(f, f["pos"] + Vector3(3.5, 0, 0)) < hot and Fires.warmth_at(f, f["pos"] + Vector3(6.0, 0, 0)) == 0.0, "the heat fades with distance and is gone past 6 m")
	check(_approx(Fires.warmth_at(f, f["pos"] + Vector3(2.0, 0, 0)), hot, 0.001) and Fires.warmth_at(f, f["pos"] + Vector3(5.5, 0, 0)) > 0.0,
		"full warmth to 2 m and some left at 5.5 m (Block, question 1102)")
	_stand(at_fire)
	var felt_fire := float(authority.warmth_breakdown(1).get("fire", 0.0))
	check(_approx(felt_fire, hot * float(fc["felt_mult"]), 0.01) and felt_fire > hot,
		"the fire plugs into the M3 warmth hook, a player feeling its heat %.1fx the air's (felt %.1f °C)" % [float(fc["felt_mult"]), authority.felt_c(1)])
	# Warming back up is faster the warmer you feel, up to a cap (Block, 2026-12-20).
	var bc := Survival.cfg("body")
	var rewarm := func(warmth: float) -> float:
		var v := Survival.new_vitals()
		v["core"] = 34.0
		Survival.step(v, 0.1, {"air_c": Survival.comfort_c(v) + 0.5, "warmth_c": warmth})
		return (float(v["core"]) - 34.0) / 0.1
	var mild: float = rewarm.call(0.0)
	var by_fire: float = rewarm.call(felt_fire)
	check(by_fire > mild * 1.5 and by_fire <= float(bc["warm_max_per_hour"]) + float(bc["shiver_heat_per_hour"]) + 0.01,
		"a fire close by warms you back up faster than air just warm enough (%.1f vs %.1f °C an hour, capped)" % [by_fire, mild])
	var green := Fires.make_fire(Vector3.ZERO)
	green["stage"] = "fuel"
	green["heat_v"] = Fires.piece_heat({"item": "billet", "material": "oak", "condition": "green"})
	check(Fires.warmth_at(green, Vector3(1, 0, 0)) < hot * 0.6, "green fuel burns cool")

	# Cooking.
	authority.give(1, "fish_raw", 1)
	_select("fish_raw")
	r = authority.request_place(1, "", _fire_at(fid))
	check(r.get("action", "") == "cook" and authority.count_item(1, "fish_raw") == 0, "right-click raw fish onto the fire: it cooks (not eaten)")
	_pass_hours(float(fc["cook_minutes"]) / 60.0 + 0.02)
	r = authority.request_interact(1, _fire_at(fid))
	check(r.get("action", "") == "take_cooked" and authority.count_item(1, "fish_cooked") == 1, "after %d minutes E takes off cooked fish" % int(fc["cook_minutes"]))
	_clear_inv()   # no part-filled cooked-fish stack for the next portion to join
	authority.give(1, "fish_raw", 1)
	_select("fish_raw")
	authority.request_place(1, "", _fire_at(fid))
	_pass_hours(float(fc["cook_minutes"]) / 60.0 + 0.02)
	var full_inv := authority.inventory(1)
	for i in Inventory.hotbar_size(full_inv):
		if full_inv["hotbar"][i] == null:
			full_inv["hotbar"][i] = Quality.make_stack("wooden_spade")
	var full_pack := Inventory.pack(full_inv)
	for i in full_pack.size():
		if full_pack[i] == null:
			full_pack[i] = Quality.make_stack("wooden_spade")
	r = authority.request_interact(1, _fire_at(fid))
	check(not bool(r.get("ok", true)) and str(r.get("reason", "")).contains("No room") and Fires.cooked_count(f) == 1,
		"E with a full inventory says there's no room, and the cooked fish stays on the fire")
	_clear_inv()
	r = authority.request_interact(1, _fire_at(fid))
	check(r.get("action", "") == "take_cooked" and Fires.cooked_count(f) == 0, "with room again, E takes it off")
	_clear_inv()

	# Determinism: minute-by-minute == one jump.
	# Snapshot by deep copy: a var_to_str round trip can lose the last bit of
	# a float, which made this check depend on the exact numbers.
	var snap_f: Dictionary = f.duplicate(true)
	var t0 := authority.survived_until
	for i in 30:
		_pass_hours(1.0 / 60.0)
	var chunked := var_to_str(f)
	for k in f.keys():
		f.erase(k)
	for k in snap_f:
		f[k] = snap_f[k]
	authority.survived_until = t0
	clock.hours = t0
	_pass_hours(0.5)
	check(var_to_str(f) == chunked, "thirty one-minute updates give exactly one half-hour update")

	# Burn down: embers, relight from embers, out.
	_pass_hours(float(f["burn_h"]) + 0.02)
	check(f["stage"] == "embers" and Fires.warmth_at(f, at_fire) < hot * 0.5, "when the wood is gone: embers, with a little heat")
	_give_raw("stick", "pine", "deadwood", 1)
	_select("stick")
	r = authority.request_place(1, "", _fire_at(fid))
	check(f["stage"] == "kindling", "a dry stick on the embers brings the fire back without drilling")
	_pass_hours(stick_h + float(fc["embers_hours"]) + 0.05)
	check(f["stage"] == "out" and Fires.warmth_at(f, at_fire) == 0.0, "an hour after the wood runs out it's a cold fire pit")

	# A night by the fire: warm, not hypothermic (night 1 is only lethal if you ignore fire).
	authority.survival_frozen = false
	authority.debug_refill(1)
	clock.hours = floorf(clock.hours / 24.0) * 24.0 + 24.0 + 21.0
	authority.survived_until = clock.hours
	authority.give_stack(1, Gathering.stack_of("tinder_bundle", "birch_bark", "retted"))
	_select("tinder_bundle")
	authority.request_place(1, "", _fire_at(fid))
	_give_raw("stick", "birch", "deadwood", 3)
	_select("stick")
	for i in 3:
		authority.request_place(1, "", _fire_at(fid))
	_give_raw("billet", "oak", "seasoned", 6)
	for i in 6:
		_select("billet")   # billets stack to 4, so the 6 fill two slots
		authority.request_place(1, "", _fire_at(fid))
	check((f["lay"] as Array).size() == 9, "the night fire holds 3 sticks and all 6 billets (%d pieces)" % (f["lay"] as Array).size())
	for i in Fires.strokes_needed(f, "fire_drill", 50.0):
		authority.inventory(1)["hotbar"][Inventory.hotbar_size(authority.inventory(1)) - 1] = drill.duplicate(true)
		authority.inventory(1)["sel"] = Inventory.hotbar_size(authority.inventory(1)) - 1
		tick(5000)
		authority.request_swing(1, _fire_at(fid))
	for i in 18:
		_pass_hours(0.5)
	var v := authority.vitals(1)
	report["night_by_fire_core_c"] = snappedf(float(v["core"]), 0.1)
	check(f["stage"] in ["fuel", "kindling"] and float(v["core"]) > 36.0, "9 h of night by a fire of 6 oak billets: still burning, body %.1f °C" % float(v["core"]))

	# Guide pages read the fire data.
	check(GuideBook.auto("fuel").contains("Oak") or GuideBook.auto("fuel").contains("oak"), "the field guide lists burn times by wood")
	check(GuideBook.auto("tinder").contains("95%"), "the field guide lists tinder dryness")

	authority.survival_frozen = false
	authority.debug_refill(1)
	_clear_inv()
	_stand(saved_pos)
	clock.hours = maxf(clock.hours, saved_hours)
	authority.survived_until = clock.hours


## Fixes from the repository review (after M4 fire).
func _item_entity(item: String, near: Vector3) -> Dictionary:
	for id in entities.items_near(near, 3.0):
		var e := entities.get_entity(id)
		if e["item"] == item:
			return e
	return {}


func _test_m4_firewood(site: Vector3i) -> void:
	print("-- M4 firewood: splitting, kindling, scraps, woodpiles")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the firewood tests")
	var saved_hours := clock.hours
	var fc := GameData.fire_cfg()
	authority.survival_frozen = true
	authority.debug_refill(1)
	_clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	_stand(at)

	# Yields (decided by Block): hafted axe about 80%, hand axe about 60%,
	# tool quality moves it about 5% either way.
	var hand50 := Firewood.firewood_count("stone_hand_axe", 50.0)
	var haft50 := Firewood.firewood_count("hafted_stone_axe", 50.0)
	report["firewood_per_billet_hand_hafted"] = [hand50, haft50]
	check(haft50 > hand50, "a hafted axe splits more firewood from a raw timber than a hand axe (%d vs %d of %d)" % [haft50, hand50, int(fc["pieces_per_billet"])])
	check(_approx(Firewood.yield_share("stone_hand_axe", 50.0), 0.6) and _approx(Firewood.yield_share("hafted_stone_axe", 50.0), 0.8),
		"yields at average quality: hand axe 60%, hafted axe 80%")
	check(_approx(Firewood.yield_share("hafted_stone_axe", 100.0) - Firewood.yield_share("hafted_stone_axe", 0.0), 2.0 * float(fc["quality_spread"])),
		"tool quality moves the yield by %d%% either way" % roundi(100.0 * float(fc["quality_spread"])))
	var outs := Firewood.outputs("stone_hand_axe", 50.0, "split", "billet")
	var w_in := Inventory.unit_weight("billet")
	var w_out := 0.0
	for k in outs:
		w_out += Inventory.unit_weight(k) * int(outs[k])
	check(_approx(w_in, w_out, 0.01), "splitting keeps the wood's weight (%.2f kg in, %.2f kg out: %s)" % [w_in, w_out, Firewood.outputs_text(outs)])
	check(int(outs.get("wood_scraps", 0)) > int(Firewood.outputs("hafted_stone_axe", 50.0, "split", "billet").get("wood_scraps", 0)),
		"the hand axe makes the most scraps")

	# Split a dropped raw timber with a hand axe.
	var bil := Gathering.stack_of("billet", "oak", "green", 1)
	bil["cure"] = 10.0
	authority.give_stack(1, bil)
	authority.request_drop(1, _addr_of("billet"), -1, at + Vector3(0.6, 0, 0))
	var be := _item_entity("billet", at)
	check(not be.is_empty(), "raw timber dropped on the ground")
	if be.is_empty():
		return
	var bid: int = be["id"]
	var r := _swing("chert_flake", _fire_at(bid))
	check(not r.get("ok", true), "a sharp flake can't split raw timber (%s)" % r.get("reason", ""))
	var need := Firewood.swings_needed("stone_hand_axe", "split")
	for i in need:
		r = _swing("stone_hand_axe", _fire_at(bid))
	check(r.get("completed", false) and entities.get_entity(bid).is_empty(), "%d hand-axe swings split it; the raw timber is used up" % need)
	var fw = Inventory.get_slot(authority.inventory(1), _addr_of("firewood"))
	check(fw != null and int(fw["count"]) == hand50 and fw["state"]["parts"][0]["material"] == "oak" and fw["state"]["parts"][0]["condition"] == "green",
		"it gives %d green oak firewood (keeps species and condition)" % hand50)
	check(fw != null and _approx(float(fw.get("cure", 0.0)), 10.0), "the firewood keeps the timber's seasoning progress")
	check(authority.count_item(1, "kindling") == int(outs["kindling"]) and authority.count_item(1, "wood_scraps") == int(outs["wood_scraps"]),
		"and the offcuts: %d kindling, %d wood scraps" % [int(outs["kindling"]), int(outs["wood_scraps"])])

	# Kindling: shave a stick with a flake.
	_clear_inv()
	_give_raw("stick", "pine", "seasoned", 1)
	authority.request_drop(1, _addr_of("stick"), -1, at + Vector3(0.6, 0, 0.3))
	var se := _item_entity("stick", at)
	var sid: int = se.get("id", -1)
	var kn := Firewood.swings_needed("chert_flake", "kindle")
	for i in kn:
		r = _swing("chert_flake", _fire_at(sid))
	check(r.get("action", "") == "kindle" and r.get("completed", false) and authority.count_item(1, "kindling") == 1 and authority.count_item(1, "wood_scraps") == 1,
		"%d flake swings shave a stick into kindling and scraps" % kn)
	var kst = Inventory.get_slot(authority.inventory(1), _addr_of("kindling"))
	check(kst != null and kst["state"]["parts"][0]["material"] == "pine" and kst["state"]["parts"][0]["condition"] == "seasoned", "the kindling is seasoned pine, like the stick")

	# Woodpiles: wood dries only stacked in one.
	_clear_inv()
	var top := _top_target(site)
	_give_raw("firewood", "birch", "green", 3)
	_give_raw("billet", "birch", "green", 1)
	_select("firewood")
	r = authority.request_place(1, "", top)
	var pid_: int = r.get("id", -1)
	var pile := entities.get_entity(pid_)
	check(r.get("action", "") == "stack" and not pile.is_empty() and pile["type"] == "woodpile", "right-click firewood onto the ground starts a woodpile")
	if pile.is_empty():
		return
	authority.request_place(1, "", _fire_at(pid_))
	_select("billet")
	r = authority.request_place(1, "", _fire_at(pid_))
	check(r.get("ok", false) and Woodpiles.piece_count(pile) == 3, "firewood and raw timber stack on it (%d pieces)" % Woodpiles.piece_count(pile))
	_give_raw("firewood", "birch", "green", 1)   # one kept in the pack, to compare
	authority.give(1, "chert_flake", 1)
	_select("chert_flake")
	r = authority.request_place(1, "", _fire_at(pid_))
	check(not r.get("ok", true), "a flake doesn't go on a woodpile (%s)" % r.get("reason", ""))
	# Only the active area near players cures (chunk streaming, ActiveArea).
	_put_player(pile["pos"])
	Gathering.cure_all(authority, 48.0 / Curing.speed("firewood") + 0.01)
	var cond := {}
	for st in pile["stacks"]:
		cond[st["item"]] = st["state"]["parts"][0]["condition"]
	check(cond.get("firewood", "") == "seasoned" and cond.get("billet", "") == "green",
		"after %.0f hours in the pile the firewood is seasoned, the raw timber still green" % (48.0 / Curing.speed("firewood")))
	var carried = Inventory.get_slot(authority.inventory(1), _addr_of("firewood"))
	check(carried != null and carried["state"]["parts"][0]["condition"] == "green", "the firewood in the pack didn't dry")
	check(Woodpiles.describe(pile).size() == 1 + (pile["stacks"] as Array).size() and str(Woodpiles.describe(pile)[0]).contains("Woodpile"), "the pile describes its wood")
	_clear_inv()
	r = authority.request_interact(1, _fire_at(pid_))
	check(r.get("action", "") == "open_woodpile", "E on a pile of two kinds of wood opens the woodpile list (Block, 2026-12-19)")
	var fi := -1
	for i in (pile["stacks"] as Array).size():
		if pile["stacks"][i]["item"] == "firewood":
			fi = i
	r = authority.request_woodpile_take(1, pid_, fi, Woodpiles.selection_key(pile["stacks"][fi]), 1)
	var took = Inventory.get_slot(authority.inventory(1), _addr_of("firewood"))
	check(r.get("action", "") == "take" and took != null and took["state"]["parts"][0]["condition"] == "seasoned", "the list takes the chosen wood (seasoned firewood)")
	Gathering.cure_all(authority, 48.0)
	check(pile["stacks"][0]["state"]["parts"][0]["condition"] == "seasoned" if pile["stacks"].size() == 1 else true, "raw timber seasons in 48 hours in the pile")
	# Full pile.
	var big := Woodpiles.make_pile(Vector3.ZERO)
	var n := 0
	while Woodpiles.weight(big) + Inventory.unit_weight("billet") <= Woodpiles.max_kg():
		Woodpiles._put(big, Gathering.stack_of("billet", "oak", "green", 1))
		n += 1
	check(n == int(floor(Woodpiles.max_kg() / Inventory.unit_weight("billet"))), "a pile holds %d raw timber (%s)" % [n, Units.mass(Woodpiles.max_kg())])

	# Fire: green scraps won't take a spark; dry ones are tinder.
	_clear_inv()
	var b2 := site + Vector3i(3, 0, 0)
	_stand(Vector3(b2.x + 0.5, b2.y + 1, b2.z + 1.5))
	var fires_before := entities.of_type("fire").size()
	_give_raw("wood_scraps", "pine", "green", 2)
	_select("wood_scraps")
	r = authority.request_place(1, "", _top_target(b2))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("green") and entities.of_type("fire").size() == fires_before,
		"green scraps won't take a spark, and leave no empty fire behind")
	_clear_inv()
	_give_raw("wood_scraps", "pine", "seasoned", 2)
	_select("wood_scraps")
	r = authority.request_place(1, "", _top_target(b2))
	var f := entities.get_entity(r.get("id", -1))
	check(r.get("action", "") == "tinder" and not f.is_empty() and f["tinder"]["material"] == "pine", "dry pine scraps lay as tinder")
	if f.is_empty():
		return
	r = authority.request_place(1, "", _fire_at(int(f["id"])))
	check(r.get("action", "") == "feed" and (f["lay"] as Array).size() == 1, "more scraps on a fire with tinder go on as kindling")
	_give_raw("kindling", "birch", "seasoned", 2)
	_give_raw("firewood", "oak", "seasoned", 2)
	_select("kindling")
	authority.request_place(1, "", _fire_at(int(f["id"])))
	authority.request_place(1, "", _fire_at(int(f["id"])))   # three kindling in all: the firewood waits for that (Block, 2026-12-26)
	_select("firewood")
	authority.request_place(1, "", _fire_at(int(f["id"])))
	f["stage"] = "laid"
	authority.inventory(1)["hotbar"][Inventory.hotbar_size(authority.inventory(1)) - 1] = null
	_hold_last("bow_drill")
	for i in Fires.strokes_needed(f, "bow_drill", 50.0):
		tick(5000)
		r = authority.request_swing(1, _fire_at(int(f["id"])))
	check(f["stage"] == "kindling", "lit on dry scraps: the kindling catches (%s)" % f["stage"])
	check(_approx(Fires.catch_minutes(f), float(fc["catch_minutes"])), "split kindling and scraps get fuel going in %d minutes, not %d" % [
		roundi(Fires.catch_minutes(f)), roundi(float(fc["catch_minutes"]) / float(fc["kindling_efficiency"]["stick"]))])
	authority.survived_until = clock.hours
	_pass_hours(float(fc["catch_minutes"]) / 60.0 + 0.02)
	check(f["stage"] == "fuel", "and the firewood catches: the fire burns well")
	check(Fires.piece_kind("firewood") == "fuel" and Fires.piece_hours({"item": "firewood", "material": "oak", "condition": "seasoned"}) * int(fc["pieces_per_billet"])
		== Fires.piece_hours({"item": "billet", "material": "oak", "condition": "seasoned"}), "a raw timber's worth of firewood burns as long as the raw timber")
	_clear_inv()
	clock.hours = maxf(clock.hours, saved_hours)
	authority.survival_frozen = false


func _test_m4_fire_pit(site: Vector3i) -> void:
	print("-- M4 fire pit and ash")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the fire pit tests")
	var fc := GameData.fire_cfg()
	authority.survival_frozen = true
	_clear_inv()
	var at := Vector3(site.x + 6.5, site.y + 1, site.z + 1.5)
	_stand(at)
	# Ash builds up from what burns.
	var f := Fires.make_fire(at + Vector3(0.6, 0, 0))
	f["stage"] = "fuel"
	f["lay"] = [{"item": "billet", "material": "oak", "condition": "seasoned"}]
	Fires._catch(f)
	check(_approx(Fires.ash_kg(f), Inventory.unit_weight("billet") * float(fc["ash_per_kg"])), "a burned raw timber leaves %s of ash" % Units.mass(Fires.ash_kg(f), 2))
	f["ash"] = float(fc["ash_max_kg"])
	f["lay"] = [{"item": "firewood", "material": "oak", "condition": "seasoned"}]
	var burn0 := float(f["burn_h"])
	Fires._catch(f)
	check(Fires.choked(f) and (f["lay"] as Array).size() == 1 and _approx(float(f["burn_h"]), burn0), "with %s of ash the fire is choked: new wood won't catch" % Units.mass(float(fc["ash_max_kg"])))
	# A choked pit can't be lit.
	var id := entities.add(f, true)
	f = entities.get_entity(id)
	f["stage"] = "laid"
	f["lay"] = []
	f["tinder"] = {"material": "birch_bark", "condition": "retted"}
	_hold("bow_drill")
	tick(5000)
	var r := authority.request_swing(1, _fire_at(id))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("ash"), "a choked pit can't be lit (%s)" % r.get("reason", ""))
	r = _swing("wooden_spade", _fire_at(id))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("off first"), "the spade won't dig out a pit with tinder on it")
	f["tinder"] = {}
	f["stage"] = "embers"
	r = _swing("wooden_spade", _fire_at(id))
	# Block, question 2301: the spade on glowing embers banks them under the ash
	# instead of digging them out (smoke_fire_upkeep checks banking itself).
	check(r.get("ok", false) and str(r.get("action", "")) == "bank" and Fires.banked(f) and is_equal_approx(Fires.ash_kg(f), 2.0),
		"on glowing embers the spade banks them under the ash rather than digging it out (%s)" % r.get("reason", r.get("action", "")))
	f.erase("banked")
	f["stage"] = "out"
	f["ash"] = 0.6
	var swings := 0
	while not entities.get_entity(id).is_empty() and swings < 10:
		r = _swing("wooden_spade", _fire_at(id))
		swings += 1
	var scoops := int(floor(0.6 / float(fc["ash_per_scoop"]) + 0.5))
	check(authority.count_item(1, "wood_ash") == scoops, "the spade scoops %s of ash out as %d wood ash" % [Units.mass(0.6), scoops])
	check(entities.get_entity(id).is_empty() and r.get("action", "") == "fill_pit", "with no ash left, the spade fills the pit in (%d swings)" % swings)
	var d := Fires.describe({"pos": Vector3.ZERO, "stage": "out", "lay": [], "tinder": {}, "cook": [], "ash": float(fc["ash_max_kg"]), "burn_h": 0.0, "heat_v": 0.0, "stage_h": 0.0})
	check(str(d[0]).begins_with("Fire pit") and " ".join(d).contains("choked"), "a cold pit reads as a fire pit and says when it's choked")
	_clear_inv()
	authority.survival_frozen = false


## Swing at a workpiece until its recipe completes (at most n swings).
func _work_until_done(wid: int, n := 30) -> Dictionary:
	var r := {}
	for i in n:
		tick(5000)
		authority.request_craft_orient(1, wid, Workpieces.APPLY)   # yes to an optional step it can do
		r = authority.request_swing(1, _fire_at(wid))
		if r.get("completed", false):
			return r
	return r


func _test_m4_water_containers(site: Vector3i) -> void:
	print("-- M4 water containers and spruce-root lashing")
	authority.survival_frozen = true
	authority.debug_refill(1)
	_clear_inv()
	# Spruce roots: dug up near a standing spruce.
	var spruce := {}
	for t in entities.of_type("tree"):
		if t["species"] == "spruce":
			var tp: Vector3 = t["pos"]
			var gy := world.ground_height_at(tp.x + 1.25, tp.z, tp.y + 3.0)
			var mc := Vector3i(floori((tp.x + 1.25) * 2.0), floori(gy * 2.0) - 1, floori(tp.z * 2.0))
			var m := world.get_micro(mc.x, mc.y, mc.z)
			if (m == VoxelDefs.GRASS or m == VoxelDefs.DIRT) and absf(gy - tp.y) < 1.0:
				spruce = t
				spruce["_cell"] = mc
				break
	check(not spruce.is_empty(), "found a spruce with soil beside it")
	if not spruce.is_empty():
		var mc: Vector3i = spruce["_cell"]
		spruce.erase("_cell")
		_stand(GameAuthority.micro_center(mc) + Vector3(0.0, 0.6, 1.0))
		var r := {}
		for i in 20:
			r = _swing("digging_stick_refined", {"kind": "voxel", "micro": mc})
			if r.get("completed", false):
				break
		check(r.get("root", "") == "spruce_root" and authority.count_item(1, "spruce_root") == 1, "loosening soil beside a spruce turns up a spruce root")
		check(int(spruce.get("roots_spruce_root", -1)) == int(GameData.item("spruce_root")["dig"]["per_tree"]) - 1, "each spruce has a few roots to give")
	# Root lashing and the container, crafted on the ground.
	# The workpieces go on flat open ground of their own (the bigger map is
	# not flat 9 blocks from every site).
	var ws := _find_flat_site(site.x + 6, site.z)
	var top := _top_target(ws + Vector3i(3, 0, 0))
	_stand(Vector3(ws.x + 3.5, ws.y + 1, ws.z + 1.5))
	_clear_inv()
	_give_raw("spruce_root", "spruce_root", "fresh", 1)
	_select("spruce_root")
	var w := authority.request_place(1, "", top)
	var wid: int = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "root_lashing").get("ok", false), "a spruce root on the ground can become root lashing")
	_hold_last("chert_flake")
	var rr := _work_until_done(wid)
	check(rr.get("completed", false) and authority.count_item(1, "root_lashing") == 2, "split with a flake: 2 root lashing")
	_give_raw("birch_bark", "birch_bark", "fresh", 2)
	_select("birch_bark")
	w = authority.request_place(1, "", top)
	wid = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "bark_container").get("ok", false), "birch bark can become a water container")
	_hold_last("chert_flake")
	rr = _work_until_done(wid)
	var cont = Inventory.get_slot(authority.inventory(1), _addr_of("bark_container"))
	check(rr.get("completed", false) and cont != null and authority.count_item(1, "root_lashing") == 0 and authority.count_item(1, "birch_bark") == 0,
		"folded, pierced and stitched with root lashing: a bark water container (q %.0f)" % (float(cont["q"]) if cont != null else -1.0))
	if cont == null:
		authority.survival_frozen = false
		return
	# Fill at the stream, drink anywhere.
	var wc := _find_water_column()
	var feet_y := world.ground_height_at(wc.x + 0.5, wc.z + 0.5, wc.y + 3.0)
	_stand(Vector3(wc.x + 0.5, feet_y, wc.z + 0.5))
	var cell := Vector3i(wc.x * 2, wc.y * 2 + 1, wc.z * 2)
	_select("bark_container")
	var kg0 := authority.carry_kg(1)
	var r2 := authority.request_place(1, "", {"kind": "water", "micro": cell, "normal": Vector3i(0, 1, 0), "position": GameAuthority.micro_center(cell)})
	cont = Inventory.get_slot(authority.inventory(1), _addr_of("bark_container"))
	var cap := WaterContainers.capacity("bark_container")
	check(r2.get("action", "") == "fill" and _approx(WaterContainers.water_l(cont), cap), "right-click water: the container fills (%s)" % Units.volume(cap))
	check(_approx(authority.carry_kg(1) - kg0, cap), "the water weighs what it should (+%s)" % Units.mass(authority.carry_kg(1) - kg0))
	check(Inventory.label(cont).contains("water"), "its label shows the water (%s)" % Inventory.label(cont))
	_stand(Vector3(site.x + 9.5, site.y + 1, site.z + 1.5))
	authority.vitals(1)["water"] = 40.0
	var sips := 0
	while sips < 10:
		var d := authority.request_place(1, "", top)
		if not d.get("ok", false):
			break
		sips += 1
	var per := int(round(cap / WaterContainers.sip_l()))
	check(sips == per and _approx(float(authority.vitals(1)["water"]), 40.0 + per * float(Survival.cfg("hydration")["sip_amount"])),
		"away from water, right-click drinks it: %d sips, +%d water" % [sips, roundi(float(authority.vitals(1)["water"]) - 40.0)])
	var d2 := authority.request_place(1, "", top)
	check(not d2.get("ok", true) and str(d2.get("reason", "")).contains("empty"), "then it's empty (%s)" % d2.get("reason", ""))
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_boiling(site: Vector3i) -> void:
	print("-- M4 boiling: a bark pot on the embers")
	var fc := GameData.fire_cfg()
	authority.survival_frozen = true
	_clear_inv()
	var at := Vector3(site.x + 12.5, site.y + 1, site.z + 1.5)
	_stand(at)
	var f := Fires.make_fire(at + Vector3(0.6, 0, 0))
	f["stage"] = "fuel"
	f["burn_h"] = 0.01
	var id := entities.add(f, true)
	f = entities.get_entity(id)
	var pot := Quality.make_stack("bark_container")
	pot["water_l"] = 1.0
	authority.give_stack(1, pot)
	_select("bark_container")
	var r := authority.request_place(1, "", _fire_at(id))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("flame"), "a bark pot won't go on an open flame (%s)" % r.get("reason", ""))
	f["stage"] = "embers"
	f["stage_h"] = 0.0
	r = authority.request_place(1, "", _fire_at(id))
	check(r.get("action", "") == "pot" and Boiling.has_pot(f) and authority.count_item(1, "bark_container") == 0, "on the embers it goes on as a pot")
	authority.give(1, "fish_raw", 1)
	_select("fish_raw")
	r = authority.request_place(1, "", _fire_at(id))
	check(r.get("action", "") == "boil" and (f["pot"]["food"] as Array).size() == 1, "raw fish goes into the pot, not onto the fire to roast")
	authority.survived_until = clock.hours
	var heat_min := float(fc["heat_minutes_per_l"])
	_pass_hours(heat_min / 60.0 - 0.05)
	check(not Boiling.boiling(f), "not boiling yet after %d minutes" % roundi(heat_min - 3.0))
	_pass_hours(0.06)
	check(Boiling.boiling(f), "a litre comes to the boil in about %d minutes on the embers" % roundi(heat_min))
	_pass_hours(float(fc["boil_minutes"]) / 60.0 + 0.02)
	check(Boiling.boiled_count(f) == 1, "the fish is boiled after %d more minutes" % roundi(float(fc["boil_minutes"])))
	check(Boiling.describe(f).contains("ready"), "the fire describes the pot (%s)" % Boiling.describe(f))
	r = authority.request_interact(1, _fire_at(id))
	check(r.get("action", "") == "take_boiled" and authority.count_item(1, "fish_boiled") == 1, "E takes out boiled fish")
	check(Survival.food_of("fish_boiled").get("kcal", 0) > Survival.food_of("fish_raw").get("kcal", 0), "boiled fish gives more than raw")
	var left := Boiling.water(f)
	check(left < 1.0 and left > 0.5, "some water steamed away (%s left)" % Units.volume(left))
	r = authority.request_interact(1, _fire_at(id))
	var back = Inventory.get_slot(authority.inventory(1), _addr_of("bark_container"))
	check(r.get("action", "") == "take_pot" and back != null and _approx(WaterContainers.water_l(back), left), "E again takes the pot back with its water")
	# Flare-up: the bark burns.
	_select("bark_container")
	f["stage"] = "embers"
	f["stage_h"] = 0.0
	authority.request_place(1, "", _fire_at(id))
	f["stage"] = "fuel"
	f["burn_h"] = 1.0
	_pass_hours(0.02)
	check(not Boiling.has_pot(f) and authority.count_item(1, "bark_container") == 0, "if the fire flares up under it, the bark pot burns")
	# Boiling dry.
	var p2 := Quality.make_stack("bark_container")
	p2["water_l"] = 0.05
	f["stage"] = "embers"
	f["stage_h"] = 0.0
	f["pot"] = {"stack": p2, "heat_h": 1.0, "food": []}
	_pass_hours(0.2)
	check(not Boiling.has_pot(f), "a pot that boils dry burns through")
	var empty := Quality.make_stack("bark_container")
	authority.give_stack(1, empty)
	_select("bark_container")
	r = authority.request_place(1, "", _fire_at(id))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("Fill"), "an empty bark container won't go on the fire")
	entities.remove(id)
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_hot_stones(site: Vector3i) -> void:
	print("-- M4 hot stones: tongs, a bark tub, stones that crack")
	var fc := GameData.fire_cfg()
	authority.survival_frozen = true
	_clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	# Cracking odds.
	var gr := Quality.make_stack("hammerstone")
	var ch := Quality.make_stack("chert_nodule")
	check(HotStones.crack_chance(gr) < HotStones.crack_chance(ch), "granite cracks less often than chert (%.2f vs %.2f)" % [HotStones.crack_chance(gr), HotStones.crack_chance(ch)])
	var used := gr.duplicate(true)
	used["heatings"] = 3
	var flawed := gr.duplicate(true)
	flawed["state"]["parts"][0]["condition"] = "flawed"
	check(HotStones.crack_chance(used) > HotStones.crack_chance(gr) and HotStones.crack_chance(flawed) > HotStones.crack_chance(gr),
		"every heating, and a flaw, make a crack more likely")
	# A burning fire beside the spot for the tub.
	var f := Fires.make_fire(at + Vector3(1.0, 0, 0))
	f["stage"] = "fuel"
	f["burn_h"] = 5.0
	var id := entities.add(f, true)
	f = entities.get_entity(id)
	for i in 4:
		authority.give_stack(1, Quality.make_stack("hammerstone"))
	for i in 4:
		_select("hammerstone")
		var rs := authority.request_place(1, "", _fire_at(id))
		check(i > 0 or rs.get("action", "") == "heat_stone", "right-click a hammerstone onto the fire to heat it (%s)" % rs.get("reason", rs.get("action", "")))
	check((f["stones"] as Array).size() == 4 and authority.count_item(1, "hammerstone") == 0, "four stones lie in the fire")
	authority.survived_until = clock.hours
	_pass_hours(float(fc["stone_heat_minutes"]) / 60.0 - 0.05)
	check(HotStones.hot_count(f) == 0, "not hot yet after %d minutes" % roundi(float(fc["stone_heat_minutes"]) - 3.0))
	_pass_hours(0.07)
	var hot := HotStones.hot_count(f)
	check(hot >= 3, "after about %d minutes they're hot (%d hot, %d cracked)" % [roundi(float(fc["stone_heat_minutes"])), hot, 4 - (f["stones"] as Array).size()])
	check(" ".join(Fires.describe(f)).contains("Stones in it"), "the fire lists its stones")
	# The tub: set it down with a litre in it, add food.
	var tub := Quality.make_stack("bark_tub")
	tub["water_l"] = 1.0
	authority.give_stack(1, tub)
	_select("bark_tub")
	var r := authority.request_place(1, "", _top_target(site))
	var vid: int = r.get("id", -1)
	var v := entities.get_entity(vid)
	check(r.get("action", "") == "set_down" and not v.is_empty() and v["type"] == "vessel" and authority.count_item(1, "bark_tub") == 0,
		"right-click a filled bark tub onto the ground sets it down (%s)" % r.get("reason", ""))
	if v.is_empty():
		entities.remove(id)
		return
	authority.give(1, "fish_raw", 1)
	_select("fish_raw")
	r = authority.request_place(1, "", _fire_at(vid))
	check(r.get("action", "") == "boil" and (v["food"] as Array).size() == 1, "raw fish goes into the tub")
	# Without tongs nothing moves.
	_hold_last(ToolDefs.HAND)
	tick(5000)
	r = authority.request_swing(1, _fire_at(vid))
	check(not r.get("ok", true), "bare hands can't move hot stones")
	# Tongs: fire -> tub, until it boils.
	_hold_last("tongs")
	var moved := 0
	for i in hot:
		tick(5000)
		r = authority.request_swing(1, _fire_at(id))
		if r.get("action", "") != "take_stone":
			break
		tick(5000)
		r = authority.request_swing(1, _fire_at(vid))
		if r.get("action", "") == "drop_stone" and bool(r.get("hot", false)):
			moved += 1
	var need := ceili(float(fc["stones_per_l"]))
	check(moved == hot and HotStones.boiling(v), "%d hot stones bring a litre to the boil (%d moved)" % [need, moved])
	var boil_min := float(v["boil_h"]) * 60.0
	check(absf(boil_min - float(fc["keep_minutes_l"]) * (moved - need + 1)) < 0.01,
		"each stone from the boil on keeps a litre boiling %d minutes (%d min)" % [roundi(float(fc["keep_minutes_l"])), roundi(boil_min)])
	_pass_hours(float(fc["boil_minutes"]) / 60.0 + 0.02)
	var ready := (v["food"] as Array).filter(func(x): return bool(x.get("boiled", false))).size()
	check(ready == 1, "the fish boils in the tub (%d min of boiling)" % roundi(boil_min))
	r = authority.request_interact(1, _fire_at(vid))
	check(r.get("action", "") == "take_boiled" and authority.count_item(1, "fish_boiled") == 1, "E takes out the boiled fish")
	r = authority.request_interact(1, _fire_at(vid))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("stones"), "the tub can't be picked up with stones in it")
	# A spent stone goes back to the fire; a stone that sat in the tongs too long is cold.
	tick(5000)
	r = authority.request_swing(1, _fire_at(vid))
	check(r.get("action", "") == "take_spent" and not HotStones.held_stone(Inventory.held(authority.inventory(1))).is_empty(), "tongs lift a spent stone out of the tub")
	tick(5000)
	r = authority.request_swing(1, _fire_at(id))
	check(r.get("action", "") == "heat_stone", "and put it back in the fire to heat again")
	_pass_hours(float(fc["stone_heat_minutes"]) / 60.0 + 0.02)
	tick(5000)
	r = authority.request_swing(1, _fire_at(id))
	_pass_hours(float(fc["stone_hot_minutes"]) / 60.0 + 0.05)
	tick(5000)
	r = authority.request_swing(1, _fire_at(vid))
	check(r.get("action", "") == "drop_stone" and not bool(r.get("hot", true)), "a stone held too long has gone cold and does nothing")
	# Empty the tub of stones and pick it up.
	for i in 8:
		if (v["stones"] as Array).is_empty():
			break
		tick(5000)
		authority.request_swing(1, _fire_at(vid))
		tick(5000)
		authority.request_swing(1, _fire_at(id))
	r = authority.request_interact(1, _fire_at(vid))
	check(r.get("action", "") == "pick_up" and entities.get_entity(vid).is_empty() and authority.count_item(1, "bark_tub") == 1, "with the stones out, E picks the tub up")
	# Cracking: a worn-out flawed chert nodule is sure to split.
	var bad := Quality.make_stack("chert_nodule")
	bad["state"]["parts"][0]["condition"] = "flawed"
	bad["heatings"] = 10
	check(_approx(HotStones.crack_chance(bad), 1.0), "a flawed chert nodule heated many times is sure to crack")
	var n0 := (f["stones"] as Array).size()
	(f["stones"] as Array).append({"stack": bad, "heat_h": 0.0, "hot": false})
	_pass_hours(float(fc["stone_heat_minutes"]) / 60.0 + 0.02)
	var still := false
	for s2 in f["stones"]:
		if is_same(s2["stack"], bad):
			still = true
	check(not still and (f["stones"] as Array).size() <= n0, "it cracks apart in the fire and is lost")
	# When the fire dies the stones cool and come back by hand.
	f["stage"] = "out"
	_pass_hours(0.02)
	check(HotStones.hot_count(f) == 0, "stones in a dead fire cool")
	var had := (f["stones"] as Array).size()
	r = authority.request_interact(1, _fire_at(id))
	check(had == 0 or (r.get("action", "") == "take_stone_hand" and (f["stones"] as Array).size() == had - 1), "E on a dead fire takes a cooled stone back")
	# The tub works as a bigger pot on embers too.
	check(Boiling.max_portions({"pot": {"stack": Quality.make_stack("bark_tub")}}) == roundi(float(fc["portions_per_l"]) * 3.0), "on embers the tub is a pot for %d portions" % roundi(float(fc["portions_per_l"]) * 3.0))
	entities.remove(id)
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_drying_rack(site: Vector3i) -> void:
	print("-- M4 drying rack: bark dries only on a rack")
	_clear_inv()
	authority.cure_now()
	var hours := float(GameData.curing("fibre")["hours"])
	var bark := Gathering.stack_of("birch_bark", "birch_bark", "fresh", 1)
	check(not Curing.advance(bark.duplicate(true), hours + 6.0, Curing.GROUND) and not Curing.advance(bark.duplicate(true), hours + 6.0, Curing.CARRIED),
		"birch bark no longer dries lying on the ground or carried")
	var nettle := Gathering.stack_of("nettle_stalks", "nettle", "fresh", 1)
	check(Curing.advance(nettle, hours + 0.1, Curing.GROUND), "nettle still rets on the ground")
	check(Curing.describe_line(bark).begins_with("Drying") and Curing.describe_line(bark).contains("drying rack"), "bark says it dries on a rack (%s)" % Curing.describe_line(bark))
	check(not GameData.recipe("drying_rack").is_empty(), "there is a recipe for the drying rack")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.2))
	authority.give_stack(1, Quality.make_stack("drying_rack"))
	_select("drying_rack")
	var r := authority.request_place(1, "", _top_target(site))
	var rid: int = r.get("id", -1)
	var rk := entities.get_entity(rid)
	check(r.get("action", "") == "set_up_rack" and not rk.is_empty() and authority.count_item(1, "drying_rack") == 0,
		"right-click a drying rack onto the ground sets it up (%s)" % r.get("reason", ""))
	if rk.is_empty():
		return
	_give_raw("birch_bark", "birch_bark", "fresh", 2)
	_select("birch_bark")
	r = authority.request_place(1, "", _fire_at(rid))
	r = authority.request_place(1, "", _fire_at(rid))
	check(r.get("action", "") == "hang" and DryingRacks.piece_count(rk) == 2 and authority.count_item(1, "birch_bark") == 0, "right-click hangs bark on it, one piece at a time")
	authority.give(1, "stick", 1)
	_select("stick")
	r = authority.request_place(1, "", _fire_at(rid))
	check(not r.get("ok", true) and DryingRacks.piece_count(rk) == 2, "a stick doesn't go on the rack (%s)" % r.get("reason", ""))
	clock.hours += hours - 1.0
	authority.cure_now()
	var hung: Dictionary = rk["stacks"][0]
	check(hung["state"]["parts"][0]["condition"] == "fresh", "after %d game hours on the rack the bark is still drying" % roundi(hours - 1.0))
	clock.hours += 1.1
	authority.cure_now()
	hung = rk["stacks"][0]
	check(hung["state"]["parts"][0]["condition"] == "retted" and int(hung["count"]) == 2, "after %d hours the bark is dry" % roundi(hours))
	check(Fires.tinder_dryness("birch_bark", "retted") > Fires.tinder_dryness("birch_bark", "fresh"), "dried bark makes drier tinder than fresh")
	(rk["stacks"][0] as Dictionary)["count"] = DryingRacks.max_pieces()
	_give_raw("birch_bark", "birch_bark", "fresh", 1)
	_select("birch_bark")
	r = authority.request_place(1, "", _fire_at(rid))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("full"), "a full rack takes no more (%d pieces)" % DryingRacks.max_pieces())
	(rk["stacks"][0] as Dictionary)["count"] = 1
	_clear_inv()
	r = authority.request_interact(1, _fire_at(rid))
	var got = Inventory.get_slot(authority.inventory(1), _addr_of("birch_bark"))
	check(r.get("action", "") == "take" and got != null and got["state"]["parts"][0]["condition"] == "retted", "E takes the dry bark back")
	r = authority.request_interact(1, _fire_at(rid))
	check(r.get("action", "") == "take_down_rack" and entities.get_entity(rid).is_empty() and authority.count_item(1, "drying_rack") == 1, "E on the empty rack takes it down")
	_clear_inv()


## Carrying embers: horse-hoof fungus on birches, amadou, a smouldering ember
## that lights laid tinder without a drill and burns out over game time.
func _test_m4_embers(site: Vector3i) -> void:
	print("-- M4 embers: hoof fungus, fungus tinder, carrying an ember")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the ember tests")
	authority.survival_frozen = true
	_clear_inv()
	var on_logs := 0
	var on_trees := 0
	var host: Dictionary = {}
	for e in entities.entities.values():
		if Embers.fungus_left(e) > 0:
			if e["type"] == "log":
				on_logs += 1
			else:
				on_trees += 1
			if host.is_empty():
				host = e
	report["fungus_hosts"] = [on_logs, on_trees]
	check(on_logs > 0 and on_trees > 0, "hoof fungus grows on dead birch logs (%d) and some standing birches (%d)" % [on_logs, on_trees])
	var oak: Dictionary = {}
	for e in entities.of_type("tree"):
		if e["species"] == "oak":
			oak = e
			break
	check(Embers.fungus_left(oak) == 0, "no hoof fungus on oaks")
	_stand((host["pos"] as Vector3) + Vector3(0.8, 0, 0))
	var n := Embers.fungus_left(host)
	var r := authority.request_interact(1, {"kind": "entity", "id": host["id"]})
	check(r.get("action", "") == "gather_fungus" and authority.count_item(1, "horse_hoof_fungus") == 1 and Embers.fungus_left(host) == n - 1, "E knocks a fungus off the birch")
	# Amadou from the fungus.
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	_select("horse_hoof_fungus")
	r = authority.request_place(1, "", _top_target(site))
	var wid: int = r.get("id", -1)
	check(entities.get_entity(wid).get("recipe", "") == "amadou", "the fungus has one recipe: fungus tinder")
	_hold_last("chert_flake")
	for i in 7:
		tick(5000)
		r = authority.request_swing(1, _fire_at(wid))
	check(r.get("completed", false) and authority.count_item(1, "amadou") == 2, "a flake and pounding make 2 fungus tinder from one fungus")
	# Catch an ember from a burning fire.
	var f := Fires.make_fire(at + Vector3(2, 0, 0))
	f["stage"] = "fuel"
	f["burn_h"] = 1.0
	var burning := entities.add(f, true)
	_stand(at + Vector3(2, 0, -1.0))
	var cold := Fires.make_fire(at + Vector3(2, 0, -2.0))
	var cold_id := entities.add(cold, true)
	_select("amadou")
	r = authority.request_place(1, "", {"kind": "entity", "id": cold_id})
	check(not r.get("ok", true), "an unlit fire gives no ember")
	r = authority.request_place(1, "", {"kind": "entity", "id": burning})
	check(r.get("action", "") == "catch_ember" and authority.count_item(1, "smouldering_amadou") == 1 and authority.count_item(1, "amadou") == 1, "fungus tinder catches an ember from a burning fire")
	# Light laid tinder with it, no drill.
	_select("smouldering_amadou")
	r = authority.request_place(1, "", {"kind": "entity", "id": cold_id})
	check(not r.get("ok", true) and authority.count_item(1, "smouldering_amadou") == 1, "the ember needs tinder laid first")
	cold = entities.get_entity(cold_id)
	cold["tinder"] = {"material": "birch_bark", "condition": "retted"}
	cold["stage"] = "laid"
	r = authority.request_place(1, "", {"kind": "entity", "id": cold_id})
	check(r.get("lit", false) and str(entities.get_entity(cold_id)["stage"]) != "laid" and authority.count_item(1, "smouldering_amadou") == 0, "smouldering fungus tinder lights laid tinder without a drill")
	# Embers go out over game time.
	_select("amadou")
	authority.request_place(1, "", {"kind": "entity", "id": burning})
	check(authority.count_item(1, "smouldering_amadou") == 1, "a second ember caught")
	clock.hours += float(Embers.ember_cfg()["hours"]) + 0.1
	authority.cure_now()
	check(authority.count_item(1, "smouldering_amadou") == 0, "a carried ember burns out after its hours")
	entities.remove(burning)
	entities.remove(cold_id)
	# Sealing (Block's decision): unsealed bark containers leak; pitch seals them.
	var top := _top_target(site + Vector3i(4, 0, 0))
	_stand(Vector3(site.x + 4.5, site.y + 1, site.z + 1.5))
	var made := {}
	for with_pitch in [false, true]:
		_clear_inv()
		_give_raw("birch_bark", "birch_bark", "retted", 2)
		authority.give_stack(1, Quality.make_stack("root_lashing", 2))
		if with_pitch:
			authority.give_stack(1, Quality.make_stack("spruce_pitch", 1))
		_select("birch_bark")
		var w := authority.request_place(1, "", top)
		var cwid: int = w.get("id", -1)
		authority.request_craft_choose(1, cwid, "bark_container")
		_hold_last("chert_flake")
		var rr := _work_until_done(cwid)
		var cst: Dictionary = rr.get("output", {})
		made[with_pitch] = cst
		check(rr.get("completed", false) and cst.get("item", "") == "bark_container" and authority.count_item(1, "spruce_pitch") == 0,
			"a bark container %s" % ("sealed with pitch" if with_pitch else "without pitch skips the sealing step"))
	check(not bool(made[false].get("sealed", false)) and bool(made[true].get("sealed", false)), "only the pitched container is sealed")
	var leaky: Dictionary = made[false].duplicate(true)
	var tight: Dictionary = made[true].duplicate(true)
	leaky["water_l"] = 1.0
	tight["water_l"] = 1.0
	Sealing.leak(leaky, 5.0)
	Sealing.leak(tight, 5.0)
	check(_approx(float(leaky.get("water_l", 0.0)), 1.0 - 5.0 * Sealing.leak_rate("bark_container")) and _approx(float(tight["water_l"]), 1.0), "an unsealed container leaks over game hours; a sealed one doesn't")
	Sealing.leak(leaky, 100.0)
	check(not leaky.has("water_l"), "left long enough, an unsealed container runs dry")
	check(Inventory.label(made[false]).contains("leaks") and not Inventory.label(made[true]).contains("leaks"), "the label says which ones leak")
	# Sealing at any time (Block): right-click with pitch seals a carried container.
	_clear_inv()
	var unsealed: Dictionary = made[false].duplicate(true)
	unsealed["water_l"] = 1.0
	authority.give_stack(1, unsealed)
	authority.give_stack(1, Quality.make_stack("spruce_pitch", 1))
	_select("spruce_pitch")
	var sr := authority.request_place(1, "", top)
	check(sr.get("action", "") != "seal", "aimed at the ground, pitch doesn't seal (it can still be laid as stock)")
	sr = authority.request_place(1, "", {})
	var held = Inventory.get_slot(authority.inventory(1), _addr_of("bark_container"))
	check(sr.get("action", "") == "seal" and held != null and bool(held.get("sealed", false)) and authority.count_item(1, "spruce_pitch") == 0, "pitch seals a container you already made")
	# Every primitive container leaks until sealed: a tub set down too.
	var tub := Quality.make_stack("bark_tub")
	tub["water_l"] = 3.0
	var vid := entities.add({"type": "vessel", "pos": at + Vector3(4, 0, 0), "stack": tub, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	clock.hours += 2.0
	authority.cure_now()
	var vst: Dictionary = entities.get_entity(vid)["stack"]
	check(_approx(WaterContainers.water_l(vst), 3.0 - 2.0 * Sealing.leak_rate("bark_tub")), "a bark tub set down leaks too (%s left)" % Units.volume(WaterContainers.water_l(vst)))
	authority.give_stack(1, Quality.make_stack("spruce_pitch", 2))
	_select("spruce_pitch")
	_stand(at + Vector3(4, 0, -1.0))
	sr = authority.request_place(1, "", {"kind": "entity", "id": vid})
	check(sr.get("action", "") == "seal" and bool(entities.get_entity(vid)["stack"].get("sealed", false)) and authority.count_item(1, "spruce_pitch") == 0, "pitch seals a tub where it stands (2 pitch)")
	entities.remove(vid)
	authority.survival_frozen = false
	_clear_inv()


func _test_m4_fire_hardening(site: Vector3i) -> void:
	print("-- M4 fire-hardening: a digging stick's point in the embers")
	var fc := GameData.fire_cfg()
	authority.survival_frozen = true
	_clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	var f := Fires.make_fire(at)
	f["stage"] = "fuel"
	f["burn_h"] = 1.0
	var id := entities.add(f, true)
	f = entities.get_entity(id)
	var ds := Quality.make_stack("digging_stick_basic")
	ds["q"] = 40.0
	Durability.init(ds)
	var max0 := Durability.max_of(ds)
	authority.give_stack(1, ds)
	_select("digging_stick_basic")
	var r := authority.request_place(1, "", _fire_at(id))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("embers"), "an open flame is refused (%s)" % r.get("reason", ""))
	f["stage"] = "embers"
	f["stage_h"] = 0.0
	r = authority.request_place(1, "", _fire_at(id))
	check(r.get("action", "") == "harden" and FireHardening.list(f).size() == 1 and authority.count_item(1, "digging_stick_basic") == 0, "on embers its point goes in to harden")
	authority.survived_until = clock.hours
	_pass_hours(float(fc["harden_minutes"]) / 60.0 * 0.5)
	r = authority.request_interact(1, _fire_at(id))
	var back = Inventory.get_slot(authority.inventory(1), _addr_of("digging_stick_basic"))
	check(r.get("outcome", "") == "hardening" and back != null and not FireHardening.is_hardened(back) and float(back.get("harden_h", 0.0)) > 0.0,
		"taken off halfway, it isn't hardened yet but keeps its progress")
	authority.request_place(1, "", _fire_at(id))
	_pass_hours(float(fc["harden_minutes"]) / 60.0 * 0.5 + 0.02)
	check(" ".join(Fires.describe(f)).contains("hardened"), "the fire says it's done (%s)" % FireHardening.describe(f))
	r = authority.request_interact(1, _fire_at(id))
	back = Inventory.get_slot(authority.inventory(1), _addr_of("digging_stick_basic"))
	check(r.get("outcome", "") == "hardened" and FireHardening.is_hardened(back), "after about %d minutes in all it is fire-hardened" % roundi(float(fc["harden_minutes"])))
	if back == null:
		entities.remove(id)
		return
	check(_approx(float(back["q"]), 40.0 + float(fc["harden_q_bonus"])), "a hardened point scores %d higher (%.0f)" % [roundi(float(fc["harden_q_bonus"])), float(back["q"])])
	check(Durability.max_of(back) > max0 and int(back["dur"]) == Durability.max_of(back), "and lasts longer (%d uses, was %d)" % [Durability.max_of(back), max0])
	check(Inventory.label(back).contains("fire-hardened"), "its label says so (%s)" % Inventory.label(back))
	r = authority.request_place(1, "", _fire_at(id))
	check(not r.get("ok", true), "a hardened point isn't hardened twice")
	check(not FireHardening.is_hardened(Crafting.repaired(back, 0.1)), "re-edging carves the hardened wood away")
	# Left too long, it chars.
	var ds2 := Quality.make_stack("digging_stick_improvised")
	ds2["q"] = 30.0
	Durability.init(ds2)
	authority.give_stack(1, ds2)
	_select("digging_stick_improvised")
	f["stage"] = "embers"
	f["stage_h"] = 0.0
	authority.request_place(1, "", _fire_at(id))
	_pass_hours(float(fc["char_minutes"]) / 60.0 + 0.02)
	r = authority.request_interact(1, _fire_at(id))
	var burnt = Inventory.get_slot(authority.inventory(1), _addr_of("digging_stick_improvised"))
	check(r.get("outcome", "") == "charred" and burnt != null and float(burnt["q"]) < 30.0 and not FireHardening.is_hardened(burnt),
		"left past %d minutes the point chars and loses quality" % roundi(float(fc["char_minutes"])))
	entities.remove(id)
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_resin_glue(site: Vector3i) -> void:
	print("-- M4 spruce resin: scraping, pitch, gluing a hafted head")
	authority.survival_frozen = true
	_clear_inv()
	var sc: Dictionary = GameData.item("spruce_resin")["scrape"]
	# Scrape a standing spruce.
	var tree := {}
	for t in entities.of_type("tree"):
		if t["species"] == "spruce":
			tree = t
			break
	check(not tree.is_empty(), "the forest has spruces")
	if tree.is_empty():
		return
	var tp: Vector3 = tree["pos"]
	_stand(tp + Vector3(0.8, 0, 0))
	var tt := {"kind": "entity", "id": int(tree["id"])}
	_hold_last("chert_flake")
	var r := {}
	for i in int(sc["swings"]):
		tick(5000)
		r = authority.request_swing(1, tt)
	check(r.get("completed", false) and authority.count_item(1, "spruce_resin") == 1, "%d flake swings scrape a lump of resin off a spruce" % int(sc["swings"]))
	for i in int(sc["swings"]) * (int(sc["per_tree"]) - 1):
		tick(5000)
		authority.request_swing(1, tt)
	tick(5000)
	r = authority.request_swing(1, tt)
	check(authority.count_item(1, "spruce_resin") == int(sc["per_tree"]) and not r.get("ok", true), "%d lumps a tree, then it's bare (%s)" % [int(sc["per_tree"]), r.get("reason", "")])
	clock.hours += float(sc["regrow_hours"]) + 0.1
	check(Resin.left(authority, tree) == 1, "a scraped spruce weeps another lump after %d game hours" % int(sc["regrow_hours"]))
	var birch_err := ""
	for t in entities.of_type("tree"):
		if t["species"] == "pine":
			_stand((t["pos"] as Vector3) + Vector3(0.8, 0, 0))
			tick(5000)
			birch_err = str(authority.request_swing(1, {"kind": "entity", "id": int(t["id"])}).get("reason", ""))
			break
	check(birch_err != "" and authority.count_item(1, "spruce_resin") == int(sc["per_tree"]), "other trees give no resin")
	# Pitch: resin + wood ash, only beside a fire.
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	authority.give(1, "wood_ash", 1)
	_select("spruce_resin")
	var w := authority.request_place(1, "", _top_target(site))
	var wid: int = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "spruce_pitch").get("ok", false), "resin laid down can become spruce pitch")
	_hold_last(ToolDefs.HAND)
	tick(5000)
	r = authority.request_swing(1, _fire_at(wid))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("fire"), "warming the resin needs a fire beside it (%s)" % r.get("reason", ""))
	var f := Fires.make_fire(at + Vector3(1.0, 0, 0))
	f["stage"] = "embers"
	var fid := entities.add(f, true)
	r = _work_until_done(wid)
	check(r.get("completed", false) and authority.count_item(1, "spruce_pitch") == 2 and authority.count_item(1, "wood_ash") == 0,
		"beside embers, 2 resin and 1 wood ash make 2 spruce pitch")
	entities.remove(fid)
	# Gluing is an optional hafting step that raises quality.
	var qs := []
	for glued in [false, true]:
		_clear_inv()
		var head := Quality.make_stack("stone_axe_head")
		head["q"] = 60.0
		var hf := Quality.make_stack("haft")
		hf["q"] = 60.0
		var cd := Quality.make_stack("cordage")
		cd["q"] = 60.0
		authority.give_stack(1, head)
		authority.give_stack(1, hf)
		authority.give_stack(1, cd)
		if glued:
			authority.give(1, "spruce_pitch", 1)
		authority.give(1, "chert_flake", 1)   # carves the socket
		# Put together in the hands (Block, 2026-12-26).
		var done: Dictionary = load("res://tests/hand_join_helper.gd").make(self, authority, "hafted_stone_axe")
		qs.append(float(done.get("output", {}).get("q", -1.0)))
		if glued:
			check(authority.count_item(1, "spruce_pitch") == 0, "the glue step uses the pitch")
	check(qs[0] > 0.0 and qs[1] > qs[0], "a head glued with pitch makes a better axe (%.1f vs %.1f unglued)" % [qs[1], qs[0]])
	check(qs[0] > 0.0, "without pitch the glue step is skipped and the axe is still made")
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_stone_knife(site: Vector3i) -> void:
	print("-- M4 stone knife: a flake in a handle")
	authority.survival_frozen = true
	_clear_inv()
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z - 0.5))
	var top := _top_target(site)
	_give_raw("stick", "birch", "seasoned", 1)
	var fl := Quality.make_stack("chert_flake")
	fl["q"] = 70.0
	Durability.init(fl)
	authority.give_stack(1, fl)
	var cd := Quality.make_stack("cordage")
	cd["q"] = 50.0
	authority.give_stack(1, cd)
	authority.give(1, "spruce_pitch", 1)
	check(Crafting.choose(Crafting.make_workpiece(Quality.make_stack("stick"), Vector3.ZERO, "ground"), "stone_knife").contains("in your hands"),
		"a stone knife is put together in the hands, not on a laid stick (Block, 2026-12-26)")
	_hold_last("stone_hand_axe")   # carves the handle, so the flake to seat is the q70 one
	var r: Dictionary = load("res://tests/hand_join_helper.gd").make(self, authority, "stone_knife")
	var knife: Dictionary = r.get("output", {})
	var w := {}
	var wid := -1
	check(r.get("completed", false) and knife.get("item", "") == "stone_knife", "carve a handle, slot it, seat a flake, glue and bind: a stone knife (q %.0f)" % float(knife.get("q", -1)))
	check(authority.count_item(1, "chert_flake") == 0 and authority.count_item(1, "cordage") == 0 and authority.count_item(1, "spruce_pitch") == 0,
		"the flake, cordage and pitch are used up")
	if knife.is_empty():
		return
	check(knife["state"]["parts"][0]["material"] == "chert" and _approx(float(knife["state"]["parts"][0]["q"]), 70.0), "the blade keeps the flake's quality")
	check(Durability.max_of(Quality.make_stack("stone_knife")) > Durability.max_of(Quality.make_stack("chert_flake")), "a knife lasts longer than a bare flake")
	check(Crafting.strike_seconds({"tool": "carve", "seconds": 1.0}, "stone_knife", 50.0) < Crafting.strike_seconds({"tool": "carve", "seconds": 1.0}, "chert_flake", 50.0),
		"it carves faster than a bare flake")
	check(Gathering.can_strip("stone_knife") and Firewood.kindles("stick") and ToolDefs.tool_data("stone_knife").has("kindle"), "it also peels bark and shaves kindling")
	# Worn: retouch it in the handle, or swap in a new flake.
	var kst = Inventory.get_slot(authority.inventory(1), _addr_of("stone_knife"))
	kst["dur"] = 5
	var q_before := float(kst["q"])
	var opts := GameData.recipes_for_input("stone_knife")
	check(opts.has("reedge_stone_knife") and opts.has("reflake_stone_knife"), "a worn knife can be retouched or get a new flake")
	var fresh := Quality.make_stack("chert_flake")
	fresh["q"] = 90.0
	Durability.init(fresh)
	authority.give_stack(1, fresh)
	_select("stone_knife")
	w = authority.request_place(1, "", top)
	wid = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "reflake_stone_knife").get("ok", false), "choose to swap the flake")
	_hold_last(ToolDefs.HAND)
	r = _work_until_done(wid, 20)
	var nk: Dictionary = r.get("output", {})
	check(r.get("completed", false) and _approx(float(nk["state"]["parts"][0]["q"]), 90.0) and int(nk["dur"]) == Durability.max_of(nk),
		"a fresh flake (q 90) goes into the old handle, at full durability (q %.1f, was %.1f; the old glue is gone)" % [float(nk.get("q", -1)), q_before])
	var poor := Quality.make_stack("chert_flake")
	poor["q"] = 30.0
	check(float(Crafting.replaced(nk, "cutting_edge", {"chert_flake": [poor]}, [])["q"]) < float(Crafting.replaced(nk, "cutting_edge", {"chert_flake": [fresh]}, [])["q"]),
		"the new flake's quality sets the blade's: a poor flake makes a poorer knife")
	check(authority.count_item(1, "chert_flake") == 0, "the new flake is used")
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_foraging_plants() -> void:
	print("-- M4 foraging: wild plants and regrowth")
	authority.survival_frozen = true
	_clear_inv()
	var by := {}
	for pe in entities.of_type("plant"):
		if PlantGrowth.ready(pe, clock.hours):
			by[pe["species"]] = (by.get(pe["species"], []) as Array) + [pe]
	for sp in GameData.plants_cfg("species"):
		if str(GameData.plant(sp)["where"]) in ["under_beech", "under_crab_apple", "under_wild_cherry"]:
			continue   # beeches grow only in the wildwood, south of the first map (smoke_wildwood counts these)
		if str(GameData.plant(sp)["where"]) == "floodplain":
			continue   # the flood meadows lie outside the first map (smoke_floodplain counts these)
		if str(GameData.plant(sp)["where"]).begins_with("sea_"):
			continue   # sea plants grow only on a sea coast, never in the test world: smoke_sea_life checks them
		if str(GameData.plant(sp).get("where", "")) in ["moor", "moor_wet", "fen", "bog", "bog_pool", "moor_taiga"]:
			continue   # grow only on a granite dome or in a fen, beyond the test world's first map: tests/smoke_moor.gd and smoke_fen.gd count them
		if str(GameData.plant(sp).get("where", "")) in ["taiga", "taiga_wet"]:
			continue   # the taiga lies far north of the first map: tests/smoke_taiga.gd counts them
		if str(GameData.plant(sp).get("where", "")) in ["stump", "farmed"]:
			continue   # shoots come up only on a felled stump, farmed shellfish only where a player sets them out, never generated: tests/smoke_stump_shoots.gd and smoke_sea_life.gd check them
		check((by.get(sp, []) as Array).size() > 5, "%s grows in the world (%d patches)" % [GameData.plant(sp)["name"], (by.get(sp, []) as Array).size()])
	if not by.has("ramps"):
		return
	var rp: Dictionary = by["ramps"][0]
	_stand(rp["pos"])
	var tgt := {"kind": "entity", "id": int(rp["id"])}
	var r := authority.request_interact(1, tgt)
	check(r.get("action", "") == "gather" and authority.count_item(1, "ramps") == 3 and Gathering.plant_picked(rp), "E on ramps gathers 3; the patch is picked")
	r = authority.request_interact(1, tgt)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("grows back") and authority.count_item(1, "ramps") == 3, "a picked patch gives nothing (%s)" % r.get("reason", ""))
	authority.cure_now()
	var days := float(GameData.plant("ramps")["regrow_days"])
	clock.hours += days * 24.0 - 1.0
	authority.cure_now()
	check(Gathering.plant_picked(rp), "still picked an hour before its %d days are up" % roundi(days))
	clock.hours += 1.1
	authority.cure_now()
	check(not Gathering.plant_picked(rp), "after %d game days it has grown back" % roundi(days))
	# The first ramps may have spoiled over those days (M4 spoilage), so count
	# only what this picking adds.
	var had := authority.count_item(1, "ramps")
	r = authority.request_interact(1, tgt)
	check(authority.count_item(1, "ramps") == had + 3, "and gives 3 ramps again")
	# Nettle tops: boil them first.
	check(Survival.refuse_eat(authority.vitals(1), "nettle_tops").contains("boil"), "raw nettle tops sting: boil them first")
	check(Survival.refuse_eat(authority.vitals(1), "nettle_tops_boiled") == "" and Boiling.boils("nettle_tops"), "boiled nettle tops are food")
	_clear_inv()
	authority.survival_frozen = false


func _test_m4_cattail() -> void:
	print("-- M4 foraging: cattail roots dug in the shallows")
	authority.survival_frozen = true
	_clear_inv()
	var ct: Dictionary = {}
	for pe in entities.of_type("plant"):
		if pe["species"] == "cattail" and PlantGrowth.ready(pe, clock.hours):
			ct = pe
			break
	check(not ct.is_empty(), "cattails stand at the stream edge")
	if ct.is_empty():
		return
	# In the water: a block deep, or the shallow ring's water over a bed half block (question 920).
	var p_ct: Vector3 = ct["pos"]
	check(world.get_micro(floori(p_ct.x * 2.0), floori((p_ct.y + 0.05) * 2.0), floori(p_ct.z * 2.0)) == VoxelDefs.WATER,
		"they stand in the water, rooted in the stream bed")
	_stand(ct["pos"])
	check(PlayerSurvival.water_depth(authority, 1) > 0.0, "reaching them means wading in (water %s deep)" % Units.length(PlayerSurvival.water_depth(authority, 1)))
	var tgt := {"kind": "entity", "id": int(ct["id"])}
	var r := authority.request_interact(1, tgt)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("digging stick"), "E can't pull them: the roots need digging (%s)" % r.get("reason", ""))
	_hold_last("chert_flake")
	tick(5000)
	r = authority.request_swing(1, tgt)
	check(not r.get("ok", true), "a flake doesn't dig")
	_hold_last("digging_stick_improvised")
	var need := Gathering.dig_plant_swings(ct, "digging_stick_improvised")
	for i in need:
		tick(5000)
		r = authority.request_swing(1, tgt)
	check(r.get("completed", false) and authority.count_item(1, "cattail_root") == 2 and Gathering.plant_picked(ct),
		"%d swings with an improvised digging stick dig out 2 cattail roots" % need)
	check(Gathering.dig_plant_swings(ct, "digging_stick_refined") <= need, "a better digging stick needs no more swings")
	r = authority.request_interact(1, tgt)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("grows back"), "a dug stand needs time to grow back")
	check(Uprooting.wants(ct, "digging_stick_improvised"), "the digging stick can now grub the dug stand out for good (Uprooting)")
	_clear_inv()
	authority.survival_frozen = false


func _test_plant_growth() -> void:
	print("-- plant growth stages, cattail heights, natural spread, grass looks")
	authority.survival_frozen = true
	_clear_inv()
	var hours := clock.hours
	var by := {}
	for pe in entities.of_type("plant"):
		by[pe["species"]] = (by.get(pe["species"], []) as Array) + [pe]
	var sown := 0
	for ge in world.generated_entities:
		if ge["type"] == "plant" and ge.has("sown_h"):
			sown += 1
	check(sown > 100, "part of a new world's plants start young (%d)" % sown)
	# Every stage of every species has its look, in two variants.
	var missing := PackedStringArray()
	for sp in GameData.plants_cfg("species"):
		for stg in GameData.plant(sp).get("stages", PlantGrowth.DEFAULT_STAGES):
			if str(stg[0]) == str(GameData.plant(sp).get("hidden_stage", "")):
				continue   # a mushroom out of season shows nothing (question 2020)
			if BlockTextures.entity_variants("plant.%s_%s" % [sp, stg[0]]) < 2:
				missing.append("%s_%s" % [sp, stg[0]])
	check(missing.is_empty(), "every plant stage has two look variants (missing: %s)" % ", ".join(missing))
	# A young patch can't be gathered yet, and is ready once it has grown.
	var yp: Dictionary = {}
	for pe in by.get("nettle", []):
		if PlantGrowth.ready(pe, hours) and not Gathering.plant_picked(pe):
			yp = pe
			break
	if not yp.is_empty():
		yp["sown_h"] = hours - 10.0   # sown as a young patch 10 game hours ago
		check(PlantGrowth.stage(yp, hours) == "young", "a young patch shows a young stage (%s)" % PlantGrowth.stage(yp, hours))
		_stand(yp["pos"])
		var left := (1.0 - PlantGrowth.growth(yp, hours)) * float(GameData.plant("nettle")["regrow_days"]) * 24.0
		check(PlantGrowth.ready(yp, hours + left + 0.1), "it's ready once it has grown (%.0f game hours)" % left)
		var tops := authority.count_item(1, "nettle_tops")
		var r := authority.request_interact(1, {"kind": "entity", "id": int(yp["id"])})
		check(r.get("ok", false) and r.get("young", false) and authority.count_item(1, "nettle_stalks") == 0 and authority.count_item(1, "nettle_tops") == tops + 1,
			"a young nettle patch gives a little tender food (1 nettle top) but no stalks (Q67; %s)" % r.get("reason", ""))
		check(Gathering.plant_picked(yp), "the young patch then grows back from the start")
		yp.erase("sown_h")
		yp.erase("picked_h")
		var greens := []
		for sp in GameData.plants_cfg("species"):
			if GameData.plant(sp).has("young_gives"):
				greens.append(sp)
		greens.sort()
		check(greens == ["dandelion", "nettle", "ramps"], "only young greens give food early (%s)" % str(greens))
	# Picking starts the patch over; it passes through its stages to flowering.
	var np: Dictionary = {}
	for pe in by.get("nettle", []):
		if PlantGrowth.ready(pe, hours) and not Gathering.plant_picked(pe):
			np = pe
			break
	if not np.is_empty():
		var e: Dictionary = np.duplicate()
		e["picked_h"] = hours
		var grow := float(GameData.plant("nettle")["regrow_days"]) * 24.0
		check(PlantGrowth.stage(e, hours + 1.0) == "young" and PlantGrowth.stage(e, hours + grow * 0.8) == "mature"
			and PlantGrowth.stage(e, hours + grow * 1.5) == "flowering", "a picked nettle grows back young, then grown, then flowers")
		check(PlantGrowth.height(e, hours + 1.0) < PlantGrowth.height(e, hours + grow), "it grows taller as it regrows")
	# Cattails: each stand grows to 2-3 m and flowers only past 2 m.
	var lo := 9.0
	var hi := 0.0
	var early_flower := 0
	for pe in by.get("cattail", []):
		var fh := PlantGrowth.full_height(pe)
		lo = minf(lo, fh)
		hi = maxf(hi, fh)
		for t in [0.0, 12.0, 48.0, 96.0, 160.0, 240.0]:
			if PlantGrowth.stage(pe, hours + t) == "flowering" and PlantGrowth.height(pe, hours + t) < 2.0:
				early_flower += 1
	check(lo >= 2.0 and hi <= 3.0 and hi - lo > 0.5, "cattails grow to between %s and %s (each stand its own height)" % [Units.length(lo), Units.length(hi)])
	check(early_flower == 0, "no cattail flowers before it passes 2 m")
	if not (by.get("cattail", []) as Array).is_empty():
		var c: Dictionary = (by["cattail"][0] as Dictionary).duplicate()
		c["picked_h"] = hours
		var grow := float(GameData.plant("cattail")["regrow_days"]) * 24.0
		check(PlantGrowth.stage(c, hours + 1.0) == "shoot" and PlantGrowth.height(c, hours + 1.0) < 1.0, "a dug cattail comes back as a low shoot")
		check(PlantGrowth.ready(c, hours + grow) and PlantGrowth.height(c, hours + grow) < PlantGrowth.full_height(c),
			"its roots can be dug again before it reaches full height")
		check(PlantGrowth.stage(c, hours + grow * 3.0) == "flowering" and PlantGrowth.height(c, hours + grow * 3.0) >= 2.0, "a full-grown cattail flowers")
	# Natural spread: nettles grow in colonies, not one to a 7-block cell.
	var near := 0
	var nets: Array = by.get("nettle", [])
	for a in nets:
		for b in nets:
			if a != b and (a["pos"] as Vector3).distance_to(b["pos"]) < 3.5:
				near += 1
				break
	check(float(near) / maxf(1.0, nets.size()) > 0.6, "most nettles have another within %s: they grow in colonies (%d of %d)" % [Units.length(3.5), near, nets.size()])
	# Tall grass grows in swaths, in four clump shapes, some with seed heads.
	var dmin := 1.0
	var dmax := 0.0
	var models := {}
	var seeds := 0
	for z in range(0, 256, 4):
		for x in range(0, 256, 4):
			var ld := TallGrass.local_density(world.world_seed, x, z)
			dmin = minf(dmin, ld)
			dmax = maxf(dmax, ld)
			if TallGrass.stand_y(world, x, z) >= 0:
				models[TallGrass.model_at(world.world_seed, x, z)] = true
				if TallGrass.seeds_at(world.world_seed, x, z):
					seeds += 1
	check(dmax - dmin > 0.3, "tall grass is thick in places and thin in others (%.2f-%.2f)" % [dmin, dmax])
	var nm := (TallGrass.cfg()["models"] as Array).size()
	check(models.size() == nm and seeds > 20, "all %d grass clump shapes grow (%d), and some stands carry seed heads (%d)" % [nm, models.size(), seeds])
	# Tussock and short turf are one clump at two heights, so they share a
	# shape and are drawn together (the tufts rework, Block, 2026-12-20).
	var shapes := TallGrassView.shape_names().size()
	check(TallGrassView.make_meshes().size() == shapes and shapes <= nm + 1 and TallGrassView.model_shapes().size() == nm + 1,
		"one tuft mesh per clump shape the %d grass shapes and the seeded stand use (%d)" % [nm, shapes])
	var pack_ok := TallGrassView.pack_mesh(String(TallGrass.cfg().get("seeded_mesh", ""))) != null
	for gm in TallGrass.cfg()["models"]:
		pack_ok = pack_ok and TallGrassView.pack_mesh(String((gm as Dictionary).get("mesh", ""))) != null
	check(pack_ok, "every grass shape loads its model from Block's tall grass pack")
	# Spreading over time (decided by Block): grown patches near a player seed
	# young stands close by, up to a crowding limit.
	var parent: Dictionary = {}
	for pe in by.get("nettle", []):
		if PlantGrowth.ready(pe, hours) and not Gathering.plant_picked(pe):
			parent = pe
			break
	if not parent.is_empty():
		_stand(parent["pos"])
		var old_ids := {}
		for o in entities.of_type("plant"):
			old_ids[int(o["id"])] = true
		var before := entities.of_type("plant").size()
		var made := 0
		var rounds: Array = []
		for i in 40:
			clock.hours += 0.1
			var m := PlantSpread.seed_plants(authority, 24.0 * 30.0)
			rounds.append(m)
			made += m
		var kids: Array = entities.of_type("plant").filter(func(o): return o.has("spread_born") and not old_ids.has(int(o["id"])))
		check(made > 0 and kids.size() == made and entities.of_type("plant").size() == before + made, "grown plants near the player seed new stands (%d)" % made)
		var kid: Dictionary = kids[0] if not kids.is_empty() else {}
		check(not kid.is_empty() and not PlantGrowth.ready(kid, clock.hours) and kid.has("sown_h"),
			"a new stand starts young and can't be picked yet (%s)" % (PlantGrowth.stage(kid, clock.hours) if not kid.is_empty() else "none"))
		var early := int(rounds[0]) + int(rounds[1]) + int(rounds[2])
		var late := int(rounds[37]) + int(rounds[38]) + int(rounds[39])
		check(late < early, "seeding slows as the ground fills up and gets crowded (%d at first, %d later)" % [early, late])
		var same := 0
		for k in kids:
			var kp: Vector3 = k["pos"]
			var top := world.ground_block(floori(kp.x), floori(kp.y - 0.05), floori(kp.z))   # under the stand (half-height blocks too)
			var wet := world.get_block(floori(kp.x), floori(kp.y), floori(kp.z)) == VoxelDefs.WATER
			if (top == VoxelDefs.GRASS or top == VoxelDefs.CLAY or top == VoxelDefs.SAND or top == VoxelDefs.GRAVEL or wet):
				same += 1
		check(same == kids.size(), "new stands root on ground like their parents' (%d of %d)" % [same, kids.size()])
		var far := 0
		for k in kids:
			var near_p := false
			for pid in authority.players:
				if Vector2((k["pos"] as Vector3).x - authority.players[pid]["pos"].x, (k["pos"] as Vector3).z - authority.players[pid]["pos"].z).length() <= float(PlantSpread.cfg()["near_player_m"]) + 8.0:
					near_p = true
			if not near_p:
				far += 1
		check(far == 0, "plants only spread near a player")
		for k in kids:
			entities.remove(int(k["id"]))
	# Grass creeps back onto bare dirt beside it; laid sod roots into grass.
	var gs := _find_flat_site(150, 60)
	check(gs != Vector3i(-1, -1, -1), "found a grass site for creeping grass")
	if gs != Vector3i(-1, -1, -1):
		world.take_growth_edits()
		world.set_block(gs.x, gs.y, gs.z, VoxelDefs.DIRT)
		world.set_block(gs.x + 2, gs.y, gs.z, VoxelDefs.CUT_SOD)
		PlantSpread.note_edits(authority)
		check(authority.grass["bare"].has(Vector2i(gs.x, gs.z)), "opened ground is noted for grass to creep back")
		PlantSpread.creep_grass(authority, 1.0)
		check(world.get_block(gs.x + 2, gs.y, gs.z) == VoxelDefs.CUT_SOD, "fresh sod is still cut sod")
		clock.hours += float(PlantSpread.cfg()["sod_root_hours"]) + 1.0
		PlantSpread.creep_grass(authority, 24.0 * 30.0)
		check(world.get_block(gs.x, gs.y, gs.z) == VoxelDefs.GRASS and world.get_block(gs.x + 2, gs.y, gs.z) == VoxelDefs.GRASS,
			"bare dirt beside grass turns to grass, and laid sod roots in")
		check(TallGrass.at_block(authority, Vector3i(gs.x, gs.y, gs.z)) < 0.2 or TallGrass.stand_y(world, gs.x, gs.z) < 0,
			"tall grass grows in from nothing on the new grass")

		authority.grass["spread_h"] = clock.hours - float(PlantSpread.cfg()["check_hours"]) * 2.0
		PlantSpread.step(authority)
		check(float(authority.grass["spread_h"]) > clock.hours - float(PlantSpread.cfg()["check_hours"]), "spreading runs on its game-time schedule")
		var saved := TallGrass.from_save(TallGrass.to_save(authority.grass))
		check(saved.has("bare") and float(saved["spread_h"]) == float(authority.grass["spread_h"]), "spreading state survives a save")
	_clear_inv()
	authority.survival_frozen = false


func _test_review_fixes() -> void:
	print("-- review fixes: data reload, fire radius, log names, units, F1 help")
	var gd_methods := []
	for m in (load("res://scripts/data/game_data.gd") as GDScript).get_script_method_list():
		gd_methods.append(m["name"])
	check(gd_methods.has("reload_data") and not gd_methods.has("reload"),
		"GameData loads its files with reload_data(), not reload() (a built-in Script method)")
	check(GameData.reload_data() and GameData.errors().is_empty(), "reload_data() reads the data files again without errors")
	TallGrass.cfg()["clear_to_place"] = false   # as the setup left it (the reload read it back in)

	check(float(GameData.fire_cfg()["radius_m"]) <= EntityManager.BUCKET, "the fire's heat radius fits the nearby-entity lookup")
	var db: Dictionary = GameData._db().duplicate(true)
	db["fire"]["radius_m"] = EntityManager.BUCKET + 1.0
	var errs: Array[String] = []
	GameData._validate_fire(db, errs)
	check(errs.any(func(t: String) -> bool: return t.contains("radius_m")), "a fire radius past EntityManager.BUCKET fails validation")

	var lg := {"type": "log", "species": "oak", "condition": "punky", "length": 3.0, "radius": 0.15}
	var txt := TreeLogic.describe(lg)
	check(txt.contains("Rotting") and not txt.contains(", rotting"), "a log names its condition (%s)" % txt)

	var was_us := Units.imperial()
	Units.set_imperial(false, false)
	var m_warm := SpawnPanel.warmth_label(5.0)
	var m_help := InventoryPanel.empty_help()
	Units.set_imperial(true, false)
	var us_warm := SpawnPanel.warmth_label(5.0)
	var us_help := InventoryPanel.empty_help()
	Units.set_imperial(was_us, false)
	check(m_warm.ends_with("+5 °C") and us_warm.ends_with("+9 °F"), "the F6 warmth stand-in follows the units setting (%s / %s)" % [m_warm, us_warm])
	check(m_help == us_help and not m_help.contains(" m ") and not m_help.contains(" ft "), "the inventory help carries no units of its own (sizes are in the field guide; question 2710)")

	var help_text: String = (load("res://scripts/ui/hud.gd") as GDScript).get_script_constant_map().get("HELP", "")
	check(help_text.contains("tinder bundle") and help_text.contains("fire drill") and help_text.contains("Cook"),
		"the F1 help explains laying, lighting and cooking on a fire")


func _test_m3_survival() -> void:
	print("-- M3 survival meters")
	var saved_inv: Dictionary = authority.inventory(1).duplicate(true)
	var saved_pos: Vector3 = authority.players[1]["pos"]
	var saved_hours := clock.hours
	var sv := Survival.cfg("climate")
	check(not sv.is_empty() and not Survival.cfg("respawn").is_empty(), "data/survival.json loaded")

	# Climate.
	check(_approx(Survival.air_c(float(sv["coldest_hour"])), float(sv["night_min_c"])), "coldest at %.1f h: %.1f °C" % [float(sv["coldest_hour"]), Survival.air_c(float(sv["coldest_hour"]))])
	check(_approx(Survival.air_c(48.0 + float(sv["warmest_hour"])), float(sv["day_max_c"])), "warmest at %.1f h: %.1f °C (any day)" % [float(sv["warmest_hour"]), float(sv["day_max_c"])])
	check(Survival.air_c(2.0) < 5.0 and Survival.air_c(13.0) > 10.0, "early spring: near freezing at night (%.1f), about 12 by day (%.1f)" % [Survival.air_c(2.0), Survival.air_c(13.0)])
	check(absf(Survival.air_c(23.999) - Survival.air_c(24.0)) < 0.05, "no jump at midnight")

	# Night 1: dangerous, not lethal, unless you get soaked.
	var idle := _sim(42.0, 13.0, 0.0)
	var walk := _sim(42.0, 13.0, 0.35)
	var warm := _sim(42.0, 13.0, 0.0, 0.0, 10.0)
	var soaked := _sim(44.0, 11.0, 0.0, 100.0)
	report["night_core_idle_walk_warm"] = [snappedf(idle[0]["core"], 0.1), snappedf(walk[0]["core"], 0.1), snappedf(warm[0]["core"], 0.1)]
	check(idle[1] == "" and float(idle[0]["core"]) < 33.0 and float(idle[0]["core"]) > 29.0, "a night in the open, idle: moderate hypothermia by dawn (%.1f °C), not death" % float(idle[0]["core"]))
	check(walk[1] == "" and float(walk[0]["core"]) > float(idle[0]["core"]) + 2.0, "keeping moving keeps you warmer (%.1f °C)" % float(walk[0]["core"]))
	check(float(warm[0]["core"]) > 36.5, "+10 °C of warmth (the fire/shelter hook) keeps you warm all night")
	check(soaked[1] == "hypothermia", "soaked through on a night in the open, idle: you die of hypothermia")
	# Wetness follows how much of you is in the water.
	var soaked_m := float(Survival.cfg("wetness")["soaked_depth_m"])
	check(Survival.wet_cap(0.0) == 0.0 and Survival.wet_cap(0.25) < 25.0, "ankle-deep water barely wets you (%d)" % roundi(Survival.wet_cap(0.25)))
	check(Survival.wet_cap(0.5) > Survival.wet_cap(0.25) and Survival.wet_cap(0.5) < 50.0, "knee-deep wets you more (%d)" % roundi(Survival.wet_cap(0.5)))
	check(_approx(Survival.wet_cap(soaked_m * 0.5), 50.0), "half-way to chest height: half soaked")
	check(_approx(Survival.wet_cap(soaked_m), 100.0) and _approx(Survival.wet_cap(3.0), 100.0), "chest-deep or over your head: soaked")
	var vw := Survival.new_vitals()
	for i in 30:
		Survival.step(vw, Survival.STEP_HOURS, {"air_c": 10.0, "water_depth_m": 0.25})
	var ankle := float(vw["wet"])
	for i in 30:
		Survival.step(vw, Survival.STEP_HOURS, {"air_c": 10.0, "water_depth_m": 1.0})
	var waist := float(vw["wet"])
	for i in 30:
		Survival.step(vw, Survival.STEP_HOURS, {"air_c": 10.0, "water_depth_m": 0.25})
	check(_approx(ankle, Survival.wet_cap(0.25), 0.5) and _approx(waist, Survival.wet_cap(1.0), 0.5), "in the water you soak up to the depth's level (ankle %d, waist %d)" % [roundi(ankle), roundi(waist)])
	check(float(vw["wet"]) < waist and float(vw["wet"]) >= Survival.wet_cap(0.25) - 0.01, "back in shallow water you dry down toward its level, not below")
	var day_wet := _sim(36.0, 4.0, 0.0, 40.0)
	check(float(day_wet[0]["wet"]) < 1.0 and float(day_wet[0]["core"]) > 36.0, "wet legs dry in a spring afternoon")
	var a := _sim(30.0, 10.0, 0.5)
	var b := _sim(30.0, 10.0, 0.5)
	check(var_to_str(a[0]) == var_to_str(b[0]), "stepping is deterministic")

	# Drain rates.
	var day := _sim(32.0, 24.0, 0.0, 0.0, 15.0)
	check(float(day[0]["water"]) < 60.0 and float(day[0]["water"]) > 30.0, "a day without drinking: thirsty (%d%%)" % roundi(float(day[0]["water"])))
	check(float(day[0]["kcal"]) < 2600.0 and float(day[0]["kcal"]) > 1500.0, "a day without eating, from the full start, leaves you short of Hungry, nowhere near starving (%d kcal left; burn lowered after the M6 playtest and again by Block, 2026-12-19, full start)" % roundi(float(day[0]["kcal"])))
	check(float(day[0]["awake"]) > 24.0 and Survival.rest_name(day[0]) == "Exhausted", "a day awake: exhausted")

	# The authority steps in fixed game minutes: chunked == one jump.
	authority.survival_frozen = false
	authority.debug_warmth_c = 0.0
	_stand(saved_pos)
	authority.debug_refill(1)
	authority.survived_until = clock.hours
	authority.survive_now()
	var v0: Dictionary = authority.vitals(1).duplicate(true)
	var t0 := authority.survived_until
	for i in 10:
		clock.hours += 0.5
		authority.survive_now()
	var chunked := var_to_str(authority.vitals(1))
	authority.players[1]["vitals"] = v0.duplicate(true)
	authority.survived_until = t0
	authority.survive_now()   # one 5 h jump
	check(chunked == var_to_str(authority.vitals(1)), "ten half-hour updates give exactly one five-hour update")
	check(float(authority.vitals(1)["water"]) < float(v0["water"]), "hydration drained over 5 game hours")
	# The tick catches a long jump up a little each frame (the 2026-12-19 bug
	# test: a time skip's 48 hours of meter steps held one frame over a
	# second); it ends where the jump at once does.
	var at_once := var_to_str(authority.vitals(1))
	authority.players[1]["vitals"] = v0.duplicate(true)
	authority.survived_until = t0
	authority.survive_now(0)
	var first_call := authority.survived_until - t0
	var calls := 1
	while authority.survive_k > 0 and calls < 1000:
		authority.survive_now(0)
		calls += 1
	check(first_call > 0.0 and first_call < 1.0 and calls > 5, "a budgeted catch-up does a part each call (%d calls for 5 h)" % calls)
	check(at_once == var_to_str(authority.vitals(1)), "and ends with exactly the meters of the jump at once")

	# Work counts as exertion.
	authority.debug_refill(1)
	authority.players[1]["active_until"] = clock.hours + 1.0
	var kcal0: float = authority.vitals(1)["kcal"]
	clock.hours += 0.5
	authority.survive_now()
	var worked: float = kcal0 - float(authority.vitals(1)["kcal"])
	authority.debug_refill(1)
	authority.players[1]["active_until"] = -1.0
	kcal0 = authority.vitals(1)["kcal"]
	clock.hours += 0.5
	authority.survive_now()
	check(worked > kcal0 - float(authority.vitals(1)["kcal"]) + 10.0, "working burns more food than resting (%.0f vs %.0f kcal in half an hour)" % [worked, kcal0 - float(authority.vitals(1)["kcal"])])

	# Effects: speed, sprint, crafting.
	authority.debug_refill(1)
	_clear_inv()
	check(authority.craft_mods(1).is_empty() and _approx(_body_speed(), 1.0), "rested and warm: no penalties")
	authority.vitals(1)["awake"] = 30.0
	var mods := authority.craft_mods(1)
	check(mods.size() == 1 and _approx(float(mods[0]), 0.85), "30 h awake: crafting quality x0.85 (got %s)" % str(mods))
	check(authority.body_summary(1).contains("exhausted"), "the craft panel names why (%s)" % authority.body_summary(1))
	var wp := Crafting.make_workpiece(Gathering.stack_of("stick", "oak", "deadwood", 1), Vector3.ZERO, "wood")
	check(Crafting.choose(wp, "basic_digging_stick") == "", "a stick laid on wood can become a basic digging stick")
	var fresh_q: float = Crafting.output_stack(wp, {}, "chert_flake", 50.0)["q"]
	var tired_q: float = Crafting.output_stack(wp, {}, "chert_flake", 50.0, mods)["q"]
	check(tired_q < fresh_q - 3.0, "an exhausted crafter makes a worse digging stick (%.0f vs %.0f)" % [tired_q, fresh_q])
	authority.debug_refill(1)
	authority.vitals(1)["core"] = 31.5
	check(authority.speed_factor(1) < 0.8 and not authority.can_sprint(1), "moderate hypothermia: slow (x%.2f), no sprinting" % authority.speed_factor(1))
	authority.debug_refill(1)
	for g in Survival.GROUPS:
		authority.vitals(1)["groups"][g] = 10.0
	check(Survival.comfort_c(authority.vitals(1)) > float(Survival.cfg("body")["comfort_c"]), "low fat: you feel the cold sooner")
	check(authority.speed_factor(1) < 1.0, "few greens: a little slower")

	# Eating.
	authority.debug_refill(1)
	authority.vitals(1)["kcal"] = 500.0
	authority.debug_give_stack(1, Quality.make_stack("cattail_root", 10))
	_select("cattail_root")
	var r := authority.request_eat(1, "")
	check(r.get("ok", false) and _approx(float(authority.vitals(1)["kcal"]), 600.0) and _have("cattail_root") == 9, "eating a cattail root: +100 kcal, one fewer")
	authority.request_place(1, "", {})
	check(_have("cattail_root") == 9, "a quick right click with food selected doesn't eat it: held, it does (EatHold; Block, 2026-12-28)")
	var ate := 1
	while authority.request_eat(1, "").get("ok", false):
		ate += 1
	check(ate == 7 and _have("cattail_root") == 3, "the stomach holds about 7 roots, then you're full")
	clock.hours += 2.0
	authority.survive_now()
	check(authority.request_eat(1, "").get("ok", false), "after digesting for a while you can eat again")
	check(float(Survival.food_of("meat_cooked")["kcal"]) > float(Survival.food_of("meat_raw")["kcal"]), "cooked food gives more than raw")
	check("\n".join(Quality.describe(Quality.make_stack("fish_raw"))).contains("kcal"), "inspecting food shows what it gives")
	check(not authority.request_eat(1, "back:0").get("ok", false), "you can't eat a basket")

	# Water: drinking and wading.
	var wc := _find_water_column()
	check(wc.x >= 0, "found the stream")
	if wc.x >= 0:
		var feet_y := world.ground_height_at(wc.x + 0.5, wc.z + 0.5, wc.y + 3.0)
		var bank := Vector3(wc.x + 0.5, feet_y, wc.z + 0.5)
		_stand(bank)
		var cell := Vector3i(wc.x * 2, wc.y * 2 + 1, wc.z * 2)
		authority.debug_refill(1)
		authority.vitals(1)["water"] = 40.0
		tick(5000)
		r = authority.request_drink(1, cell)
		check(r.get("ok", false) and _approx(float(authority.vitals(1)["water"]), 50.0), "a sip of stream water: +10")
		check(not authority.request_drink(1, cell).get("ok", false), "sips are paced")
		tick(5000)
		check(not authority.request_drink(1, Vector3i(cell.x, cell.y + 6, cell.z)).get("ok", false), "you can't drink air")
		_stand(bank + Vector3(30, 0, 0))
		tick(5000)
		check(not authority.request_drink(1, cell).get("ok", false), "too far away to drink")
		_stand(bank)
		var depth := authority.water_depth(1)
		check(depth > 0.0 and depth <= 3.0, "standing in the stream: water %.2f m deep at your feet" % depth)
		authority.vitals(1)["wet"] = 0.0
		# Past the cold shock's first minutes (ColdWater, question 93722): with
		# the head under that long, the gasp would drown you first.
		authority.vitals(1)["cold_in_h"] = 1.0
		clock.hours += 0.25
		authority.survive_now()
		check(_approx(float(authority.vitals(1)["wet"]), Survival.wet_cap(depth), 0.5), "a quarter hour in %.2f m of water wets you to %d (%s)" % [depth, roundi(Survival.wet_cap(depth)), Survival.wet_name(authority.vitals(1))])
		_stand(bank + Vector3(0, 0.5, 0))
		check(_approx(authority.water_depth(1), maxf(0.0, depth - 0.5)), "standing 0.5 m higher, the water is 0.5 m shallower")
		_stand(Vector3(saved_pos.x, saved_pos.y, saved_pos.z))
		check(authority.water_depth(1) == 0.0, "on dry land: no water")
		check(not authority.request_sleep(1).get("ok", false), "you can't sleep in the water")
	_stand(saved_pos)

	# Sleep.
	authority.debug_refill(1)
	check(not authority.request_sleep(1).get("ok", false), "not exhausted: you can't sleep")
	authority.vitals(1)["awake"] = 10.0
	authority.vitals(1)["core"] = 34.0
	check(not authority.request_sleep(1).get("ok", false), "too cold to sleep")
	authority.vitals(1)["core"] = 37.0
	authority.debug_warmth_c = 15.0
	check(authority.request_sleep(1).get("ok", false) and _approx(clock.time_scale, 10.0), "sleep: time runs x10 while every player sleeps")
	check(not authority.request_swing(1, {"kind": "voxel", "micro": Vector3i.ZERO}).get("ok", false), "no working in your sleep")
	clock.hours += 4.0
	authority.survive_now()
	check(authority.vitals(1)["asleep"] and float(authority.vitals(1)["awake"]) < 1.0,
		"10 h of exhaustion is gone within 4 h asleep (at least a 16 h day's pace); you stay asleep past 0 h (Block, 2026-12-28)")
	clock.hours += 3.0
	authority.survive_now()
	check(authority.vitals(1)["asleep"] and float(authority.vitals(1)["awake"]) == 0.0 and _approx(clock.time_scale, 10.0),
		"3 more hours: still asleep at 0 h of exhaustion, time still runs fast")
	authority.vitals(1)["water"] = 0.0
	clock.hours += 0.1
	authority.survive_now()
	check(not authority.vitals(1)["asleep"] and not authority.vitals(1).has("sleep_from"),
		"rested but out of water: you wake and can't sleep on")
	authority.debug_refill(1)
	check(_approx(clock.time_scale, 1.0), "awake: time back to normal speed")
	# Six hours of sleep clear exhaustion, however much (Block, 2026-12-20).
	var full_h := float(Survival.cfg("fatigue")["full_rest_hours"])
	for from_h in [10.0, 30.0, 47.0]:
		var hrs := _hours_to_rest(from_h, 0.0)
		check(hrs <= full_h + 0.05 and (from_h < float(Survival.cfg("fatigue")["full_rest_floor_h"]) or hrs > full_h - 0.1),
			"%d h awake: rested after %.2f h asleep on the bare ground (%d h clears any amount)" % [int(from_h), hrs, int(full_h)])
	var halfway := _hours_to_rest(30.0, full_h * 0.5)
	check(halfway > 0.0 and halfway < full_h, "a sleep cut short clears its share, and lying down again picks it up (%.2f h more)" % halfway)
	authority.debug_warmth_c = 0.0
	authority.vitals(1)["awake"] = 30.0
	clock.hours = floorf(clock.hours / 24.0) * 24.0 + 24.0 + 20.0   # 20:00
	authority.survived_until = clock.hours
	check(authority.request_sleep(1).get("ok", false), "lie down at 20:00 in the open")
	clock.hours += 6.0   # to 02:00, near freezing
	authority.survive_now()
	check(not authority.vitals(1)["asleep"] and float(authority.vitals(1)["core"]) < 35.0, "asleep in the open at night, the cold wakes you")
	authority.request_wake(1)
	authority.debug_refill(1)
	authority.debug_warmth_c = 15.0
	authority.vitals(1)["awake"] = 47.99
	clock.hours += 0.1
	authority.survive_now()
	check(authority.vitals(1)["asleep"], "48 h awake: you collapse asleep")
	authority.request_wake(1)
	authority.debug_warmth_c = 0.0

	# Death and respawn.
	authority.debug_refill(1)
	authority.inventory(1)["hotbar"][2] = Quality.make_stack("hammerstone")
	var spawn: Vector3 = authority.players[1]["spawn"]
	var death_at := saved_pos + Vector3(3, 0, 3)
	death_at.y = world.ground_height_at(death_at.x, death_at.z, death_at.y + 3.0)
	_stand(death_at)
	var died := []
	var on_died := func(pid: int, cause: String, at: Vector3) -> void: died.append([pid, cause, at])
	authority.player_died.connect(on_died)
	authority.vitals(1)["core"] = 28.05
	clock.hours = floorf(clock.hours / 24.0) * 24.0 + 24.0 + 2.0
	authority.survived_until = clock.hours - 0.5
	authority.survive_now()
	check(died.size() == 1 and died[0][1] == "hypothermia", "core below 28 °C: death by hypothermia (%s)" % [died])
	check(Inventory.stacks(authority.inventory(1)).is_empty() and authority.inventory(1)["back"][0] == null, "you respawn with nothing")
	var left := {}
	for rem in entities.near(death_at, 3.0, Remains.TYPE):   # heaped beside your body (Remains; Block, question 95501)
		for st in Remains.gear(rem):
			left[st["item"]] = true
	check(left.has("hammerstone") and left.has("bark_basket"), "your things lie heaped by your body where you died (hammerstone, basket with its contents)")
	check((authority.players[1]["pos"] as Vector3).distance_to(spawn) < 0.01, "back at the spawn point")
	check(float(authority.vitals(1)["core"]) > 36.9 and int(authority.players[1]["deaths"]) == 1, "fresh body temperature after respawn")
	authority.vitals(1)["water"] = 0.0
	authority.vitals(1)["zero_water_h"] = 11.9
	authority.debug_warmth_c = 15.0
	clock.hours += 0.5
	authority.survive_now()
	check(died.size() == 2 and died[1][1] == "thirst", "12 h without water: death by thirst")
	authority.vitals(1)["kcal"] = 0.0
	authority.vitals(1)["starving_h"] = 71.9
	clock.hours += 0.5
	authority.survive_now()
	check(died.size() == 3 and died[2][1] == "starvation", "3 days starving: death by starvation")
	authority.player_died.disconnect(on_died)
	for id in entities.items_near(death_at, 2.0):
		entities.remove(id)
	for rem in entities.near(death_at, 3.0, Remains.TYPE):
		entities.remove(int(rem["id"]))

	# Saved with the player, and frozen meters don't move.
	authority.debug_refill(1)
	authority.vitals(1)["water"] = 33.0
	var d := authority.to_save()
	authority.vitals(1)["water"] = 90.0
	authority.from_save(d)
	check(_approx(float(authority.vitals(1)["water"]), 33.0) and d.has("survived_until"), "meters are saved with the player")
	authority.survival_frozen = true
	clock.hours += 3.0
	authority.survive_now()
	check(_approx(float(authority.vitals(1)["water"]), 33.0), "frozen meters (F6) don't change")
	authority.survival_frozen = false

	# Restore for the tests that follow.
	authority.debug_warmth_c = 0.0
	authority.debug_refill(1)
	authority.players[1]["inv"] = saved_inv
	_stand(saved_pos)
	clock.hours = saved_hours
	authority.survived_until = clock.hours
	clock.time_scale = 1.0


func _test_storage(site: Vector3i) -> void:
	print("-- Storage: baskets set down as grid storage (asked for by Block)")
	authority.survival_frozen = true
	_clear_inv()
	authority.inventory(1)["back"][0] = null
	check(SaveSystem.VERSION >= 14, "save version 14: the food stores' entities became grid storage")
	check(Storage.grid("storage_basket") == Vector2i(4, 4) and Storage.grid("grass_basket") == Vector2i(3, 2) and Storage.grid("bark_basket") == Vector2i(3, 2),
		"every container is a grid of slots (storage basket 4 x 4, baskets 3 x 2)")
	var top := _top_target(site)
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.2))
	# Woven grass basket: cut grass and grass twine.
	_give_raw("cut_grass", "grass", "fresh", 10)
	authority.give_stack(1, Quality.make_stack("cordage", 3))
	_select("cut_grass")
	var w := authority.request_place(1, "", top)
	var wid: int = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "grass_basket").get("ok", false), "cut grass can become a woven grass basket")
	_hold_last("chert_flake")
	var rr := _work_until_done(wid, 40)
	var inv := authority.inventory(1)
	check(rr.get("completed", false) and inv["back"][0] != null and inv["back"][0]["item"] == "grass_basket",
		"twined from grass and twine, the grass basket goes on your back")
	check(Inventory.pack(inv).size() == 6 and authority.count_item(1, "cut_grass") == 0 and authority.count_item(1, "cordage") == 0,
		"it holds 6 slots and used up 10 cut grass and 3 twine")
	# Coiled grass storage basket: too big to wear.
	_give_raw("cut_grass", "grass", "fresh", 24)
	authority.give_stack(1, Quality.make_stack("cordage", 6))
	_select("cut_grass")
	w = authority.request_place(1, "", top)
	wid = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "storage_basket").get("ok", false), "cut grass can become a coiled storage basket")
	_hold_last("chert_flake")
	rr = _work_until_done(wid, 40)
	check(rr.get("completed", false) and authority.count_item(1, "storage_basket") == 1, "coiled and stitched, the storage basket is made")
	var sb := _addr_of("storage_basket")
	check(authority.request_move(1, sb, "back:0").get("ok", true) == false, "the storage basket can't be worn on the back")
	# Set it down and open it.
	_select("storage_basket")
	var r := authority.request_place(1, "", top)
	var sid: int = r.get("id", -1)
	var se := entities.get_entity(sid)
	check(r.get("action", "") == "set_down_storage" and se.get("type", "") == "storage" and authority.count_item(1, "storage_basket") == 0,
		"right-click sets the storage basket down (%s)" % r.get("reason", ""))
	if se.is_empty():
		return
	r = authority.request_interact(1, _fire_at(sid))
	var v := authority.inventory_view(1)
	check(r.get("action", "") == "open_storage" and (v.get("store", []) as Array).size() == 16, "E opens it: 16 slots as store:0-15")
	check(not authority.inventory(1).has("store"), "the open storage is never written into the saved inventory")
	_give_raw("stick", "birch", "seasoned", 5)
	var from := _addr_of("stick")
	r = authority.request_move(1, from, "store:5", -1)
	check(r.get("ok", false) and Storage.contents(se)[5] != null and Storage.contents(se)[5]["count"] == 5 and authority.count_item(1, "stick") == 0,
		"drag a stack into any slot of the grid")
	r = authority.request_move(1, "store:5", "store:15", 2)
	check(r.get("ok", false) and int(Storage.contents(se)[15]["count"]) == 2 and int(Storage.contents(se)[5]["count"]) == 3, "split a stack within the grid")
	r = authority.request_quick_move(1, "store:15")
	check(r.get("ok", false) and authority.count_item(1, "stick") == 2 and Storage.contents(se)[15] == null, "shift-click takes a stack out")
	r = authority.request_quick_move(1, _addr_of("stick"))
	check(r.get("ok", false) and authority.count_item(1, "stick") == 0 and int(Storage.contents(se)[5]["count"]) == 5, "shift-click puts it back, topping up the stack")
	# Right-click an item onto the closed basket puts it in.
	authority.request_store_close(1)
	check(not authority.inventory_view(1).has("store"), "closing it hides its slots")
	_give_raw("cut_grass", "grass", "fresh", 4)
	_select("cut_grass")
	r = authority.request_place(1, "", _fire_at(sid))
	check(r.get("action", "") == "store" and authority.count_item(1, "cut_grass") == 0, "right-click puts the held stack in")
	# A big basket isn't carried full.
	authority.request_interact(1, _fire_at(sid))
	r = authority.request_store_take_up(1)
	check(not r.get("ok", true) and not entities.get_entity(sid).is_empty(), "a full storage basket has to be emptied first (%s)" % r.get("reason", ""))
	for i in 16:
		if Storage.contents(se)[i] != null:
			authority.request_quick_move(1, "store:%d" % i)
	r = authority.request_store_take_up(1)
	check(r.get("ok", false) and entities.get_entity(sid).is_empty() and authority.count_item(1, "storage_basket") == 1, "emptied, it is picked up")
	# The worn basket set down keeps its contents and comes back full.
	_clear_inv()
	_give_raw("stick", "birch", "seasoned", 3)
	_into_basket("stick")
	r = authority.request_move(1, "back:0", "hotbar:0")
	check(r.get("ok", false) and Inventory.used_slots(authority.inventory(1)["hotbar"][0]) == 1, "the grass basket comes off your back with the sticks inside")
	authority.request_select(1, 0)
	r = authority.request_place(1, "", top)
	var gid: int = r.get("id", -1)
	check(r.get("action", "") == "set_down_storage" and Storage.used(entities.get_entity(gid)) == 1, "set down, it keeps what was in it")
	authority.request_interact(1, _fire_at(gid))
	_stand(at + Vector3(0, 0, -6.0))
	check(not authority.inventory_view(1).has("store"), "walking away closes it")
	_stand(at + Vector3(0, 0, -1.2))
	authority.request_interact(1, _fire_at(gid))
	_give_raw("stick", "birch", "seasoned", 2)
	authority.give_stack(1, Quality.make_stack("bark_basket"))
	var bb := _addr_of("bark_basket")
	r = authority.request_move(1, bb, "store:5")
	check(r.get("ok", false), "an empty basket can be stored inside another")
	r = authority.request_store_take_up(1)
	check(r.get("ok", false) and authority.count_item(1, "grass_basket") == 1 and entities.get_entity(gid).is_empty(), "a small basket is picked up full")
	var gb := Inventory.get_slot(authority.inventory(1), _addr_of("grass_basket")) as Dictionary
	check(Inventory.used_slots(gb) == 2, "with its contents still inside (%d slots used)" % Inventory.used_slots(gb))
	authority.survival_frozen = false


## Work a steps recipe to the end, holding the tool each stage asks for.
func _work_steps(wid: int, n := 60) -> Dictionary:
	var r := {}
	var tools := {"carve": "chert_flake", "drive": "wooden_mallet", "": "chert_flake"}
	for i in n:
		var e := entities.get_entity(wid)
		if e.is_empty():
			return r
		_hold_last(tools.get(str(Crafting.current_stage(e).get("tool", "")), "chert_flake"))
		tick(5000)
		authority.request_craft_orient(1, wid, Workpieces.APPLY)   # yes to an optional step it can do
		r = authority.request_swing(1, _fire_at(wid))
		if r.get("completed", false):
			return r
	return r


## Work a steps workpiece to the end with the right tool for each stage.
func _work_any(wid: int, n := 80) -> Dictionary:
	var r := {}
	var tools := {"carve": "chert_flake", "drive": "wooden_mallet", "knap": "hammerstone", "chop": "stone_hand_axe", "": "chert_flake"}
	for i in n:
		var e := entities.get_entity(wid)
		if e.is_empty():
			return r
		_hold_last(tools.get(str(Crafting.current_stage(e).get("tool", "")), "chert_flake"))
		tick(5000)
		authority.request_craft_orient(1, wid, Workpieces.APPLY)   # yes to an optional step it can do
		r = authority.request_swing(1, _fire_at(wid))
		if r.get("completed", false):
			return r
	return r


## Hold R: stroke the map in hand until it is marked (or a stroke fails).
func _mark_map() -> Dictionary:
	var r := {}
	for i in 20:
		tick(1000)
		r = authority.request_map_stroke(1)
		if not r.get("ok", false) or r.get("action", "") == "map_update":
			return r
	return r


func _test_offhand_and_maps(site: Vector3i) -> void:
	print("-- Off-hand slot, two-handed work and Stone Age maps")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the map tests")
	authority.survival_frozen = true
	_clear_inv()
	var inv := authority.inventory(1)
	authority.inventory(1)["back"][0] = Quality.make_stack("bark_basket")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z - 0.7))
	# --- data
	var tiers: Dictionary = GameData.maps_cfg("tiers")
	check(tiers.keys().size() == 4 and GameData.errors().is_empty(), "four Stone Age map tiers load from data/maps.json with no data errors")
	var all_made := true
	for iid in tiers:
		if not GameData.recipes().has(iid) or str(GameData.recipe(iid)["output"]) != iid:
			all_made = false
	check(all_made, "every map tier has a recipe")
	check(Maps.side_for("map_bark", 90.0) > Maps.side_for("map_bark", 20.0) and Maps.side_for("map_stone", 100.0) < Maps.side_for("map_bound", 0.0) + 1.0,
		"a better map covers more, and higher tiers cover more (bark q20 %s, q90 %s)" % [Maps.side_for("map_bark", 20.0), Maps.side_for("map_bark", 90.0)])
	check(Maps.is_live("map_slab") and Maps.is_live("map_bark") and not Maps.is_live("map_stone") and not Maps.is_live("map_bound"),
		"the birch bark sheet and the thin wooden slab work as live minimaps (bark since Block's 2026-12-20 ask)")
	check(Hands.two_handed("map_stone") and Hands.two_handed("map_bound") and not Hands.two_handed("map_bark") and not Hands.two_handed("map_slab"),
		"stone and bound maps take both hands; bark and the slab are one-handed (they go in the map slot)")
	check(Maps.player_color(1) != Maps.player_color(2), "each player's arrow has its own colour")
	# --- the off-hand slot
	check(inv.has("offhand") and Inventory.valid_address(inv, "offhand:0") and not Inventory.addresses(inv).has("offhand:0"),
		"every inventory has an off-hand slot, kept out of crafting's areas")
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("chert_flake")
	var w0 := authority.carry_kg(1)
	var r := authority.request_offhand_swap(1)
	check(r.get("ok", false) and Hands.offhand(authority, 1) != null and Hands.offhand(authority, 1)["item"] == "chert_flake" and Inventory.held(inv) == null,
		"F moves the held flake into the off-hand")
	check(_approx(authority.carry_kg(1), w0), "what the off-hand holds still weighs")
	authority.give_stack(1, Quality.make_stack("wooden_spade"))
	_select("wooden_spade")
	r = Hands.swap(authority, 1)
	check(not r.get("ok", true) and Hands.offhand(authority, 1)["item"] == "chert_flake", "a two-handed spade can't go in the off-hand (%s)" % r.get("reason", ""))
	check(Inventory.move(inv, Inventory.selected_addr(inv), "offhand:0") != "", "a drag can't put a two-handed tool in the off-hand either")
	# Two-handed work is refused while the off-hand is full.
	_hold("digging_stick_basic")
	inv["offhand"][0] = Quality.make_stack("chert_flake")
	tick(5000)
	r = authority.request_swing(1, _top_target(site))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("both hands"), "digging with a digging stick needs the off-hand empty (%s)" % r.get("reason", ""))
	var trees := entities.within_xz(Vector3(site), 60.0, ["tree"])
	if not trees.is_empty():
		var tr: Dictionary = trees[0]
		_stand((tr["pos"] as Vector3) + Vector3(0.9, 0, 0))
		_hold("stone_hand_axe")
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": int(tr["id"]), "position": tr["pos"]})
		check(not r.get("ok", true) and str(r.get("reason", "")).contains("both hands"), "felling with a hand axe needs the off-hand empty (%s)" % r.get("reason", ""))
		_stand(Vector3(site.x + 0.5, site.y + 1, site.z - 0.7))
	inv["offhand"][0] = null
	_hold("digging_stick_basic")
	tick(5000)
	r = authority.request_swing(1, _top_target(site))
	check(r.get("ok", false), "with the off-hand empty the digging stick works again (%s)" % r.get("reason", ""))
	# --- crafting the four maps
	_clear_inv()
	var top := _top_target(site)
	var make := func(item: String, material: String, cond: String, recipe: String) -> Dictionary:
		if material == "":
			authority.give_stack(1, Quality.make_stack(item))
		else:
			_give_raw(item, material, cond, 1)
		_select(item)
		var wp := authority.request_place(1, "", top)
		var wid: int = wp.get("id", -1)
		if not authority.request_craft_choose(1, wid, recipe).get("ok", false):
			return {"chosen": false}
		return _work_any(wid)
	r = make.call("chert_nodule", "granite", "sound", "map_stone")
	check(r.get("completed", false) and authority.count_item(1, "map_stone") == 1, "a flat granite cobble chipped with a hammerstone becomes a crude stone map")
	r = make.call("birch_bark", "birch_bark", "dry", "map_bark")
	check(r.get("completed", false) and _addr_of("map_bark") != "", "a sheet of birch bark becomes a bark map")
	authority.give_stack(1, Quality.make_stack("cordage", 4))
	authority.give_stack(1, Quality.make_stack("ochre_powder", 1))
	r = make.call("plank", "oak", "seasoned", "map_slab")
	var slab_q := float(r.get("output", {}).get("q", 0.0))
	check(r.get("completed", false) and _addr_of("map_slab") != "" and bool(r.get("output", {}).get("ochre", false)),
		"a plank, a cord and ochre make a wooden slab map with ochre accents (q %.0f)" % slab_q)
	_give_raw("plank", "oak", "seasoned", 3)
	authority.give_stack(1, Quality.make_stack("pole", 1))
	r = make.call("plank", "oak", "seasoned", "map_bound")
	check(r.get("completed", false) and authority.count_item(1, "map_bound") == 1 and authority.count_item(1, "plank") == 0,
		"four planks bound to a pole spine with cord make a bound wooden map")
	# --- marking a map by hand (hold R)
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(me)
	authority.update_player_facing(1, 0.7)
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("map_bark"))
	_select("map_bark")
	tick(5000)
	r = authority.request_map_stroke(1)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("sharp edge"), "marking bark needs a sharp edge carried (%s)" % r.get("reason", ""))
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("map_bark")
	inv["offhand"][0] = Quality.make_stack("chert_flake")
	tick(5000)
	r = authority.request_map_stroke(1)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("both hands"), "marking a map needs the off-hand free (%s)" % r.get("reason", ""))
	inv["offhand"][0] = null
	r = authority.request_map_stroke(1)
	check(r.get("ok", false) and r.get("action", "") == "map_stroke" and Maps.work_progress(authority, 1) > 0.0, "holding R starts marking, stroke by stroke")
	r = _mark_map()
	var st: Dictionary = Inventory.held(inv)
	var pg := Maps.current_page(st)
	check(r.get("action", "") == "map_update" and int(r.get("cells", 0)) > 10 and bool(pg["anchored"]),
		"after its strokes the bark map is marked round you (%d cells)" % int(r.get("cells", 0)))
	check(_approx(float(pg["side"]), Maps.side_for("map_bark", float(st["q"]))) and _approx(float(pg["c"][0]), roundf(me.x)),
		"the page is laid out round where you first mark it, sized by quality (%s)" % Units.length(float(pg["side"]), 0))
	var v := Maps.view(authority, 1, Inventory.selected_addr(inv))
	var arrows: Array = v.get("arrows", [])
	check(arrows.size() == 1 and _approx(float(arrows[0]["yaw"]), 0.7) and arrows[0]["color"] == Maps.player_color(1) and not bool(arrows[0]["now"]),
		"your arrow is recorded where you stood, facing your way, in your colour")
	var bark_n := int(Maps.tier_cfg("map_bark")["cells"])
	check(int(v.get("known", 0)) == int(r.get("cells", -1)) and (v["grid"] as PackedByteArray).size() == bark_n * bark_n,
		"the view shows every marked cell on a %d x %d page" % [bark_n, bark_n])
	# Moving more than a step restarts the action; off the page a bark map
	# lays its next page by itself (Block, question 2802); a stone map fails.
	r = authority.request_map_stroke(1)
	_stand(me + Vector3(400, 0, 0))
	tick(1000)
	r = authority.request_map_stroke(1)
	check(r.get("action", "") == "map_stroke" and _approx(Maps.work_progress(authority, 1), 1.0 / float(Maps.tier_cfg("map_bark")["strokes"])), "walking off mid-way starts the marking again")
	var bark_side := float(Maps.current_page(Inventory.held(inv))["side"])
	_stand(me + Vector3(bark_side * 0.5 + 40.0, 0, 0))
	tick(1000)
	r = _mark_map()
	var bst: Dictionary = Inventory.held(inv)
	var pg2 := Maps.current_page(bst)
	check(r.get("action", "") == "map_update" and Maps.page_count(bst) == 2 and int(Maps.data(bst)["page"]) == 1
		and _approx(float(pg2["c"][0]), float(Maps.page(bst, 0)["c"][0]) + bark_side) and _approx(float(pg2["c"][1]), float(Maps.page(bst, 0)["c"][1])),
		"off the edge the bark map lays its next page beside the first and turns to it (%s)" % r.get("reason", ""))
	var stone := Quality.make_stack("map_stone")
	Maps.record(authority, 1, stone, me, 0.0)
	check(Maps.record(authority, 1, stone, me + Vector3(2000, 0, 0), 0.0) == -1, "a stone map's one page ends at its edge")
	_stand(me)
	r = _mark_map()
	check(int(Maps.data(Inventory.held(inv))["page"]) == 0, "back where you started, marking turns it back to the first page")
	# Bark fades; stone doesn't.
	var hours0 := clock.hours
	clock.hours += 21.0 * 24.0
	v = Maps.view(authority, 1, Inventory.selected_addr(inv))
	check(int(v["faded"]) > 0 and int(v["known"]) == 0, "after three weeks the scratches on bark have faded away")
	clock.hours = hours0
	# --- the live slab in the map slot (Block, 2026-12-22: not the off-hand)
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("map_slab"))
	_select("map_slab")
	r = authority.request_offhand_swap(1)
	check(r.get("ok", false) and r.get("action", "") == "map_slot" and inv["offhand"][0] == null and Maps.minimap_view(authority, 1).is_empty() == false,
		"F puts the slab map in the map slot, not the off-hand, and it shows as a minimap")
	var trap_id := entities.add({"type": "trap", "item": "snare", "pos": me + Vector3(3, 0, 2)})
	authority.players[1].erase("map_live_at")
	Maps.step_live(authority)
	v = Maps.minimap_view(authority, 1)
	var live_arrow := false
	for ar in v.get("arrows", []):
		if int(ar["pid"]) == 1 and bool(ar["now"]):
			live_arrow = true
	check(bool(v["live"]) and live_arrow and int(v["known"]) > 10, "it marks the ground by itself and your arrow is live (%d cells)" % int(v.get("known", 0)))
	var found_trap := false
	for m in v.get("marks", []):
		if str(m[2]) == "trap":
			found_trap = true
	check(found_trap, "a slab map marks your traps (and fires and storage) in sight")
	var k0 := int(v["known"])
	_stand(me + Vector3(30, 0, 0))
	Maps.step_live(authority)
	v = Maps.minimap_view(authority, 1)
	check(int(v["known"]) > k0 and _approx(float(v["arrows"][0]["x"]), me.x + 30.0), "walking on, it marks more and the arrow follows you")
	entities.remove(trap_id)
	# --- the bound map's pages turn by hand
	_clear_inv()
	_stand(me)
	authority.give_stack(1, Quality.make_stack("map_bound"))
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("map_bound")
	var addr := Inventory.selected_addr(inv)
	r = _mark_map()
	check(r.get("action", "") == "map_update", "the bound map's first page is marked")
	r = authority.request_map_page(1, addr, 1)
	st = Inventory.held(inv)
	check(r.get("ok", false) and int(Maps.data(st)["page"]) == 1 and not bool(Maps.current_page(st)["anchored"]), "turning to page 2 shows a blank page")
	_stand(me + Vector3(300, 0, 0))
	r = _mark_map()
	check(r.get("action", "") == "map_update" and Maps.page_count(st) == 4, "page 2 is laid out round the new place")
	authority.request_map_name(1, addr, "  East river  ")
	check(str(Maps.current_page(st)["name"]) == "East river", "a page can be named")
	r = authority.request_map_page(1, addr, -1)
	check(int(Maps.data(st)["page"]) == 0 and bool(Maps.current_page(st)["anchored"]), "and turned back to page 1, still marked")
	_test_map_answers(me)
	_clear_inv()


## Block's answers to questions 50, 70, 71, 73 and 74 (2026-12-16).
func _test_map_answers(me: Vector3) -> void:
	var inv := authority.inventory(1)
	_clear_inv()
	_stand(me)
	# Q71: higher tiers see further and take fewer strokes.
	var order := ["map_stone", "map_bark", "map_slab", "map_bound"]
	var scales := true
	for i in range(1, order.size()):
		var lo := Maps.tier_cfg(order[i - 1])
		var hi := Maps.tier_cfg(order[i])
		if float(hi["sight_m"]) <= float(lo["sight_m"]) or int(hi["strokes"]) > int(lo["strokes"]):
			scales = false
	check(scales, "each map tier marks further round you in no more strokes than the one below")
	# Q50: carving with a flake is one-handed; knapping, bows and spears take both hands.
	inv["offhand"][0] = Quality.make_stack("chert_flake")
	check(Hands.craft_reason(authority, 1, "chert_flake", "carve") == "" and Hands.craft_reason(authority, 1, "hammerstone", "knap") != "",
		"with the off-hand full you can still carve with a flake, but not knap")
	authority.give_stack(1, Quality.make_stack("bow"))
	authority.give_stack(1, Quality.make_stack("arrow", 3))
	_select("bow")
	tick(5000)
	var r := authority.request_throw(1, Vector3(1, 0, 0))
	check(Hands.two_handed("bow") and not r.get("ok", true) and str(r.get("reason", "")).contains("both hands"), "drawing a bow needs the off-hand empty (%s)" % r.get("reason", ""))
	authority.give_stack(1, Quality.make_stack("wooden_spear"))
	_select("wooden_spear")
	tick(5000)
	r = authority.request_throw(1, Vector3(1, 0, 0))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("both hands"), "throwing a spear needs the off-hand empty too")
	inv["offhand"][0] = null
	_clear_inv()
	# Q73: bark ages (blurs, cracks); a touch-up brings it back.
	var bark := Quality.make_stack("map_bark")
	bark["q"] = 60.0
	authority.give_stack(1, bark)
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("map_bark")
	_mark_map()
	var st: Dictionary = Inventory.held(inv)
	authority.players[1].erase("map_wear_hour")
	Maps.step_live(authority)
	check(st.has("worn_h") and _approx(Maps.made_q(st), 60.0), "a carried bark map starts ageing from when it's made")
	var h0 := clock.hours
	clock.hours += 10.0 * 24.0
	var per_day := float(Maps.tier_cfg("map_bark")["wear"]["q_per_day"])
	check(_approx(Maps.quality_now(authority, st), 60.0 - 10.0 * per_day) and Maps.wear_frac(authority, st) > 0.0,
		"after 10 days the bark map has lost quality (%.1f)" % Maps.quality_now(authority, st))
	authority.players[1].erase("map_wear_hour")
	Maps.step_live(authority)
	check(_approx(float(st["q"]), 60.0 - 10.0 * per_day) and Maps.describe(st).contains("Shift+R"), "the wear is written onto the map, and its details say how to touch it up")
	inv["offhand"][0] = Quality.make_stack("hammerstone")
	tick(5000)
	r = authority.request_map_touch(1)
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("both hands"), "touching up needs the off-hand free (%s)" % r.get("reason", ""))
	inv["offhand"][0] = null
	for i in 10:
		tick(1000)
		r = authority.request_map_touch(1)
		if not r.get("ok", false) or r.get("action", "") == "map_touch":
			break
	check(r.get("action", "") == "map_touch" and _approx(float(st["q"]), 60.0) and _approx(Maps.wear_frac(authority, st), 0.0),
		"a few strokes of touching up bring it back to the quality it was made at")
	r = authority.request_map_touch(1)
	check(not r.get("ok", true), "a clear map has nothing to touch up")
	clock.hours += 1000.0 * 24.0
	check(_approx(Maps.quality_now(authority, st), float(Maps.tier_cfg("map_bark")["wear"]["floor"])), "left for years it wears only down to its floor")
	clock.hours = h0
	_clear_inv()
	# Higher tiers don't age; dying while carrying them damages them for good.
	var slab := Quality.make_stack("map_slab")
	slab["q"] = 70.0
	authority.give_stack(1, slab)
	_select("map_slab")
	var sl: Dictionary = Inventory.held(inv)
	clock.hours += 60.0 * 24.0
	authority.players[1].erase("map_wear_hour")
	Maps.step_live(authority)
	check(_approx(float(sl["q"]), 70.0) and Maps.quality_now(authority, sl) == 70.0, "a slab map doesn't lose quality from age")
	clock.hours = h0
	var loss := float(Maps.tier_cfg("map_slab")["death_q_loss"])
	Maps.on_death(authority, 1)
	check(_approx(float(sl["q"]), 70.0 - loss) and _approx(Maps.made_q(sl), 70.0 - loss), "dying while carrying it costs it %.0f quality for good" % loss)
	tick(5000)
	r = authority.request_map_touch(1)
	check(not r.get("ok", true), "a slab map can't be touched up (it doesn't age)")
	# Q72 (Block): the slab and bound maps draw worn trails; stone and bark don't.
	check((Maps.tier_cfg("map_slab")["records"] as Array).has("trails") and (Maps.tier_cfg("map_bound")["records"] as Array).has("trails")
		and not (Maps.tier_cfg("map_bark")["records"] as Array).has("trails") and not (Maps.tier_cfg("map_stone")["records"] as Array).has("trails"),
		"only the slab and bound maps record worn trails")
	_clear_inv()
	var kept_wear: Dictionary = (authority.trails["wear"] as Dictionary).duplicate(true)
	authority.trails["wear"] = {}   # only the trail laid below, not the world's game trails
	var bare_w := Trails.stage_at("bare")
	var hard_w := Trails.stage_at("packed")
	for i in 14:
		authority.trails["wear"][Vector2i(floori(me.x) + 2 + i, floori(me.z) + 1)] = [hard_w + 5.0 if i < 7 else bare_w + 2.0, clock.hours]
	authority.trails["wear"][Vector2i(floori(me.x) - 9, floori(me.z) - 9)] = [bare_w + 2.0, clock.hours]   # one worn column: not a trail
	authority.trails["wear"][Vector2i(floori(me.x) - 3, floori(me.z) + 6)] = [Trails.stage_at("trodden") + 1.0, clock.hours]
	authority.trails["wear"][Vector2i(floori(me.x) - 4, floori(me.z) + 6)] = [Trails.stage_at("trodden") + 1.0, clock.hours]
	var slab2 := Quality.make_stack("map_slab")
	authority.give_stack(1, slab2)
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("map_slab")
	r = _mark_map()
	var sv := Maps.view(authority, 1, Inventory.selected_addr(inv))
	var tr: PackedByteArray = sv.get("tr", PackedByteArray())
	var n_tr := 0
	var n_hard := 0
	for b in tr:
		if b > 0:
			n_tr += 1
		if b == 2:
			n_hard += 1
	check(r.get("action", "") == "map_update" and tr.size() == int(sv["n"]) * int(sv["n"]) and n_tr >= 1 and n_tr <= 4 and n_hard >= 1,
		"marking a slab map draws the worn trail in sight, packed ground heavier (%d squares, %d packed)" % [n_tr, n_hard])
	var spg := Maps.current_page(Inventory.held(inv))
	var lone := Maps.cell_of(spg, floori(me.x) - 9 + 0.5, floori(me.z) - 9 + 0.5)
	var trod := Maps.cell_of(spg, floori(me.x) - 3 + 0.5, floori(me.z) + 6 + 0.5)
	check(tr[lone.y * int(sv["n"]) + lone.x] == 0 and tr[trod.y * int(sv["n"]) + trod.x] == 0, "a single worn spot or merely trodden grass is not drawn as a trail")
	authority.trails["wear"] = {}
	r = _mark_map()
	sv = Maps.view(authority, 1, Inventory.selected_addr(inv))
	n_tr = 0
	for b in (sv["tr"] as PackedByteArray):
		if b > 0:
			n_tr += 1
	check(n_tr == 0, "a trail that has grown over drops off the map at the next marking")
	for i in 14:
		authority.trails["wear"][Vector2i(floori(me.x) + 2 + i, floori(me.z) + 1)] = [bare_w + 2.0, clock.hours]
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("map_bark"))
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("map_bark")
	_mark_map()
	sv = Maps.view(authority, 1, Inventory.selected_addr(inv))
	check((sv.get("tr", PackedByteArray()) as PackedByteArray).is_empty(), "a bark map marked over the same trail shows none")
	authority.trails["wear"] = kept_wear


func _test_planks_and_frames(site: Vector3i) -> void:
	print("-- Woodworking for storage: wedges, mallet, split planks, plank box, pack frame")
	authority.survival_frozen = true
	_clear_inv()
	authority.inventory(1)["back"][0] = null
	var top := _top_target(site)
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z - 0.7))
	var make := func(item: String, material: String, cond: String, recipe: String) -> Dictionary:
		_give_raw(item, material, cond, 1)
		_select(item)
		var w := authority.request_place(1, "", top)
		var wid: int = w.get("id", -1)
		if not authority.request_craft_choose(1, wid, recipe).get("ok", false):
			return {"chosen": false}
		return _work_steps(wid)
	var r: Dictionary = make.call("billet", "oak", "seasoned", "wooden_wedge")
	check(r.get("completed", false) and authority.count_item(1, "wooden_wedge") == 4, "raw timber carves into 4 wooden wedges")
	r = make.call("billet", "oak", "seasoned", "wooden_mallet")
	check(r.get("completed", false) and authority.count_item(1, "wooden_mallet") == 1, "raw timber carves into a wooden mallet")
	check(ToolDefs.tool_data("wooden_mallet").has("drive"), "the mallet drives wedges")
	# A stroke with anything else takes the mallet out first (Block, 2026-12-28).
	_give_raw("billet", "oak", "seasoned", 1)
	_select("billet")
	var w := authority.request_place(1, "", top)
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, "plank")
	_hold_last("chert_flake")
	tick(5000)
	var rs := authority.request_swing(1, _fire_at(wid))
	check(rs.get("action", "") == "draw" and authority.held_tool(1)[0] == "wooden_mallet" and int(entities.get_entity(wid).get("hits", 0)) == 0,
		"driving the wedge needs a wooden mallet: the first stroke takes it out (%s)" % str(rs))
	r = _work_steps(wid)
	check(r.get("completed", false) and authority.count_item(1, "plank") == 2 and authority.count_item(1, "wooden_wedge") == 3,
		"with a mallet the timber splits into 2 planks, using up a wedge")
	for i in 2:
		r = make.call("billet", "oak", "seasoned", "plank")
	check(authority.count_item(1, "plank") == 6, "three timbers give 6 planks")
	authority.give_stack(1, Quality.make_stack("cordage", 4))
	_select("plank")
	w = authority.request_place(1, "", top)
	wid = w.get("id", -1)
	check(authority.request_craft_choose(1, wid, "plank_box").get("ok", false), "a plank can become a split-plank box")
	r = _work_steps(wid)
	check(r.get("completed", false) and authority.count_item(1, "plank_box") == 1 and authority.count_item(1, "plank") == 0,
		"6 planks lashed with 4 cordage make a plank box")
	_select("plank_box")
	r = authority.request_place(1, "", _top_target(site + Vector3i(2, 0, 0)))
	var be := entities.get_entity(int(r.get("id", -1)))
	check(r.get("action", "") == "set_down_storage" and Storage.contents(be).size() == 20 and Storage.grid("plank_box") == Vector2i(5, 4),
		"set down, the plank box is 5 x 4 storage")
	# Pack frame: a stick, 2 planks, 6 cordage; worn on the back.
	r = make.call("billet", "oak", "seasoned", "plank")
	authority.give_stack(1, Quality.make_stack("cordage", 6))
	r = make.call("stick", "birch", "green", "pack_frame")
	var inv := authority.inventory(1)
	check(r.get("completed", false) and inv["back"][0] != null and inv["back"][0]["item"] == "pack_frame" and Inventory.pack(inv).size() == 12,
		"the pack frame goes on your back with 12 slots (4 x 3)")
	authority.survival_frozen = false


func _fish_stacks() -> Array:
	var out := []
	for pair in Inventory.stacks(authority.inventory(1)):
		if pair[1]["item"] == "fish_raw":
			out.append(pair)
	return out


func _test_m4_spoilage(site: Vector3i) -> void:
	print("-- M4 spoilage and health")
	authority.survival_frozen = true
	_clear_inv()
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	authority.cure_now()
	check(is_equal_approx(Spoilage.temp_mult(20.0), 2.0 * Spoilage.temp_mult(10.0)) and Spoilage.temp_mult(-2.0) < 0.1,
		"warmth speeds spoiling (x%.2f at 20, x%.2f at 10), freezing almost stops it" % [Spoilage.temp_mult(20.0), Spoilage.temp_mult(10.0)])
	authority.give(1, "fish_raw", 2)
	var fs := _fish_stacks()
	check(fs.size() == 1 and Inventory.label(fs[0][1]).contains("(fresh,"), "fresh fish shows how long it keeps: %s" % Inventory.label(fs[0][1]) if fs.size() > 0 else "-")
	clock.hours += 1.0
	authority.cure_now()
	var f1 := Spoilage.frac(_fish_stacks()[0][1])
	var e1 := Spoilage.temp_mult(Survival.air_c(clock.hours - 0.5)) / float(Spoilage.def_of("fish_raw")["keeps_h"])
	check(absf(f1 - e1) < 0.003, "carried in a basket for a game hour, it uses %.3f of its fresh life (expected %.3f)" % [f1, e1])
	clock.hours += 5.0
	authority.cure_now()
	var f6 := Spoilage.frac(_fish_stacks()[0][1])
	check(f6 > 0.0 and f6 < 1.0, "after 6 game hours carried it is still fresh (%.2f of its fresh life used)" % f6)
	clock.hours += 30.0
	authority.cure_now()
	var st: Dictionary = _fish_stacks()[0][1]
	var lbl := Inventory.label(st)
	check(Spoilage.is_spoiling(st) and lbl.begins_with("Spoiled raw fish") and lbl.contains("%"), "a day and a half later it is spoiling: %s" % lbl)
	check(Spoilage.display_name(st, "Boar hide (fresh)") == "Spoiled boar hide", "a spoiling hide drops its \"(fresh)\" mark: %s" % Spoilage.display_name(st, "Boar hide (fresh)"))
	# Freshness decides stacking: a fresh fish doesn't join a spoiling stack on
	# its own, but merges by hand, averaging.
	authority.give(1, "fish_raw", 1)
	fs = _fish_stacks()
	check(fs.size() == 2, "a fresh fish goes into its own stack (%d fish stacks)" % fs.size())
	var avg := (Spoilage.frac(fs[0][1]) * int(fs[0][1]["count"]) + Spoilage.frac(fs[1][1]) * int(fs[1][1]["count"])) / 3.0
	var why := Inventory.move(authority.inventory(1), fs[1][0], fs[0][0])
	fs = _fish_stacks()
	check(why == "" and fs.size() == 1 and int(fs[0][1]["count"]) == 3 and absf(Spoilage.frac(fs[0][1]) - avg) < 0.001,
		"by hand they merge, and the freshness averages (%.2f)" % avg)
	# Eating it unboiled: less food, hungrier, and it costs health.
	var v := authority.vitals(1)
	v["health"] = 100.0
	v["stomach"] = 0.0
	v["kcal"] = 1000.0
	fs = _fish_stacks()
	fs[0][1]["spoil"] = 1.5
	var r := authority.request_eat(1, fs[0][0])
	# Since question 2024 it makes you ill some hours later (FoodPoisoning).
	var hl := float(Spoilage.cfg()["health_loss"]) * 0.5
	var spc: Array = v.get("ill", [])
	check(r.get("ok", false) and spc.size() == 1 and str(spc[0]["k"]) == "spoiled" and absf(float(spc[0]["d"]) - 0.5) < 0.001
		and absf(FoodPoisoning.health_per_dose("spoiled") * 0.5 - hl) < 0.01,
		"eating fish 50%% spoiled starts food poisoning that costs %d health" % roundi(hl))
	check(float(Survival.food_of("fish_raw")["kcal"]) * Spoilage.worth(fs[0][1]) < float(Survival.food_of("fish_raw")["kcal"]), "and gives less food")
	v.erase("ill")
	# Boiling saves it at lower quality; roasting doesn't.
	var be := {"item": "fish_boiled", "spoil": 1.5}
	Spoilage.on_cooked(be, true)
	var boiled := Spoilage.entry_stack(be)
	var re := {"item": "fish_cooked", "spoil": 1.5}
	Spoilage.on_cooked(re, false)
	var roasted := Spoilage.entry_stack(re)
	check(not Spoilage.is_spoiling(boiled) and float(boiled["q"]) < 100.0 and absf(Spoilage.worth(boiled) - float(boiled["q"]) / 100.0) < 0.001,
		"boiled, it is safe but lower quality (%d): it gives %d%% of its food value" % [roundi(float(boiled["q"])), roundi(100.0 * Spoilage.worth(boiled))])
	check(Spoilage.is_spoiling(roasted), "roasted, it is still spoiled")
	var fe := {"item": "fish_cooked", "spoil": 0.8}
	Spoilage.on_cooked(fe, false)
	check(Spoilage.entry_stack(fe).get("spoil", 0.0) == 0.0, "fresh food comes off the fire fresh")
	var h := Survival.health(v)
	v["stomach"] = 0.0
	authority.inventory(1)["hotbar"][5] = boiled
	r = authority.request_eat(1, "hotbar:5")
	check(r.get("ok", false) and absf(Survival.health(v) - h) < 0.001, "eating the boiled fish doesn't hurt")
	# A spoiling portion goes into the pot with its freshness.
	var e := Spoilage.cook_entry("fish_raw", {"item": "fish_raw", "spoil": 1.3})
	check(absf(float(e.get("spoil", 0.0)) - 1.3) < 0.001 and absf(float(Spoilage.entry_stack(e)["spoil"]) - 1.3) < 0.001,
		"food on a fire or in a pot keeps its freshness, and comes back the same if taken off raw")
	# Food waiting in a pot or by a fire keeps spoiling (review fix).
	var waiting := [{"item": "fish_cooked", "done_h": 0.0, "cooked": true}]
	Spoilage.step_entries(authority, waiting, Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 10.0, clock.hours)
	check(float(waiting[0].get("spoil", 0.0)) > 0.0 and Spoilage.entry_stack(waiting[0]).has("spoil"),
		"cooked food left on the fire keeps spoiling, and comes off as fresh as it is (%.2f)" % float(waiting[0].get("spoil", 0.0)))
	Spoilage.step_entries(authority, waiting, Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 24.0 * 10.0, clock.hours)
	check(waiting[0]["item"] == "rotten_food" and bool(waiting[0].get("cooked", false)), "left for days it rots there, and can only be taken off")
	# Left long enough, it rots.
	clock.hours += 24.0 * 5.0
	authority.cure_now()
	check(_fish_stacks().is_empty() and authority.count_item(1, "rotten_food") >= 2, "after five more days the fish has rotted into rotten food")
	r = authority.request_eat(1, "")
	check(not r.get("ok", true), "rotten food can't be eaten")
	# Food left in the open spoils faster in daylight.
	var gx := float(site.x) + 3.5
	var gz := float(site.z) + 3.5
	var pos := Vector3(gx, world.ground_height_at(gx, gz, VoxelWorld.ceiling_y()), gz)
	var day := {"type": "item", "item": "fish_raw", "count": 1, "q": -1.0, "state": {}, "pos": pos}
	Spoilage.step_item(authority, day, 0.5, 13.0)
	var exp := 0.5 / float(Spoilage.def_of("fish_raw")["keeps_h"]) * Spoilage.temp_mult(Survival.air_c(12.75)) * float(Spoilage.cfg()["sun_mult"])
	var night := {"type": "item", "item": "fish_raw", "count": 1, "q": -1.0, "state": {}, "pos": pos}
	check(not Spoilage.step_item(authority, night, 1.0, 1.0), "an hour of spoiling that doesn't show on the ground doesn't redraw it")
	night["spoil"] = 0.999
	check(Spoilage.step_item(authority, night, 1.0, 1.0), "but starting to spoil does")
	check(absf(Spoilage.frac(day) - exp) < 0.0005, "food lying in the sun spoils %.1fx faster (%.4f, expected %.4f)" % [float(Spoilage.cfg()["sun_mult"]), Spoilage.frac(day), exp])
	# Health: recovers while fed, watered, warm and rested; 0 is death.
	var hv := Survival.new_vitals()
	hv["health"] = 50.0
	Survival.step(hv, 1.0, {"air_c": 15.0, "warmth_c": 0.0, "activity": 0.0, "water_depth_m": 0.0})
	check(absf(Survival.health(hv) - (50.0 + float(Survival.cfg("health")["recover_per_hour"]))) < 0.01, "health recovers %.1f an hour while fed, watered, warm and rested" % float(Survival.cfg("health")["recover_per_hour"]))
	hv["kcal"] = 100.0
	var before := Survival.health(hv)
	Survival.step(hv, 1.0, {"air_c": 15.0, "warmth_c": 0.0, "activity": 0.0, "water_depth_m": 0.0})
	check(Survival.health(hv) <= before, "but not while very hungry")
	hv["health"] = 0.0
	var evs := Survival.step(hv, Survival.STEP_HOURS, {"air_c": 15.0})
	var died := false
	for ev in evs:
		if ev["kind"] == "death" and ev["cause"] == "illness":
			died = true
	check(died, "at 0 health you die")
	var old := Survival.new_vitals()
	old.erase("health")
	check(Survival.health(old) == 100.0, "a save from before health starts healthy")
	_clear_inv()


func _test_m4_food_drying(site: Vector3i) -> void:
	print("-- M4 food drying on the rack")
	authority.survival_frozen = true
	_clear_inv()
	authority.cure_now()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.2))
	authority.give_stack(1, Quality.make_stack("drying_rack"))
	_select("drying_rack")
	var r := authority.request_place(1, "", _top_target(site))
	var rid: int = r.get("id", -1)
	var rk := entities.get_entity(rid)
	check(not rk.is_empty(), "a rack is set up for food (%s)" % r.get("reason", ""))
	if rk.is_empty():
		return
	authority.give(1, "fish_raw", 2)
	_select("fish_raw")
	r = authority.request_place(1, "", _fire_at(rid))
	check(r.get("action", "") == "hang" and DryingRacks.piece_count(rk) == 1 and str(r.get("reason", "")) == "", "right-click raw fish hangs one portion to dry")
	var bad := Quality.make_stack("fish_raw")
	bad["spoil"] = 1.4
	(rk["stacks"] as Array).append(bad)
	authority.give(1, "ramps", 1)
	_select("ramps")
	r = authority.request_place(1, "", _fire_at(rid))
	check(not r.get("ok", true), "ramps don't dry on the rack (%s)" % r.get("reason", ""))
	var need := float(GameData.item("fish_raw")["dry_h"])
	clock.hours += need / 2.0
	authority.cure_now()
	var fresh: Dictionary = rk["stacks"][0]
	check(fresh["item"] == "fish_raw" and float(fresh.get("dry", 0.0)) > 0.0 and DryingRacks.describe(rk)[1].contains("Drying"),
		"half a drying time later it is still drying: %s" % DryingRacks.describe(rk)[1])
	clock.hours += need
	authority.cure_now()
	fresh = rk["stacks"][0]
	check(fresh["item"] == "fish_dried" and not Spoilage.is_spoiling(fresh), "fresh fish dries into dried fish that is still fresh (%s)" % Inventory.label(fresh))
	var other: Dictionary = rk["stacks"][1]
	check((other["item"] == "fish_dried" and Spoilage.is_spoiling(other)) or other["item"] == "rotten_food",
		"fish that had started spoiling stays spoiled when dried (%s)" % Inventory.label(other))
	var d := Spoilage.def_of("fish_dried")
	check(float(d["keeps_h"]) > 10.0 * float(Spoilage.def_of("fish_raw")["keeps_h"]) and GameData.item("fish_dried")["weight"] < GameData.item("fish_raw")["weight"],
		"dried fish keeps %s and weighs less" % Spoilage.hours_text(float(d["keeps_h"])))
	# Sun and a fire dry it faster.
	var e := {"type": "rack", "pos": at, "stacks": [Quality.make_stack("cattail_root")]}
	DryingRacks.dry_food(authority, e, 1.0, 1.0)   # night, no fire
	var night := float(e["stacks"][0].get("dry", 0.0))
	e["stacks"] = [Quality.make_stack("cattail_root")]
	DryingRacks.dry_food(authority, e, 1.0, 13.0)
	var noon := float(e["stacks"][0].get("dry", 0.0))
	check(absf(night - 1.0) < 0.001 and noon > night, "an hour in the noon sun dries it more (%.2f h) than an hour at night (%.2f h)" % [noon, night])
	_clear_inv()
	r = authority.request_interact(1, _fire_at(rid))
	check(r.get("action", "") == "take" and r.get("item", "") in ["fish_dried", "rotten_food"], "E takes dried food back (%s)" % r.get("item", ""))
	_clear_inv()


func _test_m4_acorns(site: Vector3i) -> void:
	print("-- M4 acorns: gathered under oaks, leached in the stream or by boiling")
	authority.survival_frozen = true
	_clear_inv()
	authority.cure_now()
	var ac: Dictionary = {}
	var oak_ok := false
	for pe in entities.of_type("plant"):
		if pe["species"] == "oak_acorns":
			ac = pe
			for t in entities.of_type("tree"):
				if t["species"] == "oak" and Vector2(t["pos"].x - pe["pos"].x, t["pos"].z - pe["pos"].z).length() <= 3.01:
					oak_ok = true
			break
	check(not ac.is_empty() and oak_ok, "acorns lie on the ground under oaks")
	if ac.is_empty():
		return
	_stand(ac["pos"])
	var r := authority.request_interact(1, {"kind": "entity", "id": int(ac["id"])})
	var nuts := int(GameData.plant("oak_acorns")["gives"][0]["count"])
	check(r.get("action", "") == "gather" and authority.count_item(1, "acorns") == nuts, "E gathers %d acorns" % nuts)
	_select("acorns")
	r = authority.request_eat(1, _addr_of("acorns"))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("leach"), "raw acorns are too bitter to eat (%s)" % r.get("reason", ""))
	# Leaching in the stream: a full tub set in the shallows.
	var ct: Dictionary = {}
	for pe in entities.of_type("plant"):
		if pe["species"] == "cattail":
			ct = pe
			break
	if ct.is_empty():
		check(false, "found shallow water to set a tub in")
		return
	var cp: Vector3 = ct["pos"]
	# The water's top cell over the cattail's bed: 0.5 m in the outermost
	# ring of a stream (question 920), 1 m further in.
	var cell := Vector3i(floori(cp.x * 2.0), roundi(cp.y * 2.0), floori(cp.z * 2.0))
	while world.get_micro(cell.x, cell.y + 1, cell.z) == VoxelDefs.WATER:
		cell.y += 1
	_stand(cp)
	var tub := Quality.make_stack("bark_tub")
	tub["water_l"] = WaterContainers.capacity("bark_tub")
	authority.give_stack(1, tub)
	_select("bark_tub")
	r = authority.request_place(1, "", {"kind": "water", "micro": cell, "normal": Vector3i(0, 1, 0), "position": GameAuthority.micro_center(cell)})
	var vid: int = r.get("id", -1)
	var v := entities.get_entity(vid)
	check(r.get("action", "") == "set_in_stream" and HotStones.in_stream(v), "right-click the stream with a full tub sets it in the shallows (%s)" % r.get("reason", ""))
	if v.is_empty():
		return
	authority.survive_now()   # catch up on time earlier tests skipped
	_select("acorns")
	for i in 3:
		r = authority.request_place(1, "", {"kind": "entity", "id": vid})
	check(r.get("action", "") == "boil" and (v["food"] as Array).size() == 3, "acorns go into the tub in the stream")
	authority.give(1, "fish_raw", 1)
	_select("fish_raw")
	r = authority.request_place(1, "", {"kind": "entity", "id": vid})
	check(not r.get("ok", true), "fish doesn't go in a leaching tub (%s)" % r.get("reason", ""))
	var lh := float(GameData.item("acorns")["leach_h"])
	clock.hours += lh - 1.0
	authority.survive_now()
	check(v["food"][0]["item"] == "acorns" and HotStones.describe(v).contains("%"), "an hour short of %d game hours they are still leaching (%s)" % [roundi(lh), HotStones.describe(v)])
	clock.hours += 1.1
	authority.survive_now()
	check(v["food"][0]["item"] == "acorn_meal" and bool(v["food"][0].get("boiled", false)), "after %d game hours in the stream they are leached" % roundi(lh))
	_clear_inv()
	r = authority.request_interact(1, {"kind": "entity", "id": vid})
	check(authority.count_item(1, "acorn_meal") == 3, "E takes out leached acorn meal")
	r = authority.request_eat(1, _addr_of("acorn_meal"))
	check(r.get("ok", false), "and it can be eaten")
	r = authority.request_interact(1, {"kind": "entity", "id": vid})
	check(r.get("action", "") == "pick_up" and entities.get_entity(vid).is_empty(), "the empty tub comes back out of the stream")
	# Boiling is faster: about an hour, not a day and a half.
	check(Boiling.boil_minutes("acorns") > Boiling.boil_minutes("fish_raw") and Boiling.boil_minutes("acorns") < lh * 60.0,
		"boiling leaches them in %d game minutes (cooking fish takes %d)" % [roundi(Boiling.boil_minutes("acorns")), roundi(Boiling.boil_minutes("fish_raw"))])
	_clear_inv()


func _test_m4_mortar(site: Vector3i) -> void:
	print("-- M4 mortar and pestle: grinding acorns and dried cattail roots")
	authority.survival_frozen = true
	_clear_inv()
	authority.cure_now()
	check(not GameData.recipe("mortar_stone").is_empty(), "there is a recipe for a stone mortar (chipped with a hammerstone)")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	authority.give_stack(1, Quality.make_stack("mortar_stone"))
	_select("mortar_stone")
	var r := authority.request_place(1, "", _top_target(site))
	var mid: int = r.get("id", -1)
	var m := entities.get_entity(mid)
	check(r.get("action", "") == "set_down_mortar" and not m.is_empty(), "right-click sets the mortar down (%s)" % r.get("reason", ""))
	if m.is_empty():
		return
	var tgt := {"kind": "entity", "id": mid}
	authority.give(1, "ramps", 1)
	_select("ramps")
	r = authority.request_place(1, "", tgt)
	check(not r.get("ok", true), "ramps don't grind (%s)" % r.get("reason", ""))
	authority.give(1, "cattail_root_dried", 2)
	_select("cattail_root_dried")
	r = authority.request_place(1, "", tgt)
	r = authority.request_place(1, "", tgt)
	check(r.get("action", "") == "fill_mortar" and Mortars.loaded(m) == 2, "dried cattail roots go into the hollow, one portion at a time")
	_hold_last("chert_flake")
	tick(5000)
	r = authority.request_swing(1, tgt)
	check(not r.get("ok", true), "a flake is no pestle (%s)" % r.get("reason", ""))
	var hs := Quality.make_stack("hammerstone")
	hs["q"] = 50.0
	Durability.init(hs)
	authority.inventory(1)["hotbar"][0] = hs
	authority.inventory(1)["sel"] = 0
	var need := ceili(Mortars.work_needed("cattail_root_dried"))
	for i in need:
		tick(5000)
		r = authority.request_swing(1, tgt)
	check(r.get("completed", false) and (m["done"] as Array).size() == 1 and m["done"][0]["item"] == "cattail_flour" and Mortars.loaded(m) == 1,
		"%d pounds with a hammerstone grind one portion into cattail flour" % need)
	check(int(authority.inventory(1)["hotbar"][0]["dur"]) < Durability.max_of(hs), "pounding wears the hammerstone")
	r = authority.request_interact(1, tgt)
	check(r.get("action", "") == "take_ground" and authority.count_item(1, "cattail_flour") == 1, "E takes the flour out")
	r = authority.request_interact(1, tgt)
	check(r.get("action", "") == "take_back" and authority.count_item(1, "cattail_root_dried") == 1, "then the unground root")
	r = authority.request_interact(1, tgt)
	check(r.get("action", "") == "pick_up_mortar" and entities.get_entity(mid).is_empty(), "then the empty mortar")
	# What flour and meal are for, and ground acorns leach faster.
	check(GameData.item("cattail_flour").get("cooks_into", "") == "cattail_flatbread" and GameData.item("cattail_flour").get("boils_into", "") == "cattail_gruel",
		"cattail flour bakes into flatbread and boils into porridge")
	check(GameData.item("acorn_meal").get("cooks_into", "") == "acorn_flatbread" and GameData.item("acorn_meal").get("boils_into", "") == "acorn_gruel",
		"acorn meal bakes into flatbread and boils into porridge")
	check(float(GameData.item("acorn_grits")["leach_h"]) < float(GameData.item("acorns")["leach_h"]) and Boiling.boil_minutes("acorn_grits") < Boiling.boil_minutes("acorns"),
		"ground acorns leach faster than whole ones")
	check(float(Spoilage.def_of("cattail_flour")["keeps_h"]) > float(Spoilage.def_of("cattail_root")["keeps_h"]), "flour keeps longer than fresh roots")
	_clear_inv()


func _test_m4_ochre_glue() -> void:
	print("-- M4 ochre in hafting glue")
	authority.survival_frozen = true
	_clear_inv()
	var seam: Dictionary = {}
	for pe in entities.of_type("plant"):
		if pe["species"] == "ochre_seam":
			seam = pe
			break
	check(not seam.is_empty() and Gathering.plant_dug(seam), "red ochre seams lie on the limestone hill, dug like roots")
	if seam.is_empty():
		return
	_stand(seam["pos"])
	_hold_last("digging_stick_improvised")
	var tgt := {"kind": "entity", "id": int(seam["id"])}
	var r := {}
	for i in Gathering.dig_plant_swings(seam, "digging_stick_improvised"):
		tick(5000)
		r = authority.request_swing(1, tgt)
	check(r.get("completed", false) and authority.count_item(1, "red_ochre") == 2, "a digging stick digs out 2 lumps of red ochre")
	check(Mortars.grinds("red_ochre") and GameData.item("red_ochre")["grinds_into"] == "ochre_powder", "red ochre grinds to powder in the mortar")
	var rp := GameData.recipe("ochre_pitch")
	check(not rp.is_empty() and Crafting.all_uses(rp).has("ochre_powder") and Crafting.all_uses(rp).has("spruce_resin"), "ochre pitch is resin warmed with ground ochre")
	# A glue step takes ochre pitch first, for a bigger bonus than plain pitch.
	var glue_sg: Dictionary = {}
	for sg in Crafting.stages(GameData.recipe("hafted_stone_axe")):
		if sg.has("glue"):
			glue_sg = sg
	_clear_inv()
	authority.give(1, "spruce_pitch", 1)
	var plain := Workpieces.stage_variant(authority, 1, glue_sg)
	authority.give(1, "ochre_pitch", 1)
	var ochre := Workpieces.stage_variant(authority, 1, glue_sg)
	check((plain["uses"] as Dictionary).has("spruce_pitch") and (ochre["uses"] as Dictionary).has("ochre_pitch") and float(ochre["glue"]) > float(plain["glue"]),
		"with ochre pitch at hand the glue step uses it, for x%.2f instead of x%.2f" % [float(ochre.get("glue", 0.0)), float(plain.get("glue", 0.0))])
	_clear_inv()
	var none := Workpieces.stage_variant(authority, 1, glue_sg)
	check(Workpieces.missing(authority, 1, none.get("uses", {})) != "", "with no pitch of either kind the step can still be skipped")
	_clear_inv()


func _test_m4_sparks(site: Vector3i) -> void:
	print("-- M4 flint and pyrite sparks")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the spark tests")
	authority.survival_frozen = true
	_clear_inv()
	var spot: Dictionary = {}
	for pe in entities.of_type("plant"):
		if pe["species"] == "pyrite_nodules":
			spot = pe
			break
	check(not spot.is_empty() and Gathering.plant_dug(spot), "pyrite nodules lie on the limestone hill, dug like roots")
	if spot.is_empty():
		return
	_stand(spot["pos"])
	_hold_last("digging_stick_improvised")
	var tgt := {"kind": "entity", "id": int(spot["id"])}
	var r := {}
	for i in Gathering.dig_plant_swings(spot, "digging_stick_improvised"):
		tick(5000)
		r = authority.request_swing(1, tgt)
	check(r.get("completed", false) and authority.count_item(1, "pyrite") == 1, "a digging stick digs out a pyrite nodule")
	check(Fires.can_ignite("pyrite") and Sparks.is_spark("pyrite"), "pyrite is a spark fire-lighter")
	_clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	var f := Fires.make_fire(at)
	f["stage"] = "laid"
	f["tinder"] = {"material": "birch_bark", "condition": "fresh"}
	var fid := entities.add(f, true)
	_hold_last("pyrite")
	tick(5000)
	r = authority.request_swing(1, _fire_at(fid))
	check(not r.get("ok", true) and int(entities.get_entity(fid).get("drill", 0)) == 0, "no sparks without a flint or chert striker carried")
	_give_raw("chert_nodule", "chert", "sound")
	tick(5000)
	r = authority.request_swing(1, _fire_at(fid))
	check(not r.get("ok", true), "pyrite sparks die in fresh (damp) tinder without fungus tinder")
	# Dry tinder: sparks alone light it, faster than a fire drill.
	entities.get_entity(fid)["tinder"] = {"material": "birch_bark", "condition": "retted"}
	var plain := 0
	for i in 40:
		tick(5000)
		r = authority.request_swing(1, _fire_at(fid))
		plain += 1
		if r.get("lit", false):
			break
	var drill_s := Fires.strokes_needed({"tinder": {"material": "birch_bark", "condition": "retted"}}, "fire_drill", 50.0) * Fires.stroke_seconds("fire_drill", 50.0)
	check(r.get("lit", false) and plain * Fires.stroke_seconds("pyrite", 50.0) < drill_s, "sparks light dry tinder, quicker than a fire drill (%d strikes)" % plain)
	entities.remove(fid)
	# With amadou: any tinder, half the strikes, one amadou used.
	f = Fires.make_fire(at)
	f["stage"] = "laid"
	f["tinder"] = {"material": "birch_bark", "condition": "retted"}
	fid = entities.add(f, true)
	authority.give_stack(1, Quality.make_stack("amadou", 2))
	var with_amadou := 0
	for i in 40:
		tick(5000)
		r = authority.request_swing(1, _fire_at(fid))
		with_amadou += 1
		if r.get("lit", false):
			break
	check(r.get("lit", false) and with_amadou < plain and authority.count_item(1, "amadou") == 1, "caught on fungus tinder the sparks take fewer strikes (%d) and use one fungus tinder" % with_amadou)
	entities.remove(fid)
	f = Fires.make_fire(at)
	f["stage"] = "laid"
	f["tinder"] = {"material": "birch_bark", "condition": "fresh"}
	fid = entities.add(f, true)
	for i in 40:
		tick(5000)
		r = authority.request_swing(1, _fire_at(fid))
		if r.get("lit", false) or not r.get("ok", true):
			break
	check(r.get("lit", false) and authority.count_item(1, "amadou") == 0, "with fungus tinder, sparks light even fresh tinder")
	entities.remove(fid)
	_clear_inv()


func _test_m4_heat_treating(site: Vector3i) -> void:
	print("-- M4 heat-treating chert")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the heat-treating tests")
	authority.survival_frozen = true
	_clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	var f := Fires.make_fire(at)
	f["stage"] = "out"
	var fid := entities.add(f, true)
	_give_raw("chert_nodule", "chert", "sound", 2)
	_select("chert_nodule")
	var r := authority.request_place(1, "", {"kind": "entity", "id": fid})
	check(r.get("action", "") == "bury" and HeatTreating.buried(entities.get_entity(fid)).size() == 1, "a chert nodule is buried under a bare fire pit")
	r = authority.request_place(1, "", {"kind": "entity", "id": fid})
	check(HeatTreating.buried(entities.get_entity(fid)).size() == 2 and authority.count_item(1, "chert_nodule") == 0, "two nodules buried")
	# A burning fire over them for the treat hours.
	f = entities.get_entity(fid)
	f["stage"] = "fuel"
	f["lay"] = []
	f["burning"] = [{"item": "billet", "material": "oak", "condition": "seasoned", "left_h": 20.0}]
	var hours := float(HeatTreating.cfg()["treat_hours"])
	for i in int(hours * 4.0) + 1:
		HeatTreating.step(f, 0.25)
	check(HeatTreating.treated(HeatTreating.buried(f)[0]), "after %s of fire over them the stones are heated through" % Fires.game_time(hours))
	f["stage"] = "out"
	f["burning"] = []
	r = authority.request_interact(1, {"kind": "entity", "id": fid})
	check(not r.get("ok", true) and HeatTreating.buried(f).size() == 2, "stones can't be dug out while the pit is hot")
	HeatTreating.step(f, float(HeatTreating.cfg()["cool_hours"]) + 0.1)
	var conds := []
	for i in 2:
		r = authority.request_interact(1, {"kind": "entity", "id": fid})
		conds.append(r.get("condition", ""))
	check(r.get("action", "") == "dig_out" and authority.count_item(1, "chert_nodule") == 2 and HeatTreating.buried(f).is_empty(), "once cool, E digs the stones out")
	check(conds.has("heat_treated") or conds.has("flawed"), "the dug-out nodules are heat-treated (or crazed): %s" % [conds])
	check(Quality.trait_value("chert", "heat_treated", "fracture") > Quality.trait_value("chert", "sound", "fracture")
		and Quality.suitability("chert", "heat_treated", "cutting_edge") > Quality.suitability("chert", "sound", "cutting_edge"),
		"heat-treated chert fractures more cleanly and makes a better edge")
	# Stones on a fire that is laid or burning heat as hot stones instead.
	f["stage"] = "fuel"
	_select("chert_nodule")
	r = authority.request_place(1, "", {"kind": "entity", "id": fid})
	check(r.get("action", "") == "heat_stone", "on a burning fire a nodule heats as a hot stone, not buried")
	entities.remove(fid)
	_clear_inv()


func _test_m4_smoking(site: Vector3i) -> void:
	print("-- M4 smoking food over a fire")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the smoking tests")
	authority.survival_frozen = true
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var f := Fires.make_fire(at)
	f["stage"] = "fuel"
	f["burn_h"] = 100.0
	f["wood"] = "birch"
	var fid := entities.add(f, true)
	var rack := {"type": "rack", "pos": at + Vector3(1.0, 0, 0), "stacks": [Quality.make_stack("fish_raw"), Quality.make_stack("cattail_root")]}
	var far := {"type": "rack", "pos": at + Vector3(4.0, 0, 0), "stacks": [Quality.make_stack("fish_raw")]}
	var need := Smoking.smoke_hours("fish_raw")
	DryingRacks.dry_food(authority, rack, need / 2.0, 12.0)
	DryingRacks.dry_food(authority, far, need / 2.0, 12.0)
	var fish: Dictionary = rack["stacks"][0]
	check(float(fish.get("smoke", 0.0)) > 0.0 and float(fish.get("dry", 0.0)) == 0.0 and DryingRacks.describe(rack)[1].contains("Smoking"),
		"raw fish on a rack beside a burning fire smokes rather than dries: %s" % DryingRacks.describe(rack)[1])
	check(float(rack["stacks"][1].get("dry", 0.0)) > 0.0, "cattail root (no smoked form) still dries in the smoke")
	check(float(far["stacks"][0].get("smoke", 0.0)) == 0.0 and float(far["stacks"][0].get("dry", 0.0)) > 0.0, "a rack away from the fire only dries")
	DryingRacks.dry_food(authority, rack, need / 2.0 + 0.5, 12.0 + need)
	fish = rack["stacks"][0]
	check(fish["item"] == "fish_smoked" and not Spoilage.is_spoiling(fish) and is_equal_approx(float(fish["q"]), 100.0),
		"after %d game hours of hardwood smoke it is smoked fish, fresh, full value" % roundi(need))
	check(float(Spoilage.def_of("fish_smoked")["keeps_h"]) > float(Spoilage.def_of("fish_dried")["keeps_h"]) and need < float(GameData.item("fish_raw")["dry_h"]),
		"smoking is quicker than drying and keeps longer")
	# Resinous softwood smoke: bitter, less food value.
	f = entities.get_entity(fid)
	f["wood"] = "spruce"
	var soft := {"type": "rack", "pos": at + Vector3(0, 0, 1.0), "stacks": [Quality.make_stack("meat_raw")]}
	DryingRacks.dry_food(authority, soft, Smoking.smoke_hours("meat_raw") + 0.5, 40.0)
	var meat: Dictionary = soft["stacks"][0]
	check(meat["item"] == "meat_smoked" and float(meat["q"]) < 100.0 and Spoilage.worth(meat) < 1.0,
		"spruce smoke leaves smoked meat bitter (quality %d)" % roundi(float(meat.get("q", -1))))
	# A dead fire gives no smoke.
	f["stage"] = "out"
	var cold := {"type": "rack", "pos": at + Vector3(1.0, 0, 0), "stacks": [Quality.make_stack("fish_raw")]}
	DryingRacks.dry_food(authority, cold, 2.0, 60.0)
	check(float(cold["stacks"][0].get("smoke", 0.0)) == 0.0, "a dead fire gives no smoke")
	entities.remove(fid)


func _test_m4_bowls_storage(site: Vector3i) -> void:
	print("-- M4 bowls and food storage")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the storage tests")
	authority.survival_frozen = true
	_clear_inv()
	authority.cure_now()
	# Bowls: carried, they let you mix dough and eat gruel.
	check(GameData.recipes_for_input("billet").has("wooden_bowl") and GameData.recipes_for_input("birch_bark").has("bark_bowl"),
		"a wooden bowl is carved from raw timber; a bark bowl is folded from birch bark")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	var f := Fires.make_fire(at + Vector3(2, 0, 0))
	f["stage"] = "fuel"
	f["burn_h"] = 10.0
	var fid := entities.add(f, true)
	_stand(at + Vector3(2, 0, -1.0))
	authority.give(1, "cattail_flour", 1)
	_select("cattail_flour")
	var r := authority.request_place(1, "", {"kind": "entity", "id": fid})
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("bowl"), "flour won't bake without a bowl to mix the dough (%s)" % r.get("reason", ""))
	authority.give_stack(1, Quality.make_stack("bark_bowl"))
	_select("cattail_flour")
	r = authority.request_place(1, "", {"kind": "entity", "id": fid})
	check(r.get("ok", false) and (entities.get_entity(fid)["cook"] as Array).size() == 1, "carrying a bowl, the dough goes on the fire as flatbread")
	entities.remove(fid)
	_clear_inv()
	authority.give(1, "acorn_gruel", 1)
	r = authority.request_eat(1, _addr_of("acorn_gruel"))
	check(not r.get("ok", true) and authority.count_item(1, "acorn_gruel") == 1, "porridge can't be eaten without a bowl")
	authority.give_stack(1, Quality.make_stack("wooden_bowl"))
	r = authority.request_eat(1, _addr_of("acorn_gruel"))
	check(authority.count_item(1, "acorn_gruel") == 0, "with a bowl, porridge is eaten")
	_clear_inv()
	# Lidded bark box: placed grid storage (Storage); food keeps longer, sealed longer still.
	_stand(at + Vector3(0, 0, -1.0))
	var plain := Quality.make_stack("bark_box")
	authority.give_stack(1, plain)
	_select("bark_box")
	r = authority.request_place(1, "", _top_target(site))
	var bid: int = r.get("id", -1)
	var box := entities.get_entity(bid)
	check(r.get("action", "") == "set_down_storage" and box.get("type", "") == "storage" and Storage.grid_of(box) == Vector2i(3, 2),
		"a lidded bark box is set down on the ground as 3 x 2 grid storage")
	authority.give(1, "fish_raw", 1)
	_select("fish_raw")
	r = authority.request_place(1, "", {"kind": "entity", "id": bid})
	check(r.get("action", "") == "store" and Storage.used(box) == 1, "right-click food puts it in the box")
	var sealed_box := {"type": "storage", "pos": at, "item": Quality.make_stack("bark_box")}
	sealed_box["item"]["sealed"] = true
	check(Storage.spoil_mult(sealed_box) < Storage.spoil_mult(box) and Storage.spoil_mult(box) < 1.0, "a box slows spoiling, and a pitch-sealed box slows it more")
	var loose := Quality.make_stack("fish_raw")
	var tmp := {"type": "storage", "pos": at, "item": Quality.make_stack("bark_box")}
	tmp["item"]["sealed"] = true
	tmp["item"]["contents"][0] = Quality.make_stack("fish_raw")
	Spoilage.advance(loose, 10.0, Spoilage.temp_mult(Survival.air_c(12.0)))
	Storage.step(authority, tmp, 10.0, 22.0)
	check(Spoilage.frac(Storage.contents(tmp)[0]) < Spoilage.frac(loose), "fish in a sealed box spoils slower than fish left in the shade")
	r = authority.request_interact(1, {"kind": "entity", "id": bid})
	var fish_at := -1
	for k in Storage.contents(box).size():
		if Storage.contents(box)[k] != null:
			fish_at = k
	r = authority.request_quick_move(1, "store:%d" % fish_at)
	check(r.get("ok", false) and authority.count_item(1, "fish_raw") == 1, "E opens it and shift-click takes the food back out")
	r = authority.request_store_take_up(1)
	check(r.get("ok", false) and authority.count_item(1, "bark_box") == 1, "the empty box is picked up")
	_clear_inv()
	# Storage pit: a hole one cell deep, lined with bark.
	var b := site + Vector3i(3, 0, 0)
	var top := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	world.set_micro(top.x, top.y, top.z, VoxelDefs.AIR)
	var floor_t := {"kind": "voxel", "micro": top - Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)}
	_stand(Vector3(b.x + 0.5, b.y + 1, b.z - 0.5))
	check(Storage.is_pit_floor(authority, floor_t["micro"]) and not Storage.is_pit_floor(authority, _top_target(site + Vector3i(6, 0, 0))["micro"]),
		"a dug hole is a pit floor; flat ground isn't")
	_give_raw("birch_bark", "birch_bark", "fresh", 4)
	_select("birch_bark")
	r = authority.request_place(1, "", floor_t)
	var pid_: int = r.get("id", -1)
	var pit := entities.get_entity(pid_)
	check(r.get("action", "") == "line_pit" and authority.count_item(1, "birch_bark") == 0 and Storage.contents(pit).size() > Storage.contents(box).size(),
		"4 birch bark line the hole as a storage pit that holds more than a box")
	r = authority.request_interact(1, {"kind": "entity", "id": pid_})
	check(r.get("action", "") == "open_storage" and (authority.inventory_view(1).get("store", []) as Array).size() == 12, "E opens the pit as a 4 x 3 grid")
	authority.request_store_close(1)
	var warm := {"type": "storage", "pos": at, "item": Quality.make_stack("bark_box")}
	warm["item"]["contents"][0] = Quality.make_stack("acorns")
	var pit_slots := []
	pit_slots.resize(12)
	pit_slots[0] = Quality.make_stack("acorns")
	var pitf := {"type": "storage", "pos": at, "pit": "birch_bark", "contents": pit_slots}
	Storage.step(authority, warm, 200.0, 212.0)
	Storage.step(authority, pitf, 200.0, 212.0)
	check(Spoilage.frac(Storage.contents(pitf)[0]) < Spoilage.frac(Storage.contents(warm)[0]), "the cool, bark-lined pit keeps acorns better than a plain box")
	# Food left in a basket set down spoils too (at the shade rate), and a
	# basket can't share a spot with a box.
	var basket := {"type": "storage", "pos": at, "item": Quality.make_stack("grass_basket")}
	basket["item"]["contents"][0] = Quality.make_stack("fish_raw")
	Storage.step(authority, basket, 10.0, 22.0)
	check(Spoilage.frac(Storage.contents(basket)[0]) > 0.0, "food in a set-down basket still spoils")
	check(not Storage.free_spot(authority, pit["pos"]), "nothing else can be set down on the pit")
	entities.remove(pid_)
	world.set_micro(top.x, top.y, top.z, VoxelDefs.DIRT)
	_clear_inv()


func _test_wild_foods() -> void:
	print("-- M4.1 wild foods: shellfish, snails, nests, grubs, wild bees")
	authority.survival_frozen = true
	_clear_inv()
	var placed := {}
	for e in entities.of_type("plant"):
		placed[e["species"]] = int(placed.get(e["species"], 0)) + 1
	report["wild_food_patches"] = placed
	for sp in ["crayfish", "mussel_bed", "snails", "duck_nest", "goose_nest", "grouse_nest"]:
		check(int(placed.get(sp, 0)) > 0, "%s patches are placed in the world (%d)" % [sp, int(placed.get(sp, 0))])
	# A mussel bed gives mussels and an empty shell.
	var bed: Dictionary = {}
	for e in entities.of_type("plant"):
		if e["species"] == "mussel_bed":
			bed = e
			break
	_stand((bed["pos"] as Vector3) + Vector3(0.6, 0.5, 0))
	var r := authority.request_interact(1, {"kind": "entity", "id": bed["id"]})
	check(r.get("action", "") == "gather" and authority.count_item(1, "mussels_raw") == 3 and authority.count_item(1, "mussel_shell") == 1, "E on a mussel bed gives 3 mussels and a shell")
	check(Gathering.can_strip("mussel_shell") and Fires.can_clear("mussel_shell"), "a mussel shell scrapes resin and bark, and scoops ash")
	# Raw shellfish makes you ill; cooked doesn't.
	var v := authority.vitals(1)
	v["health"] = 100.0
	v["kcal"] = 500.0
	_select("mussels_raw")
	r = authority.request_eat(1, "")
	# Since question 2024 the sickness comes some hours later (FoodPoisoning),
	# and costs the item's raw_risk health in all.
	var mc: Array = v.get("ill", [])
	check(r.get("ok", false) and is_equal_approx(Survival.health(v), 100.0) and mc.size() == 1
		and is_equal_approx(float(mc[0]["d"]) * FoodPoisoning.health_per_dose("gut"), 10.0),
		"raw mussels upset the stomach later, costing 10 health in all (dose %.2f)" % (float(mc[0]["d"]) if mc.size() > 0 else 0.0))
	v.erase("ill")
	authority.give(1, "mussels_cooked", 1)
	_select("mussels_cooked")
	authority.request_eat(1, "")
	check(is_equal_approx(Survival.health(v), 100.0) and not v.has("ill"), "roasted mussels are safe")
	# Eating a honeycomb leaves its beeswax, which makes pitch.
	authority.give(1, "honeycomb", 1)
	_select("honeycomb")
	authority.request_eat(1, "")
	check(authority.count_item(1, "beeswax") == 1 and authority.count_item(1, "honeycomb") == 0, "eating a honeycomb leaves a lump of beeswax")
	var wp: Dictionary = GameData.recipe("wax_pitch")
	check(wp.get("output", "") == "spruce_pitch" and (wp["stages"][1]["uses"] as Dictionary).has("beeswax"), "beeswax stirred into warm resin makes spruce pitch")
	# Grubs in a punky log.
	var log_e: Dictionary = {}
	for e in entities.of_type("log"):
		if WildFoods.grubs_left(e) > 0:
			log_e = e
			break
	check(not log_e.is_empty(), "some dead fallen logs hold beetle grubs")
	if not log_e.is_empty():
		var n := WildFoods.grubs_left(log_e)
		_stand((log_e["pos"] as Vector3) + Vector3(0.8, 0, 0))
		r = authority.request_interact(1, {"kind": "entity", "id": log_e["id"]})
		if r.get("action", "") == "gather_fungus":
			while Embers.fungus_left(log_e) > 0:
				authority.request_interact(1, {"kind": "entity", "id": log_e["id"]})
			r = authority.request_interact(1, {"kind": "entity", "id": log_e["id"]})
		check(r.get("action", "") == "gather_grubs" and authority.count_item(1, "beetle_grubs") == n and WildFoods.grubs_left(log_e) == 0, "E on the log picks out all %d grubs" % n)
	var green := {"type": "log", "id": 1, "condition": "green"}
	check(WildFoods.grubs_left(green) == 0, "green logs have no grubs")
	# Wild bees: unsmoked they sting, smoked they don't; combs come back.
	# Just after a late-spring swarm, so the colonies stay put (BeeForecast).
	var bee_h0 := clock.hours
	clock.hours = BeeForecast.hours_of(Calendar.year(bee_h0) + 1, float(BeeForecast.cfg()["swarm_day"])) + 1.0
	var hive: Dictionary = {}
	var oaks := 0
	for e in entities.of_type("tree"):
		if e["species"] == "oak":
			oaks += 1
			if hive.is_empty() and Bees.has_hive(e) and Bees.bees_in(authority, e):
				hive = e
	check(not hive.is_empty(), "some oaks hold wild bees (%d oaks)" % oaks)
	if not hive.is_empty():
		_clear_inv()
		v["health"] = 100.0
		_stand((hive["pos"] as Vector3) + Vector3(0.8, 0, 0))
		# Since Kyle's honeycomb plan (Block's answers, 2026-12-21) the hollow is
		# cut open first (smoke_bee_nests checks that); open it here.
		hive["nest_open"] = true
		r = authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
		check(r.get("action", "") == "gather_honey" and r.get("stung", false) and Survival.health(v) < 100.0 and authority.count_item(1, "honeycomb") == 1, "taking comb from unsmoked bees stings")
		var hp := Survival.health(v)
		var ember := Quality.make_stack("smouldering_amadou")
		ember["ember_until"] = clock.hours + 4.0
		authority.give_stack(1, ember)
		_select("smouldering_amadou")
		r = authority.request_place(1, "", {"kind": "entity", "id": hive["id"]})
		check(r.get("action", "") == "smoke_bees" and authority.count_item(1, "smouldering_amadou") == 1, "a smouldering ember smokes the bees calm and keeps burning")
		r = authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
		check(r.get("action", "") == "gather_honey" and not r.get("stung", true) and is_equal_approx(Survival.health(v), hp), "smoked bees don't sting")
		clock.hours += float(Bees.cfg()["regrow_hours"]) + 0.1
		check(Bees.combs(authority, hive) == 2, "the bees build a comb back over game days")
		authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
		r = authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
		check(r.get("absconded", false) and not Bees.bees_in(authority, hive), "taking the last comb drives the colony out")
		r = authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
		check(r.get("action", "") == "gather_brood" and authority.count_item(1, "brood_comb") == 1, "the comb with bee grubs is left in the abandoned nest (question 1042)")
		r = authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
		check(not r.get("ok", true) and Bees.combs(authority, hive) == 0, "an abandoned hive has no comb")
		clock.hours += float(Bees.cfg()["abscond_hours"]) + 0.1
		check(Bees.bees_in(authority, hive) and Bees.combs(authority, hive) == 0, "a wild colony comes back after a while, starting with no comb")
		_test_beekeeping(hive)
	clock.hours = bee_h0
	_clear_inv()
	authority.survival_frozen = false


## Kept hives: craft, set down, swarm in (baited), comb, harvest, swarm on.
func _test_beekeeping(wild: Dictionary) -> void:
	print("-- M4.1 beekeeping: log and bark hives, swarms, bait, harvest")
	var saved_hours := clock.hours
	check(GameData.recipe("log_hive").get("output", "") == "log_hive" and GameData.recipe("bark_hive").get("output", "") == "bark_hive", "log and bark hives are craftable")
	_clear_inv()
	# Flat ground within swarm range of a wild bee tree (this one, or another
	# with bees if none is near it).
	var trees: Array = [wild]
	for t in entities.of_type("tree"):
		if trees.size() < 12 and not is_same(t, wild) and Bees.has_hive(t) and Bees.bees_in(authority, t):
			trees.append(t)
	var site := Vector3i(-1, -1, -1)
	for t in trees:
		site = _find_flat_site_near(t["pos"] as Vector3, float(Bees.cfg()["swarm_range_m"]) - 5.0)
		if site != Vector3i(-1, -1, -1):
			break
	check(site != Vector3i(-1, -1, -1), "found ground for a hive near the bee tree")
	if site == Vector3i(-1, -1, -1):
		clock.hours = saved_hours
		return
	authority.give(1, "log_hive", 1)
	_select("log_hive")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, -1.0))
	var r := authority.request_place(1, "", _top_target(site))
	var hid: int = r.get("id", -1)
	var e := entities.get_entity(hid)
	check(r.get("action", "") == "set_down_hive" and e.get("type", "") == "beehive" and not bool(e["bees"]), "a log hive is set down empty")
	check(r.get("wild_near", false) and Bees.wild_bees_near(authority, e["pos"]), "the wild bee tree nearby can send a swarm")
	authority.give(1, "beeswax", 1)
	_select("beeswax")
	r = authority.request_place(1, "", {"kind": "entity", "id": hid})
	check(r.get("action", "") == "bait_hive" and bool(e["baited"]) and authority.count_item(1, "beeswax") == 0, "beeswax rubbed inside baits the hive")
	var days := 0
	while not bool(e["bees"]) and days < 60:
		clock.hours += 24.0
		days += 1
		Bees.check_swarm(authority, hid, e)
	report["hive_days_to_swarm"] = days
	check(bool(e["bees"]) and not bool(e["baited"]), "a swarm moves into the baited hive (%d game days)" % days)
	check(Bees.combs(authority, e) == 0, "a new colony starts with no comb")
	clock.hours += float(Bees.hive_cfg(e)["comb_hours"]) * 2.0 + 0.1
	check(Bees.combs(authority, e) == 2, "the colony builds a comb every few game days")
	var v := authority.vitals(1)
	v["health"] = 100.0
	r = authority.request_interact(1, {"kind": "entity", "id": hid})
	check(r.get("action", "") == "lift_cap" and int(r.get("combs", -1)) == 2, "E first lifts the kept hive's cap and shows its combs (question 1044)")
	r = authority.request_interact(1, {"kind": "entity", "id": hid})
	check(r.get("action", "") == "gather_honey" and r.get("stung", false) and authority.count_item(1, "honeycomb") == 1, "taking comb from a kept hive unsmoked stings")
	clock.hours += float(Bees.hive_cfg(e)["comb_hours"]) * 4.0
	check(Bees.combs(authority, e) == int(Bees.hive_cfg(e)["max_combs"]), "a kept hive fills up to its combs")
	# A hive far from wild bees never fills, even beside a full kept hive.
	var far := entities.add({"type": "beehive", "pos": (e["pos"] as Vector3) + Vector3(1.5, 0, 0), "stack": Quality.make_stack("bark_hive"),
		"bees": false, "combs": 0, "combs_h": clock.hours, "baited": true, "checked_day": floori(clock.hours / 24.0)}, true)
	var fe := entities.get_entity(far)
	var gone_trees := []
	for t in entities.of_type("tree"):
		if Bees.has_hive(t):
			gone_trees.append([t, t.get("gone_until", null)])
			t["gone_until"] = clock.hours + 24.0 * 40
	check(not Bees.wild_bees_near(authority, fe["pos"]), "with the wild colony gone, no wild bees are near")
	clock.hours += 24.0 * 30
	Bees.check_swarm(authority, far, fe)
	check(not bool(fe["bees"]), "a hive with no wild bees in range stays empty, even beside a full kept hive")
	for g in gone_trees:
		if g[1] == null:
			g[0].erase("gone_until")
		else:
			g[0]["gone_until"] = g[1]
	entities.remove(far)
	_test_bee_tie_ins(e)
	# Empty hives pick up; occupied ones give comb instead.
	_clear_inv()
	r = authority.request_interact(1, {"kind": "entity", "id": hid})
	if r.get("action", "") == "lift_cap":
		r = authority.request_interact(1, {"kind": "entity", "id": hid})
	check(r.get("action", "") == "gather_honey", "E on an occupied hive takes comb, not the hive")
	e["bees"] = false
	e["brood_h"] = clock.hours   # no brood left to take (question 1042)
	r = authority.request_interact(1, {"kind": "entity", "id": hid})
	check(r.get("action", "") == "pick_up_hive" and authority.count_item(1, "log_hive") == 1 and entities.get_entity(hid).is_empty(), "E picks up an empty hive")
	_clear_inv()
	clock.hours = saved_hours

func _put_player(at: Vector3) -> void:
	authority.players[1]["pos"] = at


func _test_m41_animals(site: Vector3i) -> void:
	print("-- M4.1 animals: spawning, fleeing, hunting, throwing, butchery, wolves")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the animal tests")
	var saved_hours := clock.hours
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	clock.hours = 48.0 + 12.0   # day 3, noon
	# Spawning keeps animals near the player, in their habitats.
	_put_player(at)
	for i in 6:
		clock.hours += 0.05
		Animals.keep_population(authority)
	var spawned := entities.typed("animal")
	var hab_ok := not spawned.is_empty()
	for e in spawned:
		var hab: String = Animals.spec(e["species"])["habitat"]
		if e["species"] == "wolf" or (hab == "water" and not Animals._water_at(authority, e["pos"])):
			hab_ok = false
		if (e["pos"] as Vector3).distance_to(at) > float(Animals.cfg("spawn")["despawn_m"]):
			hab_ok = false
	check(hab_ok, "animals spawn near the player by day, fish in water, no wolves at noon (%d: %s)" % [spawned.size(), ", ".join(spawned.map(func(e): return e["species"]))])
	_put_player(at + Vector3(500, 0, 0))
	Animals.keep_population(authority)
	# The 1024 m map has room 500 m away, so new animals may spawn there;
	# none of the ones near the start may stay.
	var left := true
	for e in entities.typed("animal"):
		if (e["pos"] as Vector3).distance_to(at) <= float(Animals.cfg("spawn")["despawn_m"]):
			left = false
		entities.remove(int(e["id"]))
	_put_player(at)
	check(left, "animals far from every player leave the world")
	# A hare runs from a player who comes close (walking: AnimalSenses).
	clock.hours = 48.0 + 19.0   # dusk: hares are active
	AnimalSenses.set_speed(authority, 1, 4.3)
	var hare := Animals.make("hare", at + Vector3(4, 0, 0))
	var hid := entities.add(hare)
	for i in 10:
		Animals.step(authority, hare, 0.1)
	check(hare["state"] == "flee" and (hare["pos"] as Vector3).distance_to(at) > 5.0,
		"a hare within %s runs away (now %s off)" % [Units.length(Animals.flee_distance(authority, hare)), Units.length((hare["pos"] as Vector3).distance_to(at))])
	entities.remove(hid)
	# Strike with a club until it dies: a carcass is left.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("club"))
	_select("club")
	hare = Animals.make("hare", at + Vector3(1.2, 0, 0))
	hid = entities.add(hare)
	var r := {}
	var hits := 0
	while entities.get_entity(hid).size() > 0 and hits < 10:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": hid})
		hits += 1
	check(r.get("killed", false) and entities.get_entity(int(r.get("carcass", -1))).get("type", "") == "carcass",
		"a club kills a hare in %d hits and leaves a carcass" % hits)
	var cid := int(r.get("carcass", -1))
	var tool_wore: bool = float(Inventory.held(authority.inventory(1)).get("dur", 0)) < float(Durability.max_of(Inventory.held(authority.inventory(1))))
	check(tool_wore, "striking wears the club")
	# Butcher it: skin, gut, joint.
	tick(5000)
	r = authority.request_swing(1, {"kind": "entity", "id": cid})
	check(not r.get("ok", true), "a club can't butcher")
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	_select("chert_flake")
	var swings := 0
	while entities.get_entity(cid).size() > 0 and swings < 40:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": cid})
		swings += 1
	check(authority.count_item(1, "hare_pelt") == 1 and authority.count_item(1, "meat_raw") == 2 and authority.count_item(1, "bone") == 2 and authority.count_item(1, "sinew") == 1,
		"butchering a hare with a sharp flake (%d swings) gives a pelt, 2 raw meat, 2 bones and sinew" % swings)
	var stone_axe := Butchery.swings_needed({"kind": "wolf", "step": 0}, "stone_hand_axe")
	check(stone_axe > Butchery.swings_needed({"kind": "wolf", "step": 0}, "chert_flake"), "a hand axe skins slower than a sharp flake")
	# A carcass left out spoils, and so does what it gives.
	var old := Butchery.make(Animals.make("trout", at))
	Butchery.spoil(authority, old, 400.0)
	check(float(old["spoil"]) >= 2.0 and Butchery.describe(old).contains("rotten"), "a carcass left out for days rots")
	var oid := entities.add(old)
	for i in Butchery.swings_needed(old, "chert_flake"):
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": oid})
	check(authority.count_item(1, "rotten_food") == 2 and authority.count_item(1, "fish_raw") == 0 and authority.count_item(1, "fish_skin") == 0,
		"a rotten trout guts into rotten food (its flesh and its skin)")
	# Throw a throwing stick at a hare 6 m off.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("throwing_stick"))
	_select("throwing_stick")
	hare = Animals.make("hare", at + Vector3(0, 0, 6))
	hare["hp"] = 100.0
	hid = entities.add(hare)
	var eye := at + Vector3(0, GameAuthority.EYE_HEIGHT, 0)
	tick(5000)
	r = Hunting.throw(authority, 1, (hare["pos"] as Vector3) + Vector3(0, 0.15, 0) - eye, 0.99)
	check(r.get("ok", false) and r.get("hit", false) and float(hare["hp"]) < 100.0 and hare["state"] == "flee",
		"a thrown stick close in always hits and the hare runs")
	var landed := entities.get_entity(int(r.get("landed", -1)))
	check(authority.count_item(1, "throwing_stick") == 0 and landed.get("item", "") == "throwing_stick",
		"the thrown stick lands on the ground to pick up again")
	check(Hunting.hit_chance("throwing_stick", 19.0, true) < 0.5 and Hunting.hit_chance("throwing_stick", 4.0, false) == 1.0,
		"far throws at a running animal mostly miss")
	entities.remove(hid)
	entities.remove(int(r.get("landed", -1)))
	# Better tools hit harder.
	check(Hunting.damage("wooden_spear", "strike", 90.0) > Hunting.damage("wooden_spear", "strike", 30.0) and Hunting.damage("wooden_spear", "strike", 50.0) > Hunting.damage("club", "strike", 50.0),
		"a better-made weapon hits harder; a spear harder than a club")
	check(FireHardening.hardenable("wooden_spear"), "a wooden spear can be fire-hardened")
	# Wolves: night only, bite, keep away from fire, give up when hurt.
	clock.hours = 48.0 + 12.0
	check(not Animals.night_on(authority, "wolf"), "no wolves by day")
	var any_night := false
	for d in range(1, 12):
		clock.hours = d * 24.0 + 23.0
		if Animals.night_on(authority, "wolf"):
			any_night = true
	check(any_night, "wolves come on some nights")
	clock.hours = 48.0 + 23.0
	var v := authority.vitals(1)
	v["health"] = 100.0
	var wolf := Animals.make("wolf", at + Vector3(1.0, 0, 0))
	var wid := entities.add(wolf)
	for i in 3:
		clock.hours += Animals.bite_hours(Animals.spec("wolf")) * 1.1
		Animals.step(authority, wolf, 0.1)
	check(Survival.health(v) < 100.0 and wolf["state"] == "hunt", "a wolf at night bites (health %d)" % roundi(Survival.health(v)))
	var f := Fires.make_fire(at + Vector3(0, 0, 0.5))
	f["stage"] = "fuel"
	f["burn_h"] = 100.0
	var fid := entities.add(f)
	var h0 := Survival.health(v)
	for i in 40:
		clock.hours += 0.001
		Animals.step(authority, wolf, 0.1)
	check(Survival.health(v) == h0 and (wolf["pos"] as Vector3).distance_to(f["pos"]) > float(Animals.spec("wolf")["fire_fear_m"]) - 0.5,
		"a wolf keeps out of the firelight (%s from the fire)" % Units.length((wolf["pos"] as Vector3).distance_to(f["pos"])))
	entities.remove(fid)
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("wooden_spear"))
	_select("wooden_spear")
	wolf["pos"] = at + Vector3(1.0, 0, 0)
	entities.moved(wid)
	for i in 2:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": wid})
	check(wolf["state"] == "flee" and float(wolf["hp"]) > 0.0, "two spear hits drive a wolf off")
	clock.hours = 72.0 + 8.0
	Animals.step(authority, wolf, 0.1)
	check(wolf["state"] == "flee" or wolf["state"] == "leave", "wolves leave by morning")
	entities.remove(wid)
	for e in entities.typed("animal"):
		entities.remove(int(e["id"]))
	_clear_inv()
	clock.hours = saved_hours
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_coppice() -> void:
	print("-- M4.1 coppice: hazel and willow give poles and willow rods")
	var hz := []
	var wl := []
	for e in entities.of_type("plant"):
		if e["species"] == "hazel_coppice":
			hz.append(e)
		elif e["species"] == "willow":
			wl.append(e)
	check(hz.size() > 5 and wl.size() > 5, "the world has hazel thicket in the forest and willow on the banks (%d, %d)" % [hz.size(), wl.size()])
	var ok_bank := true
	var maxd := 0.0
	for e in wl:
		var p: Vector3 = e["pos"]
		var wd: float = world.wdist(floori(p.x), floori(p.z))
		maxd = maxf(maxd, wd)
		if wd > 6.5:
			ok_bank = false
	check(ok_bank, "willow grows only near water (furthest %s)" % Units.length(maxd))
	# A grown stand (about a fifth of generated stands start young).
	var e: Dictionary = hz[0]
	for h in hz:
		if PlantGrowth.ready(h, clock.hours):
			e = h
			break
	var id := int(e["id"])
	var saved_pos: Vector3 = authority.players[1]["pos"]
	_put_player((e["pos"] as Vector3) + Vector3(1, 0, 0))
	_clear_inv()
	var r := authority.request_interact(1, {"kind": "entity", "id": id})
	check(not r.get("ok", true), "coppice shoots can't be pulled by hand")
	authority.give_stack(1, Quality.make_stack("stone_hand_axe"))
	_select("stone_hand_axe")
	var swings := 0
	while not Gathering.plant_picked(e) and swings < 20:
		tick(5000)
		r = authority.request_swing(1, {"kind": "entity", "id": id})
		swings += 1
	var pole = Inventory.get_slot(authority.inventory(1), _addr_of("pole"))
	check(authority.count_item(1, "pole") == 2 and authority.count_item(1, "withies") == 4 and pole != null and pole["state"]["parts"][0]["material"] == "hazel",
		"a hand axe cuts a hazel thicket (%d swings) into 2 green hazel poles and 4 willow rods" % swings)
	check(Gathering.dig_plant_swings(e, "chert_flake") > Gathering.dig_plant_swings(e, "stone_hand_axe"), "a sharp flake cuts shoots slower than an axe")
	check(GameData.recipe("wooden_spear")["input"] == "pole", "a wooden spear is carved from a pole (decided by Block)")
	_clear_inv()
	_put_player(saved_pos)


func _test_m41_traps(site: Vector3i) -> void:
	print("-- M4.1 traps: snares, deadfalls, fish traps, gorges; fish spear, inner bark and sinew cord")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the trap tests")
	var saved_hours := clock.hours
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	_clear_inv()
	# A snare from grass twine on open ground catches a hare some game hours later.
	var snare := Quality.make_stack("snare", 1, [{"material": "grass", "condition": "retted"}])
	authority.give_stack(1, snare)
	_select("snare")
	var r := authority.request_place(1, "", _top_target(Vector3i(site.x + 1, site.y, site.z)))
	check(r.get("ok", false) and authority.count_item(1, "snare") == 0, "a snare is set on the ground")
	var tid := int(r.get("id", -1))
	var t := entities.get_entity(tid)
	var hours := 0
	while str(t["catch"]) == "" and hours < 400:
		clock.hours += 1.0
		Traps.step(authority, tid, t)
		hours += 1
	check(str(t["catch"]) != "", "a set snare catches something within %d game hours (%s)" % [hours, t["catch"]])
	r = authority.request_interact(1, {"kind": "entity", "id": tid})
	var carc := entities.get_entity(int(r.get("carcass", -1)))
	check(r.get("action", "") == "take_catch" and carc.get("type", "") == "carcass", "E takes the catch as a carcass to butcher")
	check(Traps.break_chance(t) > Traps.break_chance({"kind": "snare", "stack": Quality.make_stack("snare", 1, [{"material": "sinew", "condition": "retted"}])}),
		"grass twine snaps more often than sinew")
	entities.remove(int(r.get("carcass", -1)))
	if entities.get_entity(tid).size() > 0:
		r = authority.request_interact(1, {"kind": "entity", "id": tid})
		check(r.get("action", "") == "take_trap" and authority.count_item(1, "snare") == 1, "an empty snare is taken back up with E")
	else:
		check(r.get("broke", false), "the snare snapped on the catch and is gone")
	# A deadfall needs a heavy stone, kept with it.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("deadfall"))
	_select("deadfall")
	r = authority.request_place(1, "", _top_target(Vector3i(site.x + 3, site.y, site.z)))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("stone"), "a deadfall needs a heavy stone")
	authority.give_stack(1, Quality.make_stack("granite_rubble"))
	r = authority.request_place(1, "", _top_target(Vector3i(site.x + 3, site.y, site.z)))
	check(r.get("ok", false) and authority.count_item(1, "granite_rubble") == 0, "with a stone it is set, the stone propped over it")
	r = authority.request_interact(1, {"kind": "entity", "id": int(r.get("id", -1))})
	check(authority.count_item(1, "deadfall") == 1 and authority.count_item(1, "granite_rubble") == 1, "taking it up gives back the trigger and the stone")
	# Water traps go in water deep enough.
	var spot = null
	for z in range(0, world.size_blocks.z, 4):
		for x in range(0, world.size_blocks.x, 4):
			spot = Animals.water_spot(authority, x + 0.5, z + 0.5, 0.6)
			if spot != null:
				break
		if spot != null:
			break
	check(spot != null, "found water deep enough for a fish trap")
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("fish_trap"))
	_select("fish_trap")
	r = authority.request_place(1, "", _top_target(Vector3i(site.x + 1, site.y, site.z)))
	check(not r.get("ok", true), "a fish trap can't be set on dry ground")
	_put_player((spot as Vector3) + Vector3(0.8, 0, 0))
	r = authority.request_place(1, "", {"kind": "water", "position": spot, "micro": Vector3i(floori(spot.x * 2), floori(spot.y * 2), floori(spot.z * 2))})
	check(r.get("ok", false), "a fish trap is set in the water")
	var fid := int(r.get("id", -1))
	var ft := entities.get_entity(fid)
	hours = 0
	while str(ft["catch"]) == "" and hours < 400:
		clock.hours += 1.0
		Traps.step(authority, fid, ft)
		hours += 1
	# Any river or lake fish that lives in its water and month (FishWaters) counts:
	# grayling, roach and the rest joined trout, perch and eel on 2026-12-24.
	check(str(ft["catch"]) != "" and str(Animals.spec(str(ft["catch"])).get("habitat", "")) == "water",
		"the fish trap catches a fish (%s) within %d game hours" % [ft["catch"], hours])
	entities.remove(fid)
	# A gorge line needs bait.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("gorge_line"))
	_select("gorge_line")
	r = authority.request_place(1, "", {"kind": "water", "position": spot})
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("bait"), "a gorge line needs bait")
	authority.give_stack(1, Quality.make_stack("meat_raw"))
	r = authority.request_place(1, "", {"kind": "water", "position": spot})
	check(r.get("ok", false) and authority.count_item(1, "meat_raw") == 0, "baited with raw meat, it is set")
	entities.remove(int(r.get("id", -1)))
	# The leister is made for fish.
	check(Hunting.damage("leister", "strike", 50.0) * 3.0 > Hunting.damage("wooden_spear", "strike", 50.0), "a fish spear strikes fish far harder than its plain damage")
	# Inner-bark and sinew cord.
	var bast := Crafting.output_stack({"src": Quality.make_stack("withies"), "recipe": "bast_cord", "taken": {}, "surface": "ground"}, {}, "hands", -1.0)
	var sin := Crafting.output_stack({"src": Quality.make_stack("sinew"), "recipe": "sinew_cord", "taken": {}, "surface": "ground"}, {}, "hands", -1.0)
	check(bast.get("item", "") == "cordage" and bast["state"]["parts"][0]["material"] == "willow_bast" and sin["state"]["parts"][0]["material"] == "sinew",
		"willow rods twist into inner-bark cord and sinew into sinew cord")
	_clear_inv()
	clock.hours = saved_hours
	_put_player(saved_pos)
	authority.survival_frozen = false


## Beekeeping tie-ins (asked for by Block): flowers, pollination, propolis,
## healing, sealing, mead, honey preserving and honey flatbread.
func _test_bee_tie_ins(hive: Dictionary) -> void:
	print("-- M4.1 beekeeping tie-ins: flowers, pollination, propolis, mead, honey foods")
	_clear_inv()
	var fc := Bees.forage_cfg()
	var fm := Bees.forage_mult(authority, hive["pos"])
	check(fm in [float(fc["rich_mult"]), 1.0, float(fc["poor_mult"])], "a kept hive counts the flowers around it (x%.2f comb time)" % fm)
	check(is_equal_approx(Bees.forage_mult(authority, Vector3(-500, 40, -500)), float(fc["poor_mult"])), "no flowers nearby means slower comb")
	# Pollination: a dandelion patch near a colony grows back sooner.
	var dand: Dictionary = {}
	for p in entities.of_type("plant"):
		if p["species"] == "dandelion" and not Gathering.plant_picked(p) and PlantGrowth.ready(p, clock.hours):
			dand = p
			break
	check(not dand.is_empty(), "found a dandelion patch")
	if not dand.is_empty():
		var saved_pos: Vector3 = hive["pos"]
		var saved_bees: bool = hive["bees"]
		hive["pos"] = (dand["pos"] as Vector3) + Vector3(2, 0, 0)
		entities.moved(int(hive["id"]))   # keep the spatial index right
		hive["bees"] = true
		check(Bees.pollinated(authority, dand), "a colony near a flowering patch pollinates it")
		_stand((dand["pos"] as Vector3) + Vector3(0.6, 0.3, 0))
		authority.request_interact(1, {"kind": "entity", "id": dand["id"]})
		var days := float(GameData.plant("dandelion")["regrow_days"])
		check(Gathering.plant_picked(dand) and Gathering.regrow_left(authority, dand) <= days * 24.0 * float(fc["pollinated_regrow"]) + 0.01, "a pollinated patch grows back sooner")
		var back_h := float(dand.get("picked_h", 0.0)) + days * 24.0 * float(fc["pollinated_regrow"]) + 0.1
		var regrown := dand.duplicate()
		regrown["sown_h"] = regrown.get("picked_h", 0.0)
		regrown.erase("picked_h")
		check(PlantGrowth.ready(regrown, back_h), "a pollinated patch is grown and gatherable once its shorter regrow time has passed")
		hive["pos"] = saved_pos
		entities.moved(int(hive["id"]))
		hive["bees"] = saved_bees
		dand.erase("picked_h")
		dand.erase("regrow_mult")
	check(not Bees.pollinated(authority, {"species": "nettle", "pos": hive["pos"]}), "wind-pollinated nettles don't count")
	# Propolis comes with each comb; it heals and seals.
	_clear_inv()
	hive["bees"] = true
	hive["combs"] = 2
	hive["combs_h"] = clock.hours
	_stand((hive["pos"] as Vector3) + Vector3(0, 0, -1.0))
	hive["cap_h"] = clock.hours   # the cap is up (question 1044)
	var r := authority.request_interact(1, {"kind": "entity", "id": hive["id"]})
	check(r.get("action", "") == "gather_honey" and authority.count_item(1, "propolis") == 1, "each comb comes with a lump of propolis")
	var v := authority.vitals(1)
	v["health"] = 50.0
	_select("propolis")
	authority.request_eat(1, "")
	check(is_equal_approx(Survival.health(v), 50.0 + float(GameData.item("propolis")["heal"])), "chewing propolis heals (health %.0f)" % Survival.health(v))
	_clear_inv()
	authority.give(1, "propolis", 1)
	authority.give_stack(1, Quality.make_stack("bark_container"))
	_select("propolis")
	r = authority.request_place(1, "", {})
	check(r.get("action", "") == "seal" and authority.count_item(1, "propolis") == 0, "propolis seals a bark container like pitch")
	# Mead: honey dissolved in a full watertight container ferments.
	var cont: Dictionary = {}
	for pair in Inventory.stacks(authority.inventory(1)):
		if pair[1]["item"] == "bark_container":
			cont = pair[1]
	cont["water_l"] = WaterContainers.capacity("bark_container")
	authority.give(1, "honeycomb", 1)
	_select("honeycomb")
	r = authority.request_place(1, "", {})
	check(r.get("action", "") == "start_mead" and authority.count_item(1, "honeycomb") == 0 and authority.count_item(1, "beeswax") == 1, "honey dissolves into a full sealed container; the wax is kept")
	check(not Bees.is_mead(authority, cont), "it isn't mead straight away")
	clock.hours += float(Bees.mead_cfg()["ferment_hours"]) + 0.1
	check(Bees.is_mead(authority, cont), "it ferments into mead in about a week")
	v["water"] = 50.0
	var k0 := float(v["kcal"])
	_select("bark_container")
	r = authority.request_place(1, "", {})
	check(r.get("action", "") == "drink" and float(v["kcal"]) > k0, "a sip of mead gives water and food energy")
	# Honey foods.
	for rid in ["honeyed_meat", "honeyed_fish", "honey_flatbread_acorn", "honey_flatbread_cattail"]:
		var rc := GameData.recipe(rid)
		check((rc["stages"][0]["uses"] as Dictionary).has("honeycomb"), "%s uses honeycomb" % rid)
	check(float(GameData.item("honeyed_meat")["spoil"]["keeps_h"]) > float(GameData.item("meat_cooked")["spoil"]["keeps_h"]) * 10.0, "meat sealed in honey keeps for months")
	_clear_inv()

func _weave_trap(site: Vector3i, wrong: int) -> Dictionary:
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	_clear_inv()
	_give_raw("withies", "willow", "green", 15)
	authority.give_stack(1, Quality.make_stack("root_lashing", 2))
	_select("withies")
	var w := authority.request_place(1, "", _top_target(site))
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, "fish_trap")
	var e := entities.get_entity(wid)
	var r := GameData.recipe("fish_trap")
	var last := {}
	for i in Weaving.total(r):
		tick(5000)
		var over := Weaving.target(r, e, i) == "X"
		if i < wrong:
			over = not over
		last = authority.request_craft_weave(1, wid, i, over)
		if last.get("ruined", false) or last.get("completed", false):
			break
	last["wid"] = wid
	return last


func _test_m41_weaving(site: Vector3i) -> void:
	print("-- M4.1 weaving: over and under on a grid")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the weaving tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var r := GameData.recipe("fish_trap")
	check(Weaving.is_weave(r) and Skills.kind_of(r) == "weave" and r["output"] == "fish_trap", "the basket fish trap is woven (its own weaving skill)")
	# Out of order and wrong crossings.
	_clear_inv()
	_give_raw("withies", "willow", "green", 15)
	authority.give_stack(1, Quality.make_stack("root_lashing", 2))
	_select("withies")
	var w := authority.request_place(1, "", _top_target(site))
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, "fish_trap")
	var e := entities.get_entity(wid)
	var res := authority.request_craft_weave(1, wid, int(e["w"]) + 1, true)
	check(not res.get("ok", true) and str(res.get("reason", "")).contains("row"), "weaving goes row by row")
	tick(5000)
	res = authority.request_craft_weave(1, wid, 0, Weaving.target(r, e, 0) != "X")
	check(res.get("ok", false) and res.get("mistake", false) and int(e["mistakes"]) == 1, "a crossing against the pattern is a mistake")
	tick(5000)
	res = authority.request_craft_weave(1, wid, 0, true)
	check(not res.get("ok", true), "a woven crossing can't be woven again")
	entities.remove(wid)
	# A clean weave and one with mistakes.
	var clean := _weave_trap(site, 0)
	var cs: Dictionary = clean.get("output", {})
	check(clean.get("completed", false) and cs.get("item", "") == "fish_trap" and authority.count_item(1, "withies") == 0 and authority.count_item(1, "root_lashing") == 0,
		"every crossing matched: a fish trap, using 15 willow rods and 2 root lashing")
	var sloppy := _weave_trap(site + Vector3i(2, 0, 0), 3)
	check(sloppy.get("completed", false) and float(sloppy["output"]["q"]) < float(cs["q"]),
		"wrong crossings lower its quality (%d vs %d)" % [roundi(float(sloppy["output"]["q"])), roundi(float(cs["q"]))])
	var ruined := _weave_trap(site + Vector3i(4, 0, 0), int(r["max_mistakes"]) + 1)
	check(ruined.get("ruined", false) and entities.get_entity(int(ruined["wid"])).is_empty() and authority.count_item(1, "withies") == 15 and authority.count_item(1, "root_lashing") == 2,
		"too many mistakes: the weave is unpicked and nothing is used up")
	check(GuideBook.plain("recipe:fish_trap").contains("right click under"), "the recipe page explains over and under")
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


func _scrape_pelt(site: Vector3i, with_brush: bool) -> Dictionary:
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("hare_pelt"))
	if with_brush:
		authority.give_stack(1, Quality.make_stack("grass_brush"))
	_select("hare_pelt")
	var w := authority.request_place(1, "", _top_target(site))
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, "scrape_hare")
	_hold_last("scraper")
	var r := {}
	for i in 30:
		tick(5000)
		r = authority.request_swing(1, _fire_at(wid))
		if r.get("completed", false) or r.get("stage_done", false):
			break
	if r.get("stage_done", false):
		_hold_last("grass_brush")
		r = _work_until_done(wid)
	return r


func _test_m41_hides(site: Vector3i) -> void:
	print("-- M4.1 hide work: scraping, rawhide, brain tanning, smoke, clothing, grass uses")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the hide tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	var saved_hours := clock.hours
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	check(str(GameData.animals_cfg("carcass")["hare"]).contains("brains") and str(GameData.animals_cfg("carcass")["wolf"]).contains("brains"),
		"jointing a hare or wolf gives its brains")
	var rot := Quality.make_stack("hare_pelt")
	Spoilage.rot(rot)
	check(Spoilage.perishable("hare_pelt") and rot["item"] == "rotten_hide", "a fresh pelt spoils, into a rotten hide")
	# Scraping with the stone scraper; the grass brush is an optional step that helps.
	var plain := _scrape_pelt(site, false)
	var brushed := _scrape_pelt(site + Vector3i(2, 0, 0), true)
	var ps: Dictionary = plain.get("output", {})
	var bs: Dictionary = brushed.get("output", {})
	check(plain.get("completed", false) and ps.get("item", "") == "hare_pelt_scraped" and ps["state"]["parts"][0]["condition"] == "scraped",
		"a stone scraper fleshes a fresh hare pelt into a scraped pelt")
	check(brushed.get("completed", false) and float(bs.get("q", 0)) > float(ps.get("q", 0)),
		"brushing it clean with a grass brush raises its quality (%d vs %d)" % [roundi(float(bs.get("q", 0))), roundi(float(ps.get("q", 0)))])
	# Drying on a rack away from a fire: rawhide.
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var rack := {"type": "rack", "pos": at + Vector3(6.0, 0, 0), "stacks": [ps.duplicate(true)]}
	check(DryingRacks.hangs("hare_pelt_scraped") and DryingRacks.hangs("hare_pelt_brained") and not DryingRacks.hangs("hare_pelt"),
		"scraped and brain-tanned pelts hang on a rack; a fresh one must be scraped first")
	DryingRacks.dry_food(authority, rack, DryingRacks.dry_hours("hare_pelt_scraped") + 0.5, 12.0 + DryingRacks.dry_hours("hare_pelt_scraped"))
	check(rack["stacks"][0]["item"] == "hare_rawhide", "a scraped pelt dries stiff into rawhide on the rack")
	var thong := Crafting.output_stack({"src": Quality.make_stack("wolf_rawhide"), "recipe": "thong_wolf", "taken": {}, "surface": "ground"}, {}, "chert_flake", 50.0)
	check(thong.get("item", "") == "cordage" and int(thong["count"]) == 8 and thong["state"]["parts"][0]["material"] == "rawhide",
		"wolf rawhide cuts into 8 lengths of rawhide strip")
	check(WaterContainers.holds_water("rawhide_bag") and HotStones.is_vessel_item("rawhide_bag") and Sealing.leak_rate("rawhide_bag") < Sealing.leak_rate("bark_tub"),
		"a rawhide boiling bag holds water for hot-stone boiling and leaks less than a bark tub")
	# Brain tanning, then smoke by a fire; a smudge of green grass speeds it.
	var brained := Crafting.output_stack({"src": ps.duplicate(true), "recipe": "brain_tan_hare", "taken": {"brains": [Quality.make_stack("brains")]}, "surface": "ground"}, {}, "scraper", 50.0)
	check(brained.get("item", "") == "hare_pelt_brained", "brains worked into a scraped pelt give a brain-tanned pelt")
	var cold := {"type": "rack", "pos": at + Vector3(6.0, 0, 2.0), "stacks": [brained.duplicate(true)]}
	DryingRacks.dry_food(authority, cold, 8.0, 30.0)
	check(cold["stacks"][0]["item"] == "hare_pelt_brained" and DryingRacks.describe(cold)[1].contains("smoke"),
		"without smoke a brain-tanned pelt waits: %s" % DryingRacks.describe(cold)[1])
	var f := Fires.make_fire(at)
	f["stage"] = "fuel"
	f["burn_h"] = 100.0
	f["wood"] = "birch"
	var fid := entities.add(f, true)
	var r1 := {"type": "rack", "pos": at + Vector3(1.0, 0, 0), "stacks": [brained.duplicate(true)]}
	DryingRacks.dry_food(authority, r1, 2.0, 40.0)
	var plain_smoke := float(r1["stacks"][0].get("smoke", 0.0))
	clock.hours = 40.0
	_clear_inv()
	_give_raw("cut_grass", "grass", "retted", 1)
	check(not Smudge.wants(f, Inventory.stacks(authority.inventory(1))[0][1]), "dry grass doesn't make a smudge")
	_clear_inv()
	_give_raw("cut_grass", "grass", "fresh", 4)
	_select("cut_grass")
	_stand(at + Vector3(0, 0, 1.0))
	var sr := authority.request_place(1, "", {"kind": "entity", "id": fid})
	check(sr.get("action", "") == "smudge" and Smudge.active(entities.get_entity(fid), 40.1), "green grass on a burning fire makes a smudge")
	authority.request_place(1, "", {"kind": "entity", "id": fid})
	authority.request_place(1, "", {"kind": "entity", "id": fid})
	var r2 := {"type": "rack", "pos": at + Vector3(0, 0, -1.0), "stacks": [brained.duplicate(true)]}
	DryingRacks.dry_food(authority, r2, 2.0, 42.0)
	check(float(r2["stacks"][0].get("smoke", 0.0)) > plain_smoke * 1.2, "a smudge smokes hides faster (%.1f vs %.1f h)" % [float(r2["stacks"][0].get("smoke", 0.0)), plain_smoke])
	DryingRacks.dry_food(authority, r1, Smoking.smoke_hours("hare_pelt_brained"), 50.0)
	check(r1["stacks"][0]["item"] == "hare_fur" and r1["stacks"][0]["state"]["parts"][0]["condition"] == "tanned", "smoke sets the tan: tanned hare fur")
	entities.remove(fid)
	var bare := Crafting.output_stack({"src": Quality.make_stack("wolf_pelt_scraped"), "recipe": "dehair_wolf", "taken": {}, "surface": "ground"}, {}, "scraper", 50.0)
	check(bare.get("item", "") == "wolf_hide_bare" and GameData.recipe("brain_tan_bare")["output"] == "hide_brained" and GameData.item("hide_brained")["smokes_into"] == "leather",
		"a dehaired wolf hide brain-tans and smokes into leather")
	# Clothing: foot wraps stuffed with grass; warmth by quality and wetness.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("hare_fur", 2))
	authority.give_stack(1, Quality.make_stack("cordage", 2))
	_give_raw("cut_grass", "grass", "retted", 4)
	_select("hare_fur")
	var w := authority.request_place(1, "", _top_target(site + Vector3i(0, 0, 2)))
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, "foot_wraps")
	_hold_last("chert_flake")
	var fr := _work_until_done(wid)
	var wraps: Dictionary = fr.get("output", {})
	check(fr.get("completed", false) and wraps.get("item", "") == "foot_wraps" and bool(wraps.get("stuffed", false)) and authority.count_item(1, "cut_grass") == 0,
		"fur foot wraps are laced from hare fur and stuffed with grass")
	var unstuffed := wraps.duplicate(true)
	unstuffed.erase("stuffed")
	check(Clothing.warmth(wraps, 0.0) > Clothing.warmth(unstuffed, 0.0), "grass stuffing makes them warmer")
	check(Clothing.slot_of("fur_cloak") == "jacket" and Clothing.slot_of("foot_wraps") == "shoes" and Clothing.slot_of("fur_mitts") == "gloves",
		"cloak, foot wraps and mitts go in Block's jacket, shoes and gloves slots")
	var cloak := Quality.make_stack("fur_cloak")
	var v := authority.vitals(1)
	var wet0 := float(v.get("wet", 0.0))
	v["wet"] = 0.0
	var bare_c := Survival.comfort_c(v)
	var dressed := Survival.comfort_c(v, [cloak, wraps])
	v["wet"] = 100.0
	var soaked := Survival.comfort_c(v, [cloak, wraps]) - Survival.comfort_c(v)
	v["wet"] = wet0
	check(dressed < bare_c - 4.0, "a fur cloak and foot wraps lower the warmth you need (%s)" % Units.temp_diff(dressed - bare_c))
	check(soaked > dressed - bare_c, "soaked, untreated fur keeps you less warm (%s vs %s)" % [Units.temp_diff(soaked), Units.temp_diff(dressed - bare_c)])
	var poor := cloak.duplicate(true)
	poor["q"] = 10.0
	check(Clothing.warmth(poor, 0.0) < Clothing.warmth(cloak, 0.0), "a poorer cloak is less warm")
	check(Clothing.comfort_shift([cloak, cloak.duplicate(true)], 0.0) == Clothing.comfort_shift([cloak], 0.0), "only one piece counts per slot")
	_clear_inv()
	clock.hours = saved_hours
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_tool_forms(site: Vector3i) -> void:
	print("-- M4.1 tool forms: form actions, edge material, stone-tipped spear, birch tar")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the tool form tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	check(ToolDefs.form_of("stone_knife") == "knife" and ToolDefs.form_of("stone_tipped_spear") == "spear" and ToolDefs.form_of("spear_point") == "point",
		"tools and heads name their form")
	check(ToolDefs.tool_data("wooden_spear").has("throw") and ToolDefs.tool_data("stone_tipped_spear")["strike"]["damage"] > ToolDefs.tool_data("wooden_spear")["strike"]["damage"],
		"spears share the spear form's actions; a stone point hits harder")
	# The edge material scales durability: chert is the reference.
	var knife := Quality.make_stack("stone_knife")
	check(is_equal_approx(ToolDefs.edge_mult(knife), 1.0), "a chert edge is the reference (x1.0)")
	var soft := knife.duplicate(true)
	soft["state"]["parts"][0]["material"] = "limestone"
	check(is_equal_approx(ToolDefs.edge_mult(soft), 1.0), "a material without edge_retention leaves durability alone")
	var mats: Dictionary = GameData.material("chert")["traits"]
	var saved_er: float = mats["edge_retention"]
	mats["edge_retention"] = saved_er * 0.5
	check(Durability.max_of(Quality.make_stack("stone_knife")) < Durability.max_of(knife) * 0.6 or ToolDefs.edge_mult(Quality.make_stack("stone_knife")) < 0.6,
		"a material that holds its edge half as long halves the tool's durability")
	mats["edge_retention"] = saved_er
	# Knap a point, haft it on a pole with birch tar.
	var pt := Crafting.output_stack({"src": Quality.make_stack("chert_flake"), "recipe": "spear_point", "taken": {}, "surface": "stone"}, {}, "hammerstone", 50.0)
	check(pt.get("item", "") == "spear_point" and pt["state"]["parts"][0]["material"] == "chert", "a flake is knapped into a chert spear point")
	_clear_inv()
	_give_raw("pole", "hazel", "seasoned", 1)
	authority.give_stack(1, pt)
	authority.give_stack(1, Quality.make_stack("cordage", 1))
	authority.give_stack(1, Quality.make_stack("birch_tar", 1))
	_hold_last("chert_flake")
	var r: Dictionary = load("res://tests/hand_join_helper.gd").make(self, authority, "stone_tipped_spear")   # in the hands (Block, 2026-12-26)
	var sp: Dictionary = r.get("output", {})
	var w := {}
	var wid := -1
	check(r.get("completed", false) and sp.get("item", "") == "stone_tipped_spear" and authority.count_item(1, "birch_tar") == 0 and authority.count_item(1, "spear_point") == 0,
		"a pole, a point, birch tar and cordage make a stone-tipped spear")
	check(sp.get("state", {}).get("mods", []).has(1.15), "birch tar glues best (x1.15)")
	# Birch tar needs a fire beside the work.
	_clear_inv()
	_give_raw("birch_bark", "birch_bark", "retted", 8)
	_select("birch_bark")
	w = authority.request_place(1, "", _top_target(site + Vector3i(2, 0, 0)))
	wid = w.get("id", -1)
	authority.request_craft_choose(1, wid, "birch_tar")
	_hold_last(ToolDefs.HAND)
	r = _work_until_done(wid, 8)
	check(not r.get("completed", false) and str(r.get("reason", "")).contains("fire"), "condensing birch tar needs a fire beside the work")
	var f := Fires.make_fire(Vector3(site.x + 2.5, site.y + 1, site.z + 1.2))
	f["stage"] = "fuel"
	f["burn_h"] = 100.0
	var fid := entities.add(f, true)
	r = _work_until_done(wid, 20)
	check(r.get("completed", false) and authority.count_item(1, "birch_tar") == 1 and authority.count_item(1, "birch_bark") == 0, "8 birch bark by a fire give 1 birch tar")
	entities.remove(fid)
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


## Answered trail questions (Block, 2026-12-17): Q75 numbers, Q76 game trails
## and animal routes, Q77 trail speed, Q78 sand tracks, clay, trampling.
func _test_answered_trails(gs: Vector3i) -> void:
	print("-- answered questions: trail numbers, game trails, routes, speed, sand, clay, trampling")
	var stg: Dictionary = Trails.cfg()["stages"]
	check(_approx(float(stg["trodden"]), 5.0) and _approx(float(stg["bare"]), 50.0) and _approx(float(stg["packed"]), 300.0)
		and float(Trails.cfg()["max_wear"]) > 300.0, "trail stages come at 5, 50 and 300 passes, wear capped above packed (Q75)")
	check(gs != Vector3i(-1, -1, -1), "found a grass site for the trail answers")
	if gs == Vector3i(-1, -1, -1):
		return
	# Q76: old game trails to water, laid once per world (fresh trail state:
	# earlier tests jump the clock by weeks, which fades the laid trails).
	var kept_state: Dictionary = authority.trails
	authority.trails = Trails.new_state()
	authority.cure_now()
	# Chunk streaming: they are laid around players as they first come near.
	check(not (authority.trails.get("seeded_cells", {}) as Dictionary).is_empty() and not bool(authority.trails.get("seeded", false)),
		"the game trails around the player are laid once, as the player first comes near (%d cells)" % (authority.trails.get("seeded_cells", {}) as Dictionary).size())
	var bare_w := Trails.stage_at("bare")
	var trail_cols := 0
	var at_bank := 0
	for k in authority.trails["wear"]:
		if Trails.wear_at(authority, k) >= bare_w:
			trail_cols += 1
			if world.wdist(k.x, k.y) <= 4.0:
				at_bank += 1
	check(trail_cols > 200 and at_bank > 5, "game trails of bare earth run down to the water (%d columns, %d at the bank)" % [trail_cols, at_bank])
	var again := Trails.seed_game_trails(authority)
	check(again > 0 and bool(authority.trails["seeded"]), "laying them is deterministic (%d trails)" % again)
	# Q76: animals keep to routes between water and cover, drawn to trails.
	var hare := Animals.make("hare", Vector3.ZERO)
	var spot := Vector3.INF
	for k in authority.trails["wear"]:
		var wd := world.wdist(k.x, k.y)
		if wd > 12.0 and wd < 20.0:
			var p = Animals.land_spot(authority, k.x + 0.5, k.y + 0.5, float(world.surface_block_y(k.x, k.y) + 1))
			if p != null:
				spot = p
				break
	check(spot != Vector3.INF, "found a dry spot on a game trail")
	if spot != Vector3.INF:
		hare["pos"] = spot
		hare["route"] = "water"
		var g = Animals.route_goal(authority, hare)
		check(g != null and Animals.water_m(authority, g.x, g.z) < Animals.water_m(authority, spot.x, spot.z),
			"an animal heading for water steps toward it")
		hare["route"] = "cover"
		g = Animals.route_goal(authority, hare)
		check(g != null and Animals.water_m(authority, g.x, g.z) > Animals.water_m(authority, spot.x, spot.z),
			"and back toward cover the other way")
	# Q77: trails are faster to walk, tall grass slower.
	var k0 := Vector2i(gs.x, gs.z)
	authority.trails["wear"][k0] = [Trails.stage_at("packed") + 1.0, clock.hours]
	var feet := Vector3(gs.x + 0.5, gs.y + 1.0, gs.z + 0.5)
	var fast := Trails.ground_speed(authority, feet)
	authority.trails["wear"].erase(k0)
	var in_grass := 1.0
	for dx in range(1, 6):
		var b := Vector3i(gs.x + dx, gs.y, gs.z)
		if TallGrass.at_block(authority, b) >= 1.0:
			in_grass = Trails.ground_speed(authority, Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5))
			break
	check(fast > 1.0 and in_grass < 1.0, "walking a packed trail is faster (x%.2f) and pushing through tall grass slower (x%.2f)" % [fast, in_grass])
	# Q78: sand takes tracks that smooth over, clay packs hard and loosens back to clay.
	var sb := Vector3i(gs.x + 2, gs.y, gs.z + 1)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			world.set_block(sb.x + dx, sb.y, sb.z + dz, VoxelDefs.SAND)
	var ks := Vector2i(sb.x, sb.z)
	Trails.tread(authority, sb, 1.0)
	check(world.get_block(sb.x, sb.y, sb.z) == VoxelDefs.LOOSE_SAND and authority.trails["tracks"].has(ks), "one step on flat sand leaves tracks (loose sand)")
	authority.trails["fade_h"] = -1.0
	clock.hours += 30.0
	Trails.fade(authority)
	check(world.get_block(sb.x, sb.y, sb.z) == VoxelDefs.SAND and not authority.trails["tracks"].has(ks), "the tracks smooth over within a day or so")
	var cb := Vector3i(gs.x + 4, gs.y, gs.z + 1)
	world.set_block(cb.x, cb.y, cb.z, VoxelDefs.CLAY)
	var kc := Vector2i(cb.x, cb.z)
	Trails.tread(authority, cb, Trails.stage_at("packed") + 1.0)
	check(world.get_block(cb.x, cb.y, cb.z) == Trails.packed(), "clay packs hard under heavy use")
	authority.trails["wear"][kc] = [1.0, clock.hours]
	authority.trails["fade_h"] = -1.0
	Trails.fade(authority)
	check(world.get_block(cb.x, cb.y, cb.z) == VoxelDefs.CLAY, "and loosens back into clay, not dirt")
	var gb := Vector3i(gs.x + 5, gs.y, gs.z + 1)
	world.set_block(gb.x, gb.y, gb.z, VoxelDefs.GRAVEL)
	Trails.tread(authority, gb, 10.0)
	check(Trails.wear_at(authority, Vector2i(gb.x, gb.z)) == 0.0, "gravel doesn't wear")
	# Q78: walkers trample wild plant patches and seedlings.
	var pb := Vector3i(gs.x + 5, gs.y, gs.z + 2)
	var nettle := Gathering.make_plant("nettle", Vector3(pb.x + 0.5, pb.y + 1.0, pb.z + 0.5))
	var nid := entities.add(nettle)
	var ne := entities.get_entity(nid)
	check(not Gathering.plant_picked(ne), "a nettle patch stands on the path")
	for i in 6:
		Trails.tread(authority, pb, 1.0)
	check(Gathering.plant_picked(ne) and ne.get("trampled", false), "walked over enough, it's trampled and grows over")
	entities.remove(nid)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			world.set_block(sb.x + dx, sb.y, sb.z + dz, VoxelDefs.GRASS)
	for v in [cb, gb]:
		world.set_block(v.x, v.y, v.z, VoxelDefs.GRASS)
	authority.trails = kept_state



func _test_trails(gs: Vector3i) -> void:
	print("-- trails from packed ground")
	var c := Trails.cfg()
	var pk := Trails.packed()
	check(pk > 0 and VoxelDefs.solid(pk), "packed earth is a solid block")
	check(VoxelDefs.toughness(pk) > VoxelDefs.toughness(VoxelDefs.GRASS), "packed earth is harder to loosen than grass")
	check(BlockTextures.is_textured(pk, 0) and BlockTextures.is_textured(pk, 2), "packed earth has its textures")
	check(gs != Vector3i(-1, -1, -1), "found a grass site for a trail")
	if gs == Vector3i(-1, -1, -1):
		return
	var pid: int = authority.players.keys()[0]
	var keep_pos: Vector3 = authority.players[pid]["pos"]
	var y := float(gs.y + 1)
	var a_pos := Vector3(gs.x + 0.5, y, gs.z + 0.5)
	var b_pos := Vector3(gs.x + 1.5, y, gs.z + 0.5)
	var ka := Vector2i(gs.x, gs.z)
	var kb := Vector2i(gs.x + 1, gs.z)
	authority.update_player_position(pid, a_pos + Vector3(0, 0, 10))   # a teleport leaves no wear
	authority.update_player_position(pid, a_pos)
	check(Trails.wear_at(authority, ka) == 0.0, "arriving by teleport wears nothing")
	# Walk back and forth between two blocks.
	var passes := 0
	var stg: Dictionary = c["stages"]
	check(float(stg["bare"]) / float(stg["trodden"]) >= 4.0 and float(stg["packed"]) / float(stg["bare"]) >= 4.0,
		"each trail stage takes several times the walking of the one before (Block: slow, first stages quick)")
	while Trails.wear_at(authority, kb) < float(stg["trodden"]):
		authority.update_player_position(pid, b_pos)
		authority.update_player_position(pid, a_pos)
		passes += 1
	check(passes == ceili(float(stg["trodden"]) / float(c["walkers"]["player"])), "each step onto a block adds the walker's wear")
	check(Trails.holds(authority, kb), "a trodden column holds against grass creeping back")
	if TallGrass.stand_y(world, kb.x, kb.y) >= 0:
		check(TallGrass.growth(authority.grass, kb.x, kb.y, clock.hours) < 0.1, "trodden tall grass is flattened")
	check(world.get_block(gs.x + 1, gs.y, gs.z) == Trails.trodden(), "trodden ground is grass pressed flat (its own look, Block 2026-12-20)")
	while Trails.wear_at(authority, kb) < float(stg["bare"]):
		authority.update_player_position(pid, b_pos)
		authority.update_player_position(pid, a_pos)
	check(world.get_block(gs.x + 1, gs.y, gs.z) == Trails.trail_earth(), "a well-walked path wears down to bare trail earth, not plain dirt")
	while Trails.wear_at(authority, kb) < float(stg["packed"]):
		authority.update_player_position(pid, b_pos)
		authority.update_player_position(pid, a_pos)
	check(world.get_block(gs.x + 1, gs.y, gs.z) == pk and world.get_block(gs.x, gs.y, gs.z) == pk, "a well-walked path packs into packed earth")
	for i in int(float(c["max_wear"]) - float(stg["packed"])) + 5:
		authority.update_player_position(pid, b_pos)
		authority.update_player_position(pid, a_pos)
	check(Trails.wear_at(authority, kb) <= float(c["max_wear"]), "wear stops at max_wear")
	# A jump (no ground under the feet) and a step on stone leave nothing.
	var kc := Vector2i(gs.x + 2, gs.z)
	authority.update_player_position(pid, Vector3(gs.x + 2.5, y + 1.5, gs.z + 0.5))
	check(Trails.wear_at(authority, kc) == 0.0, "a jump over a block leaves no wear")
	authority.update_player_position(pid, a_pos + Vector3(0, 0, 10))
	# Animals wear ground too, by their weight.
	Trails.step(authority, "hare", Vector3(gs.x + 3.5, y, gs.z + 1.5), Vector3(gs.x + 3.5, y, gs.z + 0.5))
	check(_approx(Trails.wear_at(authority, Vector2i(gs.x + 3, gs.z)), float(c["walkers"]["hare"])), "a hare wears the ground by its weight")
	Trails.step(authority, "trout", Vector3(gs.x + 4.5, y, gs.z + 1.5), Vector3(gs.x + 4.5, y, gs.z + 0.5))
	check(Trails.wear_at(authority, Vector2i(gs.x + 4, gs.z)) == 0.0, "a walker with no weight wears nothing")
	# Bare dirt on a used trail stays bare; grass creeps back once it's left.
	world.take_growth_edits()
	world.set_block(gs.x + 2, gs.y, gs.z, VoxelDefs.DIRT)
	Trails.tread(authority, Vector3i(gs.x + 2, gs.y, gs.z), float(stg["trodden"]))
	PlantSpread.note_edits(authority)
	PlantSpread.creep_grass(authority, 24.0 * 30.0)
	check(world.get_block(gs.x + 2, gs.y, gs.z) == VoxelDefs.DIRT, "grass doesn't creep onto a trail in use")
	var saved := Trails.from_save(Trails.to_save(authority.trails))
	check(saved["wear"].has(kb) and float(saved["fade_h"]) == float(authority.trails["fade_h"]), "trail wear survives a save")
	# Left alone, wear fades: packed earth loosens back into dirt, then grass returns.
	var to_unpack := (Trails.wear_at(authority, kb) - float(stg["bare"])) / float(c["fade_per_day"]) * 24.0 + 1.0
	clock.hours += to_unpack
	Trails.fade(authority)
	check(world.get_block(gs.x + 1, gs.y, gs.z) == Trails.trail_earth() and Trails.holds(authority, kb),
		"a trail used less loosens from packed earth to trail earth, still kept bare")
	clock.hours += float(c["max_wear"]) / float(c["fade_per_day"]) * 24.0 + 1.0
	check(not Trails.holds(authority, kb), "an unused trail stops holding")
	Trails.fade(authority)
	check(world.get_block(gs.x + 1, gs.y, gs.z) == Trails.trail_earth() and not authority.trails["wear"].has(kb), "a faded trail stays bare earth until grass takes it, its wear forgotten")
	PlantSpread.note_edits(authority)
	PlantSpread.creep_grass(authority, 24.0 * 365.0)
	check(world.get_block(gs.x + 2, gs.y, gs.z) == VoxelDefs.GRASS, "grass creeps back over an abandoned trail")
	check(world.get_block(gs.x + 1, gs.y, gs.z) == VoxelDefs.GRASS, "grass takes back an abandoned trail's earth too")
	check(Trails.fade(authority) == 0, "fading runs at most once a game hour")
	# Wear on a column that isn't filled (dropped by unload_far after a long
	# walk) fades without filling it on the main thread (2026-12-19 bug test:
	# a 0.9 s hitch an hour after walking far).
	var kf := Vector2i(-1, -1)
	world.prefill_poll(true)
	for i in range(3, 200):
		var cand := Vector2i(gs.x - i * 16, gs.z - i * 16)
		var cc := Vector2i(cand.x >> 4, cand.y >> 4)
		if not world.in_bounds_block(cand.x, 0, cand.y) or not world.filled.has(cc):
			continue
		var touched := false
		for cy in world.size_chunks.y:
			if world.chunk_at(Vector3i(cc.x, cy, cc.y)).modified:
				touched = true
		if not touched:
			world._reset_column(cc)   # as unload_far drops it
			kf = cand
			break
	check(kf.x >= 0, "the test finds an untouched column to drop")
	if kf.x >= 0:
		var cf := Vector2i(kf.x >> 4, kf.y >> 4)
		authority.trails["wear"][kf] = [float(stg["bare"]) * 0.5, clock.hours]
		clock.hours += 2.0
		Trails.fade(authority)
		check(not world.filled.has(cf) and authority.trails["wear"].has(kf), "fading keeps an unfilled column's wear without filling it")
		clock.hours += float(c["max_wear"]) / float(c["fade_per_day"]) * 24.0 + 1.0
		Trails.fade(authority)
		check(not world.filled.has(cf) and not authority.trails["wear"].has(kf), "an unfilled column's wear fades to nothing and is forgotten")
	authority.update_player_position(pid, keep_pos)


func _work_with(wid: int, tools: Dictionary, n := 60) -> Dictionary:
	var r := {}
	if Weaving.is_weave(Crafting.recipe_of(entities.get_entity(wid))):
		return _twist(wid)   # cord is twisted a turn at a time, like weaving (question 1493)
	if BuildSites.is_site(entities.get_entity(wid)):
		return load("res://tests/build_helper.gd").put_up(self, authority, wid, tools)   # big things go up piece by piece (question 109104)
	for i in n:
		var e := entities.get_entity(wid)
		if e.is_empty():
			return r
		if Smithing.handles(e):
			r = load("res://tests/smith_helper.gd").shape(self, authority, wid, str(tools.get("forge", "copper_hammer")))   # hot metal is shaped by hand (Block, 2026-12-28)
			if r.get("completed", false) or not r.get("ok", false):
				return r
			continue
		var sg := Crafting.current_stage(e)
		var t: String = tools.get(str(sg.get("tool", "")), "chert_flake")
		if bool(sg.get("optional", false)) and authority.count_item(1, t) == 0:
			t = ToolDefs.HAND   # an optional step's tool must already be carried: leave it out empty-handed
		_hold_last(t)
		tick(5000)
		authority.request_craft_orient(1, wid, Workpieces.APPLY)   # yes to an optional step it can do; else held left click leaves it out
		r = authority.request_swing(1, _fire_at(wid))
		if r.get("completed", false):
			return r
	return r


## Weave or twist a workpiece to the end, every crossing or turn as its
## pattern wants, except the first `wrong` (each a mistake).
func _twist(wid: int, wrong := 0) -> Dictionary:
	var r := {}
	_hold_last(ToolDefs.HAND)
	for i in 400:
		var e := entities.get_entity(wid)
		if e.is_empty() or not e.has("woven"):
			return r
		var row := Weaving.current_row(e)
		if row < 0:
			return r
		var cell := str(e["woven"]).find(" ")
		var over := Weaving.target(Crafting.recipe_of(e), e, cell) == "X"
		if wrong > 0:
			over = not over
			wrong -= 1
		tick(2000)
		r = authority.request_craft_weave(1, wid, cell, over)
		if r.get("completed", false) or r.get("ruined", false):
			return r
	return r


func _lay_and_choose(item: String, recipe: String, at: Vector3i) -> int:
	_select(item)
	var w := authority.request_place(1, "", _top_target(at))
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, recipe)
	if BuildSites.plan_of(authority, 1) == recipe:
		return load("res://tests/build_helper.gd").start(self, authority, at)
	return wid


func _test_m41_bone_working(site: Vector3i) -> void:
	print("-- M4.1 bone working: splinters, awl, needle, bone point, pressure flaking, stitching")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the bone working tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var spl := Crafting.output_stack({"src": Quality.make_stack("bone"), "recipe": "bone_splinters", "taken": {}, "surface": "stone"}, {}, "hammerstone", 50.0)
	check(spl.get("item", "") == "bone_splinter" and int(spl.get("count", 0)) == 3, "a hammerstone cracks a bone into 3 splinters")
	var awl := Crafting.output_stack({"src": Quality.make_stack("bone_splinter"), "recipe": "bone_awl", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	var needle := Crafting.output_stack({"src": Quality.make_stack("bone_splinter"), "recipe": "bone_needle", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	var flaker := Crafting.output_stack({"src": Quality.make_stack("bone"), "recipe": "pressure_flaker", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	check(awl.get("item", "") == "bone_awl" and needle.get("item", "") == "bone_needle" and flaker.get("item", "") == "pressure_flaker",
		"splinters are whittled and ground into an awl and an eyed needle; a bone into a pressure flaker")
	check(ToolDefs.tool_data("bone_awl").has("stitch") and ToolDefs.tool_data("bone_needle")["stitch"]["speed"] > ToolDefs.tool_data("bone_awl")["stitch"]["speed"] and ToolDefs.tool_data("pressure_flaker").has("flake"),
		"awl and needle stitch (the needle faster); the flaker pressure-flakes")
	check(GameData.recipe("bone_needle")["surfaces"].keys() == ["stone"], "bone is ground on a stone surface")
	var bp := Crafting.output_stack({"src": Quality.make_stack("bone_splinter"), "recipe": "bone_point", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	check(bp.get("item", "") == "spear_point" and bp["state"]["parts"][0]["material"] == "bone" and absf(ToolDefs.edge_mult(bp) - 0.5) < 0.01,
		"a bone spear point is the same head, in bone: its edge lasts half as long as chert (x%.2f)" % ToolDefs.edge_mult(bp))
	# Pressure flaking: an optional last step when a flaker is carried.
	var knap := {"knap": "hammerstone", "flake": "pressure_flaker"}
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	var r := _work_with(_lay_and_choose("chert_flake", "spear_point", site), knap)
	var plain: Dictionary = r.get("output", {})
	check(r.get("completed", false) and plain.get("item", "") == "spear_point" and not plain["state"]["mods"].has(1.08),
		"without a flaker the point is finished after knapping")
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("chert_flake"))
	var fl := Quality.make_stack("pressure_flaker")
	Durability.init(fl)
	authority.give_stack(1, fl)
	r = _work_with(_lay_and_choose("chert_flake", "spear_point", site + Vector3i(2, 0, 0)), knap)
	var flaked: Dictionary = r.get("output", {})
	check(r.get("completed", false) and flaked["state"]["mods"].has(1.08) and float(flaked["q"]) > float(plain["q"]),
		"pressure-flaking the edges raises the point's quality (%d vs %d)" % [roundi(float(flaked.get("q", 0))), roundi(float(plain.get("q", 0)))])
	# Stitching clothing with a needle.
	var sew := {"carve": "chert_flake", "": "chert_flake", "stitch": "bone_needle"}
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("hare_fur", 2))
	authority.give_stack(1, Quality.make_stack("cordage", 2))
	r = _work_with(_lay_and_choose("hare_fur", "fur_mitts", site + Vector3i(0, 0, 2)), sew)
	var laced: Dictionary = r.get("output", {})
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("hare_fur", 2))
	authority.give_stack(1, Quality.make_stack("cordage", 2))
	var nd := Quality.make_stack("bone_needle")
	Durability.init(nd)
	authority.give_stack(1, nd)
	r = _work_with(_lay_and_choose("hare_fur", "fur_mitts", site + Vector3i(2, 0, 2)), sew)
	var sewn: Dictionary = r.get("output", {})
	check(r.get("completed", false) and laced.get("item", "") == "fur_mitts" and sewn["state"]["mods"].has(1.1) and not laced["state"]["mods"].has(1.1) and float(sewn["q"]) >= float(laced["q"]),
		"seams stitched with a bone needle add a quality bonus over lacing alone, up to the stage ceiling (%d vs %d)" % [roundi(float(sewn.get("q", 0))), roundi(float(laced.get("q", 0)))])
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_bows(site: Vector3i) -> void:
	print("-- M4.1 bows: elm and yew, staves with knots, bowstring, arrows, spear-thrower and darts")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the bow tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_stand(at + Vector3(0, 0, 1.0))
	# Bow woods: yew and elm suit a bow limb best.
	var yew := Quality.suitability("yew", "seasoned", "bow_limb")
	check(yew > Quality.suitability("elm", "seasoned", "bow_limb") and Quality.suitability("elm", "seasoned", "bow_limb") > Quality.suitability("oak", "seasoned", "bow_limb") and yew > Quality.suitability("pine", "seasoned", "bow_limb"),
		"yew makes the best bow limb, then elm, then oak or pine (%d)" % roundi(yew))
	var timber := Quality.make_stack("billet")
	timber["state"]["parts"][0]["material"] = "yew"
	var staves := Crafting.output_stack({"src": timber, "recipe": "bow_stave", "taken": {}, "surface": "wood"}, {}, "wooden_mallet", 50.0)
	check(staves.get("item", "") == "bow_stave" and int(staves.get("count", 0)) == 2 and staves["state"]["parts"][0]["material"] == "yew",
		"wedges split yew timber into 2 bow staves")
	# Carving the bow: the stave shows knots (flaws) that cost quality left inside.
	_clear_inv()
	authority.give_stack(1, staves)
	var wid := _lay_and_choose("bow_stave", "unstrung_bow", site)
	var wp := entities.get_entity(wid)
	var knots: int = (wp.get("flaws", []) as Array).size()
	check(knots >= 1 and knots <= 3, "a bow stave shows 1 to 3 knots (%d)" % knots)
	var probe := wp.duplicate(true)
	var inside := -1
	for i in int(probe["w"]) * int(probe["h"]):
		if Crafting.outline(probe, i % int(probe["w"]), i / int(probe["w"])) == "#":
			inside = i
			break
	probe["flaws"] = [inside]
	var lines := str(Crafting.mod_lines(probe, "chert_flake", 50.0))
	check(lines.contains("1 flaw inside the outline"), "a knot left inside the bow's outline costs quality")
	_hold_last("chert_flake")
	_finish_pattern(wid)
	check(authority.count_item(1, "unstrung_bow") == 1, "the stave is carved into an unstrung bow")
	var ub = Inventory.stacks(authority.inventory(1)).filter(func(pr: Array): return pr[1]["item"] == "unstrung_bow")[0][1]
	var bs := Crafting.output_stack({"src": Quality.make_stack("sinew"), "recipe": "bowstring_sinew", "taken": {"sinew": [Quality.make_stack("sinew", 2)]}, "surface": "wood"}, {}, "", 50.0)
	check(bs.get("item", "") == "bowstring" and bs["state"]["parts"][0]["material"] == "sinew", "3 sinew twist into a bowstring")
	var bow := Crafting.output_stack({"src": ub, "recipe": "bow", "taken": {"bowstring": [bs]}, "surface": "wood"}, {}, "chert_flake", 50.0)
	check(bow.get("item", "") == "bow" and bow["state"]["parts"][0]["material"] == "yew" and Hunting.can_shoot("bow") and ToolDefs.tool_data("bow")["shoot"]["ammo"] == "arrow",
		"strung, it is a yew bow that shoots arrows")
	# Arrows: a withy shaft, an arrowhead glued with birch tar, feathers and sinew.
	var ah := Crafting.output_stack({"src": Quality.make_stack("chert_flake"), "recipe": "arrowhead", "taken": {}, "surface": "stone"}, {}, "hammerstone", 50.0)
	var bah := Crafting.output_stack({"src": Quality.make_stack("bone_splinter"), "recipe": "bone_arrowhead", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	check(ah.get("item", "") == "arrowhead" and bah.get("item", "") == "arrowhead" and bah["state"]["parts"][0]["material"] == "bone",
		"arrowheads are knapped from a flake or ground from a bone splinter")
	_clear_inv()
	_give_raw("withies", "hazel", "seasoned", 1)
	authority.give_stack(1, ah)
	authority.give_stack(1, Quality.make_stack("birch_tar"))
	authority.give_stack(1, Quality.make_stack("feathers"))
	authority.give_stack(1, Quality.make_stack("sinew"))
	authority.give(1, "chert_flake", 1)
	var r: Dictionary = load("res://tests/hand_join_helper.gd").make(self, authority, "arrow")
	var arrow: Dictionary = r.get("output", {}).duplicate(true)   # snapshot before stacking changes the held arrow
	check(r.get("completed", false) and arrow.get("item", "") == "arrow" and arrow["state"]["mods"].has(1.15) and authority.count_item(1, "feathers") == 0,
		"a willow rod, an arrowhead, birch tar, feathers and sinew make an arrow")
	check(GameData.item("arrow")["category"] == "ammo" and Inventory.stack_limit("arrow") > 1, "arrows are ammunition and stack")
	var inv := authority.inventory(1)
	var a2 := arrow.duplicate(true)
	a2["q"] = float(arrow["q"]) - 2.0
	authority.give_stack(1, a2)
	var astacks := Inventory.stacks(inv).filter(func(pr: Array): return pr[1]["item"] == "arrow")
	check(astacks.size() == 1 and int(astacks[0][1]["count"]) == 2 and absf(float(astacks[0][1]["q"]) - (float(arrow["q"]) - 1.0)) < 0.01,
		"two arrows stack and average their quality")
	# Shooting: right click with the bow, one arrow per shot.
	var bstack := bow.duplicate(true)
	Durability.init(bstack)
	var last := Inventory.hotbar_size(inv) - 1
	inv["hotbar"][last] = bstack
	inv["sel"] = last
	var hp := at + Vector3(0, 0, 16)
	hp.y = world.ground_height_at(hp.x, hp.z, hp.y + 4.0)
	var hare := Animals.make("hare", hp)
	hare["hp"] = 100.0
	var hid := entities.add(hare)
	var eye := authority._eye(1)
	tick(5000)
	r = Hunting.throw(authority, 1, (hare["pos"] as Vector3) + Vector3(0, 0.15, 0) - eye, 0.0)
	check(r.get("ok", false) and r.get("action", "") == "shoot" and r.get("hit", false) and float(hare["hp"]) < 100.0 and authority.count_item(1, "arrow") == 1,
		"the bow shoots an arrow 16 m and hits the hare; one arrow is used (%s)" % str(r))
	check(r.has("landed") or r.has("ammo_broke"), "the arrow lands to be picked up, or breaks")
	if r.has("landed"):
		entities.remove(int(r["landed"]))
	entities.remove(hid)
	check(Hunting.reach_m("bow") > Hunting.reach_m("stone_tipped_spear") and Hunting.reach_m("spear_thrower") > Hunting.reach_m("stone_tipped_spear"),
		"the bow and the spear-thrower reach further than a thrown spear")
	tick(5000)
	Inventory.take_item(inv, "arrow", 9)
	r = Hunting.throw(authority, 1, Vector3(0, 0, 1), 0.0)
	check(not r.get("ok", true) and authority.count_item(1, "bow") == 1, "no arrows, no shot")
	# The spear-thrower: carved from a stick; it throws darts harder than a bow shoots arrows.
	_clear_inv()
	_give_raw("stick", "oak", "seasoned", 1)
	wid = _lay_and_choose("stick", "spear_thrower", site + Vector3i(0, 0, 2))
	_hold_last("chert_flake")
	_finish_pattern(wid)
	check(authority.count_item(1, "spear_thrower") == 1, "a stick is carved into a spear-thrower")
	var th := Quality.make_stack("spear_thrower")
	var dart := Quality.make_stack("dart")
	check(Hunting.shot_damage(th, dart) > Hunting.shot_damage(bow, arrow) and GameData.recipe("dart")["input"] == "withies",
		"a dart from the spear-thrower hits harder than an arrow")
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_fat_and_marrow(site: Vector3i) -> void:
	print("-- M4.1 marrow, rendered fat and fur treatment")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the fat tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	# Cracking a bone gives marrow with the splinters.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("bone"))
	var r := _work_with(_lay_and_choose("bone", "bone_splinters", site), {"knap": "hammerstone"})
	check(r.get("completed", false) and authority.count_item(1, "bone_splinter") == 3 and authority.count_item(1, "bone_marrow") == 1,
		"a hammerstone cracks a bone into 3 splinters and its marrow")
	check(float(Survival.food_of("bone_marrow").get("fat", 0)) > float(Survival.food_of("animal_fat").get("fat", 0)), "marrow is rich in fat")
	# Rendering: fat, marrow and bones boil down into tallow, which keeps.
	check(Boiling.boils("animal_fat") and Boiling.boils("bone_marrow") and Boiling.boils("bone") and GameData.item("bone")["boils_into"] == "tallow"
		and Boiling.boil_minutes("bone") > Boiling.boil_minutes("animal_fat"), "fat, marrow and (slower) bones render into tallow in a boiling pot")
	check(float(GameData.item("tallow")["spoil"]["keeps_h"]) > 10.0 * float(GameData.item("animal_fat")["spoil"]["keeps_h"]), "tallow keeps for months, raw fat for days")
	# Fur treatment: right-click fat or wax into the open air with fur on you.
	_clear_inv()
	var inv := authority.inventory(1)
	var mitts := Quality.make_stack("fur_mitts")
	authority.give_stack(1, mitts)
	authority.give_stack(1, Quality.make_stack("tallow", 2))
	_select("tallow")
	check(not Clothing.wants_treat(inv, "tallow", {"kind": "voxel"}), "aimed at the ground, tallow isn't rubbed into fur")
	r = authority.request_place(1, "", {})
	var got = Inventory.stacks(inv).filter(func(pr: Array): return pr[1]["item"] == "fur_mitts")[0][1]
	check(r.get("action", "") == "treat" and bool(got.get("treated", false)) and authority.count_item(1, "tallow") == 1, "tallow rubbed in treats the fur mitts")
	check(Clothing.warmth(got, 100.0) > Clothing.warmth(mitts, 100.0), "treated fur keeps more warmth soaked")
	r = authority.request_place(1, "", {})
	check(not r.get("ok", true) or r.get("action", "") != "treat", "nothing left to treat")
	check(Clothing.is_treatment("beeswax") and Clothing.treatable(Quality.make_stack("fur_mitts", 1)), "beeswax treats fur too")
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_raiders(site: Vector3i) -> void:
	print("-- M4.1 raiders and the raised food cache")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the raider tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	_put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	var cfg := GameData.animals_cfg("raiders")
	var base := float(cfg["base_chance"])
	cfg["base_chance"] = 0.5   # so a two-day roll surely sees a raid
	var far := Vector3(site.x + 40.5, site.y + 1, site.z + 0.5)
	var mk := func(item: String, pos: Vector3) -> Dictionary:
		var e := {"type": "storage", "pos": pos, "item": Quality.make_stack(item)}
		e["item"]["contents"][0] = Quality.make_stack("acorns", 6)
		return e
	var basket: Dictionary = mk.call("grass_basket", far)
	var bid := entities.add(basket)
	basket["raid_h"] = clock.hours - 48.0
	check(Raiders.step(authority, bid, basket), "food in a basket left out of sight for two nights is raided")
	var left := int(Storage.contents(basket)[0]["count"]) if Storage.contents(basket)[0] != null else 0
	var raider := str(basket.get("raided", {}).get("by", ""))
	check(left < 6 and ["wolf", "fox"].has(raider) and Raiders.describe(basket).contains(Animals.name_of({"species": raider}).to_lower()),
		"a night raider (%s) took some of the acorns, and the storage says so" % raider)
	check(Array(Storage.describe(basket)).any(func(l: String): return l.begins_with("Raided")), "the storage's lines tell of the raid")
	var cache: Dictionary = mk.call("raised_cache", far + Vector3(2, 0, 0))
	var cid := entities.add(cache)
	cache["raid_h"] = clock.hours - 48.0
	check(not Raiders.step(authority, cid, cache) and int(Storage.contents(cache)[0]["count"]) == 6, "a raised cache is out of reach: nothing is taken")
	var near: Dictionary = mk.call("grass_basket", Vector3(site.x + 2.5, site.y + 1, site.z + 0.5))
	var nid := entities.add(near)
	near["raid_h"] = clock.hours - 48.0
	check(not Raiders.step(authority, nid, near), "nothing raids storage with a player standing close by")
	# Sealed boxes and covered pits are safer than an open basket.
	var box: Dictionary = mk.call("bark_box", far)
	var sealed: Dictionary = mk.call("bark_box", far)
	sealed["item"]["sealed"] = true
	var pit_grass := {"type": "storage", "pos": far, "pit": "cut_grass", "contents": [Quality.make_stack("acorns", 2)]}
	var pit_bark := {"type": "storage", "pos": far, "pit": "birch_bark", "contents": [Quality.make_stack("acorns", 2)]}
	check(Raiders.raid_mult(sealed) < Raiders.raid_mult(box) and Raiders.raid_mult(box) < Raiders.raid_mult(basket),
		"a sealed bark box draws fewer raiders than an open box, and that fewer than a basket")
	check(Raiders.raid_mult(pit_bark) < Raiders.raid_mult(pit_grass) and Raiders.raid_mult(pit_grass) < Raiders.raid_mult(basket),
		"a lined pit is safer than a basket, more so lined with bark")
	var open_chance := Raiders.hour_chance(authority, box)
	var f := Fires.make_fire(far + Vector3(1, 0, 0))
	f["stage"] = "fuel"
	var fid := entities.add(f)
	check(open_chance > 0.0 and Raiders.hour_chance(authority, box) < open_chance, "a burning fire close by keeps raiders off")
	var empty: Dictionary = mk.call("grass_basket", far)
	empty["item"]["contents"][0] = null
	check(Raiders.hour_chance(authority, empty) == 0.0, "storage with no food draws no raiders")
	check(Raiders._about("wolf", 23.0) and not Raiders._about("wolf", 12.0) and not Raiders._about("not_built_yet", 23.0),
		"wolves raid only at night; species not built yet never raid")
	_clear_inv()
	authority.survival_frozen = true
	authority.give_stack(1, Quality.make_stack("pole", 3))
	authority.give_stack(1, Quality.make_stack("withies", 8))
	authority.give_stack(1, Quality.make_stack("cordage", 4))
	var r := _work_with(_lay_and_choose("pole", "raised_cache", site), {})
	check(r.get("completed", false) and authority.count_item(1, "raised_cache") == 1 and authority.count_item(1, "pole") == 0
		and authority.count_item(1, "withies") == 0, "three poles, eight willow rods and four cordage lash into a raised food cache")
	check(not Storage.carry_full("raised_cache"), "the raised cache stays put once its food is in")
	_clear_inv()
	authority.survival_frozen = false
	for id in [bid, cid, nid, fid]:
		entities.remove(id)
	cfg["base_chance"] = base
	_put_player(saved_pos)


func _test_m41_net_and_pit(site: Vector3i) -> void:
	print("-- M4.1 fishing net and pit trap")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the net and pit tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	var saved_hours := clock.hours
	authority.survival_frozen = true
	_put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	# The net: much cordage, bark floats, stone sinkers.
	var net := Crafting.output_stack({"src": Quality.make_stack("cordage"), "recipe": "fishing_net", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	check(net.get("item", "") == "fishing_net" and int(GameData.recipe("fishing_net")["stages"][0]["uses"]["cordage"]) + 1 >= 12 and Traps.in_water("fishing_net"),
		"12 cordage, bark floats and stone sinkers make a fishing net, set in water")
	check(float(Traps.kind_cfg("fishing_net")["catch"]["trout"]) > float(Traps.kind_cfg("fish_trap")["catch"]["trout"]), "a net catches more often than a basket trap")
	var counts := {}
	for h in 40:
		counts[Traps.catch_count(77, {"kind": "fishing_net", "caught_h": float(h)})] = true
	check(counts.has(1) and (counts.has(2) or counts.has(3)) and not counts.has(0) and not counts.has(4), "a net brings in 1 to 3 fish at once (%s)" % str(counts.keys()))
	var spot = null
	for z in range(0, world.size_blocks.z, 4):
		for x in range(0, world.size_blocks.x, 4):
			spot = Animals.water_spot(authority, x + 0.5, z + 0.5, 0.6)
			if spot != null:
				break
		if spot != null:
			break
	_clear_inv()
	authority.give_stack(1, net)
	_select("fishing_net")
	_put_player((spot as Vector3) + Vector3(0.8, 0, 0))
	var r := authority.request_place(1, "", {"kind": "water", "position": spot, "micro": Vector3i(floori(spot.x * 2), floori(spot.y * 2), floori(spot.z * 2))})
	var nid := int(r.get("id", -1))
	var nt := entities.get_entity(nid)
	var hours := 0
	while str(nt.get("catch", "")) == "" and hours < 200:
		clock.hours += 1.0
		Traps.step(authority, nid, nt)
		hours += 1
	r = authority.request_interact(1, {"kind": "entity", "id": nid})
	var got: Array = r.get("carcasses", [])
	check(r.get("action", "") == "take_catch" and got.size() >= 1 and got.size() <= 3 and entities.get_entity(int(got[0])).get("type", "") == "carcass",
		"the set net catches trout within %d game hours and E hauls in %d" % [hours, got.size()])
	for cid in got:
		entities.remove(int(cid))
	entities.remove(nid)
	# The pit: a pit cover from sticks and leaf litter, laid over a dug pit.
	_put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var cover := Crafting.output_stack({"src": Quality.make_stack("stick"), "recipe": "pit_cover", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	check(cover.get("item", "") == "pit_cover" and Traps.is_trap_item("pit_cover"), "sticks and leaf litter make a pit cover")
	_clear_inv()
	authority.give_stack(1, cover)
	_select("pit_cover")
	r = authority.request_place(1, "", _top_target(site))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("deeper"), "a pit cover needs a pit dug first")
	var top := 2 * (site.y + 1)
	for dx in 2:
		for dz in 2:
			for y in range(top - 3, top):
				world.set_micro(2 * site.x + dx, y, 2 * site.z + dz, VoxelDefs.AIR)
	var floor_mc := Vector3i(2 * site.x, top - 4, 2 * site.z)
	r = authority.request_place(1, "", {"kind": "voxel", "micro": floor_mc, "normal": Vector3i(0, 1, 0), "position": GameAuthority.micro_center(floor_mc)})
	check(r.get("ok", false) and authority.count_item(1, "pit_cover") == 0, "laid over a 1.5 m pit, the cover sets a pit trap (%s)" % r.get("reason", ""))
	var pid_ := int(r.get("id", -1))
	var pt := entities.get_entity(pid_)
	check(absf(float((pt.get("pos", Vector3.ZERO) as Vector3).y) - float(site.y + 1)) < 0.01, "the cover lies level with the ground, hiding the pit")
	hours = 0
	while str(pt.get("catch", "")) == "" and hours < 600:
		clock.hours += 1.0
		Traps.step(authority, pid_, pt)
		hours += 1
	check((Traps.kind_cfg("pit_cover")["catch"] as Dictionary).has(str(pt.get("catch", ""))), "something falls into the pit within %d game hours (%s)" % [hours, pt.get("catch", "")])
	entities.remove(pid_)
	for dx in 2:
		for dz in 2:
			for y in range(top - 3, top):
				world.set_micro(2 * site.x + dx, y, 2 * site.z + dz, VoxelDefs.DIRT)
	_clear_inv()
	clock.hours = saved_hours
	_put_player(saved_pos)
	authority.survival_frozen = false


# ---------------------------------------------------------------------------
# Co-op (M6 playtest): a host and a client over real ENet on loopback, each
# with its own world, in one process (two multiplayer branches).

const COOP_PORT := 17777


func _coop_pump(nets: Array, apis: Array, until: Callable, max_ms := 4000, step_s := 0.05) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		for api in apis:
			(api as SceneMultiplayer).poll()
		for n in nets:
			(n as NetSession).poll(step_s)
		if until.call():
			# One more round so trailing messages land too.
			for api in apis:
				(api as SceneMultiplayer).poll()
			return true
		OS.delay_msec(3)
	return false


func _coop_settle(nets: Array, apis: Array, rounds := 12) -> void:
	for i in rounds:
		for api in apis:
			(api as SceneMultiplayer).poll()
		for n in nets:
			(n as NetSession).poll(0.11)
		OS.delay_msec(4)
	for api in apis:
		(api as SceneMultiplayer).poll()


func _coop_entity_mismatches(a: EntityManager, b: EntityManager) -> int:
	var bad := absi(a.entities.size() - b.entities.size())
	for id in a.entities:
		if not b.entities.has(id) or (a.entities[id] as Dictionary).hash() != (b.entities[id] as Dictionary).hash():
			bad += 1
	return bad


## A world made again from another seed (a client joining a host with its own
## world open) leaves none of the first world's ground drawn (Kyle,
## 2026-12-22: slabs of the old ground hung in the host's world).
func _coop_remade_meshes() -> void:
	var w := VoxelWorld.new()
	root.add_child(w)
	w.generate(SEED, true)
	var r := ChunkRenderer.new(w)
	root.add_child(r)
	r.set_process(false)
	r.set_view_distance(40.0)
	var f := Node3D.new()
	root.add_child(f)
	f.position = Vector3(300.0, 40.0, 300.0)
	r.focus_node = f
	r.build_all_now()
	var before := {}
	for cc in r._instances:
		before[cc] = (r._instances[cc] as MeshInstance3D).mesh
	w.generate(SEED + 7, true)
	r.build_all_now()
	var left := 0
	for cc in r._instances:
		if before.has(cc) and before[cc] == (r._instances[cc] as MeshInstance3D).mesh:
			left += 1
	check(not before.is_empty() and not r._instances.is_empty() and left == 0,
		"co-op: a world made again from another seed keeps none of the first world's ground drawn (%d of %d left)" % [left, before.size()])
	r.focus_node = null
	r.free()
	f.free()
	w.free()


## Fill the columns whose host edits a co-op client is still keeping, so its
## world can be compared with the host's.
func _coop_fill_late(w: VoxelWorld) -> void:
	for cd in w.net_late.keys():
		w.chunk_at(cd)


func _test_coop(site: Vector3i) -> void:
	# main.gd draws the HUD for the local player, never a literal player 1 (a client would see the host's shelter).
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	check(not main_src.is_empty() and not main_src.contains("authority.players[1]"), "main.gd reads its own player (local_pid), never a literal player 1")
	var start_src := FileAccess.get_file_as_string("res://scripts/core/world_start.gd")   # what main._start_world built (WorldStart, question 2202)
	check(not start_src.is_empty() and not start_src.contains("authority.players[1]"), "WorldStart reads main's own player (local_pid), never a literal player 1")
	print("-- co-op (M6 playtest)")
	# A game started to join makes only the start's region of the world the
	# host's replaces, and draws none of it (Kyle, 2026-12-23: a 74 s join).
	var wstart_src := FileAccess.get_file_as_string("res://scripts/core/world_start.gd")
	var joined_src := main_src.get_slice("func _on_net_joined", 1).get_slice("\nfunc ", 0)
	check(wstart_src.contains("if joining:\n\t\tw.keep_m = 1.0") and wstart_src.contains("if not joining:\n\t\tready_regions(w, spawn)")
		and wstart_src.contains("if joining:\n\t\trenderer.set_process(false)") and wstart_src.contains("if not joining:\n\t\tviews.build_near_now()"),
		"co-op: a joining game makes only the start's region of its own world and draws none of it")
	check(joined_src.contains("renderer.set_process(true)") and joined_src.contains("renderer.build_all_now()") and not joined_src.contains("_ready_regions("),
		"co-op: once joined the host's land is drawn, without the ring of regions a host makes ahead")
	_coop_remade_meshes()
	check(ReplicaAuthority.args_ok("request_swing", [{}]), "co-op: the host accepts a forwarded swing")
	var unforwarded := []
	for m in (authority.get_script() as Script).get_script_method_list():
		var mn := str(m["name"])
		if mn.begins_with("request_") and not ReplicaAuthority.FORWARDED.has(mn):
			unforwarded.append(mn)
	check(unforwarded.is_empty(), "co-op: every request_* is forwarded by ReplicaAuthority (missing: %s)" % ", ".join(unforwarded))
	check(not ReplicaAuthority.args_ok("_die", ["x"]) and not ReplicaAuthority.args_ok("request_swing", [3])
		and not ReplicaAuthority.args_ok("request_drop", ["hotbar:0", 1]), "co-op: the host refuses calls off the list, wrong types and wrong counts")
	check(Maps.player_color(1) != Maps.player_color(2) and Maps.player_color(2) != Maps.player_color(3),
		"co-op: each player id gets its own map arrow colour")
	var stand := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	_stand(stand + Vector3(4, 0, 0))
	# Host: the test's own world and authority.
	var hroot := Node.new()
	hroot.name = "CoopHost"
	root.add_child(hroot)
	var hapi := SceneMultiplayer.new()
	set_multiplayer(hapi, hroot.get_path())
	var hnet := NetSession.new()
	hnet.name = "Net"
	hroot.add_child(hnet)
	hnet.set_process(false)
	hnet.setup(world, entities, authority, clock)
	hnet.spawn_point = stand
	# Client: a world of its own from the same seed, mirrored by a ReplicaAuthority.
	var croot := Node.new()
	croot.name = "CoopClient"
	root.add_child(croot)
	var capi := SceneMultiplayer.new()
	set_multiplayer(capi, croot.get_path())
	var cworld := VoxelWorld.new()
	croot.add_child(cworld)
	cworld.generate(SEED, true)
	var cents := EntityManager.new()
	croot.add_child(cents)
	GeneratedEntities.spawn_all(cworld, cents)
	var cclock := GameClock.new()
	cclock.paused = true
	croot.add_child(cclock)
	var cauth := ReplicaAuthority.new()
	croot.add_child(cauth)
	cauth.setup(cworld, cents, cclock)
	cauth.add_player(1, stand)
	var cnet := NetSession.new()
	cnet.name = "Net"
	croot.add_child(cnet)
	cnet.set_process(false)
	cnet.setup(cworld, cents, cauth, cclock)
	var nets := [hnet, cnet]
	var apis := [hapi, capi]
	var got := {"pid": 0, "results": []}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.result_arrived.connect(func(m, _a, r): (got["results"] as Array).append([m, r]))
	var acts := {"host": [], "client": []}
	hnet.acted.connect(func(p, m, _r, _t): (acts["host"] as Array).append([p, m]))
	cnet.acted.connect(func(p, m, _r, _t): (acts["client"] as Array).append([p, m]))
	check(hnet.host(COOP_PORT, "Block") == OK, "co-op: the host listens on a port")
	check(cnet.join("127.0.0.1", COOP_PORT, "Kyle") == OK, "co-op: the client connects")
	var ok := _coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	check(ok, "co-op: the client joins and gets the host's world")
	if not ok:
		hnet.stop()
		cnet.stop()
		return
	var pid: int = got["pid"]
	check(pid >= 2 and authority.players.has(pid) and str(authority.players[pid]["name"]) == "Kyle",
		"co-op: the host gives the client a player id of its own (%d) under its name" % pid)
	check(cauth.players.has(1) and cauth.players.has(pid), "co-op: the client mirrors both players")
	check(_coop_entity_mismatches(entities, cents) == 0, "co-op: the joining client has every entity the host has, by id")
	_coop_fill_late(cworld)   # edits in land the client hasn't filled are kept until it does (2026-12-20)
	check(cworld.checksum() == world.checksum(), "co-op: the joining client's world matches the host's")
	check(absf(cclock.hours - clock.hours) < 0.01, "co-op: the client's clock matches the host's")
	load("res://tests/smoke_coop_long_step.gd").joined(self, hnet, cnet, nets, apis)   # a long frame told ahead keeps the link (2026-12-28)
	# Moving: the client's position reaches the host.
	cauth.update_player_position(pid, stand + Vector3(0, 0, 1))
	cauth.update_player_facing(pid, 1.0)
	_coop_pump(nets, apis, func(): return (authority.players[pid]["pos"] as Vector3).distance_to(stand + Vector3(0, 0, 1)) < 0.01)
	check((authority.players[pid]["pos"] as Vector3).distance_to(stand + Vector3(0, 0, 1)) < 0.01 and absf(float(authority.players[pid].get("yaw", 0.0)) - 1.0) < 0.001,
		"co-op: the client's position and facing reach the host")
	cauth.update_player_position(pid, stand)
	_coop_pump(nets, apis, func(): return (authority.players[pid]["pos"] as Vector3).distance_to(stand) < 0.01)
	# A change the host makes far from the client is kept until the client fills that land (Kyle's playtest,
	# 2026-12-20: writing it at once built the whole far region, seconds at a time, and the link dropped).
	var far_cd := Vector3i(-999, 0, 0)
	for fx in range(cworld.min_chunks.x, cworld.size_chunks.x):
		var fcol := Vector2i(fx, cworld.size_chunks.z - 1)
		if cworld.in_map_column(fcol.x, fcol.y) and not cworld.filled.has(fcol):
			far_cd = Vector3i(fcol.x, 2, fcol.y)
			break
	check(far_cd.x != -999, "co-op: the client has land it hasn't filled yet (for the next checks)")
	if far_cd.x != -999:
		var far_saved: Dictionary = world.chunk_at(far_cd).to_save()
		NetSync.apply({"chunks": {far_cd: far_saved}}, cworld, cents, cauth, pid)
		check(not cworld.filled.has(Vector2i(far_cd.x, far_cd.z)) and cworld.net_late.has(far_cd),
			"co-op: a chunk the host changed in land the client hasn't filled is kept, not built at once")
		var far_c := cworld.chunk_at(far_cd)
		check(not cworld.net_late.has(far_cd) and far_c.modified and far_c.blocks == far_saved["blocks"],
			"co-op: the kept chunk is written when the client fills that land")
	# ENet has no getter for a peer's timeouts, so this checks that both sides set them.
	var net_src := FileAccess.get_file_as_string("res://scripts/net/net_session.gd")
	check(NetSession.LINK_WAIT_MS >= 30000 and net_src.count("_patient(") >= 3 and net_src.contains("pp.set_timeout(0, ms, ms)") and NetSession.link_wait_ms(false) == NetSession.LINK_WAIT_MS,
		"co-op: host and client wait %d s for a silent link (a join loads for seconds; ENet's own 5 s dropped it)" % (NetSession.LINK_WAIT_MS / 1000))
	check(NetSession.link_wait_ms(true) == NetSession.JOIN_WAIT_MS and NetSession.JOIN_WAIT_MS >= 3 * NetSession.LINK_WAIT_MS
		and net_src.contains("_patient(peer, true)") and net_src.contains("_patient(1, true)") and net_src.contains("if _joining.has(peer):")
		and not net_src.contains("_joined = true\n\t_patient(1)") and NetSession.SETTLE_MS >= 10000,
		"co-op: a link waits %d s while the client makes the host's world, and the usual time again once it plays" % (NetSession.JOIN_WAIT_MS / 1000))
	# Drop reports (playtest, 2026-12-20): each side knows when it last heard from the other.
	var hrep := hnet.link_report(hnet._peer_of(pid))
	var crep := cnet.link_report(1)
	check(hrep.begins_with("last heard") and crep.begins_with("last heard") and crep.contains("longest frame"),
		"co-op: host and client can say when they last heard from each other, for the log when a link drops (%s | %s)" % [hrep, crep])
	# A swing from the client changes the host's world, and the change comes back.
	var hinv := authority.inventory(pid)
	var stick := Quality.make_stack("digging_stick_basic")
	stick["q"] = 50.0
	Durability.init(stick)
	hinv["hotbar"][0] = stick
	hinv["sel"] = 0
	authority.inventory_changed.emit(pid)
	_coop_settle(nets, apis)
	var ch = Inventory.held(cauth.inventory(pid))
	check(ch != null and str(ch["item"]) == "digging_stick_basic", "co-op: an inventory change on the host reaches its player's client")
	var b := Vector3i(site.x, site.y, site.z + 1)
	var t := _top_target(b)
	t["position"] = Vector3(b) + Vector3(0.5, 1.0, 0.5)
	var before := world.get_micro(t["micro"].x, t["micro"].y, t["micro"].z)
	var changed := false
	for i in 40:
		tick(3000)
		var r := cauth.request_swing(pid, t)
		if i == 0:
			check(r.get("pending", false), "co-op: a client's swing is sent to the host (pending)")
		_coop_pump(nets, apis, func(): return not (got["results"] as Array).is_empty() and got["results"].back()[0] == "request_swing", 2000, 0.11)
		if world.get_micro(t["micro"].x, t["micro"].y, t["micro"].z) != before:
			changed = true
			break
	check(changed, "co-op: the client's swings loosen the ground on the host")
	_coop_settle(nets, apis)
	check(cworld.get_micro(t["micro"].x, t["micro"].y, t["micro"].z) == world.get_micro(t["micro"].x, t["micro"].y, t["micro"].z),
		"co-op: the dug cell reaches the client")
	check((got["results"] as Array).any(func(x): return x[0] == "request_swing" and bool(x[1].get("ok", false))),
		"co-op: the host answers the client's swing")
	check((acts["host"] as Array).any(func(x): return x[0] == pid and x[1] == "request_swing") and (acts["client"] as Array).is_empty(),
		"co-op: the host sees the client's swing, and the client isn't told about its own")
	hnet.host_action(1, "request_swing", {"ok": true, "action": "chop"}, {"position": stand})
	_coop_settle(nets, apis, 4)
	check((acts["client"] as Array).any(func(x): return x[0] == 1 and x[1] == "request_swing"), "co-op: the client sees the host's swing")
	# Dropping from the client makes an item entity on both sides, same id.
	var n0 := entities.of_type("item").size()
	hinv["hotbar"][1] = Quality.make_stack("chert_flake")
	authority.inventory_changed.emit(pid)
	_coop_settle(nets, apis)
	cauth.request_drop(pid, "hotbar:1", 1, stand + Vector3(1, 0, 0))
	_coop_pump(nets, apis, func(): return entities.of_type("item").size() > n0)
	_coop_settle(nets, apis)
	var dropped := entities.of_type("item").filter(func(e): return GameAuthority.entity_stack(e)["item"] == "chert_flake" and (e["pos"] as Vector3).distance_to(stand) < 4.0)
	check(not dropped.is_empty() and not cents.get_entity(int(dropped[0]["id"])).is_empty(),
		"co-op: an item the client drops appears on host and client under one id")
	load("res://tests/smoke_piece_stacks.gd").coop(self, cauth, nets, apis, pid, site, got["results"])   # a placed panel gives back one (2026-12-22)
	load("res://tests/smoke_woodpile_bulk.gd").coop(self, cauth, nets, apis, pid, got["results"])
	# Host-side changes: a new entity, then removing it.
	var hid := authority._spawn_item(Quality.make_stack("hammerstone"), stand + Vector3(-1, 0, 0))
	_coop_settle(nets, apis)
	check(not cents.get_entity(hid).is_empty(), "co-op: an entity the host adds reaches the client")
	entities.remove(hid)
	_coop_settle(nets, apis)
	check(cents.get_entity(hid).is_empty(), "co-op: an entity the host removes goes on the client")
	# A change far from the client waits until its player comes near (question 1604), then arrives as it is.
	var far_at := stand + Vector3(NetInterest.NEAR_M + 120.0, 0, 0)
	var far_id := authority._spawn_item(Quality.make_stack("hammerstone"), far_at)
	_coop_settle(nets, apis)
	check(cents.get_entity(far_id).is_empty() and hnet.interest.owes(pid) >= 1,
		"co-op: an entity the host adds %s away from the client is kept for it, not sent" % Units.length(NetInterest.NEAR_M + 120.0, 0))
	cauth.update_player_position(pid, far_at + Vector3(2, 0, 0))
	_coop_pump(nets, apis, func(): return not cents.get_entity(far_id).is_empty(), 3000)
	check(not cents.get_entity(far_id).is_empty() and hnet.interest.owes(pid) == 0, "co-op: when the client's player walks there it gets it")
	entities.remove(far_id)
	cauth.update_player_position(pid, stand)
	_coop_pump(nets, apis, func(): return (authority.players[pid]["pos"] as Vector3).distance_to(stand) < 0.01)
	_coop_settle(nets, apis)
	# A change made without a signal is found by the sweep (a tree near the client: far ones wait for it).
	var tree: Dictionary = {}
	for tr in entities.of_type("tree"):
		if tree.is_empty() or (tr["pos"] as Vector3).distance_to(stand) < (tree["pos"] as Vector3).distance_to(stand):
			tree = tr
	tree["coop_mark"] = 1
	# A full sweep of a 1024 m map's ~28,000 entities takes 40 collects.
	_coop_settle(nets, apis, 60)
	check(int(cents.get_entity(int(tree["id"])).get("coop_mark", 0)) == 1, "co-op: the host's sweep finds entity changes made without a signal")
	tree.erase("coop_mark")
	_coop_settle(nets, apis, 30)
	# Map arrows: both players' arrows on one map, each read back on the client.
	var mp := Quality.make_stack("map_bark")
	Maps.record(authority, 1, mp, stand + Vector3(4, 0, 0), 0.0)
	Maps.record(authority, pid, mp, stand, 1.0)
	hinv["hotbar"][2] = mp
	authority.inventory_changed.emit(pid)
	_coop_settle(nets, apis)
	var cmap = Inventory.get_slot(cauth.inventory(pid), "hotbar:2")
	var seen: Dictionary = {} if cmap == null else ((cmap["map"]["pages"] as Array)[0] as Dictionary)["seen"]
	check(seen.has("1") and seen.has(str(pid)), "co-op: a map carries the host's and the client's arrows, by player id, to the client")
	# The other player's model: each side draws the other.
	var hview := RemotePlayers.new()
	hroot.add_child(hview)
	hview.setup(authority)
	hview._process(0.1)
	var cview := RemotePlayers.new()
	croot.add_child(cview)
	cview.setup(cauth)
	cview.local_pid = pid
	cview._process(0.1)
	check(hview.get_node_or_null("Player%d" % pid) != null and cview.get_node_or_null("Player1") != null
		and cview.get_node_or_null("Player%d" % pid) == null, "co-op: each side draws the other player's model, not its own")
	var rhand := RemotePlayers._hand(hview.get_node("Player%d" % pid))
	check(rhand != null and rhand.get_child_count() == 1, "co-op: the other player's held digging stick is drawn in their hand")
	hview.act(pid, "request_swing", {"ok": true, "action": "loosen"})
	hview._process(0.1)
	check(str((hview._shown[pid] as Dictionary).get("motion", "")) == "dig",
		"co-op: the other player's swing with a digging stick plays the dig motion on their body (ActionMotions)")
	# The host's time skip and meters: the client follows the clock and its own vitals.
	authority.vitals(pid)["water"] = 55.0
	_coop_settle(nets, apis)
	check(absf(float(cauth.vitals(pid)["water"]) - 55.0) < 0.001, "co-op: the client's meters come from the host")
	# Trails reach a client that joined as changes, after one whole send (question 1604),
	# and only near its player (question 1661): wear far from it waits until it comes near.
	var cpos: Vector3 = authority.players[pid]["pos"]
	var far_col := Vector2i(int(cpos.x) + int(NetInterest.NEAR_M) + 300, int(cpos.z))
	for i in 2:
		Trails.put(authority, "wear", Vector2i(int(cpos.x) + 20 + i, int(cpos.z) + 20), [20.0, clock.hours])
		if i == 1:
			Trails.put(authority, "wear", far_col, [20.0, clock.hours])
		hnet.sync._state_next.clear()
		_coop_settle(nets, apis, 3)
	var host_tr := Trails.to_save(authority.trails)
	(host_tr["wear"] as Dictionary).erase(far_col)
	check(cauth.trails["wear"].has(Vector2i(int(cpos.x) + 21, int(cpos.z) + 20)) and not cauth.trails["wear"].has(far_col)
		and Trails.to_save(cauth.trails) == host_tr and hnet.interest.owes_trails(pid) == 1,
		"co-op: trail wear on the host reaches the client near it, whole once and then as changes; far wear is kept back")
	(authority.trails["wear"] as Dictionary).erase(far_col)
	for i in 2:
		(authority.trails["wear"] as Dictionary).erase(Vector2i(-95000 - i, -95000))
	# Host pause (Block, question 88): everyone is told, and the host runs nothing for clients.
	var pauses := {"host": [], "client": []}
	hnet.world_pause_changed.connect(func(p, by): (pauses["host"] as Array).append([p, by]))
	cnet.world_pause_changed.connect(func(p, by): (pauses["client"] as Array).append([p, by]))
	check(not cnet.set_world_paused(true) and not cnet.world_paused, "co-op: a client can't pause the world")
	check(hnet.set_world_paused(true) and hnet.world_paused, "co-op: the host pauses the world for everyone")
	_coop_pump(nets, apis, func(): return cnet.world_paused, 2000)
	check(cnet.world_paused and cnet.paused_by == "Block" and (pauses["client"] as Array).back() == [true, "Block"],
		"co-op: the client is told the host paused, and who did")
	(got["results"] as Array).clear()
	var items_before := entities.of_type("item").size()
	cauth.request_drop(pid, "hotbar:0", 1, stand + Vector3(1, 0, 1))
	_coop_pump(nets, apis, func(): return not (got["results"] as Array).is_empty(), 2000)
	check(not (got["results"] as Array).is_empty() and str(got["results"].back()[1].get("reason", "")) == "paused"
		and entities.of_type("item").size() == items_before, "co-op: while paused the host refuses a client's call")
	cauth.update_player_position(pid, stand + Vector3(0, 0, 2))
	_coop_settle(nets, apis)
	check((authority.players[pid]["pos"] as Vector3).distance_to(stand) < 0.01, "co-op: while paused a client's player stays where it was")
	cauth.update_player_position(pid, stand)
	# Leaving and rejoining: the character is kept aside, then given back.
	cnet.stop()
	_coop_pump(nets, apis, func(): return authority.away.has(pid), 4000)
	check(authority.away.has(pid) and not authority.players.has(pid), "co-op: a player who leaves is kept aside, not stepped")
	check((authority.to_save()["away"] as Dictionary).has(pid), "co-op: the save keeps a player who left")
	got["pid"] = 0
	cnet.join("127.0.0.1", COOP_PORT, "Kyle")
	_coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	var back = Inventory.get_slot(authority.inventory(int(got["pid"])), "hotbar:2") if authority.players.has(int(got["pid"])) else null
	check(int(got["pid"]) == pid and back != null and str(back["item"]) == "map_bark",
		"co-op: rejoining under the same name gives the same player back, with what they carried")
	_coop_fill_late(cworld)
	check(_coop_entity_mismatches(entities, cents) == 0 and cworld.checksum() == world.checksum(),
		"co-op: after rejoining, the client's world and entities match the host's again")
	_coop_pump(nets, apis, func(): return cnet.world_paused, 2000)
	check(cnet.world_paused, "co-op: a player who joins a paused game is told it is paused")
	check(hnet.set_world_paused(false), "co-op: the host resumes the world")
	_coop_pump(nets, apis, func(): return not cnet.world_paused, 2000)
	check(not cnet.world_paused and (pauses["client"] as Array).back() == [false, ""], "co-op: the client is told the world runs again")
	hnet.set_world_paused(true)
	cnet.stop()
	_coop_pump(nets, apis, func(): return authority.away.has(pid), 4000)
	hnet.stop()
	_coop_settle(nets, apis, 3)
	check(not hnet.online() and not authority.players.has(pid), "co-op: stopping the host sets every client player aside")
	check(not hnet.world_paused and (pauses["host"] as Array).back() == [false, ""], "co-op: stopping the host lifts its pause")
	authority.away.erase(pid)
	hview.queue_free()
	set_multiplayer(null, hroot.get_path())
	set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()


func _beam_stack(item: String, n: int, mat: String, cond: String) -> Dictionary:
	return Quality.make_stack(item, n, [{"material": mat, "condition": cond}])


## Second click of a run: `end` is a target; start, level and pitch ride along.
func _run_to(item: String, start: Vector3i, level: String, pitch: String, end: Dictionary) -> Dictionary:
	var t := end.duplicate()
	t["beam_start"] = start
	t["beam_level"] = level
	t["beam_pitch"] = pitch
	authority.request_select(1, Inventory.index_of(_addr_of(item)) if Inventory.area_of(_addr_of(item)) == "hotbar" else 0)
	return authority.request_place(1, _addr_of(item), t)


func _side_target(b: Vector3i, normal: Vector3i, frac_y := 0.5) -> Dictionary:
	return {"kind": "voxel", "micro": b * 2 + Vector3i(1 if normal.x > 0 else 0, 1 if frac_y >= 0.5 else 0, 1 if normal.z > 0 else 0),
		"normal": normal, "position": Vector3(b) + Vector3(0.5, frac_y, 0.5) + Vector3(normal) * 0.5}


func _test_beams(site: Vector3i) -> void:
	print("-- beams and rafters (M5 PR 3)")
	var w := world
	check(BlockRegistry.states_of_type("beam").size() == 6 and BlockRegistry.states_of_type("rafter").size() == 24,
		"beams have an axis and a level; rafters a facing, a pitch and a part")
	var bx := VoxelDefs.shape_boxes(BlockRegistry.state_of("beam", {"axis": "x", "level": "high"}))[0]
	var bz := VoxelDefs.shape_boxes(BlockRegistry.state_of("beam", {"axis": "z", "level": "low"}))[0]
	check(is_equal_approx(bx.size.x, 1.0) and is_equal_approx(bx.position.y, 0.75) and is_equal_approx(bz.size.z, 1.0)
		and is_equal_approx(bz.position.y, 0.0), "a beam along x lies high in its block, one along z low")
	var lo := VoxelDefs.shape_boxes(BlockRegistry.state_of("rafter", {"facing": "east", "pitch": "1_2", "part": "low"}))
	var hi := VoxelDefs.shape_boxes(BlockRegistry.state_of("rafter", {"facing": "east", "pitch": "1_2", "part": "high"}))
	check(lo.size() == 4 and hi[0].position.y > lo[0].position.y and lo[3].position.x > lo[0].position.x,
		"a 1:2 rafter climbs east across two pieces")
	var oak := Beams.span_limit_m(_beam_stack("hewn_beam", 1, "oak", "seasoned"))
	var spruce := Beams.span_limit_m(_beam_stack("hewn_beam", 1, "spruce", "seasoned"))
	var punky := Beams.span_limit_m(_beam_stack("hewn_beam", 1, "oak", "punky"))
	check(oak > 5.0 and oak <= 8.0 and spruce < 4.0 and punky < spruce, "seasoned oak spans %s, spruce %s, rotting oak %s" % [
		Units.length(oak, 1), Units.length(spruce, 1), Units.length(punky, 1)])
	# A clear floor with two earth piers 2 high, 4 blocks apart.
	var put := func(x: int, y: int, z: int, m: int) -> void:
		w.set_block(x, y, z, m)
		for ci in VoxelDefs.MICRO_CELLS:
			authority.disturb(Vector3i(x, y, z) * 2 + VoxelDefs.cell_coords(ci))
	var f0 := site.y + 1
	for x in range(-3, 10):
		for z in range(-3, 6):
			for y in range(f0, f0 + 8):
				if w.get_block(site.x + x, y, site.z + z) != VoxelDefs.AIR:
					w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	for y in [f0, f0 + 1]:
		put.call(site.x, y, site.z, VoxelDefs.CUT_DIRT)
		put.call(site.x + 5, y, site.z, VoxelDefs.CUT_DIRT)
	authority.settle_all()
	_clear_inv()
	_stand(Vector3(site.x + 2.5, f0, site.z + 2.5))
	var pier_a := Vector3i(site.x, f0 + 1, site.z)
	var pier_b := Vector3i(site.x + 5, f0 + 1, site.z)
	var first := _side_target(pier_a, Vector3i(1, 0, 0), 0.85)
	var second := _side_target(pier_b, Vector3i(-1, 0, 0), 0.5)
	var start := pier_a + Vector3i(1, 0, 0)
	# First click: the start and its level, nothing placed yet.
	authority.give_stack(1, _beam_stack("hewn_beam", 4, "spruce", "seasoned"))
	var pick := Beams.pick_start(authority, 1, first)
	check(pick["ok"] and pick["block"] == start and pick["level"] == "high" and w.get_block(start.x, start.y, start.z) == VoxelDefs.AIR,
		"the first click picks the start, high on the face, and places nothing")
	var fixed := first.duplicate()
	fixed["beam_pitch"] = "1_1"
	var r := authority.request_place(1, _addr_of("hewn_beam"), fixed)
	check(not r.get("ok", false) and _have("hewn_beam") == 4, "with a pitch fixed by C a hewn beam isn't placed by one click")
	# One click with the pitch on automatic plans a level beam to the far pier
	# (Block, question 2107; smoke_place_ghost checks it further), and spruce can't span it.
	r = authority.request_place(1, _addr_of("hewn_beam"), first)
	check(not r.get("ok", false) and _have("hewn_beam") == 4 and str(r.get("reason", "")).contains("span"),
		"one click aims a level spruce beam at the far pier, which it can't span (%s)" % str(r.get("reason", "")))
	# The preview plan: four blocks to the far pier, but spruce can't span it.
	var plan := Beams.plan_to(authority, 1, "hewn_beam", start, "high", "", second)
	check(not plan["ok"] and (plan["blocks"] as Array).size() == 4 and int(plan["need"]) == 4,
		"the preview shows the 4 m run and that spruce can't span it (%s)" % str(plan["why"]))
	r = _run_to("hewn_beam", start, "high", "", second)
	check(not r.get("ok", false) and w.get_block(start.x, start.y, start.z) == VoxelDefs.AIR, "a spruce beam can't span 4 m")
	# Timbers come from the whole inventory: 3 oak in hand and 1 in the pack.
	_clear_inv()
	authority.give_stack(1, _beam_stack("hewn_beam", 3, "oak", "seasoned"))
	plan = Beams.plan_to(authority, 1, "hewn_beam", start, "high", "", second)
	check(not plan["ok"] and int(plan["have"]) == 3, "three timbers aren't enough for 4 m (%s)" % str(plan["why"]))
	var extra := _beam_stack("hewn_beam", 1, "oak", "green")
	authority.give_stack(1, extra)
	r = _run_to("hewn_beam", start, "high", "", second)
	var high := BlockRegistry.state_of("beam", {"axis": "x", "level": "high"})
	var all_in := true
	for i in range(1, 5):
		all_in = all_in and w.get_block(site.x + i, f0 + 1, site.z) == high
	var id := int(r.get("beam", -1))
	var rec: Dictionary = authority.beams.get(id, {})
	check(r.get("ok", false) and all_in and _have("hewn_beam") == 0 and int(rec.get("length", 0)) == 4
		and rec.get("species", "") == "oak" and rec.get("condition", "") == "green" and is_equal_approx(float(rec.get("span_m", 0.0)), 4.0)
		and (rec.get("stacks", []) as Array).size() == 2 and Beams.id_at(w, Vector3i(site.x + 3, f0 + 1, site.z)) == id,
		"the second click places an oak beam between the piers from both stacks; the record names its weakest timber (%s)" % str(r.get("reason", "")))
	check(Beams.describe(authority, Vector3i(site.x + 2, f0 + 1, site.z)).contains("Oak"), "looking at a beam names its wood and span")
	var saved: Dictionary = authority.to_save()
	check((saved.get("beams", {}) as Dictionary).has(id), "beam records are saved")
	# A post stands on the beam.
	var on := Vector3i(site.x + 2, f0 + 2, site.z)
	authority.give(1, "wooden_post", 1)
	r = authority.request_place(1, _addr_of("wooden_post"), _top_target(on - Vector3i.UP))
	check(r.get("ok", false) and w.get_block(on.x, on.y, on.z) == BlockRegistry.id("post"), "a post can stand on a beam")
	# A swing at any block takes the whole run down and gives the beams back.
	authority.players[1]["last_swing"] = -100000
	r = Beams.take_down(authority, 1, Vector3i(site.x + 3, f0 + 1, site.z) * 2)
	var gone := true
	for i in range(1, 5):
		gone = gone and w.get_block(site.x + i, f0 + 1, site.z) == VoxelDefs.AIR
	check(r.get("ok", false) and gone and _have("hewn_beam") == 4 and not authority.beams.has(id),
		"a swing at one block takes the whole beam down and gives all four back")
	authority.settle_all()
	check(w.get_block(on.x, on.y, on.z) == VoxelDefs.AIR, "the post that stood on it falls")
	# Gravity: take a pier away and the beam falls whole, as its items.
	_stand(Vector3(site.x + 2.5, f0, site.z + 2.5))
	r = _run_to("hewn_beam", start, "high", "", second)
	id = int(r.get("beam", -1))
	var before := 0
	for e in entities.items_near(Vector3(site.x + 1.5, f0, site.z + 0.5), 4.0):
		if entities.get_entity(e).get("item", "") == "hewn_beam":
			before += int(entities.get_entity(e).get("count", 1))
	put.call(site.x + 5, f0 + 1, site.z, VoxelDefs.AIR)
	authority.settle_all()
	var fell := 0
	for e in entities.items_near(Vector3(site.x + 1.5, f0, site.z + 0.5), 4.0):
		if entities.get_entity(e).get("item", "") == "hewn_beam":
			fell += int(entities.get_entity(e).get("count", 1))
	check(r.get("ok", false) and w.get_block(site.x + 2, f0 + 1, site.z) == VoxelDefs.AIR and not authority.beams.has(id)
		and fell - before == 4, "with one pier gone the beam falls whole and lands as its four hewn beams (%s)" % str(r.get("reason", "")))
	# Rafters: the pitch is the one that lines the foot up with the end. A ridge 2 up, 2 along is 1:1.
	var foot := Vector3i(site.x + 1, f0, site.z + 3)
	var ridge := Vector3i(foot.x + 2, f0 + 2, foot.z)
	for y in [f0, f0 + 1, f0 + 2]:
		put.call(ridge.x, y, ridge.z, VoxelDefs.CUT_DIRT)
	authority.settle_all()
	_clear_inv()
	_stand(Vector3(foot.x + 0.5, f0, foot.z + 2.5))
	authority.give_stack(1, _beam_stack("rafter", 2, "hazel", "green"))
	r = _run_to("rafter", foot, "low", "", _side_target(ridge, Vector3i(-1, 0, 0)))
	var p11 := BlockRegistry.state_of("rafter", {"facing": "east", "pitch": "1_1", "part": "low"})
	id = int(r.get("beam", -1))
	rec = authority.beams.get(id, {})
	check(r.get("ok", false) and w.get_block(foot.x, foot.y, foot.z) == p11 and w.get_block(foot.x + 1, f0 + 1, foot.z) == p11
		and rec.get("pitch", "") == "1_1" and int(r.get("used", 0)) == 2, "a rafter climbs east at 1:1 to the ridge aimed at (%s)" % str(r.get("reason", "")))
	authority.players[1]["last_swing"] = -100000
	r = Beams.take_down(authority, 1, foot * 2)
	check(r.get("ok", false) and _have("rafter") == 2, "taking the rafter down gives both poles back")
	# Lower the ridge by one: the same clicks now land at 1:2.
	put.call(ridge.x, f0 + 2, ridge.z, VoxelDefs.AIR)
	authority.settle_all()
	var ridge2 := ridge - Vector3i.UP
	r = _run_to("rafter", foot, "low", "", _side_target(ridge2, Vector3i(-1, 0, 0)))
	id = int(r.get("beam", -1))
	rec = authority.beams.get(id, {})
	check(r.get("ok", false) and rec.get("pitch", "") == "1_2" and int(rec.get("length", 0)) == 2
		and BlockRegistry.property(w.get_block(foot.x + 1, f0, foot.z), "part") == "high",
		"with the ridge lower it lands at 1:2 (%s)" % str(r.get("reason", "")))
	# A hewn beam ended higher up is a rafter too (Block, question 98).
	var foot2 := foot + Vector3i(0, 0, 1)
	put.call(ridge2.x, f0, ridge2.z + 1, VoxelDefs.CUT_DIRT)
	put.call(ridge2.x, f0 + 1, ridge2.z + 1, VoxelDefs.CUT_DIRT)
	authority.settle_all()
	authority.give_stack(1, _beam_stack("hewn_beam", 3, "oak", "seasoned"))
	r = _run_to("hewn_beam", foot2, "low", "", _side_target(ridge2 + Vector3i(0, 0, 1), Vector3i(-1, 0, 0)))
	check(r.get("ok", false) and r.get("kind", "") == "rafter" and int(r.get("used", 0)) == 3
		and BlockRegistry.type_name(w.get_block(foot2.x, foot2.y, foot2.z)) == "rafter",
		"a hewn beam ended higher up is placed as a rafter, one timber per metre of slope (%s)" % str(r.get("reason", "")))
	# A short rafter stands on its foot when the ridge goes; dig its footing away and it falls.
	put.call(ridge2.x, f0 + 1, ridge2.z, VoxelDefs.AIR)
	authority.settle_all()
	check(authority.beams.has(id), "a short rafter stays up on its foot when its ridge goes")
	put.call(foot.x, site.y, foot.z, VoxelDefs.AIR)
	authority.settle_all()
	check(w.get_block(foot.x, foot.y, foot.z) == VoxelDefs.AIR and not authority.beams.has(id), "with its footing dug away the rafter falls")
	# A fixed pitch (the C key) needs no ridge: two short rafters lean together.
	var fa := Vector3i(site.x + 1, f0, site.z - 2)
	var fb := fa + Vector3i(3, 0, 0)
	_clear_inv()
	authority.give_stack(1, _beam_stack("rafter", 4, "hazel", "green"))
	_stand(Vector3(fa.x + 1.5, f0, fa.z + 2.5))
	var ground_a := _top_target(Vector3i(fa.x + 1, site.y, fa.z))
	plan = Beams.plan_to(authority, 1, "rafter", fa, "low", "", ground_a)
	check(plan["ok"] and plan.get("pitch", "") == "1_2", "with the pitch automatic, an end one along and level is a 1:2 rafter (%s)" % str(plan["why"]))
	r = _run_to("rafter", fa, "low", "1_1", ground_a)
	var ra := int(r.get("beam", -1))
	check(r.get("ok", false) and authority.beams.get(ra, {}).get("pitch", "") == "1_1" and int(authority.beams.get(ra, {}).get("length", 0)) == 2,
		"with the pitch fixed at 1:1 a short rafter goes up on its foot alone (%s)" % str(r.get("reason", "")))
	r = _run_to("rafter", fb, "low", "1_1", _top_target(Vector3i(fb.x - 1, site.y, fb.z)))
	var rb := int(r.get("beam", -1))
	check(r.get("ok", false) and BlockRegistry.property(w.get_block(fb.x - 1, f0 + 1, fb.z), "facing") == "west",
		"a second one leans in from the other side (%s)" % str(r.get("reason", "")))
	put.call(fa.x - 1, f0, fa.z, VoxelDefs.CUT_DIRT)
	put.call(fa.x - 1, f0, fa.z, VoxelDefs.AIR)
	authority.settle_all()
	check(authority.beams.has(ra) and authority.beams.has(rb), "the leaning pair stays up when the ground beside it is disturbed")
	# A long rafter can't stand on its foot alone.
	var fc := Vector3i(site.x - 2, f0, site.z + 1)
	_clear_inv()
	authority.give_stack(1, _beam_stack("rafter", 4, "hazel", "green"))
	_stand(Vector3(fc.x + 1.5, f0, fc.z + 2.5))
	plan = Beams.plan_to(authority, 1, "rafter", fc, "low", "1_1", _top_target(Vector3i(fc.x + 2, site.y, fc.z)))
	check(not plan["ok"] and (plan["blocks"] as Array).size() == 3, "a 3-piece rafter with nothing at its top is refused (%s)" % str(plan["why"]))
	_clear_inv()
	authority.settle_all()


func _items_near(p: Vector3, item: String, r := 4.0) -> int:
	var n := 0
	for e in entities.items_near(p, r):
		if entities.get_entity(e).get("item", "") == item:
			n += int(entities.get_entity(e).get("count", 1))
	return n


func _test_roofs(site: Vector3i) -> void:
	print("-- roofs (M5 PR 4)")
	var w := world
	var t := BlockRegistry.tables()
	var raf := BlockRegistry.state_of("rafter", {"facing": "east", "pitch": "1_1", "part": "low"})
	var sl: PackedFloat32Array = t["slopes"]
	var si: int = (t["slope_first"] as PackedInt32Array)[raf] * 8
	check((t["slope_count"] as PackedInt32Array)[raf] == 1 and is_equal_approx(sl[si + 6], 1.0) and is_equal_approx(sl[si + 7], 0.0),
		"an east-facing rafter is drawn as one slab rising 1 m along x")
	var covered := BlockRegistry.state_of("thatch_roof", {"facing": "east", "pitch": "1_1", "part": "low", "frame": "rafter"})
	check(VoxelDefs.seals(covered) and VoxelDefs.covers(covered) and Beams.is_run_state(covered)
		and not Beams.is_run_state(BlockRegistry.state_of("thatch_roof", {"facing": "east", "pitch": "1_1", "part": "low", "frame": "none"})),
		"a covered rafter seals and keeps rain off and stays part of its run")
	var put := func(x: int, y: int, z: int, m: int) -> void:
		w.set_block(x, y, z, m)
		for ci in VoxelDefs.MICRO_CELLS:
			authority.disturb(Vector3i(x, y, z) * 2 + VoxelDefs.cell_coords(ci))
	var f0 := site.y + 1
	for x in range(-3, 9):
		for z in range(-3, 7):
			for y in range(f0, f0 + 8):
				if w.get_block(site.x + x, y, site.z + z) != VoxelDefs.AIR:
					w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	# One rafter climbing east at 1:1 to an earth ridge.
	var foot := Vector3i(site.x, f0, site.z + 1)
	var ridge := Vector3i(foot.x + 2, f0 + 2, foot.z)
	for y in [f0, f0 + 1, f0 + 2]:
		put.call(ridge.x, y, ridge.z, VoxelDefs.CUT_DIRT)
	authority.settle_all()
	_clear_inv()
	_stand(Vector3(foot.x + 0.5, f0, foot.z + 3.5))
	authority.give_stack(1, _beam_stack("rafter", 2, "hazel", "green"))
	var r := _run_to("rafter", foot, "low", "", _side_target(ridge, Vector3i(-1, 0, 0)))
	var id := int(r.get("beam", -1))
	check(r.get("ok", false) and authority.beams.has(id), "a rafter goes up to cover (%s)" % str(r.get("reason", "")))
	# Thatch on the rafter: the piece is covered and keeps its run.
	_clear_inv()
	authority.give(1, "thatch_bundle", 1)
	var on_foot := {"kind": "voxel", "micro": foot * 2, "normal": Vector3i(0, 1, 0)}
	r = authority.request_place(1, _addr_of("thatch_bundle"), on_foot)
	check(not r.get("ok", false) and w.get_block(foot.x, foot.y, foot.z) == raf, "one bundle isn't enough for a block of thatch")
	authority.give(1, "thatch_bundle", 5)
	r = authority.request_place(1, _addr_of("thatch_bundle"), on_foot)
	check(r.get("ok", false) and w.get_block(foot.x, foot.y, foot.z) == covered and Beams.id_at(w, foot) == id and _have("thatch_bundle") == 4,
		"two thatch bundles cover a rafter piece, which keeps its beam id (%s)" % str(r.get("reason", "")))
	# Beside it, across the slope: a covering with nothing under it, held by the rafter.
	r = authority.request_place(1, _addr_of("thatch_bundle"), _side_target(foot, Vector3i(0, 0, 1)))
	var gap := foot + Vector3i(0, 0, 1)
	var gs := w.get_block(gap.x, gap.y, gap.z)
	check(r.get("ok", false) and BlockRegistry.type_name(gs) == "thatch_roof" and BlockRegistry.property(gs, "frame") == "none",
		"thatch laid beside it fills the next block across the slope (%s)" % str(r.get("reason", "")))
	r = authority.request_place(1, _addr_of("thatch_bundle"), _side_target(gap, Vector3i(0, 0, 1)))
	check(not r.get("ok", false) and w.get_block(gap.x, gap.y, gap.z + 1) == VoxelDefs.AIR, "thatch reaches only 1 m from a rafter (%s)" % str(r.get("reason", "")))
	r = authority.request_place(1, _addr_of("thatch_bundle"), _side_target(foot, Vector3i(1, 0, 0)))
	check(not r.get("ok", false), "a covering isn't laid up or down the slope from the side")
	# Bark on the upper piece, then sod over the bark.
	var upper := foot + Vector3i(1, 1, 0)
	authority.give(1, "bark_shingles", 2)
	authority.give(1, "sod_block", 4)
	var on_upper := {"kind": "voxel", "micro": upper * 2, "normal": Vector3i(0, 1, 0)}
	r = authority.request_place(1, _addr_of("bark_shingles"), on_upper)
	check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(upper.x, upper.y, upper.z)) == "bark_roof", "bark shingles cover a rafter piece")
	r = authority.request_place(1, _addr_of("sod_block"), on_upper)
	var us := w.get_block(upper.x, upper.y, upper.z)
	check(r.get("ok", false) and BlockRegistry.type_name(us) == "sod_roof" and _have("sod_block") == 2 and Beams.id_at(w, upper) == id,
		"sod laid on the bark makes a sod roof (%s)" % str(r.get("reason", "")))
	r = authority.request_place(1, _addr_of("sod_block"), on_foot)
	check(r.get("ok", false) == false or BlockRegistry.type_name(w.get_block(foot.x, foot.y, foot.z)) == "thatch_roof",
		"sod isn't laid on thatch")
	# A swing takes the top covering off: the sod, then the bark.
	authority.players[1]["last_swing"] = -100000
	r = Shapes.take_down(authority, 1, upper * 2)
	check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(upper.x, upper.y, upper.z)) == "bark_roof" and _have("sod_block") >= 4,
		"a swing at the sod roof takes the sod back and leaves the bark")
	authority.players[1]["last_swing"] = -100000
	r = Shapes.take_down(authority, 1, upper * 2)
	check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(upper.x, upper.y, upper.z)) == "rafter" and _have("bark_shingles") == 2
		and Beams.id_at(w, upper) == id and authority.beams.has(id), "another takes the bark off; the rafter stays in its run")
	# A ridge cap on a beam.
	var pa := Vector3i(site.x + 5, f0, site.z + 4)
	put.call(pa.x, f0, pa.z, VoxelDefs.CUT_DIRT)
	put.call(pa.x + 2, f0, pa.z, VoxelDefs.CUT_DIRT)
	authority.settle_all()
	authority.give_stack(1, _beam_stack("hewn_beam", 1, "oak", "seasoned"))
	_stand(Vector3(pa.x + 1.5, f0, pa.z + 2.5))
	r = _run_to("hewn_beam", pa + Vector3i(1, 0, 0), "high", "", _side_target(pa + Vector3i(2, 0, 0), Vector3i(-1, 0, 0)))
	var cb := pa + Vector3i(1, 0, 0)
	check(r.get("ok", false) and BlockRegistry.type_name(w.get_block(cb.x, cb.y, cb.z)) == "beam", "a short ridge beam for a cap (%s)" % str(r.get("reason", "")))
	r = authority.request_place(1, _addr_of("thatch_bundle"), {"kind": "voxel", "micro": cb * 2 + Vector3i(0, 1, 0), "normal": Vector3i(0, 1, 0)})
	var cs := w.get_block(cb.x, cb.y, cb.z)
	check(r.get("ok", false) and BlockRegistry.type_name(cs) == "thatch_cap" and BlockRegistry.property(cs, "level") == "high"
		and VoxelDefs.seals(cs) and Beams.is_run_state(cs), "thatch on a ridge beam makes a ridge cap that seals (%s)" % str(r.get("reason", "")))
	# Gravity: dig the rafter's footing away and the run falls with its thatch; the gap piece follows.
	var at := Vector3(foot) + Vector3(0.5, 0, 0.5)
	var before := _items_near(at, "thatch_bundle", 5.0)
	put.call(foot.x, site.y, foot.z, VoxelDefs.AIR)
	authority.settle_all()
	check(not authority.beams.has(id) and w.get_block(foot.x, foot.y, foot.z) == VoxelDefs.AIR and w.get_block(gap.x, gap.y, gap.z) == VoxelDefs.AIR
		and _items_near(at, "thatch_bundle", 5.0) - before == 4, "with its footing gone the covered rafter falls, and the thatch beside it falls too")
	_clear_inv()
	authority.settle_all()


func _test_m41_species(site: Vector3i) -> void:
	print("-- M4.1 batch 5 species: fish, waterfowl, beaver, deer, boar, fox")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the species tests")
	var saved_hours := clock.hours
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	_put_player(at)
	var want := ["pike", "perch", "eel", "duck", "goose", "beaver", "red_deer", "roe_deer", "boar", "fox"]
	var missing: Array[String] = []
	for sp in want:
		if Animals.spec(sp).is_empty() or Butchery.carcass_cfg(sp).is_empty() or not AnimalModels.has_model(sp):
			missing.append(sp)
	check(missing.is_empty(), "the ten batch 5 species have data, a carcass and a model (missing: %s)" % ", ".join(missing))
	# Every carcass step gives real items, and the big game gives its hide.
	var gives := {}
	for sp in want:
		for stp in Butchery.carcass_cfg(sp)["steps"]:
			for g in stp["gives"]:
				gives[str(g[0])] = true
	check(gives.has("red_deer_hide") and gives.has("roe_deer_hide") and gives.has("boar_hide") and gives.has("beaver_pelt") and gives.has("fox_pelt") and gives.has("antler"),
		"skinning deer, boar, beaver and fox gives their hides; a red deer gives antler")
	# Habitats: pike and perch keep to the ponds and the river, waterfowl and beaver to the shore.
	var narrow = null
	var wide = null
	var shore = null
	for z in range(4, world.size_blocks.z - 4, 3):
		for x in range(4, world.size_blocks.x - 4, 3):
			if Animals.water_spot(authority, x + 0.5, z + 0.5, 0.5) != null:
				if Animals.wide_water(authority, x + 0.5, z + 0.5):
					if wide == null:
						wide = Vector2(x + 0.5, z + 0.5)
				elif narrow == null:
					narrow = Vector2(x + 0.5, z + 0.5)
			if shore == null and Animals.habitat_spot(authority, "duck", x + 0.5, z + 0.5) != null:
				shore = Vector2(x + 0.5, z + 0.5)
		if narrow != null and wide != null and shore != null:
			break
	check(narrow != null and wide != null and Animals.habitat_spot(authority, "pike", narrow.x, narrow.y) == null
		and Animals.habitat_spot(authority, "trout", narrow.x, narrow.y) != null and Animals.habitat_spot(authority, "pike", wide.x, wide.y) != null,
		"pike keep to the ponds and the river; trout swim up the narrow streams too (%s, %s)" % [narrow, wide])
	var inland = null
	for x in range(4, world.size_blocks.x - 4, 7):
		if Animals.water_m(authority, x + 0.5, at.z) > 30.0:
			inland = Vector2(x + 0.5, at.z)
			break
	check(shore != null and Animals.water_m(authority, shore.x, shore.y) <= float(Animals.cfg("spawn")["shore_m"])
		and inland != null and Animals.habitat_spot(authority, "duck", inland.x, inland.y) == null,
		"mallards stand on dry land by the water, not far inland")
	check(Animals.active("eel", 23.0) and not Animals.active("eel", 12.0) and Animals.active("beaver", 22.0), "eels and beavers come out at night")
	# The boar charges a player who comes too close, gores, and gives up when beaten.
	clock.hours = 48.0 + 20.0
	var v := authority.vitals(1)
	v["health"] = 100.0
	var boar := Animals.make("boar", at + Vector3(2.0, 0, 0))
	var bid := entities.add(boar)
	for i in 4:
		clock.hours += Animals.bite_hours(Animals.spec("boar")) * 1.1
		Animals.step(authority, boar, 0.2)
	check(boar["state"] == "charge" and Survival.health(v) < 100.0, "a boar within reach charges and gores (health %d)" % roundi(Survival.health(v)))
	var far_boar := Animals.make("boar", at + Vector3(9.0, 0, 0))
	var fbid := entities.add(far_boar)
	Animals.step(authority, far_boar, 0.1)
	check(far_boar["state"] != "charge", "a boar further off doesn't charge unprovoked")
	Animals.hurt(authority, far_boar, 1.0)
	Animals.step(authority, far_boar, 0.1)
	check(far_boar["state"] == "charge", "a hurt boar turns on the hunter")
	entities.remove(fbid)
	for i in int(Animals.spec("boar")["flee_after_hits"]):
		Animals.hurt(authority, boar, 1.0)
	Animals.step(authority, boar, 0.1)
	check(boar["state"] == "flee" and float(boar["hp"]) > 0.0, "enough hits drive a boar off")
	entities.remove(bid)
	# A deer runs from far off (from a walking player: AnimalSenses).
	AnimalSenses.set_speed(authority, 1, 4.3)
	var deer := Animals.make("red_deer", at + Vector3(20.0, 0, 0))
	var did := entities.add(deer)
	Animals.step(authority, deer, 0.1)
	check(deer["state"] == "flee", "a red deer runs from a player %s away" % Units.length(20.0))
	entities.remove(did)
	# Their hides: deer and boar dehair for leather, beaver and fox tan as fur.
	var bare := Crafting.output_stack({"src": Quality.make_stack("red_deer_hide_scraped"), "recipe": "dehair_red_deer", "taken": {}, "surface": "ground"}, {}, "scraper", 50.0)
	var leather := Crafting.output_stack({"src": bare, "recipe": "brain_tan_bare_red_deer", "taken": {}, "surface": "ground"}, {}, "scraper", 50.0)
	check(bare.get("item", "") == "red_deer_hide_bare" and leather.get("item", "") == "hide_brained" and int(leather.get("count", 0)) == 3,
		"a dehaired red deer hide brain-tans into 3 hides' worth of leather")
	check(GameData.item("fox_pelt_brained")["smokes_into"] == "fox_fur" and GameData.item("beaver_pelt_scraped")["dries_into"] == "beaver_rawhide"
		and GameData.recipe("thong_boar")["output"] == "cordage", "fox and beaver pelts tan into fur; boar rawhide cuts into strip")
	# Traps catch the new species; the fox raids stored food.
	check((Traps.kind_cfg("pit_cover")["catch"] as Dictionary).has("red_deer") and (Traps.kind_cfg("fish_trap")["catch"] as Dictionary).has("eel")
		and (Traps.kind_cfg("fishing_net")["catch"] as Dictionary).has("perch"), "pit traps take deer and boar, fish traps eels, nets perch and pike")
	check(Raiders._about("fox", 22.0) and not Raiders._about("fox", 12.0), "foxes raid stored food at night")
	clock.hours = saved_hours
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_clothes(site: Vector3i) -> void:
	print("-- M4.1 leftovers: clothing from the new furs and leather")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the clothing tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	# Every wear slot but face and belt now has a crafted piece.
	var slots := {}
	for id in ["leather_tunic", "leather_leggings", "moccasins", "fur_hat", "fur_cloak", "fur_mitts", "foot_wraps"]:
		slots[Clothing.slot_of(id)] = true
	check(slots.has("shirt") and slots.has("pants") and slots.has("shoes") and slots.has("hat") and slots.has("jacket") and slots.has("gloves"),
		"leather tunic, leggings, moccasins and the fur hat fill the shirt, pants, shoes and hat slots")
	var missing: Array[String] = []
	for rid in ["fur_cloak_beaver", "fur_cloak_fox", "foot_wraps_beaver", "foot_wraps_fox", "fur_mitts_beaver", "fur_mitts_fox", "fur_hat", "fur_hat_fox",
			"leather_tunic", "leather_leggings", "moccasins"]:
		if GameData.recipe(rid).is_empty():
			missing.append(rid)
	check(missing.is_empty(), "the new clothing recipes exist (missing: %s)" % ", ".join(missing))
	# A beaver-fur cloak: two tanned beaver furs laced together.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("beaver_fur", 2))
	authority.give_stack(1, Quality.make_stack("cordage", 3))
	_select("beaver_fur")
	var w := authority.request_place(1, "", _top_target(site + Vector3i(0, 0, 2)))
	var wid: int = w.get("id", -1)
	authority.request_craft_choose(1, wid, "fur_cloak_beaver")
	_hold_last("chert_flake")
	var fr := _work_until_done(wid)
	var cloak: Dictionary = fr.get("output", {})
	check(fr.get("completed", false) and cloak.get("item", "") == "fur_cloak" and authority.count_item(1, "beaver_fur") == 0,
		"two tanned beaver furs make a fur cloak")
	check(str(cloak.get("state", {}).get("parts", [{}])[0].get("material", "")) == "beaver_hide", "the cloak remembers it is beaver fur")
	check(float(cloak.get("q", 0.0)) > 0.0 and Clothing.warmth(cloak, 0.0) > 0.0, "a beaver cloak keeps you warm (quality %.0f)" % float(cloak.get("q", 0.0)))
	# A leather tunic from deer leather.
	_clear_inv()
	var deer := [{"material": "deer_hide", "condition": "tanned"}]
	authority.give_stack(1, Quality.make_stack("leather", 2, deer))
	authority.give_stack(1, Quality.make_stack("cordage", 4))
	_select("leather")
	w = authority.request_place(1, "", _top_target(site + Vector3i(1, 0, 2)))
	wid = w.get("id", -1)
	authority.request_craft_choose(1, wid, "leather_tunic")
	_hold_last("chert_flake")
	fr = _work_until_done(wid)
	var tunic: Dictionary = fr.get("output", {})
	check(fr.get("completed", false) and tunic.get("item", "") == "leather_tunic" and authority.count_item(1, "leather") == 0 and authority.count_item(1, "cordage") == 0,
		"two deer leathers and 4 cordage make a leather tunic")
	var fibre := Quality.make_stack("rough_fibre_tunic")
	fibre["q"] = 5.0
	check(Clothing.warmth(tunic, 0.0) > Clothing.warmth(fibre, 0.0), "a leather tunic is warmer than the rough fibre one")
	check(Clothing.treatable(tunic), "leather can be treated with fat or wax like fur")
	# The player model shows each piece, in its fur's colours.
	var inv := Inventory.create()
	inv["worn"][Inventory.WORN_SLOTS.find("jacket")] = cloak
	inv["worn"][Inventory.WORN_SLOTS.find("shirt")] = tunic
	inv["worn"][Inventory.WORN_SLOTS.find("hat")] = Quality.make_stack("fur_hat", 1, [{"material": "fox_hide", "condition": "tanned"}])
	inv["worn"][Inventory.WORN_SLOTS.find("pants")] = Quality.make_stack("leather_leggings")
	inv["worn"][Inventory.WORN_SLOTS.find("shoes")] = Quality.make_stack("moccasins")
	var mats := Clothing.worn_materials(inv)
	check(mats.get("jacket", "") == "beaver_hide" and mats.get("hat", "") == "fox_hide" and mats.get("shirt", "") == "deer_hide",
		"the worn pieces report their fur and leather")
	var worn := Inventory.worn_ids(inv)
	worn["mats"] = mats
	var body := PlayerModel.build(worn)
	check(PeopleRig.worn_layer(body, "tunic_leather") != null and PeopleRig.worn_layer(body, "hat_fur") != null
		and PeopleRig.worn_layer(body, "cloak_fur") != null and PeopleRig.worn_layer(body, "moccasins") != null,
		"the player model wears the leather tunic, fur hat, cloak and moccasins")
	check(PlayerModel.has_model("leather_leggings") and PlayerModel.fur_look("fox_hide", PlayerModel.FUR_WOLF) != PlayerModel.FUR_WOLF,
		"leggings have a model and fox fur has its own look")
	body.free()
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


func _gives_of(sp: String) -> Dictionary:
	var out := {}
	for stp in Butchery.carcass_cfg(sp)["steps"]:
		for g in stp["gives"]:
			out[str(g[0])] = int(out.get(str(g[0]), 0)) + int(g[1])
	return out


func _test_m41_antler_and_more(site: Vector3i) -> void:
	print("-- M4.1 leftovers: antler, boar tusks, castoreum, down")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the antler tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	check(_gives_of("boar").get("boar_tusk", 0) == 2 and _gives_of("beaver").get("castoreum", 0) == 1
		and _gives_of("duck").get("down", 0) > 0 and _gives_of("goose").get("down", 0) > _gives_of("duck").get("down", 0),
		"a boar gives 2 tusks, a beaver castoreum, ducks and geese down")
	# Antler: a hammer and two tines; the billet knaps with fewer fractures.
	var bil := Crafting.output_stack({"src": Quality.make_stack("antler"), "recipe": "antler_hammer", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	check(bil.get("item", "") == "antler_hammer" and GameData.recipe("antler_hammer").get("also", {}).get("antler_tine", 0) == 2,
		"an antler is cut into a hammer and 2 tines")
	var wp := _nodule_wp("sound", "hand_axe", 901)
	wp["flaws"] = []
	var hard := Crafting.fracture_at(wp, 3, 0, 50.0, 0.0, "hammerstone")
	var soft := Crafting.fracture_at(wp, 3, 0, 50.0, 0.0, "antler_hammer")
	check(hard > 0.0 and _approx(soft, hard * 0.6, 0.001), "the antler hammer knaps with fewer fractures than a hammerstone (%.3f vs %.3f)" % [soft, hard])
	check(Crafting.tool_ok(GameData.recipe("hand_axe"), "antler_hammer"), "the antler hammer works as a knapping hammer")
	var bone_fl := Crafting.output_stack({"src": Quality.make_stack("bone"), "recipe": "pressure_flaker", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	var ant_fl := Crafting.output_stack({"src": Quality.make_stack("antler_tine"), "recipe": "antler_flaker", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	check(ant_fl.get("item", "") == "pressure_flaker" and float(ant_fl["q"]) > float(bone_fl["q"]),
		"an antler-tipped pressure flaker comes out better than a bone one (%.0f vs %.0f)" % [float(ant_fl["q"]), float(bone_fl["q"])])
	# A barbed harpoon: better at fish than the leister, and it can be thrown.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("pole", 1))
	authority.give_stack(1, Quality.make_stack("barbed_point", 1))
	authority.give_stack(1, Quality.make_stack("cordage", 2))
	authority.give_stack(1, Quality.make_stack("chert_flake", 1))   # splits the pole's tip
	var hr: Dictionary = load("res://tests/hand_join_helper.gd").make(self, authority, "harpoon")   # in the hands (Block, 2026-12-26)
	check(hr.get("completed", false) and hr.get("output", {}).get("item", "") == "harpoon" and authority.count_item(1, "barbed_point") == 0,
		"a pole, a barbed antler point and cordage make a harpoon")
	var htd := ToolDefs.tool_data("harpoon")
	check(float(htd["strike"]["fish_mult"]) > float(ToolDefs.tool_data("leister")["strike"]["fish_mult"]) and Hunting.can_throw("harpoon") and HeldModels.has_model("harpoon"),
		"the barbed harpoon holds fish better than the fish spear and can be thrown")
	# Tusk scraper: fleshes hides faster than stone.
	var ts := Crafting.output_stack({"src": Quality.make_stack("boar_tusk"), "recipe": "tusk_scraper", "taken": {}, "surface": "stone"}, {}, "chert_flake", 50.0)
	check(ts.get("item", "") == "tusk_scraper" and Crafting.strike_seconds({"tool": "scrape", "seconds": 1.0}, "tusk_scraper", 50.0) < Crafting.strike_seconds({"tool": "scrape", "seconds": 1.0}, "scraper", 50.0),
		"a split boar tusk makes a scraper that fleshes hides faster")
	# Castoreum on a snare draws foxes (and beavers by water) for a few days.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("castoreum", 1))
	_select("castoreum")
	var tpos := Vector3(site.x + 0.5, site.y + 1, site.z + 2.5)
	var tid := entities.add({"type": "trap", "kind": "snare", "pos": tpos, "stack": Quality.make_stack("snare"), "kept": [],
		"rolled_h": clock.hours, "catch": "", "caught_h": -1.0}, true)
	var lr := authority.request_place(1, "", {"kind": "entity", "id": tid})
	var te := entities.get_entity(tid)
	check(lr.get("action", "") == "lure" and authority.count_item(1, "castoreum") == 0 and te.get("lure", "") == "castoreum", "castoreum smeared on a snare lures it")
	var base: Dictionary = Traps.kind_cfg("snare")["catch"]
	var lured := Traps.lured_catch(te, base)
	check(_approx(float(lured["fox"]), float(base["fox"]) * 3.0, 0.0001) and lured.has("beaver") and not base.has("beaver"),
		"a lured snare catches foxes 3x as often, and beavers too")
	var old := te.duplicate(true)
	old["rolled_h"] = float(te["lure_until_h"]) + 1.0
	check(_approx(float(Traps.lured_catch(old, base)["fox"]), float(base["fox"]), 0.0001), "the scent wears off after a few days")
	entities.remove(tid)
	# Down stuffing: warmer than grass dry, worse when soaked.
	var grass := Quality.make_stack("foot_wraps")
	grass["q"] = 50.0
	grass["stuffed"] = true
	var downy := grass.duplicate(true)
	downy.erase("stuffed")
	downy["down"] = true
	check(Clothing.warmth(downy, 0.0) > Clothing.warmth(grass, 0.0) and Clothing.warmth(downy, 100.0) - Clothing.warmth(grass, 100.0) < Clothing.warmth(downy, 0.0) - Clothing.warmth(grass, 0.0),
		"down stuffing is warmer than grass, but loses more of it wet")
	var mit := GameData.recipe("fur_mitts")
	var last: Dictionary = mit["stages"][mit["stages"].size() - 1]
	# Raw wool (question 333) is the second choice after down.
	check((last.get("alt", []) as Array).size() == 2 and last["alt"][0]["uses"].has("down") and last["alt"][1]["uses"].has("raw_wool"),
		"the stuffing step takes down first, then raw wool, grass otherwise")
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false


func _test_m41_last_bits() -> void:
	print("-- M4.1 last bits: hide glue, bladders and stomachs, incisor chisel, bird eggs, down bedroll")
	var rd := _gives_of("red_deer")
	check(rd.get("bladder", 0) == 1 and rd.get("stomach", 0) == 1 and rd.get("hooves", 0) == 4 and rd.get("hide_scraps", 0) > 0
		and _gives_of("beaver").get("beaver_incisor", 0) == 2 and _gives_of("trout").get("fish_skin", 0) == 1,
		"butchery gives bladders, stomachs, hooves, hide scraps, beaver incisors and fish skin")
	var glue_ok := true
	for src in ["fish_skin", "hooves", "hide_scraps"]:
		glue_ok = glue_ok and str(GameData.item(src).get("boils_into", "")) == "hide_glue"
	check(glue_ok, "fish skin, hooves and hide scraps boil into hide glue")
	var glued := false
	for sg in GameData.recipe("hafted_stone_axe")["stages"]:
		for alt in (sg as Dictionary).get("alt", []):
			if (alt["uses"] as Dictionary).has("hide_glue") and float(alt["glue"]) > float(sg.get("glue", 1.0)):
				glued = true
	check(glued, "hide glue can glue a hafted head, better than spruce pitch")
	var flask := Crafting.output_stack({"src": Quality.make_stack("bladder"), "recipe": "bladder_flask", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	check(flask.get("item", "") == "bladder_flask" and WaterContainers.holds_water("bladder_flask") and WaterContainers.capacity("bladder_flask") > WaterContainers.capacity("bark_container"),
		"a bladder ties into a flask that holds more than a bark container")
	var paunch := Crafting.output_stack({"src": Quality.make_stack("stomach"), "recipe": "paunch_bag", "taken": {}, "surface": "ground"}, {}, "chert_flake", 50.0)
	check(paunch.get("item", "") == "paunch_bag" and HotStones.is_vessel_item("paunch_bag"), "a stomach becomes a paunch bag for hot-stone boiling")
	var ch := Crafting.output_stack({"src": Quality.make_stack("beaver_incisor"), "recipe": "incisor_chisel", "taken": {}, "surface": "wood"}, {}, "chert_flake", 50.0)
	check(ch.get("item", "") == "incisor_chisel" and HeldModels.has_model("incisor_chisel")
		and Crafting.strike_seconds({"tool": "carve", "seconds": 1.0}, "incisor_chisel", 50.0) < Crafting.strike_seconds({"tool": "carve", "seconds": 1.0}, "stone_knife", 50.0),
		"a beaver incisor chisel carves faster than a stone knife")
	var bed := Crafting.output_stack({"src": Quality.make_stack("leather"), "recipe": "down_bedroll", "taken": {}, "surface": "ground"}, {}, "chert_flake", 50.0)
	check(bed.get("item", "") == "down_bedroll" and ItemDefs.places_shape("down_bedroll") >= 0
		and float(GameData.item("down_bedroll")["bedding_c"]) > float(GameData.item("woven_mat")["bedding_c"]), "a down bedroll is the warmest bedding")
	# A live duck lays an egg now and then, but doesn't pile them up.
	var duck := Animals.make("duck", Vector3(authority.players[1]["pos"]))
	duck["id"] = -1
	var lcfg: Dictionary = Animals.spec("duck")["lays"]
	check(Animals.lay(authority, duck, lcfg) == -1 and float(duck["lay_h"]) > clock.hours, "a bird seen for the first time lays later")
	var saved_h := clock.hours
	var eggs: Array[int] = []
	for i in 4:
		clock.hours = float(duck["lay_h"]) + 0.01
		var eid := Animals.lay(authority, duck, lcfg)
		if eid >= 0:
			eggs.append(eid)
	check(eggs.size() == 3 and str(entities.get_entity(eggs[0]).get("item", "")) == "bird_egg", "a duck lays eggs on the ground, at most 3 in one spot (%d)" % eggs.size())
	for eid in eggs:
		entities.remove(eid)
	clock.hours = saved_h


## The reed mat is bed-sized, two blocks long (Kyle, 2026-12-20), and E on
## it lies you down on it to sleep. `mb`: the mat's foot, laid from the
## south, so its head is one block north. Takes the mat up at the end.
func _test_mat_bed(mb: Vector3i) -> void:
	var hb := mb + Vector3i(0, 0, -1)
	var fs := world.get_block(mb.x, mb.y, mb.z)
	var hs := world.get_block(hb.x, hb.y, hb.z)
	check(BlockRegistry.property(fs, "end") == "foot" and BlockRegistry.property(fs, "facing") == "north"
		and BlockRegistry.type_name(hs) == "woven_mat" and BlockRegistry.property(hs, "end") == "head",
		"a reed mat is two blocks long, its head on the far side (%s, %s)" % [BlockRegistry.state_name(fs), BlockRegistry.state_name(hs)])
	check(Shapes.partner_block(world, hb, hs) == mb and Shapes.base_block(world, hb, hs) == mb
		and world.get_block_data(hb, Shapes.DATA_KEY).is_empty() and not world.get_block_data(mb, Shapes.DATA_KEY).is_empty(),
		"the mat's head finds its foot, which keeps the item")
	check(Shapes.on_bedding(authority, Vector3(hb.x + 0.5, hb.y + 0.125, hb.z + 0.5)), "the mat's head is bedding too")
	check(BlockRegistry.id_of_saved("woven_mat") == BlockRegistry.state_of("woven_mat"), "a one-block mat from an older save loads as a mat")
	# E on the mat: lie down on it and sleep.
	var vit := authority.vitals(1)
	var keep := vit.duplicate(true)
	vit["awake"] = 1.0
	var r := authority.request_interact(1, {"kind": "voxel", "micro": Vector3i(hb.x * 2, hb.y * 2, hb.z * 2), "normal": Vector3i(0, 1, 0)})
	check(not r.get("ok", false) and not bool(vit.get("asleep", false)), "E on a mat while not tired doesn't sleep (%s)" % r.get("reason", ""))
	vit["awake"] = 12.0
	vit["core"] = 37.0
	r = authority.request_interact(1, {"kind": "voxel", "micro": Vector3i(hb.x * 2, hb.y * 2, hb.z * 2), "normal": Vector3i(0, 1, 0)})
	var mid := Vector3(mb.x + 0.5, mb.y + 0.125, mb.z)
	check(r.get("ok", false) and r.get("action", "") == "sleep" and bool(vit.get("asleep", false)) and bool(vit.get("bedding", false))
		and float(vit.get("bedding_c", 0.0)) > 0.0, "E on the mat lies you down asleep on it (%s)" % r.get("reason", ""))
	check(r.has("lie_at") and (r["lie_at"] as Vector3).distance_to(mid) < 0.01 and (authority.players[1]["pos"] as Vector3).distance_to(mid) < 0.01,
		"you lie in the middle of the mat (%s)" % str(r.get("lie_at", "")))
	# A better bed brings rest back faster (Kyle, 2026-12-20).
	check(is_equal_approx(float(vit.get("bed_rest", 0.0)), float(GameData.item("woven_mat")["bed_rest"])) and float(vit["bed_rest"]) > 1.0,
		"sleeping on the mat brings rest back faster than the floor")
	var on_mat := vit.duplicate(true)
	var on_floor := vit.duplicate(true)
	on_floor["bed_rest"] = 1.0
	var ctx := {"air_c": 15.0, "activity": 0.0}
	Survival.step(on_mat, 1.0, ctx)
	Survival.step(on_floor, 1.0, ctx)
	check(float(on_mat["awake"]) < float(on_floor["awake"]), "an hour on the mat takes away more exhaustion than an hour on the floor (%.2f vs %.2f)" % [float(on_mat["awake"]), float(on_floor["awake"])])
	check(float(GameData.item("down_bedroll").get("bed_rest", 1.0)) > float(GameData.item("woven_mat")["bed_rest"])
		and float(GameData.item("leaf_litter").get("bed_rest", 1.0)) == 1.0, "the bedroll rests you best; leaf litter no better than the floor")
	authority.request_wake(1)
	for k in keep:
		vit[k] = keep[k]
	vit.erase("bedding")
	vit.erase("bedding_c")
	vit.erase("bed_rest")
	# A mat needs 2 m of clear ground.
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("woven_mat", 1))
	_select("woven_mat")
	var wall := mb + Vector3i(2, 0, -1)
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.LOOSE_DIRT)
	_stand(Vector3(mb.x + 2.5, mb.y, mb.z + 2.5))
	r = authority.request_place(1, "", _top_target(mb + Vector3i(2, -1, 0)))
	check(not r.get("ok", false) and world.get_block(mb.x + 2, mb.y, mb.z) == VoxelDefs.AIR, "a mat isn't laid without room for its length (%s)" % r.get("reason", ""))
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.AIR)
	_clear_inv()
	# Taking it up by its head takes up the whole mat, as one mat.
	authority.players[1]["last_swing"] = -100000
	_stand(Vector3(mb.x + 0.5, mb.y, mb.z + 1.5))
	r = Shapes.take_down(authority, 1, Vector3i(hb.x * 2, hb.y * 2, hb.z * 2))
	check(r.get("ok", false) and world.get_block(mb.x, mb.y, mb.z) == VoxelDefs.AIR and world.get_block(hb.x, hb.y, hb.z) == VoxelDefs.AIR
		and authority.count_item(1, "woven_mat") == 1, "taking up the mat's head takes up the whole mat (%s)" % r.get("reason", ""))
	_clear_inv()


func _test_m41_camp_and_drive(site: Vector3i) -> void:
	print("-- M4.1 leftovers: woven mat, willow-rod basket, wet fur, hide-lined pit, drive fences")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the camp tests")
	var saved_pos: Vector3 = authority.players[1]["pos"]
	authority.survival_frozen = true
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	# A woven reed mat: laid like leaf bedding, and warmer to sleep on.
	check(GameData.recipe("woven_mat").get("kind", "") == "weave" and GameData.recipe("withy_pack_basket").get("kind", "") == "weave",
		"the reed mat and the willow-rod pack basket are woven")
	_clear_inv()
	authority.give_stack(1, Quality.make_stack("woven_mat", 1))
	_select("woven_mat")
	var r := authority.request_place(1, "", _top_target(site))
	var mb := site + Vector3i(0, 1, 0)
	check(r.get("ok", false) and BlockRegistry.type_name(world.get_block(mb.x, mb.y, mb.z)) == "woven_mat", "a woven mat is laid on the ground (%s)" % r.get("reason", ""))
	var on := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	check(Shapes.on_bedding(authority, on) and Shapes.bedding_c(authority, on) > 0.0, "the mat is bedding, warmer than leaf litter")
	var v := authority.vitals(1).duplicate(true)
	v["wet"] = 0.0
	v["asleep"] = true
	v["bedding"] = true
	v["bedding_c"] = Shapes.bedding_c(authority, on)
	var v2 := v.duplicate()
	v2["bedding_c"] = 0.0
	check(Survival.comfort_c(v) < Survival.comfort_c(v2), "sleeping on a mat lowers the comfort temperature")
	_test_mat_bed(mb)
	# The withy pack basket: a worn back container with a bigger grid.
	var wb := GameData.item("withy_pack_basket")
	check(wb.get("wear", "") == "back" and int((wb["container"]["grid"] as Array)[0]) * int((wb["container"]["grid"] as Array)[1]) >= 8,
		"the willow-rod pack basket is worn on the back")
	# Wet fur: soaks with you, dries slowly worn, fast on a rack by a fire.
	_clear_inv()
	var inv := authority.inventory(1)
	var cloak := Quality.make_stack("fur_cloak")
	cloak["q"] = 50.0
	var ji := Inventory.WORN_SLOTS.find("jacket")
	var was_jacket = inv["worn"][ji]
	inv["worn"][ji] = cloak
	authority.vitals(1)["wet"] = 80.0
	Clothing.step_wet(authority, 1, 0.1, 10.0)
	check(float(cloak.get("wet", 0.0)) >= 79.9, "a worn fur cloak soaks with you")
	authority.vitals(1)["wet"] = 0.0
	Clothing.step_wet(authority, 1, 1.0, 10.0)
	var after_worn := float(cloak.get("wet", 0.0))
	check(after_worn > 0.0 and after_worn < 80.0, "it dries slowly while worn (%.0f%% left after an hour)" % after_worn)
	var dry_c := cloak.duplicate(true)
	dry_c.erase("wet")
	check(Clothing.warmth(cloak, 0.0) < Clothing.warmth(dry_c, 0.0), "a wet cloak keeps less warmth even once you're dry")
	inv["worn"][ji] = was_jacket
	check(DryingRacks.hangs("fur_cloak"), "fur clothing hangs on a drying rack")
	var a1 := cloak.duplicate(true)
	var a2 := cloak.duplicate(true)
	var rk1 := {"stacks": [a1]}
	var rk2 := {"stacks": [a2]}
	Clothing.rack_dry(rk1, 1.0, false)
	Clothing.rack_dry(rk2, 1.0, true)
	check(float(a2.get("wet", 0.0)) < float(a1.get("wet", 0.0)) and float(a1.get("wet", 0.0)) < after_worn, "a rack dries it faster, faster still beside a fire")
	Clothing.rack_dry(rk2, 10.0, true)
	check(not a2.has("wet"), "and dries it right out")
	# The hide-lined boiling pit: pegged into a dug pit, filled by pouring.
	_clear_inv()
	var liner := Crafting.output_stack({"src": Quality.make_stack("red_deer_rawhide"), "recipe": "hide_pit_liner", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	check(liner.get("item", "") == "hide_pit_liner" and HotStones.is_pit_liner("hide_pit_liner") and WaterContainers.capacity("hide_pit_liner") > WaterContainers.capacity("bark_tub"),
		"rawhide makes a pit liner that holds more than a bark tub")
	authority.give_stack(1, liner)
	_select("hide_pit_liner")
	r = authority.request_place(1, "", _top_target(site))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("pit"), "the liner needs a pit dug first")
	var top := 2 * (site.y + 1)
	for dx in 2:
		for dz in 2:
			world.set_micro(2 * site.x + dx, top - 1, 2 * site.z + dz, VoxelDefs.AIR)
	var floor_mc := Vector3i(2 * site.x, top - 2, 2 * site.z)
	r = authority.request_place(1, "", {"kind": "voxel", "micro": floor_mc, "normal": Vector3i(0, 1, 0), "position": GameAuthority.micro_center(floor_mc)})
	check(r.get("ok", false), "pegged into a pit half a metre deep, the liner is set (%s)" % r.get("reason", ""))
	var lid := int(r.get("id", -1))
	var ln := entities.get_entity(lid)
	var jug := Quality.make_stack("bark_container")
	jug["water_l"] = WaterContainers.capacity("bark_container")
	authority.give_stack(1, jug)
	_select("bark_container")
	r = authority.request_place(1, "", {"kind": "entity", "id": lid})
	check(r.get("action", "") == "pour" and WaterContainers.water_l(ln["stack"]) > 0.9, "water poured from a container fills the liner (%s)" % r.get("reason", ""))
	entities.remove(lid)
	for dx in 2:
		for dz in 2:
			world.set_micro(2 * site.x + dx, top - 1, 2 * site.z + dz, VoxelDefs.DIRT)
	# Drive fences: deer won't cross one, and two arms meeting at a pit help it.
	var fence := Crafting.output_stack({"src": Quality.make_stack("pole"), "recipe": "drive_fence", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	check(fence.get("item", "") == "drive_fence" and ItemDefs.places_shape("drive_fence") >= 0, "poles and sticks make a drive fence piece")
	_clear_inv()
	authority.give_stack(1, fence)
	_select("drive_fence")
	r = authority.request_place(1, "", _top_target(site + Vector3i(2, 0, 0)))
	var fb := site + Vector3i(2, 1, 0)
	check(r.get("ok", false) and Animals.fence_at(authority, Vector3(fb.x + 0.5, fb.y, fb.z + 0.5)), "a drive fence piece stands on the ground (%s)" % r.get("reason", ""))
	var deer := Animals.make("roe_deer", Vector3(fb.x - 0.5, fb.y, fb.z + 0.5))
	deer["id"] = -1
	deer["goal"] = Vector3(fb.x + 2.5, fb.y, fb.z + 0.5)
	# Animal AI pass: a deer steers round a lone piece, but never steps into it.
	var in_fence := false
	for i in 40:
		Animals._move(authority, deer, 2.0, 0.05)
		if Animals.fence_at(authority, deer["pos"]):
			in_fence = true
	check(not in_fence, "a deer won't walk through it")
	var hare := Animals.make("hare", Vector3(fb.x - 0.5, fb.y, fb.z + 0.5))
	hare["id"] = -1
	hare["goal"] = Vector3(fb.x + 2.5, fb.y, fb.z + 0.5)
	for i in 40:
		Animals._move(authority, hare, 2.0, 0.05)
	check(float((hare["pos"] as Vector3).x) > float(fb.x + 1), "a hare slips through the brush")
	world.set_block(fb.x, fb.y, fb.z, VoxelDefs.AIR)
	var pit := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	check(Traps.drive_arms(authority, pit) == 0, "no fences, no arms")
	var placed: Array[Vector3i] = []
	var fst := BlockRegistry.state_of("drive_fence")
	for k in range(2, 6):
		placed.append(site + Vector3i(k, 1, 0))
		placed.append(site + Vector3i(0, 1, k))
	for b in placed:
		world.set_block(b.x, b.y, b.z, fst)
	check(Traps.drive_arms(authority, pit) == 2, "two fence arms meeting at the pit make a funnel")
	var base: Dictionary = Traps.kind_cfg("pit_cover")["catch"]
	var driven := Traps.driven_catch(base, 2)
	check(_approx(float(driven["red_deer"]), float(base["red_deer"]) * float(GameData.animals_cfg("drive_fences")["pit_mult"]), 0.0001)
		and _approx(float(driven["hare"]), float(base["hare"]), 0.0001), "the funnel raises the deer and boar catch, not hares")
	for k in range(2, 6):
		world.set_block(site.x, site.y + 1, site.z + k, VoxelDefs.AIR)
	check(Traps.drive_arms(authority, pit) == 1, "one straight arm alone isn't a funnel")
	for b in placed:
		world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	_clear_inv()
	_put_player(saved_pos)
	authority.survival_frozen = false

func _test_cellars(site: Vector3i) -> void:
	print("-- cellars (M5 PR 5)")
	var w := world
	var changed: Array = []
	var put := func(x: int, y: int, z: int, m: int) -> void:
		changed.append([Vector3i(x, y, z), w.get_block_raw(x, y, z)])
		w.set_block(x, y, z, m)
	# A 4 x 4 room dug out 6 blocks down, sealed by the ground all round.
	var f := site.y - 6
	for x in 4:
		for z in 4:
			for y in [f, f + 1]:
				put.call(site.x + x, y, site.z + z, VoxelDefs.AIR)
	var b := Vector3i(site.x + 1, f, site.z + 1)
	var room := Shelters.room_at(w, b)
	var r := Cellars.check(w, room)
	check(bool(room["closed"]) and bool(r["ok"]) and float(r["depth"]) >= 5.0 and float(r["share"]) > 0.5,
		"a sealed room dug %s down is a cellar (%s)" % [Units.length(float(r["depth"])), str(r["why"])])
	var inside := Cellars.temp_c(w, b, 22.0)
	check(inside < 22.0 and inside >= float(Cellars.cfg()["earth_c"]), "food in the cellar keeps near the ground's temperature (%s on a %s day)" % [Units.temp(inside), Units.temp(22.0)])
	# Food in a box in the cellar keeps better than the same box above ground
	# (crab apples, which the cellar's damp leaves alone: acorns go mouldy in
	# an open box there, Kyle, question 4301 (a)).
	var down := {"type": "storage", "pos": Vector3(b) + Vector3(0.5, 0.0, 0.5), "item": Quality.make_stack("bark_box")}
	down["item"]["contents"][0] = Quality.make_stack("crab_apples")
	var up := {"type": "storage", "pos": Vector3(site.x + 0.5, site.y + 1, site.z + 8.5), "item": Quality.make_stack("bark_box")}
	up["item"]["contents"][0] = Quality.make_stack("crab_apples")
	Storage.step(authority, down, 200.0, 212.0)
	Storage.step(authority, up, 200.0, 212.0)
	check(Spoilage.frac(Storage.contents(down)[0]) < Spoilage.frac(Storage.contents(up)[0]), "crab apples stored in the cellar keep longer than above ground")
	check(Cellars.status_text(w, room, 22.0).begins_with("Cellar: yes"), "the Surroundings panel says it's a cellar")
	# A shutter (a window) or a shaft open to the sky spoils it.
	put.call(site.x + 4, f + 1, site.z + 1, BlockRegistry.state_of("plank_shutter", {"facing": "east"}))
	var r2 := Cellars.check(w, Shelters.room_at(w, b))
	check(not bool(r2["ok"]) and str(r2["why"]).contains("windows"), "a window means it isn't a cellar (%s)" % str(r2["why"]))
	for y in range(f + 2, site.y + 1):
		put.call(site.x, y, site.z, VoxelDefs.AIR)
	check(Cellars.share_at(w, b) == 0.0 and Cellars.temp_c(w, b, 22.0) == 22.0, "a cellar open to the sky keeps nothing cool")
	# Too shallow: the same room 2 blocks down isn't deep enough.
	var shallow := Cellars.check(w, {"closed": true, "openings": 0, "shutters": 0, "doors": 0, "floor_y": roundi(Shelters.ground_avg(w, b.x, b.z)) - 2, "lo": b, "hi": b, "insulation": 0.6})
	check(not bool(shallow["ok"]) and str(shallow["why"]).contains("below the ground"), "a shallow room is too high to be a cellar")
	changed.reverse()
	for c in changed:
		var p: Vector3i = c[0]
		w.set_block(p.x, p.y, p.z, int(c[1]))


func _test_smokehouses(site: Vector3i) -> void:
	print("-- smokehouses and chimneys (M5 PR 5)")
	var w := world
	var changed: Array = []
	var put := func(x: int, y: int, z: int, m: int) -> void:
		changed.append([Vector3i(x, y, z), w.get_block_raw(x, y, z)])
		w.set_block(x, y, z, m)
	var f0 := site.y + 1
	for x in range(-7, 9):
		for z in range(-4, 8):
			for y in range(f0, f0 + 14):
				if w.get_block(site.x + x, y, site.z + z) != VoxelDefs.AIR:
					put.call(site.x + x, y, site.z + z, VoxelDefs.AIR)
			put.call(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
	var wall := VoxelDefs.CUT_DIRT
	# The smoke room: 4 x 4 inside (x 0..3, z 0..3), 2 high, a flat earth roof.
	# The firebox: 3 x 3 inside (x -4..-2, z 0..2), sharing the wall at x -1.
	for x in range(-5, 5):
		for z in range(-1, 5):
			var in_room := x >= 0 and x <= 3 and z >= 0 and z <= 3
			var in_box := x >= -4 and x <= -2 and z >= 0 and z <= 2
			for y in [f0, f0 + 1]:
				if not in_room and not in_box:
					put.call(site.x + x, y, site.z + z, wall)
			put.call(site.x + x, f0 + 2, site.z + z, wall)
	put.call(site.x - 1, f0, site.z + 1, VoxelDefs.AIR)                   # the 1-block opening
	var chimney := BlockRegistry.state_of("chimney")
	put.call(site.x + 4, f0 + 1, site.z + 1, chimney)                     # chimney on the far side
	check(Smokehouses.is_chimney(chimney) and VoxelDefs.seals(chimney) and VoxelDefs.covers(chimney)
		and GameData.recipe("chimney").get("output", "") == "chimney" and GameData.recipe("chimney_limestone").get("output", "") == "chimney"
		and ItemDefs.places_shape("chimney") == chimney, "the chimney block is a crafted piece of stone and clay that seals and covers")
	var fire := Fires.make_fire(Vector3(site.x - 2.5, f0, site.z + 1.5))
	fire["stage"] = "fuel"
	fire["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	fire["wood"] = "oak"
	var fid := entities.add(fire, true)
	var b := Vector3i(site.x + 2, f0, site.z + 2)
	var room := Shelters.room_at(w, b)
	var h := Smokehouses.check(authority, room, room["interior"])
	check(bool(h["ok"]) and int(h["area"]) == 16 and int(h["capacity"]) > 0 and int((h["fire"] as Dictionary).get("id", -1)) == fid,
		"a room with a firebox and a chimney opposite is a smokehouse (%s)" % str(h["why"]))
	# A rack in the room smokes fish from the firebox, though the fire is out of a campfire's reach.
	var rpos := Vector3(site.x + 2.5, f0, site.z + 2.5)
	check(Smoking.fire_at(authority, rpos).is_empty(), "the firebox fire is too far for campfire smoking")
	var rack := {"type": "rack", "pos": rpos, "rack": Quality.make_stack("drying_rack"), "stacks": [Quality.make_stack("fish_raw")]}
	var rid := entities.add(rack, true)
	var sm := Smokehouses.smoke_at(authority, rpos, false)
	check(not sm.is_empty() and float(sm["mult"]) > 1.0, "the smokehouse smokes a rack in it faster than a campfire (%.2fx)" % float(sm.get("mult", 0.0)))
	DryingRacks.dry_food(authority, entities.get_entity(rid), 1.0, authority.clock.hours)
	var smoked := float((entities.get_entity(rid)["stacks"][0] as Dictionary).get("smoke", 0.0))
	check(smoked > 1.0, "an hour in the smokehouse smokes the fish more than an hour (%.2f h)" % smoked)
	# Cords hung from a beam smoke faster still.
	var beam := BlockRegistry.state_of("beam", {"axis": "x", "level": "high"})
	put.call(site.x + 1, f0 + 1, site.z + 1, beam)
	_clear_inv()
	_stand(Vector3(site.x + 2.5, f0, site.z + 2.5))
	authority.give(1, "cordage", 1)
	var t := {"kind": "voxel", "micro": Vector3i(site.x + 1, f0 + 1, site.z + 1) * 2 + Vector3i(1, 1, 1), "normal": Vector3i(0, -1, 0)}
	check(Smokehouses.wants_hang(authority, "cordage", t), "cordage aimed at a beam hangs a cord")
	var r := authority.request_place(1, _addr_of("cordage"), t)
	var cid := int(r.get("id", -1))
	var cord := entities.get_entity(cid)
	check(r.get("action", "") == "hang_cord" and bool(cord.get("hung", false)) and DryingRacks.max_pieces(cord) == int(Smokehouses.cfg()["hang_max"]),
		"a cord hangs from the beam (%s)" % str(r.get("reason", "")))
	var hs := Smokehouses.smoke_at(authority, cord.get("pos", Vector3.ZERO), true)
	check(not hs.is_empty() and float(hs["mult"]) > float(sm["mult"]), "food hung on a cord from a beam smokes fastest")
	authority.give(1, "meat_raw", 1)
	r = authority.request_place(1, _addr_of("meat_raw"), {"kind": "entity", "id": cid})
	check(r.get("action", "") == "hang" and DryingRacks.piece_count(entities.get_entity(cid)) == 1, "raw meat hangs on the cord")
	check(Smokehouses.status_text(authority, room, room["interior"]).begins_with("Smokehouse: yes"), "the Surroundings panel says it's a smokehouse")
	# The beam goes: the cord falls with what hangs on it.
	w.set_block(site.x + 1, f0 + 1, site.z + 1, VoxelDefs.AIR)
	var before := entities.of_type("item").size()
	check(Smokehouses.settle_cord(authority, cid, entities.get_entity(cid)) and entities.get_entity(cid).is_empty()
		and entities.of_type("item").size() > before, "a cord whose beam is gone falls with its meat")
	# No chimney: no smokehouse.
	w.set_block(site.x + 4, f0 + 1, site.z + 1, wall)
	room = Shelters.room_at(w, b)
	var h2 := Smokehouses.check(authority, room, room["interior"])
	check(not bool(h2["ok"]) and str(h2["why"]).contains("chimney") and Smokehouses.smoke_at(authority, rpos, false).is_empty(),
		"without a chimney it isn't a smokehouse (%s)" % str(h2["why"]))
	# Question 107 (Block): a fire in a closed room with no chimney fills it with smoke.
	var feet := Vector3(site.x + 2.5, f0, site.z + 2.5)
	var st_n := Shelters.evaluate(w, feet)
	check(Smokehouses.smoky(authority, st_n), "a fire in a closed room with no chimney fills it with smoke")
	var oldpos: Vector3 = authority.players[1]["pos"]
	authority.players[1]["pos"] = feet
	var hp := Survival.health(authority.players[1]["vitals"])
	Smokehouses.indoor_smoke(authority, 1, st_n, 1.0)
	check(Survival.health(authority.players[1]["vitals"]) < hp and bool(authority.players[1].get("smoky", false))
		and str(HudStatus.badges(authority.players[1]["vitals"], 15.0, {}, 1.0, true, null, true)).contains("Smoky"),
		"the smoke slowly costs health and shows a badge (%.1f to %.1f)" % [hp, Survival.health(authority.players[1]["vitals"])])
	w.set_block(site.x + 4, f0 + 1, site.z + 1, chimney)
	var st_c := Shelters.evaluate(w, feet)
	Smokehouses.indoor_smoke(authority, 1, st_c, 1.0)
	check(not Smokehouses.smoky(authority, st_c) and not bool(authority.players[1].get("smoky", true)), "a chimney carries the smoke out")
	authority.players[1]["pos"] = oldpos
	authority.players[1]["smoky"] = false
	authority.players[1]["vitals"]["health"] = hp
	w.set_block(site.x + 4, f0 + 1, site.z + 1, wall)
	# A chimney beside the firebox, not opposite, doesn't do.
	w.set_block(site.x, f0 + 1, site.z - 1, chimney)
	room = Shelters.room_at(w, b)
	h2 = Smokehouses.check(authority, room, room["interior"])
	check(not bool(h2["ok"]), "a chimney on the firebox side doesn't draw the smoke across")
	entities.remove(rid)
	entities.remove(fid)
	for it in entities.of_type("item"):
		if (it["pos"] as Vector3).distance_to(rpos) < 4.0:
			entities.remove(int(it["id"]))
	_clear_inv()
	changed.reverse()
	for c in changed:
		var p: Vector3i = c[0]
		w.set_block(p.x, p.y, p.z, int(c[1]))


## Belt pouches (Block, Q45): bark and woven grass pouches before the leather
## one, hung on a belt loop, holding small items.
func _test_answered_pouch() -> void:
	print("-- answered questions: belt pouches")
	var slots := func(id: String) -> int: return int(GameData.item(id)["container"]["slots"])
	for id in ["bark_pouch", "grass_pouch", "leather_pouch"]:
		check(GameData.item(id).has("pouch") and GameData.recipe(id).get("output", "") == id and BlockTextures.icon(id) != null,
			"%s is a pouch with a recipe and an icon" % id)
	check(slots.call("leather_pouch") > slots.call("bark_pouch") and slots.call("bark_pouch") == slots.call("grass_pouch"),
		"the leather pouch holds more than the early bark and grass pouches")
	check(int(GameData.item("grass_pouch")["durability"]) < int(GameData.item("bark_pouch")["durability"])
		and int(GameData.item("bark_pouch")["durability"]) < int(GameData.item("leather_pouch")["durability"]),
		"grass pouches wear out first, then bark, then leather")
	var inv := Inventory.create()
	var bi := Inventory.WORN_SLOTS.find("belt")
	inv["worn"][bi] = Quality.make_stack("cord_belt")
	var pouch := Quality.make_stack("bark_pouch")
	check(Inventory.refuse(inv, "belt:0", pouch) == "", "a pouch hangs on a belt loop")
	inv["hotbar"][0] = pouch
	check(Inventory.move(inv, "hotbar:0", "belt:1") == "" and Belt.pouch_slots(inv).size() == 2 and Inventory.valid_address(inv, "pouch:1")
		and not Inventory.valid_address(inv, "pouch:2"), "a hung bark pouch gives two pouch slots")
	check(Inventory.refuse(inv, "pouch:0", Quality.make_stack("billet")) != ""
		and Inventory.refuse(inv, "pouch:0", Quality.make_stack("bark_basket")) != "", "raw timber and baskets don't fit in a pouch")
	var flake := Quality.make_stack("chert_flake")
	check(Inventory.refuse(inv, "pouch:0", flake) == "", "a flake fits in a pouch")
	inv["hotbar"][1] = flake
	check(Inventory.move(inv, "hotbar:1", "pouch:0") == "" and Inventory.get_slot(inv, "pouch:0")["item"] == "chert_flake"
		and Belt.hangs(inv)[1]["contents"][0]["item"] == "chert_flake", "a flake moves into the pouch and travels with it")
	check(Inventory.count_item(inv, "chert_flake") == 1, "what is in a pouch counts as carried (crafting can use it)")
	var tinder := Quality.make_stack("tinder_bundle")
	tinder["count"] = 3
	# New things fill the hotbar first (Kyle, 2026-12-20), so fill it to see the pouch take them.
	var filled: Array[int] = []
	for i in Inventory.hotbar_size(inv):
		if inv["hotbar"][i] == null:
			inv["hotbar"][i] = Quality.make_stack("dirt")
			filled.append(i)
	check(Inventory.add(inv, tinder) == 3 and Inventory.get_slot(inv, "pouch:1") != null, "with the hotbar full, picked-up small things go into a free pouch slot when there is no basket")
	for i in filled:
		inv["hotbar"][i] = null
	check(Inventory.quick_move(inv, "pouch:1") == "" and Inventory.get_slot(inv, "pouch:1") == null, "shift-click takes things out of a pouch")
	Belt.hangs(inv)[0] = Quality.make_stack("stone_knife")
	var sel := Inventory.selected(inv)
	inv["hotbar"][sel] = null
	var drew_knife: bool = Belt.quick_draw(inv) == "" and inv["hotbar"][sel] != null and inv["hotbar"][sel]["item"] == "stone_knife"
	check(drew_knife and Belt.quick_draw(inv) == "" and inv["hotbar"][sel] == null and Belt.hung_ids(inv) == ["stone_knife", "bark_pouch"],
		"X draws tools but never the pouch (the second X hangs the knife back)")
	var body := PlayerModel.build({"belt": "cord_belt", "hangs": ["", "bark_pouch"]})
	check(body.has_node("hips/hang_1/tool"), "a hung pouch shows at the hip")
	body.free()
	# A pouch wears out while hung and spills what is in it.
	var saved_p: Dictionary = authority.players[1].duplicate(true)
	authority.players[1]["inv"] = inv
	var n0: int = authority.entities.entities.size()
	GearWear.step(authority, 1, 2000.0, 1.0)
	check(Belt.pouch_slots(authority.inventory(1)).is_empty() and authority.entities.entities.size() > n0,
		"a worn-out bark pouch falls apart and spills the flake")
	for k in saved_p:
		authority.players[1][k] = saved_p[k]
	authority.inventory_changed.emit(1)
func _test_answered_world() -> void:
	print("-- answered questions: thicker trunks, soil traits")
	# Q91: generated trunks are 0.2-0.45 m in radius, and a thick log bucks
	# into more raw timber than a thin one.
	var rmin := 9.0
	var rmax := 0.0
	for e in world.generated_entities:
		if str(e.get("type", "")) == "tree":
			rmin = minf(rmin, float(e["radius"]))
			rmax = maxf(rmax, float(e["radius"]))
	check(rmin >= 0.2 - 0.001 and rmax <= 0.45 + 0.001 and rmax > 0.35,
		"generated trunks are 0.2-0.45 m in radius (%.2f-%.2f)" % [rmin, rmax])
	check(Gathering.buck_pieces({"radius": 0.15}) == 1 and Gathering.buck_pieces({"radius": 0.45}) > Gathering.buck_pieces({"radius": 0.25}),
		"a thick log's length gives more raw timber (%d at 0.45 m, %d at 0.25 m)" % [Gathering.buck_pieces({"radius": 0.45}), Gathering.buck_pieces({"radius": 0.25})])
	check(SaveSystem.VERSION >= 20, "save version bumped for thicker trunks")
	# Q54: soil traits per column, generated with the world.
	var w := world.size_blocks.x
	var by := {}
	var damp_m := [0.0, 0]
	var dry_m := [0.0, 0]
	var bare := 0
	var bad := 0
	for z in range(0, world.size_blocks.z, 5):
		for x in range(0, w, 5):
			var t := Soil.traits(world, x, z)
			if t.is_empty():
				bare += 1
				continue
			for k in Soil.TRAITS + ["quality"]:
				if float(t[k]) < 0.0 or float(t[k]) > 1.0:
					bad += 1
			var g: String = t["ground"]
			if not by.has(g):
				by[g] = [0.0, 0.0, 0]
			by[g][0] += float(t["moisture"])
			by[g][1] += float(t["drainage"])
			by[g][2] += 1
			if str(g) == "grass":
				var wd := world.wdist(x, z)
				var acc: Array = damp_m if wd < 6.0 else (dry_m if wd > 40.0 else [])
				if not acc.is_empty():
					acc[0] += float(t["moisture"])
					acc[1] += 1
	check(bad == 0 and by.has("grass") and by.has("clay") and by.has("sand"),
		"soil traits stay 0-1 and cover grass, clay and sand (%s, %d bare)" % [str(by.keys()), bare])
	if by.has("clay") and by.has("sand"):
		var clay: Array = by["clay"]
		var sand: Array = by["sand"]
		check(clay[1] / clay[2] < sand[1] / sand[2], "clay drains worse than sand")
	check(damp_m[1] > 0 and dry_m[1] > 0 and damp_m[0] / damp_m[1] > dry_m[0] / dry_m[1],
		"grass ground by water is damper than far from it")
	check(Soil.traits(world, -1, 0).is_empty(), "no soil traits outside the world")


## Answered grass questions (Block, 2026-12-17): Q21 overuse thins and kills
## a stand, Q22 a sharp edge cuts more, Q24 grass by light and water.
func _test_answered_grass() -> void:
	print("-- answered questions: grass overuse, cutting tools, light and water")
	# Q24: thinner under generated tree crowns, thicker on open damp ground.
	var shaded := [0.0, 0]
	var damp := [0.0, 0]
	var dry := [0.0, 0]
	var w := world.size_blocks.x
	for z in range(0, world.size_blocks.z, 3):
		for x in range(0, w, 3):
			var cv := TallGrass.canopy_at(world, x, z)
			var d := TallGrass.site_density(world, x, z)
			var base := TallGrass.local_density(world.world_seed, x, z)
			if cv > 200:
				shaded[0] += d - base
				shaded[1] += 1
			elif cv == 0 and world.wdist(x, z) < 6.0:
				damp[0] += d - base
				damp[1] += 1
			elif cv == 0 and world.wdist(x, z) > 30.0:
				dry[0] += d - base
				dry[1] += 1
	check(shaded[1] > 50 and shaded[0] / shaded[1] < -0.3, "tall grass is much thinner under tree crowns (%.2f over %d columns)" % [shaded[0] / maxf(1, shaded[1]), shaded[1]])
	check(damp[1] > 50 and damp[0] / damp[1] > 0.1, "and thicker on open damp ground by water (+%.2f over %d columns)" % [damp[0] / maxf(1, damp[1]), damp[1]])
	check(dry[1] > 50 and absf(dry[0] / dry[1]) < 0.001, "open dry ground keeps the swath share (%.3f)" % [dry[0] / maxf(1, dry[1])])
	# Find a few stands on open ground.
	var cols := []
	for z in range(40, 470):
		for x in range(40, 470):
			var y := TallGrass.stand_y(world, x, z)
			if y >= 0 and absf(float(y) + 1.0 - world.ground_height_at(x + 0.5, z + 0.5, y + 3.0)) < 0.01 and cols.size() < 3 \
					and (cols.is_empty() or Vector2i(x, z).distance_to(Vector2i(cols[-1].x, cols[-1].z)) > 8):
				cols.append(Vector3i(x, y, z))
	check(cols.size() == 3, "found tall grass stands to work")
	if cols.size() < 3:
		return
	# Q22: a sharp flake cuts a stand at the base for 5, and wears.
	_clear_inv()
	var b: Vector3i = cols[0]
	_stand(Vector3(b.x + 0.5, b.y + 1, b.z + 1.5))
	_hold("chert_flake")
	var fl = Inventory.held(authority.inventory(1))
	var dur0 := int(fl["dur"])
	var r := authority.request_interact(1, _top_target(b))
	var cut_n := int((TallGrass.cfg()["cut"] as Dictionary)["yield"])
	check(r.get("cut", false) and int(r.get("count", 0)) == cut_n and cut_n > int(TallGrass.cfg()["yield"]),
		"a sharp flake cuts a stand at the base for %d cut grass (by hand %d)" % [cut_n, int(TallGrass.cfg()["yield"])])
	check(int(fl["dur"]) < dur0, "cutting grass wears the flake")
	check(TallGrass.cuts_with("stone_knife") and not TallGrass.cuts_with("hammerstone") and not TallGrass.cuts_with(ToolDefs.HAND), "knives cut grass; hammerstones and hands pull it")
	# Q21: pulling again before it grows back slows it, and too often kills it.
	_hold("hands")
	var b2: Vector3i = cols[1]
	_stand(Vector3(b2.x + 0.5, b2.y + 1, b2.z + 1.5))
	var k := Vector2i(b2.x, b2.z)
	authority.request_interact(1, _top_target(b2))
	var base_h := TallGrass.regrow_hours(authority.grass, b2.x, b2.z)
	var died := false
	var slower := true
	for i in 6:
		var before := TallGrass.regrow_hours(authority.grass, b2.x, b2.z)
		clock.hours += before * 0.6
		r = authority.request_interact(1, _top_target(b2))
		if r.get("died", false):
			died = true
			break
		slower = slower and TallGrass.regrow_hours(authority.grass, b2.x, b2.z) > before
	check(slower, "each early pull makes the stand slower to grow back (%.0f h at first)" % base_h)
	check(died and world.get_block(b2.x, b2.y, b2.z) == VoxelDefs.DIRT and TallGrass.stand_y(world, b2.x, b2.z) < 0,
		"pulled too often, the stand dies back to bare dirt")
	check(not authority.grass["strain"].has(k), "a dead stand keeps no strain")
	var b3: Vector3i = cols[2]
	_stand(Vector3(b3.x + 0.5, b3.y + 1, b3.z + 1.5))
	authority.request_interact(1, _top_target(b3))
	clock.hours += TallGrass.regrow_hours(authority.grass, b3.x, b3.z) * 0.6
	authority.request_interact(1, _top_target(b3))
	check(int(authority.grass["strain"].get(Vector2i(b3.x, b3.z), 0)) == 1, "an early pull strains a stand")
	clock.hours += TallGrass.regrow_hours(authority.grass, b3.x, b3.z) + 1.0
	TallGrass._prune(authority)
	check(not authority.grass["strain"].has(Vector2i(b3.x, b3.z)), "a stand left to grow back fully recovers")
	world.set_block(b2.x, b2.y, b2.z, VoxelDefs.GRASS)


## Answered roadmap questions (Block, 2026-12-17): Q1 quarried chert
## nodules, Q4 broken hafted tools leave their surviving part, Q16 abandoned
## assembly gives every part back unchanged.
func _test_answered_crafting(site: Vector3i) -> void:
	print("-- answered questions: quarried nodules, broken tools, abandoned work")
	check(site != Vector3i(-1, -1, -1), "found a flat site for the crafting answers")
	# Q1: break a few chert blocks cell by cell with a hammerstone.
	_clear_inv()
	var nodules := 0
	var rubble := 0
	for bx in 6:
		var b := site + Vector3i(bx, 0, 0)
		world.set_block(b.x, b.y, b.z, VoxelDefs.CHERT)
		_stand(Vector3(b.x + 0.5, b.y + 1.0, b.z + 1.8))
		for ci in VoxelDefs.MICRO_CELLS:
			var c := b * 2 + VoxelDefs.cell_coords(ci)
			var guard := 0
			var r := {}
			while world.get_micro(c.x, c.y, c.z) == VoxelDefs.CHERT and guard < 20:
				r = _swing("hammerstone", _cell(c))
				guard += 1
			if world.get_micro(c.x, c.y, c.z) == VoxelDefs.CHERT_RUBBLE:
				rubble += 1
			if str(r.get("quarried", "")) == "chert_nodule":
				nodules += 1
	var got := authority.count_item(1, "chert_nodule") + entities.of_type("item").filter(func(e): return e.get("item", "") == "chert_nodule").size()
	check(nodules > 0 and nodules < 48 and got >= nodules, "breaking 48 chert cells sometimes frees a nodule (%d) and leaves rubble (%d)" % [nodules, rubble])
	_stand(Vector3(site.x + 0.5, site.y + 1.0, site.z + 4.5))
	var lime := site + Vector3i(0, 0, 3)
	world.set_block(lime.x, lime.y, lime.z, VoxelDefs.LIMESTONE)
	var lr := {}
	for i in 30:
		lr = _swing("hammerstone", _cell(lime * 2 + Vector3i(0, 1, 0)))
		if lr.get("completed", false):
			break
	# Limestone frees no chert, though now and then a flint nodule (2026-12-20).
	var lime_mat := ""
	if str(lr.get("quarried", "")) == "chert_nodule":
		for pair in Inventory.stacks(authority.inventory(1)):
			if str(pair[1]["item"]) == "chert_nodule" and ItemDefs.stone_of(pair[1]) != "chert":
				lime_mat = ItemDefs.stone_of(pair[1])
	check(lr.get("completed", false) and (str(lr.get("quarried", "")) == "" or lime_mat == "flint"), "limestone gives no chert nodules (%s)" % lime_mat)
	# Q4: a hafted axe that breaks leaves its haft or its head.
	var left := {}
	var always := true
	var oak := true
	for i in 40:
		var axe := Quality.make_stack("hafted_stone_axe", 1, [{}, {"material": "oak", "condition": "seasoned"}])
		axe["dur"] = 1
		axe["q"] = 40.0 + i * 0.5   # varies the seeded roll
		var res := {"ok": true}
		var inv := authority.inventory(1)
		inv["hotbar"][0] = axe
		inv["sel"] = 0
		authority._wear_held(1, "hafted_stone_axe", -1, res)
		var st = inv["hotbar"][0]
		always = always and res.get("broke", "") == "hafted_stone_axe" and st != null
		if st != null:
			left[st["item"]] = int(left.get(st["item"], 0)) + 1
			if st["item"] == "haft":
				oak = oak and st["state"]["parts"][0]["material"] == "oak"
	check(always, "a broken hafted axe always leaves a part")
	check(oak, "the surviving haft is the oak it was made from")
	check(left.has("haft") and left.has("stone_axe_head") and int(left["haft"]) > int(left["stone_axe_head"]),
		"it usually leaves the haft (%d) and sometimes the head (%d)" % [int(left.get("haft", 0)), int(left.get("stone_axe_head", 0))])
	var stick := Quality.make_stack("digging_stick_refined")
	stick["dur"] = 1
	authority.inventory(1)["hotbar"][0] = stick
	var r1 := {"ok": true}
	authority._wear_held(1, "digging_stick_refined", -1, r1)
	check(r1.get("broke", "") != "" and authority.inventory(1)["hotbar"][0] == null, "a one-piece tool leaves nothing")
	# Q16: abandoning a half-made piece gives back its parts as they went in.
	# (The hafted axe is put together in the hands now, Block 2026-12-26, so
	# a ground recipe that takes a part early stands in for it.)
	_clear_inv()
	var top := _top_target(site + Vector3i(3, 0, 2))
	_stand(Vector3(site.x + 3.5, site.y + 1.0, site.z + 3.5))
	var hide := Quality.make_stack("leather")
	hide["q"] = 77.0
	var boards := Quality.make_stack("plank", 2)
	boards["q"] = 63.0
	authority.give_stack(1, hide)
	authority.give_stack(1, boards)
	_select("leather")
	var w := authority.request_place(1, "", top)
	var id: int = w.get("id", -1)
	authority.request_craft_choose(1, id, "leather_bellows")
	_hold_last("chert_flake")
	load("res://tests/build_helper.gd").set_parts(authority, id)
	for i in 4:
		tick(5000)
		if int(entities.get_entity(id).get("stage", 0)) == 0:   # a practised hand needs fewer strokes
			load("res://tests/build_helper.gd").stroke(authority, id)
	check(authority.count_item(1, "plank") == 0 and int(entities.get_entity(id).get("stage", 0)) == 1, "the boards are cut and taken")
	var ab := authority.request_craft_take_back(1, id)
	var back := {}
	for pair in Inventory.stacks(authority.inventory(1)):
		back[pair[1]["item"]] = float(pair[1]["q"])
	check(ab.get("action", "") == "abandon" and not entities.entities.has(id) and _approx(float(back.get("leather", 0)), 77.0)
		and _approx(float(back.get("plank", 0)), 63.0) and authority.count_item(1, "plank") == 2, "abandoning gives the leather (q77) and boards (q63) back unchanged")
