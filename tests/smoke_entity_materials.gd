extends RefCounted


static func run(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var pos := Vector3.ZERO
	var samples := [
		{"type": "workpiece", "src": Quality.make_stack("stick"), "pos": pos},
		Fires.make_fire(pos),
		{"type": "woodpile", "stacks": [], "pos": pos},
		Animals.make("red_deer", pos)]
	for e in samples:
		var id := ents.add(e, false)
		var node: Node3D = views._nodes[id]
		var root := node.get_child(-1) as MeshInstance3D
		t.check(root != null and root.mesh == null and root.material_override == null,
			"%s leaves its meshless root without an override" % e["type"])
	var stump := {"type": "stump", "pos": pos, "species": "pine", "radius": 0.3, "height": 0.4, "burned": true}
	var first := ents.add(stump.duplicate(), false)
	var second := ents.add(stump.duplicate(), false)
	var left := views._nodes[first].get_child(-1) as MeshInstance3D
	var right := views._nodes[second].get_child(-1) as MeshInstance3D
	t.check(left.material_override != null and left.material_override == right.material_override, "burned stumps share one material")
	views.free()
	ents.free()
