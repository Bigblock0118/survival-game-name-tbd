class_name ModelCache
extends RefCounted
## Keeps the voxel item surface arrays and tree trunk point arrays built behind
## the loading screen in one binary file under `user://cache/`, named by a
## hash of every input file and builder script (Block, question 93303 (a)).
##
## Format (`models-<16-hex>.bin`, pure value types, no Object instances, ZSTD compressed):
##   4B magic "SEMC"
##   4B uint32 format version
##   4B uint32 compression mode (`FileAccess.COMPRESSION_ZSTD`)
##   4B uint32 UTF-8 hash length (64)
##   64B full lowercase hex SHA-256 hash
##   4B uint32 uncompressed payload byte length
##   4B uint32 stored (compressed) payload byte length
##   32B raw SHA-256 digest of stored payload bytes
##   N bytes compressed `var_to_bytes({"items": ..., "tree_girth": ..., "item_count": ..., "tree_count": ...})`
##
## Main thread only. Never read or written from worker threads. Session state
## lives in `Engine` metadata (static vars on class_name scripts can reset).

const META := "survival_model_cache"
const CACHE_DIR := "user://cache"
const FILE_PREFIX := "models-"
const FILE_SUFFIX := ".bin"
const MAGIC := "SEMC"
const FORMAT_VERSION := 1
const COMPRESSION := FileAccess.COMPRESSION_ZSTD
const MAX_RAW_BYTES := 1024 * 1024 * 1024   # sanity cap against corrupt headers (1 GiB)
const SHORT_HASH_LEN := 16
const HASH_HEX_LEN := 64
const MODELS_DIR := "res://assets/models"
const TEXTURES_JSON := "res://data/textures.json"
const BUILDER_SCRIPTS := [
	"res://scripts/entities/model_cache.gd",
	"res://scripts/entities/voxel_items.gd",
	"res://scripts/entities/tree_girth.gd",
	"res://scripts/entities/model_meshes.gd",
]


static func _state() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {
			"dir": CACHE_DIR,
			"extra_tag": "",
			"hash": "",
			"loaded": false,
			"items": {},
			"tree_girth": {},
			"dirty": false,
			"batch": 0,
			"status": "none",
			"last_load_us": 0,
			"last_save_us": 0,
			"last_hash_us": 0,
		})
	var st: Dictionary = Engine.get_meta(META)
	return st


## Clear the in-memory session cache (used by tests to simulate a fresh start).
## Does not delete any file on disk.
static func reset_session(cache_dir: String = "", extra_tag: String = "") -> void:
	var dir := cache_dir if cache_dir != "" else CACHE_DIR
	Engine.set_meta(META, {
		"dir": dir,
		"extra_tag": extra_tag,
		"hash": "",
		"loaded": false,
		"items": {},
		"tree_girth": {},
		"dirty": false,
		"batch": 0,
		"status": "none",
		"last_load_us": 0,
		"last_save_us": 0,
		"last_hash_us": 0,
	})


## Short status string from the last load attempt ("hit", "missing", "bad_magic",
## "bad_version", "bad_hash", "bad_size", "bad_checksum", "bad_payload", "io_error").
static func last_status() -> String:
	return String(_state()["status"])


## Timings in microseconds from the last hash / load / save operations.
static func timings() -> Dictionary:
	var st := _state()
	return {
		"hash_us": int(st["last_hash_us"]),
		"load_us": int(st["last_load_us"]),
		"save_us": int(st["last_save_us"]),
	}


## Filename ("models-<short>.bin") for a full SHA-256 hex hash.
static func file_name_for(full_hash: String) -> String:
	return FILE_PREFIX + full_hash.left(SHORT_HASH_LEN) + FILE_SUFFIX


## Full `user://` path for the active hash (or a given hash).
static func path_for(full_hash: String = "", cache_dir: String = "") -> String:
	var st := _state()
	var d := cache_dir if cache_dir != "" else String(st["dir"])
	var h := full_hash if full_hash != "" else current_hash()
	return d.trim_suffix("/") + "/" + file_name_for(h)


