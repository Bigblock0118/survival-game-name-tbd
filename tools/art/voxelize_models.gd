extends SceneTree
## Turns smooth art-pack models into blocky voxel stand-ins (Block, question
## 580: converted models now, his remade voxel sheets replace them as they
## arrive). Each model's surface is sampled densely; every cell of a square
## grid (VOXELS_ACROSS cells along the model's longest side) that the surface
## passes through is filled, coloured by the average of the model's own
## texture and colours there. Cells keep the model's own frame, so a lie or
## grip set for the model still fits.
##
## Run headless from the project folder:
##   godot --headless --path . -s res://tools/art/voxelize_models.gd -- ID=res://path.glb ...
## or with no ids for the default list in DEFAULT. Writes (merges into)
## assets/models/voxelized.json: id -> {"v": cell size m, "o": [x, y, z] of
## cell 0, "c": [[i, j, k, r, g, b], ...]}. VoxelItems draws them.

const OUT := "res://assets/models/voxelized.json"
const VOXELS_ACROSS := 32
const MIN_CELL := 0.006

var tex_cache := {}


func _init() -> void:
	var jobs := {}
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=", true, 1)
		if kv.size() == 2:
			jobs[kv[0]] = kv[1]
	var out := {}
	if FileAccess.file_exists(OUT):
		var old = JSON.parse_string(FileAccess.get_file_as_string(OUT))
		if old is Dictionary:
			out = old
	for id in jobs:
		var res := voxelize(String(jobs[id]))
		if res.is_empty():
			print("VOXELIZE failed ", id, " ", jobs[id])
			continue
		res["src"] = String(jobs[id]).trim_prefix("res://assets/models/")
		out[id] = res
		print("VOXELIZE %s %d cells, cell %.3f m" % [id, (res["c"] as Array).size(), float(res["v"])])
	var keys := out.keys()
	keys.sort()
	var sorted := {"_about": "Voxel stand-ins of smooth art-pack models (question 580), made by tools/art/voxelize_models.gd; regenerate, don't hand-edit."}
	for k in keys:
		if not String(k).begins_with("_"):
			sorted[k] = out[k]
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(sorted))
	f.close()
	quit()


func voxelize(path: String) -> Dictionary:
	var n := ModelMeshes.instance(path)
	if n == null:
		return {}
	# Every mesh with its node transform, as triangles with colour lookups.
	var parts: Array = []   # [Mesh, Transform3D, materials]
	_collect(n, Transform3D.IDENTITY, parts)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p in parts:
		var b: AABB = (p[1] as Transform3D) * (p[0] as Mesh).get_aabb()
		lo = lo.min(b.position)
		hi = hi.max(b.end)
	var size := hi - lo
	var v := maxf(maxf(size.x, maxf(size.y, size.z)) / VOXELS_ACROSS, MIN_CELL)
	var cells := {}   # Vector3i -> [r, g, b, n]
	for p in parts:
		var mesh: Mesh = p[0]
		var xf: Transform3D = p[1]
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uvs = a[Mesh.ARRAY_TEX_UV]
			var cols = a[Mesh.ARRAY_COLOR]
			var idx = a[Mesh.ARRAY_INDEX]
			var mat := mesh.surface_get_material(s)
			if p[2].size() > s and p[2][s] != null:
				mat = p[2][s]
			var base := Color.WHITE
			var img: Image = null
			var use_cols := false
			var cols_srgb := false
			if mat is StandardMaterial3D:
				base = (mat as StandardMaterial3D).albedo_color
				img = _image((mat as StandardMaterial3D).albedo_texture)
				use_cols = (mat as StandardMaterial3D).vertex_color_use_as_albedo
				cols_srgb = (mat as StandardMaterial3D).vertex_color_is_srgb
			var count: int = (idx as PackedInt32Array).size() if idx != null else verts.size()
			for t in range(0, count, 3):
				var i0: int = idx[t] if idx != null else t
				var i1: int = idx[t + 1] if idx != null else t + 1
				var i2: int = idx[t + 2] if idx != null else t + 2
				var p0 := xf * verts[i0]
				var p1 := xf * verts[i1]
				var p2 := xf * verts[i2]
				var steps := clampi(int(ceil(maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0))) / (v * 0.3))), 1, 200)
				for ui in steps + 1:
					for vi in steps + 1 - ui:
						var bu := float(ui) / steps
						var bv := float(vi) / steps
						var bw := 1.0 - bu - bv
						var pt := p0 * bw + p1 * bu + p2 * bv
						var c := base
						if img != null and uvs != null:
							var uv: Vector2 = uvs[i0] * bw + uvs[i1] * bu + uvs[i2] * bv
							var w := img.get_width()
							var h := img.get_height()
							var px := posmod(int(floor(uv.x * w)), w)
							var py := posmod(int(floor(uv.y * h)), h)
							c = c * img.get_pixel(px, py)
						if use_cols and cols != null and (cols as PackedColorArray).size() > i2:
							var vc: Color = cols[i0] * bw + cols[i1] * bu + cols[i2] * bv
							c = c * (vc if cols_srgb else vc.linear_to_srgb())   # glTF vertex colours are linear
						var key := Vector3i(floori((pt.x - lo.x) / v), floori((pt.y - lo.y) / v), floori((pt.z - lo.z) / v))
						var acc: Array = cells.get(key, [0.0, 0.0, 0.0, 0])
						acc[0] += c.r
						acc[1] += c.g
						acc[2] += c.b
						acc[3] += 1
						cells[key] = acc
	n.free()
	var list: Array = []
	for k: Vector3i in cells:
		var acc: Array = cells[k]
		var cnt := float(acc[3])
		var c := Color(acc[0] / cnt, acc[1] / cnt, acc[2] / cnt)
		list.append([k.x, k.y, k.z, c.r8, c.g8, c.b8])
	return {"v": snappedf(v, 0.0001), "o": [snappedf(lo.x, 0.0001), snappedf(lo.y, 0.0001), snappedf(lo.z, 0.0001)], "c": list}


func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	var here := xf
	if n is Node3D:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var mats: Array = []
		for s in mi.mesh.get_surface_count():
			mats.append(mi.get_surface_override_material(s))
		out.append([mi.mesh, here, mats])
	for c in n.get_children():
		_collect(c, here, out)


func _image(t: Texture2D) -> Image:
	if t == null:
		return null
	var key := t.get_instance_id()
	if tex_cache.has(key):
		return tex_cache[key]
	var img := t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		if img.has_mipmaps():
			img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
	tex_cache[key] = img
	return img
