class_name ProgressHints
extends RefCounted
## Contextual next-step hints for the early game (decided by Block, M6
## playtest): one short line in the tips box, top right (Block), about the next step
## from nothing to tools, fire and shelter, shown only while the player is
## missing that step. Read-only: it looks at the local player's inventory,
## what they hold and aim at, fires near them and the structure class where
## they stand, and never changes anything, so it needs no request_* and works
## the same for every co-op player (main asks for its own `local_pid`).
## Since Block's 2026-12-19 playtest the early lines say plainly what to do
## and which key does it (they used to be observations), the fire steps say
## "Before dark" from late afternoon, and once a fire is lit the first night
## gets its own lines (night_hint: stay by the fire, load it, sleep by it).
##
## The steps form a ladder. The hint is for the step after the furthest one
## the player has reached, so skipping a step (finding chert before a digging
## stick) never leaves an old hint behind. "fire" and "shelter" are sticky
## once reached this session, and so is "hafted" (a hafted tool, the third
## thing ProgressGoals asks for by night 3, with its cordage, head and haft
## hinted in parts; the night-3 path review, 2026-12-24). H hides the shown hint (kept in
## user://settings.cfg with the other player settings); Esc → Options →
## Gameplay → "Next-step hints" turns them off and on (GameSettings
## "gameplay/hints"; turning them on again shows the hidden ones again).

const SECTION := "hints"
const STEPS := ["sticks", "digging_stick", "hammerstone", "chert", "edge", "tinder", "drill", "fire", "timber", "hafted", "shelter",
	"pottery", "copper", "charcoal", "crucible", "mould", "casting", "tin", "furnace", "bronze", "bronze_tools",
	"iron_ore", "iron_bloom", "iron_tools"]
## The copper age steps after the shelter (asked for by Block, 2026-12-18):
## each is done by carrying anything it or a later step makes.
const FIRED := ["clay_pot", "clay_bowl", "storage_jar", "water_jar", "pot_lid", "clay_lamp", "potsherd", "grog", "fireclay", "unfired_crucible", "fireclay_pot"]
const COPPER_FINDS := ["malachite_grains", "copper_ore", "native_copper", "crushed_ore", "picked_ore",
	"grey_copper_ore", "picked_grey_ore"]
const CAST := ["copper_axe", "copper_knife", "copper_chisel", "copper_hoe", "copper_pick", "copper_adze", "copper_tongs", "copper_cake"]
## The bronze steps after the first casting (the spawn-to-bronze path page,
## 2026-12-24): tin is carried (black sand, washed stone, an ingot or a piece),
## smelted (an ingot or a piece of one), cast into bronze (a stack of bronze
## metal, which `facts` reports) and worked into the smith's tools.
const TIN_FINDS := ["tin_sand", "tin_stone", "tin_cake", "tin_piece"]
const TIN_INGOTS := ["tin_cake", "tin_piece"]
const FURNACE_PARTS := ["furnace_lining", "tuyere", "furnace_shaft"]
const BRONZE_TOOLS := ["bronze_sickle", "bronze_saw", "socketed_axe", "smith_tongs"]
## The iron steps after bronze (asked for by Block, 2026-12-28): iron ore
## (raw or roasted), a bloom pulled from the bloomery, and wrought iron worked
## into a bar, part or tool. Iron bars and tools reuse copper item ids with
## material "wrought_iron", so `facts` checks stack materials (`iron_carried`).
const IRON_ORES := ["bog_iron_ore", "hematite_ore", "limonite_ore", "roasted_bog_iron", "roasted_hematite", "roasted_limonite"]
const ROASTED_IRON_ORES := ["roasted_bog_iron", "roasted_hematite", "roasted_limonite"]
const FIRE_NEAR_M := 8.0
const CHERT_ITEMS := ["chert_nodule", "chert_flake", "chert_core", "stone_hand_axe", "stone_axe_head", "scraper", "stone_knife"]
const DRILLS := ["fire_drill", "bow_drill", "pyrite"]
const SHELTERED := ["shelter", "solid_shelter"]
## Pieces that make a wall of a shelter (the shelter path review, 2026-12-24:
## cob and wall logs were not counted; brush walls carry a light roof since
## 2026-12-28, Block).
const WALL_PIECES := ["brush_wall", "wattle_panel", "bark_panel", "hurdle_door", "plank_door", "plank_shutter",
	"wall_log", "cob", "wattle_daub_block", "log_block", "rough_log_block", "mud_brick_block", "plank_block", "stone_block", "brick_block"]
