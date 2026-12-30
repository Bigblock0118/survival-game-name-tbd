class_name GameData
extends RefCounted
## Loads and validates data/materials.json, data/items.json, data/plants.json,
## data/recipes.json and data/survival.json once, on first
## use. Everything that describes materials, conditions, part roles, items,
## tools, quality constants and carrying rules comes from these files, so
## tuning needs no code changes. Problems are collected in `errors` (shown on
## the HUD and failed by the smoke test) instead of crashing.
## Main thread only.
##
## The loaded tables live in one Dictionary stored as Engine metadata and are
## read through functions. (Measured in M1: static vars of a class_name script
## can be re-initialised when another script first reads them, losing data
## loaded earlier.)

const MATERIALS_PATH := "res://data/materials.json"
const ITEMS_PATH := "res://data/items.json"
const RECIPES_PATH := "res://data/recipes.json"
const GUIDE_PATH := "res://data/guide.json"
## The field guide's chapters in reading order and a line for each page (Block, 2026-12-25).
const GUIDE_LAYOUT_PATH := "res://data/guide_layout.json"
## The first-time tips (FirstTips), with data/tips/*.json.
const TIPS_PATH := "res://data/tips.json"
## Generated sections the field guide text may insert with {auto:NAME}.
const GUIDE_AUTOS := ["stages", "tools_by_stage", "tiers", "quality", "curing", "surfaces", "mistakes", "fracture", "carry",
	"flaws", "salvage", "repair", "skill", "materials",
	"climate", "seasons", "comfort", "body_stages", "wetness", "water", "energy", "diet", "foods", "rest", "respawn",
	"fuel", "tinder", "fire_heat", "fire_temps", "kindling", "splitting", "woodpile", "ash", "boiling", "hot_stones", "hardening",
	"wild_plants", "animals", "traps", "shelter_classes", "lights", "map_tiers"]
const SURVIVAL_PATH := "res://data/survival.json"
const FIRE_PATH := "res://data/fire.json"
const PLANTS_PATH := "res://data/plants.json"
const ANIMALS_PATH := "res://data/animals.json"
const FORMS_PATH := "res://data/tool_forms.json"
const MAPS_PATH := "res://data/maps.json"
const SOIL_PATH := "res://data/soil.json"
const CAVES_PATH := "res://data/caves.json"
const SOUND_PATH := "res://data/sound.json"
const LIGHTING_PATH := "res://data/lighting.json"
const DISCOVERY_PATH := "res://data/discovery.json"
const CLIMATE_PATH := "res://data/climate.json"
const MOTIONS_PATH := "res://data/motions.json"
## Block's motion pack baked onto the game's rigs (tools/animation/bake_motion_pack.gd);
## its motions replace motions.json's of the same name.
const MOTION_PACK_PATH := "res://data/motion_pack.json"
const HAND_MOVES_PATH := "res://data/hand_moves.json"
const PLAYER_SHEET_PATH := "res://data/player_sheet.json"
const METAL_PATH := "res://data/metal.json"
const SMITHING_PATH := "res://data/smithing.json"   # forging by hand (Smithing; Block, 2026-12-28)
const FIRE_STAGES := ["tinder", "kindling", "fuel", "embers"]
const CATEGORIES := ["bulk", "block", "tool", "container", "food", "material", "part", "waste", "clothing", "ammo"]
## Block's wear slots (M4.1 hide work). "back" is the worn container.
const WEAR_SLOTS := ["hat", "face", "shirt", "jacket", "belt", "pants", "gloves", "shoes", "neck", "back"]
const FOOD_KEYS := ["kcal", "protein", "fat", "carbs", "greens", "water", "bulk"]
const SURVIVAL_SECTIONS := ["equipment", "climate", "body", "wetness", "hydration", "nutrition", "fatigue", "activity", "respawn", "health", "spoilage", "water", "shelter"]
const TOOL_ACTIONS := ["loosen", "break", "scoop", "cut", "chop", "knap", "carve", "reap", "strip", "ignite", "split", "kindle", "ash", "tongs", "strike", "throw", "butcher", "drive", "scrape", "brush", "stitch", "flake", "groove", "shoot", "till", "hew", "crush", "hammer", "forge", "saw"]
const CRAFT_TOOLS := ["", "knap", "carve", "chop", "drive", "scrape", "brush", "stitch", "flake", "groove", "hew", "crush", "hammer", "forge", "saw"]
const RECIPE_KINDS := ["pattern", "steps", "repair", "weave", "coil"]

const META := "survival_game_data"


static func _db() -> Dictionary:
	if not Engine.has_meta(META):
		reload_data()
	return Engine.get_meta(META)


static func ensure_loaded() -> void:
	_db()


## (Re)load the data files and the mods (`Mods`). Returns true when there
## were no errors. Not named reload(): that is a built-in Script method (see
## CLAUDE.md).
## A mod that breaks the game's checks is left out whole (Block, 2026-12-24;
## docs/design/mods.md): when the data with mods has errors the game's own
## data doesn't, the mods are tried one at a time in name order, and each one
## that adds errors is left out with them as its reasons. With no mods (or no
## errors) the data is loaded once.
static func reload_data() -> bool:
	var mods := Mods.found()
	var skipped := {}
	var errors := _load(mods, skipped)
	var used: Array[String] = []
	for m in mods:
		if not skipped.has(m):
			used.append(m)
	if not used.is_empty() and not errors.is_empty():
		var plain := _load([] as Array[String], {})
		var kept: Array[String] = []
		for m in used:
			var trial: Array[String] = kept.duplicate()
			trial.append(m)
			var added := _added(_load(trial, {}), plain)
			if added.is_empty():
				kept.append(m)
			else:
				skipped[m] = added.slice(0, Mods.MAX_REASONS)
		errors = _load(kept, {})
		used = kept
	Mods.note(used, skipped)
	for e in errors:
		push_warning("GameData: " + e)
	for line in Mods.problems():
		push_warning("GameData: " + line)
	return errors.is_empty()


## The errors in `now` that `before` doesn't have.
static func _added(now: Array[String], before: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for e in now:
		if not before.has(e):
			out.append(e)
	return out


## Read and check the data with `mods` merged in (a mod whose files don't
## merge goes into `skipped`), and keep it as the game's data. Returns the
## errors.
static func _load(mods: Array[String], skipped: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var m := _read(MATERIALS_PATH, errors)
	var it := _read(ITEMS_PATH, errors)
	DataParts.merge_items(it, errors)   # data/items/*.json (Block, 2026-12-24)
	var rc := _read(RECIPES_PATH, errors)
	DataParts.merge_recipes(rc, errors)   # data/recipes/*.json (Block, 2026-12-28)
	DataParts.order_recipes(rc, errors)
	var gd := _read(GUIDE_PATH, errors)
	DataParts.merge_guide(gd, errors)   # data/guide/*.json
	Mods.merge_data(it, rc, gd, mods, skipped)   # mods: items, recipes, guide pages (Block, 2026-12-24)
	IngredientGroups.expand(rc, _read(IngredientGroups.PATH, errors).get("groups", {}), errors)   # "any_of" steps
	var gl := _read(GUIDE_LAYOUT_PATH, errors)
	var tp := _read(TIPS_PATH, errors)
	DataParts.merge_tips(tp, errors)   # data/tips/*.json
	var sv := _read(SURVIVAL_PATH, errors)
	var fr := _read(FIRE_PATH, errors)
	var pl := _read(PLANTS_PATH, errors)
	var an := _read(ANIMALS_PATH, errors)
	var tf := _read(FORMS_PATH, errors)
	var mp := _read(MAPS_PATH, errors)
	var so := _read(SOIL_PATH, errors)
	var sd := _read(SOUND_PATH, errors)
	var lt := _read(LIGHTING_PATH, errors)
	var dc := _read(DISCOVERY_PATH, errors)
	var cl := _read(CLIMATE_PATH, errors)
	var mo := _read(MOTIONS_PATH, errors)
	var mpack := _read(MOTION_PACK_PATH, errors)
	var mo_m: Dictionary = mo.get("motions", {})
	for k in (mpack.get("motions", {}) as Dictionary):
		mo_m[k] = mpack["motions"][k]
	var mt := _read(METAL_PATH, errors)
	var sg := _read(SMITHING_PATH, errors)
	var cv := _read(CAVES_PATH, errors)
	var hm := _read(HAND_MOVES_PATH, errors)
	var psh := _read(PLAYER_SHEET_PATH, errors)
	HandMoves.merge_parts(hm, errors)
	var db := {
		"traits": m.get("traits", {}), "materials": m.get("materials", {}),
		"conditions": m.get("conditions", {}), "roles": m.get("roles", {}),
		"items": it.get("items", {}), "stages": it.get("stages", {}), "quality": it.get("quality", {}),
		"carry": it.get("carry", {}), "inventory": it.get("inventory", {}), "durability": it.get("durability", {}),
		"bare_hands": it.get("bare_hands", {}), "test_kit": it.get("test_kit", {}),
		"curing": m.get("curing", {}), "beams": m.get("beams", {}),
		"recipes": rc.get("recipes", {}), "blanks": rc.get("blanks", {}), "surfaces": rc.get("surfaces", {}),
		"craft": rc.get("settings", {}), "flaws": rc.get("flaws", {}), "salvage": rc.get("salvage", {}),
		"skill": rc.get("skill", {}), "choices": rc.get("choices", {}),
		"guide": gd.get("chapters", []), "sources": gd.get("sources", {}), "search_words": gd.get("search_words", {}),
		"guide_layout": gl,
		"tips": tp.get("tips", {}), "no_tip": tp.get("no_tip", {}),
		"survival": sv,
		"fire": fr,
		"plants": pl,
		"animals": an,
		"forms": tf,
		"maps": mp,
		"soil": so,
		"sound": sd,
		"lighting": lt,
		"discovery": dc,
		"climate": cl,
		"motions": mo,
		"metal": mt,
		"smithing": sg,
		"caves": cv,
		"hand_moves": hm,
		"player_sheet": psh,
		"errors": errors,
	}
	Engine.set_meta(META, db)
	_validate(db, errors)
	_validate_blocks(db, errors)
	_validate_soil(db, errors)
	_validate_caves(db, errors)
	GreatCavern.validate(db.get("caves", {}), errors)
	_validate_sound(db, errors)
	HandMoves.validate(db["hand_moves"], db["recipes"], errors)
	AnimalSounds.validate(db["sound"], db["animals"], errors)
	MusicPlayer.validate(db["sound"], errors)
	Footsteps.validate(db["sound"], errors)
	Settlements.validate(errors)   # data/trade.json (settlements, first test version)
	Fighters.validate(errors)   # data/fighting.json (fighting people and bandits, Kyle, 2026-12-28)
	DataRefs.new().validate(db, errors, Settlements.data())
	Guard.validate(db, errors)   # shields and armour (Kyle, 2026-12-28)
	Pvp.validate(db["survival"], errors)   # PvP numbers (Kyle, 2026-12-28)
	Jimbo.validate(db["survival"], errors)   # the Jimbo debuff's numbers (Block, 2026-12-23)
	Classes.validate(errors)   # the classes on the character creator (Block, 2026-12-23)
	errors.append_array(FallDamage.validate((db["survival"] as Dictionary).get("falls", {})))   # falls and sprains (question 3290)
	errors.append_array(Frostbite.validate((db["survival"] as Dictionary).get("frostbite", {})))   # numb hands and feet (Kyle, 2026-12-28)
	errors.append_array(Blizzards.validate((db["climate"] as Dictionary).get("blizzard", {})))
	errors.append_array(ThinIce.validate((db["climate"] as Dictionary).get("winter", {})))
	errors.append_array(SeaDangers.validate((db["survival"] as Dictionary).get("sea_stings", {})))   # sea animals that hurt you (Kyle)
	errors.append_array(AnimalFalls.validate((db["animals"] as Dictionary).get("falls", {}), (db["animals"] as Dictionary).get("species", {})))   # animals falling (question 3293)
	errors.append_array(Weirs.validate(((db["animals"] as Dictionary).get("weirs", {}) as Dictionary).get("upkeep", {}), db["materials"]))   # stake woods that keep in water (question 3434)
	_validate_lighting(db, errors)
	_validate_discovery(db, errors)
	_validate_metal(db, errors)
	SectionChecks.validate(db, GroundSpots.config(), errors)
	Smithing.validate(sg, db["recipes"], db["items"], errors)
	_validate_climate(db, errors)
	TipData.validate(db, errors)
	ActionMotions.validate(mo, errors)
	Emotes.validate(mo, errors)
	return errors


## Seasons and weather (data/climate.json: Calendar, Climate, Weather).
static func climate(section: String) -> Dictionary:
	return _db()["climate"].get(section, {})


## Player action motions (data/motions.json, ActionMotions).
static func motions() -> Dictionary:
	return _db()["motions"]


## Where the player's parts lie on their painted sheet (PlayerMesh).
static func player_sheet() -> Dictionary:
	return _db()["player_sheet"]


## Crafts worked by hand moves (data/hand_moves.json, HandMoves).
static func hand_moves() -> Dictionary:
	return _db()["hand_moves"]


## Ambient sound tuning (data/sound.json, Ambience).
static func sound() -> Dictionary:
	return _db()["sound"]


## World lighting (data/lighting.json, SkyLight, WorldLighting).
static func lighting() -> Dictionary:
	return _db()["lighting"]


## Progression aids (data/discovery.json): inspect thoughts and the like.
static func discovery() -> Dictionary:
	return _db()["discovery"]


static func errors() -> Array[String]:
	return _db()["errors"]


static func items() -> Dictionary:
	return _db()["items"]


static func materials() -> Dictionary:
	return _db()["materials"]


static func conditions_of(category: String) -> Dictionary:
	return _db()["conditions"].get(category, {})


static func roles() -> Dictionary:
	return _db()["roles"]


static func quality_cfg() -> Dictionary:
	return _db()["quality"]


static func carry_cfg() -> Dictionary:
	return _db()["carry"]


static func durability_cfg() -> Dictionary:
	return _db()["durability"]


static func inventory_cfg() -> Dictionary:
	return _db()["inventory"]


static func bare_hands() -> Dictionary:
	return _db()["bare_hands"]


static func test_kit() -> Dictionary:
	return _db()["test_kit"]


static func recipes() -> Dictionary:
	return _db()["recipes"]


static func recipe(id: String) -> Dictionary:
	return _db()["recipes"].get(id, {})


static func blank(id: String) -> Dictionary:
	return _db()["blanks"].get(id, {})


static func surfaces() -> Dictionary:
	return _db()["surfaces"]


static func craft_cfg() -> Dictionary:
	return _db()["craft"]


## How recipe lists are ordered and grouped (data/recipes.json "choices";
## CraftChoices).
static func craft_choices() -> Dictionary:
	return _db()["choices"]


## [fewest, most] visible flaws for stock of this material category and
## condition ([0, 0] when none are defined).
static func flaw_range(category: String, condition: String) -> Array:
	return (_db()["flaws"] as Dictionary).get(category, {}).get(condition, [0, 0])


## What a ruined pattern piece made from this item leaves ({} = nothing).
static func salvage(item_id: String) -> Dictionary:
	return (_db()["salvage"] as Dictionary).get(item_id, {})


static func skill_cfg() -> Dictionary:
	return _db()["skill"]


## Beam and rafter span settings (data/materials.json "beams").
static func beam_cfg() -> Dictionary:
	return _db()["beams"]


## One section of data/survival.json ("body", "hydration", ...).
static func survival_cfg(section: String) -> Dictionary:
	return _db()["survival"].get(section, {})


## data/fire.json (M4).
static func fire_cfg() -> Dictionary:
	return _db()["fire"]


## A section of data/plants.json, such as "species" or "tall_grass".
static func plants_cfg(section: String) -> Dictionary:
	return _db()["plants"].get(section, {})


## A section of data/animals.json, such as "species", "carcass" or "spawn".
static func animals_cfg(section: String) -> Dictionary:
	return _db()["animals"].get(section, {})


## A section of data/maps.json: "settings", "tiers", "marks" or "player_colors".
static func maps_cfg(section: String) -> Variant:
	return _db()["maps"].get(section, {})


## A section of data/metal.json (copper working: "placer", "panning",
## "crushed", "sluice", "fire_setting", "cave_in"), or {}.
static func metal_cfg(section: String) -> Dictionary:
	return _db().get("metal", {}).get(section, {})


## Forging by hand: moves, heats, stocks and goal shapes (data/smithing.json, Smithing).
static func smithing() -> Dictionary:
	return _db().get("smithing", {})


## Copper working numbers (data/metal.json) and the charcoal clamp
## (data/fire.json "charcoal_clamp") point at real items and materials.
static func _validate_metal(db: Dictionary, errors: Array[String]) -> void:
	var mt: Dictionary = db.get("metal", {})
	var items: Dictionary = db.get("items", {})
	for sec in ["placer", "panning", "crushed", "sluice", "fire_setting", "cave_in"]:
		if not mt.has(sec):
			errors.append("metal.json: no %s section" % sec)
	for f in mt.get("sluice", {}).get("feed", []):
		if not items.has(f):
			errors.append("metal.json sluice feed %s: not an item" % f)
	if not items.has(str(mt.get("tin_trough", {}).get("board", ""))):
		errors.append("metal.json tin_trough board: not an item")
	if not items.has(str(mt.get("crushed", {}).get("item", ""))):
		errors.append("metal.json crushed item: not an item")
	var tin: Dictionary = mt.get("shaft_furnace", {}).get("tin", {})
	for f in tin.get("charge", {}):
		if not items.has(f) or float(tin["charge"][f]) <= 0.0:
			errors.append("metal.json shaft_furnace tin charge %s: not an item, or no tin" % f)
	if not tin.is_empty() and not items.has(str(tin.get("cake", ""))):
		errors.append("metal.json shaft_furnace tin cake: not an item")
	for f in mt.get("smelting", {}).get("refuse", {}):
		if not items.has(f):
			errors.append("metal.json smelting refuse %s: not an item" % f)
	var alloy: Dictionary = mt.get("smelting", {}).get("alloy", {})
	for f in alloy.get("charge", {}):
		if not items.has(f) or float(alloy["charge"][f]) <= 0.0:
			errors.append("metal.json smelting alloy charge %s: not an item, or no tin" % f)
	if not alloy.is_empty() and str((db.get("materials", {}) as Dictionary).get(str(alloy.get("metal", "")), {}).get("category", "")) != "metal":
		errors.append("metal.json smelting alloy metal %s: not a metal material" % str(alloy.get("metal", "")))
	var ars: Dictionary = mt.get("smelting", {}).get("arsenic", {})
	for f in ars.get("charge", {}):
		if not items.has(f) or float(ars["charge"][f]) <= 0.0 or not (mt.get("smelting", {}).get("charge", {}) as Dictionary).has(f):
			errors.append("metal.json smelting arsenic charge %s: not an item with copper and arsenic" % f)
	if not ars.is_empty() and str((db.get("materials", {}) as Dictionary).get(str(ars.get("metal", "")), {}).get("category", "")) != "metal":
		errors.append("metal.json smelting arsenic metal %s: not a metal material" % str(ars.get("metal", "")))
	for pt in ars.get("q_by_arsenic", []):
		if not (pt is Array) or (pt as Array).size() != 2:
			errors.append("metal.json smelting arsenic q_by_arsenic: each point is [share, mult]")
	for pt in alloy.get("q_by_tin", []):
		if not (pt is Array) or (pt as Array).size() != 2:
			errors.append("metal.json smelting alloy q_by_tin: each point is [share, mult]")
	for rock in mt.get("cave_in", {}).get("span_m", {}):
		if BlockRegistry.id(str(rock)) < 0:
			errors.append("metal.json cave_in span_m %s: not a block" % rock)
	for b in mt.get("panning", {}).get("beds", []):
		if BlockRegistry.id(str(b)) < 0:
			errors.append("metal.json panning bed %s: not a block" % b)
	var last := 2.0
	for r in mt.get("panning", {}).get("readings", []):
		if float(r.get("min", -1.0)) >= last or str(r.get("text", "")) == "":
			errors.append("metal.json panning readings: need text, from the richest down")
		last = float(r.get("min", -1.0))
	var cl: Dictionary = db.get("fire", {}).get("charcoal_clamp", {})
	for f in cl.get("cover_items", {}):
		if not items.has(f) or int(cl["cover_items"][f]) < 1:
			errors.append("fire.json charcoal_clamp cover item %s: not an item, or no loads" % f)
	for sp in cl.get("species", {}):
		if db.get("materials", {}).get(sp, {}).get("category", "") != "wood":
			errors.append("fire.json charcoal_clamp species %s: not a wood" % sp)
	for c in cl.get("conditions", {}):
		if not (db.get("conditions", {}).get("wood", {}) as Dictionary).has(c):
			errors.append("fire.json charcoal_clamp condition %s: not a wood condition" % c)


## Cave settings (data/caves.json; world generation phase 3, Caves).
static func caves_cfg() -> Dictionary:
	return _db()["caves"]


## Soil traits settings (data/soil.json; Block, Q54).
static func soil_cfg() -> Dictionary:
	return _db()["soil"]


## Wild plant species (data/plants.json "species"), keyed by species id.
static func plant(species: String) -> Dictionary:
	return plants_cfg("species").get(species, {})


## Curing rule for a material category ({} = none).
static func curing(category: String) -> Dictionary:
	return _db()["curing"].get(category, {})


## Field guide chapters (written entries) from data/guide.json.
static func guide_chapters() -> Array:
	return _db()["guide"]


## The field guide's layout (data/guide_layout.json): "chapters" in reading
## order, each {"id", "title", "about", "takes", "pages"}, and "about": a line
## per written page.
static func guide_layout() -> Dictionary:
	return _db()["guide_layout"]


## Other words the field guide's search also tries for a word players type
## ("firestarter" -> ["fire drill"]; question 3000), from data/guide.json.
static func guide_search_words() -> Dictionary:
	return _db()["search_words"]


## The first-time tips by id (FirstTips), and the guide pages that need none.
static func tips() -> Dictionary:
	return _db()["tips"]


static func no_tip() -> Dictionary:
	return _db()["no_tip"]


## How to get an item that no recipe makes ("" = none written).
static func source(item_id: String) -> String:
	return _db()["sources"].get(item_id, "")


## Recipe ids that make this item, in file order (repairs don't count).
## From a table built once (`DataLookups`); the caller gets its own copy.
static func recipes_making(item_id: String) -> Array[String]:
	return DataLookups.making(item_id).duplicate()


## Recipe ids that start from this item, in file order (a copy, as above).
static func recipes_for_input(item_id: String) -> Array[String]:
	return DataLookups.for_input(item_id).duplicate()


static func _read(path: String, errors: Array[String]) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % path)
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s line %d: %s" % [path.get_file(), json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: top level must be an object" % path.get_file())
		return {}
	return json.data


