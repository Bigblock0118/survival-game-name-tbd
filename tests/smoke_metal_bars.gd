extends RefCounted
## Metal bars lying on the ground (Block, 2026-12-28: "they look too small
## placed on the ground"): each is drawn 32 x 8 x 4 cm, and a bronze or iron
## one keeps its own metal's colour whatever its id (a look's twins,
## GroundLook.variant, are not for recoloured models).


static func run(t) -> void:
	print("-- Metal bars on the ground: their size and their metal's colour")
	var seen := {}
	for metal in ["copper", "bronze", "wrought_iron"]:
		var st := Quality.make_stack("copper_bar", 1, [{"material": metal, "condition": "work_hardened", "q": 60.0}])
		var look := ItemDefs.look_id(st)
		var kept := true
		for id in 8:
			kept = kept and GroundLook.variant(look, id) == look
		t.check(kept, "a %s bar lies in its own metal's look, whatever its id (%s)" % [metal, look])
		var m := VoxelItems.mesh(look)
		var size := m.get_aabb().size * GroundLook.scale_for(GroundLook.longest_of(m))
		t.check(absf(size.z - 0.40) < 0.005 and absf(size.x - 0.10) < 0.003 and absf(size.y - 0.05) < 0.003,
			"a %s bar is drawn 40 x 10 x 5 cm on the ground (%s)" % [metal, str(size)])
		var cols: PackedColorArray = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var sum := Vector3.ZERO
		for c in cols:
			sum += Vector3(c.r, c.g, c.b)
		seen[metal] = sum / cols.size()
	t.check((seen["copper"] as Vector3).distance_to(seen["bronze"]) > 0.02 and (seen["copper"] as Vector3).distance_to(seen["wrought_iron"]) > 0.02,
		"bronze and iron bars are not drawn in copper's colour (%s)" % str(seen))
