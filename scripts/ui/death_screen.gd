class_name DeathScreen
extends Control
## The screen shown when the local player dies (asked for by Kyle,
## 2026-12-20): what killed you, how long that life lasted, where your things
## lie, and a button to get up again.
## The authority has already moved you back to your spawn point with fresh
## meters (`PlayerSurvival.die`); this screen covers the move and lets you
## take in what happened. Playing alone the world waits while it is up
## (main's `_apply_pause`); online it doesn't.

signal wake_pressed
signal load_pressed
signal menu_pressed

const FADE_S := 1.0   # the dark comes down over this long (looks only: the buttons work at once)
const SHADE := Color(0.08, 0.02, 0.01, 0.88)

## One line of advice for the next life, by cause of death.
const TIPS := {
	"hypothermia": "The cold builds up slowly. Stay dry, wear your warmest clothes, and get to a fire or under a roof before dark.",
	"thirst": "Drink often: look at water and press E. Springs and running streams are safer than ponds.",
	"starvation": "Eat before you get very hungry. Hard work and shivering use up food quickly. Cattail roots by the water are an easy early meal.",
	"illness": "Bad water and spoiled food make you ill. Boil pond water before you drink it, and don't eat food that has gone off.",
	"bees": "Calm the bees with smoke before you disturb the nest.",
	"cave_in": "Support the roof before you dig farther.",
	"smoke": "Get into fresh air. Give an indoor fire a chimney.",
	"food_poisoning": "Avoid spoiled food and mushrooms you don't know.",
	"bad_water": "Boil pond water before you drink it.",
	"weever": "Watch where you step in shallow water.",
	"drowning": "Keep an eye on your breath under water, and surface before it runs out.",
	"burns": "Standing in fire burns you. If you step into the flames, get out at once.",
	"fall": "Climb down from high places instead of jumping. A heavy load makes a fall hurt more, and deep water softens it.",
	"heatstroke": "Summer sun, heavy clothes and hard work make you hot. Rest in the shade, drink, or cool off in water before you overheat.",
	"bandit": "The ash-marked want your goods, not your life: once you're beaten down they rob you and go. Strike them again after that and they fight to kill. When they follow you, make for a band's camp.",
	"person": "A band's people fight to drive you off. Once you're beaten down they let you be, unless you strike again.",
	# Animals that bite, gore or sting, by species (Block, 2026-12-28: every death teaches something).
	"wolf": "Wolves rush in from where you aren't looking, but they keep clear of a burning fire. Get to one and stand by it.",
	"bear": "Give a brown bear plenty of room. A burning fire close by stops it charging you.",
	"boar": "A wild boar charges if you come close, and fire won't stop it. Keep your distance.",
	"aurochs": "An aurochs turns on anyone who hurts it or comes too close. Give the herd plenty of room.",
	"elk": "A wounded elk turns on its hunter. Be ready to get clear after your first blow.",
	"adder": "An adder hisses in the grass close by before you tread on it. Stand still and look, or sneak. Shoes stop the bite.",
	"wolverine": "A wolverine goes for you if you crowd it. Back away and give it room.",
	"walrus": "A walrus defends its beach all year. Keep away from where they haul out.",
	"grey_seal": "Some grey seal bulls defend their beach in autumn. Don't walk in among them.",
	"lions_mane_jellyfish": "Watch the water for jellyfish and swim round them. Clothes keep off part of the sting.",
	"moon_jellyfish": "Watch the water for jellyfish and swim round them. Clothes keep off part of the sting.",
	"common_stingray": "Sneak through sandy shallows so a stingray glides off before you step on it. Shoes help too.",
	"conger_eel": "A conger eel bites from among the rocks. Stay out of the water near one.",
}
const PVP_TIP := "Hold right click with a shield in your other hand to turn blows from the front. Armour helps from every side."

var _shade: ColorRect
var _panel: PanelContainer
var _title: Label
var _cause: Label
var _body: Label
var _tip: Label
var _wake_btn: Button
var _load_btn: Button
var _menu_btn: Button
var _fade := 0.0


func _init() -> void:
	name = "DeathScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_shade = ColorRect.new()
	_shade.color = SHADE
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	MenuSkin.dress(_panel, Color(0.05, 0.04, 0.03, 0.94))
	_panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)
	var skull := TextureRect.new()   # the death screen's medallion, over its words
	skull.texture = UiStyle.menu_art("death")
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.custom_minimum_size = Vector2(56, 56)
	skull.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	box.add_child(skull)
	_title = _line(box, 34)
	_title.add_theme_font_override("font", UiStyle.heading_font())
	_title.add_theme_color_override("font_color", Color(0.86, 0.36, 0.26))
	_cause = _line(box, 20)
	_body = _line(box, 16)
	_body.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	_tip = _line(box, 15)
	_tip.add_theme_color_override("font_color", UiStyle.ACCENT)
	box.add_child(HSeparator.new())
	_wake_btn = _button(box, "Get up", "resume", wake_pressed)
	_load_btn = _button(box, "Load last save", "reload", load_pressed)
	_menu_btn = _button(box, "Main menu", "home", menu_pressed)