static func _validate(db: Dictionary, errors: Array[String]) -> void:
	var traits: Dictionary = db["traits"]
	var materials: Dictionary = db["materials"]
	var conditions: Dictionary = db["conditions"]
	var roles: Dictionary = db["roles"]
	var items: Dictionary = db["items"]
	var stages: Dictionary = db["stages"]
	var quality: Dictionary = db["quality"]
	var carry: Dictionary = db["carry"]
	var test_kit: Dictionary = db["test_kit"]
	var _err := func(where: String, what: String) -> void:
		errors.append("%s: %s" % [where, what])
	for mid in materials:
		var md: Dictionary = materials[mid]
		var cat: String = md.get("category", "")
		if not conditions.has(cat):
			_err.call("material " + mid, "category '%s' has no conditions" % cat)
		for t in md.get("traits", {}):
			if not traits.has(t):
				_err.call("material " + mid, "unknown trait '%s'" % t)
	for cat in conditions:
		for cid in conditions[cat]:
			for t in conditions[cat][cid].get("mult", {}):
				if not traits.has(t):
					_err.call("condition %s/%s" % [cat, cid], "unknown trait '%s'" % t)
	for rid in roles:
		var rd: Dictionary = roles[rid]
		if not conditions.has(rd.get("category", "")):
			_err.call("role " + rid, "unknown category '%s'" % rd.get("category", ""))
		var total := 0.0
		for t in rd.get("weights", {}):
			if not traits.has(t):
				_err.call("role " + rid, "unknown trait '%s'" % t)
			total += float(rd["weights"][t])
		if absf(total - 1.0) > 0.001:
			_err.call("role " + rid, "weights add up to %.3f, not 1" % total)
		for wc in rd.get("weights_for", {}):
			var wsum := 0.0
			if not (rd.get("also", []) as Array).has(wc):
				_err.call("role " + rid, "weights_for '%s' is not in its also list" % wc)
			for t in rd["weights_for"][wc]:
				if not traits.has(t):
					_err.call("role " + rid, "unknown trait '%s'" % t)
				wsum += float(rd["weights_for"][wc][t])
			if absf(wsum - 1.0) > 0.001:
				_err.call("role " + rid, "weights_for %s add up to %.3f, not 1" % [wc, wsum])
		# Optional "wear": the traits a tool's edge of this role wears by, against wear_ref (ToolDefs.edge_mult).
		if rd.has("wear"):
			var wear_sum := 0.0
			for t in rd["wear"]:
				if not traits.has(t):
					_err.call("role " + rid, "unknown wear trait '%s'" % t)
				wear_sum += float(rd["wear"][t])
			if absf(wear_sum - 1.0) > 0.001 or float(rd.get("wear_ref", 0.0)) <= 0.0:
				_err.call("role " + rid, "wear must add up to 1 and wear_ref be above 0")
	for k in ["tiers", "cap_above_weakest", "modifier_min", "modifier_max", "min", "max", "tool_speed_at_0", "tool_speed_at_100"]:
		if not quality.has(k):
			_err.call("quality", "missing '%s'" % k)
	for k in ["comfortable_kg", "heavy_kg", "slowest_speed", "no_sprint_above_kg"]:
		if not carry.has(k):
			_err.call("carry", "missing '%s'" % k)
	for sid in stages:
		if not stages[sid].has("ceiling"):
			_err.call("stage " + sid, "missing ceiling")
	for iid in items:
		_validate_item(iid, items[iid], db, errors)
	for k in ["at_q0", "at_q100"]:
		if not (db["durability"] as Dictionary).has(k):
			_err.call("durability", "missing '%s'" % k)
	if int(db["inventory"].get("hotbar", 0)) < 1:
		_err.call("inventory", "hotbar needs at least 1 slot")
	for area in ["hotbar"]:
		for iid in test_kit.get(area, []):
			if not items.has(iid):
				_err.call("test_kit", "unknown item '%s'" % iid)
	for iid in test_kit.get("ground", []):
		if not items.has(iid):
			_err.call("test_kit", "unknown item '%s'" % iid)
	for be in test_kit.get("building", []):
		if not (be is Array) or (be as Array).size() != 2 or not items.has(str(be[0])) or int(be[1]) < 1:
			_err.call("test_kit", "building: bad entry '%s'" % str(be))
	for cat in db["curing"]:
		var cr: Dictionary = db["curing"][cat]
		if not conditions.has(cat) or not conditions[cat].has(cr.get("from", "")) or not conditions[cat].has(cr.get("to", "")):
			_err.call("curing " + cat, "unknown category or condition")
		if float(cr.get("hours", 0.0)) <= 0.0 or not ["any", "ground", "woodpile", "rack"].has(cr.get("where", "")):
			_err.call("curing " + cat, "needs hours > 0 and where any|ground|woodpile|rack")
	for iid in items:
		if items[iid].has("cure_where") and not ["any", "ground", "woodpile", "rack"].has(items[iid]["cure_where"]):
			_err.call("item " + iid, "cure_where must be any|ground|woodpile|rack")
	for k in ["mistake_penalty", "tool_q0", "tool_q100", "fracture_chance", "flaw_fracture", "flaw_penalty"]:
		if not (db["craft"] as Dictionary).has(k):
			_err.call("recipes settings", "missing '%s'" % k)
	for cat in db["flaws"]:
		for cond in db["flaws"][cat]:
			var fr: Array = db["flaws"][cat][cond]
			if not conditions.has(cat) or not conditions[cat].has(cond) or fr.size() != 2 or int(fr[0]) > int(fr[1]) or int(fr[0]) < 0:
				_err.call("recipes flaws", "%s/%s needs a known category and condition and [fewest, most]" % [cat, cond])
	for iid in db["salvage"]:
		var sv: Dictionary = db["salvage"][iid]
		if not items.has(iid) or not items.has(sv.get("flake", "")) or (sv.has("core") and not items.has(sv["core"])):
			_err.call("recipes salvage", "%s: unknown item" % iid)
		if int(sv.get("cells_per_flake", 0)) < 1:
			_err.call("recipes salvage", "%s: cells_per_flake must be at least 1" % iid)
	var sk: Dictionary = db["skill"]
	for k in ["names", "xp_per_action", "xp_per_finish", "half_xp", "fracture_cut", "mistake_cut", "quality_bonus"]:
		if not sk.has(k):
			_err.call("recipes skill", "missing '%s'" % k)
	for t in CRAFT_TOOLS:
		if not (sk.get("names", {}) as Dictionary).has(t):
			_err.call("recipes skill", "names needs an entry for '%s'" % t)
	for rid in db["recipes"]:
		_validate_recipe(rid, db["recipes"][rid], db, errors)
	_validate_choices(db, errors)
	_validate_guide(db, errors)
	_validate_survival(db["survival"], errors)
	var damp: Dictionary = ((db["survival"] as Dictionary).get("spoilage", {}) as Dictionary).get("damp", {})   # DampStores (question 4301)
	for k in ["moulds", "keeps"]:
		for it in damp.get(k, []):
			if not (db["items"] as Dictionary).has(str(it)) or not ((db["items"] as Dictionary)[str(it)] as Dictionary).has("spoil"):
				errors.append("survival spoilage.damp.%s: '%s' is not a food that spoils" % [k, str(it)])
	_validate_pounding(db, errors)
	for k in ["span_min_m", "span_max_m", "quality_mult_min", "quality_mult_max", "search_m", "free_top"]:
		if not (db["beams"] as Dictionary).has(k):
			errors.append("materials.json: beams needs '%s'" % k)
	if not roles.has("beam"):
		errors.append("materials.json: roles needs 'beam' (beam and rafter spans)")
	_validate_fire(db, errors)
	_validate_juicing(db, errors)
	RopeLadders.validate(db, errors)
	TrailMarkers.validate(db, errors)
	RopeBridges.validate(db, errors)
	Hoists.validate(db, errors)
	PotBellows.validate(db, errors)   # bronze step 5 (Block, questions 3970 to 3972)
	Remains.validate(db, errors)   # your remains where you fell (Block, question 95501)
	_validate_plant_species(db, errors)
	_validate_plant_spread(db, errors)
	Footprints.validate(db, errors)
	SnowTrails.validate(db, errors)
	_validate_plants(db, errors)
	_validate_animals(db, errors)
	_validate_forms(db, errors)
	_validate_maps(db, errors)
	var rot: String = db["survival"].get("spoilage", {}).get("rotten_item", "")
	if rot != "" and not db["items"].has(rot):
		errors.append("survival spoilage: rotten_item '%s' is not an item" % rot)


## Every guide token must point at something real, and every item needs a way
## to get it: a recipe that makes it or a line under "sources".
## data/blocks.json is loaded by BlockRegistry; its errors are reported here
## with the cross-checks against items and the VoxelDefs constants.
static func _validate_caves(db: Dictionary, errors: Array[String]) -> void:
	var cv: Dictionary = db.get("caves", {})
	for k in ["systems_min", "systems_max", "lime_min", "water_clear_m", "margin", "length_min_m", "length_max_m",
			"step_m", "roof_min", "half_width", "half_height", "lit_m", "fade_m", "eye_dim", "deep_sky", "air_share"]:
		if not cv.has(k) or float(cv[k]) < 0.0:
			errors.append("caves.json: %s missing or negative" % k)
	if int(cv.get("systems_max", 0)) < int(cv.get("systems_min", 0)):
		errors.append("caves.json: systems_max below systems_min")
	for sec in [["pools", ["chance", "max_cells"]], ["springs", ["chance", "max_m", "max_cut", "max_visit", "mps"]]]:
		var d = cv.get(sec[0])
		if not (d is Dictionary):
			errors.append("caves.json: %s missing" % sec[0])
			continue
		for k in sec[1]:
			if not (d as Dictionary).has(k) or float(d[k]) < 0.0:
				errors.append("caves.json: %s.%s missing or negative" % [sec[0], k])
	if int(cv.get("margin", 0)) < 32:
		errors.append("caves.json: margin must be 32 or more (a neighbour region's border columns are never carved)")
	for k in ["formations", "finds"]:
		if not (cv.get(k) is Dictionary):
			errors.append("caves.json: no %s" % k)


static func _validate_soil(db: Dictionary, errors: Array[String]) -> void:
	var so: Dictionary = db.get("soil", {})
	var grounds: Dictionary = so.get("grounds", {})
	if grounds.is_empty():
		errors.append("soil.json: no grounds")
	for gname in grounds:
		if BlockRegistry.id(str(gname)) < 0:
			errors.append("soil.json ground %s: not a block" % gname)
		var g: Dictionary = grounds[gname]
		for k in ["hardness", "nutrients", "moisture", "drainage"]:
			var v := float(g.get(k, -1.0))
			if v < 0.0 or v > 1.0:
				errors.append("soil.json ground %s: %s must be 0-1" % [gname, k])
	var qw: Dictionary = so.get("quality_weights", {})
	var wsum := 0.0
	for k in qw:
		wsum += float(qw[k])
	if absf(wsum - 1.0) > 0.01:
		errors.append("soil.json: quality_weights must add up to 1")


static func _validate_blocks(db: Dictionary, errors: Array[String]) -> void:
	BlockRegistry.reload_blocks()
	var t := BlockRegistry.tables()
	errors.append_array(t["errors"])
	var names: PackedStringArray = t["names"]
	for i in VoxelDefs.BUILTIN.size():
		if i >= names.size() or names[i] != VoxelDefs.BUILTIN[i]:
			errors.append("blocks.json: state %d must be '%s' (VoxelDefs constant); keep today's blocks first, in order" % [i, VoxelDefs.BUILTIN[i]])
	if (t["identity"] as PackedInt32Array).size() < VoxelDefs.BUILTIN.size():
		errors.append("blocks.json: the VoxelDefs blocks must fit in the identity palette")
	var items: Dictionary = db["items"]
	for s in int(t["count"]):
		var y: String = t["yields"][s]
		if y != "" and not items.has(y):
			errors.append("blocks.json: %s yields unknown item '%s'" % [names[s], y])
		var dr: String = t["drops"][s]
		if dr != "" and not items.has(dr):
			errors.append("blocks.json: %s drops unknown item '%s'" % [names[s], dr])


static func _validate_guide(db: Dictionary, errors: Array[String]) -> void:
	var items: Dictionary = db["items"]
	var recipes: Dictionary = db["recipes"]
	var entries := {}
	var texts: Array[String] = []
	for w in db["search_words"]:
		var alts = db["search_words"][w]
		if not (alts is Array) or (alts as Array).is_empty():
			errors.append("guide search_words: '%s' needs a list of other words" % w)
	for ch in db["guide"]:
		if not (ch is Dictionary) or not ch.has("id") or not ch.has("title"):
			errors.append("guide: every chapter needs an id and a title")
			continue
		for en in ch.get("entries", []):
			var eid: String = en.get("id", "")
			if eid == "" or entries.has(eid):
				errors.append("guide: entry id '%s' is missing or used twice" % eid)
			entries[eid] = true
			if not ["", "planned", "building"].has(en.get("status", "")):
				errors.append("guide entry %s: status must be \"planned\", \"building\" or left out" % eid)
			for line in en.get("text", []):
				texts.append(str(line))
	for iid in db["sources"]:
		if not items.has(iid):
			errors.append("guide sources: unknown item '%s'" % iid)
		texts.append(str(db["sources"][iid]))
	var made := {}
	for rid in recipes:
		made[recipes[rid].get("output", "")] = true
	for iid in items:
		if not made.has(iid) and not (db["sources"] as Dictionary).has(iid):
			errors.append("guide: item '%s' has no recipe and no line under sources (say how to get it)" % iid)
	var re := RegEx.new()
	re.compile(GuideBook.TOKEN)
	for t in texts:
		for m in re.search_all(t):
			var kind := m.get_string(1)
			var id := m.get_string(2)
			var ok := false
			match kind:
				"item":
					ok = items.has(id)
				"recipe":
					ok = recipes.has(id)
				"entry":
					ok = entries.has(id)
				"auto":
					ok = GUIDE_AUTOS.has(id)
				"c", "dc", "m", "cm":
					ok = id.is_valid_int()
				"img":
					ok = ResourceLoader.exists(GuideBook.image_path(id))
			if not ok:
				errors.append("guide: '{%s:%s}' points at nothing" % [kind, id])
	_validate_guide_layout(db["guide_layout"], entries, db["guide"], errors)


## Every page the layout lists, or gives a line, is a written page, listed
## once; every chapter has an id and a title; a guide chapter is taken once.
static func _validate_guide_layout(lay: Dictionary, entries: Dictionary, guide: Array, errors: Array[String]) -> void:
	var listed := {}
	var taken := {}
	var ids := {}
	var known := {}
	for ch in guide:
		if ch is Dictionary:
			known[str(ch.get("id", ""))] = true
	for ch in lay.get("chapters", []):
		if not (ch is Dictionary) or str(ch.get("id", "")) == "" or str(ch.get("title", "")) == "" or ids.has(ch.get("id", "")):
			errors.append("guide_layout.json: every chapter needs its own id and a title")
			continue
		ids[ch["id"]] = true
		for p in ch.get("pages", []):
			if not entries.has(p):
				errors.append("guide_layout.json: chapter %s lists '%s', which no guide page has" % [ch["id"], p])
			elif listed.has(p):
				errors.append("guide_layout.json: page '%s' is listed twice" % p)
			listed[p] = true
		for t in ch.get("takes", []):
			if taken.has(t) or not known.has(t):
				errors.append("guide_layout.json: chapter %s takes '%s', which is no guide chapter or is taken twice" % [ch["id"], t])
			taken[t] = true
	for p in lay.get("about", {}):
		if not entries.has(p):
			errors.append("guide_layout.json: a line about '%s', which no guide page has" % p)
	# The tabs (Block, 2026-12-25): a chapter's tab must be one of them; a
	# block is listed in one folder at most, and only a block that exists.
	var tab_ids := {}
	for t in lay.get("tabs", []):
		if not (t is Dictionary) or str(t.get("id", "")) == "" or str(t.get("title", "")) == "" or tab_ids.has(t.get("id", "")):
			errors.append("guide_layout.json: every tab needs its own id and a title")
			continue
		tab_ids[t["id"]] = true
	if not tab_ids.is_empty():
		for ch in lay.get("chapters", []):
			if ch is Dictionary and ch.has("tab") and not tab_ids.has(ch["tab"]):
				errors.append("guide_layout.json: chapter %s is under tab '%s', which isn't one" % [ch.get("id", ""), ch["tab"]])
	var foldered := {}
	var folders: Dictionary = lay.get("block_folders", {})
	for f in folders:
		for b in folders[f]:
			if foldered.has(b) or BlockRegistry.state_of(str(b)) < 0:
				errors.append("guide_layout.json: block folder %s lists '%s', which is no block or is listed twice" % [f, b])
			foldered[b] = true



