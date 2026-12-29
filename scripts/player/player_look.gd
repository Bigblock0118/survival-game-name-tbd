class_name PlayerLook
extends RefCounted
## Character customization, first draft (asked for by Block, 2026-12-23):
## how a player's body looks: the male or female body (Block, Q62), height,
## build, skin tone, hair colour, hair style, beard and eye colour (Block,
## question 3200 b). Kept per player in players[pid]["look"] and ["body"]
## (saved with the player, sent to co-op clients with the rest of the player
## dict) and set only through GameAuthority.request_set_look. PlayerModel.build
## draws it; PlayerHair builds the hair and beard; FpHands tints the
## first-person hands.
##
## Chosen once per world, then locked (Block, question 3201 b): a player with
## no "look" in a world (a new world, a first join, a save from before looks)
## chooses one on CharacterCreator, and the authority refuses any later change.
##
## The last look chosen is kept in the settings file (user://settings.cfg,
## section "character"), never in a save, like CoopPrefs, so the next
## world's creator starts from it; its values sit in Engine metadata
## (CLAUDE.md on static vars). Tests pass persist = false so they never touch
## the player's file.
##
## Colours are tints on the surface.player_skin and surface.player_hair
## layers: target colour / the layer's mean colour, per channel (the shader
## multiplies in linear light, and a ratio of sRGB values is close to the
## same ratio in linear light).

## Mean colours of the skin and hair layers (assets/textures/entities).
const SKIN_BASE := Color(0.79, 0.61, 0.47)
const HAIR_BASE := Color(0.226, 0.163, 0.116)

## [name, colour] in order, lightest first. Index 2 is the old skin and hair.
const SKIN_TONES := [
	["Fair", Color(0.91, 0.745, 0.62)],
	["Light", Color(0.855, 0.67, 0.525)],
	["Medium", Color(0.79, 0.61, 0.47)],
	["Olive", Color(0.69, 0.52, 0.37)],
	["Brown", Color(0.54, 0.37, 0.25)],
	["Dark", Color(0.36, 0.24, 0.17)],
]
const HAIR_COLOURS := [
	["Black", Color(0.085, 0.075, 0.07)],
	["Dark brown", Color(0.16, 0.11, 0.08)],
	["Brown", Color(0.226, 0.163, 0.116)],
	["Auburn", Color(0.42, 0.2, 0.1)],
	["Blond", Color(0.6, 0.48, 0.29)],
	["Grey", Color(0.46, 0.44, 0.41)],
]
## Iris colours (PlayerFace draws the white and the pupil round them).
const EYE_COLOURS := [
	["Dark brown", Color(0.2, 0.12, 0.07)],
	["Brown", Color(0.38, 0.24, 0.11)],
	["Blue", Color(0.27, 0.46, 0.68)],
	["Green", Color(0.32, 0.48, 0.26)],
]
## Hair styles (PlayerHair): short and long are the old male and female hair.
const STYLES := ["short", "long", "tied", "cropped", "shaggy", "braids", "topknot", "shaved"]
const STYLE_NAMES := {"short": "Short", "long": "Long", "tied": "Tied back", "cropped": "Cropped",
	"shaggy": "Shaggy", "braids": "Braids", "topknot": "Top knot", "shaved": "Shaved"}
## Beards, from none to the long shaggy beard (more beards and styles asked
## for by Block, 2026-12-23: "especially a long shaggy beard").
const BEARDS := ["none", "stubble", "moustache", "goatee", "short", "full", "shaggy"]
const BEARD_NAMES := {"none": "None", "stubble": "Stubble", "moustache": "Moustache", "goatee": "Goatee",
	"short": "Short", "full": "Full", "shaggy": "Long shaggy"}
## Height: [name, scale of the whole body]; index 2 is the old height (about
## 1.75 m, 1.65 m for the female body). Looks only: eye height, reach and
## speed stay the same (question 3203).
const HEIGHTS := [["Short", 0.94], ["A little short", 0.97], ["Average", 1.0], ["A little tall", 1.03], ["Tall", 1.06]]
## Build: how broad the body and limbs are (the head keeps its size), so every
## garment fits by being scaled with the body.
const BUILDS := ["slim", "average", "stocky"]
const BUILD_NAMES := {"slim": "Slim", "average": "Average", "stocky": "Stocky"}
const BUILD_WIDTH := {"slim": 0.9, "average": 1.0, "stocky": 1.12}

