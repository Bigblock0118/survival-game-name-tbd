class_name ProgressHints
extends RefCounted
## Contextual next-step hints for the early game (decided by Block, M6
## playtest): one short observation in the tips box, top right (Block), about the next step
## from nothing to tools, fire and shelter, shown only while the player is
## missing that step. Read-only: it looks at the local player's inventory,
## what they hold and aim at, fires near them and the structure class where
## they stand, and never changes anything, so it needs no request_* and works
## the same for every co-op player (main asks for its own `local_pid`).
##
## The steps form a ladder. The hint is for the step after the furthest one
## the player has reached, so skipping a step (finding chert before a digging
## stick) never leaves an old hint behind. "fire" and "shelter" are sticky
## once reached this session. H hides the shown hint (kept in
## user://settings.cfg with the other player settings); Esc → Options →
## Gameplay → "Next-step hints" turns them off and on (GameSettings
## "gameplay/hints"; turning them on again shows the hidden ones again).

const SECTION := "hints"
const STEPS := ["sticks", "digging_stick", "hammerstone", "chert", "edge", "tinder", "timber", "drill", "fire", "shelter",
	"pottery", "copper", "charcoal", "crucible", "mould", "casting"]
## The copper age steps after the shelter (asked for by Block, 2026-12-18):
## each is done by carrying anything it or a later step makes.
const FIRED := ["clay_pot", "clay_bowl", "storage_jar", "water_jar", "pot_lid", "clay_lamp", "potsherd", "grog", "fireclay", "unfired_crucible", "fireclay_pot"]
const COPPER_FINDS := ["malachite_grains", "copper_ore", "native_copper", "crushed_ore", "picked_ore"]
const CAST := ["copper_axe", "copper_knife", "copper_chisel", "copper_hoe", "copper_pick", "copper_adze", "copper_tongs", "copper_cake"]
const FIRE_NEAR_M := 8.0
const CHERT_ITEMS := ["chert_nodule", "chert_flake", "chert_core", "stone_hand_axe", "stone_axe_head", "scraper", "stone_knife"]
const DRILLS := ["fire_drill", "bow_drill", "pyrite"]
const SHELTERED := ["shelter", "solid_shelter"]
const WALL_PIECES := ["wattle_panel", "bark_panel", "hurdle_door", "plank_door", "plank_shutter"]
const COMPASS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

var dismissed := {}          # step id -> true (hidden with H)
var reached := {}            # sticky steps reached this session ("fire", "shelter")
var persist := true          # tests pass false so the settings file is left alone


func _init(load_settings := true) -> void:
	persist = load_settings
	if not load_settings:
		return
	var cf := ConfigFile.new()
	if cf.load(Units.SETTINGS_PATH) == OK:
		for id in cf.get_value(SECTION, "dismissed", []):
			dismissed[str(id)] = true


# --- facts -------------------------------------------------------------------

## Every item id the player carries, with counts: hotbar, back container, pack,
## pouches, the off-hand and tools hung on the belt (worn clothes aside).
static func carried(inv: Dictionary) -> Dictionary:
	var out := {}
	var sts: Array = []
	for pair in Inventory.stacks(inv):
		sts.append(pair[1])
	for st in inv.get("offhand", []):
		sts.append(st)
	for st in Belt.hangs(inv):
		sts.append(st)
	for st in sts:
		if st == null:
			continue
		var id := str(st["item"])
		out[id] = int(out.get(id, 0)) + int(st.get("count", 1))
	return out


static func _has_any(have: Dictionary, ids: Array) -> bool:
	for id in ids:
		if have.has(id):
			return true
	return false


static func _has_action(have: Dictionary, action: String) -> bool:
	for id in have:
		if ToolDefs.tool_data(str(id)).has(action):
			return true
	return false


## Which steps are done now, from plain facts. f: "have" (item id -> count),
## "fire" (a fire burns near the player), "sheltered" (standing in a shelter).
static func done_steps(f: Dictionary) -> Dictionary:
	var have: Dictionary = f.get("have", {})
	var d := {}
	d["sticks"] = have.has("stick")
	var digging := false
	for id in have:
		if str(id).begins_with("digging_stick"):
			digging = true
	d["digging_stick"] = digging
	d["hammerstone"] = have.has("hammerstone") or _has_action(have, "knap")
	d["chert"] = _has_any(have, CHERT_ITEMS)
	d["edge"] = _has_action(have, "carve")
	d["tinder"] = have.has("tinder_bundle")
	d["timber"] = have.has("billet") or have.has("firewood")
	d["drill"] = _has_any(have, DRILLS)
	d["fire"] = bool(f.get("fire", false))
	d["shelter"] = bool(f.get("sheltered", false))
	d["pottery"] = _has_any(have, FIRED)
	d["copper"] = _has_any(have, COPPER_FINDS)
	d["charcoal"] = have.has("charcoal")
	d["crucible"] = have.has("crucible")
	var mould := false
	var cast := _has_any(have, CAST)
	for id in have:
		mould = mould or GameData.item(str(id)).has("mould")
		cast = cast or str(id).begins_with("cast_")
	d["mould"] = mould
	d["casting"] = cast
	return d