static func _validate_plant_species(db: Dictionary, errors: Array[String]) -> void:
	var items: Dictionary = db["items"]
	var species: Dictionary = db["plants"].get("species", {})
	if species.is_empty():
		errors.append("plants.json: no species")
	for sp in species:
		var d: Dictionary = species[sp]
		var w := "plants.json %s" % sp
		if str(d.get("name", "")) == "" or not ["valley", "meadow", "stream_edge", "bank", "forest", "under_oak", "under_birch", "under_beech", "under_crab_apple", "under_wild_cherry", "outcrop", "marsh", "moor", "moor_wet", "sea_beach", "sea_boulders", "sea_edge", "sea_flats", "sea_sand", "sea_gravel", "floodplain", "stump", "bog", "bog_pool", "fen", "sea_island", "sea_meadow", "sea_oyster", "sea_reef", "sea_rocks", "farmed", "moor_taiga", "taiga", "taiga_wet"].has(d.get("where", "")):
			errors.append("%s: needs a name and where valley|meadow|stream_edge|bank|forest|under_oak|under_birch|under_beech|under_crab_apple|under_wild_cherry|outcrop|marsh|moor|moor_wet|sea_beach|sea_boulders|sea_edge|sea_flats|sea_sand|sea_gravel|floodplain|stump|bog|bog_pool|fen|sea_island|sea_meadow|sea_oyster|sea_reef|sea_rocks|farmed|moor_taiga|taiga|taiga_wet" % w)
		if d.has("hidden_stage"):
			var hs := []
			for stg3 in d.get("stages", []):
				hs.append(str(stg3[0]))
			if not hs.has(str(d["hidden_stage"])) or (d.get("months", {}) as Dictionary).has(str(d["hidden_stage"])):
				errors.append("%s: hidden_stage must be one of its stages, one without months" % w)
		if d.has("hidden_months") and (typeof(d["hidden_months"]) != TYPE_ARRAY or (d["hidden_months"] as Array).size() != 2):
			errors.append("%s: hidden_months must be [first, last]" % w)
		if d.has("dig") and not ["loosen", "cut"].has(str(d["dig"].get("with", "loosen"))):
			errors.append("%s: dig 'with' must be loosen (digging tools) or cut (axes, sharp edges)" % w)
		var dens_lo := -0.001 if str(d.get("where", "")) == "farmed" else 0.0   # farmed stands are never generated: density 0
		if float(d.get("density", 0.0)) <= dens_lo or float(d.get("density", 0.0)) > 8.0 or float(d.get("regrow_days", 0.0)) <= 0.0:
			# Above 1 for plants that cover their ground (the moor's heather): stands a scatter cell.
			errors.append("%s: density must be in (0, 8] and regrow_days above 0" % w)
		if d.has("uproot") and (int(d["uproot"].get("work", 0)) < 1 or not ["hand", "loosen"].has(str(d["uproot"].get("with", "hand")))):
			errors.append("%s: uproot needs work of 1 or more, and 'with' hand or loosen" % w)
		if d.has("dig") and float(d["dig"].get("work", 0.0)) <= 0.0:
			errors.append("%s: dig needs work above 0" % w)
		if typeof(d.get("color")) != TYPE_ARRAY or (d["color"] as Array).size() != 3:
			errors.append("%s: color must be [r, g, b]" % w)
		var hm = d.get("height_m", 0.6)
		if hm is Array:
			if (hm as Array).size() != 2 or float(hm[0]) <= 0.0 or float(hm[1]) < float(hm[0]):
				errors.append("%s: height_m [min, max] needs 0 < min <= max" % w)
		elif float(hm) <= 0.0:
			errors.append("%s: height_m (how tall its sprite stands) must be above 0" % w)
		var box = d.get("box_m")
		if box != null and (not box is Array or (box as Array).size() != 2 or float(box[0]) <= 0.0 or float(box[0]) > 1.0 or float(box[1]) <= 0.0):
			errors.append("%s: box_m (the box it is aimed at by) must be [across, up to 1, tall], above 0" % w)
		# Growth stages and clumps (PlantGrowth, PlantPlacement).
		var last := -1.0
		for stg in d.get("stages", []):
			if typeof(stg) != TYPE_ARRAY or (stg as Array).size() != 2 or float(stg[1]) <= last:
				errors.append("%s: stages must be [name, growth] pairs in rising order, the first at 0" % w)
				break
			last = float(stg[1])
		if d.has("stages") and float(d["stages"][0][1]) != 0.0:
			errors.append("%s: the first stage must start at growth 0" % w)
		var cl: Array = d.get("cluster", [1, 1, 0.0])
		if cl.size() != 3 or int(cl[0]) < 1 or int(cl[1]) < int(cl[0]) or float(cl[2]) < 0.0:
			errors.append("%s: cluster must be [min >= 1, max >= min, radius_m >= 0]" % w)
		var spr: Dictionary = d.get("spread", {})
		if not spr.is_empty() and (float(spr.get("per_day", -1.0)) < 0.0 or float(spr.get("radius_m", 0.0)) <= 0.0 or float(spr.get("crowd_m", 0.0)) <= 0.0 or int(spr.get("crowd", 0)) < 1):
			errors.append("%s: spread needs per_day >= 0, radius_m and crowd_m above 0, crowd >= 1" % w)
		if float(d.get("patch_cover", 1.0)) <= 0.0 or float(d.get("patch_cover", 1.0)) > 1.0 or float(d.get("young_share", 0.0)) < 0.0 or float(d.get("young_share", 0.0)) > 1.0:
			errors.append("%s: patch_cover must be in (0, 1] and young_share in [0, 1]" % w)
		if d.has("gives_stage"):
			var stage_names := []
			for stg2 in d.get("stages", []):
				stage_names.append(str(stg2[0]))
			if not stage_names.has(str(d["gives_stage"])) or not (d.get("months", {}) as Dictionary).has(str(d["gives_stage"])):
				errors.append("%s: gives_stage must be one of its stages and have months" % w)
		if d.has("left_stage") and not (d.get("stages", []) as Array).any(func(x) -> bool: return str(x[0]) == str(d["left_stage"])):
			errors.append("%s: left_stage must be one of its stages" % w)
		if d.has("picked_keeps") and (float(d["picked_keeps"]) <= 0.0 or float(d["picked_keeps"]) >= 1.0):
			errors.append("%s: picked_keeps must be a growth between 0 and 1" % w)
		if (d.get("gives", []) as Array).is_empty() and not bool(d.get("look_only", false)):
			errors.append("%s: gives nothing" % w)
		for g in d.get("young_gives", []):
			if not items.has(g.get("item", "")) or int(g.get("count", 0)) < 1 or items[g["item"]].get("category", "") != "food":
				errors.append("%s: young_gives needs known food items with a count of 1 or more" % w)
		for g in d.get("gives", []) + d.get("dormant_gives", []):
			if not items.has(g.get("item", "")) or int(g.get("count", 0)) < 1:
				errors.append("%s: gives unknown item '%s' or a count below 1" % [w, g.get("item", "")])
			elif items[g["item"]].get("stage", "") == "raw" and not (db["materials"].has(g.get("material", "")) and db["conditions"].has(db["materials"][g["material"]].get("category", ""))):
				errors.append("%s: raw stock '%s' needs a known material and condition" % [w, g["item"]])


static func _validate_plant_spread(db: Dictionary, errors: Array[String]) -> void:
	var sp: Dictionary = db["plants"].get("spread", {})
	for k in ["check_hours", "near_player_m", "max_new_stands", "creep_per_day", "sod_root_hours"]:
		if float(sp.get(k, -1.0)) <= 0.0:
			errors.append("plants.json spread: %s must be above 0" % k)
	var lit: Dictionary = sp.get("litter", {})
	if not lit.is_empty():
		if float(lit.get("radius_m", -1.0)) <= 0.0 or float(lit.get("radius_m", 0.0)) > EntityManager.BUCKET or float(lit.get("per_day", -1.0)) < 0.0:
			errors.append("plants.json spread.litter: needs radius_m in (0, %s] and per_day >= 0" % EntityManager.BUCKET)
		for se in lit.get("seasons", []):
			if not ((db["climate"].get("calendar", {}) as Dictionary).get("seasons", []) as Array).has(se):
				errors.append("plants.json spread.litter: unknown season '%s'" % se)
	var tr: Dictionary = db["plants"].get("trails", {})
	for k in ["max_wear", "fade_per_day"]:
		if float(tr.get(k, -1.0)) <= 0.0:
			errors.append("plants.json trails: %s must be above 0" % k)
	var stg = tr.get("stages", null)
	if typeof(stg) != TYPE_DICTIONARY or not (stg as Dictionary).has_all(["trodden", "bare", "packed"]):
		errors.append("plants.json trails: stages needs trodden, bare and packed")
	elif not (0.0 < float(stg["trodden"]) and float(stg["trodden"]) < float(stg["bare"]) and float(stg["bare"]) < float(stg["packed"]) and float(stg["packed"]) <= float(tr.get("max_wear", 0.0))):
		errors.append("plants.json trails: needs 0 < trodden < bare < packed <= max_wear")
	var walkers = tr.get("walkers", null)
	if typeof(walkers) != TYPE_DICTIONARY or not (walkers as Dictionary).has("player"):
		errors.append("plants.json trails: walkers needs at least the player")
	else:
		for wk in walkers:
			if wk != "player" and not (db["animals"].get("species", {}) as Dictionary).has(wk):
				errors.append("plants.json trails: unknown walker '%s'" % wk)


static func _validate_fire(db: Dictionary, errors: Array[String]) -> void:
	var fr: Dictionary = db["fire"]
	var items: Dictionary = db["items"]
	var materials: Dictionary = db["materials"]
	for k in ["tinder_minutes", "catch_minutes", "embers_hours", "max_pieces", "max_moisture", "max_drill_factor",
			"hours_per_kg", "ref_burn_rate", "peak_c", "felt_mult", "full_radius_m", "radius_m", "ref_heat_value", "heat_min", "heat_max",
			"cook_minutes", "sear_at", "max_cooking", "char_food_minutes"]:
		if not fr.has(k) or float(fr[k]) <= 0.0:
			errors.append("fire.json: '%s' is missing or not above 0" % k)
	if float(fr.get("sear_at", 0.5)) >= 1.0:
		errors.append("fire.json: 'sear_at' must be below 1 (a share of the cooking time)")
	if float(fr.get("char_food_q_mult", 0.0)) <= 0.0 or float(fr.get("char_food_q_mult", 2.0)) >= 1.0:
		errors.append("fire.json: char_food_q_mult must be above 0 and below 1")
	for sp in fr.get("cook_on_spit", []):   # foods drawn on the spit (CookViews)
		if not (items.get(str(sp), {}) as Dictionary).has("cooks_into"):
			errors.append("fire.json cook_on_spit: '%s' is not an item that cooks" % sp)
	if float(fr.get("full_radius_m", 0.0)) >= float(fr.get("radius_m", 0.0)):
		errors.append("fire.json: full_radius_m must be smaller than radius_m")
	# Players find fires through EntityManager.near(), which only looks one
	# bucket around them, so a larger radius would silently lose the heat.
	if float(fr.get("radius_m", 0.0)) > EntityManager.BUCKET:
		errors.append("fire.json: radius_m can be at most %s (EntityManager.BUCKET, the reach of the nearby-fire lookup)" % EntityManager.BUCKET)
	# Standing in a fire burns you (FireBurns, Kyle).
	var bu: Dictionary = fr.get("burns", {})
	for k in ["radius_m", "below_m", "above_m"]:
		if float(bu.get(k, 0.0)) <= 0.0:
			errors.append("fire.json burns: '%s' is missing or not above 0" % k)
	for st in ["tinder", "kindling", "fuel", "embers"]:
		if float((bu.get("per_hour", {}) as Dictionary).get(st, -1.0)) < 0.0:
			errors.append("fire.json burns per_hour: missing '%s'" % st)
	# Wind-blown embers (FireEmbers, Block, question 1132).
	var emb: Dictionary = (fr.get("spread", {}) as Dictionary).get("embers", {})
	for k in ["per_hour", "min_m", "max_m", "land_m", "catch_mult", "tell_m", "tell_minutes"]:
		if float(emb.get(k, 0.0)) <= 0.0:
			errors.append("fire.json spread embers: '%s' is missing or not above 0" % k)
	if not (float(emb.get("min_wind", -1.0)) >= 0.0 and float(emb.get("min_wind", 1.0)) < 1.0):
		errors.append("fire.json spread embers: 'min_wind' must be from 0 to below 1")
	if float(emb.get("side_frac", -1.0)) < 0.0 or not emb.get("sources") is Dictionary:
		errors.append("fire.json spread embers: needs 'side_frac' >= 0 and a 'sources' table")
	for st in FIRE_STAGES:
		if not (fr.get("stage_heat", {}) as Dictionary).has(st):
			errors.append("fire.json stage_heat: missing '%s'" % st)
		if not (fr.get("light_m", {}) as Dictionary).has(st):
			errors.append("fire.json light_m: missing '%s'" % st)
	for mid in fr.get("tinder", {}):
		if not materials.has(mid):
			errors.append("fire.json tinder: unknown material '%s'" % mid)
			continue
		var cat: String = materials[mid]["category"]
		for c in fr["tinder"][mid]:
			if not (db["conditions"][cat] as Dictionary).has(c):
				errors.append("fire.json tinder %s: unknown condition '%s'" % [mid, c])
	for iid in fr.get("pieces", {}):
		if not items.has(iid):
			errors.append("fire.json pieces: unknown item '%s'" % iid)
		elif not ["kindling", "fuel"].has(fr["pieces"][iid]):
			errors.append("fire.json pieces %s: must be \"kindling\" or \"fuel\"" % iid)
	for iid in fr.get("kindling_efficiency", {}):
		if fr.get("pieces", {}).get(iid, "") != "kindling" or float(fr["kindling_efficiency"][iid]) <= 0.0:
			errors.append("fire.json kindling_efficiency: '%s' must be a kindling piece with efficiency above 0" % iid)
	for k in ["pieces_per_billet", "quality_spread", "woodpile_max_kg", "ash_per_kg", "ash_max_kg", "ash_per_scoop",
			"heat_minutes_per_l", "boil_minutes", "portions_per_l", "boil_off_l_per_hour"]:
		if float(fr.get(k, 0.0)) <= 0.0:
			errors.append("fire.json: '%s' is missing or not above 0" % k)
	var outs: Array = [fr.get("offcut", {})]
	for src in fr.get("kindle_out", {}):
		if not items.has(src):
			errors.append("fire.json kindle_out: unknown item '%s'" % src)
		outs.append(fr["kindle_out"][src])
	for o in outs:
		for iid in o:
			if not items.has(iid) or int(o[iid]) < 1:
				errors.append("fire.json: offcut/kindle_out item '%s' unknown or count below 1" % iid)
	for k in ["harden_minutes", "char_minutes", "harden_flame_rate", "max_hardening", "harden_dur_mult"]:
		if not fr.has(k) or float(fr[k]) <= 0.0:
			errors.append("fire.json: '%s' is missing or not above 0" % k)
	if float(fr.get("char_minutes", 0.0)) <= float(fr.get("harden_minutes", 0.0)):
		errors.append("fire.json: char_minutes must be longer than harden_minutes")
	if float(fr.get("char_q_loss", -1.0)) < 0.0 or float(fr.get("char_q_loss", 1.0)) >= 1.0 or float(fr.get("harden_q_bonus", -1.0)) < 0.0:
		errors.append("fire.json: char_q_loss must be in [0, 1) and harden_q_bonus at least 0")
	for iid in fr.get("harden_items", []):
		if not items.has(iid) or int(items[iid].get("durability", 0)) <= 0:
			errors.append("fire.json harden_items: '%s' must be a known tool with durability" % iid)
	if float(fr.get("work_fire_m", 0.0)) <= 0.0:
		errors.append("fire.json: work_fire_m must be above 0")
	var sc: Dictionary = items.get("spruce_resin", {}).get("scrape", {})
	if int(sc.get("per_tree", 0)) < 1 or int(sc.get("swings", 0)) < 1 or float(sc.get("regrow_hours", 0.0)) <= 0.0:
		errors.append("items.json spruce_resin: scrape needs per_tree, swings and regrow_hours above 0")
	var tp: Dictionary = items.get("sap_spout", {}).get("tap", {})
	if not TreeLogic.SPECIES.has(tp.get("species", "")) or float(tp.get("flow_l_per_hour", 0.0)) <= 0.0 \
			or float(tp.get("run_hours", 0.0)) <= 0.0 or float(tp.get("bore_seconds", 0.0)) <= 0.0 or not tp.get("bore_with", []) is Array:
		errors.append("items.json sap_spout: tap needs a tree species, and flow_l_per_hour, run_hours and bore_seconds above 0")
	var fs: Dictionary = items.get("birch_syrup", {}).get("from_sap", {})
	if float(fs.get("sap_l", 0.0)) <= 0.0 or float(fs.get("portion_l", 0.0)) <= 0.0:
		errors.append("items.json birch_syrup: from_sap needs sap_l and portion_l above 0")
	var fg: Dictionary = items.get("horse_hoof_fungus", {}).get("fungus", {})
	if not TreeLogic.SPECIES.has(fg.get("species", "")) or int(fg.get("per_host", 0)) < 1 \
			or float(fg.get("chance_log", -1.0)) < 0.0 or float(fg.get("chance_tree", -1.0)) < 0.0:
		errors.append("items.json horse_hoof_fungus: fungus needs a tree species, per_host >= 1 and chances of at least 0")
	for iid in items:
		if float(items[iid].get("leak_l_per_hour", 0.0)) < 0.0:
			errors.append("items.json %s: leak_l_per_hour can't be below 0" % iid)
	# Mushrooms and food poisoning (Block, 2026-12-22, questions 2020-2024).
	var pkinds: Dictionary = (db["survival"].get("poisoning", {}) as Dictionary).get("kinds", {})
	for pk in pkinds:
		var phs: Array = (pkinds[pk] as Dictionary).get("phases", [])
		if phs.is_empty() or float(pkinds[pk].get("onset_h", -1.0)) < 0.0:
			errors.append("survival.json poisoning %s: needs onset_h of 0 or more and phases" % pk)
		for ph in phs:
			if float(ph.get("h", 0.0)) <= 0.0:
				errors.append("survival.json poisoning %s: every phase needs h above 0" % pk)
	errors.append_array(SeaBlooms.validate(db["survival"].get("sea_blooms", {})))   # sea food that poisons you
	for k2 in ["gut", "spoiled", "pond_water", "shellfish_toxin", "acid"]:
		if not pkinds.has(k2):
			errors.append("survival.json poisoning: kind '%s' is missing" % k2)
	for iid in items:
		var mu: Dictionary = items[iid].get("mushroom", {})
		if not mu.is_empty() and (not items.has(str(mu.get("kind", ""))) or str(mu.get("look", "")) == "" or (not bool(mu.get("cooked", false)) and not bool(mu.get("dried", false)) and str(mu.get("study", "")) == "")):
			errors.append("items.json %s: mushroom needs the kind's raw item, a look name, and a study text when raw (not cooked or dried)" % iid)
		var po: Dictionary = items[iid].get("poison", {})
		if not po.is_empty() and (not pkinds.has(str(po.get("kind", ""))) or float(po.get("dose", 0.0)) <= 0.0):
			errors.append("items.json %s: poison needs a kind from survival.json poisoning and a dose above 0" % iid)
	for iid in items:
		var rr: Dictionary = items[iid].get("raw_risk", {})
		if not rr.is_empty() and (float(rr.get("health", -1.0)) < 0.0 or str(rr.get("text", "")) == ""):
			errors.append("items.json %s: raw_risk needs health >= 0 and a text" % iid)
		if items[iid].has("eat_leaves") and not items.has(str(items[iid]["eat_leaves"])):
			errors.append("items.json %s: eat_leaves '%s' is not an item" % [iid, items[iid]["eat_leaves"]])
	var hv: Dictionary = items.get("honeycomb", {}).get("hive", {})
	if not TreeLogic.SPECIES.has(hv.get("species", "")) or int(hv.get("per_hive", 0)) < 1 or float(hv.get("chance", -1.0)) < 0.0 \
			or float(hv.get("regrow_hours", 0.0)) <= 0.0 or float(hv.get("smoke_hours", 0.0)) <= 0.0 or float(hv.get("sting_health", -1.0)) < 0.0:
		errors.append("items.json honeycomb: hive needs a tree species, per_hive >= 1, chance >= 0, regrow and smoke hours above 0, sting_health >= 0")
	var bf: Dictionary = items.get("honeycomb", {}).get("bee_nest", {}).get("forecast", {})
	if float(bf.get("h_min", 0.0)) <= 0.0 or float(bf.get("h_max", 0.0)) <= float(bf.get("h_min", 0.0)) or float(bf.get("sigma_m", 0.0)) <= 0.0 \
			or float(bf.get("occupy_max", 0.0)) <= 0.0 or float(bf.get("occupy_max", 0.0)) > 1.0 or int(bf.get("years", 0)) < 1 or float(bf.get("step_h", 0.0)) <= 0.0 \
			or float(bf.get("swarm_day", -1.0)) < 0.0 or float(bf.get("from_day", -1.0)) < 0.0 or float(bf.get("seal_from_day", -1.0)) < 0.0 or float(bf.get("seal_scatter", -1.0)) < 0.0:
		errors.append("items.json honeycomb: bee_nest forecast needs 0 < h_min < h_max, sigma_m and step_h above 0, occupy_max in (0, 1], years >= 1, days and seal_scatter >= 0")
	var gl: Dictionary = items.get("beetle_grubs", {}).get("in_logs", {})
	if int(gl.get("max", 0)) < 1 or float(gl.get("chance_punky", -1.0)) < 0.0 or float(gl.get("chance_deadwood", -1.0)) < 0.0:
		errors.append("items.json beetle_grubs: in_logs needs max >= 1 and chances of at least 0")
	if float(items.get("amadou", {}).get("ember", {}).get("hours", 0.0)) <= 0.0:
		errors.append("items.json fungus tinder: ember hours must be above 0")
	for iid in items:
		var lc: Dictionary = items[iid].get("light", {})
		if lc.is_empty():
			continue
		if not str(lc.get("kind", "")) in ["torch", "lamp"] or float(lc.get("range_m", 0.0)) <= 0.0 or float(lc.get("energy", 0.0)) <= 0.0 or float(lc.get("burn_h", -1.0)) < 0.0:
			errors.append("items.json %s: light needs kind torch|lamp, range_m and energy above 0, burn_h >= 0" % iid)
		if str(lc.get("kind", "")) == "torch" and float(lc.get("burn_h", 0.0)) <= 0.0:
			errors.append("items.json %s: a torch's burn_h must be above 0" % iid)
		if str(lc.get("kind", "")) == "lamp":
			if float(lc.get("fuel_h", 0.0)) <= 0.0 or float(lc.get("fuel_max_h", 0.0)) < float(lc.get("fuel_h", 0.0)):
				errors.append("items.json %s: a lamp needs fuel_h above 0 and fuel_max_h >= fuel_h" % iid)
			for f in lc.get("fuels", []):
				if not items.has(str(f)):
					errors.append("items.json %s: lamp fuel '%s' is not an item" % [iid, f])
	if int(fr.get("rack_max", 0)) < 1:
		errors.append("fire.json: rack_max must be at least 1")
	for k in ["rack_food_sun_mult", "rack_food_fire_mult", "rack_food_spoil_mult"]:
		if float(fr.get(k, -1.0)) < 0.0:
			errors.append("fire.json: %s must be 0 or more" % k)
	for iid in fr.get("rack_items", []):
		if not items.has(iid):
			errors.append("fire.json rack_items: unknown item '%s'" % iid)
	for iid in fr.get("woodpile_items", []):
		if not items.has(iid):
			errors.append("fire.json woodpile_items: unknown item '%s'" % iid)
	# Hot stones (HotStones).
	for k in ["stone_heat_minutes", "stone_hot_minutes", "max_stones", "stones_per_l", "keep_minutes_l", "cool_per_hour"]:
		if not fr.has(k) or float(fr[k]) <= 0.0:
			errors.append("fire.json: '%s' is missing or not above 0" % k)
	for iid in fr.get("stone_items", []):
		if not items.has(iid):
			errors.append("fire.json stone_items: unknown item '%s'" % iid)
	for m in fr.get("crack", {}):
		var cr = fr["crack"][m]
		if not materials.has(m) or typeof(cr) != TYPE_ARRAY or (cr as Array).size() != 2:
			errors.append("fire.json crack: '%s' needs a known material and [base, per_use]" % m)
	for iid in items:
		if bool(items[iid].get("vessel", false)) and float(items[iid].get("holds_water_l", 0.0)) <= 0.0:
			errors.append("item %s: a vessel must hold water (holds_water_l)" % iid)
	for iid in items:
		var d: Dictionary = items[iid]
		var sp: Dictionary = d.get("tool", {}).get("split", {})
		if not sp.is_empty() and (float(sp.get("swing", 0.0)) <= 0.0 or int(sp.get("swings", 0)) < 1 or float(sp.get("yield", 0.0)) <= 0.0 or float(sp.get("yield", 0.0)) > 1.0):
			errors.append("item %s: split needs swing > 0, swings >= 1 and yield in (0, 1]" % iid)
		var kd: Dictionary = d.get("tool", {}).get("kindle", {})
		if not kd.is_empty() and (float(kd.get("swing", 0.0)) <= 0.0 or int(kd.get("swings", 0)) < 1):
			errors.append("item %s: kindle needs swing > 0 and swings >= 1" % iid)
		if float(d.get("cure_speed", 1.0)) <= 0.0:
			errors.append("item %s: cure_speed must be above 0" % iid)
		if d.has("tinder") and not (d.get("parts", []) as Array).is_empty():
			var dm: String = d["parts"][0].get("default", "")
			if not (fr.get("tinder", {}) as Dictionary).has(dm):
				errors.append("item %s: tinder material '%s' has no dryness in fire.json" % [iid, dm])
		var ig: Dictionary = d.get("tool", {}).get("ignite", {})
		if not ig.is_empty() and (float(ig.get("swing", 0.0)) <= 0.0 or int(ig.get("strokes", 0)) < 1):
			errors.append("item %s: ignite needs swing > 0 and strokes >= 1" % iid)
		var spk: Dictionary = ig.get("spark", {})
		if not spk.is_empty():
			if (spk.get("strikers", []) as Array).is_empty():
				errors.append("item %s: spark needs strikers" % iid)
			for sk in spk.get("strikers", []):
				if not items.has(str(sk)):
					errors.append("item %s: spark striker '%s' is not an item" % [iid, sk])
			if float(spk.get("amadou_mult", 0.0)) <= 0.0:
				errors.append("item %s: spark amadou_mult must be above 0" % iid)


