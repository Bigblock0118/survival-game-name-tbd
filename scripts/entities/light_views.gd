class_name LightViews
extends RefCounted
## The look of a lit torch or fat lamp (M5 lighting, Lights): a flame on a
## camera-facing quad (fire_flame.gdshader) and a flickering shadowless omni
## light. Used by the held view (ActionFeedback), other players
## (RemotePlayers) and lights set in the ground (EntityViews). A model marks
## where its flame burns with a child Node3D named "flame_at"
## (HeldModels builds the torch and lamp models with it). Look only.

const FLAME := "lit_flame"


## The flame anchor in a model, or null.
static func anchor(model: Node) -> Node3D:
	if model == null:
		return null
	return model.find_child("flame_at", true, false) as Node3D


## Show or clear the flame at `at` for the glow Lights.glow gave ({} = out).
## Rebuilds only when the kind or reach changes.
static func set_lit(at: Node3D, g: Dictionary) -> void:
	if at == null:
		return
	var key := "" if g.is_empty() else "%s|%.1f" % [g["kind"], float(g["range_m"])]
	if str(at.get_meta("lit_key", "")) == key:
		return
	at.set_meta("lit_key", key)
	var old := at.get_node_or_null(FLAME)
	if old != null:
		at.remove_child(old)
		old.queue_free()
	if key == "":
		return
	var f := Node3D.new()
	f.name = FLAME
	var torch := str(g["kind"]) == "torch"
	var fl := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.2) if torch else Vector2(0.035, 0.06)
	fl.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load(EntityViews.FLAME_SHADER)
	m.set_shader_parameter("kind", 0)
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("strength", 0.6 if torch else 0.25)
	m.render_priority = 1
	fl.material_override = m
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.position.y = q.size.y * 0.45
	f.add_child(fl)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.34) if torch else Color(1.0, 0.74, 0.45)
	light.omni_range = float(g["range_m"])
	light.light_energy = float(g["energy"])
	light.shadow_enabled = false
	light.position.y = 0.12 if torch else 0.05
	f.add_child(light)
	# Flicker: a loop of small random changes (a torch more than a lamp).
	var base := light.light_energy
	var amp := 0.25 if torch else 0.08
	var tw := light.create_tween().set_loops()
	for i in 6:
		tw.tween_property(light, "light_energy", base * randf_range(1.0 - amp, 1.0 + amp * 0.5), randf_range(0.07, 0.18))
	at.add_child(f)


## Keep a held flame standing upright whatever the hand or camera does
## (called each frame for held models).
static func upright(at: Node3D) -> void:
	if at == null:
		return
	var f := at.get_node_or_null(FLAME) as Node3D
	if f != null and f.is_inside_tree():
		var p := f.global_position
		f.global_transform = Transform3D(Basis(), p)
