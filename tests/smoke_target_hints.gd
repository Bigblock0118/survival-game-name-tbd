extends RefCounted
## Smoke check that the crosshair target box reads exactly as it did before
## `Main._target_info` and `Main._rmb_action` were split into the small
## per-system helpers under scripts/ui/target_hints/ (Block's bug-check
## ranking, 2026-12-21: parallel branches kept colliding in main.gd).
##
## A sample of targets (water, ground, every entity type) is looked at with a
## sample of things held, and a hash of each answer (title, detail, actions)
## is compared with the line in tests/golden/target_hints.txt, which was
## written from the old code.
## When a hint changes on purpose, write the file again from the current code
## and look at what changed:
##   godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_target_hints --write-target-hints-golden
## `--dump-target-hints=/tmp/now.txt` also writes every answer in full, to
## diff one run against another.
## Kept in its own file so parallel branches don't collide in smoke_test.gd.

const GOLDEN := "res://tests/golden/target_hints.txt"

## What is held for each look: "" is bare hands. Tools matter for most
## targets, the rest for the right-click line.
const HOLDS: Array[String] = [
	"", "digging_stick_basic", "wooden_spade", "hammerstone", "stone_hand_axe", "hafted_stone_axe", "stone_knife",
	"chert_flake", "fire_drill", "pyrite", "tinder_bundle", "stick", "billet", "firewood",
	"bark_bucket", "bark_bucket:water", "clay_pot:water", "bark_tub", "mortar_stone", "drying_rack", "storage_basket",
	"meat_raw", "acorns", "willow_tea", "ochre_powder", "red_paint", "red_water_paint",
	"bark_torch", "fat_lamp", "tallow", "smouldering_amadou", "plank_sluice", "panning_dish", "tongs", "wooden_spear",
	"club", "dirt_block", "limestone_rubble", "daub", "einkorn_grain", "withies", "birch_bark", "chert_nodule", "bark_bowl",
]

## The short list, for targets where the held item mostly matters as a tool.
const TOOLS: Array[String] = [
	"", "wooden_spade", "hammerstone", "stone_hand_axe", "stone_knife", "chert_flake", "fire_drill", "pyrite",
	"tinder_bundle", "stick", "billet", "bark_bucket:water", "meat_raw", "bark_torch", "tongs", "ochre_powder",
]

## Targets whose label starts with one of these are looked at with HOLDS;
## the others with TOOLS.
const FULL := ["tree bee", "log bee", "water", "voxel grass", "voxel limestone", "voxel tilled", "voxel bedding", "fire", "woodpile", "storage", "sluice", "mortar", "rack", "vessel", "beehive"]


static func run(t, site: Vector3i) -> void:
	print("-- target box hints (TargetHints) read the same as before the split")
	if site == Vector3i(-1, -1, -1):
		t.check(false, "found a flat site for the target hint checks")
		return
	var looks := render(t, site, func(target: Dictionary, fitted: bool) -> Array:
		var c := HintCtx.new()
		c.bind(t.authority, t.entities, t.world, t.clock, 1)
		c.look(target, t.authority.players[1]["pos"], fitted)
		return TargetHints.info(c))
	var write := false
	var dump := ""
	for arg in OS.get_cmdline_user_args():
		if arg == "--write-target-hints-golden":
			write = true
		elif arg.begins_with("--dump-target-hints="):
			dump = arg.trim_prefix("--dump-target-hints=")
	var keys := PackedStringArray()
	var full := PackedStringArray()
	for l in looks:
		keys.append("%s\t%d" % [l[0], str(l[1]).hash()])
		full.append("%s\t%s" % [l[0], l[1]])
	if dump != "":
		var d := FileAccess.open(dump, FileAccess.WRITE)
		d.store_string("\n".join(full) + "\n")
		d.close()
	if write:
		var f := FileAccess.open(GOLDEN, FileAccess.WRITE)
		f.store_string("\n".join(keys) + "\n")
		f.close()
		print("  wrote %d lines to %s" % [keys.size(), GOLDEN])
	var gold := FileAccess.get_file_as_string(GOLDEN).split("\n", false)
	t.check(keys.size() > 800, "the sample looks at many targets with many things held (%d looks)" % keys.size())
	t.check(gold.size() == keys.size(), "the golden file has a line for every look (%d vs %d)" % [gold.size(), keys.size()])
	var bad := 0
	for i in mini(gold.size(), keys.size()):
		if gold[i] != keys[i]:
			bad += 1
			if bad <= 5:
				print("    differs: %s\n    now:     %s" % [gold[i].get_slice("\t", 0), full[i]])
	t.check(bad == 0, "every look reads as it did before the split (%d differ)" % bad)