static func _validate_plants(db: Dictionary, errors: Array[String]) -> void:
	var ll: Dictionary = db["plants"].get("leaf_litter", {})
	if not db["items"].has(ll.get("item", "")) or float(ll.get("radius_m", 0.0)) <= 0.0 or int(ll.get("yield", 0)) < 1 \
			or float(ll.get("regrow_days", 0.0)) <= 0.0 or float(ll.get("radius_m", 0.0)) > EntityManager.BUCKET:
		errors.append("plants.json leaf_litter: needs an item, radius_m in (0, %s], yield >= 1 and regrow_days > 0" % EntityManager.BUCKET)
	for sp in ll.get("species", []):
		if not TreeLogic.SPECIES.has(sp):
			errors.append("plants.json leaf_litter: unknown tree species '%s'" % sp)
	# Stump coppice shoots (Block, question 3532): each tree named sends up
	# its own shoots species, one that only ever grows on a stump.
	var ss: Dictionary = db["plants"].get("stump_shoots", {})
	if float(ss.get("after_seasons", 0.0)) <= 0.0:
		errors.append("plants.json stump_shoots: after_seasons must be above 0")
	var shoot_trees: Dictionary = ss.get("trees", {})
	for tr in shoot_trees:
		var ssp := str(shoot_trees[tr])
		if not TreeLogic.SPECIES.has(tr) or str(db["plants"]["species"].get(ssp, {}).get("where", "")) != "stump":
			errors.append("plants.json stump_shoots: '%s' must be a tree whose shoots species grows where: stump" % tr)
	for sp in db["plants"].get("species", {}):
		if str(db["plants"]["species"][sp].get("where", "")) == "stump" and not shoot_trees.values().has(sp):
			errors.append("plants.json %s: grows on a stump but no tree in stump_shoots names it" % sp)
	var g: Dictionary = db["plants"].get("tall_grass", {})
	for k in ["density", "yield", "regrow_hours", "min_growth", "height_m"]:
		if not g.has(k) or float(g[k]) <= 0.0:
			errors.append("plants.json tall_grass: '%s' is missing or not above 0" % k)
	if float(g.get("density", 0.0)) > 1.0 or float(g.get("min_growth", 0.0)) > 1.0:
		errors.append("plants.json tall_grass: density and min_growth must be at most 1")
	var tone: Array = g.get("tone", [1.0, 1.0, 1.0])
	var tone_ok := tone.size() == 3
	for v in tone:
		if not (v is float or v is int) or float(v) < 0.1 or float(v) > 2.0:
			tone_ok = false
	if not tone_ok:
		errors.append("plants.json tall_grass: tone must be three numbers (red, green, blue) from 0.1 to 2")
	var item: String = g.get("item", "")
	var mat: String = g.get("material", "")
	if not db["items"].has(item):
		errors.append("plants.json tall_grass: unknown item '%s'" % item)
	if not db["materials"].has(mat):
		errors.append("plants.json tall_grass: unknown material '%s'" % mat)
	elif not (db["conditions"].get(db["materials"][mat]["category"], {}) as Dictionary).has(g.get("condition", "")):
		errors.append("plants.json tall_grass: unknown condition '%s'" % g.get("condition", ""))
	if g.has("give_way"):
		var gw: Dictionary = g["give_way"]
		var gw_ok := true
		for k in ["below_m", "height", "width", "tufts"]:
			if not gw.has(k) or float(gw[k]) < 0.0:
				gw_ok = false
		if not gw_ok or float(gw.get("height", 0.0)) > 1.0 or float(gw.get("width", 0.0)) > 1.0 or float(gw.get("width", 0.0)) <= 0.0 or int(gw.get("tufts", 0)) < 1:
			errors.append("plants.json tall_grass give_way: needs below_m >= 0, height 0 to 1, width above 0 to 1 and tufts >= 1")


static func _validate_forms(db: Dictionary, errors: Array[String]) -> void:
	var tf: Dictionary = db["forms"]
	var forms: Dictionary = tf.get("forms", {})
	if float(tf.get("edge_ref", 0.0)) <= 0.0:
		errors.append("tool_forms.json: edge_ref must be above 0")
	for f in forms:
		var d: Dictionary = forms[f]
		var w := "tool_forms.json %s" % f
		if d.has("edge_role") and not (db["roles"] as Dictionary).has(d["edge_role"]):
			errors.append("%s: unknown edge_role '%s'" % [w, d["edge_role"]])
		for x in d.get("fits", []):
			if not forms.has(x):
				errors.append("%s: fits unknown form '%s'" % [w, x])
		for a in d.get("tool", {}):
			if not TOOL_ACTIONS.has(a):
				errors.append("%s: unknown tool action '%s'" % [w, a])
		for m in d.get("hafting", []):
			if not ["lashed", "glued", "socketed", "shaft_hole"].has(m):
				errors.append("%s: unknown hafting method '%s'" % [w, m])
	for iid in db["items"]:
		var it: Dictionary = db["items"][iid]
		if it.has("form") and not forms.has(it["form"]):
			errors.append("item %s: unknown form '%s'" % [iid, it["form"]])
		# Ammunition (M4.1): stacks, no durability, its own damage; a launcher
		# ("shoot") names the ammunition it takes.
		if it.get("category", "") == "ammo" and (float(it.get("ammo", {}).get("damage", 0.0)) <= 0.0 or it.has("durability")):
			errors.append("item %s: ammunition needs 'ammo': {damage > 0} and no durability" % iid)
	for f in forms:
		var sh: Dictionary = (forms[f] as Dictionary).get("tool", {}).get("shoot", {})
		if not sh.is_empty() and (db["items"].get(sh.get("ammo", ""), {}).get("category", "") != "ammo" or float(sh.get("range_m", 0.0)) <= 0.0):
			errors.append("tool_forms.json %s: shoot needs an ammo item and range_m > 0" % f)


## A tool form from data/tool_forms.json ({} if none), or the file's settings
## with form "" .
static func form(id: String) -> Dictionary:
	if id == "":
		return _db()["forms"]
	return (_db()["forms"].get("forms", {}) as Dictionary).get(id, {})