## Face shapes (Block chose more face shapes next, question 3202): the
## brow, the nose and the jaw, drawn by PlayerFace.
const BROWS := ["straight", "heavy", "arched", "thin"]
const BROW_NAMES := {"straight": "Straight", "heavy": "Heavy", "arched": "Arched", "thin": "Thin"}
const NOSES := ["straight", "small", "broad", "hooked"]
const NOSE_NAMES := {"straight": "Straight", "small": "Small", "broad": "Broad", "hooked": "Hooked"}
const JAWS := ["average", "square", "long", "pointed"]
const JAW_NAMES := {"average": "Average", "square": "Square", "long": "Long chin", "pointed": "Pointed chin"}

## What a player looks like before choosing: the old look.
const DEFAULT := {"skin": 2, "hair": 2, "style": "", "beard": "none", "eyes": 0, "height": 2, "build": "average",
	"brow": "straight", "nose": "straight", "jaw": "average"}

const META := "player_look_profile"
const SECTION := "character"


## A clean look from anything (a request, a save, the settings file): known
## keys only, numbers in range, unknown names back to the default. "style"
## may be "" (the body's own: short for male, long for female).
static func sanitize(d: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	out["skin"] = clampi(int(d.get("skin", out["skin"])), 0, SKIN_TONES.size() - 1)
	out["hair"] = clampi(int(d.get("hair", out["hair"])), 0, HAIR_COLOURS.size() - 1)
	out["eyes"] = clampi(int(d.get("eyes", out["eyes"])), 0, EYE_COLOURS.size() - 1)
	var st := str(d.get("style", ""))
	out["style"] = st if st in STYLES else ""
	var bd := str(d.get("beard", "none"))
	out["beard"] = bd if bd in BEARDS else "none"
	out["height"] = clampi(int(d.get("height", out["height"])), 0, HEIGHTS.size() - 1)
	var bu := str(d.get("build", "average"))
	out["build"] = bu if bu in BUILDS else "average"
	for part: Array in [["brow", BROWS], ["nose", NOSES], ["jaw", JAWS]]:
		var v := str(d.get(part[0], (part[1] as Array)[0]))
		out[part[0]] = v if v in (part[1] as Array) else (part[1] as Array)[0]
	return out


## The whole body's scale for a look (HEIGHTS).
static func height_scale(look: Dictionary) -> float:
	return float(HEIGHTS[clampi(int(look.get("height", 2)), 0, HEIGHTS.size() - 1)][1])


## How broad the body is for a look (BUILD_WIDTH).
static func width(look: Dictionary) -> float:
	return float(BUILD_WIDTH.get(str(look.get("build", "average")), 1.0))


## The look of player dict p, with its body ("body") folded in and the hair
## style filled in from the body when it was left to it.
static func of(p: Dictionary) -> Dictionary:
	var look := sanitize(p.get("look", {}))
	var body := str(p.get("body", "male"))
	look["body"] = body if body in PlayerModel.BODIES else "male"
	# The class (Classes), drawn as its face paint (PlayerFace): the player's,
	# or one given with the look (the creator's preview, PlayerModel.build).
	look["class"] = Classes.sanitize(p.get("class", (p.get("look", {}) as Dictionary).get("class", Classes.DEFAULT)))
	if str(look["style"]) == "":
		look["style"] = "long" if look["body"] == "female" else "short"
	return look


## The tint that turns a layer of mean colour base into colour want.
## The ratio is taken in linear light, where the shader multiplies, and handed
## over as the sRGB value its source_color uniform turns back into it: a ratio
## of sRGB values made fair skin a little too blue (Block, 2026-12-28).
static func _tint(want: Color, base: Color) -> Color:
	var w := want.srgb_to_linear()
	var b := base.srgb_to_linear()
	return Color(w.r / b.r, w.g / b.g, w.b / b.b).linear_to_srgb()


## The look arrays ([texture key, flat colour, tint], as PlayerModel's) for
## a look from `of` or `sanitize`.
static func skin_look(look: Dictionary) -> Array:
	var c: Color = SKIN_TONES[clampi(int(look.get("skin", 2)), 0, SKIN_TONES.size() - 1)][1]
	return [PlayerModel.SKIN[0], c, _tint(c, SKIN_BASE)]


static func hair_look(look: Dictionary) -> Array:
	var c: Color = HAIR_COLOURS[clampi(int(look.get("hair", 2)), 0, HAIR_COLOURS.size() - 1)][1]
	return [PlayerModel.HAIR[0], c, _tint(c, HAIR_BASE)]


## Stubble: the hair's grain, in a colour between the skin and the hair.
static func stubble_look(look: Dictionary) -> Array:
	var s: Color = SKIN_TONES[clampi(int(look.get("skin", 2)), 0, SKIN_TONES.size() - 1)][1]
	var h: Color = HAIR_COLOURS[clampi(int(look.get("hair", 2)), 0, HAIR_COLOURS.size() - 1)][1]
	var c := s.lerp(h, 0.55)
	return [PlayerModel.HAIR[0], c, _tint(c, HAIR_BASE)]


static func eye_look(look: Dictionary) -> Array:
	var c: Color = EYE_COLOURS[clampi(int(look.get("eyes", 0)), 0, EYE_COLOURS.size() - 1)][1]
	return ["", c, Color(1, 1, 1)]


## A key that changes when anything drawn changes (remote players, the You view).
static func key(look: Dictionary) -> String:
	return "%s|%d|%d|%s|%s|%d|%d|%s|%s|%s|%s|%s" % [look.get("body", ""), int(look.get("skin", 0)), int(look.get("hair", 0)),
		look.get("style", ""), look.get("beard", ""), int(look.get("eyes", 0)), int(look.get("height", 2)), look.get("build", ""), look.get("class", ""),
		look.get("brow", ""), look.get("nose", ""), look.get("jaw", "")]


## Whether player dict p has chosen its look in this world (then it's locked).
static func locked(p: Dictionary) -> bool:
	return p.has("look")


## Whether player pid still has to choose a look (CharacterCreator).
static func needs_choice(a: GameAuthority, pid: int) -> bool:
	return a.players.has(pid) and not locked(a.players[pid])


## Choose player pid's look (GameAuthority.request_set_look), once per world:
## look holds the body ("male" or "female") too. Refused once chosen.
static func request(a: GameAuthority, pid: int, look: Dictionary) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false, "reason": "Unknown player."}
	var p: Dictionary = a.players[pid]
	if locked(p):
		return {"ok": false, "reason": "Your look was chosen when you came into this world."}
	var body := str(look.get("body", p.get("body", "male")))
	p["body"] = body if body in PlayerModel.BODIES else "male"
	p["look"] = sanitize(look)
	Classes.choose(a, pid, str(look.get("class", Classes.DEFAULT)))   # the class comes with the look (Block, 2026-12-23)
	a.inventory_changed.emit(pid)
	return {"ok": true, "action": "look"}


