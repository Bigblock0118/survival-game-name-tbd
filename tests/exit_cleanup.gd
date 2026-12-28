extends RefCounted
## What a headless test run does just before it quits, so its last lines can
## be read: the game keeps meshes, materials, textures and shaders in `Engine`
## metadata (shared tables that must survive a script being re-initialised),
## and at exit the engine frees those after the renderer is gone, printing an
## error for each one ("RenderingServer::get_singleton() is null", up to
## 2,400 a smoke shard). They fail nothing, but a real error at exit would be
## lost among them (found in the bug check, asked for by Block, 2026-12-21).
## Dropping the caches while the renderer still exists frees them cleanly.
## The smoke test and the boot test call `free_cached_resources()` last.

## How far into nested tables to look, and how many entries of each: caches
## hold the same kind of thing all through, so the first few say what it is.
const DEPTH := 5
const SAMPLE := 64


## Removes every `Engine` metadata entry that holds a resource (directly or
## inside its dictionaries and arrays). Returns how many entries went.
static func free_cached_resources() -> int:
	var had_pages := Engine.has_meta(BlockTextures.ENTITY_PAGES_META)
	BlockTextures.clear_entity_pages()
	var dropped := 1 if had_pages else 0
	for key in Engine.get_meta_list():
		if holds_resource(Engine.get_meta(key), 0):
			Engine.remove_meta(key)
			dropped += 1
	return dropped


static func holds_resource(v: Variant, depth: int) -> bool:
	match typeof(v):
		TYPE_OBJECT:
			return is_instance_valid(v) and v is Resource
		TYPE_DICTIONARY:
			if depth >= DEPTH:
				return false
			var n := 0
			for k in (v as Dictionary):
				if holds_resource(k, depth + 1) or holds_resource((v as Dictionary)[k], depth + 1):
					return true
				n += 1
				if n >= SAMPLE:
					break
		TYPE_ARRAY:
			if depth >= DEPTH:
				return false
			var arr: Array = v
			for i in mini(arr.size(), SAMPLE):
				if holds_resource(arr[i], depth + 1):
					return true
	return false


## Smoke checks for the reader above (it runs for real only after the last
## check of a run, where nothing can be checked any more).
static func run(t) -> void:
	print("-- exit cleanup: cached resources are found in Engine metadata")
	var mesh := ArrayMesh.new()
	t.check(holds_resource(mesh, 0) and holds_resource({"a": {"b": [1, mesh]}}, 0) and holds_resource({mesh: 1}, 0),
		"a mesh is found on its own, inside nested tables and as a key")
	t.check(not holds_resource({"a": [1, 2.0, "x", Vector3.ZERO, PackedInt32Array([1])], "b": {}}, 0) and not holds_resource(null, 0) and not holds_resource(Node, 0),
		"plain data tables are left alone")
	var deep := {"a": {"b": {"c": {"d": {"e": {"f": mesh}}}}}}
	t.check(not holds_resource(deep, 0) and holds_resource(deep["a"]["b"], 0), "it looks %d tables deep" % DEPTH)
	var held := 0
	for key in Engine.get_meta_list():
		if holds_resource(Engine.get_meta(key), 0):
			held += 1
	t.check(held > 0, "the game's caches hold resources in Engine metadata (%d entries), which the run frees last" % held)
