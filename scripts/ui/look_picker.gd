class_name LookPicker
extends VBoxContainer
## The choices for a character's look on the character creator (PlayerLook,
## CharacterCreator; asked for by Block, 2026-12-23, "easy to understand and
## follows the style in place"). Two sections, Figure (body, height, build) and
## Face and hair (skin, hair colour, hair style, beard, eyes), one row each:
## a label, then every choice shown at once, as the game's keycap buttons for
## words and as colour swatches for colours, with the chosen one's name at the
## row's end. Height steps with arrows and shows the height through Units.
## It changes nothing itself: a choice calls on_body with "male" or "female",
## or on_look with the whole look (PlayerLook.sanitize form, without the body).

const LABEL_W := 70.0
const SWATCH := Vector2(28, 28)

var _on_body: Callable
var _on_look: Callable
var _sel := {"class": 0, "body": 0, "height": 2, "build": 1, "skin": 2, "hair": 2, "style": 0, "beard": 0, "eyes": 0,
	"brow": 0, "nose": 0, "jaw": 0}
var _buttons := {}   # part -> Array of Buttons (not height)
var _names := {}     # part -> Label with the chosen one's name
var _height_label: Label
var _class_text: Label
var _body_text: Label


func setup(on_body: Callable = Callable(), on_look: Callable = Callable()) -> LookPicker:
	_on_body = on_body
	_on_look = on_look
	add_theme_constant_override("separation", 6)
	# The class (Classes; Block, 2026-12-23): a trade with a head start in two
	# kinds of work, small strengths and a small weakness, and its own tunic
	# and face paint. What it does is spelled out under the buttons.
	_section("Class (your trade)")
	var names: Array = []
	for id in Classes.ids():
		names.append(Classes.name_of(str(id)))
	_words("class", "Class", names)
	_class_text = Label.new()
	_class_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_text.custom_minimum_size = Vector2(LABEL_W + 480, 0)
	_class_text.add_theme_font_size_override("font_size", 13)
	_class_text.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	add_child(_class_text)
	_section("Figure")
	_words("body", "Body", ["Male", "Female"])
	_height_row()
	_words("build", "Build", _named(PlayerLook.BUILDS, PlayerLook.BUILD_NAMES))
	# What height and build do in play (BodyBuild, question 3203).
	_body_text = Label.new()
	_body_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_text.custom_minimum_size = Vector2(LABEL_W + 480, 0)
	_body_text.add_theme_font_size_override("font_size", 13)
	_body_text.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	add_child(_body_text)
	_section("Face and hair")
	_swatches("skin", "Skin", PlayerLook.SKIN_TONES)
	_swatches("hair", "Hair", PlayerLook.HAIR_COLOURS)
	_words("style", "Style", _named(PlayerLook.STYLES, PlayerLook.STYLE_NAMES))
	_words("beard", "Beard", _named(PlayerLook.BEARDS, PlayerLook.BEARD_NAMES))
	_swatches("eyes", "Eyes", PlayerLook.EYE_COLOURS)
	# Face shapes (question 3202).
	_words("brow", "Brow", _named(PlayerLook.BROWS, PlayerLook.BROW_NAMES))
	_words("nose", "Nose", _named(PlayerLook.NOSES, PlayerLook.NOSE_NAMES))
	_words("jaw", "Jaw", _named(PlayerLook.JAWS, PlayerLook.JAW_NAMES))
	_refresh()
	return self


static func _named(keys: Array, names: Dictionary) -> Array:
	var out: Array = []
	for k in keys:
		out.append(str(names[k]))
	return out


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiStyle.heading_font())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", UiStyle.ACCENT)
	add_child(l)


func _row(label: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 4)
	add_child(r)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(LABEL_W, 0)
	l.add_theme_font_size_override("font_size", 14)
	r.add_child(l)
	return r


func _words(part: String, label: String, items: Array) -> void:
	var r := _row(label)
	var list: Array = []
	for i in items.size():
		var b := Button.new()
		b.name = "%s_%d" % [part, i]
		b.text = str(items[i])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func() -> void: choose(part, i))
		r.add_child(b)
		list.append(b)
	_buttons[part] = list


func _swatches(part: String, label: String, colours: Array) -> void:
	var r := _row(label)
	var list: Array = []
	for i in colours.size():
		var b := Button.new()
		b.name = "%s_%d" % [part, i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = SWATCH
		b.tooltip_text = str(colours[i][0])
		var c: Color = colours[i][1]
		b.add_theme_stylebox_override("normal", _swatch_box(c, UiStyle.LEATHER_EDGE, 2))
		b.add_theme_stylebox_override("hover", _swatch_box(c, UiStyle.TEXT_DIM, 2))
		b.add_theme_stylebox_override("pressed", _swatch_box(c, UiStyle.ACCENT, 3))
		b.add_theme_stylebox_override("hover_pressed", _swatch_box(c, UiStyle.ACCENT, 3))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func() -> void: choose(part, i))
		r.add_child(b)
		list.append(b)
	var nm := Label.new()
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	nm.custom_minimum_size = Vector2(80, 0)
	r.add_child(nm)
	_names[part] = nm
	_buttons[part] = list


