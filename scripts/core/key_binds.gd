class_name KeyBinds
## The keys the player can change (asked for by Block, 2026-12-28: "Keys can't
## be changed"; docs/design/key-binds.md). Every keyboard read in play asks for
## a named action here ("use", "drop", "sprint") instead of a key, and this
## says which key or extra mouse button the player has on it.
##
## The defaults are the keys the game always had. Hints, tips and guide pages
## go on writing those default keys ("press E"): `words` and `badge` put the
## player's own key in where the text is shown, as PadPrompts does for a
## gamepad, so no text has to know about a changed key.
##
## Like GameSettings these are player settings in user://settings.cfg (section
## "keys", only the changed ones), never in the save or sent in co-op. Tests
## pass persist = false.
##
## Not here, because they stay as they are: left and right click and the wheel,
## Esc, Enter, the arrow keys in menus, F1 to F10, and Shift or Ctrl held with
## a click or another key.

const SECTION := "keys"
const META := "key_binds"             # Engine meta: {action: code}
const META_DEFAULTS := "key_binds_defaults"   # Engine meta: defaults(), only read
const META_STAMP := "key_binds_stamp" # Engine meta: goes up with every change
const GROUP := "key_text"             # nodes whose text or tooltip names keys (label, tooltip)
const NONE := 0                       # an action with no key

## Every action: [id, group, what it does, default key]. A code is a Key, or
## minus a MouseButton for the wheel button and the side buttons.
const ACTIONS := [
	["forward", "Moving", "Walk forward", KEY_W],
	["back", "Moving", "Walk back", KEY_S],
	["left", "Moving", "Walk left", KEY_A],
	["right", "Moving", "Walk right", KEY_D],
	["jump", "Moving", "Jump, swim up, let go", KEY_SPACE],
	["sprint", "Moving", "Sprint", KEY_SHIFT],
	["sneak", "Moving", "Sneak, swim down", KEY_CTRL],
	["use", "Hands", "Use, open, take (hold: take it all)", KEY_E],
	["drop", "Hands", "Set down what you hold", KEY_Q],
	["offhand", "Hands", "Swap with the off-hand", KEY_F],
	["belt", "Hands", "Draw the next tool on the belt", KEY_X],
	["work", "Hands", "Join parts, turn an outline, mark a map", KEY_R],
	["pitch", "Hands", "Change how a piece goes down, snuff a light", KEY_C],
	["inspect", "Looking", "Inspect", KEY_I],
	["inventory", "Looking", "Inventory", KEY_TAB],
	["guide", "Looking", "Field guide", KEY_G],
	["map", "Looking", "Map", KEY_M],
	["coords", "Looking", "Block coordinates", KEY_N],
	["hint", "Looking", "Hide a hint, skip a tip", KEY_H],
	["sleep", "Other", "Sleep, wake up", KEY_Z],
	["emotes", "Other", "Gestures (hold)", KEY_B],
	["chat", "Other", "Chat in co-op", KEY_T],
	["fly", "Other", "Fly (testing)", KEY_V],
	["hotbar_1", "Hotbar", "Slot 1", KEY_1],
	["hotbar_2", "Hotbar", "Slot 2", KEY_2],
	["hotbar_3", "Hotbar", "Slot 3", KEY_3],
	["hotbar_4", "Hotbar", "Slot 4", KEY_4],
	["hotbar_5", "Hotbar", "Slot 5", KEY_5],
	["hotbar_6", "Hotbar", "Slot 6", KEY_6],
	["hotbar_7", "Hotbar", "Slot 7", KEY_7],
	["hotbar_8", "Hotbar", "Slot 8", KEY_8],
	["hotbar_9", "Hotbar", "Slot 9", KEY_9],
]
const HOTBAR := "hotbar_"
const WALK := ["forward", "left", "back", "right"]   # as "WASD" is written

## Keys nothing can be put on: menus, the function keys, and the system's.
const FIXED := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8,
	KEY_F9, KEY_F10, KEY_META, KEY_MENU, KEY_PRINT, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK]