## The next step: the one after the furthest step done ("" when all are done).
static func next_step(done: Dictionary) -> String:
	var last := -1
	for i in STEPS.size():
		if bool(done.get(STEPS[i], false)):
			last = i
	return "" if last + 1 >= STEPS.size() else str(STEPS[last + 1])


## "to the north-east" from `pos` toward `to` (x east, -z north).
static func direction_word(pos: Vector3, to: Vector2) -> String:
	var d := to - Vector2(pos.x, pos.z)
	var ang := atan2(d.y, d.x)
	var i := posmod(roundi(ang / (PI / 4.0)), 8)
	return COMPASS[i]


## The nearest limestone hill (the chert outcrops) to `pos`.
## `centres` is the world's outcrops (`VoxelWorld.outcrops`; every region has
## its own), or the start region's when the world isn't known.
static func nearest_outcrop(pos: Vector3, centres := PackedVector2Array(WorldGenerator.OUTCROPS)) -> Vector2:
	var best := Vector2(INF, INF)
	var bd := INF
	for c in centres:
		var dd := (c as Vector2).distance_to(Vector2(pos.x, pos.z))
		if dd < bd:
			bd = dd
			best = c
	return best


## The hint text for a step, as an observation. f also has "held" (item id in
## the hand), "aim" (the target's kind: "voxel", "entity", "water" or "") and
## "pos" (the player's feet).
static func text_for(step: String, f: Dictionary) -> String:
	var have: Dictionary = f.get("have", {})
	var held := str(f.get("held", ""))
	var pos: Vector3 = f.get("pos", Vector3.ZERO)
	match step:
		"sticks":
			return "Fallen sticks lie around the tree trunks."
		"digging_stick":
			if held == "stick" and str(f.get("aim", "")) == "voxel":
				return "Laid on the ground here (RMB), this stick could be snapped into a digging stick."
			return "A stick laid on the ground could be snapped into a digging stick."
		"hammerstone":
			return "Rounded hammerstones wash up along the stream and river banks."
		"chert":
			var oc := nearest_outcrop(pos, f.get("outcrops", PackedVector2Array(WorldGenerator.OUTCROPS)))
			if oc.distance_to(Vector2(pos.x, pos.z)) <= WorldGenerator.OUTCROP_RADIUS:
				return "Chert stones lie among the stones of this limestone hill."
			# Some wash down among the bank cobbles too (WorldGenerator.BANK_CHERT).
			return "Chert turns up among stream cobbles, and lies on the limestone hill to the %s." % direction_word(pos, oc)
		"edge":
			return "A chert stone laid on rock and struck with a hammerstone gives sharp flakes."
		"tinder":
			return "Dry grass or birch bark rubs into a tinder bundle that would take a spark."
		"timber":
			if not _has_action(have, "chop"):
				return "A dead fallen log holds dry raw timber, but only an axe cuts it; a chert stone knaps into a hand axe."
			return "A dead fallen log gives dry raw timber, even on the first day."
		"drill":
			return "A dry stick and dry raw timber, carved with a flake, would make a fire drill."
		"fire":
			return "Tinder laid on the ground, with sticks and timber on it, would catch from the drill."
		"shelter":
			return str(shelter_hint(have)[1])
		"pottery":
			return "Clay from a pond or river bed, coiled into a pot and fired in a pit, would hold water over flames."
		"copper":
			if have.has("panning_dish"):
				return "Swirled over a stream's sand or gravel, the pan would show green grains where copper lies upstream."
			return "A shallow dish carved from dry raw timber would show what a stream's gravel carries."
		"charcoal":
			return "Copper wants more heat than wood gives: a woodpile smothered under earth chars into charcoal."
		"crucible":
			if not _has_any(have, ["potsherd", "grog", "fireclay"]):
				return "A fired pot knocked into sherds and ground to grog, kneaded into clay, makes fireclay."
			return "Fireclay coiled into a small, thick cup and pit-fired would make a crucible to melt copper in."
		"mould":
			return "A hollow pecked into a sandstone slab, or cut in clay and fired, would give molten copper a shape."
		"casting":
			return "Ore in a crucible deep in charcoal glows yellow-white when the copper runs; pour it, holding tongs."
	return ""


