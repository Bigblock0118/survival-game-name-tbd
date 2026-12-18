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
	t.check(light != null and light.is_in_group(LightViews.HELD_GROUP), "a held torch's light is a held light")
	t.check(light != null and light.shadow_caster_mask & layer == 0 and light.shadow_caster_mask & 1 != 0,
		"a held light leaves its own holder out of its shadows but not the world")
	var other := LightViews.HOLDER_LAYERS[2]
	t.check(light != null and light.shadow_caster_mask & other != 0, "another player's body still shadows my torch")

	# A light set in the ground (holder 0) is no held light and casts no shadow.
	var ground := Node3D.new()
	root.add_child(ground)
	LightViews.set_lit(ground, torch)
	var gl := _light_of(ground)
	t.check(gl != null and not gl.is_in_group(LightViews.HELD_GROUP) and not gl.shadow_enabled, "a torch set in the ground keeps its shadowless light")

	# Only the nearest MAX_SHADOWED held lights cast shadows, and only with the option on.
	var lights: Array = [light]
	for d in [3.0, 6.0, 40.0]:
		var at := Node3D.new()
		at.position = Vector3(d, 0, 0)
		root.add_child(at)
		LightViews.set_lit(at, torch, LightViews.HOLDER_LAYERS[3])
		lights.append(_light_of(at))
	LightViews.pick_shadows(t, Vector3.ZERO, true)
	var on := 0
	for l in lights:
		on += 1 if (l as OmniLight3D).shadow_enabled else 0
	t.check(on == LightViews.MAX_SHADOWED and light.shadow_enabled and not (lights[3] as OmniLight3D).shadow_enabled,
		"only the %d held lights nearest the camera cast shadows" % LightViews.MAX_SHADOWED)
	LightViews.pick_shadows(t, Vector3(40, 0, 0), true)
	t.check((lights[3] as OmniLight3D).shadow_enabled and not light.shadow_enabled, "walking away hands the shadows to the nearer lights")
	LightViews.pick_shadows(t, Vector3.ZERO, false)
	on = 0
	for l in lights:
		on += 1 if (l as OmniLight3D).shadow_enabled else 0
	t.check(on == 0, "with Firelight shadows off no held light casts shadows")
	# Putting a torch out drops its light from the pick.
	LightViews.set_lit(LightViews.anchor(model), {}, layer)
	t.check(_light_of(LightViews.anchor(model)) == null, "an unlit torch has no light")
	root.queue_free()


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
