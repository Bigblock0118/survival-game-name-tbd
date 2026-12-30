class_name PadPrompts
extends RefCounted
## Button prompts for a gamepad (controller support stage 2; Block, question
## 83401: the pictures follow the pad, Xbox letters for Xbox pads and Steam
## Input, PlayStation shapes for PlayStation pads). docs/design/controller.md.
##
## While the pad was the last thing used (`active`), the target box draws the
## pad's button pictures (assets/ui/pad/, drawn by tools/ui/pad_glyphs.py) in
## place of a key, and hint, tip and message text names the pad's buttons
## instead of keys (`words`). The keys a button sends come from
## data/controls.json, so a changed layout changes the prompts with it.
## The hint helpers keep writing keys: this swaps them where they are shown.

const META_ACTIVE := "pad_prompts_active"   # Engine meta, set by PadInput
const META_STYLE := "pad_prompts_style"     # "xbox" or "ps"
const META_KEYS := "pad_prompts_keys"       # key or mouse binding -> [layer button or "", button]
const ART := "res://assets/ui/pad/%s_%s.png"

const NAMES := {
	"xbox": {"a": "A", "b": "B", "x": "X", "y": "Y", "lb": "LB", "rb": "RB", "lt": "LT", "rt": "RT",
		"l3": "LS", "r3": "RS", "back": "View", "start": "Menu",
		"dpad_up": "D-pad up", "dpad_down": "D-pad down", "dpad_left": "D-pad left", "dpad_right": "D-pad right"},
	"ps": {"a": "Cross", "b": "Circle", "x": "Square", "y": "Triangle", "lb": "L1", "rb": "R1", "lt": "L2", "rt": "R2",
		"l3": "L3", "r3": "R3", "back": "Create", "start": "Options",
		"dpad_up": "D-pad up", "dpad_down": "D-pad down", "dpad_left": "D-pad left", "dpad_right": "D-pad right"},
}

## Words the hint text uses for a key, as data/controls.json names it.
const KEY_WORDS := {"LMB": "mouse_left", "RMB": "mouse_right", "Esc": "Escape"}

## Verbs that say what a click does ("right click picks it up").
const DOES: Array[String] = ["does", "picks", "places", "lays", "puts", "opens", "takes", "uses", "sets", "goes", "eats", "throws",
	"turns", "drinks", "leaves", "passes", "twists", "moves", "hauls", "works", "splits"]


static func active() -> bool:
	return Engine.has_meta(META_ACTIVE) and bool(Engine.get_meta(META_ACTIVE))


static func style() -> String:
	return str(Engine.get_meta(META_STYLE)) if Engine.has_meta(META_STYLE) else "xbox"


