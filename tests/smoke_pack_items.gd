extends RefCounted
## Smoke checks for Block's finished item sheets 01-06, 15 and 16 (112 items
## with a model and icon each): the models load, items made standing lie flat on the
## ground, torches and the fat lamp held from the pack keep a flame anchor,
## and a kept hive is drawn from the pack with its bees. Own file; run from
## smoke_test.gd with `t` = the smoke test.

const SAMPLE := ["fur_cloak", "red_deer_hide", "honeyed_fish", "antler", "sinew", "leather_pouch", "down_bedroll", "hide_glue",
	"wattle_panel", "chimney", "spruce_resin", "stick", "billet", "plank_box", "rough_fibre_tunic"]


static func run(t) -> void:
	print("-- item pack, sheets 01-06, 15, 16")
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
	t.check(BlockTextures.model("item.plank_door").has("lie") and not BlockTextures.model("item.plank_box").has("lie"),
		"a door from the pack lies flat on the ground; a box stands")
	var sid := ents.add({"type": "storage", "pos": Vector3(3, 0, 1), "item": _store("plank_box")}, false)
	var cid := ents.add({"type": "storage", "pos": Vector3(5, 0, 1), "item": _store("raised_cache", Quality.make_stack("fish_raw", 2))}, false)
	var sn: Node3D = views._nodes.get(sid)
	var cn: Node3D = views._nodes.get(cid)
	var boxes := 0
	if cn != null:
		for c in cn.find_children("*", "MeshInstance3D", true, false):
			if (c as MeshInstance3D).mesh is BoxMesh:
				boxes += 1
	t.check(sn != null and sn.find_children("*", "MeshInstance3D", true, false).size() > 0 and _plain_meshes(sn) == 0,
		"a set-down split-plank box is drawn from the pack")
	t.check(cn != null and boxes == 1, "a raised cache from the pack shows a bundle while it holds food")
	views.queue_free()
	ents.queue_free()


static func _store(id: String, first = null) -> Dictionary:
	var st := Quality.make_stack(id)
	var slots := []
	slots.resize(int(Storage.cdef(id).get("slots", 1)))
	slots[0] = first
	st["contents"] = slots
	return st


## Meshes on a node built in code (boxes, cylinders) rather than loaded.
static func _plain_meshes(n: Node) -> int:
	var k := 0
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).mesh
		if m is BoxMesh or m is CylinderMesh:
			k += 1
	return k