static func _validate_animals(db: Dictionary, errors: Array[String]) -> void:
	var an: Dictionary = db["animals"]
	WolfPacks.validate(an, errors)
	var items: Dictionary = db["items"]
	ButcheryCuts.validate(an, items, errors)
	var carc: Dictionary = an.get("carcass", {})
	var sl: Dictionary = an.get("salt_licks", {})
	for sp in sl.get("species", {}):
		var ld: Dictionary = sl["species"][sp]
		if not (an.get("species", {}) as Dictionary).has(sp):
			errors.append("animals.json salt_licks: unknown species '%s'" % sp)
		for k in ["draw_m", "stay_h"]:
			if float(ld.get(k, 0.0)) <= 0.0:
				errors.append("animals.json salt_licks %s: '%s' must be above 0" % [sp, k])
		if float(ld.get("per_day", -1.0)) < 0.0:
			errors.append("animals.json salt_licks %s: 'per_day' must be 0 or more" % sp)
	for sp in an.get("species", {}):
		var d: Dictionary = an["species"][sp]
		var w := "animals.json %s" % sp
		for k in ["hp", "walk", "run"]:
			if float(d.get(k, 0.0)) <= 0.0:
				errors.append("%s: '%s' must be above 0" % [w, k])
		if not ["open", "forest", "water", "shore", "coast", "hills", "island", "any"].has(d.get("habitat", "")):
			errors.append("%s: habitat must be open, forest, water, shore, coast, hills, island or any" % w)
		if d.has("hauls_out") and str(d.get("habitat", "")) != "coast":
			errors.append("%s: a species that hauls out lives on the coast (HaulOuts)" % w)
		if bool(d.get("charge", false)):
			for k in ["charge_m", "bite_m", "bite_s", "bite_damage", "flee_after_hits", "flee_hp"]:
				if not d.has(k):
					errors.append("%s: a charging species needs '%s'" % [w, k])
		if not carc.has(d.get("carcass", "")):
			errors.append("%s: unknown carcass '%s'" % [w, d.get("carcass", "")])
		if not ["fresh", "sea", "both", "lagoon"].has(str(d.get("waters", "fresh"))) or (d.has("waters") and d.get("habitat", "") != "water"):
			errors.append("%s: waters must be fresh, sea, both or lagoon, on a water species" % w)
		errors.append_array(ShoreLife.validate(sp, d))   # shore fish and hermit crabs
		if float(d.get("spawn_chance", 1.0)) <= 0.0 or float(d.get("spawn_chance", 1.0)) > 1.0:
			errors.append("%s: spawn_chance must be in (0, 1]" % w)
		if (d.get("active", []) as Array).size() != 2 or (d.get("size", []) as Array).size() != 3:
			errors.append("%s: needs active [from, to] and size [l, h, w]" % w)
		# Seabirds (Kyle, question 3510): months a species is about or lays in,
		# and what it leaves in the nest beside each egg.
		var lay: Dictionary = d.get("lays", {})
		# A water species gives its months per water instead (FishWaters:
		# {"fresh": [first, last], "sea": [first, last]}).
		var spans: Array = [lay.get("months", null)]
		var own: Variant = d.get("months", null)
		if own is Dictionary:
			spans.append_array((own as Dictionary).values())
		else:
			spans.append(own)
		for mo in spans:
			if mo != null and (not (mo is Array) or (mo as Array).size() != 2):
				errors.append("%s: months must be [first, last]" % w)
		for wi in lay.get("with", []):
			if not (wi is Array) or (wi as Array).size() != 2 or not items.has(str(wi[0])):
				errors.append("%s: lays with must be [item, count] of known items" % w)
		if d.has("fish_run"):
			errors.append_array(FishRuns.validate(sp, d["fish_run"]))   # the eels' run (FishRuns)
	errors.append_array(WildFliers.validate(an.get("species", {}), an))
	# Game and fish stocks (WildStocks, question 2210): each species in one group at most.
	var stocks: Dictionary = an.get("stocks", {})
	if float(stocks.get("cell_m", 0.0)) <= 0.0:
		errors.append("animals.json stocks: cell_m must be above 0")
	var grouped := {}
	for g in stocks.get("groups", {}):
		var gd: Dictionary = stocks["groups"][g]
		var w := "animals.json stocks %s" % g
		if float(gd.get("take", 0.0)) <= 0.0 or float(gd.get("recover_days", 0.0)) <= 0.0:
			errors.append("%s: take and recover_days must be above 0" % w)
		for sp in gd.get("species", []):
			if not an.get("species", {}).has(sp):
				errors.append("%s: unknown species '%s'" % [w, sp])
			elif grouped.has(sp):
				errors.append("%s: '%s' is already in group %s" % [w, sp, grouped[sp]])
			grouped[sp] = g
	for c in carc:
		var w := "animals.json carcass %s" % c
		if not items.has(carc[c].get("spoils_as", "")):
			errors.append("%s: spoils_as must be an item" % w)
		var steps: Array = carc[c].get("steps", [])
		if steps.is_empty():
			errors.append("%s: no steps" % w)
		for stp in steps:
			if int(stp.get("swings", 0)) < 1 or str(stp.get("verb", "")) == "":
				errors.append("%s: each step needs a verb and swings >= 1" % w)
			for g in stp.get("gives", []):
				if not items.has(str(g[0])) or int(g[1]) < 1:
					errors.append("%s: gives unknown item or count '%s'" % [w, str(g)])
	for k in ["damage_q_min", "sure_share", "far_chance", "moving_mult"]:
		if not an.get("hunting", {}).has(k):
			errors.append("animals.json hunting: missing '%s'" % k)
	for k in ["hand_damage", "hand_swing", "base", "per_kg", "max", "edge_bonus", "swing_s", "swing_per_kg", "swing_max"]:
		if not an.get("hunting", {}).get("improvised", {}).has(k):
			errors.append("animals.json hunting improvised: missing '%s'" % k)
	var sth: Dictionary = an.get("hunting", {}).get("sprint_thrust", {})
	if not sth.is_empty() and (float(sth.get("min_mps", 0.0)) <= 0.0 or float(sth.get("damage_mult", 0.0)) < 1.0
			or float(sth.get("recover_mult", 0.0)) < 1.0):
		errors.append("animals.json hunting sprint_thrust: min_mps above 0, damage_mult and recover_mult at least 1")
	var rd: Dictionary = an.get("raiders", {})
	for k in ["base_chance", "fire_m", "fire_mult", "player_m"]:
		if not rd.has(k):
			errors.append("animals.json raiders: missing '%s'" % k)
	if (rd.get("take", []) as Array).size() != 2:
		errors.append("animals.json raiders: take must be [min, max]")
	if float(rd.get("ground_mult", 1.0)) < 0.0 or float(rd.get("ground_first_m", 1.0)) <= 0.0:
		errors.append("animals.json raiders: ground_mult must be at least 0 and ground_first_m above 0")
	var lures: Dictionary = an.get("lures", {})
	for lid in lures:
		if not items.has(lid):
			errors.append("animals.json lures: unknown item '%s'" % lid)
		for tk in lures[lid].get("traps", []):
			if not (an.get("traps", {}) as Dictionary).has(tk):
				errors.append("animals.json lures %s: unknown trap '%s'" % [lid, tk])
		for key in ["mult", "adds"]:
			for sp in lures[lid].get(key, {}):
				if not (an.get("species", {}) as Dictionary).has(sp):
					errors.append("animals.json lures %s: unknown species '%s'" % [lid, sp])
	for sp in an.get("species", {}):
		var lays: Dictionary = an["species"][sp].get("lays", {})
		if not lays.is_empty() and (not items.has(str(lays.get("item", ""))) or float(lays.get("every_h", 0.0)) <= 0.0):
			errors.append("animals.json %s: lays needs a known item and every_h > 0" % sp)
	var hb: Dictionary = an.get("husbandry", {})
	for sp in hb.get("young", {}):
		var yi := str(hb["young"][sp].get("item", ""))
		if not (an.get("species", {}) as Dictionary).has(sp) or not items.has(yi) or str(items[yi].get("live", {}).get("species", "")) != sp:
			errors.append("animals.json husbandry young %s: needs a known species and a live item of that species" % sp)
	for sp in hb.get("live_items", {}):
		var li := str(hb["live_items"][sp])
		if not items.has(li) or str(items[li].get("live", {}).get("species", "")) != sp:
			errors.append("animals.json husbandry live_items %s: '%s' must be an item with live.species %s" % [sp, li, sp])
	for sp in hb.get("eats", {}):
		for f in hb["eats"][sp]:
			if not items.has(f):
				errors.append("animals.json husbandry eats %s: unknown item '%s'" % [sp, f])
	for f in hb.get("dog", {}).get("tames_with", []):
		if not items.has(f):
			errors.append("animals.json husbandry dog: unknown item '%s'" % f)
	for sp in hb.get("dog", {}).get("warns", []):
		if not (an.get("species", {}) as Dictionary).has(sp):
			errors.append("animals.json husbandry dog warns: unknown species '%s'" % sp)
	if not str(hb.get("dog", {}).get("fights", "defend")) in ["defend", "never", "any"]:
		errors.append("animals.json husbandry dog fights: must be defend, never or any (question 95509: defend)")
	for sp in hb.get("cattle", {}).get("species", []):
		if not (an.get("species", {}) as Dictionary).has(sp) or not (hb.get("eats", {}) as Dictionary).has(sp):
			errors.append("animals.json husbandry cattle: '%s' needs to be a known species with foods in eats" % sp)
	for k in ["tame_per_fed", "reach", "cattle_bred", "portion_mult"]:
		if hb.has("cattle") and float(hb["cattle"].get(k, 0.0)) <= 0.0:
			errors.append("animals.json husbandry cattle: %s must be above 0" % k)
	for k in ["halter_tame", "yoke_tame", "follow_m", "taut_m", "lose_m", "lead_mps", "lead_max", "tie_m", "hitch_m", "flock_per_fed"]:
		if float(hb.get("leading", {}).get(k, 0.0)) <= 0.0:
			errors.append("animals.json husbandry leading: %s must be above 0" % k)
	for sp in hb.get("leading", {}).get("flock", []):
		if not (hb.get("eats", {}) as Dictionary).has(sp):
			errors.append("animals.json husbandry leading flock: '%s' needs foods in eats" % sp)
	for k in ["tame", "loads", "full_mult"]:
		if float(hb.get("leading", {}).get("pack", {}).get(k, 0.0)) <= 0.0:
			errors.append("animals.json husbandry leading pack: %s must be above 0" % k)
	for it in Leading.GEAR:
		if not items.has(it):
			errors.append("animals.json husbandry leading: the '%s' item is missing" % it)
	for it in items:
		var ct: Dictionary = (items[it] as Dictionary).get("container", {}).get("haul", {}).get("cart", {})
		if ct.is_empty():
			continue
		if not items.has(Carts.WHEEL) or float(ct.get("step_m", 0.0)) <= 0.0 or int(ct.get("wheels", 0)) <= 0:
			errors.append("%s haul cart: needs a '%s' item, and wheels and step_m above 0" % [it, Carts.WHEEL])
		if float(ct.get("climb_m", 0.0)) < float(ct.get("step_m", 0.0)) or float((items[it]["container"]["haul"] as Dictionary).get("ground", {}).get("full_step", 0.0)) <= 0.0:
			errors.append("%s haul cart: climb_m must be at least step_m, and ground needs a full_step above 0" % it)
		for b in (ct.get("road", []) as Array) + (ct.get("mud", []) as Array):
			if BlockRegistry.state_of(str(b)) < 0:   # a block type (a plank floor has a state for every wood)
				errors.append("%s haul cart: unknown block '%s'" % [it, b])
	# Manure, milk and wool (Q138, Q333) and the compost heap (Q128).
	for sp in (hb.get("manure", {}) as Dictionary).get("manure_h", {}):
		if not (an.get("species", {}) as Dictionary).has(sp):
			errors.append("animals.json husbandry manure: unknown species '%s'" % sp)
	if not items.has("manure"):
		errors.append("animals.json husbandry manure: the 'manure' item is missing")
	for sp in (hb.get("milk", {}) as Dictionary).get("l_per_day", {}):
		if not (an.get("species", {}) as Dictionary).has(sp):
			errors.append("animals.json husbandry milk: unknown species '%s'" % sp)
	for sp in hb.get("wool", {}):
		if not (an.get("species", {}) as Dictionary).has(sp) or not items.has(str(hb["wool"][sp].get("item", ""))):
			errors.append("animals.json husbandry wool %s: needs a known species and item" % sp)
	if (hb.get("carried", {}).get("struggle_h", []) as Array).size() != 2:
		errors.append("animals.json husbandry carried: struggle_h must be [min, max]")
	for it in ((db.get("soil", {}) as Dictionary).get("compost", {}) as Dictionary).get("takes", {}):
		if not items.has(it):
			errors.append("soil.json compost takes: unknown item '%s'" % it)
	for it in ((db.get("soil", {}) as Dictionary).get("farming", {}) as Dictionary).get("fertilizers", {}):
		if not items.has(it):
			errors.append("soil.json farming fertilizers: unknown item '%s'" % it)
	# Three soil nutrients (Block, question 2211): every crop feeds on one of them.
	var nkeys: Array = ((db.get("soil", {}) as Dictionary).get("nutrients", {}) as Dictionary).get("keys", [])
	if nkeys.size() != 3:
		errors.append("soil.json nutrients: keys must name three nutrients")
	for sp in (db.get("plants", {}) as Dictionary).get("species", {}):
		var crop: Dictionary = db["plants"]["species"][sp].get("crop", {})
		if not crop.is_empty() and not nkeys.has(str(crop.get("feeds", ""))):
			errors.append("plants.json %s crop: feeds must be one of %s" % [sp, str(nkeys)])
		for nk in crop.get("fixes", {}):
			if not nkeys.has(str(nk)):
				errors.append("plants.json %s crop: fixes names an unknown nutrient '%s'" % [sp, nk])
	for tk in an.get("traps", {}):
		for sp in an["traps"][tk].get("live_young", []):
			if not hb.get("young", {}).has(sp):
				errors.append("animals.json traps %s: live_young species '%s' has no husbandry young" % [tk, sp])
		# Kept stones, bait groups and heavy-only species (the deadfall).
		for k in ["keeps", "bait"]:
			for iid in an["traps"][tk].get(k, []):
				if not items.has(iid):
					errors.append("animals.json traps %s %s: unknown item '%s'" % [tk, k, iid])
		var bgs: Dictionary = an["traps"][tk].get("baits", {})
		for g in bgs:
			for iid in bgs[g].get("items", []):
				if not items.has(iid):
					errors.append("animals.json traps %s baits %s: unknown item '%s'" % [tk, g, iid])
			for sp in bgs[g].get("draws", []):
				if not (an["traps"][tk].get("catch", {}) as Dictionary).has(sp):
					errors.append("animals.json traps %s baits %s: '%s' isn't in its catch" % [tk, g, sp])
		if an["traps"][tk].has("quality_mult") and (an["traps"][tk]["quality_mult"] as Array).size() != 2:
			errors.append("animals.json traps %s: quality_mult must be [least, most]" % tk)
		for sp in an["traps"][tk].get("heavy_species", []):
			if not (an["traps"][tk].get("catch", {}) as Dictionary).has(sp):
				errors.append("animals.json traps %s heavy_species: '%s' isn't in its catch" % [tk, sp])
	for sp in (an.get("drive_fences", {}) as Dictionary).get("turns", []):
		if not (an.get("species", {}) as Dictionary).has(sp):
			errors.append("animals.json drive_fences: unknown species '%s'" % sp)
	var dfc: Dictionary = an.get("drive_fences", {})
	for lk in ["only_driven", "live"]:
		for sp in dfc.get(lk, []):
			if not (dfc.get("turns", []) as Array).has(sp):
				errors.append("animals.json drive_fences %s: '%s' isn't in turns" % [lk, sp])
			elif lk == "only_driven" and not (an["traps"]["pit_cover"].get("catch", {}) as Dictionary).has(sp):
				errors.append("animals.json drive_fences only_driven: '%s' isn't in the pit_cover catch" % sp)
	var pit_take: Array = dfc.get("pit_take", [1, 1])
	if pit_take.size() != 2 or int(pit_take[0]) < 1 or int(pit_take[1]) < int(pit_take[0]):
		errors.append("animals.json drive_fences pit_take must be [min, max] with 1 <= min <= max")
	for sp in (dfc.get("herd", {}) as Dictionary).get("species", []):
		if not (dfc.get("turns", []) as Array).has(sp):
			errors.append("animals.json drive_fences herd: '%s' isn't in turns" % sp)
	# Animal AI pass D, F, G (Block, question 220).
	var spc: Dictionary = an.get("species", {})
	for sp in (an.get("beds", {}) as Dictionary).get("species", {}):
		if not spc.has(sp) or not str(an["beds"]["species"][sp]) in ["grass", "forest"]:
			errors.append("animals.json beds: '%s' must be a known species with grass or forest" % sp)
	for pr in an.get("predators", {}):
		if not spc.has(pr):
			errors.append("animals.json predators: unknown species '%s'" % pr)
		for k in ["prey", "catch"]:
			for sp in (an["predators"][pr].get(k, {}) as Dictionary):
				if not spc.has(sp):
					errors.append("animals.json predators %s %s: unknown species '%s'" % [pr, k, sp])
	for sp in ((an.get("stamina", {}) as Dictionary).get("run_s", {}) as Dictionary):
		if not spc.has(sp):
			errors.append("animals.json stamina run_s: unknown species '%s'" % sp)
	for k in ["look_m", "trap_mult", "raid_chance", "reach_m", "give_up_s"]:
		if not (an.get("walk_ins", {}) as Dictionary).has(k):
			errors.append("animals.json walk_ins: missing '%s'" % k)
	var scv: Dictionary = an.get("scavenge", {})   # Block, question 430
	for k in ["chance", "look_m", "player_m", "reach_m", "give_up_s", "carcass_eats", "take", "items"]:
		if not scv.has(k):
			errors.append("animals.json scavenge: missing '%s'" % k)
	for it in scv.get("items", []):
		if not items.has(it):
			errors.append("animals.json scavenge items: unknown item '%s'" % it)
	for it in items:
		var c: Dictionary = items[it].get("container", {})
		for k in ["raid_mult", "sealed_raid_mult"]:
			if c.has(k) and (float(c[k]) < 0.0 or float(c[k]) > 1.5):
				errors.append("items.json %s: container %s must be 0 to 1.5" % [it, k])


## Maps (data/maps.json): every tier names an item that stacks to 1.
static func _validate_maps(db: Dictionary, errors: Array[String]) -> void:
	var mp: Dictionary = db["maps"]
	var items: Dictionary = db["items"]
	for k in ["stroke_s", "move_cancel_m", "live_step_m", "hill_y", "forest_trees", "forest_radius_m", "trail_cols"]:
		if float(mp.get("settings", {}).get(k, 0.0)) <= 0.0:
			errors.append("maps.json settings: '%s' must be above 0" % k)
	if not str(mp.get("settings", {}).get("look", "carved")) in ["carved", "pixel"]:
		errors.append("maps.json settings: look must be carved or pixel")
	if (mp.get("player_colors", []) as Array).is_empty():
		errors.append("maps.json: player_colors is empty")
	for iid in mp.get("tiers", {}):
		var d: Dictionary = mp["tiers"][iid]
		var w := "maps.json tiers %s" % iid
		if not items.has(iid) or int(items[iid].get("stack", 1)) != 1:
			errors.append("%s: must be an item that stacks to 1" % w)
		var sm: Array = d.get("side_m", [])
		if sm.size() != 2 or float(sm[0]) <= 0.0 or float(sm[1]) < float(sm[0]):
			errors.append("%s: side_m must be [low, high] metres, low > 0" % w)
		for k in ["cells", "pages", "sight_m", "strokes", "tier"]:
			if float(d.get(k, 0.0)) <= 0.0:
				errors.append("%s: '%s' must be above 0" % [w, k])
		for r in d.get("records", []):
			if not r in ["water", "rock", "hills", "forest", "marks", "trails"]:
				errors.append("%s: unknown record '%s'" % [w, r])
		for n in d.get("needs", []):
			if not CRAFT_TOOLS.has(n):
				errors.append("%s: needs '%s' is not a crafting action" % [w, n])
		if d.has("wear"):
			var wr: Dictionary = d["wear"]
			if float(wr.get("q_per_day", 0.0)) <= 0.0 or float(wr.get("floor", -1.0)) < 0.0:
				errors.append("%s: wear needs q_per_day above 0 and floor 0 or more" % w)
			if not d.has("touch"):
				errors.append("%s: a map that wears needs a touch-up (touch)" % w)
		if d.has("touch"):
			var tc: Dictionary = d["touch"]
			if int(tc.get("strokes", 0)) <= 0:
				errors.append("%s: touch strokes must be above 0" % w)
			for n in tc.get("needs", []):
				if not CRAFT_TOOLS.has(n):
					errors.append("%s: touch needs '%s' is not a crafting action" % [w, n])
		if float(d.get("death_q_loss", 0.0)) < 0.0:
			errors.append("%s: death_q_loss can't be below 0" % w)
		if int(d.get("signs", 0)) <= 0:
			errors.append("%s: 'signs' (hand signs a page holds) must be above 0" % w)
	for sid in mp.get("signs", {}):
		var rows: Array = mp["signs"][sid].get("px", [])
		if rows.is_empty() or rows.size() > 11 or str(mp["signs"][sid].get("name", "")) == "":
			errors.append("maps.json signs %s: needs a name and 1 to 11 rows of pixels" % sid)
		for row in rows:
			if str(row).length() != 11:
				errors.append("maps.json signs %s: every row is 11 characters (# ink, o accent, . bare)" % sid)
				break
	for kind in mp.get("marks", {}):
		if not (mp.get("signs", {}) as Dictionary).has(str(mp["marks"][kind])):
			errors.append("maps.json marks %s: '%s' is not a sign" % [kind, mp["marks"][kind]])
	var autos: Dictionary = (mp.get("settings", {}) as Dictionary).get("auto_signs", {})
	for kind in autos:
		if not (mp.get("signs", {}) as Dictionary).has(str(autos[kind].get("icon", ""))) or str(autos[kind].get("name", "")) == "":
			errors.append("maps.json settings auto_signs %s: needs a name and an icon that is a sign" % kind)


## Ambient sound (data/sound.json): every named sound file exists and the
## levels are in range.
static func _validate_sound(db: Dictionary, errors: Array[String]) -> void:
	var sd: Dictionary = db["sound"]
	var files: Array = []
	for sec in ["wind", "water", "birds", "owls", "fire", "rain", "thunder", "leaves"]:
		if not sd.has(sec):
			errors.append("sound.json: missing section '%s'" % sec)
			continue
		var d: Dictionary = sd[sec]
		for k in d:
			if String(k).ends_with("file"):
				files.append(d[k])
			elif String(k).ends_with("files"):
				files.append_array(d[k])
	var cv: Dictionary = sd.get("cave", {})
	if cv.is_empty():
		errors.append("sound.json: missing section 'cave'")
	else:
		var dr: Dictionary = cv.get("drips", {})
		files.append(cv.get("air_file", ""))
		files.append(dr.get("pool_file", ""))
		files.append_array(dr.get("files", []))
		if float(cv.get("full_sky", 0.0)) <= float(cv.get("deep_sky", 1.0)):
			errors.append("sound.json cave: full_sky must be above deep_sky")
		var ps: Array = dr.get("period_s", [])
		var dm: Array = dr.get("distance_m", [])
		if ps.size() != 2 or float(ps[0]) <= 0.0 or float(ps[1]) < float(ps[0]) or dm.size() != 2 or float(dm[1]) < float(dm[0]):
			errors.append("sound.json cave drips: period_s and distance_m must be [low, high] above 0")
		var ec: Dictionary = cv.get("echo", {})
		if float(ec.get("large_m", 0.0)) <= float(ec.get("small_m", 0.0)):
			errors.append("sound.json cave echo: large_m must be above small_m")
		for k in ["wet", "room", "damping"]:
			var pr: Array = ec.get(k, [])
			if pr.size() != 2 or float(pr[0]) < 0.0 or float(pr[0]) > 1.0 or float(pr[1]) < 0.0 or float(pr[1]) > 1.0:
				errors.append("sound.json cave echo: %s must be two values 0 to 1" % k)
	for f in files:
		if not ResourceLoader.exists("res://assets/sounds/ambient/%s.wav" % f):
			errors.append("sound.json: no sound file assets/sounds/ambient/%s.wav" % f)
	var w: Dictionary = sd.get("wind", {})
	for cls in ["none", "covered", "partial", "shelter", "solid_shelter"]:
		var v := float(w.get("structure", {}).get(cls, -1.0))
		if v < 0.0 or v > 1.0:
			errors.append("sound.json wind: structure share for '%s' must be 0 to 1" % cls)
	var rn: Dictionary = sd.get("rain", {})
	if float(rn.get("heavy_full", 0.0)) <= float(rn.get("heavy_from", 0.0)):
		errors.append("sound.json rain: heavy_full must be above heavy_from")
	for cls in ["none", "covered", "partial", "shelter", "solid_shelter"]:
		var v := float(rn.get("roof", {}).get(cls, -1.0))
		if v < 0.0 or v > 1.0:
			errors.append("sound.json rain: roof share for '%s' must be 0 to 1" % cls)
	var th: Dictionary = sd.get("thunder", {})
	if float(th.get("speed_ms", 0.0)) <= 0.0 or float(th.get("near_m", 0.0)) <= 0.0 or float(th.get("full_m", 0.0)) <= 0.0:
		errors.append("sound.json thunder: speed_ms, near_m and full_m must be above 0")
	if (th.get("near_files", []) as Array).is_empty() or (th.get("far_files", []) as Array).is_empty():
		errors.append("sound.json thunder: near_files and far_files need at least one sound each")
	if float(sd.get("leaves", {}).get("full_ms", 0.0)) <= 0.0:
		errors.append("sound.json leaves: full_ms must be above 0")
	var wt: Dictionary = sd.get("water", {})
	if float(wt.get("far_m", 0.0)) <= float(wt.get("near_m", 0.0)):
		errors.append("sound.json water: far_m must be above near_m")
	for st in sd.get("fire", {}).get("stage_gain", {}):
		if not FIRE_STAGES.has(st):
			errors.append("sound.json fire: unknown stage '%s'" % st)


