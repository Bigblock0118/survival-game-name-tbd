extends SceneTree
## Turns the voxel shapes written by sea_animals_voxel.py into the scenes the
## game loads (SeaModels): one per species, a mesh for each moving part, set
## at the part's pivot, and "Far", the whole animal in bigger voxels.
## Run by sea_animals_voxel.py: -- <shapes.json> <output folder>


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	for sp: String in all:
		var d: Dictionary = all[sp]
		var v := float(d["v"])
		var colours: Array = d["colours"]
		var root := Node3D.new()
		root.name = sp
		root.set_meta("v", v)
		var parts: Dictionary = d["parts"]
		for pname: String in parts:
			var p: Dictionary = parts[pname]
			var at: Array = p["at"]
			_add(root, pname, _mesh(p["quads"], colours, v, Vector3.ZERO), Vector3(float(at[0]), float(at[1]), float(at[2])))
		# The far cells are twice as big and start on the same corner.
		_add(root, "Far", _mesh(d["far"], colours, v * 2.0, Vector3.ONE * -0.5 * v), Vector3.ZERO)
		var scene := PackedScene.new()
		scene.pack(root)
		var err := ResourceSaver.save(scene, "%s/%s.scn" % [args[1], sp], ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			printerr("could not save ", sp, ": ", err)
		root.free()
	quit()


func _add(root: Node3D, pname: String, mesh: Mesh, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = pname
	mi.mesh = mesh
	mi.position = at
	root.add_child(mi)
	mi.owner = root


## Rectangles of cells as one indexed mesh with flat sides and vertex colours.
func _mesh(quads: Array, colours: Array, v: float, off: Vector3) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for q: Array in quads:
		var axis := int(q[0])
		var side := int(q[1])
		var ua := 1 if axis == 0 else 0
		var wa := 1 if axis == 2 else 2
		var n := Vector3.ZERO
		n[axis] = float(side)
		var rgb: Array = colours[int(q[7]) - 1]
		var c := Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))
		var base := pos.size()
		for k: Vector2i in [Vector2i(3, 4), Vector2i(5, 4), Vector2i(5, 6), Vector2i(3, 6)]:
			var p := Vector3.ZERO
			p[axis] = float(q[2])
			p[ua] = float(q[k.x])
			p[wa] = float(q[k.y])
			pos.append(p * v + off)
			nrm.append(n)
			col.append(c)
		# Clockwise seen from outside, as Godot's front faces are.
		var turn := (pos[base + 1] - pos[base]).cross(pos[base + 2] - pos[base]).dot(n) > 0.0
		for i: int in ([0, 2, 1, 0, 3, 2] if turn else [0, 1, 2, 0, 2, 3]):
			idx.append(base + i)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return m
