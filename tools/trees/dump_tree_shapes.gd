extends SceneTree
## Step 1 of the voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md):
## writes the shapes the voxel trees are cut from into a scratch folder.
## Built species: TreeModels' parts for the three tree ids their far views
## have always shown (IDS), at the height they are baked at. Birch and oak:
## the triangles of Block's v04 pack models.
##
## Run: godot --headless --path . -s res://tools/trees/dump_tree_shapes.gd -- /tmp/vt
## then tools/trees/voxel_trees.py and tools/trees/save_voxel_trees.gd.

const HEIGHT := {"pine": 16.0, "spruce": 18.0, "elm": 17.0, "yew": 8.0, "beech": 18.0, "linden": 17.0,
	"ash": 19.0, "maple": 14.0, "hornbeam": 12.0, "crab_apple": 6.5, "wild_cherry": 12.5, "alder": 16.0, "larch": 17.0}
const IDS := [29, 2, 31]
const PACKS := {"birch": "res://assets/models/trees/silver_birch_attached_v04.glb",
	"oak": "res://assets/models/trees/pedunculate_oak_attached_v04.glb"}


func _initialize() -> void:
	var dir := String(OS.get_cmdline_user_args()[0])
	var out := {}
	for sp: String in HEIGHT:
		for i in IDS.size():
			var h: float = HEIGHT[sp]
			var e := TreeLogic.make_tree(sp, Vector3.ZERO, h, h * 0.0125 + 0.12)
			e["id"] = IDS[i]
			var built := TreeModels.build(e)
			var parts := {}
			for key in EntityViews.TREE_PARTS:
				var list := []
				for p in built.get(key, []):
					var x: Transform3D = p[0]
					var c: Color = p[1]
					list.append([x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z,
						x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z, c.r, c.g, c.b])
				parts[key] = list
			out["%s_%d" % [sp, i]] = {"species": sp, "h": h, "r": float(e["radius"]), "parts": parts}
	for sp: String in PACKS:
		var mesh := ModelMeshes.merged(PACKS[sp])
		var list := []
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var file := "%s/%s_%d" % [dir, sp, s]
			FileAccess.open(file + ".v", FileAccess.WRITE).store_buffer((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
			FileAccess.open(file + ".i", FileAccess.WRITE).store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
			list.append([file, mesh.surface_get_material(s).resource_name])
		out[sp + "_0"] = {"species": sp, "h": mesh.get_aabb().end.y, "r": TreeGirth.trunk_of(PACKS[sp])["r"], "meshes": list}
	FileAccess.open(dir + "/shapes.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	print("shapes: ", out.size())
	quit()
