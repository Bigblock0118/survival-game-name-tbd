extends RefCounted
## Smoke checks for Block's finished item sheets 01-06 (82 items with a model
## and icon each): the models load, items made standing lie flat on the
## ground, torches and the fat lamp held from the pack keep a flame anchor,
## and a kept hive is drawn from the pack with its bees. Own file; run from
## smoke_test.gd with `t` = the smoke test.

const SAMPLE := ["fur_cloak", "red_deer_hide", "honeyed_fish", "antler", "sinew", "leather_pouch", "down_bedroll", "hide_glue"]


static func run(t) -> void:
	print("-- item pack, sheets 01-06")
	var bad: Array[String] = []
	for id in SAMPLE:
		var m := BlockTextures.model("item." + id)
		if m.is_empty() or ModelMeshes.mesh(str((m["near"] as Array)[0])) == null:
			bad.append(id)
	t.check(bad.is_empty(), "items from Block's pack lie on the ground as his models (%s)" % ", ".join(bad))
	t.check(BlockTextures.model("item.mullein_torch").has("lie") and not BlockTextures.model("item.bone").has("lie"),
		"a model made standing (a torch) is marked to lie flat; one made lying (a bone) isn't")
	var held := HeldModels.build("pitch_torch", PlayerModel.material)
	var fa := LightViews.anchor(held)
	t.check(fa != null and fa.position.y > 0.5, "a pack torch in the hand has its flame at the top")
	if held != null:
		held.free()
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var hid := ents.add({"type": "beehive", "pos": Vector3(1, 0, 1), "stack": Quality.make_stack("log_hive"), "bees": true, "combs": 1}, false)
	var node: Node3D = views._nodes.get(hid)
	var built := 0
	var bees := 0
	if node != null:
		for c in node.find_children("*", "MeshInstance3D", true, false):
			var mm := (c as MeshInstance3D).mesh
			if mm is CylinderMesh:
				built += 1   # the built hive's body, lid and bands
			elif mm is BoxMesh:
				bees += 1
	t.check(node != null and built == 0 and bees == 6, "a kept log hive is drawn from the pack, with bees at it")
	views.queue_free()
	ents.queue_free()