## PlayStation pads by the name the driver gives; anything else (Xbox pads,
## Steam Input's virtual pad, most others) reads as Xbox.
static func style_of(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for w in ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(w):
			return "ps"
	return "xbox"


## Which pad button sends each key while playing: {binding: [layer, button]},
## a layer button's own chords included ("" when no layer is held).
static func key_map(cfg: Dictionary) -> Dictionary:
	var out := {}
	var layer := str(cfg.get("layer_button", "back"))
	var play: Dictionary = cfg.get("play", {})
	for b in play:
		var k := _bare(str(play[b]))
		if k != "" and not out.has(k):
			out[k] = ["", str(b)]
	var layered: Dictionary = cfg.get("play_layer", {})
	for b in layered:
		var k := _bare(str(layered[b]))
		if k != "" and not out.has(k):
			out[k] = [layer, str(b)]
	return out


static func _bare(b: String) -> String:
	for p in [PadInput.TOGGLE_SPRINT, PadInput.TOGGLE]:
		if b.begins_with(p):
			return b.substr(str(p).length())
	return b


## Called by PadInput: whether the pad is the thing last used, its style and
## the layout's keys.
static func publish(is_active: bool, pad_style: String, cfg: Dictionary) -> void:
	Engine.set_meta(META_ACTIVE, is_active)
	Engine.set_meta(META_STYLE, pad_style)
	if not Engine.has_meta(META_KEYS) or not cfg.is_empty():
		Engine.set_meta(META_KEYS, key_map(cfg))


static func _keys() -> Dictionary:
	return Engine.get_meta(META_KEYS) if Engine.has_meta(META_KEYS) else {}


## The pad buttons for one key ("E", "LMB", "Shift", "Tab"): [layer, button],
## or [] when no pad button sends it.
static func buttons_for(key: String, keys := {}) -> Array:
	if keys.is_empty():
		keys = _keys()
	var k := str(KEY_WORDS.get(key, key))
	return keys.get(k, [])


## A key written for the player ("E", "Hold LMB", "Shift+RMB", "W / S") as the
## pad's parts: an Array of {"button": name} and {"text": words}, or [] when
## a part has no pad button (then the key stays as it is).
static func parts(key: String, keys := {}) -> Array:
	var out: Array = []
	var k := key.strip_edges()
	if k.begins_with("Hold "):
		out.append({"text": "Hold"})
		k = k.substr(5)
	if k == "W / S" or k == "WASD" or k == "W/A/S/D":
		out.append({"button": "lstick"})
		return out
	var whole := _chord(k, keys)   # a button that sends the chord itself (View and LT for Shift+RMB)
	if not whole.is_empty():
		out.append_array(whole)
		return out
	var bits := k.split("+")
	for i in bits.size():
		var b := buttons_for(bits[i].strip_edges(), keys)
		if b.is_empty():
			return []
		if i > 0:
			out.append({"text": "+"})
		if str(b[0]) != "":
			out.append({"button": str(b[0])})
			out.append({"text": "+"})
		out.append({"button": str(b[1])})
	return out


## The parts of a chord ("Shift+RMB") that one pad button sends whole, or [].
static func _chord(k: String, keys: Dictionary) -> Array:
	if not k.contains("+"):
		return []
	var bits := k.split("+")
	var as_named: Array[String] = []
	for b in bits:
		as_named.append(str(KEY_WORDS.get(b.strip_edges(), b.strip_edges())))
	var b2: Array = (_keys() if keys.is_empty() else keys).get("+".join(as_named), [])
	if b2.is_empty():
		return []
	if str(b2[0]) == "":
		return [{"button": str(b2[1])}]
	return [{"button": str(b2[0])}, {"text": "+"}, {"button": str(b2[1])}]


static func name_of(button: String, pad_style := "") -> String:
	var st := pad_style if pad_style != "" else style()
	if button == "lstick":
		return "Left stick"
	if button == "rstick":
		return "Right stick"
	return str((NAMES.get(st, NAMES["xbox"]) as Dictionary).get(button, button))


## The parts as words ("Hold RT", "View + A").
static func parts_words(p: Array, pad_style := "") -> String:
	var w: Array[String] = []
	for x in p:
		w.append(str(x["text"]) if x.has("text") else name_of(str(x["button"]), pad_style))
	return " ".join(w).replace(" + ", "+").replace("+", " + ")


static func texture(button: String, pad_style := "") -> Texture2D:
	var path := ART % [pad_style if pad_style != "" else style(), button]
	return load(path) if ResourceLoader.exists(path) else null


## Hint, tip or message text with its keys named as the pad's buttons, while
## the pad is in use; otherwise the text as it is. Only key words the text
## marks as keys are changed: a click word, a key after press/hold/tap, a key
## in brackets, Tab and Esc. The rest of the sentence is left alone.
static func words(text: String) -> String:
	if text == "":
		return text
	if not active():
		return KeyBinds.words(text)   # the keys the player put them on
	return words_for(text, _keys(), style())


static func words_for(text: String, keys: Dictionary, pad_style: String) -> String:
	var name := func(k: String) -> String: return parts_words(parts(k, keys), pad_style)   # "" when no button sends it
	# A capital before a verb is a key: "H skips", "Z gets you up" (not "20 C is").
	var re := RegEx.create_from_string("(?<!\\d )\\b([B-HJ-Z]) (?!(?:is|as|was|has)\\b)(?=[a-z]+s\\b)")
	var s := _each(re, text, func(m: RegExMatch) -> String:
		var n: String = name.call(m.get_string(1))
		return m.get_string(0) if n == "" else n + " ")
	# "WASD to fly", "the WASD keys".
	s = _each(RegEx.create_from_string("\\b(?:the )?WASD(?: keys)?\\b"), s, func(m: RegExMatch) -> String:
		return ("The " if m.get_start() == 0 else "the ") + name.call("WASD").to_lower())
	# "hold the left mouse button", "right mouse on it": the button's name.
	re = RegEx.create_from_string("(?i)\\b(shift\\+)?(?:the )?(left|right) mouse(?: button)?\\b")
	s = _each(re, s, func(m: RegExMatch) -> String:
		var n: String = name.call(_click_key(m.get_string(1), m.get_string(2)))
		return m.get_string(0) if n == "" else n)
	s = _clicks(s, name)
	re = RegEx.create_from_string("\\b(press|Press|hold|Hold|tap|Tap) ((?:Shift\\+|Ctrl\\+)?(?:[A-Z]|Tab|Space|Esc))\\b")
	s = _each(re, s, func(m: RegExMatch) -> String:
		var n: String = name.call(m.get_string(2))
		return m.get_string(0) if n == "" else "%s %s" % [m.get_string(1), n])
	re = RegEx.create_from_string("\\(((?:Shift\\+|Ctrl\\+)?(?:[A-Z]|Tab|Space|Esc))\\)")
	s = _each(re, s, func(m: RegExMatch) -> String:
		var n: String = name.call(m.get_string(1))
		return m.get_string(0) if n == "" else "(%s)" % n)
	re = RegEx.create_from_string("\\b(Tab|Esc)\\b")
	return _each(re, s, func(m: RegExMatch) -> String:
		var n: String = name.call(m.get_string(1))
		return m.get_string(0) if n == "" else n)


static func _click_key(shift: String, side: String) -> String:
	return ("Shift+" if shift != "" else "") + ("LMB" if side.to_lower() == "left" else "RMB")


## Click words by what the sentence does with them: "right-click a stick" is
## "press LT a stick"-like, "hold right click" is "hold LT", "a right click"
## "a press of LT", and "right click picks it up" "LT picks it up".
static func _clicks(text: String, name: Callable) -> String:
	var re := RegEx.create_from_string("(?i)\\b(hold(?:ing|s)? |a )?(shift\\+)?(?:(left|right)([- ])click(?:s|ing)?|(LMB|RMB))\\b(?= ([a-z]+))?")
	return _each(re, text, func(m: RegExMatch) -> String:
		var said := m.get_string(0)
		var before := m.get_string(1)
		var bare := m.get_string(5)
		var side := m.get_string(3) if bare == "" else ("left" if bare.to_upper() == "LMB" else "right")
		var n: String = name.call(_click_key(m.get_string(2), side))
		if n == "":
			return said
		if before.to_lower().begins_with("hold") or bare != "":
			return before + n
		if before != "":
			return before + "press of " + n
		if m.get_string(4) == " " and m.get_string(6) in DOES:
			return n
		var cap := said.left(1) == said.left(1).to_upper()
		if m.get_string(2) != "":   # "Shift" is a capital anywhere: only a sentence's first word is "Press"
			var ahead := text.left(m.get_start()).strip_edges()
			cap = ahead == "" or ahead.right(1) in [".", "!", "?", ":"]
		return ("Press " if cap else "press ") + n)


## `s` with every match of `re` replaced by `f(match)`.
static func _each(re: RegEx, s: String, f: Callable) -> String:
	var out := ""
	var at := 0
	for m in re.search_all(s):
		out += s.substr(at, m.get_start() - at) + str(f.call(m))
		at = m.get_end()
	return out + s.substr(at)


## A target-box key badge for the pad: the pictures in a row, with "Hold"
## and "+" as small words; null when the key has no pad button.
static func badge(key: String, font_size: int, possible: bool) -> Control:
	var p := parts(key)
	if p.is_empty():
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in p:
		if x.has("text"):
			var l := Label.new()
			l.text = str(x["text"])
			l.add_theme_font_size_override("font_size", font_size)
			l.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05) if possible else UiStyle.TEXT_DIM)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(l)
			continue
		var tex := texture(str(x["button"]))
		if tex == null:
			return null
		var r := TextureRect.new()
		r.texture = tex
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(22, 22)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not possible:
			r.modulate = Color(1, 1, 1, 0.5)
		r.tooltip_text = name_of(str(x["button"]))
		row.add_child(r)
	return row