## World lighting (data/lighting.json): sections present, keys in rising
## sun elevation with every colour and number, a moon cycle above zero.
static func _validate_lighting(db: Dictionary, errors: Array[String]) -> void:
	var lt: Dictionary = db["lighting"]
	for sec in ["sun", "moon", "night", "fog", "keys", "agx", "sky_share", "bounce", "ssao", "dreary"]:
		if not lt.has(sec):
			errors.append("lighting.json: missing section '%s'" % sec)
			return
	for k in ["latitude_deg", "declination_deg", "noon_hour"]:
		if not lt["sun"].has(k):
			errors.append("lighting.json sun: missing '%s'" % k)
	var split_deg := float(lt["sun"].get("one_split_below_deg", 5.0))
	if split_deg < 0.0 or split_deg > 90.0:
		errors.append("lighting.json sun: one_split_below_deg must be 0 to 90")
	if float(lt["moon"].get("cycle_days", 0.0)) <= 0.0:
		errors.append("lighting.json moon: cycle_days must be above 0")
	if float(lt["fog"].get("min_view_m", 0.0)) <= 0.0:
		errors.append("lighting.json fog: min_view_m must be above 0")
	DrearyDays.validate(lt, errors)
	for k: String in ["haze", "fog_cut", "ambient_cut"]:
		if not (lt.get("rain", {}) as Dictionary).has(k):
			errors.append("lighting.json rain: missing '%s'" % k)
	for k in ["white", "contrast", "saturation"]:
		if float(lt["agx"].get(k, 0.0)) <= 0.0:
			errors.append("lighting.json agx: %s must be above 0" % k)
	for k in ["radius_m", "intensity", "power"]:
		if float(lt["ssao"].get(k, 0.0)) <= 0.0:
			errors.append("lighting.json ssao: %s must be above 0" % k)
	if float(lt["sky_share"]) < 0.0 or float(lt["sky_share"]) > 0.9:
		errors.append("lighting.json: sky_share must be 0 to 0.9")
	if not (lt["bounce"] is Array and (lt["bounce"] as Array).size() == 3):
		errors.append("lighting.json: bounce must be 3 numbers")
	var keys: Array = lt["keys"]
	if keys.size() < 2:
		errors.append("lighting.json: needs at least 2 keys")
	var last := -INF
	for key in keys:
		var e := float(key.get("elev", NAN))
		if is_nan(e) or e <= last:
			errors.append("lighting.json keys: 'elev' must rise from key to key")
		last = e
		for c in ["sky_top", "sky_horizon", "ground", "sun", "ambient", "fog"]:
			if not (key.get(c) is Array and (key[c] as Array).size() == 3):
				errors.append("lighting.json key %s: '%s' must be 3 numbers" % [str(e), c])
		for f in ["sun_energy", "ambient_energy", "fog_energy", "stars"]:
			if not key.has(f):
				errors.append("lighting.json key %s: missing '%s'" % [str(e), f])
	var uw: Dictionary = lt.get("under_water", {})
	for k: String in ["min_light", "bed_light", "bed_light_to_m", "silt", "shafts", "ease_s"]:
		if not uw.has(k):
			errors.append("lighting.json under_water: missing '%s'" % k)
	for kind: String in ["still", "river", "sea"]:
		var wk: Dictionary = uw.get(kind, {})
		if not (wk.get("colour") is Array and (wk["colour"] as Array).size() == 3):
			errors.append("lighting.json under_water %s: 'colour' must be 3 numbers" % kind)
		if float(wk.get("sight_m", 0.0)) < 1.0 or float(wk.get("dim_per_m", -1.0)) < 0.0:
			errors.append("lighting.json under_water %s: sight_m must be at least 1 and dim_per_m not below 0" % kind)
	var rv: Dictionary = uw.get("river", {})
	if float(rv.get("full_mps", 0.0)) <= float(rv.get("still_mps", 0.0)):
		errors.append("lighting.json under_water river: full_mps must be above still_mps")
	var ey: Dictionary = lt.get("eyes", {})
	if float(ey.get("max_boost", 0.0)) < 1.0:
		errors.append("lighting.json eyes: max_boost must be at least 1")
	for k in ["full_light", "dark_s", "light_s", "local_light", "open"]:
		if not ey.has(k):
			errors.append("lighting.json eyes: missing '%s'" % k)
	var mh: Array = lt["fog"].get("mist_hours", [])
	if mh.size() != 3 or not (float(mh[0]) < float(mh[1]) and float(mh[1]) < float(mh[2])):
		errors.append("lighting.json fog: mist_hours must be 3 rising hours")


## Threshing floors and crushing stones (Pounding; survival.json "pounding"):
## every tool, base and output item is a real item.
static func _validate_pounding(db: Dictionary, errors: Array[String]) -> void:
	var items: Dictionary = db["items"]
	var pc: Dictionary = (db["survival"] as Dictionary).get("pounding", {})
	var keys := []
	for kind in ["threshing_floor", "crushing_stone", "saddle_quern"]:
		if not pc.has(kind):
			errors.append("survival.json pounding: no '%s'" % kind)
			continue
		var k: Dictionary = pc[kind]
		for b in k.get("bases", []):
			if not items.has(b):
				errors.append("survival.json pounding %s base '%s': not an item" % [kind, b])
		if k.has("item") and not items.has(k["item"]):
			errors.append("survival.json pounding %s item '%s': not an item" % [kind, k["item"]])
		for st in k.get("steps", {}):
			var sc: Dictionary = k["steps"][st]
			keys.append(str(sc.get("key", "")))
			for t in sc.get("tools", {}):
				if not items.has(t):
					errors.append("survival.json pounding %s %s tool '%s': not an item" % [kind, st, t])
	for iid in items:
		for key in keys:
			var hw = items[iid].get(key, null)
			if hw == null:
				continue
			if not hw is Dictionary or not items.has(str(hw.get("item", ""))):
				errors.append("items.json %s %s: 'item' must be an item" % [iid, key])
				continue
			for x in hw.get("also", {}):
				if not items.has(x):
					errors.append("items.json %s %s also '%s': not an item" % [iid, key, x])


## Berry juice (Juicing): each mash names a liquid that exists and a pulp item
## that exists, and every strainer is an item.
static func _validate_juicing(db: Dictionary, errors: Array[String]) -> void:
	var items: Dictionary = db["items"]
	var liquids: Dictionary = (db["survival"]["hydration"] as Dictionary).get("liquids", {})
	for iid in items:
		var h: Dictionary = (items[iid] as Dictionary).get("strains_into", {})
		if h.is_empty():
			continue
		if not liquids.has(str(h.get("liquid", ""))):
			errors.append("items.json %s: strains_into liquid '%s' is not a hydration liquid" % [iid, h.get("liquid", "")])
		var pulp := str(h.get("pulp", ""))
		if pulp != "" and not items.has(pulp):
			errors.append("items.json %s: strains_into pulp '%s' is not an item" % [iid, pulp])
	for lk in liquids:
		var honeyed := str((liquids[lk] as Dictionary).get("honey_into", "")) if liquids[lk] is Dictionary else ""
		if honeyed != "" and not liquids.has(honeyed):
			errors.append("survival.json hydration liquids %s: honey_into '%s' is not a liquid" % [lk, honeyed])
		var into := str((liquids[lk] as Dictionary).get("ferments_into", "")) if liquids[lk] is Dictionary else ""
		if into != "" and not liquids.has(into):
			errors.append("survival.json hydration liquids %s: ferments_into '%s' is not a liquid" % [lk, into])
	for it in (db["survival"] as Dictionary).get("juicing", {}).get("strainers", {}):
		if not items.has(it):
			errors.append("survival.json juicing: strainer '%s' is not an item" % it)
	var dyes: Dictionary = (db["survival"] as Dictionary).get("dyes", {})
	for lk in liquids:
		var dye := str((liquids[lk] as Dictionary).get("dye", "")) if liquids[lk] is Dictionary else ""
		if dye != "" and not (dyes.get("colours", {}) as Dictionary).has(dye):
			errors.append("survival.json hydration liquids %s: dye '%s' is not a colour in dyes" % [lk, dye])


static func _validate_survival(sv: Dictionary, errors: Array[String]) -> void:
	for sec in SURVIVAL_SECTIONS:
		if not sv.has(sec):
			errors.append("survival: missing section '%s'" % sec)
			return
	var dry_stone: Dictionary = sv.get("dry_stone", {})
	if float(dry_stone.get("fit_s", 0.0)) <= 0.0:
		errors.append("survival dry_stone: missing fit_s above 0")
	var cordage: Dictionary = sv.get("cordage", {})
	if float(cordage.get("ref_tensile", 0.0)) <= 0.0:
		errors.append("survival cordage: ref_tensile must be above 0")
	var need := {
		"equipment": ["q_floor", "treated_keep", "down_mult", "down_wet_keep", "wool_mult", "wool_wet_keep", "worn_out_keep", "active_mult", "wet_mult", "full_mult", "reach_m"],
		"climate": ["night_min_c", "day_max_c", "coldest_hour", "warmest_hour"],
		"body": ["normal_c", "comfort_c", "cool_per_c_hour", "warm_per_hour", "warm_per_c_hour", "warm_max_per_hour", "exertion_heat_per_hour", "shiver_below",
			"shiver_heat_per_hour", "sleep_comfort_penalty_c", "fatal_below", "stages", "hot"],
		"wetness": ["soaked_depth_m", "soak_per_hour", "dry_base_per_hour", "dry_per_c_hour", "comfort_penalty_c", "stages"],
		"hydration": ["start", "drain_per_hour", "exertion_drain_per_hour", "sleep_mult", "sip_amount", "sip_seconds",
			"fatal_hours_at_zero", "stages"],
		"nutrition": ["start_kcal", "max_kcal", "burn_per_hour", "exertion_burn_per_hour", "shiver_burn_per_hour",
			"stomach_size", "digest_per_hour", "eat_hold_s", "eat_cue_s", "eat_next_s", "fatal_hours_starving", "group_start", "group_fade_per_hour", "group_low",
			"groups", "stages"],
		"fatigue": ["start_awake", "exertion_extra_per_hour", "full_rest_hours", "full_rest_floor_h", "min_to_sleep", "sleep_min_core_c",
			"wake_below_core_c", "collapse_hours", "sleep_time_scale", "stages"],
		"activity": ["work", "work_minutes", "walk", "sprint", "walk_above_mps", "sprint_above_mps"],
		"respawn": ["hydration", "kcal", "groups", "awake", "camp_radius_m", "camp_fire_up_m", "camp_roof_m", "remains_fade_days"],
		"water": ["river_mps", "stream_mps", "swim_mps", "swim_up_mps", "float_mps", "chest_m", "wading_push", "climb_out_m", "climb_from_m", "fill_minutes", "max_fills_per_step", "breath_minutes", "breath_recover_minutes", "drown_minutes", "float_categories", "float_step_minutes", "water_c", "cold", "skin_c", "cool_per_c_hour", "unsafe", "power", "dams", "races"],
		"health": ["start", "recover_per_hour", "stages", "normal_name"],
		"shelter": ["ceiling_max_m", "room_max_m", "heat_easy_m", "openings_max", "blocks_per_opening", "thick_share", "solid_min", "covered_c",
			"partial_c", "shelter_c", "solid_c", "opening_cost", "fire_boost", "warm_hours", "cool_hours", "quality_min", "quality_max", "green_mult"],
		"spoilage": ["ref_c", "double_per_c", "freeze_c", "frozen_mult", "min_mult", "max_mult", "sun_mult", "sun_from_hour",
			"sun_to_hour", "auto_stack_within", "health_loss", "kcal_loss", "boiled_q_loss", "rotten_item"],
	}
	for sec in need:
		for k in need[sec]:
			if not (sv[sec] as Dictionary).has(k):
				errors.append("survival %s: missing '%s'" % [sec, k])
			elif sec == "equipment":
				var value = sv[sec][k]
				if not (value is float or value is int) or float(value) < 0.0 or (k == "reach_m" and float(value) <= 0.0) or ((k.ends_with("_keep") or k == "q_floor") and float(value) > 1.0):
					errors.append("survival equipment: invalid '%s'" % k)
	for k in ["check_minutes", "min_mps", "max_mps", "full_slope", "still_mps", "max_cols", "max_mouths"]:   # WaterRaces
		if float(((sv["water"] as Dictionary).get("races", {}) as Dictionary).get(k, 0.0)) <= 0.0:
			errors.append("survival water races: '%s' must be above 0" % k)
	var sub_need := {
		"cellar": ["depth_m", "radius_m", "doors_max", "earth_c", "share_min", "share_max"],
		"store_room": ["even_share", "sunk_share", "raid_mult", "heat_share"],
		"smokehouse": ["min_m", "max_m", "ceiling_max_m", "firebox_m", "speed_mult", "hang_mult", "per_block", "hang_max", "smoke_health_per_hour"],
	}
	var cw: Dictionary = (sv["water"] as Dictionary).get("cold", {})   # ColdWater (Kyle, questions 93721 to 93724)
	var cw_need := {"sea": ["lag_share", "swing", "min_c", "max_c"], "fresh": ["lag_share", "swing", "min_c", "max_c"],
		"shock": ["below_c", "full_c", "minutes", "breath_cut"],
		"tire": ["below_c", "full_c", "minutes_cold", "minutes_warm", "recover_minutes", "slow_from", "slow_mult", "no_climb"],
		"clothes": ["keep_per_c", "keep_max", "free_kg", "slow_per_kg", "slow_max"]}
	if not cw.has("in_m"):
		errors.append("survival water.cold: missing 'in_m'")
	for sub in cw_need:
		for k in cw_need[sub]:
			if not (cw.get(sub, {}) as Dictionary).has(k):
				errors.append("survival water.cold.%s: missing '%s'" % [sub, k])
	var pk: Dictionary = (sv["spoilage"] as Dictionary).get("pickling", {})   # Pickling (question 612)
	for k in ["jar_items", "brine_l", "l_per_portion", "jar_mult", "soak_h", "soak_l", "pickled_mult", "never"]:
		if not pk.has(k):
			errors.append("survival spoilage.pickling: missing '%s'" % k)
	var sk: Dictionary = (sv["spoilage"] as Dictionary).get("salting", {})   # Salting (question 2012)
	for k in ["food_items", "hides_rot_into", "food_g_per_kg", "hide_g_per_kg", "food_mult", "hide_mult", "seconds", "eat_kcal_bonus", "eat_heal"]:
		if not sk.has(k):
			errors.append("survival spoilage.salting: missing '%s'" % k)
	var bj: Dictionary = sk.get("jar", {})   # BrineJars (question 2012 (b))
	for k in ["brine_l", "l_per_portion", "jar_mult", "soak_h", "soak_l"]:
		if not bj.has(k):
			errors.append("survival spoilage.salting.jar: missing '%s'" % k)
	var sn: Dictionary = (sv["spoilage"] as Dictionary).get("snow_store", {})   # ColdStores (question 4303)
	for k in ["min_lying_cm", "hand_kg", "spade_kg", "max_kg", "pack_s", "snow_c", "melt_kg_per_deg_h", "spades", "never"]:
		if not sn.has(k):
			errors.append("survival spoilage.snow_store: missing '%s'" % k)
	var dp: Dictionary = (sv["spoilage"] as Dictionary).get("damp", {})   # DampStores (question 4301)
	for k in ["damp_depth_m", "rain_min", "moulds_mult", "keep_mult", "moulds", "keeps"]:
		if not dp.has(k):
			errors.append("survival spoilage.damp: missing '%s'" % k)
	for sub in sub_need:
		var sd: Dictionary = (sv["shelter"] as Dictionary).get(sub, {})
		for k in sub_need[sub]:
			if not sd.has(k):
				errors.append("survival shelter.%s: missing '%s'" % [sub, k])
	var c: Dictionary = sv["climate"]
	if float(c.get("night_min_c", 0)) > float(c.get("day_max_c", 0)):
		errors.append("survival climate: night_min_c is above day_max_c")
	if absf(float(c.get("warmest_hour", 0)) - float(c.get("coldest_hour", 0))) < 1.0:
		errors.append("survival climate: warmest_hour and coldest_hour must differ")
	# Stage lists must be ordered from mild to severe.
	for sec in ["body", "hydration", "nutrition", "health"]:
		var last := INF
		for st in sv[sec].get("stages", []):
			if float(st.get("below", INF)) >= last:
				errors.append("survival %s: stages must have falling 'below' values" % sec)
			last = float(st.get("below", INF))
	for sec in ["wetness", "fatigue"]:
		var last := -INF
		for st in sv[sec].get("stages", []):
			if float(st.get("above", -INF)) <= last:
				errors.append("survival %s: stages must have rising 'above' values" % sec)
			last = float(st.get("above", -INF))
	for g in sv["nutrition"].get("groups", {}):
		if not FOOD_KEYS.has(g):
			errors.append("survival nutrition: group '%s' is not a food key" % g)
	# Liquids that sour (Souring) name a liquid they turn into.
	var liq: Dictionary = sv["hydration"].get("liquids", {})
	for lk in liq:
		if not liq[lk] is Dictionary or not (liq[lk] as Dictionary).has("sour_h"):
			continue
		if float(liq[lk]["sour_h"]) <= 0.0 or not liq.has(str(liq[lk].get("sours_into", ""))):
			errors.append("survival hydration liquids.%s: sour_h must be > 0 and sours_into a liquid" % lk)
	# Milk and what it becomes (Dairy, question 420).
	for lk in liq:
		var dd: Dictionary = (liq[lk] as Dictionary).get("dairy", {}) if liq[lk] is Dictionary else {}
		if dd.is_empty():
			continue
		if float(dd.get("turns_h", 0.0)) <= 0.0 or not liq.has(str(dd.get("turns_into", ""))):
			errors.append("survival hydration liquids.%s dairy: turns_h must be > 0 and turns_into a liquid" % lk)
		if dd.has("curdles_into") and not liq.has(str(dd["curdles_into"])):
			errors.append("survival hydration liquids.%s dairy: curdles_into '%s' is not a liquid" % [lk, dd["curdles_into"]])
		var sd: Dictionary = dd.get("strains", {})
		if not sd.is_empty() and (str(sd.get("item", "")) == "" or not liq.has(str(sd.get("whey", ""))) or float(sd.get("per_l", 0.0)) <= 0.0):
			errors.append("survival hydration liquids.%s dairy strains: needs an item, per_l > 0 and a whey liquid" % lk)   # the smoke test checks the item exists


