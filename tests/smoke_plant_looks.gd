extends RefCounted
## Smoke checks for wild plants that are easy to tell apart (Block,
## 2026-12-20: "Plants need distinct clear visuals to make them
## identifiable"): every growth stage of every wild plant has two voxel looks
## near the camera (tools/plants/plants_voxel.py), standing on the ground at
## about the plant's size, each species its own; and the plants are drawn
## through them. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

## The species that were only painted sprites before.
const SPECIES := ["nettle", "ramps", "dandelion", "plantain", "yarrow", "mullein",
	"rushes", "reeds", "cattail", "hazel_coppice", "willow", "raspberry", "blackberry", "elderberry", "wild_flax", "milkweed"]


static func run(t) -> void:
	print("-- wild plants easy to tell apart")
	var bad: Array[String] = []
	var seen := {}   # a look's cells -> the stage that has it
	for sp in SPECIES:
		var d := GameData.plant(sp)
		var hm = d.get("height_m", 0.6)
		var tallest := float(hm[1]) if hm is Array else float(hm) * 1.15
		for st in d.get("stages", []):
			var key := "plant.%s_%s" % [sp, String(st[0])]
			var m := BlockTextures.model(key)
			var near: Array = m.get("near", [])
			if near.size() != 2:
				bad.append("%s has %d looks" % [key, near.size()])
				continue
			var looks := {}
			for mp in near:
				var vk := String(mp).trim_prefix(VoxelItems.PATH)
				var mesh := VoxelItems.mesh(vk)
				if not String(mp).begins_with(VoxelItems.PATH) or mesh == null:
					bad.append("%s: %s is not a voxel model" % [key, mp])
					continue
				var ab := mesh.get_aabb()
				# On the ground, round its root, no taller than the plant grows.
				if absf(ab.position.y) > 0.001 or ab.size.y < 0.02 or ab.end.y > tallest * 1.1 \
						or Vector2(ab.get_center().x, ab.get_center().z).length() > maxf(0.12, ab.size.x * 0.25):
					bad.append("%s %s" % [vk, ab])
				var cells := JSON.stringify(VoxelItems.cells(vk).get("c", []))
				looks[cells] = true
				if seen.has(cells) and String(seen[cells]) != key:
					bad.append("%s looks the same as %s" % [vk, seen[cells]])
				seen[cells] = key
			if looks.size() != 2:
				bad.append("%s: its two looks are the same" % key)
	t.check(bad.is_empty(), "every stage of the wild plants with voxel models has two voxel looks of its own, on the ground at the plant's size (%s)" % ", ".join(bad))
	# The plants near the camera are drawn through them.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var undrawn: Array[String] = []
	for i in SPECIES.size():
		var id := ents.add({"type": "plant", "species": SPECIES[i], "pos": Vector3(0.5 + i * 2.0, 0, 0.5)}, false)
		var pair := views._model_pair(ents.get_entity(id))
		if pair.is_empty() or not pair[0].begins_with(VoxelItems.PATH + "plant." + SPECIES[i] + "_"):
			undrawn.append(SPECIES[i])
	t.check(undrawn.is_empty(), "each of these plants near the camera is drawn as its voxel model (%s)" % ", ".join(undrawn))
	views.queue_free()
	ents.queue_free()
	# Far off they are still their sprites, and the sprite shader undoes the
	# black of a sprite's clear pixels in its mipmaps, so they keep colour.
	var src := FileAccess.get_file_as_string("res://scripts/entities/entity_textured.gdshader")
	t.check(src.contains("linear_to_srgb(t.rgb) / max(t.a") and src.contains("SPRITE_COVER_KEEP"),
		"plant sprites keep their colour and shape in their mipmaps instead of going dark and thin")
