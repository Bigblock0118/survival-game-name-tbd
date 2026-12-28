extends SceneTree
## Step 3 of the voxel trees (docs/design/voxel-trees.md): makes the rectangles
## voxel_trees.py wrote into the game's mesh files and lists them in
## data/textures/voxel_trees.json (the baked far views already there are kept;
## bake them again with bake_voxel_trees.gd after a change of shape).
##
## Run: godot --headless --path . -s res://tools/trees/save_voxel_trees.gd -- /tmp/vt

const OUT := "res://assets/models/trees/voxel/"
const LIST := "res://data/textures/voxel_trees.json"
## Which of dump_tree_shapes.gd's shapes each species keeps: every shape is
## up to 25 MB of video memory near the camera. A pine keeps its forest shape
## and its broad open-ground one.
const SHAPES := {"birch": [0], "oak": [0], "pine": [0, 2]}
const TWO := [0, 1]


func _initialize() -> void:
	var dir := String(OS.get_cmdline_user_args()[0])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var old := {}
	if FileAccess.file_exists(LIST):
		old = JSON.parse_string(FileAccess.get_file_as_string(LIST))["models"]
	var models := {}
	var bytes := 0
	var species: Array = TreeLogic.SPECIES.keys()
	species.sort()
	for sp: String in species:
		var keep: Array = SHAPES.get(sp, TWO)
		for n in keep.size():
			var src := "%s/%s_%d" % [dir, sp, keep[n]]
			var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + ".json"))
			var name := "%s_%d" % [sp, n]
			bytes += _save(src, ["trunk", "branch", "leaf"], name)
			bytes += _save(src, ["trunk", "branch", "leaf_far"], name + "_mid")
			var entry := {"near": ["trees/voxel/%s.res" % name], "far": ["trees/voxel/%s_mid.res" % name],
				"girth": info["girth"], "trunk": [info["axis"][0], info["axis"][1], info["r"]]}
			var key := "tree.%s~%d" % [sp, n]
			if old.has(key) and (old[key] as Dictionary).has("impostor"):
				entry["impostor"] = old[key]["impostor"]
			models[key] = entry
	write_list(models)
	print("voxel trees: %d shapes, %.0f MB of points and indices" % [models.size(), bytes / 1048576.0])
	quit()


static func write_list(models: Dictionary) -> void:
	var lines := PackedStringArray()
	for k in models:
		lines.append("\t\t%s: %s" % [JSON.stringify(k), JSON.stringify(models[k])])
	FileAccess.open(LIST, FileAccess.WRITE).store_string("{\n\t\"_about\": \"The voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md), written by tools/trees/save_voxel_trees.gd and bake_voxel_trees.gd. A species with an entry here is drawn from it instead of its older model or TreeModels' parts; trunk is the trunk's middle (x, z) and radius.\",\n\t\"models\": {\n%s\n\t}\n}\n" % ",\n".join(lines))


func _save(src: String, parts: Array, name: String) -> int:
	var mesh := ArrayMesh.new()
	for part: String in parts:
		var p := FileAccess.get_file_as_bytes("%s.%s.p" % [src, part]).to_vector3_array()
		var n := FileAccess.get_file_as_bytes("%s.%s.n" % [src, part]).to_vector3_array()
		var c := FileAccess.get_file_as_bytes("%s.%s.c" % [src, part]).to_int32_array()
		if c.is_empty():
			continue
		var nr := PackedVector3Array()
		nr.resize(p.size())
		var idx := PackedInt32Array()
		idx.resize(c.size() * 6)
		var col := PackedColorArray()
		if not part.begins_with("leaf"):
			col.resize(p.size())
		for q in c.size():
			for k in 4:
				nr[q * 4 + k] = n[q]
				if not col.is_empty():
					col[q * 4 + k] = Color(1, 1, 1) if c[q] == 2 else Color(0, 0, 0)
			idx[q * 6] = q * 4
			idx[q * 6 + 1] = q * 4 + 1
			idx[q * 6 + 2] = q * 4 + 2
			idx[q * 6 + 3] = q * 4
			idx[q * 6 + 4] = q * 4 + 2
			idx[q * 6 + 5] = q * 4 + 3
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = nr
		a[Mesh.ARRAY_INDEX] = idx
		if not col.is_empty():
			a[Mesh.ARRAY_COLOR] = col
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "leaf" if part.begins_with("leaf") else part)
	var err := ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("cannot save %s: %s" % [name, error_string(err)])
	var b := 0
	for s in mesh.get_surface_count():
		b += mesh.surface_get_array_len(s) * (12 if s == mesh.get_surface_count() - 1 else 16) + mesh.surface_get_array_index_len(s) * (4 if mesh.surface_get_array_len(s) > 65535 else 2)
	return b
