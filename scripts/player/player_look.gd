class_name PlayerLook
extends RefCounted
## Character customization, first draft (asked for by Block, 2026-12-23):
## how a player's body looks, beside the male or female body (Block, Q62).
## Skin tone, hair colour, hair style, beard and eye colour, kept per player
## in players[pid]["look"] (saved with the player, sent to co-op clients with
## the rest of the player dict) and changed only through
## GameAuthority.request_set_look. PlayerModel.build draws it; PlayerHair
## builds the hair and beard boxes; FpHands tints the first-person hands.
##
## The look you start a new world or join someone's with is kept in the
## settings file (user://settings.cfg, section "character"), never in a save,
## like CoopPrefs; its values sit in Engine metadata (CLAUDE.md on static vars).
## Tests pass persist = false so they never touch the player's file.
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
	["Fair", Color(0.93, 0.78, 0.68)],
	["Light", Color(0.87, 0.69, 0.56)],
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
const EYE_COLOURS := [
	["Dark brown", Color(0.08, 0.07, 0.06)],
	["Brown", Color(0.26, 0.16, 0.08)],
	["Blue", Color(0.22, 0.37, 0.56)],
	["Green", Color(0.26, 0.4, 0.22)],
]
## Hair styles (PlayerHair): short and long are the old male and female hair.
const STYLES := ["short", "long", "tied", "cropped"]
const STYLE_NAMES := {"short": "Short", "long": "Long", "tied": "Tied back", "cropped": "Cropped"}
const BEARDS := ["none", "short", "full"]
const BEARD_NAMES := {"none": "No beard", "short": "Short beard", "full": "Full beard"}

## What a player looks like before choosing: the old look.
const DEFAULT := {"skin": 2, "hair": 2, "style": "", "beard": "none", "eyes": 0}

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
	return out


## The look of player dict p, with its body ("body") folded in and the hair
## style filled in from the body when it was left to it.
static func of(p: Dictionary) -> Dictionary:
	var look := sanitize(p.get("look", {}))
	var body := str(p.get("body", "male"))
	look["body"] = body if body in PlayerModel.BODIES else "male"
	if str(look["style"]) == "":
		look["style"] = "long" if look["body"] == "female" else "short"
	return look


## The tint that turns a layer of mean colour base into colour want.
static func _tint(want: Color, base: Color) -> Color:
	return Color(want.r / base.r, want.g / base.g, want.b / base.b)


## The look arrays ([texture key, flat colour, tint], as PlayerModel's) for
## a look from `of` or `sanitize`.
static func skin_look(look: Dictionary) -> Array:
	var c: Color = SKIN_TONES[clampi(int(look.get("skin", 2)), 0, SKIN_TONES.size() - 1)][1]
	return [PlayerModel.SKIN[0], c, _tint(c, SKIN_BASE)]


static func hair_look(look: Dictionary) -> Array:
	var c: Color = HAIR_COLOURS[clampi(int(look.get("hair", 2)), 0, HAIR_COLOURS.size() - 1)][1]
	return [PlayerModel.HAIR[0], c, _tint(c, HAIR_BASE)]


static func eye_look(look: Dictionary) -> Array:
	var c: Color = EYE_COLOURS[clampi(int(look.get("eyes", 0)), 0, EYE_COLOURS.size() - 1)][1]
	return ["", c, Color(1, 1, 1)]


## A key that changes when anything drawn changes (remote players, the You view).
static func key(look: Dictionary) -> String:
	return "%s|%d|%d|%s|%s|%d" % [look.get("body", ""), int(look.get("skin", 0)), int(look.get("hair", 0)),
		look.get("style", ""), look.get("beard", ""), int(look.get("eyes", 0))]


## Set player pid's look (GameAuthority.request_set_look). The body is
## its own request (request_set_body); a "body" key here is ignored.
static func request(a: GameAuthority, pid: int, look: Dictionary) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false, "reason": "Unknown player."}
	a.players[pid]["look"] = sanitize(look)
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
		if not str(d["body"]) in PlayerModel.BODIES:
			d["body"] = "male"
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


## The body ("male" or "female") a new character starts with.
static func profile_body() -> String:
	return str(_values()["body"])


## The look (sanitized, without the body) a new character starts with.
static func profile_look() -> Dictionary:
	return (_values()["look"] as Dictionary).duplicate()


static func set_profile(body: String, look: Dictionary, persist := true) -> void:
	var v := _values()
	v["body"] = body if body in PlayerModel.BODIES else "male"
	v["look"] = sanitize(look)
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


## A world was entered: a player who has never chosen a look in it (no
## "look" key: a new world, a first join, or a save from before looks) takes
## the start screen's look, and its body unless one was already chosen there.
## Goes through the authority, so a co-op client's request reaches the host.
## Returns true when it asked.
static func apply_profile(a: GameAuthority, pid: int) -> bool:
	if not a.players.has(pid) or (a.players[pid] as Dictionary).has("look"):
		return false
	if not (a.players[pid] as Dictionary).has("body"):
		a.request_set_body(pid, profile_body())
	a.request_set_look(pid, profile_look())
	return true
