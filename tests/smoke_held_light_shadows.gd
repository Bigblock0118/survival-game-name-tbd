extends RefCounted
## Smoke checks for shadows from held lights (asked for by Block): a lit
## torch or lamp in a hand casts shadows under "Firelight shadows", never
## from its own holder, and only the nearest few at once (LightViews). Kept
## in its own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test (a SceneTree). Look only.


static func run(t) -> void:
	print("-- held light shadows")
	var root := Node3D.new()
	t.root.add_child(root)
	var torch := Lights.glow_of({"item": "bark_torch", "lit": true})
	t.check(not torch.is_empty(), "a lit bark torch has a glow")

	# A holder: a held torch model in a hand, marked with its holder layer.
	var layer: int = LightViews.HOLDER_LAYERS[1]
	var holder := Node3D.new()
	root.add_child(holder)
	var model := HeldModels.build("bark_torch", PlayerModel.material)
	t.check(model != null and LightViews.anchor(model) != null, "the torch's held model has a flame anchor")
	holder.add_child(model)
	var arm := MeshInstance3D.new()
	arm.mesh = BoxMesh.new()
	holder.add_child(arm)
	LightViews.mark_holder(holder, layer)
	t.check(arm.layers & layer != 0 and arm.layers & 1 != 0, "a holder's meshes join its holder layer and stay on layer 1")
	LightViews.set_lit(LightViews.anchor(model), torch, layer)
	var light := _light_of(LightViews.anchor(model))
	t.check(light != null and light.is_in_group(LightViews.LIGHT_GROUP), "a held torch's light is a held light")
	t.check(light != null and light.shadow_caster_mask & layer == 0 and light.shadow_caster_mask & 1 != 0,
		"a held light leaves its own holder out of its shadows but not the world")
	var other := LightViews.HOLDER_LAYERS[2]
	t.check(light != null and light.shadow_caster_mask & other != 0, "another player's body still shadows my torch")

	# A placed torch and lamp compete with the held torch for the same two slots.
	var ground := Node3D.new()
	ground.position.x = 3.0
	root.add_child(ground)
	var gl := _placed(t, ground, "bark_torch")
	var stand := Node3D.new()
	stand.position.x = 6.0
	root.add_child(stand)
	var lamp := _placed(t, stand, "fat_lamp")
	LightViews.pick_shadows(t, Vector3.ZERO, true)
	t.check(light.shadow_enabled and gl.shadow_enabled and not lamp.shadow_enabled,
		"only the held torch and nearer placed torch cast shadows")
	LightViews.pick_shadows(t, stand.position, true)
	t.check(not light.shadow_enabled and gl.shadow_enabled and lamp.shadow_enabled,
		"both placed lights take the two shadows when closer than the held torch")
	LightViews.pick_shadows(t, Vector3.ZERO, false)
	t.check(not light.shadow_enabled and not gl.shadow_enabled and not lamp.shadow_enabled,
		"Firelight shadows off clears both kinds of light")
	# Putting a torch out drops its light from the pick.
	LightViews.set_lit(LightViews.anchor(model), {}, layer)
	t.check(_light_of(LightViews.anchor(model)) == null, "an unlit torch has no light")
	root.queue_free()


static func _placed(t, parent: Node3D, item: String) -> OmniLight3D:
	FireMeshes._light_mesh(null, {"stack": {"item": item, "lit": true}}, parent)
	var light := _light_of(LightViews.anchor(parent))
	var bodies := 0
	var clear := light != null and light.shadow_caster_mask & 1 != 0
	for part in parent.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		bodies += 1
		clear = clear and mesh.layers != 0 and mesh.layers & light.shadow_caster_mask == 0
	t.check(bodies > 0 and clear, "placed %s shadows the world without shadowing its own model" % item)
	return light


static func _light_of(at: Node) -> OmniLight3D:
	if at == null:
		return null
	var f := at.get_node_or_null(LightViews.FLAME)
	if f == null:
		return null
	for c in f.get_children():
		if c is OmniLight3D:
			return c
	return null
