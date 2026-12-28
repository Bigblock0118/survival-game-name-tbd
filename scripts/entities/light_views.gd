class_name LightViews
extends RefCounted
## The look of a lit torch or fat lamp (M5 lighting, Lights): a flame on a
## camera-facing quad (fire_flame.gdshader) and a flickering omni light. Used by the held view (ActionFeedback), other players
## (RemotePlayers) and lights set in the ground (EntityViews). A model marks
## where its flame burns with a child Node3D named "flame_at"
## (HeldModels builds the torch and lamp models with it). Look only.
##
## Held and placed lights cast shadows (asked for by Block) under the Graphics option
## "Firelight shadows", like fires: each holder (you, or another player) has
## its own visual layer (HOLDER_LAYERS, `mark_holder`) that its own light
## leaves out of its shadows (`shadow_caster_mask`), so the hand, arm and
## torch holding it don't throw a huge shadow over everything. Only the
## nearest MAX_SHADOWED held and placed lights to the camera cast shadows at once
## (`pick_shadows`, each frame from main); the rest still light.

## Layer 16 carries placed torch and lamp bodies without the world layer.
const PLACED_LAYER := 1 << 15
const FLAME := "lit_flame"
## Held and placed lights, for pick_shadows.
const LIGHT_GROUP := "torch_and_lamp"
## Visual layers 17 to 20: slot 0 is the local player (first-person tool and
## hands), 1 to 3 other players in co-op (2 to 4 players). Everything is also
## on layer 1, so cameras and the sun see it as before.
const HOLDER_LAYERS: Array[int] = [1 << 16, 1 << 17, 1 << 18, 1 << 19]
## How many held and placed lights cast shadows at once (each omni shadow costs a
## shadow-atlas slot and six views of the scene around it).
const MAX_SHADOWED := 2


## The flame anchor in a model, or null.
static func anchor(model: Node) -> Node3D:
	if model == null:
		return null
	return model.find_child("flame_at", true, false) as Node3D


## Show or clear the flame at `at` for the glow Lights.glow gave ({} = out).
## Rebuilds only when the kind or reach changes. A zero holder layer
## means a placed light, which excludes the placed models from its shadows.
static func set_lit(at: Node3D, g: Dictionary, holder_layer := 0) -> void:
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
	var excluded := holder_layer if holder_layer != 0 else PLACED_LAYER
	light.shadow_caster_mask = 0xFFFFFFFF & ~excluded
	light.shadow_blur = 1.5
	light.add_to_group(LIGHT_GROUP)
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


## Put every mesh under `root` (a holder's body, tool and hands) on its
## holder layer as well as the layers it had. Call again after its children
## are rebuilt. Lights are left alone.
static func mark_holder(root: Node, layer: int) -> void:
	if root == null:
		return
	if root is VisualInstance3D and not root is Light3D:
		(root as VisualInstance3D).layers |= layer
	for c in root.get_children():
		mark_holder(c, layer)


## Let the MAX_SHADOWED held and placed lights nearest to `from` (the camera) cast
## shadows when `on` (Graphics "Firelight shadows"); the rest don't.
static func pick_shadows(tree: SceneTree, from: Vector3, on: bool) -> void:
	if tree == null:
		return
	# Keep only the nearest candidates as we go, even in a room full of lamps.
	var lights := tree.get_nodes_in_group(LIGHT_GROUP)
	var nearest: Array[OmniLight3D] = []
	var distances: Array[float] = []
	if on:
		for node in lights:
			var light := node as OmniLight3D
			var distance := light.global_position.distance_squared_to(from)
			var slot := distances.bsearch(distance, false)
			if slot >= MAX_SHADOWED:
				continue
			distances.insert(slot, distance)
			nearest.insert(slot, light)
			if nearest.size() > MAX_SHADOWED:
				distances.pop_back()
				nearest.pop_back()
	for node in lights:
		var light := node as OmniLight3D
		var want := light in nearest
		if light.shadow_enabled != want:
			light.shadow_enabled = want
