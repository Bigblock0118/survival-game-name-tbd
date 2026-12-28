extends RefCounted
## Smoke checks for the sea animals' small-voxel models (Kyle, 2026-12-28;
## SeaModels): every one has its file, moves with its rig, is as big as
## data/animals.json says, stays light enough for a school, shares its meshes,
## and has a coarser mesh for far off. `t` = the smoke test.

const NEAR_TRIS := 12000   # the finest model, seen from under 30 m
const FAR_TRIS := 3000     # past 30 m


static func _tris(mesh: Mesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


static func run(t: Variant) -> void:
	print("-- sea animals' voxel models")
	var bad: Array[String] = []
	for sp: String in SeaModels.RIG:
		var e := {"type": "animal", "species": sp, "id": 5}
		var rig := AnimalModels.build(e) as AnimalRig
		var twin := AnimalModels.build(e)
		var tris := 0
		var box := AABB()
		var shared := true
		var mats := {}
		var parts := rig.find_children("*", "MeshInstance3D", true, false)
		var twins := twin.find_children("*", "MeshInstance3D", true, false)
		for i in parts.size():
			var mi := parts[i] as MeshInstance3D
			tris += _tris(mi.mesh)
			mats[mi.material_override] = true
			shared = shared and mi.mesh == (twins[i] as MeshInstance3D).mesh
			var at := (mi.get_parent() as Node3D).transform * mi.transform
			var b := at * mi.get_aabb()
			box = b if i == 0 else box.merge(b)
		var long: float = float((Animals.spec(sp)["size"] as Array)[0])
		var far := AnimalFar.mesh_for(e)
		if not sp in AnimalModels.SPECIES or rig.tail == null:
			bad.append(sp + ": no tail on the rig")
		if tris < 1000 or tris > NEAR_TRIS or mats.size() != 1 or not shared:
			bad.append("%s: %d triangles, %d materials" % [sp, tris, mats.size()])
		# The crab is listed by its shell, which is broader than it is long.
		if sp != "edible_crab" and (box.size.z < long * 0.75 or box.size.z > long * 1.4):
			bad.append("%s: %.2f m long, not %.2f" % [sp, box.size.z, long])
		if far == null or _tris(far) > FAR_TRIS or _tris(far) >= tris or far.surface_get_material(0) == null:
			bad.append(sp + ": no lighter far mesh")
		elif not box.grow(0.12 * long).encloses(far.get_aabb()):
			bad.append(sp + ": the far mesh is somewhere else")
		if not SeaModels.RIG[sp][0] in ["fish", "fluke"] and rig.legs.size() != rig.leg_phase.size():
			bad.append(sp + ": legs without a phase")
		rig.free()
		twin.free()
	t.check(bad.is_empty(), "every sea voxel model has its size, moving parts, shared meshes and a far mesh (%s)" % ", ".join(bad))
	t.check(SeaModels.RIG.size() == 18, "eighteen sea animals are voxel models")
	# The whales seen far out (WhaleSightings) are drawn with these models too.
	var off: Array[String] = []
	for kind: String in WhaleSightings.cfg()["kinds"]:
		if not WhaleSightings.MODELS.has(kind):
			off.append(kind + ": no model")
			continue
		var length: float = float(WhaleSightings.cfg()["kinds"][kind]["length"])
		var whale := Node3D.new()
		var tail := SeaModels.swimmer(whale, str(WhaleSightings.MODELS[kind][0]), length)
		var z := [0.0, 0.0]
		for mi: MeshInstance3D in whale.find_children("*", "MeshInstance3D", true, false):
			var b := (mi.get_parent() as Node3D).transform * mi.transform * mi.get_aabb()
			z = [minf(z[0], b.position.z), maxf(z[1], b.end.z)]
		var long: float = (float(z[1]) - float(z[0])) * whale.scale.z
		if tail == null or absf(long - length) > length * 0.1:
			off.append("%s: %.1f m, not %.1f" % [kind, long, length])
		whale.free()
	t.check(off.is_empty(), "the whales far out are voxel models of their length with a tail that bends (%s)" % ", ".join(off))
