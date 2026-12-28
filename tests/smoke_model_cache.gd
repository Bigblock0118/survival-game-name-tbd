extends RefCounted
## Smoke checks for the on-disk model cache (Block's answer to question 93303):
## a build writes `models-<hash>.bin`; a second start reads it and produces the
## exact same meshes; changing one input changes the hash; a damaged or
## truncated file falls back to building cleanly and repairs the file; older
## hash files are deleted.
## Auto-discovered by tests/step_finder.gd (`static func run(t)`).

const TEST_DIR := "user://cache_smoke_model_cache"


static func run(t) -> void:
	print("-- model cache on disk (question 93303)")
	var prev_cache: Variant = Engine.get_meta(ModelCache.META) if Engine.has_meta(ModelCache.META) else null
	_clear_dir(TEST_DIR)
	var sample_ids := _sample_ids()
	t.check(sample_ids.size() >= 6, "model cache test finds box and cell voxel items to sample (%d)" % sample_ids.size())
	var meshes: Dictionary = VoxelItems._cache()["meshes"]
	var saved_meshes := {}
	for id in sample_ids:
		if meshes.has(id):
			saved_meshes[id] = meshes[id]
			meshes.erase(id)

	# 1. Cold build writes the cache file.
	ModelCache.reset_session(TEST_DIR, "smoke_v1")
	VoxelItems.prewarm(sample_ids)
	var h1 := ModelCache.current_hash()
	var p1 := ModelCache.path_for(h1, TEST_DIR)
	t.check(ModelCache.last_status() == "missing", "cold start sees no cache file yet (%s)" % ModelCache.last_status())
	t.check(FileAccess.file_exists(p1), "cold build writes cache file %s" % p1)
	var built_snap := _snapshot_meshes(meshes, sample_ids)

	# 2. Second start reads from disk and produces identical meshes.
	for id in sample_ids:
		meshes.erase(id)
	ModelCache.reset_session(TEST_DIR, "smoke_v1")
	VoxelItems.prewarm(sample_ids)
	t.check(ModelCache.last_status() == "hit", "second start loads from disk cache (%s)" % ModelCache.last_status())
	var warm_snap := _snapshot_meshes(meshes, sample_ids)
	t.check(_snapshots_match(built_snap, warm_snap), "meshes loaded from cache match freshly built meshes (vertex counts and checksums)")

	# 3. Changing one input file or builder input changes the hash.
	var base_h := ModelCache.compute_hash("smoke_v1")
	var tag_h := ModelCache.compute_hash("smoke_v2")
	var json_h := ModelCache.compute_hash("smoke_v1", {"res://assets/models/voxel_items_sawdust.json": "changed".to_utf8_buffer()})
	var src_h := ModelCache.compute_hash("smoke_v1", {"res://scripts/entities/voxel_items.gd": "# changed".to_utf8_buffer()})
	t.check(base_h != tag_h and base_h != json_h and base_h != src_h, "changing tag, model JSON, or builder script source each changes the hash")

	# 4. Writing a newer hash prunes older `models-*.bin` files.
	var stale := TEST_DIR + "/models-0000000000000000.bin"
	var sf := FileAccess.open(stale, FileAccess.WRITE)
	sf.store_string("old")
	sf.close()
	t.check(FileAccess.file_exists(stale), "stale cache file exists before flush")
	ModelCache.flush()
	t.check(not FileAccess.file_exists(stale) and FileAccess.file_exists(p1), "flushing removes older models-*.bin files while keeping current one")

	# 5. Truncated / corrupted cache file falls back cleanly to building and repairs it.
	for id in sample_ids:
		meshes.erase(id)
	var raw := FileAccess.get_file_as_bytes(p1)
	var bad := raw.duplicate()
	var mid := bad.size() / 2
	bad[mid] = bad[mid] ^ 0xFF
	var wf := FileAccess.open(p1, FileAccess.WRITE)
	wf.store_buffer(bad)
	wf.close()
	ModelCache.reset_session(TEST_DIR, "smoke_v1")
	VoxelItems.prewarm(sample_ids)
	t.check(ModelCache.last_status() == "bad_checksum", "corrupted cache file is rejected (%s)" % ModelCache.last_status())
	var repaired_snap := _snapshot_meshes(meshes, sample_ids)
	t.check(_snapshots_match(built_snap, repaired_snap), "corrupted cache falls back to identical rebuilt meshes")
	var recheck := ModelCache.read_validated(p1, h1)
	t.check(bool(recheck["ok"]), "rebuilding after corruption rewrites a valid cache file")

	# 6. Truncated file falls back cleanly too.
	for id in sample_ids:
		meshes.erase(id)
	var tf := FileAccess.open(p1, FileAccess.WRITE)
	tf.store_buffer(raw.slice(0, 20))
	tf.close()
	ModelCache.reset_session(TEST_DIR, "smoke_v1")
	VoxelItems.prewarm(sample_ids)
	t.check(ModelCache.last_status() == "bad_size", "truncated cache file is rejected (%s)" % ModelCache.last_status())
	t.check(_snapshots_match(built_snap, _snapshot_meshes(meshes, sample_ids)), "truncated cache falls back to identical rebuilt meshes")

	# Restore shared meshes and ModelCache session state; remove test directory.
	for id in sample_ids:
		if saved_meshes.has(id):
			meshes[id] = saved_meshes[id]
		else:
			meshes.erase(id)
	if prev_cache != null:
		Engine.set_meta(ModelCache.META, prev_cache)
	elif Engine.has_meta(ModelCache.META):
		Engine.remove_meta(ModelCache.META)
	_clear_dir(TEST_DIR)


static func _sample_ids() -> Array:
	var out: Array = []
	var boxes := 0
	var cells := 0
	for id in VoxelItems.ids():
		if VoxelItems.has_scene(id):
			continue
		if VoxelItems.is_voxelized(id) and cells < 4:
			cells += 1
			out.append(id)
		elif not VoxelItems.is_voxelized(id) and boxes < 4:
			boxes += 1
			out.append(id)
		if boxes >= 4 and cells >= 4:
			break
	return out


static func _snapshot_meshes(meshes: Dictionary, ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		var m: Mesh = meshes.get(id)
		if m == null:
			out[id] = {"null": true}
			continue
		var sfc := m.get_surface_count()
		var total_verts := 0
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		for si in sfc:
			var arr := m.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			total_verts += verts.size()
			ctx.update(verts.to_byte_array())
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array:
				ctx.update((idx as PackedInt32Array).to_byte_array())
			var fmt: int = int(RenderingServer.mesh_get_surface((m as ArrayMesh).get_rid(), si)["format"])
			var fmt_b := PackedByteArray()
			fmt_b.resize(4)
			fmt_b.encode_u32(0, fmt)
			ctx.update(fmt_b)
		out[id] = {"null": false, "surfaces": sfc, "verts": total_verts, "sha": ctx.finish().hex_encode()}
	return out


static func _snapshots_match(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k):
			return false
		var ea: Dictionary = a[k]
		var eb: Dictionary = b[k]
		if str(ea) != str(eb):
			return false
	return true


static func _clear_dir(dir_path: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir_path + "/" + String(f)))
	DirAccess.remove_absolute(abs_dir)