## The shelter step in parts (asked for by the M5 work: building is hard to
## find): [sub-id, text] for the next missing piece, poles and withies, then
## wattle walls, then a roof frame, then a covering. Each sub-id is hidden
## with H on its own.
static func shelter_hint(have: Dictionary) -> Array:
	var walls := _has_any(have, WALL_PIECES)
	var frame := _has_any(have, ["rafter", "hewn_beam"])
	var cover := false
	for id in have:
		if GameData.item(str(id)).has("roof_cover"):
			cover = true
	if walls and not frame:
		if have.has("billet") and _has_action(have, "chop"):
			return ["shelter_frame", "Raw timber hewn with an axe makes a beam; a pole makes a rafter, to carry a roof."]
		return ["shelter_frame", "A pole made into a rafter, or raw timber hewn into a beam, would carry a roof."]
	if walls and frame and not cover:
		return ["shelter_cover", "Reeds, rushes or cut grass bound with cordage make thatch bundles to cover the rafters."]
	if walls or frame or cover:
		return ["shelter", "Walls all round and a roof overhead would hold the night's warmth."]
	if int(have.get("withies", 0)) > 0 and int(have.get("pole", 0)) > 0:
		return ["shelter_wattle", "Withies woven between poles make a wattle panel, a wall for a shelter."]
	return ["shelter_poles", "Hazel and willow shoots, cut with a flake or axe, give poles and withies for wattle walls."]


## A hint for what is in the hand, before the ladder: clay and limestone
## rubble place as ground unless laid to craft with Shift+RMB.
static func held_hint(f: Dictionary) -> Array:
	if str(f.get("hand_craft", "")) != "":
		return ["hand_craft", str(f["hand_craft"])]   # two parts in the hands: hold R (HandAssembly)
	if str(f.get("aim", "")) != "voxel":
		return []
	match str(f.get("held", "")):
		"clay":
			return ["lay_clay", "Laid with Shift+RMB instead of placed, clay could become a chimney block."]
		"limestone_rubble":
			return ["lay_limestone", "Laid with Shift+RMB instead of placed, limestone rubble could become a fat lamp."]
	return []


# --- per frame -----------------------------------------------------------------

## Facts for player `pid` from the authority (also a client's replica).
static func facts(authority: GameAuthority, pid: int, target: Dictionary, structure: Dictionary) -> Dictionary:
	var inv := authority.inventory(pid)
	var held = Inventory.held(inv)
	var pos: Vector3 = authority.players.get(pid, {}).get("pos", Vector3.ZERO)
	var fire_ids: Array = []
	for e in Fires.fires_near(authority.entities, pos, FIRE_NEAR_M, Fires.LIT):
		fire_ids.append(int(e["id"]))
	return {"have": carried(inv), "held": "" if held == null else str(held["item"]),
		"aim": str(target.get("kind", "")), "pos": pos, "fire": not fire_ids.is_empty(), "fire_ids": fire_ids, "outcrops": authority.world.outcrops,
		"hour": authority.clock.hour_of_day() if authority.clock != null else 12.0,
		"sheltered": SHELTERED.has(str(structure.get("class", ""))),
		"hand_craft": HandAssembly.hint_text(authority, pid) if Inventory.get_slot(inv, Hands.OFFHAND) != null and held != null else ""}


## {"id", "text"} of the hint to show now, or {} (hints off, all steps done,
## or the next step's hint hidden with H).
func hint(f: Dictionary) -> Dictionary:
	if not on():
		return {}
	var done := done_steps(f)
	for s in reached:
		done[s] = true
	for s in ["fire", "shelter"]:
		if bool(done[s]):
			reached[s] = true
	var held := held_hint(f)
	if not held.is_empty() and not dismissed.has(held[0]):
		return {"id": held[0], "text": held[1]}
	var step := next_step(done)
	var id := step
	if step == "shelter":
		id = str(shelter_hint(f.get("have", {}))[0])
	if step == "" or dismissed.has(id):
		return {}
	return {"id": id, "text": text_for(step, f)}


## H: hide this step's hint for good.
func dismiss(step: String) -> void:
	if step == "":
		return
	dismissed[step] = true
	_save()


## The Options setting (Gameplay → "Next-step hints").
static func on() -> bool:
	return bool(GameSettings.get_value("gameplay", "hints"))


## Turning hints on again in Options shows the hidden ones again.
func show_hidden() -> void:
	dismissed.clear()
	_save()


func _save() -> void:
	if not persist:
		return
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	cf.set_value(SECTION, "dismissed", dismissed.keys())
	cf.save(Units.SETTINGS_PATH)