const EVENING_H := 15.0       # from here the steps to a fire say "Before dark"
const NIGHT_FROM_H := 18.0     # the first-night lines show from dusk ...
const NIGHT_TO_H := 7.0        # ... to after dawn
const LOAD_FIRE_H := 3.0       # game hours of wood left below which "load the fire" shows
const COMPASS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

var dismissed := {}          # step id -> true (hidden with H)
var reached := {}            # sticky steps reached this session ("fire", "shelter")
var persist := true          # tests pass false so the settings file is left alone
var first_tips := FirstTips.new()   # the tips for added content, once each
var _night_seen := {}        # post-shelter night line id -> night number last shown
var _active_night := ""      # post-shelter night line currently showing (keeps it up until resolved or dismissed)


func _init(load_settings := true) -> void:
	persist = load_settings
	if not load_settings:
		return
	var cf := ConfigFile.new()
	if cf.load(Units.SETTINGS_PATH) == OK:
		for id in cf.get_value(SECTION, "dismissed", []):
			dismissed[str(id)] = true
		for id in cf.get_value(SECTION, "met", []):
			first_tips.met[str(id)] = true


# --- facts -------------------------------------------------------------------

## Every stack the player carries (null slots left out): hotbar, back
## container, pack, pouches, the off-hand, the map slot and the belt.
static func carried_stacks(inv: Dictionary) -> Array:
	var sts: Array = []
	for pair in Inventory.stacks(inv):
		if pair[1] != null:
			sts.append(pair[1])
	for st in inv.get("offhand", []) + inv.get("map", []):
		if st != null:
			sts.append(st)
	for st in Belt.hangs(inv):
		if st != null:
			sts.append(st)
	return sts


## Every item id the player carries, with counts: hotbar, back container, pack,
## pouches, the off-hand, the map slot and tools hung on the belt (worn clothes aside).
static func carried(inv: Dictionary) -> Dictionary:
	var out := {}
	for st in carried_stacks(inv):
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


static func _has_all(have: Dictionary, ids: Array) -> bool:
	for id in ids:
		if not have.has(id):
			return false
	return true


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
	# Raw timber comes after the first fire now that two dry sticks make a
	# fire drill (Block, 2026-12-19): it counts once a fire is going, so
	# carrying timber never skips the fire hint.
	d["timber"] = (have.has("billet") or have.has("firewood")) and bool(f.get("fire", false))
	d["drill"] = _has_any(have, DRILLS)
	d["fire"] = bool(f.get("fire", false))
	var hafted := false
	for id in have:
		hafted = hafted or ProgressGoals.is_hafted(str(id))
	d["hafted"] = hafted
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
	d["tin"] = _has_any(have, TIN_FINDS)
	d["furnace"] = _has_any(have, TIN_INGOTS)
	d["bronze_tools"] = _has_any(have, BRONZE_TOOLS)
	d["bronze"] = bool(f.get("bronze", false)) or bool(d["bronze_tools"])
	d["iron_ore"] = _has_any(have, IRON_ORES)
	d["iron_bloom"] = have.has("iron_bloom")
	d["iron_tools"] = bool(f.get("iron", false))
	return d


