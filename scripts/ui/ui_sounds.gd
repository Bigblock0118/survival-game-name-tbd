class_name UiSounds
extends RefCounted
## The quiet sounds of the menus (Block, 2026-12-28): leather as the
## inventory opens, a page turning in the field guide and a wooden click on a
## slot. One player for them all, at the root, so a sound isn't cut off when
## what made it is redrawn or freed.


static func play(from: Node, sound: String, volume_db := -10.0) -> void:
	if not from.is_inside_tree():
		return
	var root := from.get_tree().root
	var p := root.get_node_or_null("UiSounds") as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = "UiSounds"
		p.bus = GameSettings.BUS_EFFECTS   # Options → Sound → Effects
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.max_polyphony = 3
		root.add_child(p)
		if not p.is_inside_tree():
			return
	p.stream = MaterialSounds.stream(sound)
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()
