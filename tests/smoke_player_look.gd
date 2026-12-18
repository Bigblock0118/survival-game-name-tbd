extends RefCounted
## Smoke checks for the player model's restyle from Block's 2026-12-18
## reference sheets (PlayerModel). Kept in their own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- player look: texels, shaggy fur, layered clothes")
	var missing := []
	for k in ["surface.player_skin", "surface.player_hair", "surface.player_fibre", "surface.player_hide", "surface.player_fur", "surface.player_cord"]:
		if BlockTextures.entity_layer(k) < 0:
			missing.append(k)
	t.check(missing.is_empty(), "the body's crisp texture layers are in the array (missing %s)" % str(missing))
	var m := PlayerModel.body_material(PlayerModel.SKIN) as ShaderMaterial
	t.check(m != null and m.shader.resource_path == PlayerModel.PLAYER_SHADER and is_equal_approx(float(m.get_shader_parameter("tiles")), 1.0),
		"the body is drawn with the player shader, one repeat per metre")
	t.check(PlayerModel.material(PlayerModel.SKIN) is ShaderMaterial and (PlayerModel.material(PlayerModel.SKIN) as ShaderMaterial).shader.resource_path == PlayerModel.PLAYER_SHADER,
		"first-person hands in skin get the same crisp look")
	t.check((PlayerModel.material(HeldModels.CORD) as ShaderMaterial).shader.resource_path == EntityViews.SURFACE_SHADER,
		"held tools keep the smooth surface shader")
	var worn := {"jacket": "fur_cloak", "shoes": "foot_wraps", "gloves": "fur_mitts", "hat": "fur_hat", "belt": "cord_belt", "shirt": "leather_tunic"}
	var body := PlayerModel.build(worn)
	var fur := body.get_node_or_null("hips/torso/cloak/fur") as MeshInstance3D
	t.check(fur != null and fur.mesh.get_faces().size() > 36 * 60, "the fur cloak is a shaggy mantle of tufts in one mesh (%d faces)" % (fur.mesh.get_faces().size() / 3 if fur != null else 0))
	t.check(body.has_node("hips/torso/cloak/toggle"), "the fur cloak closes with a bone toggle (Block)")
	t.check(body.has_node("hips/torso/shoulder_l/elbow_l/mitt") and body.has_node("hips/hip_r/knee_r/foot_wrap/cuff"),
		"the mitts and the foot wraps' fur cuffs show")
	t.check(body.has_node("hips/belt/knot") and body.has_node("hips/torso/leather_tunic") and body.has_node("hips/torso/neck/fur_hat"),
		"the knotted cord belt, leather tunic and fur hat show")
	# One material per look in a model, however many boxes use it.
	var seen := {}
	var meshes := 0
	var stack: Array = [body]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			meshes += 1
			seen[(n as MeshInstance3D).material_override.get_instance_id()] = true
	t.check(seen.size() < 20 and meshes < 160, "a dressed body shares its materials (%d materials, %d meshes)" % [seen.size(), meshes])
	body.free()