## data/recipes.json "choices" (CraftChoices): group names in order, and
## overrides that name real recipes and listed groups.
static func _validate_choices(db: Dictionary, errors: Array[String]) -> void:
	var ch: Dictionary = db["choices"]
	var groups: Array = ch.get("groups", [])
	if groups.is_empty():
		errors.append("recipes.json: choices needs 'groups' (the goals, in order)")
	for k in ["goal_min", "filter_min"]:
		if int(ch.get(k, 0)) < 1:
			errors.append("recipes.json: choices needs '%s' of at least 1" % k)
	for k in ["near_piles_m", "again_h", "again_m"]:
		if float(ch.get(k, 0.0)) <= 0.0:
			errors.append("recipes.json: choices needs '%s' above 0" % k)
	var over: Dictionary = ch.get("group_of", {})
	for rid in over:
		if not (db["recipes"] as Dictionary).has(rid):
			errors.append("recipes.json: choices group_of names unknown recipe '%s'" % rid)
		if not groups.has(over[rid]):
			errors.append("recipes.json: choices group_of '%s' uses '%s', which isn't in groups" % [rid, over[rid]])
	# CraftOrder's items: what holds a melt, and what code-given items wait for.
	var named: Array = (ch.get("casting_after", []) as Array).duplicate()
	var after: Dictionary = ch.get("given_after", {})
	for id in after:
		named.append(id)
		named.append_array(after[id])
	for id in named:
		if not (db["items"] as Dictionary).has(str(id)):
			errors.append("recipes.json: choices casting_after/given_after names unknown item '%s'" % id)


static func _validate_recipe(rid: String, r: Dictionary, db: Dictionary, errors: Array[String]) -> void:
	var items: Dictionary = db["items"]
	var w := "recipe " + rid
	for k in ["name", "input", "output", "kind", "tool", "surfaces", "parts"]:
		if not r.has(k):
			errors.append("%s: missing '%s'" % [w, k])
			return
	if not r.has("stages") and not r.has("seconds"):
		errors.append("%s: missing 'seconds'" % w)
		return
	if not items.has(r["input"]) or not items.has(r["output"]):
		errors.append("%s: unknown input or output item" % w)
		return
	if not RECIPE_KINDS.has(r["kind"]):
		errors.append("%s: kind must be pattern, steps or repair" % w)
	if not CRAFT_TOOLS.has(r["tool"]):
		errors.append("%s: tool must be one of %s" % [w, str(CRAFT_TOOLS)])
	for sf in r["surfaces"]:
		if not (db["surfaces"] as Dictionary).has(sf):
			errors.append("%s: unknown surface '%s'" % [w, sf])
	for x in r.get("extras", {}):
		if not items.has(x):
			errors.append("%s: unknown extra item '%s'" % [w, x])
	var used := (r.get("extras", {}) as Dictionary).duplicate()
	if r.has("stages"):
		if not r["kind"] in ["steps", "repair"] or (r["stages"] as Array).is_empty() or r.has("extras"):
			errors.append("%s: 'stages' is for steps and repair recipes, needs at least one stage and replaces 'extras'" % w)
		for i in (r["stages"] as Array).size():
			var sg: Dictionary = r["stages"][i]
			if str(sg.get("verb", "")) == "" or not CRAFT_TOOLS.has(sg.get("tool", "?")) or int(sg.get("hits", 0)) < 1 or float(sg.get("seconds", 0.0)) <= 0.0:
				errors.append("%s: stage %d needs a verb, a tool (one of %s), hits >= 1 and seconds > 0" % [w, i + 1, str(CRAFT_TOOLS)])
			if bool(sg.get("optional", false)) and (sg.get("uses", {}) as Dictionary).is_empty() and str(sg.get("tool", "")) == "":
				errors.append("%s: stage %d is optional, so it must use something or a tool" % [w, i + 1])
			if sg.has("glue") and (float(sg["glue"]) <= 1.0 or float(sg["glue"]) > 1.2):
				errors.append("%s: stage %d glue must be a modifier above 1 (at most 1.2)" % [w, i + 1])
			if bool(sg.get("unless_glued", false)) and not (r["stages"] as Array).slice(0, i).any(func(x) -> bool: return (x as Dictionary).has("glue")):
				errors.append("%s: stage %d is needed unless glued, so an earlier stage must glue" % [w, i + 1])   # the stone knife (Block, 2026-12-25)
			for alt in sg.get("alt", []):
				for x in alt.get("uses", {}):
					if not items.has(x) and not (LiquidUses.litres_per_use(str(x)) > 0.0):
						errors.append("%s: stage %d alt uses unknown item '%s'" % [w, i + 1, x])
				if alt.has("glue") and (float(alt["glue"]) <= 1.0 or float(alt["glue"]) > 1.2):
					errors.append("%s: stage %d alt glue must be a modifier above 1 (at most 1.2)" % [w, i + 1])
				if alt.has("bonus") and (not (alt["bonus"] is Array) or (alt["bonus"] as Array).size() != 2 or float(alt["bonus"][1]) <= 1.0 or float(alt["bonus"][1]) > 1.1):
					errors.append("%s: stage %d alt bonus must be [label, modifier above 1, at most 1.1]" % [w, i + 1])
			for x in sg.get("uses", {}):
				if not items.has(x):
					errors.append("%s: stage %d uses unknown item '%s'" % [w, i + 1, x])
				used[x] = int(used.get(x, 0)) + int(sg["uses"][x])
	if r.has("replace_part"):
		var roles := []
		for p in items[r["output"]].get("parts", []):
			roles.append(p["role"])
		if r["kind"] != "repair" or not roles.has(r["replace_part"]) or (r.get("extras", {}) as Dictionary).is_empty():
			errors.append("%s: replace_part needs a repair recipe, a role of %s and an extra item to put in" % [w, r["output"]])
	if r["kind"] == "repair":
		if r["input"] != r["output"] or not items[r["input"]].has("durability"):
			errors.append("%s: a repair recipe's input and output are the same tool, one with durability" % w)
		if float(r.get("quality_loss", -1.0)) < 0.0 or float(r.get("quality_loss", 1.0)) >= 1.0:
			errors.append("%s: repair needs quality_loss from 0 to below 1" % w)
	var out_parts: Array = items[r["output"]].get("parts", [])
	if r["kind"] != "repair" and (r["parts"] as Array).size() != out_parts.size():
		errors.append("%s: needs one 'parts' source per part of %s" % [w, r["output"]])
	for p in r["parts"]:
		var src: String = p.get("from", "")
		if src != "input" and not used.has(src):
			errors.append("%s: part source '%s' is neither input nor an item the recipe uses" % [w, src])
	if r["kind"] == "weave":
		errors.append_array(Weaving.validate(w, r))
	if r["kind"] == "coil":
		errors.append_array(Coiling.validate(w, r))
	if r["kind"] != "pattern" and r["kind"] != "weave" and r["kind"] != "coil" and not r.has("stages") and int(r.get("hits", 0)) < 1:
		errors.append("%s: steps and repair recipes need hits >= 1" % w)
	for k in r.get("also", {}):
		if not (db["items"] as Dictionary).has(k) or int(r["also"][k]) < 1:
			errors.append("%s: 'also' must name items with a count >= 1" % w)
	if r.has("flaws") and (r["kind"] != "pattern" or (r["flaws"] as Array).size() != 2 or int(r["flaws"][0]) < 0 or int(r["flaws"][1]) < int(r["flaws"][0])):
		errors.append("%s: flaws must be [fewest, most] on a pattern recipe" % w)
	if r["kind"] == "pattern":
		var b: Dictionary = (db["blanks"] as Dictionary).get(r.get("blank", ""), {})
		if b.is_empty():
			errors.append("%s: unknown blank '%s'" % [w, r.get("blank", "")])
			return
		var rows: Array = b["rows"]
		var pat: Array = r.get("pattern", [])
		if pat.size() != rows.size():
			errors.append("%s: pattern has %d rows, blank has %d" % [w, pat.size(), rows.size()])
			return
		var keep := 0
		var remove := 0
		for y in rows.size():
			if (pat[y] as String).length() != (rows[y] as String).length():
				errors.append("%s: pattern row %d length differs from the blank" % [w, y])
				return
			for x in (rows[y] as String).length():
				var pc: String = (pat[y] as String)[x]
				var bc: String = (rows[y] as String)[x]
				if pc == "#" and bc != "#":
					errors.append("%s: outline cell %d,%d is outside the blank" % [w, x, y])
				elif pc == "#":
					keep += 1
				elif bc == "#":
					remove += 1
		if keep == 0 or remove == 0:
			errors.append("%s: pattern must keep some cells and remove some" % w)


static func _validate_item(iid: String, d: Dictionary, db: Dictionary, errors: Array[String]) -> void:
	var materials: Dictionary = db["materials"]
	var conditions: Dictionary = db["conditions"]
	var roles: Dictionary = db["roles"]
	var stages: Dictionary = db["stages"]
	var _err := func(where: String, what: String) -> void:
		errors.append("%s: %s" % [where, what])
	var w := "item " + iid
	for k in ["name", "category", "weight", "stack"]:
		if not d.has(k):
			_err.call(w, "missing '%s'" % k)
	if not CATEGORIES.has(d.get("category", "")):
		_err.call(w, "unknown category '%s'" % d.get("category", ""))
	if d.has("material") and not materials.has(d["material"]):
		_err.call(w, "unknown material '%s'" % d["material"])
	if d.get("category", "") == "tool" and int(d.get("durability", 0)) < 1:
		_err.call(w, "tools need a durability (uses at quality 50)")
	if int(d.get("stack", 1)) < 1:
		_err.call(w, "stack must be at least 1")
	if d.has("stage") and not stages.has(d["stage"]):
		_err.call(w, "unknown stage '%s'" % d["stage"])
	if d.has("places_shape") and not VoxelDefs.is_shape(voxel_id(d["places_shape"])):
		_err.call(w, "places_shape '%s' is not a shape block" % d["places_shape"])
	if d.has("beam_length_m") and float(d["beam_length_m"]) <= 0.0:
		_err.call(w, "beam_length_m must be above 0")
	for key in ["places_cell", "places_block"]:
		if d.has(key) and voxel_id(d[key]) < 0:
			_err.call(w, "%s '%s' is not a voxel material" % [key, d[key]])
	# Early building (DryStone, WallFinishes, Tamping, Boughs): a block these
	# name that doesn't exist would only make the use do nothing in play.
	if d.has("dry_stone") and voxel_id(str(d["dry_stone"])) < 0:
		_err.call(w, "dry_stone '%s' is not a voxel material" % d["dry_stone"])
	if d.has("fit_with") and not items().has(str(d["fit_with"])):
		_err.call(w, "fit_with '%s' is not an item" % d["fit_with"])
	if iid == "mortar_stone":
		if int(d.get("max_load", 0)) < 1:
			_err.call(w, "max_load must be at least 1")
		if float(d.get("swing_s", 0.0)) <= 0.0:
			_err.call(w, "swing_s must be above 0")
	var finishes = d.get("finish", [])
	if typeof(finishes) != TYPE_ARRAY:
		_err.call(w, "finish must be a list of {onto, makes, per_block}")
		finishes = []
	for f in finishes:
		if typeof(f) != TYPE_DICTIONARY:
			_err.call(w, "finish entries must be {onto, makes, per_block}")
			continue
		for key in ["onto", "makes"]:
			if voxel_id(str((f as Dictionary).get(key, ""))) < 0:
				_err.call(w, "finish %s '%s' is not a block" % [key, (f as Dictionary).get(key, "")])
		if int((f as Dictionary).get("per_block", 1)) < 1:
			_err.call(w, "finish per_block must be at least 1")
	if d.has("tamp"):
		var tamp = d["tamp"]
		if typeof(tamp) != TYPE_DICTIONARY or float((tamp as Dictionary).get("power", 0.0)) <= 0.0 or float((tamp as Dictionary).get("swing", 0.0)) <= 0.0:
			_err.call(w, "tamp needs power and swing above 0")
		elif int((tamp as Dictionary).get("patch", 1)) not in [1, 2]:
			_err.call(w, "tamp patch must be 1 or 2")
	if d.has("lop"):
		var lop = d["lop"]
		if typeof(lop) != TYPE_DICTIONARY or ((lop as Dictionary).get("tools", []) as Array).is_empty() or int((lop as Dictionary).get("per_tree", 0)) < 1:
			_err.call(w, "lop needs a tools list and per_tree of at least 1")
	var parts: Array = d.get("parts", [])
	var total := 0.0
	for p in parts:
		var role: String = p.get("role", "")
		if not roles.has(role):
			_err.call(w, "unknown part role '%s'" % role)
			continue
		total += float(p.get("weight", 0.0))
		var dm: String = p.get("default", "")
		if not materials.has(dm):
			_err.call(w, "part default material '%s' unknown" % dm)
		elif materials[dm]["category"] != roles[role]["category"] and not (roles[role].get("also", []) as Array).has(materials[dm]["category"]):
			_err.call(w, "part default '%s' is not %s" % [dm, roles[role]["category"]])
		elif not conditions[materials[dm]["category"]].has(p.get("default_condition", "")):
			_err.call(w, "part default condition '%s' unknown" % p.get("default_condition", ""))
		# Optional "materials": the only materials the part can be (the field guide's Best materials).
		for pm in p.get("materials", []):
			if not materials.has(str(pm)):
				_err.call(w, "part materials: unknown material '%s'" % pm)
	if not parts.is_empty() and absf(total - 1.0) > 0.001:
		_err.call(w, "part weights add up to %.3f, not 1" % total)
	if not parts.is_empty() and not d.has("stage"):
		_err.call(w, "items with parts need a stage")
	for a in d.get("tool", {}):
		if not TOOL_ACTIONS.has(a):
			_err.call(w, "unknown tool action '%s'" % a)
	if d.get("category", "") == "container" and int(d.get("container", {}).get("slots", 0)) < 1:
		_err.call(w, "container needs slots")
	var boat: Dictionary = d.get("container", {}).get("boat", {})
	if not boat.is_empty() and float(boat.get("load_kg", 0.0)) <= 0.0:
		_err.call(w, "container boat load_kg must be above 0")
	# Only a canoe hollowed from a log scales its load with the log's length; a
	# raft's load is its logs' and a hide boat has one size (Kyle, 2026-12-24).
	if not boat.is_empty() and not d.has("raft") and not boat.has("length_m"):
		for key in ["length_load_kg", "length_min_m", "length_max_m"]:
			if float(boat.get(key, 0.0)) <= 0.0:
				_err.call(w, "container boat %s must be above 0" % key)
		if int(boat.get("load_slots_min", 0)) < 1 or int(boat.get("load_slots_max", 0)) < int(boat.get("load_slots_min", 0)):
			_err.call(w, "container boat load slots must be positive and increasing")
	var cg: Array = d.get("container", {}).get("grid", [])
	if not cg.is_empty() and (cg.size() != 2 or int(cg[0]) * int(cg[1]) != int(d.get("container", {}).get("slots", 0))):
		_err.call(w, "container grid must be [columns, rows] with columns x rows = slots")
	var acc: Dictionary = d.get("container", {}).get("accepts", {})
	if not acc.is_empty():   # racks (Storage.accepts): which categories (and items) go in, and why not
		var cats: Array = acc.get("categories", [])
		if (cats.is_empty() and (acc.get("items", []) as Array).is_empty()) or str(acc.get("say", "")) == "":
			_err.call(w, "container accepts needs categories or items and a 'say' line")
		for c in cats:
			if not CATEGORIES.has(str(c)):
				_err.call(w, "container accepts unknown category '%s'" % c)
		for it in acc.get("items", []):
			if not (db["items"] as Dictionary).has(str(it)):
				_err.call(w, "container accepts unknown item '%s'" % it)
	if d.get("container", {}).has("rack") and not (str(d["container"]["rack"]) in ["clothes", "tools", "loom", "wheel", "treadle_wheel"]):
		_err.call(w, "container rack must be 'clothes', 'tools', 'loom', 'wheel' or 'treadle_wheel'")
	if d.get("category", "") == "food":
		var fd: Dictionary = d.get("food", {})
		if fd.is_empty() or float(fd.get("kcal", -1.0)) < 0.0 or float(fd.get("bulk", 0.0)) <= 0.0:
			_err.call(w, "food needs a 'food' block with kcal >= 0 and bulk > 0")
		for k in fd:
			if not FOOD_KEYS.has(k):
				_err.call(w, "unknown food key '%s'" % k)
	if d.has("leaches_into") and (not (db["items"] as Dictionary).has(d["leaches_into"]) or float(d.get("leach_h", 0.0)) <= 0.0):
		_err.call(w, "leaches_into must name an item, with leach_h > 0 (game hours in a tub set in the stream)")
	if d.has("boil_minutes") and float(d["boil_minutes"]) <= 0.0:
		_err.call(w, "boil_minutes must be above 0")
	if d.has("greenware"):
		var g: Dictionary = d["greenware"]
		var to := str(g.get("fires_into", g.get("dries_into", "")))
		if not (db["items"] as Dictionary).has(to):
			_err.call(w, "greenware needs fires_into (fired in a pit or kiln) or dries_into (sun-dried), naming an item")
	if d.has("dries_into") and (not (db["items"] as Dictionary).has(d["dries_into"]) or float(d.get("dry_h", 0.0)) <= 0.0):
		_err.call(w, "dries_into must name an item, with dry_h > 0 (game hours on a drying rack)")
	if d.has("smokes_into") and (not (db["items"] as Dictionary).has(d["smokes_into"]) or float(d.get("smoke_h", 0.0)) <= 0.0 or not (d.has("dries_into") or d.has("spoil"))):
		_err.call(w, "smokes_into must name an item, with smoke_h > 0, on an item that hangs on the rack (dries_into or spoil)")
	if d.has("spoil"):
		var sp: Dictionary = d["spoil"]
		if sp.has("ripens_into"):   # it becomes the next thing when its time is up (Spoilage.ripen; question 2213)
			if float(sp.get("keeps_h", 0.0)) <= 0.0 or not (db["items"] as Dictionary).has(sp["ripens_into"]):
				_err.call(w, "spoil.ripens_into needs keeps_h > 0 and to name an item")
		elif float(sp.get("keeps_h", 0.0)) <= 0.0 or float(sp.get("rots_h", 0.0)) <= 0.0:
			_err.call(w, "spoil needs keeps_h > 0 and rots_h > 0 (game hours)")
		if sp.has("rots_into") and not (db["items"] as Dictionary).has(sp["rots_into"]):
			_err.call(w, "spoil.rots_into '%s' is not an item" % sp["rots_into"])
	if d.has("wear") and not WEAR_SLOTS.has(d["wear"]):
		_err.call(w, "wear '%s' is not a wear slot %s" % [d["wear"], str(WEAR_SLOTS)])
	if d.get("category", "") == "clothing":
		var cl: Dictionary = d.get("clothing", {})
		if not d.has("wear") or float(cl.get("comfort_c", -1.0)) < 0.0 or not (float(cl.get("wet_keep", -1.0)) >= 0.0 and float(cl.get("wet_keep", -1.0)) <= 1.0):
			_err.call(w, "clothing needs a wear slot and clothing {comfort_c >= 0, wet_keep 0-1}")
	if d.has("quarried"):
		for qd: Dictionary in Salvage.quarry_entries(d):
			if str(qd.get("from", "")) == "" or float(qd.get("chance", 0.0)) <= 0.0 or float(qd.get("chance", 0.0)) > 1.0:
				_err.call(w, "quarried needs a block type 'from' and a chance in (0, 1]")
			if qd.has("material") and not (db["materials"] as Dictionary).has(str(qd["material"])):
				_err.call(w, "quarried material '%s' is not a material" % qd["material"])
	if d.has("by_material"):
		for mat in d["by_material"]:
			var bm: Dictionary = d["by_material"][mat]
			if not (db["materials"] as Dictionary).has(mat):
				_err.call(w, "by_material '%s' is not a material" % mat)
			if str(bm.get("name", "")) == "":
				_err.call(w, "by_material '%s' needs a name" % mat)
			for act in (bm.get("tool", {}) as Dictionary):
				if not (d.get("tool", {}) as Dictionary).has(act):
					_err.call(w, "by_material '%s' tool action '%s' is not one of the item's" % [mat, act])
	if d.has("breaks_leave"):
		var leave_sum := 0.0
		for opt in d["breaks_leave"]:
			leave_sum += float(opt.get("chance", 0.0))
			if not (db["items"] as Dictionary).has(str(opt.get("item", ""))) or int(opt.get("part", -1)) < 0 \
					or int(opt.get("part", -1)) >= (d.get("parts", []) as Array).size() or float(opt.get("chance", 0.0)) <= 0.0:
				_err.call(w, "breaks_leave entries need an item, a part index of this item and a chance above 0")
		if leave_sum > 1.0001:
			_err.call(w, "breaks_leave chances add up to more than 1")
	if d.has("dig"):
		var dg: Dictionary = d["dig"]
		if not TreeLogic.SPECIES.has(dg.get("near", "")) or float(dg.get("radius_m", 0.0)) <= 0.0 or int(dg.get("per_tree", 0)) < 1 or (d.get("parts", []) as Array).is_empty():
			_err.call(w, "dig needs a tree species 'near', radius_m > 0, per_tree >= 1 and parts")
	if float(d.get("holds_water_l", 0.0)) < 0.0 or (d.has("holds_water_l") and int(d.get("stack", 1)) != 1):
		_err.call(w, "holds_water_l must be above 0, on an item that stacks to 1")
	if d.has("boils_into") and not (db["items"] as Dictionary).has(d["boils_into"]):
		_err.call(w, "boils_into '%s' is not an item" % d["boils_into"])
	if d.has("cooks_into") and not (db["items"] as Dictionary).has(d["cooks_into"]):
		_err.call(w, "cooks_into '%s' is not an item" % d["cooks_into"])


