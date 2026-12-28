class_name HudMeters
extends PanelContainer
## The meters, top left (Block, 2026-12-28): bars with their numbers for
## health, food and water, a small sign each for body heat, exhaustion and wet
## clothes, and chips only for urgent things nothing else here shows. A meter
## that needs no attention shrinks to its small picture, and a sign to its
## picture without the word; a bar comes back with its number when it reaches a
## stage or jumps (a hurt, a meal, a drink). The exact figures (temperatures,
## hours, kcal, diet) are on the inventory screen.

const GOOD := Color(0.45, 0.8, 0.45)
const WARN := Color(0.95, 0.75, 0.3)
const BAD := Color(0.9, 0.35, 0.25)
const COLD := Color(0.5, 0.72, 1.0)
const BAR_W := 200.0
const FINE_BAR_A := 0.85
const FINE_SIGN_A := 0.45
const PIP := 20
const PIPPED: Array[String] = ["Health", "Food", "Water"]
const JUMP := 0.01            # a change this big between looks is something that happened
const JUMP_SHOW_MS := 6000    # how long the bar stays after it
## Chips shown here whatever their colour; every other chip must be urgent
## (red) to be shown. Tab still lists them all (HudStatus.explained).
const ALWAYS_SHOWN: Array[String] = ["Losing heat", "Heating up"]

## key -> [ProgressBar or null, word Label, number Label, row Control]
var rows := {}
var _pips := {}    # key -> the small picture standing in for a calm bar
var _last := {}    # key -> the bar's fill at the last look
var _until := {}   # key -> show the bar until this time (msec)
var chips: HFlowContainer
var _chips_key := ""


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.leather(HUD.PANEL_BG))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	for spec in [["Health", 24, 15], ["Food", 19, 13], ["Water", 19, 13], ["Breath", 19, 13]]:
		_add_bar(box, spec[0], spec[1], spec[2])
	(rows["Breath"][3] as Control).visible = false   # shows only while it is short
	var signs := HBoxContainer.new()
	signs.add_theme_constant_override("separation", 10)
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(signs)
	for key in PIPPED:
		var pip := _picture(signs, UiStyle.icon(str(UiStyle.METER_ART[key])), PIP)
		pip.modulate.a = FINE_SIGN_A
		pip.visible = false
		_pips[key] = pip
	for spec in [["Body", "body"], ["Clothes", "clothes"], ["Exhaustion", "rest"]]:
		_add_sign(signs, spec[0], UiStyle.icon(spec[1]))
	chips = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 3)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.visible = false
	box.add_child(chips)


static func _label(parent: Control, size: int, outline := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func _picture(parent: Control, tex: Texture2D, px: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(px, px)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ic)
	return ic


func _add_bar(box: Control, key: String, height: int, font_size: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var tex := GlanceIcons.icon("air") if key == "Breath" else UiStyle.icon(str(UiStyle.METER_ART[key]))
	_picture(row, tex, 26 if key == "Health" else 22).custom_minimum_size.x = 28
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(BAR_W, height)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("fill", muted_fill(key))
	bar.add_theme_stylebox_override("background", UiStyle.meter_track())
	row.add_child(bar)
	var num := _label(bar, font_size, true)
	num.set_anchors_preset(Control.PRESET_FULL_RECT)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var word := _label(row, 15)
	word.custom_minimum_size = Vector2(96, 0)
	rows[key] = [bar, word, num, row]


func _add_sign(parent: Control, key: String, tex: Texture2D) -> void:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 6)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cell)
	_picture(cell, tex, 28)
	var word := _label(cell, 15)
	rows[key] = [null, word, word, cell]


## The meter's own art (Block's), greyed and darkened so it is calm to look at
## (Block, 2026-12-28: "shouldn't be such bright colors").
static func muted_fill(key: String) -> StyleBox:
	var base := UiStyle.meter_fill(key)
	if not base is StyleBoxTexture:
		return base
	var sb := base.duplicate() as StyleBoxTexture
	var img := sb.texture.get_image()
	if img == null or img.is_empty():
		return sb
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color.from_hsv(c.h, c.s * 0.72, c.v * 0.66, c.a))
	sb.texture = ImageTexture.create_from_image(img)
	return sb


## Colour for a stage: green when fine, amber when it has started, red once it
## holds you back hard (no sprinting).
static func stage_color(st: Dictionary) -> Color:
	if st.is_empty():
		return GOOD
	return BAD if not bool(st.get("sprint", true)) else WARN