## One entry per look: ["target | held", json of [title, detail, actions]].
## `info_fn(target, fitted) -> Array` is the thing being checked.
static func render(t, site: Vector3i, info_fn: Callable) -> Array:
	var saved_hours: float = t.clock.hours
	var saved_pos: Vector3 = t.authority.players[1]["pos"]
	var saved_survival: bool = t.authority.survival_frozen
	t.authority.survival_frozen = true
	# The same meters whichever steps ran before (water and exhaustion show in the box).
	var saved_vitals: Dictionary = t.authority.players[1]["vitals"]
	t.authority.players[1]["vitals"] = Survival.new_vitals()
	# The "(likely: ...)" guess on the right-click line follows the player's last
	# craft choice per item, so start with none, whatever earlier steps crafted
	# (a crude stone map chosen earlier in its shard made the step pass only
	# after its neighbours once the rubbing stone recipe came in).
	var p1: Dictionary = t.authority.players[1]
	var saved_picks = p1[CraftChoices.LAST_KEY] if p1.has(CraftChoices.LAST_KEY) else null
	p1.erase(CraftChoices.LAST_KEY)
	t.clock.hours = 100.0
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var made: Array[int] = []
	# Some lines depend on an entity's id (which tree has fungus), so the ids are
	# fixed here, and put back so later steps see the same ids as without this step.
	var saved_next_id: int = t.entities.next_id
	t.entities.next_id = 1000000
	# A hive's line says whether wild bees live near it: no trees count here,
	# whatever earlier steps left standing around.
	var bees_cfg: Dictionary = Bees.cfg()
	var saved_swarm_range = bees_cfg["swarm_range_m"]
	bees_cfg["swarm_range_m"] = 0.0
	# Two blocks beside the site: tilled soil and a leaf-litter bedding.
	var tilled := site + Vector3i(3, 0, 0)
	var bedding := site + Vector3i(4, 0, 0)
	t.world.set_block(tilled.x, tilled.y, tilled.z, Farming.tilled_id())
	t.world.set_block(bedding.x, bedding.y, bedding.z, BlockRegistry.id("leaf_bedding"))
	var targets := _targets(t, site, made)
	var out := []
	for tg in targets:
		var label := str(tg["label"])
		var holds := TOOLS
		for f in FULL:
			if label.to_lower().begins_with(f):
				holds = HOLDS
		if label.begins_with("voxel") and not label.to_lower() in FULL:
			holds = ["", "wooden_spade", "hammerstone"]
		for held in holds:
			_hold(t, held)
			for fitted in ([false, true] if label.begins_with("voxel") and held == "limestone_rubble" else [false]):
				var r: Array = info_fn.call(tg["target"], fitted)
				out.append(["%s | %s%s" % [label, held, " (fitted)" if fitted else ""], JSON.stringify(r)])
	for id in made:
		t.entities.remove(id)
	t.entities.next_id = saved_next_id
	bees_cfg["swarm_range_m"] = saved_swarm_range
	t.world.set_block(tilled.x, tilled.y, tilled.z, VoxelDefs.GRASS)
	t.world.set_block(bedding.x, bedding.y, bedding.z, VoxelDefs.GRASS)
	t._clear_inv()
	t.clock.hours = saved_hours
	t.authority.survival_frozen = saved_survival
	t.authority.players[1]["vitals"] = saved_vitals
	p1.erase(CraftChoices.LAST_KEY)
	if saved_picks != null:
		p1[CraftChoices.LAST_KEY] = saved_picks
	t._stand(saved_pos)
	return out