## The next step: the one after the furthest step done ("" when all are done).
## The hafted tool isn't skipped by the steps before copper: night 3 asks for
## one, so a shelter or a fired pot first still leaves it as the next step
## (the night-3 path review, 2026-12-24).
static func next_step(done: Dictionary) -> String:
	var last := -1
	for i in STEPS.size():
		if bool(done.get(STEPS[i], false)):
			last = i
	if last >= STEPS.find("hafted") and last < STEPS.find("copper") and not bool(done.get("hafted", false)):
		return "hafted"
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
			return "Pick up fallen sticks under the trees (right click): look for dry ones, not rotting or green."
		"digging_stick":
			if held == "stick" and str(f.get("aim", "")) == "voxel":
				return "Lay this stick on the ground (right-click), press E on it and make a digging stick."
			return "Right-click a stick onto the ground, press E on it and make a digging stick by hand."
		"hammerstone":
			# Struck from a hard bank cobble on rock (Block, 2026-12-25), a knapping
			# stone like the chert (the same item, Block, 2026-12-25).
			if have.has("chert_nodule"):
				return "Hold a granite, quartzite or basalt cobble and left click solid rock to strike it into a hammerstone."
			return "Pick up a granite, quartzite or basalt cobble by a stream (right click): it makes a hammerstone."
		"chert":
			var oc := nearest_outcrop(pos, f.get("outcrops", PackedVector2Array(WorldGenerator.OUTCROPS)))
			if oc.distance_to(Vector2(pos.x, pos.z)) <= WorldGenerator.OUTCROP_RADIUS:
				return "Pick up a chert stone (right click) from among the stones of this limestone hill."
			# Some wash down among the bank cobbles too (WorldGenerator.BANK_CHERT).
			# No compass direction (Block, question 750: no directional hints).
			return "Find a chert stone among the stream cobbles, or on a limestone hill."
		"edge":
			return "Right-click a knapping stone onto rock, press E, choose sharp flakes and strike it with the hammerstone."
		"tinder":
			return "Peel bark off a birch with a sharp flake (left click), lay it down and press E to shred it into tinder."
		"drill":
			return "Lay a dry stick down, press E, choose Fire drill (2 dry sticks) and carve it with a flake."
		"fire":
			return "Right-click tinder onto the ground, add 3 or 4 dry sticks, then hold left click on it with the drill."
		"timber":
			if not _has_action(have, "chop"):
				return "Sticks burn out fast. Knap a hand axe and cut timber from a dry dead log: it burns for hours."
			return "Sticks burn out fast. Use your axe to cut timber from a dry dead log: it burns for hours."
		"hafted":
			return str(hafted_hint(have)[1])
		"shelter":
			return str(shelter_hint(have)[1])
		"pottery":
			return "Dig clay at a pond or stream bed. Shift+right-click to lay it down, coil a pot, dry and pit-fire it."
		"copper":
			if have.has("panning_dish"):
				return "Pan stream gravel for green copper grains, then look upstream for the ore. Crush and wash what you mine."
			return "Carve a panning dish from dry timber to find out what is in a stream's gravel."
		"charcoal":
			return "To make charcoal, cover a woodpile with earth, then push a lit torch into it."
		"crucible":
			if not _has_any(have, ["potsherd", "grog", "fireclay"]):
				return "Make a mortar by chipping a hollow into a stone. Grind broken pot sherds in it to get grog for fireclay."
			return "A small, thick cup coiled from fireclay and pit-fired makes a crucible for melting copper."
		"mould":
			return "For a mould to shape copper, chip a hollow in a sandstone slab, or cut one in clay and fire it."
		"casting":
			return "Melt copper over charcoal: carry tongs and right-click the fire with a mould. Then hammer, grind and haft."
		"tin":
			if have.has("tin_sand"):
				return "With two handfuls of black tin sand, swirl your panning dish in water. The tin stone stays behind."
			if bool(f.get("worn_copper", false)):
				return "A copper smith at a camp can make your worn copper tool like new. Ask the people at any camp the way."
			return "Copper alone is soft. To harden it, find tin: pan the streams of a far granite moor for black sand."
		"furnace":
			if _has_all(have, FURNACE_PARTS):
				return "Stack the lining, tuyere and shaft on a fire pit. Add tin stone and charcoal, then work the bellows."
			return "Tin stone needs a shaft furnace. Pit-fire a fireclay lining, tuyere and shaft (guide: Furnaces)."
		"bronze":
			return "For harder bronze, melt 1 part tin with 9 parts copper in a crucible and cast it in your moulds."
		"bronze_tools":
			return "Bronze brings a metal hammer, anvil work, a whetstone, sickle, saw and socketed axe (guide: Bronze working)."
		"iron_ore":
			return "Look for iron ore in shale and slate beds, or for bog iron in fens (guide: Slate and iron ore, Bog iron)."
		"iron_bloom":
			if _has_any(have, ROASTED_IRON_ORES):
				return "Smelt your roasted ore in a clay bloomery with charcoal and bellows to get a bloom (guide: Bloomery)."
			return "Smelt ore with charcoal in a clay bloomery to get a bloom. Roasting it first helps (guide: Bloomery)."
		"iron_tools":
			return "Beat the hot bloom on an anvil beside a forge with a blower to make iron bars and tools (guide: Forge)."
	return ""