## Shift and Ctrl change what a click or another key does, so only moving can
## sit on them: Ctrl on "drop" would drop everything each time.
const MODIFIERS := [KEY_SHIFT, KEY_CTRL]
const MOUSE := {MOUSE_BUTTON_MIDDLE: "Wheel button", MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}
## Guide pages written in a gamepad's own button names (X, Y, B): not keys.
const PAD_PAGES := ["entry:controller"]


# --- reading ------------------------------------------------------------------

## The key or button on an action now (NONE: not set).
static func code(action_id: String) -> int:
	return int(_binds().get(action_id, NONE))


## Whether an action's key is down now.
static func held(action_id: String) -> bool:
	var c := code(action_id)
	if c == NONE:
		return false
	return Input.is_mouse_button_pressed(-c as MouseButton) if c < 0 else Input.is_key_pressed(c as Key)


## The code of a key event or of an extra mouse button's; NONE for anything
## else, the left and right buttons and the wheel's turning included.
static func event_code(event: InputEvent) -> int:
	if event is InputEventKey:
		return int((event as InputEventKey).keycode)
	if event is InputEventMouseButton and MOUSE.has((event as InputEventMouseButton).button_index):
		return -int((event as InputEventMouseButton).button_index)
	return NONE


## A key (or extra mouse button) just gone down, not a held key repeating.
static func is_press(event: InputEvent) -> bool:
	return event_code(event) != NONE and event.is_pressed() and not event.is_echo()


## Whether an event is this action's key, going down or coming up.
static func hit(event: InputEvent, action_id: String) -> bool:
	var c := event_code(event)
	return c != NONE and c == code(action_id)


## The action an event's key is on, "" when it is on none.
static func action(event: InputEvent) -> String:
	return action_on(event_code(event))


## The action, or for a key that is on none the key itself: for a `match` that
## also handles the fixed keys (Esc, F1 to F10).
static func action_or_key(event: InputEvent) -> Variant:
	var a := action(event)
	if a != "":
		return a
	return event_code(event)


static func action_on(c: int) -> String:
	if c == NONE:
		return ""
	var b := _binds()
	for a in b:
		if int(b[a]) == c:
			return a
	return ""


## The hotbar slot (0 first) an event's key chooses, or -1.
static func hotbar_slot(event: InputEvent) -> int:
	var a := action(event)
	return int(a.substr(HOTBAR.length())) - 1 if a.begins_with(HOTBAR) else -1


## What the game's key `c` is now, for the gamepad (PadInput): its layout
## names the default keys, and a button for E must send whatever key the
## player has moved that action to. A key that is no action's default is
## itself.
static func moved_code(c: int) -> int:
	var a := _default_action(c)
	return code(a) if a != "" else c


# --- changing -----------------------------------------------------------------

## Puts a key on an action. A key already used by another action swaps: that
## one gets the key this one had.
## Returns {"ok": bool, "swapped": action id or "", "why": what stops it}.
static func bind(action_id: String, c: int, persist := true) -> Dictionary:
	var why := refusal(action_id, c)
	if why != "":
		return {"ok": false, "swapped": "", "why": why}
	var b := _binds()
	var other := action_on(c)
	if other == action_id:
		return {"ok": true, "swapped": "", "why": ""}
	if other != "":
		b[other] = int(b[action_id])
	b[action_id] = c
	_changed(persist)
	return {"ok": true, "swapped": other, "why": ""}


## Why a key can't go on an action, "" when it can.
static func refusal(action_id: String, c: int) -> String:
	if row(action_id).is_empty():
		return "There is no such action."
	if c == NONE or (c < 0 and not MOUSE.has(-c)):
		return "That button can't be used here."
	if c in FIXED:
		return "%s always does the same thing, so it can't be used here." % name_of(c)
	if c in MODIFIERS and not _moves(action_id):
		return "%s changes what clicks and other keys do, so only moving can use it." % name_of(c)
	var other := action_on(c)
	if other != "" and other != action_id and code(action_id) in MODIFIERS and not _moves(other):
		return "%s is on \"%s\", which can't take %s in its place. Move that one first." % [name_of(c), label_of(other), name_of(code(action_id))]
	return ""