## Block state id for a name as items.json and textures.json write it
## ("LOOSE_DIRT" = blocks.json "loose_dirt"), or -1.
## State id for a block named in data ("POST", "dirt"); a type with
## properties gives its first state (facing north, closed, lower half).
static func voxel_id(const_name: String) -> int:
	var n := const_name.to_lower()
	var s := BlockRegistry.id(n)
	return s if s >= 0 else BlockRegistry.state_of(n)


# --- accessors ---------------------------------------------------------------

static func item(id: String) -> Dictionary:
	return _db()["items"].get(id, {})


static func has_item(id: String) -> bool:
	return _db()["items"].has(id)


static func material(id: String) -> Dictionary:
	return _db()["materials"].get(id, {})


static func condition(category: String, id: String) -> Dictionary:
	return _db()["conditions"].get(category, {}).get(id, {})


static func role(id: String) -> Dictionary:
	return _db()["roles"].get(id, {})


static func stage_ceiling(stage: String) -> float:
	return float(_db()["stages"].get(stage, {}).get("ceiling", 100))


static func stage_name(stage: String) -> String:
	return _db()["stages"].get(stage, {}).get("name", stage.capitalize())


## Materials usable for a role (same category).
static func materials_for_role(role_id: String) -> Array:
	var out := []
	var mats: Dictionary = _db()["materials"]
	for mid in mats:
		if role_takes(role_id, str(mats[mid]["category"])):
			out.append(mid)
	return out


## Whether a part role takes materials of this category: its own, or one it
## lists under "also" (a cutting edge of stone or bone).
static func role_takes(role_id: String, category: String) -> bool:
	var rd := role(role_id)
	return rd.get("category", "") == category or (rd.get("also", []) as Array).has(category)


## Progression aids (data/discovery.json): every thought has an id, text and
## subjects of a known kind, and every item or tool action it names exists.
static func _validate_discovery(db: Dictionary, errors: Array[String]) -> void:
	var dc: Dictionary = db["discovery"]
	var items: Dictionary = db["items"]
	var tt: Dictionary = dc.get("tech_tree", {})
	for k in ["intro", "count", "empty", "ready", "branches", "made", "needs_more", "hidden"]:
		if str(tt.get(k, "")) == "":
			errors.append("discovery.json: tech_tree has no '%s' text" % k)
	if str(tt.get("count", "")).count("%d") != 3:
		errors.append("discovery.json: tech_tree 'count' needs three %d (found, unlocked, all)")
	for part in (dc.get("camps", {}).get("loot", {}) as Dictionary):
		for d in dc["camps"]["loot"][part]:
			if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
				errors.append("discovery.json: camp loot '%s' names an unknown item" % part)
	var decay: Dictionary = dc.get("camps", {}).get("decay", {})
	if dc.has("camps") and (decay.get("weights", []) as Array).size() != Camps.DECAY_STATES.size():
		errors.append("discovery.json: camps decay weights need one number per decay state")
	for lst in decay.get("fallen", []):
		for d in lst:
			if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
				errors.append("discovery.json: camps decay fallen names an unknown item")
	for d in dc.get("camps", {}).get("loot_vary", {}).get("pool", []):
		if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
			errors.append("discovery.json: camps loot_vary pool names an unknown item")
	var pieces: Dictionary = dc.get("camps", {}).get("lean_to_pieces", {})
	for kind in ["post", "beam", "wall", "roof", "bed"] if dc.has("camps") else []:
		var d = pieces.get(kind)
		if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
			errors.append("discovery.json: camps lean_to_pieces '%s' needs a known item" % kind)
	var rd = pieces.get("roof")
	if typeof(rd) == TYPE_DICTIONARY and not (items.get(str(rd.get("item", "")), {}) as Dictionary).has("roof_cover"):
		errors.append("discovery.json: camps lean_to_pieces 'roof' must be a roof covering")
	var cave: Dictionary = dc.get("cave_camps", {})
	for part in ["loot", "loot_deep"]:
		for d in cave.get(part, []):
			if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
				errors.append("discovery.json: cave_camps %s names an unknown item" % part)
	if not cave.is_empty() and not items.has(str(cave.get("bed", ""))):
		errors.append("discovery.json: cave_camps bed must be a known item")
	for m in cave.get("motifs", []):
		if typeof(m) != TYPE_DICTIONARY or str(m.get("id", "")) == "" or not str(m.get("page", "")).begins_with("entry:"):
			errors.append("discovery.json: a cave_camps motif needs an id and an entry: page")
	var sites: Dictionary = dc.get("old_sites", {})
	for kind in OldSites.KINDS if not sites.is_empty() else []:
		var kc: Dictionary = (sites.get("kinds", {}) as Dictionary).get(kind, {})
		if kc.is_empty():
			errors.append("discovery.json: old_sites needs a '%s' kind" % kind)
			continue
		for d in kc.get("loot", []):
			if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
				errors.append("discovery.json: old_sites '%s' loot names an unknown item" % kind)
		if not str(kc.get("page", "")).begins_with("entry:") or str(kc.get("note", "")) == "" or str(kc.get("found", "")) == "":
			errors.append("discovery.json: old_sites '%s' needs a note, found text and an entry: page" % kind)
	var ruins: Dictionary = dc.get("ruins", {})
	for kind in Ruins.KINDS if not ruins.is_empty() else []:
		var rc: Dictionary = (ruins.get("kinds", {}) as Dictionary).get(kind, {})
		if rc.is_empty() or str(rc.get("found", "")) == "" or str(rc.get("map_name", "")) == "":
			errors.append("discovery.json: ruins needs a '%s' kind with found text and a map name" % kind)
			continue
		var lists: Array = [rc.get("loot", [])]
		for part in (rc.get("midden", {}) as Dictionary).values():
			lists.append(part)
		for list in lists:
			for d in list:
				if typeof(d) != TYPE_DICTIONARY or not items.has(str(d.get("item", ""))):
					errors.append("discovery.json: ruins '%s' names an unknown item" % kind)
		for b in rc.get("rock", []) + [rc.get("cist_rock", "sandstone"), rc.get("wall", "dry_stone_granite")]:
			if BlockRegistry.id(str(b)) <= 0:
				errors.append("discovery.json: ruins '%s' names an unknown block %s" % [kind, b])
	if not ruins.is_empty() and not str(ruins.get("page", "")).begins_with("entry:"):
		errors.append("discovery.json: ruins needs an entry: page")
	errors.append_array(TinCamps.data_errors(dc.get("tin_camp", {}), items))
	for id in dc.get("unlock_lines", {}):
		if not items.has(str(id)) or str(dc["unlock_lines"][id]) == "":
			errors.append("discovery.json: unlock_lines names an unknown item or an empty line '%s'" % id)
	var ids := {}
	for th in dc.get("thoughts", []):
		if typeof(th) != TYPE_DICTIONARY or not th.has("id") or str(th.get("text", "")) == "" or not th.has("on"):
			errors.append("discovery.json: a thought needs id, on and text")
			continue
		var id := str(th["id"])
		if ids.has(id):
			errors.append("discovery.json: thought '%s' twice" % id)
		ids[id] = true
		for s in th["on"]:
			var sub := str(s)
			var kind := sub.get_slice(":", 0)
			if not kind in ["item", "stone", "tree", "log", "stump", "plant", "block", "fire", "carcass", "fish", "water"]:
				errors.append("discovery.json: thought '%s' has unknown subject '%s'" % [id, sub])
			elif kind == "fish" and sub != "fish" and str(((db["animals"].get("species", {}) as Dictionary).get(sub.substr(5), {}) as Dictionary).get("habitat", "")) != "water":
				errors.append("discovery.json: thought '%s' is on unknown fish '%s'" % [id, sub.substr(5)])
			elif kind == "stone" and not (items.get("chert_nodule", {}).get("by_material", {}) as Dictionary).has(sub.substr(6)):
				errors.append("discovery.json: thought '%s' is on unknown stone '%s'" % [id, sub.substr(6)])
			elif kind == "item" and not items.has(sub.substr(5)):
				errors.append("discovery.json: thought '%s' is on unknown item '%s'" % [id, sub.substr(5)])
			elif kind == "plant" and not (db["plants"].get("species", {}) as Dictionary).has(sub.substr(6)):
				errors.append("discovery.json: thought '%s' is on unknown plant '%s'" % [id, sub.substr(6)])
		for g in th.get("with", []):
			if typeof(g) != TYPE_ARRAY or (g as Array).is_empty():
				errors.append("discovery.json: thought '%s' has an empty or non-list group" % id)
				continue
			for x in g:
				var w := str(x)
				if w.begins_with("action:"):
					if not w.substr(7) in TOOL_ACTIONS:
						errors.append("discovery.json: thought '%s' names unknown tool action '%s'" % [id, w])
				elif not items.has(w):
					errors.append("discovery.json: thought '%s' names unknown item '%s'" % [id, w])


## Seasons and weather (data/climate.json): every section and key the
## calendar, climate and weather code reads, and sane ranges.
const CLIMATE_KEYS := {
	"calendar": ["season_days", "short_season_days", "months_per_season", "seasons", "season_names", "month_parts", "start_day", "solar_noon_h", "mean_day_h", "longest_day_h", "longest_day", "day_h_per_lat_deg"],
	"temperature": ["mean_c", "amplitude_c", "warmest_day", "range_c", "range_season_c", "cloud_range_cut", "anomaly_c", "anomaly_period_h", "winter_dip_c", "c_per_lat_deg", "amp_per_lat_deg", "cool_from_m", "c_per_m_up", "cool_max_c"],
	"ground": ["mean_c", "amplitude_c", "lag_days"],
	"weather": ["front_period_h", "spell_period_h", "front_share", "wind_period_h", "wet", "cloud_lead", "intensity_span", "snow_below_c", "wind_from_precip", "front_kmh", "band_m", "band_shift_h", "hill_wet", "lat_wet", "dry_start", "names"],
	"effects": ["rain_wet_per_hour", "rain_wet_cap", "snow_wet_mult", "treated_rain_shed", "wind_chill_c", "shelter_wind", "fire_out_h", "small_fire_out_h", "fire_dry_per_hour", "light_out_intensity", "rain_dry_stop"],
	"plants": ["growth", "months"],
	"shelter": ["even_share", "bonus_full_below_c", "bonus_none_above_c"],
	"regions": ["bands"],
	"wind": ["calm_ms", "max_ms", "curve", "prevailing_from_deg", "veer_deg", "veer_period_h", "gust_period_h", "gust_share", "storm_gust",
		"ref_height_m", "roughness_m", "height_mult_max", "air_density", "windmill", "drift_rad_per_ms", "dry_per_ms", "dry_max_add",
		"fire_per_ms", "fire_max_add", "walk", "names", "local"],
	"storms": ["min_precip", "min_air_c", "strike_chance", "near_m", "far_m", "ground"],
	"debug_weather": ["order", "presets"],
	"season_look": ["lat_days_per_deg", "leaf_out", "dry", "deciduous", "evergreen", "spring"],
	"winter_signs": ["frost", "geese", "sky", "talk"],
	"summer_heat": ["sun_winter_c", "sun_summer_c", "dry_from_c", "dry_per_c", "dry_max_add"],
	"surge": ["max_m", "from_wind", "pressure_share", "build_h", "samples", "land_reach_m", "sea_taper_m", "max_cells", "player_reach_m",
		"coast_near_m", "update_h", "budget_us", "wash_keep", "wrack_search_m", "flow_mps", "warn_ahead_h", "warn_m", "warn_near_m", "warn_again_h"],
	"sea_fog": ["seasons", "hours", "calm_wind", "bank_period_h", "bank_from", "bank_full", "inland_m", "view_m", "colour"],
	"flotsam": ["gale_wind", "look_back_h", "near_shore_m", "square_m", "spread_m", "tries", "line_m", "picks", "log_chance", "log_length_m", "log_radius_m", "log_species"],
	"tides": ["spring_range_m", "neap_range_m", "catch_up_mps"],
	"waves": ["calm_m", "storm_m", "curve", "build_h", "spread", "lengths_m", "deep_from_m", "deep_full_m", "caps_from_m", "caps_full_m"],
	"winter": ["snow_cm_per_h", "melt_cm_per_deg_h", "rain_melt_cm_per_h", "max_cm", "show_cm", "walk_cut_per_cm", "walk_cut_max", "water_cool_per_h", "water_start_c", "freeze_k", "thaw_cm_per_deg_h", "open_mps", "walk_cm", "frozen_ground_cm", "trap_wear_per_frozen_h", "trap_wear_max", "thin"],
	"blizzard": ["min_precip", "min_wind"],
}
const SEASON_IDS := ["spring", "summer", "autumn", "winter"]


static func _validate_climate(db: Dictionary, errors: Array[String]) -> void:
	var cl: Dictionary = db["climate"]
	var before := errors.size()
	for sec in CLIMATE_KEYS:
		if not cl.has(sec):
			errors.append("climate.json: missing section '%s'" % sec)
			continue
		for k in CLIMATE_KEYS[sec]:
			if not (cl[sec] as Dictionary).has(k):
				errors.append("climate.json %s: missing '%s'" % [sec, k])
	if errors.size() > before:
		return   # the checks below read these keys; a mistake in another file doesn't stop them
	for pick in cl["flotsam"]["picks"]:   # what a gale throws up (Flotsam, question 4950)
		if not (pick is Dictionary) or not db["items"].has(str((pick as Dictionary).get("item", ""))):
			errors.append("climate.json flotsam: pick names an unknown item: %s" % str(pick))
	for sp in cl["flotsam"]["log_species"]:
		if not TreeLogic.SPECIES.has(str(sp)):
			errors.append("climate.json flotsam: unknown log species '%s'" % str(sp))
	var gs: Dictionary = cl["storms"]["ground"]   # ground strikes (Lightning)
	for k in ["cell_m", "chance", "reach_m", "catch_up_min", "attract_m", "min_height_m", "scan_m", "tell_m", "fire_share", "fires_per_hour", "throw_m", "grass_dry_below"]:
		if not gs.has(k):
			errors.append("climate.json storms ground: missing '%s'" % k)
		elif float(gs[k]) < 0.0:
			errors.append("climate.json storms ground: '%s' can't be negative" % k)
	if cl["calendar"]["seasons"] != SEASON_IDS:
		errors.append("climate.json calendar: seasons must be %s" % [SEASON_IDS])
	if float(cl["calendar"]["season_days"]) <= 0.0 or int(cl["calendar"]["months_per_season"]) < 1:
		errors.append("climate.json calendar: season_days and months_per_season must be positive")
	var short_days := float(cl["calendar"]["short_season_days"])
	var long_days := float(cl["calendar"]["season_days"])
	if short_days <= 0.0 or (long_days > 0.0 and short_days >= long_days):
		errors.append("climate.json calendar: short_season_days must be positive and under season_days")
	if (cl["calendar"]["month_parts"] as Array).size() != int(cl["calendar"]["months_per_season"]):
		errors.append("climate.json calendar: one month_parts name per month of a season")
	for s in SEASON_IDS:
		for pair in [["weather", "wet"], ["plants", "growth"]]:
			if not (cl[pair[0]][pair[1]] as Dictionary).has(s):
				errors.append("climate.json %s %s: missing season '%s'" % [pair[0], pair[1], s])
	for st in cl["plants"]["months"]:
		var r: Array = cl["plants"]["months"][st]
		if r.size() != 2:
			errors.append("climate.json plants months: '%s' must be [first month, last month]" % st)
	var sp: Dictionary = db["plants"].get("species", {})
	for sid in sp:
		var ms: Dictionary = sp[sid].get("months", {})
		for st in ms:
			if (ms[st] as Array).size() != 2:
				errors.append("plants.json %s months: '%s' must be [first month, last month]" % [sid, st])
	var wc: Dictionary = cl["wind"]
	if float(wc["max_ms"]) <= float(wc["calm_ms"]) or float(wc["gust_period_h"]) <= 0.0 or float(wc["veer_period_h"]) <= 0.0:
		errors.append("climate.json wind: max_ms must exceed calm_ms and periods must be positive")
	for k in ["cut_in_ms", "rated_ms", "furl_ms", "power_coef"]:
		if not (wc["windmill"] as Dictionary).has(k):
			errors.append("climate.json wind windmill: missing '%s'" % k)
	for k in ["from_ms", "per_ms", "max_change"]:
		if not (wc["walk"] as Dictionary).has(k):
			errors.append("climate.json wind walk: missing '%s'" % k)
	for k in ["ring_m", "rise_per_m", "max_rise", "sink_per_m", "max_sink", "lee_per_m", "max_lee", "funnel_per_m", "max_funnel", "min_mult", "max_mult", "woods_mult"]:
		if not (wc["local"] as Dictionary).has(k):
			errors.append("climate.json wind local: missing '%s'" % k)
	var last_n := -INF
	for n in wc["names"]:
		if not (n is Array and (n as Array).size() == 2) or float(n[0]) <= last_n:
			errors.append("climate.json wind names: [speed, name] pairs rising in speed")
			break
		last_n = float(n[0])
	var last_min := -INF
	for b in cl["regions"]["bands"]:
		if not (b is Dictionary and (b as Dictionary).has("min_deg") and (b as Dictionary).has("name")):
			errors.append("climate.json regions: each band needs min_deg and name")
		elif float(b["min_deg"]) <= last_min:
			errors.append("climate.json regions: bands must rise in min_deg")
		else:
			last_min = float(b["min_deg"])
	var dw: Dictionary = cl["debug_weather"]["presets"]
	for k in cl["debug_weather"]["order"]:
		if not dw.has(k):
			errors.append("climate.json debug_weather: order names unknown preset '%s'" % k)
	for k in dw:
		for f in ["name", "cloud", "precip", "wind"]:
			if not (dw[k] as Dictionary).has(f):
				errors.append("climate.json debug_weather preset '%s': missing '%s'" % [k, f])
	for cls in cl["effects"]["shelter_wind"]:
		var v := float(cl["effects"]["shelter_wind"][cls])
		if v < 0.0 or v > 1.0:
			errors.append("climate.json effects shelter_wind '%s' must be 0 to 1" % cls)
