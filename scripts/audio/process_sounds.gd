class_name ProcessSounds
extends RefCounted
## The sound of each hand job that works a material (Block, 2026-12-28:
## "yes all processing sounds"): by the result's action, or for a piece worked
## by hand by its move and what the piece is made of. From an authority
## result, so the player who acted, a co-op client and the others watching hear
## the same. Sounds only. Design: docs/design/material-look.md.

## result action -> [sound (MaterialSounds), volume dB]
const ACTIONS := {
	# cutting up and skinning
	"butcher": ["slice", -4.0], "split_fish": ["slice", -8.0], "pluck": ["rustle", -8.0], "lop": ["chop", -5.0],
	# scraping, rubbing in, smoothing
	"scrape": ["scrape", -6.0], "scrape_paint": ["scrape", -8.0], "strip": ["scrape", -6.0], "skim": ["scrape", -12.0],
	"salt": ["scrape", -12.0], "grease": ["scrape", -12.0], "treat": ["scrape", -14.0], "oil_tool": ["scrape", -14.0],
	"finish": ["scrape", -8.0], "burnish": ["scrape", -10.0], "line_pit": ["scrape", -10.0], "line_furnace": ["scrape", -10.0],
	"hollow": ["carve", -6.0],
	# plants by hand
	"gather": ["rustle", -8.0], "gather_grass": ["rustle", -6.0], "harvest": ["rustle", -6.0], "weed": ["rustle", -8.0],
	"gather_fungus": ["rustle", -10.0], "gather_honey": ["rustle", -12.0], "gather_brood": ["rustle", -12.0],
	"sow": ["rustle", -16.0], "tug": ["rustle", -14.0], "weave": ["rustle", -12.0],
	# earth
	"dig_plant": ["dig", -6.0], "uproot": ["dig", -4.0], "gather_grubs": ["dig", -10.0], "till": ["dig", -4.0],
	"compost": ["dig", -10.0], "clear_trough": ["dig", -12.0], "cover_clamp": ["dig", -8.0], "seal_kiln": ["dig", -8.0],
	"tamp": ["thud", -4.0], "seal": ["thud", -10.0], "crush_comb": ["thud", -10.0], "coil": ["thud", -14.0],
	# stone, ore and fuel
	"grind": ["grind", -5.0], "whet": ["grind", -8.0], "rake_ore": ["chip", -10.0], "charge": ["crumble", -14.0],
	"bank": ["crumble", -14.0],
	# water and liquids
	"fill": ["pour", -8.0], "water": ["pour", -8.0], "pour_out": ["pour", -6.0], "milk": ["pour", -12.0],
	"strain": ["pour", -8.0], "strain_curds": ["pour", -10.0], "draw_press": ["pour", -8.0], "sweeten_juice": ["pour", -10.0],
	"start_mead": ["pour", -8.0], "brew_honey": ["pour", -8.0], "pour_vinegar": ["pour", -8.0], "pour_brine": ["pour", -8.0],
	"pan": ["slosh", -6.0], "soak_hide": ["slosh", -6.0], "soak_tan": ["slosh", -6.0], "make_limewater": ["slosh", -6.0],
	"make_tan_liquor": ["slosh", -6.0], "lime_paste": ["slosh", -10.0], "dye": ["slosh", -6.0], "stir_meadowsweet": ["slosh", -10.0],
	"mix_water": ["slosh", -10.0], "mix_paint": ["slosh", -10.0], "boil": ["slosh", -12.0],
	# heat
	"cook": ["sizzle", -8.0], "melt_fat": ["sizzle", -10.0], "roast_ore": ["sizzle", -10.0], "anneal": ["sizzle", -10.0],
	"reheat": ["sizzle", -12.0], "harden": ["sizzle", -10.0], "char": ["sizzle", -8.0], "smudge": ["sizzle", -14.0],
	"quench": ["wet_hiss", -4.0],
	"pump": ["bellows", -6.0], "pump_pot_bellows": ["bellows", -6.0],
	# cord, lashing and turning things
	"lash": ["creak", -6.0], "tie": ["creak", -8.0], "twist": ["creak", -10.0], "hang": ["creak", -12.0],
	"haul": ["creak", -6.0], "turn_press": ["creak", -4.0], "spin": ["creak", -14.0], "wheel_spin": ["creak", -6.0],
	"crank_fan": ["creak", -8.0], "mend": ["creak", -14.0],
}

