class_name LookPicker
extends GridContainer
## The pickers for a character's look (PlayerLook; asked for by Block,
## 2026-12-23): body, height, build, skin tone, hair colour, hair style, beard
## and eye colour, one drop-down each with a label beside it. Used on the
## character creator (CharacterCreator). It changes nothing itself: picking
## calls on_body with "male" or "female", or on_look with the whole look
## (PlayerLook.sanitize form, without the body).

var _on_body: Callable
var _on_look: Callable
var _picks := {}   # part -> OptionButton
var _quiet := false


func setup(on_body: Callable = Callable(), on_look: Callable = Callable()) -> LookPicker:
	_on_body = on_body
	_on_look = on_look
	columns = 2
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 2)
	_add("body", "Body", ["Male", "Female"])
	_add("height", "Height", _names(PlayerLook.HEIGHTS))
	var builds: Array = []
	for bu in PlayerLook.BUILDS:
		builds.append(PlayerLook.BUILD_NAMES[bu])
	_add("build", "Build", builds)
	_add("skin", "Skin", _names(PlayerLook.SKIN_TONES))
	_add("hair", "Hair", _names(PlayerLook.HAIR_COLOURS))
	var styles: Array = []
	for st in PlayerLook.STYLES:
		styles.append(PlayerLook.STYLE_NAMES[st])
	_add("style", "Style", styles)
	var beards: Array = []
	for bd in PlayerLook.BEARDS:
		beards.append(PlayerLook.BEARD_NAMES[bd])
	_add("beard", "Beard", beards)
	_add("eyes", "Eyes", _names(PlayerLook.EYE_COLOURS))
	return self


static func _names(list: Array) -> Array:
	var out: Array = []
	for row in list:
		out.append(str(row[0]))
	return out


func _add(part: String, label: String, items: Array) -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 12)
	add_child(l)
	var ob := OptionButton.new()
	ob.name = part.capitalize()
	ob.focus_mode = Control.FOCUS_NONE
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.add_theme_font_size_override("font_size", 12)
	for it in items:
		ob.add_item(str(it))
	ob.item_selected.connect(func(_i: int) -> void: _picked(part))
	add_child(ob)
	_picks[part] = ob


## Show look (PlayerLook.of form, with "body") without calling back.
func show_look(look: Dictionary) -> void:
	_quiet = true
	_select("body", maxi(0, PlayerModel.BODIES.find(str(look.get("body", "male")))))
	_select("skin", int(look.get("skin", 2)))
	_select("hair", int(look.get("hair", 2)))
	_select("style", maxi(0, PlayerLook.STYLES.find(str(look.get("style", "short")))))
	_select("beard", maxi(0, PlayerLook.BEARDS.find(str(look.get("beard", "none")))))
	_select("eyes", int(look.get("eyes", 0)))
	_select("height", int(look.get("height", 2)))
	_select("build", maxi(0, PlayerLook.BUILDS.find(str(look.get("build", "average")))))
	_quiet = false


func _select(part: String, i: int) -> void:
	var ob: OptionButton = _picks[part]
	if ob.selected != i:
		ob.select(i)


## The look the pickers show (PlayerLook.sanitize form, without the body).
func look() -> Dictionary:
	return PlayerLook.sanitize({
		"skin": (_picks["skin"] as OptionButton).selected,
		"hair": (_picks["hair"] as OptionButton).selected,
		"style": PlayerLook.STYLES[maxi(0, (_picks["style"] as OptionButton).selected)],
		"beard": PlayerLook.BEARDS[maxi(0, (_picks["beard"] as OptionButton).selected)],
		"eyes": (_picks["eyes"] as OptionButton).selected,
		"height": (_picks["height"] as OptionButton).selected,
		"build": PlayerLook.BUILDS[maxi(0, (_picks["build"] as OptionButton).selected)],
	})


func body() -> String:
	return PlayerModel.BODIES[maxi(0, (_picks["body"] as OptionButton).selected)]


func pick(part: String) -> OptionButton:
	return _picks.get(part)


func _picked(part: String) -> void:
	if _quiet:
		return
	if part == "body":
		if _on_body.is_valid():
			_on_body.call(body())
	elif _on_look.is_valid():
		_on_look.call(look())