static func reset(persist := true) -> void:
	Engine.set_meta(META, defaults())
	_changed(persist)


static func defaults() -> Dictionary:
	var d := {}
	for a in ACTIONS:
		d[a[0]] = int(a[3])
	return d


## Whether any key differs from the default. The HUD asks several times a frame,
## so the defaults are kept instead of being built again each time.
static func any_moved() -> bool:
	if not Engine.has_meta(META_DEFAULTS):
		Engine.set_meta(META_DEFAULTS, defaults())
	return _binds() != Engine.get_meta(META_DEFAULTS)


## Goes up with every change, for text that is only rebuilt when it differs.
static func stamp() -> int:
	return int(Engine.get_meta(META_STAMP)) if Engine.has_meta(META_STAMP) else 0


static func row(action_id: String) -> Array:
	for a in ACTIONS:
		if a[0] == action_id:
			return a
	return []


static func label_of(action_id: String) -> String:
	var r := row(action_id)
	return "" if r.is_empty() else ("Hotbar " + str(r[2]).to_lower() if r[1] == "Hotbar" else str(r[2]))


static func _moves(action_id: String) -> bool:
	var r := row(action_id)
	return not r.is_empty() and r[1] == "Moving"


static func _default_action(c: int) -> String:
	for a in ACTIONS:
		if int(a[3]) == c:
			return a[0]
	return ""


static func _changed(persist: bool) -> void:
	Engine.set_meta(META_STAMP, stamp() + 1)
	if persist:
		_save()


# --- the settings file ----------------------------------------------------------

static func _binds() -> Dictionary:
	if not Engine.has_meta(META):
		var cf := ConfigFile.new()
		var loaded := cf.load(Units.SETTINGS_PATH) == OK
		Engine.set_meta(META, read(cf if loaded else null))
	return Engine.get_meta(META)


## The keys from a settings file (null: none yet). A line the game can't read
## or wouldn't accept leaves the default, and a key named twice (a file edited
## by hand, or a new action whose default the player already uses) stays with
## the player's own choice, the other being left without one.
static func read(cf: ConfigFile) -> Dictionary:
	var out := defaults()
	if cf == null:
		return out
	var chosen := {}
	for a in ACTIONS:
		var id: String = a[0]
		if not cf.has_section_key(SECTION, id):
			continue
		var c := code_named(str(cf.get_value(SECTION, id)))
		if c == NONE or c in FIXED or (c in MODIFIERS and not _moves(id)) or chosen.has(c):
			continue
		chosen[c] = id
		out[id] = c
	for id in out:
		if chosen.has(out[id]) and chosen[out[id]] != id:
			out[id] = NONE
	return out


## Writes only the changed keys, by name, so a default changed in a later
## version still reaches a player who never touched it.
static func write(cf: ConfigFile) -> void:
	if cf.has_section(SECTION):
		cf.erase_section(SECTION)
	var b := _binds()
	for a in ACTIONS:
		if int(b[a[0]]) != int(a[3]) and int(b[a[0]]) != NONE:
			cf.set_value(SECTION, a[0], name_of(int(b[a[0]])))


static func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	write(cf)
	cf.save(Units.SETTINGS_PATH)


# --- names and text ---------------------------------------------------------------

static func name_of(c: int) -> String:
	if c == NONE:
		return "not set"
	return str(MOUSE.get(-c, "?")) if c < 0 else OS.get_keycode_string(c as Key)


static func code_named(s: String) -> int:
	for m in MOUSE:
		if MOUSE[m] == s:
			return -int(m)
	return int(OS.find_keycode_from_string(s))


## The name of the key an action is on now.
static func shown(action_id: String) -> String:
	return name_of(code(action_id))


