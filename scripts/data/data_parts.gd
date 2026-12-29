class_name DataParts
extends RefCounted
## Per-feature data files beside the big shared ones (Block, 2026-12-24,
## the project review's merge-conflict fixes): data/items.json, data/guide.json
## and data/textures.json were edited by most open pull requests, so a new
## feature can put its own items, guide pages and art in a small file of its
## own instead, and two branches no longer touch the same lines.
##
## The game reads the big file first, then every *.json in its folder in name
## order, and merges them in:
## - data/items/NAME.json: {"items": {id: {...}}}, appended to the item table.
## - data/recipes/NAME.json: {"recipes": {id: {...}}}, all of the game's own
##   recipes, a file for each goal and one for each new feature (Block,
##   2026-12-28); data/recipes.json keeps the settings and the "order".
## - data/tips/NAME.json: "tips" and "no_tip", appended to data/tips.json.
## - data/textures/NAME.json: any of "blocks", "entities", "models", "items",
##   each {key: {...}}, appended to that table of data/textures.json.
## - data/guide/NAME.json: "chapters" ([{"id", "title"?, "entries": [...]}]: a
##   chapter whose id is already there gets the entries at its end, a new one
##   needs a title and is added after the others), "sources" and
##   "search_words" ({key: ...}, appended).
## Keys starting with "_" are notes and are skipped. An id or key defined twice
## (in the big file and a part, or in two parts), an unknown top-level key or
## a part that doesn't parse is an error, so the game fails at startup (and
## the smoke test fails) instead of one silently replacing the other.
## Mods (`Mods`, Block, 2026-12-24) go through the same merges: their files
## come after the folder's parts (`extra`), so a mod can't replace the game's
## own ids either.
## Main thread only.

const ITEMS_DIR := "res://data/items/"
const RECIPES_DIR := "res://data/recipes/"
const TEXTURES_DIR := "res://data/textures/"
const GUIDE_DIR := "res://data/guide/"
const TIPS_DIR := "res://data/tips/"
## The tables a textures part may add to.
const TEXTURE_TABLES := ["blocks", "entities", "models", "items", "wood_colours", "wood_looks"]


## The part files in a folder, by name ("" = none; a missing folder is fine).
static func files(dir: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var names := DirAccess.get_files_at(dir)
	var sorted: Array[String] = []
	for n in names:
		if n.get_extension() == "json":
			sorted.append(n)
	sorted.sort()
	for n in sorted:
		out.append(dir.path_join(n))
	return out


## One part file as a Dictionary ({} with an error when it can't be read).
static func read(path: String, errors: Array[String]) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "" and FileAccess.get_open_error() != OK:
		errors.append("cannot open %s" % path)
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s line %d: %s" % [_label(path), json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: top level must be an object" % _label(path))
		return {}
	return json.data


## Merge data/items/*.json (or `dir`), then the files in `extra`, into the
## parsed data/items.json.
static func merge_items(base: Dictionary, errors: Array[String], dir: String = ITEMS_DIR, extra: Array[String] = []) -> void:
	_merge_tables(base, ["items"], "data/items.json", _with(dir, extra), errors)


## Merge data/textures/*.json (or `dir`), then `extra`, into the parsed
## data/textures.json.
static func merge_textures(base: Dictionary, errors: Array[String], dir: String = TEXTURES_DIR, extra: Array[String] = []) -> void:
	_merge_tables(base, TEXTURE_TABLES, "data/textures.json", _with(dir, extra), errors)


## Merge data/recipes/*.json (or `dir`; "" for none), then `extra`, into the
## parsed data/recipes.json (Block, 2026-12-28: recipes split by goal).
static func merge_recipes(base: Dictionary, errors: Array[String], dir: String = RECIPES_DIR, extra: Array[String] = []) -> void:
	_merge_tables(base, ["recipes"], "data/recipes.json", _with(dir, extra), errors)


## Put the merged recipes in the order data/recipes.json lists ("order"), the
## others after them as they came. Which file a recipe is in must not decide
## what two parts in the hands make: the first that fits does (HandAssembly).
static func order_recipes(base: Dictionary, errors: Array[String]) -> void:
	var rows = base.get("recipes", {})
	var order = base.get("order", [])
	if typeof(rows) != TYPE_DICTIONARY or typeof(order) != TYPE_ARRAY:
		errors.append("data/recipes.json: 'recipes' must be an object and 'order' a list")
		return
	var out := {}
	for id in order:
		if not (rows as Dictionary).has(id):
			errors.append("data/recipes.json: 'order' names '%s', which no recipe file has" % id)
		elif out.has(id):
			errors.append("data/recipes.json: 'order' names '%s' twice" % id)
		else:
			out[id] = rows[id]
	for id in rows:
		if not out.has(id):
			out[id] = rows[id]
	base["recipes"] = out


## Merge data/tips/*.json (or `dir`) into the parsed data/tips.json
## (FirstTips).
static func merge_tips(base: Dictionary, errors: Array[String], dir: String = TIPS_DIR) -> void:
	_merge_tables(base, ["tips", "no_tip"], "data/tips.json", files(dir), errors)