## A hand move on a piece (HandMoves): move -> the piece's material category
## (data/materials.json; "" = any other) -> [sound, volume dB].
const MOVES := {
	"cut": {"wood": ["carve", -6.0], "brush": ["carve", -8.0], "stone": ["chip", -8.0], "bone": ["scrape", -8.0],
		"hide": ["slice", -6.0], "fibre": ["slice", -10.0], "bulk": ["slice", -14.0], "metal": ["chip", -8.0],
		"peat": ["dig", -10.0], "": ["carve", -8.0]},
	"slice": {"": ["slice", -6.0]},
	"strike": {"stone": ["chip", -4.0], "metal": ["ring", -5.0], "wood": ["chop", -6.0], "bone": ["chip", -8.0],
		"bulk": ["thud", -6.0], "": ["chip", -6.0]},
	"rub": {"stone": ["grind", -6.0], "bulk": ["slosh", -16.0], "": ["scrape", -8.0]},
	"mix": {"": ["slosh", -12.0]},
	"tie": {"": ["creak", -10.0]},
	"fit": {"": ["thud", -10.0]},
	"heat": {"": ["sizzle", -8.0]},
}

## A counted stroke with no move of its own, by what the piece is.
const PLAIN := {"wood": ["carve", -8.0], "brush": ["rustle", -8.0], "stone": ["chip", -8.0], "bone": ["scrape", -10.0],
	"hide": ["scrape", -10.0], "fibre": ["rustle", -10.0], "metal": ["ring", -10.0], "peat": ["dig", -10.0],
	"": ["thud", -12.0]}

## A drill's friction, under the smoke (MaterialCues.drilled).
const DRILL := ["carve", -14.0]


## [sound, volume dB] for an authority result, [] when it makes none of these.
## `axe`: the tool in hand hews (wood under it chops instead of carving).
static func pick(res: Dictionary, axe := false) -> Array:
	if not res.get("ok", false) or res.get("pending", false):
		return []
	var action := str(res.get("action", ""))
	var of := str(res.get("of", ""))
	if action == "craft" or action == "hand_craft":
		var move := str(res.get("move", ""))
		if move == "cut" and axe and of in ["wood", "brush", ""]:
			return ["chop", -3.0]
		if not MOVES.has(move):
			return PLAIN.get(of, PLAIN[""])
		var by: Dictionary = MOVES[move]
		return by.get(of, by[""])
	if action == "drill" or action == "drill_light":
		return DRILL
	if action == "pour":
		return ["sizzle", -6.0] if res.has("output") else ["pour", -6.0]   # molten metal into a mould, or a liquid
	if action == "draw":
		return ["pour", -6.0] if res.has("moved_l") else []   # a liquid drawn off, not a tool from the belt
	if action == "butcher" and str(res.get("move", "")) == "rub":
		return ["rustle", -8.0]   # feathers coming out, a hide worked loose
	return ACTIONS.get(action, [])


## Does this result have a sound of its own (so the plain "set down" is left out)?
static func handles(res: Dictionary) -> bool:
	return not pick(res).is_empty()


## The result's sound at `at`.
static func play(fb: ActionFeedback, res: Dictionary, at: Vector3, axe := false) -> void:
	var p := pick(res, axe)
	if not p.is_empty():
		fb.play(str(p[0]), at, float(p[1]))


## A job asked by a right click or E. Work on a piece is heard where the stroke
## is made (ActionFeedback.effects and Player), not here.
static func acted(fb: ActionFeedback, res: Dictionary, at: Vector3) -> void:
	if not str(res.get("action", "")) in ["craft", "hand_craft", "drill", "drill_light"]:
		play(fb, res, at)


## Where a job's sound comes from: the thing aimed at, else the result's place,
## else just ahead of `eye`.
static func place_of(res: Dictionary, target: Dictionary, eye: Vector3) -> Vector3:
	var at: Variant = target.get("position", res.get("position"))
	return at if at is Vector3 else eye


## The material category of a piece's stock ("" when it can't be told).
static func material_of(e: Dictionary) -> String:
	var src: Dictionary = e.get("src", {})
	var parts: Array = (src.get("state", {}) as Dictionary).get("parts", [])
	if parts.is_empty():
		parts = GameData.item(str(src.get("item", ""))).get("parts", [])
	if not parts.is_empty():
		var part: Dictionary = parts[0]
		var cat := str(GameData.material(str(part.get("material", part.get("default", "")))).get("category", ""))
		if cat != "":
			return cat
	var id := str(src.get("item", ""))
	if id == "":
		return ""
	if id.contains("clay") or id.contains("cob") or id.contains("mortar"):
		return "bulk"
	for k: String in ["hide", "leather", "pelt", "cloth", "skin"]:
		if id.contains(k):
			return "hide"
	for k: String in ["fibre", "cord", "thread", "grass", "reed", "rush", "straw", "wool"]:
		if id.contains(k):
			return "fibre"
	for k: String in ["copper", "bronze", "iron", "tin", "steel"]:
		if id.contains(k):
			return "metal"
	if id.contains("bone") or id.contains("antler") or id.contains("horn"):
		return "bone"
	if id.contains("stone") or id.contains("flint") or id.contains("chert") or id.contains("granite") or id.contains("slate"):
		return "stone"
	if id.contains("log") or id.contains("wood") or id.contains("stick") or id.contains("timber") or id.contains("plank") or id.contains("bark"):
		return "wood"
	return ""