## A key badge ("E", "Hold E", "Shift+R", "W / S") with the player's own keys.
static func badge(key: String) -> String:
	if not any_moved():
		return key
	if key.length() == 1:
		var a := _default_action(OS.find_keycode_from_string(key))
		return shown(a) if a != "" else key
	return words(key)


## Text that names the default keys ("Press E", "(Tab)", "WASD", "Shift+R")
## with the player's own keys in their place. Only moved keys change. Swapped
## keys (E on F and F on E) come out right, since the text is gone through once.
static func words(text: String) -> String:
	if text == "" or not any_moved():
		return text
	var out := ""
	var at := 0
	for m in _word_re().search_all(text):
		var w := m.get_string(0)
		var now := _word_now(w, text.substr(0, m.get_start()), text.substr(m.get_end(), 14))
		out += text.substr(at, m.get_start() - at) + now
		at = m.get_end()
	return out + text.substr(at)


static func _word_re() -> RegEx:
	if not Engine.has_meta("key_binds_re"):
		Engine.set_meta("key_binds_re", RegEx.create_from_string("(?<![\\w°'’-])(?:WASD|1-8|Tab|Space|Shift|Ctrl|[A-Z])(?![\\w'’-])"))
	return Engine.get_meta("key_binds_re")


## One word of a text: the player's key when it names a moved one, else the
## word as it is. A single capital is not always a key ("I", "A fire", "in a
## V", "20 C"), so those need the words round it to say so.
static func _word_now(w: String, before: String, after: String) -> String:
	if w == "WASD":
		var names := WALK.map(func(a: String) -> String: return shown(a))
		return ("" if names.all(func(n: String) -> bool: return n.length() == 1) else "/").join(names)
	if w == "1-8":
		for i in 8:
			if code(HOTBAR + str(i + 1)) != KEY_1 + i:
				return "your hotbar keys"
		return w
	var id := _default_action(OS.find_keycode_from_string(w))
	if id == "" or code(id) == int(row(id)[3]):
		return w
	if w == "Shift" or w == "Ctrl":
		# Held with a click or another key they stay Shift and Ctrl.
		for verb in [" sprint", " to sprint", " faster", " sneak", " to sneak", " down", " sinks"]:
			if after.begins_with(verb):
				return shown(id)
		return w
	if w.length() == 1:
		if before.ends_with("Ctrl+") and (w == "F" or w == "V"):
			return w   # Ctrl+F searches the guide, Ctrl+V pastes
		for article in ["a ", "an ", "the ", "The "]:
			if before.ends_with(article):
				return w
		if before.length() > 1 and before.ends_with(" ") and before[before.length() - 2].is_valid_int():
			return w
		if w == "I" or w == "A":
			var marked := before.ends_with("(") or before.ends_with("]") or before.ends_with("/") or before.ends_with("/ ")
			for verb in ["ress ", "old ", "ap ", "or "]:
				marked = marked or before.ends_with(verb)
			if not (marked or after.begins_with(" and D") or after.begins_with(" at ") and w == "I"):
				return w
	return shown(id)


## Sets a label's or button's text that names keys, and keeps it right when a
## key is changed later (refresh).
static func label(n: Control, text: String) -> void:
	n.set_meta("key_text", text)
	n.add_to_group(GROUP)
	n.set("text", words(text))


## The same for a tooltip.
static func tooltip(n: Control, text: String) -> void:
	n.set_meta("key_tip", text)
	n.add_to_group(GROUP)
	n.tooltip_text = words(text)


## After a change: every label and tooltip set through the two above.
static func refresh(tree: SceneTree) -> void:
	if tree == null:
		return
	for n in tree.get_nodes_in_group(GROUP):
		if n.has_meta("key_text"):
			n.set("text", words(str(n.get_meta("key_text"))))
		if n.has_meta("key_tip"):
			(n as Control).tooltip_text = words(str(n.get_meta("key_tip")))