func _set_word(key: String, word: String, col: Color, fine: bool, fine_a: float) -> void:
	var r: Array = rows[key]
	(r[1] as Label).text = word
	(r[1] as Label).add_theme_color_override("font_color", UiStyle.TEXT if fine else UiStyle.TEXT.lerp(col, 0.85))
	(r[3] as Control).modulate.a = fine_a if fine else 1.0
	if r[0] == null:   # a calm sign is its picture alone
		(r[1] as Label).visible = not fine


func _set_bar(key: String, frac: float, number: String, word: String, col: Color, fine: bool) -> void:
	var r: Array = rows[key]
	(r[0] as ProgressBar).value = clampf(frac, 0.0, 1.0)
	(r[2] as Label).text = number
	_set_word(key, word, col, fine, FINE_BAR_A)
	if not _pips.has(key):
		return
	var now := Time.get_ticks_msec()
	if _last.has(key) and absf(frac - float(_last[key])) >= JUMP:
		_until[key] = now + JUMP_SHOW_MS
	_last[key] = frac
	var calm := fine and now >= int(_until.get(key, 0))
	(r[3] as Control).visible = not calm
	(_pips[key] as Control).visible = calm


## Everything on the meters from the player's vitals.
func set_vitals(v: Dictionary) -> void:
	var hs := Survival.health_stage(v)
	_set_bar("Health", Survival.health(v) / 100.0, str(roundi(Survival.health(v))),
		"" if hs.is_empty() else Survival.health_name(v), stage_color(hs), hs.is_empty())
	var nu := Survival.cfg("nutrition")
	var fs := Survival.food_stage(v)
	var fed := float(v["kcal"]) / float(nu["max_kcal"])
	var full := float(v["stomach"]) > float(nu["stomach_size"]) - 10.0   # no more fits just now
	_set_bar("Food", fed, "%d%%" % roundi(fed * 100.0),
		("Full" if full else "") if fs.is_empty() else Survival.food_name(v), stage_color(fs), fs.is_empty() and not full)
	var ws := Survival.water_stage(v)
	_set_bar("Water", float(v["water"]) / 100.0, "%d%%" % roundi(float(v["water"])),
		"" if ws.is_empty() else Survival.water_name(v), stage_color(ws), ws.is_empty())
	var br := float(v.get("breath", 100.0))
	(rows["Breath"][3] as Control).visible = br < 99.5
	_set_bar("Breath", br / 100.0, "%d%%" % roundi(br), "Drowning!" if br <= 0.0 else "", GOOD if br > 30.0 else BAD, false)
	var ts := Survival.temp_stage(v)
	var hot := SummerHeat.hot_stage(v)
	if not ts.is_empty():
		_set_word("Body", Survival.temp_name(v), COLD if bool(ts.get("sprint", true)) else BAD, false, FINE_SIGN_A)
	elif not hot.is_empty():
		_set_word("Body", "Hot", BAD if not bool(hot.get("sprint", true)) else WARN, false, FINE_SIGN_A)
	else:
		_set_word("Body", "Warm", GOOD, true, FINE_SIGN_A)
	var wt := Survival.wet_stage(v)
	_set_word("Clothes", "Dry" if wt.is_empty() else Survival.wet_name(v), COLD, wt.is_empty(), FINE_SIGN_A)
	var rs := Survival.rest_stage(v)
	var asleep := bool(v.get("asleep", false))
	_set_word("Exhaustion", "Asleep" if asleep else ("Rested" if rs.is_empty() else Survival.rest_name(v)),
		stage_color(rs), rs.is_empty() and not asleep, FINE_SIGN_A)


## The urgent badges (HudStatus.badges); the rest stay on the Tab panel.
static func urgent(badges: Array) -> Array:
	var out := []
	for b in badges:
		if (b[1] as Color) == HudStatus.BAD or ALWAYS_SHOWN.has(str(b[0])):
			out.append(b)
	return out


func set_status(badges: Array) -> void:
	var shown := urgent(badges)
	var key := str(shown)
	if key == _chips_key:
		return
	_chips_key = key
	for c in chips.get_children():
		chips.remove_child(c)
		c.queue_free()
	for b in shown:
		var chip := PanelContainer.new()
		# Hoverable for its tooltip whenever the mouse is free (Tab, Esc);
		# the Tab panel also spells every badge out (HudStatus.explained).
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.add_theme_stylebox_override("panel", UiStyle.chip())
		var l := _label(chip, 14)
		l.text = str(b[0])
		l.add_theme_color_override("font_color", (b[1] as Color).lerp(Color.WHITE, 0.45))
		chip.tooltip_text = str(b[2])
		chips.add_child(chip)
	chips.visible = not shown.is_empty()
