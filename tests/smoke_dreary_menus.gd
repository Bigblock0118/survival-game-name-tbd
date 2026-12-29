extends RefCounted
## Smoke checks for the dreary menus and models (Block, 2026-12-29;
## docs/art_mood.md): small text is set larger, made things are drawn used,
## and Options stays on the screen.


static func run(t) -> void:
	print("-- dreary menus and models")
	var saved: Dictionary = (GameSettings._values() as Dictionary).duplicate()
	_text(t)
	_wear(t)
	_options(t)
	Engine.set_meta(GameSettings.META, saved)
	TextSize.apply(t.get_root())


static func _text(t) -> void:
	GameSettings.reset(false)
	t.check(TextSize.shown(11) == 13 and TextSize.shown(15) == 17 and TextSize.shown(16) == 16 and TextSize.px(11) == 11,
		"small menu text is set 2 px larger; headings and drawn text are as before")
	t.check(UiStyle.theme().default_font_size == 17, "so plain menu text is 17 px")


static func _wear(t) -> void:
	var made := ["wooden_spade", "bark_basket", "leather_tunic", "hunter_vest", "clay_pot", "mud_brick", "hauler.travois#Frame"]
	var bare := ["stick", "grain_flatbread", "raspberries", "picked_ore", "copper_axe", "plant.nettle#Leaves", "fire.campfire#Stones"]
	var wrong := made.filter(func(k: String) -> bool: return ModelWear.of(k) != ModelWear.USED)
	wrong.append_array(bare.filter(func(k: String) -> bool: return ModelWear.of(k) != ModelWear.NONE))
	t.check(wrong.is_empty(), "made things are drawn used; food, ore, raw stuff, fire, plants and fresh metal are not %s" % str(wrong))
	t.check(_drawn_wear(VoxelItems.mesh("wooden_spade")) == 1.0 and _drawn_wear(VoxelItems.mesh("stick")) == 0.0,
		"a wooden spade's model is drawn used and a stick's is not")
	var piece := VoxelShapes.new(0.02)
	var nest := VoxelShapes.new(0.02, true)
	for g: VoxelShapes in [piece, nest]:
		g.put(Vector3i.ZERO, Color(0.5, 0.4, 0.3))
	t.check(_drawn_wear(piece.mesh()) == 1.0 and _drawn_wear(nest.mesh()) == 0.0,
		"a placed piece is drawn used and a natural shape is not")


static func _drawn_wear(m: Mesh) -> float:
	var mat := m.surface_get_material(0) as ShaderMaterial
	var w: Variant = mat.get_shader_parameter("wear")
	return 0.0 if w == null else float(w)


static func _options(t) -> void:
	var window: Vector2i = t.get_root().size
	t.get_root().size = Vector2i(1280, 720)
	GameSettings.set_value("accessibility", "text_size", 150, false)
	var op := OptionsPanel.new()
	op.persist = false
	t.get_root().add_child(op)
	TextSize.apply(op)
	op.open()
	var drawn := Rect2(op.position, op.size * op.scale)
	t.check(Rect2(Vector2.ZERO, op.get_viewport_rect().size).grow(1.0).encloses(drawn),
		"Options is drawn small enough to stay on the screen at 150%% text (%s in %s)" % [str(drawn), str(op.get_viewport_rect().size)])
	op.free()
	t.get_root().size = window