## Compute (and cache for this session) the SHA-256 hash covering every model
## JSON file, texture config, pack tree model file and builder script.
static func current_hash() -> String:
	var st := _state()
	var existing := String(st["hash"])
	if existing != "":
		return existing
	var t0 := Time.get_ticks_usec()
	var h := compute_hash(String(st["extra_tag"]))
	st["hash"] = h
	st["last_hash_us"] = Time.get_ticks_usec() - t0
	return h


## Deterministic SHA-256 hex digest of all builder inputs and source files.
## `extra_tag` lets tests verify input changes without editing project files.
## `override_files`: optional Dictionary {res_or_user_path: PackedByteArray} for tests.
static func compute_hash(extra_tag: String = "", override_files: Dictionary = {}) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	_feed_str(ctx, "format:%d|godot:%s|tag:%s\n" % [
		FORMAT_VERSION,
		String(Engine.get_version_info().get("string", "")),
		extra_tag,
	])
	var stamped := BuildInfo.stamped_commit()
	var model_files := _sorted_model_jsons()
	var total := model_files.size() + BUILDER_SCRIPTS.size() + 1
	var done := 0
	for p in model_files:
		_feed_file(ctx, p, override_files)
		done += 1
		if done % 8 == 0:
			LoadProgress.at(float(done) / maxi(total, 1) * 0.05)
	_feed_file(ctx, TEXTURES_JSON, override_files)
	for tp in _tree_model_files(override_files):
		_feed_file(ctx, tp, override_files)
	for sp in BUILDER_SCRIPTS:
		if override_files.has(sp):
			_feed_str(ctx, "src:%s\n" % sp)
			_feed_bytes(ctx, override_files[sp] as PackedByteArray)
		else:
			var text := FileAccess.get_file_as_string(sp) if FileAccess.file_exists(sp) else ""
			if text != "":
				_feed_str(ctx, "src:%s:%d\n" % [sp, text.length()])
				ctx.update(text.to_utf8_buffer())
			else:
				_feed_str(ctx, "exported:%s:%s\n" % [sp, stamped])
	return ctx.finish().hex_encode()


static func _sorted_model_jsons() -> Array[String]:
	var names: Array[String] = []
	for f in DirAccess.get_files_at(MODELS_DIR):
		if f.ends_with(".json"):
			names.append(String(f))
	names.sort()
	var out: Array[String] = []
	for n in names:
		out.append(MODELS_DIR + "/" + n)
	return out


static func _tree_model_files(override_files: Dictionary) -> Array[String]:
	var raw := ""
	if override_files.has(TEXTURES_JSON):
		raw = (override_files[TEXTURES_JSON] as PackedByteArray).get_string_from_utf8()
	elif FileAccess.file_exists(TEXTURES_JSON):
		raw = FileAccess.get_file_as_string(TEXTURES_JSON)
	if raw == "":
		return []
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return []
	var models: Variant = (parsed as Dictionary).get("models", {})
	if not (models is Dictionary):
		return []
	var seen := {}
	var out: Array[String] = []
	for k in (models as Dictionary):
		if not String(k).begins_with("tree."):
			continue
		var entry: Variant = (models as Dictionary)[k]
		if not (entry is Dictionary):
			continue
		for list_key in ["near", "far"]:
			var arr: Variant = (entry as Dictionary).get(list_key, [])
			if not (arr is Array):
				continue
			for item in (arr as Array):
				var p := String(item)
				if p == "" or p.begins_with("voxel:") or seen.has(p):
					continue
				seen[p] = true
				out.append(p)
	out.sort()
	return out


static func _feed_str(ctx: HashingContext, s: String) -> void:
	ctx.update(s.to_utf8_buffer())


static func _feed_bytes(ctx: HashingContext, b: PackedByteArray) -> void:
	var header := PackedByteArray()
	header.resize(4)
	header.encode_u32(0, b.size())
	ctx.update(header)
	if b.size() > 0:
		ctx.update(b)