static func _swatch_box(c: Color, edge: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_corner_radius_all(3)
	return s


func _height_row() -> void:
	var r := _row("Height")
	var less := Button.new()
	less.name = "height_less"
	less.text = "<"
	less.focus_mode = Control.FOCUS_NONE
	less.tooltip_text = "Shorter"
	less.pressed.connect(func() -> void: choose("height", int(_sel["height"]) - 1))
	r.add_child(less)
	_height_label = Label.new()
	_height_label.custom_minimum_size = Vector2(160, 0)
	_height_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_height_label.add_theme_font_size_override("font_size", 14)
	r.add_child(_height_label)
	var more := Button.new()
	more.name = "height_more"
	more.text = ">"
	more.focus_mode = Control.FOCUS_NONE
	more.tooltip_text = "Taller"
	more.pressed.connect(func() -> void: choose("height", int(_sel["height"]) + 1))
	r.add_child(more)


## Pick choice i of part ("body", "height", "build", "skin", "hair", "style",
## "beard", "eyes"), as a click does, and tell the creator.
func choose(part: String, i: int) -> void:
	var n := PlayerLook.HEIGHTS.size() if part == "height" else (_buttons[part] as Array).size()
	_sel[part] = clampi(i, 0, n - 1)
	_refresh()
	if part == "body":
		if _on_body.is_valid():
			_on_body.call(body())
	elif _on_look.is_valid():
		_on_look.call(look())


## Show look (PlayerLook.of form, with "body") without calling back.
func show_look(lk: Dictionary) -> void:
	_sel["class"] = maxi(0, Classes.ids().find(Classes.sanitize(lk.get("class", Classes.DEFAULT))))
	_sel["body"] = maxi(0, PlayerModel.BODIES.find(str(lk.get("body", "male"))))
	_sel["height"] = int(lk.get("height", 2))
	_sel["build"] = maxi(0, PlayerLook.BUILDS.find(str(lk.get("build", "average"))))
	_sel["skin"] = int(lk.get("skin", 2))
	_sel["hair"] = int(lk.get("hair", 2))
	_sel["style"] = maxi(0, PlayerLook.STYLES.find(str(lk.get("style", "short"))))
	_sel["beard"] = maxi(0, PlayerLook.BEARDS.find(str(lk.get("beard", "none"))))
	_sel["eyes"] = int(lk.get("eyes", 0))
	_sel["brow"] = maxi(0, PlayerLook.BROWS.find(str(lk.get("brow", "straight"))))
	_sel["nose"] = maxi(0, PlayerLook.NOSES.find(str(lk.get("nose", "straight"))))
	_sel["jaw"] = maxi(0, PlayerLook.JAWS.find(str(lk.get("jaw", "average"))))
	_refresh()


func _refresh() -> void:
	for part in _buttons:
		var list: Array = _buttons[part]
		for i in list.size():
			(list[i] as Button).set_pressed_no_signal(i == int(_sel[part]))
	var table := {"skin": PlayerLook.SKIN_TONES, "hair": PlayerLook.HAIR_COLOURS, "eyes": PlayerLook.EYE_COLOURS}
	for part in _names:
		(_names[part] as Label).text = str((table[part] as Array)[int(_sel[part])][0])
	if _body_text != null:
		var bl := BodyBuild.lines(int(_sel["height"]), str(PlayerLook.BUILDS[int(_sel["build"])]))
		_body_text.text = "\n".join(bl) if not bl.is_empty() else "Average height and build: no change in play."
	if _class_text != null:
		var id := str(Classes.ids()[int(_sel["class"])])
		_class_text.text = "%s\n%s" % [str(Classes.spec(id).get("blurb", "")), "\n".join(Classes.lines(id))]
	if _height_label != null:
		var tall := PlayerModel.HEIGHT * PlayerLook.height_scale(look()) * (PlayerModel.FEMALE_SCALE if body() == "female" else 1.0)
		_height_label.text = "%s, %s" % [PlayerLook.HEIGHTS[int(_sel["height"])][0], Units.length(tall, 2)]


## The look shown (PlayerLook.sanitize form, without the body).
func look() -> Dictionary:
	var out := PlayerLook.sanitize({
		"skin": _sel["skin"], "hair": _sel["hair"], "eyes": _sel["eyes"], "height": _sel["height"],
		"style": PlayerLook.STYLES[int(_sel["style"])],
		"beard": PlayerLook.BEARDS[int(_sel["beard"])],
		"build": PlayerLook.BUILDS[int(_sel["build"])],
		"brow": PlayerLook.BROWS[int(_sel["brow"])],
		"nose": PlayerLook.NOSES[int(_sel["nose"])],
		"jaw": PlayerLook.JAWS[int(_sel["jaw"])],
	})
	out["class"] = str(Classes.ids()[int(_sel["class"])])
	return out


func body() -> String:
	return PlayerModel.BODIES[int(_sel["body"])]


## The index chosen for part.
func selected(part: String) -> int:
	return int(_sel[part])
