extends RefCounted
## Smoke checks for materials you can see and hear (MaterialLook,
## MaterialCues, MaterialSounds, GlueBead; Block, 2026-12-28): green, punky
## and clay tints, which stones ring and which thud, a fired pot's voice, the
## sound files, the drill and feed results that carry damp wood, and the glue
## bead. Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- materials seen and heard")
	_tints(t)
	_voices(t)
	_sounds(t)
	_glue(t)


static func _wood(condition: String) -> Dictionary:
	return Quality.make_stack("stick", 1, [{"material": "oak", "condition": condition, "q": 60.0}])


static func _tints(t) -> void:
	var dry := _wood("seasoned")
	var green := _wood("green")
	t.check(MaterialLook.tint(dry) == MaterialLook.PLAIN and MaterialLook.tint(green) == MaterialLook.GREEN
		and MaterialLook.tint(_wood("punky")) == MaterialLook.PUNKY, "material look: green and punky wood are tinted, seasoned wood isn't")
	var far_dry := EntityViews.item_color(dry)
	var far_green := EntityViews.item_color(green)
	t.check(far_green.g / far_green.r > far_dry.g / far_dry.r, "material look: a green stick is greener than a dry one from afar too")
	var pot := Quality.make_stack(_greenware())
	pot["dry"] = 0.0
	var wet := MaterialLook.tint(pot)
	pot["dry"] = 0.5
	var half := MaterialLook.tint(pot)
	pot["dry"] = 1.0
	var bone := MaterialLook.tint(pot)
	t.check(wet.v < half.v and half.v < bone.v and wet.a < half.a and half.a < bone.a and is_equal_approx(bone.a, 1.0),
		"material look: clay goes from dark and glossy to pale and matte as it dries")
	pot["soak"] = 0.5
	t.check(MaterialLook.tint(pot).v < bone.v, "material look: rain darkens dry clay again")


static func _greenware() -> String:
	for id in GameData.items():
		if (GameData.item(str(id)).get("greenware", {}) as Dictionary).has("fires_into"):
			return str(id)
	return ""


static func _voices(t) -> void:
	t.check(MaterialCues.feel(VoxelDefs.material_name(VoxelDefs.LIMESTONE)) == "soft"
		and MaterialCues.feel(VoxelDefs.material_name(VoxelDefs.GRANITE)) == "hard"
		and MaterialCues.feel(VoxelDefs.material_name(VoxelDefs.CHERT)) == "hard"
		and MaterialCues.feel("oak") == "", "material cues: limestone is soft, granite and chert are hard, wood is neither")
	t.check(MaterialCues.sparks_with("hammerstone") and MaterialCues.sparks_with("stone_axe")
		and not MaterialCues.sparks_with("wooden_maul") and not MaterialCues.sparks_with(ToolDefs.HAND),
		"material cues: a stone or metal tool strikes sparks, a wooden one and the hand don't")
	var pot := func(fired: String, extra: Dictionary) -> String:
		return MaterialCues.pot_sound({"ok": true, "action": "take_kiln", "fired": fired, "items": [extra]})
	t.check(pot.call("fired", {}) == "pot_ring" and pot.call("fired", {"fire_hard": true}) == "pot_ring_hard"
		and pot.call("fired", {"fire_soft": true}) == "pot_thud" and pot.call("cracked", {}) == "pot_crack"
		and pot.call("lime", {}) == "" and pot.call("", {}) == "",
		"material cues: a well fired pot rings, a soft one thuds, a cracked one cracks, unfired ones are silent")


static func _sounds(t) -> void:
	var missing: Array[String] = []
	for name in MaterialSounds.SOUNDS:
		for take in maxi(1, int(MaterialSounds.SOUNDS[name])):
			if not ResourceLoader.exists(MaterialSounds.path(str(name), take)):
				missing.append(MaterialSounds.path(str(name), take))
	t.check(missing.is_empty(), "material sounds: every take is in the game (%s)" % ", ".join(missing))
	var hiss := MaterialSounds.stream("wet_hiss", true)
	t.check(hiss != null and hiss.loop_mode == AudioStreamWAV.LOOP_FORWARD and hiss.loop_end > 0
		and MaterialSounds.stream("wet_hiss").loop_mode == AudioStreamWAV.LOOP_DISABLED, "material sounds: a looped hiss is a copy, the sound itself plays once")
	t.check(not Fires.has_damp({"lay": []}), "fires: an empty lay holds no damp wood")


static func _glue(t) -> void:
	var root := Node3D.new()
	var cache := {}
	var e := {"type": "workpiece", "recipe": "", "stage": 0, "id": 1}
	GlueBead.add(root, e, Transform3D.IDENTITY, cache)
	t.check(root.get_child_count() == 0, "glue bead: none without glue")
	e["glued"] = 1.1
	e["glued_with"] = "spruce_pitch"
	GlueBead.add(root, e, Transform3D.IDENTITY, cache)
	var bead := root.get_child(0) as MeshInstance3D if root.get_child_count() > 0 else null
	t.check(bead != null and (bead.material_override as StandardMaterial3D).roughness < 0.2, "glue bead: a glossy bead on a glued piece")
	root.free()