## The first hafted tool in parts (the night-3 path review, 2026-12-24):
## [sub-id, text] for the next missing piece. Cordage comes first, since
## nettle stalks ret for a day while the head and haft are made; then the
## stone axe head, the haft, and binding them. Each sub-id is hidden with H
## on its own.
static func hafted_hint(have: Dictionary) -> Array:
	if not have.has("cordage"):
		if have.has("nettle_stalks"):
			return ["hafted_cordage", "Lay nettle stalks on the ground for a day to ret, then press E on them to twist them into cordage."]
		return ["hafted_cordage", "For cordage, press E on nettles and leave the stalks a day. Or use 4 cut grass for weaker cordage."]
	# An unfinished piece in the pack: its first parts are already in it. It
	# may be another tool than the axe, so no part is assumed.
	if have.has(HandAssembly.PIECE):
		return ["hafted_bind", "Hold the unfinished tool, its next part (an axe: cordage) in the off-hand (F): hold R and look over the marks."]
	if not have.has("stone_axe_head"):
		return ["hafted_head", "Lay another knapping stone on rock, press E and knap it into a Notched stone axe head."]
	if not have.has("haft"):
		return ["hafted_haft", "Lay a stick down, press E and use a sharp flake to carve it into an axe haft."]
	# Joined in the hands only (Block, 2026-12-26; HandAssembly): the hint used
	# to say press E, which the game refuses (the early hurdles check, 2026-12-28).
	return ["hafted_bind", "Axe head in your off-hand (F), haft in hand: hold R and look over the marks. Then the same with cordage."]


## The shelter step in parts (asked for by the M5 work: building is hard to
## find): [sub-id, text] for the next missing piece, poles and withies, then
## walls, then a covering, then closing the sides. A narrow hut takes its
## covering straight on a wall or post top, so no rafters are asked for (the
## guide's "Roofs"; the night-3 path review, 2026-12-24). A door is named as a
## later upgrade, since a room with an open doorway already counts as a shelter.
## Each sub-id is hidden with H on its own.
static func shelter_hint(have: Dictionary) -> Array:
	var walls := _has_any(have, WALL_PIECES)
	var cover := false
	for id in have:
		if GameData.item(str(id)).has("roof_cover"):
			cover = true
	# The fastest kind (Block, on a card, 2026-12-28): spade-cut blocks place
	# straight as walls and roof.
	if not walls and (have.has("sod_block") or have.has("dirt_block")):
		return ["shelter_earth", "Right-click sod or dirt blocks to build walls two high, then add a roof. An open doorway is fine."]
	# The cheap kind (Block, question 95103): brush walls and boughs need no
	# weaving, so they get their own line once the player holds either.
	if have.has("brush_wall") or (not walls and have.has("boughs") and have.has("pole_upright")):
		return ["shelter_brush", "Put brush walls on three sides of one block. Then, from outside, right-click boughs onto their tops."]
	if walls and cover:
		return ["shelter", "Wall in the sides under your roof. An open doorway is fine, and you can add a door later for warmth."]
	if walls:
		return ["shelter_cover", "Right-click boughs or thatch (reeds and rushes) onto walls or pole uprights. Narrow huts need no rafters."]
	if int(have.get("withies", 0)) > 0 and int(have.get("pole", 0)) > 0:
		return ["shelter_wattle", "Weave willow rods between poles to make a wattle panel, which works as a shelter wall."]
	return ["shelter_poles", "Quickest shelter: cut sod or dirt blocks with a wooden spade. Brush walls or woven willow rods also work."]