static func _feed_file(ctx: HashingContext, path: String, override_files: Dictionary) -> void:
	_feed_str(ctx, "file:%s\n" % path)
	if override_files.has(path):
		_feed_bytes(ctx, override_files[path] as PackedByteArray)
		return
	if FileAccess.file_exists(path):
		var b := FileAccess.get_file_as_bytes(path)
		if b.size() > 0:
			_feed_bytes(ctx, b)
			return
	var imp := path + ".import"
	if FileAccess.file_exists(imp):
		_feed_str(ctx, "imp:")
		_feed_bytes(ctx, FileAccess.get_file_as_bytes(imp))
	else:
		_feed_str(ctx, "missing\n")


## Batch multiple store_* calls (tree girth + voxel items) into one disk write.
static func begin_batch() -> void:
	var st := _state()
	st["batch"] = int(st["batch"]) + 1


## End a batch and flush to disk once if anything new was added.
static func end_batch() -> void:
	var st := _state()
	var n := maxi(0, int(st["batch"]) - 1)
	st["batch"] = n
	if n == 0 and bool(st["dirty"]):
		flush()


static func _ensure_loaded() -> Dictionary:
	var st := _state()
	if bool(st["loaded"]):
		return st
	st["loaded"] = true
	var h := current_hash()
	var p := path_for(h)
	var t0 := Time.get_ticks_usec()
	var res := read_validated(p, h)
	st["last_load_us"] = Time.get_ticks_usec() - t0
	st["status"] = String(res["status"])
	if bool(res["ok"]):
		var payload: Dictionary = res["payload"]
		st["items"] = payload["items"]
		st["tree_girth"] = payload["tree_girth"]
	else:
		st["items"] = {}
		st["tree_girth"] = {}
	return st


## Read and validate a cache file on disk. Pure read; never modifies session state.
## Returns {"ok": bool, "status": String, "payload": Dictionary}.
static func read_validated(path: String, expected_hash: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "status": "missing", "payload": {}}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "status": "io_error", "payload": {}}
	var file_len := f.get_length()
	var header_len := 4 + 4 + 4 + 4 + HASH_HEX_LEN + 4 + 4 + 32
	if file_len < header_len + 1:
		f.close()
		return {"ok": false, "status": "bad_size", "payload": {}}
	var magic := f.get_buffer(4)
	if magic != MAGIC.to_ascii_buffer():
		f.close()
		return {"ok": false, "status": "bad_magic", "payload": {}}
	var version := f.get_32()
	if version != FORMAT_VERSION:
		f.close()
		return {"ok": false, "status": "bad_version", "payload": {}}
	var comp := f.get_32()
	if comp != COMPRESSION:
		f.close()
		return {"ok": false, "status": "bad_version", "payload": {}}
	var hash_len := f.get_32()
	if hash_len != HASH_HEX_LEN:
		f.close()
		return {"ok": false, "status": "bad_hash", "payload": {}}
	var stored_hash := f.get_buffer(hash_len).get_string_from_utf8()
	if stored_hash != expected_hash:
		f.close()
		return {"ok": false, "status": "bad_hash", "payload": {}}
	var raw_len := f.get_32()
	var stored_len := f.get_32()
	if raw_len <= 0 or raw_len > MAX_RAW_BYTES or stored_len <= 0 or header_len + stored_len != file_len:
		f.close()
		return {"ok": false, "status": "bad_size", "payload": {}}
	var expected_sha := f.get_buffer(32)
	var stored_bytes := f.get_buffer(stored_len)
	f.close()
	if stored_bytes.size() != stored_len:
		return {"ok": false, "status": "bad_size", "payload": {}}
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(stored_bytes)
	if ctx.finish() != expected_sha:
		return {"ok": false, "status": "bad_checksum", "payload": {}}
	var payload_bytes := stored_bytes.decompress(raw_len, comp)
	if payload_bytes.size() != raw_len:
		return {"ok": false, "status": "bad_size", "payload": {}}
	# bytes_to_var defaults to allow_objects = false: never deserializes Objects.
	var data: Variant = bytes_to_var(payload_bytes)
	if not (data is Dictionary):
		return {"ok": false, "status": "bad_payload", "payload": {}}
	var d: Dictionary = data
	var items_v: Variant = d.get("items")
	var girth_v: Variant = d.get("tree_girth")
	var item_count_v: Variant = d.get("item_count")
	var tree_count_v: Variant = d.get("tree_count")
	if not (items_v is Dictionary) or not (girth_v is Dictionary):
		return {"ok": false, "status": "bad_payload", "payload": {}}
	if not (item_count_v is int) or not (tree_count_v is int):
		return {"ok": false, "status": "bad_payload", "payload": {}}
	if (items_v as Dictionary).size() != int(item_count_v):
		return {"ok": false, "status": "bad_size", "payload": {}}
	if (girth_v as Dictionary).size() != int(tree_count_v):
		return {"ok": false, "status": "bad_size", "payload": {}}
	return {"ok": true, "status": "hit", "payload": d}