# --- the look you start with (settings file) -----------------------------------

static func _values() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {"body": "male", "look": DEFAULT.duplicate()}
		var cf := ConfigFile.new()
		if cf.load(Units.SETTINGS_PATH) == OK:
			d["body"] = str(cf.get_value(SECTION, "body", "male"))
			var l = cf.get_value(SECTION, "look", {})
			d["look"] = sanitize(l if l is Dictionary else {})
			d["look"]["class"] = Classes.sanitize((l as Dictionary).get("class", Classes.DEFAULT) if l is Dictionary else Classes.DEFAULT)
		if not str(d["body"]) in PlayerModel.BODIES:
			d["body"] = "male"
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


## The body ("male" or "female") the next character creator starts with.
static func profile_body() -> String:
	return str(_values()["body"])


## The look (sanitized, without the body) the next character creator starts with.
static func profile_look() -> Dictionary:
	return (_values()["look"] as Dictionary).duplicate()


static func set_profile(body: String, look: Dictionary, persist := true) -> void:
	var v := _values()
	v["body"] = body if body in PlayerModel.BODIES else "male"
	v["look"] = sanitize(look)
	v["look"]["class"] = Classes.sanitize(look.get("class", Classes.DEFAULT))   # the last class chosen too
	if persist:
		var cf := ConfigFile.new()
		cf.load(Units.SETTINGS_PATH)
		cf.set_value(SECTION, "body", v["body"])
		cf.set_value(SECTION, "look", v["look"])
		cf.save(Units.SETTINGS_PATH)


## Tests: forget what was read, so the next read starts from the file.
static func reset_cache() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)