## Steps on the way to the first fire (they say "Before dark" in the evening).
static func before_fire(step: String) -> bool:
	var i := STEPS.find(step)
	return i >= 0 and i <= STEPS.find("fire")


static func is_night(hour: float) -> bool:
	return hour >= NIGHT_FROM_H or hour < NIGHT_TO_H


## The first night (Block, 2026-12-19: guide the player through it): once a
## fire has been lit, at night, [id, text] to stay by the fire, load it with
## wood before sleeping, or sleep beside it; [] otherwise. Once a shelter is
## built, the low/dead fire lines still show, worded for the shelter's fire,
## and `hint` keeps each rare (at most once a night per line, hidden by H).
## f["fire_h"] is the most game hours of wood left in a lit fire near the
## player (facts).
static func night_hint(f: Dictionary, done: Dictionary) -> Array:
	if not bool(done.get("fire", false)) or not is_night(float(f.get("hour", 12.0))):
		return []
	if bool(done.get("shelter", false)):
		if not bool(f.get("fire", false)):
			return ["night_shelter_back", "Your shelter gets cold at night without heat. Light a fire by it, or go back to the one there."]
		if float(f.get("fire_h", 0.0)) < LOAD_FIRE_H:
			if _has_spade(f):
				return ["night_shelter_load", "The fire by your shelter is low, so load it with wood before you sleep, or bank the embers with your spade."]
			return ["night_shelter_load", "The fire by your shelter is low, so load it with wood before you sleep (Shift+right-click adds the stack)."]
		return []
	if not bool(f.get("fire", false)):
		return ["night_back", "Nights are cold away from a fire. Go back to yours, or light a new one, and stay beside it."]
	if float(f.get("fire_h", 0.0)) < LOAD_FIRE_H:
		if _has_spade(f):
			return ["night_load", "Add more wood before you sleep (Shift+right-click adds a whole stack), or bank the embers with your spade."]
		return ["night_load", "Add wood before you sleep: right-click timber or dry sticks on the fire (Shift adds the whole stack)."]
	return ["night_sleep", "The fire will last. Sleep beside it on the ground (Z), or on a bed of leaf litter gathered under oaks (E)."]


## Which night index `f` belongs to (evening 18:00..23:59 and following
## morning 00:00..06:59 share one night id).
static func night_id(f: Dictionary) -> int:
	var day := int(f.get("day", 0))
	return day if float(f.get("hour", 12.0)) >= NIGHT_FROM_H else day - 1


## A spade that can bank a fire's embers is carried.
static func _has_spade(f: Dictionary) -> bool:
	var have: Dictionary = f.get("have", {})
	return int(have.get("wooden_spade", 0)) + int(have.get("iron_shod_spade", 0)) > 0


## A hint for what is in the hand, before the ladder: clay and limestone
## rubble place as ground unless laid to craft with Shift+RMB.
static func held_hint(f: Dictionary) -> Array:
	if str(f.get("hand_craft", "")) != "":
		return ["hand_craft", str(f["hand_craft"])]   # two parts in the hands: hold R (HandAssembly)
	if str(f.get("aim", "")) != "voxel":
		return []
	match str(f.get("held", "")):
		"clay":
			# The pot first: this line hides the ladder's pottery step while clay
			# is held (the held-item review, 2026-12-24).
			return ["lay_clay", "Shift+right-click to lay clay down, then press E on it to coil a pot. Later it makes chimney blocks too."]
		"limestone_rubble":
			return ["lay_limestone", "Shift+right-click lays limestone rubble down to craft with: it can be made into a fat lamp."]
	return []