## Put `spec` in the selected hotbar slot: "" bare hands, "item", or
## "item:water" for a container with some water in it.
static func _hold(t, spec: String) -> void:
	t._clear_inv()
	var inv: Dictionary = t.authority.inventory(1)
	inv["sel"] = 0
	if spec == "":
		return
	var item := spec.get_slice(":", 0)
	var st := Quality.make_stack(item)
	if ToolDefs.is_tool_item(item):
		st["q"] = 50.0
		Durability.init(st)
	if spec.ends_with(":water"):
		Liquids.add(st, "water", 0.2)
	inv["hotbar"][0] = st


static func _add(t, made: Array[int], e: Dictionary) -> int:
	var id: int = t.entities.add(e)
	made.append(id)
	return id


## [{label, target}]: the look targets. Entities are added here and removed
## by the caller.
static func _targets(t, site: Vector3i, made: Array[int]) -> Array:
	var out := []
	var base := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var n := [0]   # a lambda copies plain numbers, so count in an array
	var ent := func(label: String, e: Dictionary) -> void:
		n[0] += 1
		e["pos"] = base + Vector3(1.5 * (n[0] % 10), 0, 1.5 * (n[0] / 10))
		var id := _add(t, made, e)
		out.append({"label": label, "target": {"kind": "entity", "id": id}})
	# Nothing, water, and the ground in several materials.
	out.append({"label": "none", "target": {}})
	var top: Dictionary = t._top_target(site)
	out.append({"label": "water", "target": {"kind": "water", "micro": top["micro"], "normal": top["normal"], "distance": 2.0}})
	for m in [VoxelDefs.GRASS, VoxelDefs.DIRT, VoxelDefs.LIMESTONE, VoxelDefs.GRAVEL, VoxelDefs.LOOSE_DIRT, VoxelDefs.BEDROCK]:
		out.append({"label": "voxel %s" % VoxelDefs.material_name(m),
			"target": {"kind": "voxel", "micro": top["micro"], "normal": top["normal"], "distance": 2.0, "material": m}})
	for tb in [["voxel tilled", site + Vector3i(3, 0, 0), VoxelDefs.GRASS], ["voxel bedding", site + Vector3i(4, 0, 0), VoxelDefs.GRASS]]:
		var tt: Dictionary = t._top_target(tb[1])
		out.append({"label": tb[0], "target": {"kind": "voxel", "micro": tt["micro"], "normal": tt["normal"], "distance": 2.0, "material": tb[2]}})
	# Trees, logs, stumps.
	ent.call("tree birch", TreeLogic.make_tree("birch", Vector3.ZERO, 8.0, 0.15))
	var notched := TreeLogic.make_tree("oak", Vector3.ZERO, 9.0, 0.3)
	notched["notch"] = 2
	notched["chops"] = 5
	ent.call("tree oak notched", notched)
	ent.call("tree spruce", TreeLogic.make_tree("spruce", Vector3.ZERO, 10.0, 0.25))
	ent.call("log birch green", {"type": "log", "species": "birch", "condition": "green", "dir": Vector3(1, 0, 0), "length": 3.0, "radius": 0.12, "bark": 0})
	ent.call("log oak dead", {"type": "log", "species": "oak", "condition": "deadwood", "dir": Vector3(0, 0, 1), "length": 4.0, "radius": 0.2, "bark": 0})
	ent.call("stump oak", {"type": "stump", "species": "oak", "radius": 0.3, "height": 0.4})
	# Plants, a crop, a picked patch.
	ent.call("plant nettle", Gathering.make_plant("nettle", Vector3.ZERO))
	ent.call("plant willow", Gathering.make_plant("willow", Vector3.ZERO))
	var picked := Gathering.make_plant("nettle", Vector3.ZERO)
	picked["picked_h"] = 99.0
	ent.call("plant nettle picked", picked)
	var crop := Gathering.make_plant("wild_einkorn", Vector3.ZERO)
	crop["crop"] = true
	crop["g"] = 0.4
	ent.call("plant crop", crop)
	# Workpieces: nothing chosen, and a stage recipe under way.
	ent.call("workpiece blank", Crafting.make_workpiece(Gathering.stack_of("stick", "birch", "deadwood", 1), Vector3.ZERO, "ground"))
	var wp := Crafting.make_workpiece(Gathering.stack_of("stick", "birch", "deadwood", 1), Vector3.ZERO, "ground")
	wp["recipe"] = "fire_drill"
	ent.call("workpiece fire drill", wp)
	# Fires in each stage.
	for stage in ["out", "laid", "tinder", "kindling", "fuel", "embers"]:
		var f := Fires.make_fire(Vector3.ZERO)
		f["stage"] = stage
		if stage != "out":
			f["tinder"] = {"material": "birch_bark", "condition": "retted"}
		if stage in ["kindling", "fuel"]:
			f["lay"] = [{"item": "stick", "material": "birch", "condition": "deadwood", "count": 1},
				{"item": "firewood", "material": "oak", "condition": "seasoned", "count": 1}]
		ent.call("fire %s" % stage, f)
	var potted := Fires.make_fire(Vector3.ZERO)
	potted["stage"] = "embers"
	potted["pot"] = {"stack": Quality.make_stack("clay_pot"), "heat_h": 0.0, "food": []}
	ent.call("fire embers pot", potted)
	# Things lying about.
	for it in [["item many", Gathering.stack_of("billet", "oak", "green", 3)], ["item one", Gathering.stack_of("chert_flake", "chert", "", 1)],
			["item meat", Gathering.stack_of("meat_raw", "", "", 1)]]:
		var ground: Dictionary = it[1]
		ground["type"] = "item"
		ent.call(it[0], ground)
	# Placed pieces.
	var pile := Woodpiles.make_pile(Vector3.ZERO)
	ent.call("woodpile empty", pile)
	var pile2 := Woodpiles.make_pile(Vector3.ZERO)
	pile2["stacks"] = [Gathering.stack_of("firewood", "oak", "seasoned", 4), Gathering.stack_of("firewood", "birch", "green", 2)]
	ent.call("woodpile two", pile2)
	var mound := Woodpiles.make_pile(Vector3.ZERO)
	mound["lit_h"] = 90.0
	mound["char_h"] = 5.0
	ent.call("woodpile mound lit", mound)
	var basket := Quality.make_stack("storage_basket")
	basket["contents"] = [null, null, null, null]
	ent.call("storage basket", {"type": "storage", "item": basket, "by": 1})
	ent.call("storage pit", {"type": "storage", "pit": "birch_bark", "contents": [null, null, null, null], "by": 1})
	ent.call("sluice", {"type": "sluice", "stack": Quality.make_stack("plank_sluice"), "facing": [1.0, 0.0], "bed": [0, 0],
		"loads": 0, "ore_loads": 0, "washed": 0.0, "grains": 0, "nuggets": 0, "washed_h": 90.0})
	ent.call("sluice with catch", {"type": "sluice", "stack": Quality.make_stack("plank_sluice"), "facing": [1.0, 0.0], "bed": [0, 0],
		"loads": 2, "ore_loads": 0, "washed": 0.0, "grains": 3, "nuggets": 1, "washed_h": 90.0})
	ent.call("mortar empty", {"type": "mortar", "stack": Quality.make_stack("mortar_stone"), "load": {}, "work": 0.0, "done": []})
	ent.call("mortar loaded", {"type": "mortar", "stack": Quality.make_stack("mortar_stone"), "load": Quality.make_stack("acorns", 3), "work": 0.5, "done": []})
	ent.call("beehive empty", {"type": "beehive", "stack": Quality.make_stack("log_hive"), "bees": false, "combs": 0,
		"combs_h": 90.0, "baited": false, "checked_day": 4, "forage_mult": 1.0})
	ent.call("beehive bees", {"type": "beehive", "stack": Quality.make_stack("log_hive"), "bees": true, "combs": 2,
		"combs_h": 90.0, "baited": true, "checked_day": 4, "forage_mult": 1.0})
	# A wild bee tree (the id decides which trees hold bees), open and shut, a felled
	# one with its nest, and a kept hive tipped over.
	var bee_species: String = Bees.cfg()["species"]
	for open in [false, true]:
		# A hollow this year's swarms chose (BeeForecast: the nests move each spring).
		while not Bees.bees_in(t.authority, {"type": "tree", "species": bee_species, "id": t.entities.next_id, "pos": Vector3.ZERO}):
			t.entities.next_id += 1
		var bt := TreeLogic.make_tree(bee_species, Vector3.ZERO, 9.0, 0.3)
		bt["nest_open"] = open
		ent.call("tree bee hollow %s" % ("open" if open else "shut"), bt)
	ent.call("log bee nest", {"type": "log", "species": bee_species, "condition": "green", "dir": Vector3(1, 0, 0), "length": 3.0,
		"radius": 0.2, "bark": 0, "nest": {"combs": 2, "brood": true, "felled_h": 99.0, "at": 1.0, "ang": 0.0, "angry": true}})
	ent.call("beehive tipped", {"type": "beehive", "stack": Quality.make_stack("log_hive"), "bees": true, "combs": 2,
		"combs_h": 90.0, "baited": true, "checked_day": 4, "forage_mult": 1.0, "tipped": true})
	ent.call("rack empty", {"type": "rack", "rack": Quality.make_stack("drying_rack"), "stacks": []})
	ent.call("rack hung", {"type": "rack", "rack": Quality.make_stack("cordage"), "stacks": [], "hung": true, "beam": Vector3i(0, 0, 0)})
	ent.call("vessel empty", {"type": "vessel", "stack": Quality.make_stack("bark_tub"), "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []})
	ent.call("vessel food", {"type": "vessel", "stack": Quality.make_stack("bark_tub"), "heat": 0.5, "boil_h": 0.0,
		"food": [{"item": "meat_raw", "count": 1, "boiled": true}], "stones": []})
	ent.call("light torch", {"type": "light", "stack": Quality.make_stack("bark_torch")})
	ent.call("light lamp", {"type": "light", "stack": Quality.make_stack("fat_lamp")})
	# Animals, a trap and a carcass.
	ent.call("animal red deer", Animals.make("red_deer", Vector3.ZERO))
	ent.call("animal hare", Animals.make("hare", Vector3.ZERO))
	ent.call("trap snare", {"type": "trap", "kind": "snare", "stack": Quality.make_stack("snare"), "kept": [], "by": 1,
		"rolled_h": 90.0, "catch": "", "caught_h": -1.0})
	ent.call("trap with catch", {"type": "trap", "kind": "snare", "stack": Quality.make_stack("snare"), "kept": [], "by": 1,
		"rolled_h": 90.0, "catch": "hare", "caught_h": 95.0})
	var deer := Animals.make("roe_deer", Vector3.ZERO)
	ent.call("carcass roe deer", Butchery.make(deer))
	ent.call("grindstone treadle", {"type": "grindstone", "kind": "treadle", "yaw": 0.0, "side": [1, 0], "w": 0.0, "w_h": -INF, "stack": Quality.make_stack("treadle_grindstone")})
	# Last, so the things above keep the ids their lines go by.
	var trough := {"type": "tin_trough", "facing": [1.0, 0.0], "bed": [0, 0], "legs": 1.0, "silt": 8, "gaps": 4,
		"loads": 0, "ore_loads": 0, "washed": 0.0, "grains": 0, "nuggets": 0, "washed_h": 90.0}
	ent.call("tin trough choked", trough)
	trough = trough.duplicate()
	trough["silt"] = 0
	ent.call("tin trough gaps", trough)
	trough = trough.duplicate()
	trough["gaps"] = 0
	trough["loads"] = 5
	trough["tin"] = 3
	ent.call("tin trough working", trough)
	return out
