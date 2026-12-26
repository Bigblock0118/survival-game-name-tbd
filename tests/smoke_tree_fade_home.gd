extends RefCounted
## Built trees hand over to their far view without dotted crowns (Block,
## 2026-12-26, pull request 885): each part fades by its tree's distance, not
## its own (EntityViews.fade_home, read by entity_textured.gdshader's
## fade_home_origin), and a deciduous far view takes the leaf cards' spring
## lift, not the pack models'.


## The shader's fade_home_origin, written out again in GDScript.
static func _decode(a: float) -> Vector3:
	var q := -1.0 - a
	var qy := floorf(q / 16384.0)
	q -= qy * 16384.0
	var qz := floorf(q / 128.0)
	var qx := q - qz * 128.0
	return Vector3(qx - 64.0, qy - 128.0, qz - 64.0) * 0.25


static func run(t) -> void:
	var worst := 0.0
	for off: Vector3 in [Vector3.ZERO, Vector3(3.25, -12.5, -4.75), Vector3(-15.75, 31.75, 15.75), Vector3(0.1, -0.1, 7.6)]:
		var a := EntityViews.fade_home(off)
		# Stored as a 32-bit float in the instance colour (Forward+).
		var stored := PackedFloat32Array([a])[0]
		worst = maxf(worst, (_decode(stored) - off).length())
		t.check(a < -0.5, "a packed way home is below -0.5, where the shader reads it (%s -> %s)" % [str(off), str(a)])
	t.check(worst <= 0.22, "the way home comes back within a quarter metre a side (worst %.3f m)" % worst)
	t.check(_decode(EntityViews.fade_home(Vector3(40.0, 99.0, -40.0))).is_equal_approx(Vector3(15.75, 31.75, -15.75)),
		"a way home past its range is clamped, not wrapped")
	var shader_src: String = (load("res://scripts/entities/entity_textured.gdshader") as Shader).code
	t.check(shader_src.contains("fade_levels(fade_home_origin(MODEL_MATRIX[3].xyz, COLOR.a)"),
		"built tree parts fade by the origin their colour points home to")

	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var base := Vector3(20.5, 3.0, -7.5)
	var tree := {"type": "tree", "species": "elm", "height": 16.0, "radius": 0.35, "pos": base, "id": 9001}
	var lists := {}
	for key in EntityViews.TREE_PARTS:
		lists[key] = []
	views._tree_parts(tree, lists)
	var parts := 0
	var homed := 0
	var off_by := 0.0
	for key in lists:
		for part in lists[key]:
			var col: Color = part[1]
			parts += 1
			if col.r >= 2.0:
				continue   # a trunk with a bark change keeps its alpha
			if col.a < -0.5:
				homed += 1
				off_by = maxf(off_by, ((part[0] as Transform3D).origin + _decode(col.a)).distance_to(base))
	t.check(parts > 0 and homed > 0 and off_by <= 0.25,
		"an elm's parts point home to its base (%d of %d parts, worst %.3f m off)" % [homed, parts, off_by])

	var look := views._impostor_look("elm#0")
	if look.has("material"):
		var lift: Vector3 = (look["material"] as ShaderMaterial).get_shader_parameter("spring_lift")
		t.check(lift.is_equal_approx(SeasonLook.card_lift()) and not lift.is_equal_approx(SeasonLook.model_lift()),
			"a built elm's far view takes the leaf cards' spring lift (%s)" % str(lift))
	else:
		t.check(false, "elm has a built far view")
	views.queue_free()
	ents.queue_free()