## A first map (asked for by Block, 2026-12-22: maps useful early): once the
## first fire is lit, a player who carries birch bark and a sharp edge but no
## map is told a bark map can be made, and what the map slot does with it.
static func map_hint(f: Dictionary, done: Dictionary) -> Array:
	if not bool(done.get("fire", false)):
		return []
	var have: Dictionary = f.get("have", {})
	for id in have:
		if Maps.is_map(str(id)):
			return []
	if int(have.get("birch_bark", 0)) <= 0 or not _has_action(have, "carve"):
		return []
	return ["map_first", "You can make a map: lay birch bark (Shift+right-click) and scratch it with a sharp edge. In your map slot it records where you walk."]


## Pelts and hides (the pelt-to-clothes review, 2026-12-24: no hint ever
## pointed at hide work): once the first fire is lit, a player carrying a
## pelt or hide is told its next step, the freshest one carried first since a
## fresh pelt rots in days: scrape it (`pelt_scrape`), dry or brain-tan it
## (`pelt_tan`), smoke it (`pelt_smoke`). A hide item is one that rots into
## rotten hide; its stage is read from the item (`smokes_into`: tanned,
## `dries_into`: scraped or dehaired, neither: fresh). H hides each.
static func pelt_hint(f: Dictionary, done: Dictionary) -> Array:
	if not bool(done.get("fire", false)):
		return []
	var have: Dictionary = f.get("have", {})
	var fresh := false
	var scraped := false
	var tanned := false
	for id in have:
		var it := GameData.item(str(id))
		if str(it.get("spoil", {}).get("rots_into", "")) != "rotten_hide":
			continue
		if it.has("smokes_into"):
			tanned = true
		elif it.has("dries_into"):
			scraped = true
		else:
			fresh = true
	if fresh:
		if not _has_action(have, "scrape"):
			return ["pelt_scrape", "A fresh pelt rots in a few days, so knap a stone scraper from chert. Then right-click the pelt down, press E and scrape it."]
		return ["pelt_scrape", "A fresh pelt rots in a few days. Right-click it onto the ground, press E and scrape the flesh off with your scraper."]
	if scraped:
		return ["pelt_tan", "Dry a scraped pelt on a rack to get rawhide. Or lay it down, press E to brain-tan it, then smoke it into fur. For leather, dehair a hide first."]
	if tanned:
		return ["pelt_smoke", "Hang the brain-tanned pelt on a drying rack next to a burning fire. The smoke turns it into soft fur or leather."]
	return []


## Raw fish (the fish-to-stores review, 2026-12-24: raw fish keeps under a day
## and nothing after the catch said to dry it): once the first fire is lit, a
## player carrying raw fish is told a drying rack dries it and smoke beside a
## fire keeps it longer. H hides it.
static func fish_hint(f: Dictionary, done: Dictionary) -> Array:
	if not bool(done.get("fire", false)):
		return []
	if int(f.get("have", {}).get("fish_raw", 0)) <= 0:
		return []
	return ["fish_keep", "Raw fish spoils within a day. Hang it on a drying rack to dry it, or put the rack by a fire to smoke it."]


## Warm clothes (Block, question 4531): once a shelter is built, the first
## time the air the player feels is colder than they need ("cold", the HUD's
## Losing heat badge) while they wear nothing warmer than the clothes a game
## starts in ("dressed" false), the tips box says hides make warm clothes. The
## instance keeps it showing after they warm up (`reached` "cold") until warm
## clothes are worn or H hides it.
static func cold_hint(f: Dictionary, done: Dictionary) -> Array:
	if not bool(done.get("shelter", false)) or bool(f.get("dressed", false)):
		return []
	if not bool(f.get("cold", false)) and not bool(done.get("cold", false)):
		return []
	return ["cold_clothes", "Your starting clothes are thin. Scrape, brain-tan and smoke hides to make warm fur and leather (field guide: Clothing)."]


## True when a worn piece gives warmth and isn't one of the clothes a game
## starts in (`starting` in its item data): fur, leather, cloth.
static func dressed_warm(inv: Dictionary) -> bool:
	for st in inv.get("worn", []):
		if st == null:
			continue
		var d := GameData.item(str(st["item"]))
		if not d.has("starting") and float(d.get("clothing", {}).get("comfort_c", 0.0)) > 0.0:
			return true
	return false


