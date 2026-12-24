class_name FishFrameViews
extends RefCounted
## How a fish frame (FishFrames) is drawn: its poles and bars, and every
## fish hung on it as what it is (species, split, dried, stockfish or
## smoked), big fish tied in pairs over a bar and small fish strung by the
## gills in fours, each a little bigger or smaller and turned its own way.
## All meshes are shared (FishFrameVoxels). Look only.

const STRING_N := 4


## The reach and aiming box of frame e, along its yaw.
static func aabb(e: Dictionary) -> AABB:
	var d := FishFrames.frame_def(e)
	var half := float(d.get("half_m", 1.5)) + 0.15
	var high := float(d.get("height_m", 2.0))
	var yaw := float(e.get("yaw", 0.0))
	var ex := absf(cos(yaw)) * half + absf(sin(yaw)) * 0.25
	var ez := absf(sin(yaw)) * half + absf(cos(yaw)) * 0.25
	var p: Vector3 = e["pos"]
	return AABB(p - Vector3(ex, 0.0, ez), Vector3(ex * 2.0, high, ez * 2.0))


static func build(e: Dictionary, root: Node3D) -> void:
	var bars := FishFrames.bars(e)
	var pivot := Node3D.new()
	pivot.rotation.y = float(e.get("yaw", 0.0))
	root.add_child(pivot)
	var frame := MeshInstance3D.new()
	frame.mesh = FishFrameVoxels.frame(bars)
	pivot.add_child(frame)
	var slots := bars * FishFrameVoxels.SLOTS_PER_BAR
	var slot := -1
	var in_slot := 0          # fish in the current slot (a pair or a string)
	var slot_kind := ""       # "pair" or "string:<species>.<cure>"
	var k := 0
	var seed := int(e.get("id", 0)) * 131
	for st in e["stacks"]:
		var item := str(st["item"])
		var sp := FishFrames.species_of(st)
		var cure := FishFrames.cure_of(item)
		for c in int(st["count"]):
			var small := FishFrameVoxels.is_small(sp)
			var kind := ("string:%s.%s" % [sp, cure]) if small else "pair"
			var room := STRING_N if small else 2
			if slot < 0 or kind != slot_kind or in_slot >= room:
				slot += 1
				in_slot = 0
				slot_kind = kind
			var at := FishFrameVoxels.slot_pos(slot % slots, bars)
			if slot >= slots:
				at.z += 0.08 * (slot / slots)   # more than the bars hold: hung over the others
			var h := WorldGenerator.hash3(seed, k, 7, 61)
			var h2 := WorldGenerator.hash3(seed, k, 9, 61)
			var mi := MeshInstance3D.new()
			mi.scale = Vector3.ONE * (0.88 + 0.24 * h)
			if small:
				# A string is drawn once with as many fish as it holds now.
				in_slot += 1
				mi.mesh = FishFrameVoxels.fish_string(sp, cure, in_slot)
				mi.position = at
				mi.rotation = Vector3(0.0, (h2 - 0.5) * 0.5, (h - 0.5) * 0.06)
				mi.name = "string_%d" % slot
				var old := pivot.get_node_or_null(NodePath(mi.name))
				if old != null:
					pivot.remove_child(old)
					old.queue_free()
			else:
				var back := in_slot % 2 == 1
				in_slot += 1
				mi.mesh = FishFrameVoxels.fish(sp, cure, FishFrames.is_split(st))
				mi.position = at + Vector3(0.0, 0.0, -0.03 if back else 0.03)
				mi.rotation = Vector3(0.0, (PI if back else 0.0) + (h2 - 0.5) * 0.3, (h - 0.5) * 0.08)
			pivot.add_child(mi)
			k += 1