## Merge data/guide/*.json (or `dir`), then `extra`, into the parsed
## data/guide.json.
static func merge_guide(base: Dictionary, errors: Array[String], dir: String = GUIDE_DIR, extra: Array[String] = []) -> void:
	if not base.has("chapters") or typeof(base["chapters"]) != TYPE_ARRAY:
		base["chapters"] = []
	var chapters: Array = base["chapters"]
	var chapter_at := {}   # chapter id -> index in chapters
	var entry_from := {}   # entry id -> file that defined it
	for i in chapters.size():
		var ch = chapters[i]
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		chapter_at[String(ch.get("id", ""))] = i
		for e in (ch.get("entries", []) as Array):
			if typeof(e) == TYPE_DICTIONARY:
				entry_from[String(e.get("id", ""))] = "data/guide.json"
	var from := {"sources": {}, "search_words": {}}
	for table in from:
		if not base.has(table) or typeof(base[table]) != TYPE_DICTIONARY:
			base[table] = {}
		for k in (base[table] as Dictionary):
			from[table][k] = "data/guide.json"
	for path in _with(dir, extra):
		var part := read(path, errors)
		var label := _label(path)
		for key in part:
			var k := String(key)
			if k.begins_with("_"):
				continue
			if k == "chapters":
				if typeof(part[k]) != TYPE_ARRAY:
					errors.append("%s: chapters must be a list" % label)
					continue
				for ch in (part[k] as Array):
					_merge_chapter(ch, chapters, chapter_at, entry_from, label, errors)
			elif from.has(k):
				_merge_dict(base, k, part[k], from[k], label, errors)
			else:
				errors.append("%s: unknown key '%s' (a guide part has chapters, sources and search_words)" % [label, k])


static func _merge_chapter(ch, chapters: Array, chapter_at: Dictionary, entry_from: Dictionary,
		label: String, errors: Array[String]) -> void:
	if typeof(ch) != TYPE_DICTIONARY or String(ch.get("id", "")) == "":
		errors.append("%s: each chapter needs an id" % label)
		return
	var cid := String(ch["id"])
	var entries = ch.get("entries", [])
	if typeof(entries) != TYPE_ARRAY:
		errors.append("%s: chapter %s entries must be a list" % [label, cid])
		return
	var target: Dictionary
	if chapter_at.has(cid):
		target = chapters[int(chapter_at[cid])]
		if ch.has("title") and String(ch["title"]) != String(target.get("title", "")):
			errors.append("%s: chapter %s already has the title '%s'; leave the title out to add pages to it" % [label, cid, target.get("title", "")])
	else:
		if String(ch.get("title", "")) == "":
			errors.append("%s: new chapter %s needs a title" % [label, cid])
			return
		target = {"id": cid, "title": String(ch["title"]), "entries": []}
		chapter_at[cid] = chapters.size()
		chapters.append(target)
	if not target.has("entries") or typeof(target["entries"]) != TYPE_ARRAY:
		target["entries"] = []
	var into: Array = target["entries"]
	for e in (entries as Array):
		if typeof(e) != TYPE_DICTIONARY or String(e.get("id", "")) == "":
			errors.append("%s: each guide entry in chapter %s needs an id" % [label, cid])
			continue
		var eid := String(e["id"])
		if entry_from.has(eid):
			errors.append("%s: guide entry '%s' is defined twice (also in %s)" % [label, eid, entry_from[eid]])
			continue
		entry_from[eid] = label
		into.append(e)


## A folder's part files, then `extra`.
static func _with(dir: String, extra: Array[String]) -> Array[String]:
	var out: Array[String] = []
	if dir != "":
		out = files(dir)
	out.append_array(extra)
	return out


## Merge the named {id: ...} tables of every file in `paths` into `base`.
static func _merge_tables(base: Dictionary, tables: Array, base_label: String, paths: Array[String], errors: Array[String]) -> void:
	var from := {}
	for t in tables:
		from[t] = {}
		if not base.has(t) or typeof(base[t]) != TYPE_DICTIONARY:
			base[t] = {}
		for k in (base[t] as Dictionary):
			from[t][k] = base_label
	for path in paths:
		var part := read(path, errors)
		var label := _label(path)
		for key in part:
			var k := String(key)
			if k.begins_with("_"):
				continue
			if not from.has(k):
				errors.append("%s: unknown key '%s' (a part here may have %s)" % [label, k, ", ".join(PackedStringArray(tables))])
				continue
			_merge_dict(base, k, part[k], from[k], label, errors)


static func _merge_dict(base: Dictionary, table: String, add, from: Dictionary, label: String, errors: Array[String]) -> void:
	if typeof(add) != TYPE_DICTIONARY:
		errors.append("%s: %s must be an object" % [label, table])
		return
	var into: Dictionary = base[table]
	for k in (add as Dictionary):
		if String(k).begins_with("_"):
			continue
		if from.has(k):
			errors.append("%s: %s '%s' is defined twice (also in %s)" % [label, table, k, from[k]])
			continue
		from[k] = label
		into[k] = add[k]


## A file's path as errors name it: "data/items/salt.json", "mods/x/items.json".
static func label_of(path: String) -> String:
	return _label(path)


static func _label(path: String) -> String:
	var mods := Mods.root()
	if path.begins_with(mods + "/"):
		return "mods/" + path.substr(mods.length() + 1)
	return path.trim_prefix("res://").trim_prefix("user://")