## True when the player carries anything of bronze: a casting, a bar, a tool
## whose metal part is bronze (the copper items cast from a bronze melt).
static func bronze_carried(inv: Dictionary) -> bool:
	for st in carried_stacks(inv):
		if ItemDefs.stone_of(st) == "bronze":
			return true
	return false


## True when the player carries a copper tool worn past half that a copper
## smith would take in (Smithies; Block, 2026-12-28).
static func worn_copper(inv: Dictionary) -> bool:
	for st in carried_stacks(inv):
		if Smithies.casts().has(str(st["item"])) and absf(Durability.fraction(st) - 0.25) <= 0.25 and not Smithies.mended_piece(st).is_empty():
			return true
	return false


## True when the player carries worked wrought iron: an iron bar, sheet, wire,
## nail, head, tool, tongs, anvil or fan (any wrought_iron stack except a raw
## bloom). Checks the stack's material via Bloomery.is_iron so copper or bronze
## items that share the same id never count as iron.
static func iron_carried(inv: Dictionary) -> bool:
	for st in carried_stacks(inv):
		if Bloomery.is_iron(st) and str(st.get("item", "")) != "iron_bloom":
			return true
	return false


# --- per frame -----------------------------------------------------------------

## Facts for player `pid` from the authority (also a client's replica).
## "cold" (the HUD's Losing heat badge) is added by main, which works it
## out a few times a second with the meters rather than every frame.
static func facts(authority: GameAuthority, pid: int, target: Dictionary, structure: Dictionary) -> Dictionary:
	var inv := authority.inventory(pid)
	var held = Inventory.held(inv)
	var aim_entity := ""   # what is looked at, for the first-time tips
	var aim_blocks: Array = []
	if str(target.get("kind", "")) == "entity" and authority.entities != null:
		aim_entity = str(authority.entities.get_entity(int(target.get("id", -1))).get("type", ""))
	elif str(target.get("kind", "")) == "voxel" and target.has("micro"):
		var mc: Vector3i = target["micro"]
		var bm := authority.world.get_block(mc.x >> 1, mc.y >> 1, mc.z >> 1)
		if bm != VoxelDefs.SUBDIV:
			aim_blocks.append(BlockRegistry.type_name(bm))
		if target.has("material"):
			aim_blocks.append(BlockRegistry.type_name(int(target["material"])))
	var wc: Vector3i = target.get("micro", Vector3i.ZERO)
	var channel := str(target.get("kind", "")) == "water" and ChannelHints.is_dug(authority.world, wc.x >> 1, wc.y >> 1, wc.z >> 1)
	var pos: Vector3 = authority.players.get(pid, {}).get("pos", Vector3.ZERO)
	var fire_ids: Array = []
	var fire_h := 0.0   # the most wood left in a lit fire near (night_hint)
	for e in Fires.fires_near(authority.entities, pos, FIRE_NEAR_M, Fires.LIT):
		fire_ids.append(int(e["id"]))
		fire_h = maxf(fire_h, Fires.hours_left(e))
	return {"have": carried(inv), "bronze": bronze_carried(inv), "iron": iron_carried(inv), "worn_copper": worn_copper(inv), "held": "" if held == null else str(held["item"]),
		"aim": str(target.get("kind", "")), "pos": pos, "fire": not fire_ids.is_empty(), "fire_ids": fire_ids, "fire_h": fire_h, "outcrops": authority.world.outcrops,
		"hour": authority.clock.hour_of_day() if authority.clock != null else 12.0,
		"day": floori(authority.clock.hours / 24.0) if authority.clock != null else 0,
		"sheltered": SHELTERED.has(str(structure.get("class", ""))), "solid": str(structure.get("class", "")) == "solid_shelter",
		"timber_house": bool((structure.get("timber", {}) as Dictionary).get("done", false)),
		"dressed": dressed_warm(inv),
		"aim_entity": aim_entity, "aim_blocks": aim_blocks, "channel": channel,
		"hand_craft": HandAssembly.hint_text(authority, pid) if HandAssembly.is_piece(Inventory.get_slot(inv, Hands.OFFHAND)) or (held != null and (Inventory.get_slot(inv, Hands.OFFHAND) != null or HandAssembly.is_piece(held))) else ""}


