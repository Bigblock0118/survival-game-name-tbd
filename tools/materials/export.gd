extends SceneTree
# Export .ptex files through Material Maker's source, opened with Godot (the
# 1.8 Linux download crashes on its own --export-material option).
# usage: godot --path MATERIAL_MAKER_SOURCE -s tools/materials/export.gd -- OUT_DIR FILE.ptex...
# (on a machine with no screen: under xvfb-run, with mesa-vulkan-drivers).
# Then pack them into the game's block faces with pack.py.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	await process_frame
	await process_frame
	var loader = root.get_node("mm_loader")
	for i in range(1, a.size()):
		print("load ", a[i])
		var gen = await loader.load_gen(a[i])
		if gen == null:
			print("not loaded")
			continue
		root.add_child(gen)
		for c in gen.get_children():
			if c.has_method("export_material"):
				print("export ", c.name)
				await c.export_material(out.path_join(a[i].get_file().get_basename()), "Godot/Godot 4 Standard", 0, true)
				print("exported")
	quit()
