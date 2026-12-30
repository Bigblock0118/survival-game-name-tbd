extends RefCounted
## Smoke checks for the animal look (Block's 2026-12-18 references): every
## species wears its own pixel coat layer, markings use surface.pix, a
## skinned carcass shows flesh, and the rig still gets its legs, head and
## tail. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.


static func _layers(n: Node) -> Dictionary:
	var out := {}
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).material_override
		if m is ShaderMaterial and not AnimalModels.is_glass(m):   # a jellyfish's clear parts have no texture layer
			out[int((m as ShaderMaterial).get_shader_parameter("layer"))] = true
	return out


static func run(t) -> void:
	print("-- animal look")
	var pix := BlockTextures.entity_layer("surface.pix")
	var flesh := BlockTextures.entity_layer("surface.flesh")
	t.check(pix >= 0 and flesh >= 0, "surface.pix and surface.flesh are in the texture array")
	var missing: Array[String] = []
	var no_rig: Array[String] = []
	var not_bare: Array[String] = []
	for sp: String in AnimalModels.SPECIES:
		var coat := BlockTextures.entity_layer("surface.coat_" + sp)
		var alive := AnimalModels.build({"type": "animal", "species": sp, "id": 5})
		var used := _layers(alive)
		if SeaModels.has(sp):
			# The sea's voxel models carry their colours themselves, on surface.pix.
			if not used.has(pix):
				missing.append(sp)
		elif ShoreLifeModels.has(sp):
			# Built from 2 mm voxels, each its own colour, so no coat is laid on it (Kyle, 2026-12-28).
			for mi in alive.find_children("*", "MeshInstance3D", true, false):
				var cols = (mi as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				if not (cols is PackedColorArray) or (cols as PackedColorArray).is_empty():
					missing.append(sp)
					break
		elif coat < 0 or not used.has(coat):
			missing.append(sp)
		var rig := alive as AnimalRig
		if rig == null or (rig.tail == null and rig.gait != "hermit") or (not rig.gait in ["fish", "fluke", "jelly"] and ((rig.legs.is_empty() and rig.gait != "snake") or rig.head == null)):
			no_rig.append(sp)
		var skinned := AnimalModels.build({"type": "carcass", "species": sp, "step": 1, "spoil": 0.0}, 3)
		if WhaleCuts.has(sp):   # a whale loses its skin strip by strip, in its own voxels
			var cut := {"type": "carcass", "species": sp, "kind": Animals.spec(sp)["carcass"], "step": 1, "work": 0, "spoil": 0.0}
			CarcassMarks.dress(skinned, cut)
			var mat := (skinned.get_node("Body/Body").get_child(0) as MeshInstance3D).material_override as ShaderMaterial
			if mat.shader.resource_path != WhaleCuts.SHADER or int(mat.get_shader_parameter("flesh")) != flesh:
				not_bare.append(sp)
		elif (coat >= 0 and _layers(skinned).has(coat)) or (SeaModels.has(sp) and _layers(skinned).keys() != [flesh]):
			not_bare.append(sp)
		alive.free()
		skinned.free()
	t.check(missing.is_empty(), "every species wears its own pixel coat, or is a voxel model in its own colours (missing: %s)" % [missing])
	t.check(no_rig.is_empty(), "every live model still hands its legs, head and tail to the rig (%s)" % [no_rig])
	t.check(not_bare.is_empty(), "a skinned or plucked carcass no longer shows its coat (%s)" % [not_bare])
	var fox := AnimalModels.build({"type": "animal", "species": "fox", "id": 5})
	t.check(_layers(fox).has(pix), "markings (the fox's white bib and black socks) use surface.pix")
	fox.free()
	# The coat's pixels scale with the animal: a red deer's are bigger than a perch's.
	t.check(AnimalModels._tiles("red_deer") < AnimalModels._tiles("perch"), "bigger animals have bigger coat pixels")