## {"id", "text"} of the hint to show now, or {} (hints off, all steps done,
## or the next step's hint hidden with H).
func hint(f: Dictionary) -> Dictionary:
	if not on():
		return {}
	var done := done_steps(f)
	for s in reached:
		done[s] = true
	for s in ["fire", "timber", "hafted", "shelter"]:
		if bool(done[s]):
			reached[s] = true
	var held := held_hint(f)
	if not held.is_empty() and not dismissed.has(held[0]):
		return {"id": held[0], "text": held[1]}
	var night := night_hint(f, done)
	if not night.is_empty():
		var nid := str(night[0])
		if nid.begins_with("night_shelter_"):
			var nidx := night_id(f)
			if not dismissed.has(nid) and (_active_night == nid or int(_night_seen.get(nid, -999)) != nidx):
				_active_night = nid
				_night_seen[nid] = nidx
				return {"id": nid, "text": night[1]}
			if _active_night == nid:
				_active_night = ""
		else:
			_active_night = ""
			if not dismissed.has(nid):
				return {"id": nid, "text": night[1]}
	else:
		_active_night = ""
	var step := next_step(done)
	var cold := cold_hint(f, done)
	if not cold.is_empty():
		reached["cold"] = true
		if not dismissed.has(cold[0]):
			return {"id": cold[0], "text": cold[1]}
	var pelt := pelt_hint(f, done)
	if not pelt.is_empty() and not dismissed.has(pelt[0]) and not before_fire(step):
		return {"id": pelt[0], "text": pelt[1]}
	var fish := fish_hint(f, done)
	if not fish.is_empty() and not dismissed.has(fish[0]) and not before_fire(step):
		return {"id": fish[0], "text": fish[1]}
	var first_map := map_hint(f, done)
	if not first_map.is_empty() and not dismissed.has(first_map[0]) and not before_fire(step):
		return {"id": first_map[0], "text": first_map[1]}
	# The first time something added is met, its own tip comes before the ladder.
	if not before_fire(step) and not bool(f.get("asleep", false)):
		var first := first_tips.next(f, dismissed, GameData.tips())
		if first.get("saved", false):
			_save()
		if first.has("text"):
			return {"id": first["id"], "text": first["text"]}
	var id := step
	if step == "shelter":
		id = str(shelter_hint(f.get("have", {}))[0])
	elif step == "hafted":
		id = str(hafted_hint(f.get("have", {}))[0])
	# The steps up to the first fire are the start steps' job now (Block,
	# 2026-12-26: "couldn't we remove the original tips?"): the ladder starts
	# at what comes after the fire.
	# While the shelter start step shows it says how to build one, so only the
	# shelter line waits for it (StartTips.hint_beside).
	if step == "" or before_fire(step) or dismissed.has(id) or (step == "shelter" and bool(f.get("shelter_step", false))):
		return {}
	return {"id": id, "text": text_for(step, f)}


## A save was loaded: what was reached in the world before it isn't here yet.
## What the player hid with H stays hidden.
func forget() -> void:
	reached.clear()
	_night_seen.clear()
	_active_night = ""


## H: hide this step's hint for good.
func dismiss(step: String) -> void:
	if step == "":
		return
	dismissed[step] = true
	if step.begins_with(FirstTips.PREFIX):
		first_tips.dismissed(step)
	_save()


## The Options setting (Gameplay → "Next-step hints").
static func on() -> bool:
	return bool(GameSettings.get_value("gameplay", "hints"))


## Turning hints on again in Options shows the hidden ones again.
func show_hidden() -> void:
	dismissed.clear()
	first_tips.forget()
	_save()


func _save() -> void:
	if not persist:
		return
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	cf.set_value(SECTION, "dismissed", dismissed.keys())
	cf.set_value(SECTION, "met", first_tips.met.keys())
	cf.save(Units.SETTINGS_PATH)