func _line(box: VBoxContainer, size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420, 0)
	l.add_theme_font_size_override("font_size", size)
	box.add_child(l)
	return l


func _button(box: VBoxContainer, text: String, medallion: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = text
	UiStyle.menu_button(b, medallion)
	b.pressed.connect(sig.emit)
	box.add_child(b)
	return b


## Show the screen. `info` holds "cause", "at" (where you fell), "spawn"
## (where you woke), "camp" (true when that is your camp's bed), "lived_h" (game hours that life lasted, < 0 unknown),
## "deaths" and "can_load". A one-life world's end adds "one_life_over" (the
## record from OneLife.ended and "mine"): the first button then looks around
## the ended world (question 1391). A player out of a one-life world that
## goes on adds "one_life_out" (their out record, and "host"): the first
## button watches the others (question 1700). Either way Main menu leaves.
func open(info: Dictionary) -> void:
	var t := texts(info)
	_title.text = t["title"]
	_cause.text = t["cause"]
	_body.text = t["body"]
	_tip.text = PadPrompts.words(t["tip"])
	_tip.visible = t["tip"] != ""
	var one_life := info.has("one_life_over") or info.has("one_life_out")   # no getting up again (OneLife)
	_wake_btn.text = wake_label(info)
	_load_btn.visible = bool(info.get("can_load", false)) and not one_life
	_fade = 0.0
	modulate.a = 0.0
	visible = true
	if is_inside_tree():
		_wake_btn.grab_focus()


## The first button's words: get up, watch the others, or look around.
static func wake_label(info: Dictionary) -> String:
	if info.has("one_life_over"):
		return "Look around"
	if info.has("one_life_out"):
		return "Watch the others"
	return "Get up"


## Update the words while the screen is up (where you wake arrives after
## the death on a co-op client).
func refresh(info: Dictionary) -> void:
	_body.text = texts(info)["body"]


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if visible and _fade < FADE_S:
		_fade = minf(_fade + delta, FADE_S)
		modulate.a = _fade / FADE_S


## The screen's words for `info` (see `open`), apart from the buttons.
static func texts(info: Dictionary) -> Dictionary:
	var cause := str(info.get("cause", ""))
	if info.has("one_life_over"):   # a one-life world that has ended (Block, question 1062)
		var t := OneLife.end_texts(info["one_life_over"], PlayerSurvival.cause_text(cause))
		t["tip"] = ""
		return t
	if info.has("one_life_out"):   # out for good while the others play on (Block, question 1390)
		var o: Dictionary = info["one_life_out"]
		return OneLife.out_texts(o, PlayerSurvival.cause_text(cause), bool(o.get("host", false)))
	var lines: Array[String] = []
	var lived := float(info.get("lived_h", -1.0))
	if lived >= 0.0:
		lines.append(lived_text(lived))
	var at: Vector3 = info.get("at", Vector3.ZERO)
	var spawn: Vector3 = info.get("spawn", at)
	lines.append("Everything you carried lies heaped beside your body where you fell, %s." % where_text(at, spawn))
	if bool(info.get("camp", false)):
		lines.append("Your clothes stay on you. You wake on your bed at camp, with fresh strength.")
	else:
		lines.append("Your clothes stay on you. You wake back where you started, with fresh strength.")
	var deaths := int(info.get("deaths", 0))
	if deaths > 1:
		lines.append("Deaths in this world: %d." % deaths)
	return {"title": "You died", "cause": "Of %s." % PlayerSurvival.cause_text(cause),
		"body": "\n".join(lines), "tip": tip_for(cause)}


## The line of advice for a death by `cause`, "" when there is none. An
## animal with no line of its own still gets the general one.
static func tip_for(cause: String) -> String:
	if cause.begins_with(Pvp.CAUSE):
		return PVP_TIP
	if TIPS.has(cause):
		return TIPS[cause]
	return "Keep your distance from wild animals." if not Animals.spec(cause).is_empty() else ""


## "You lasted 2 days and 5 hours."
static func lived_text(hours: float) -> String:
	if hours < 1.0:
		return "You lasted less than an hour."
	var days := int(hours / 24.0)
	var h := int(hours) - days * 24
	var parts: Array[String] = []
	if days > 0:
		parts.append("%d day%s" % [days, "" if days == 1 else "s"])
	if h > 0:
		parts.append("%d hour%s" % [h, "" if h == 1 else "s"])
	return "You lasted %s." % " and ".join(parts)


## "about 140 m to the north-east of where you wake", or "right by where you
## wake" when it is close.
static func where_text(at: Vector3, spawn: Vector3) -> String:
	var d := Vector2(at.x - spawn.x, at.z - spawn.z).length()
	if d < 10.0:
		return "right by where you wake"
	var step := 10.0 if d < 200.0 else 50.0
	return "about %s to the %s of where you wake" % [Units.length(roundf(d / step) * step, 0),
		ProgressHints.direction_word(spawn, Vector2(at.x, at.z))]