## Cached voxel item surface data: {item_id: [is_cell_bool, made_array]}.
static func load_items() -> Dictionary:
	var st := _ensure_loaded()
	var items: Dictionary = st["items"]
	return items


## Cached tree trunk girth point arrays: {girth_path: [PackedVector3Array, ...]}.
static func load_tree_girth() -> Dictionary:
	var st := _ensure_loaded()
	var girth: Dictionary = st["tree_girth"]
	return girth


## Record newly built voxel item surface data and write (or defer in a batch).
static func store_items(new_items: Dictionary) -> void:
	if new_items.is_empty():
		return
	var st := _ensure_loaded()
	var items: Dictionary = st["items"]
	for k in new_items:
		items[k] = new_items[k]
	st["dirty"] = true
	if int(st["batch"]) == 0:
		flush()


## Record newly computed tree trunk point arrays and write (or defer in a batch).
static func store_tree_girth(new_girth: Dictionary) -> void:
	if new_girth.is_empty():
		return
	var st := _ensure_loaded()
	var girth: Dictionary = st["tree_girth"]
	for k in new_girth:
		girth[k] = new_girth[k]
	st["dirty"] = true
	if int(st["batch"]) == 0:
		flush()


## Write the active session cache atomically to disk and prune older files.
## Returns true on success. Main thread only.
static func flush() -> bool:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return false
	var st := _state()
	var h := current_hash()
	var items: Dictionary = st["items"]
	var girth: Dictionary = st["tree_girth"]
	var payload := {
		"items": items,
		"tree_girth": girth,
		"item_count": items.size(),
		"tree_count": girth.size(),
	}
	var dir_path := String(st["dir"])
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	var mk := DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk != OK and not DirAccess.dir_exists_absolute(abs_dir):
		return false
	var t0 := Time.get_ticks_usec()
	# var_to_bytes defaults to full_objects = false: never serializes Objects.
	var raw_bytes := var_to_bytes(payload)
	var stored_bytes := raw_bytes.compress(COMPRESSION)
	if stored_bytes.is_empty():
		return false
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(stored_bytes)
	var sha := ctx.finish()
	var hash_bytes := h.to_utf8_buffer()
	if hash_bytes.size() != HASH_HEX_LEN:
		return false
	var keep_name := file_name_for(h)
	var target := dir_path.trim_suffix("/") + "/" + keep_name
	var tmp := target + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(FORMAT_VERSION)
	f.store_32(COMPRESSION)
	f.store_32(hash_bytes.size())
	f.store_buffer(hash_bytes)
	f.store_32(raw_bytes.size())
	f.store_32(stored_bytes.size())
	f.store_buffer(sha)
	f.store_buffer(stored_bytes)
	var err := f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_target := ProjectSettings.globalize_path(target)
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(abs_target)
	var ren := DirAccess.rename_absolute(abs_tmp, abs_target)
	if ren != OK:
		DirAccess.remove_absolute(abs_tmp)
		return false
	st["dirty"] = false
	st["last_save_us"] = Time.get_ticks_usec() - t0
	_prune_old_files(dir_path, keep_name)
	return true


## Delete older `models-*.bin` (and leftover `.tmp`) files in `dir_path`.
static func _prune_old_files(dir_path: String, keep_name: String) -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
		return
	var base := dir_path.trim_suffix("/")
	for f in DirAccess.get_files_at(base):
		var name := String(f)
		if name == keep_name or not name.begins_with(FILE_PREFIX):
			continue
		if name.ends_with(FILE_SUFFIX) or name.ends_with(FILE_SUFFIX + ".tmp"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(base + "/" + name))
