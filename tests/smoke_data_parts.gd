extends RefCounted
## Smoke check for the per-feature data parts (`DataParts`; Block, 2026-12-24):
## data/items/*.json, data/guide/*.json and data/textures/*.json are merged into
## the three big files, the merged data is the same as one big file holding it
## all, and an id defined twice is an error rather than one silently winning.
## Own file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.

const TMP := "user://smoke_data_parts/"


static func run(t) -> void:
	print("-- data parts (data/items/, data/guide/, data/textures/)")
	_split_items(t)
	_split_textures(t)
	_split_guide(t)
	_twice(t)
	_live(t)
	_clear(TMP)


## Move about half the items into two parts: merged, it reads as items.json.
static func _split_items(t) -> void:
	var errors: Array[String] = []
	var full := DataParts.read("res://data/items.json", errors)
	var base: Dictionary = full.duplicate(true)
	var dir := _fresh("items")
	var ids: Array = (base["items"] as Dictionary).keys()
	var a := {}
	var b := {}
	for i in ids.size():
		if i % 2 == 1:
			(a if i % 4 == 1 else b)[ids[i]] = base["items"][ids[i]]
			(base["items"] as Dictionary).erase(ids[i])
	_write(dir + "a_half.json", {"_about": "test part", "items": a})
	_write(dir + "b_half.json", {"items": b})
	DataParts.merge_items(base, errors, dir)
	t.check(errors.is_empty(), "items split into two parts merge with no errors %s" % str(errors))
	t.check((base["items"] as Dictionary).size() == ids.size(), "every item is there after the merge (%d of %d)" % [(base["items"] as Dictionary).size(), ids.size()])
	t.check(_same(base, full), "items.json split into parts merges back to the same data")


static func _split_textures(t) -> void:
	var errors: Array[String] = []
	var full := DataParts.read("res://data/textures.json", errors)
	for table in DataParts.TEXTURE_TABLES:
		if not full.has(table):
			full[table] = {}  # the merge always makes every table, even one only parts fill
	var base: Dictionary = full.duplicate(true)
	var dir := _fresh("textures")
	var part := {}
	for table in DataParts.TEXTURE_TABLES:
		var keys: Array = (base.get(table, {}) as Dictionary).keys()
		part[table] = {}
		for i in range(keys.size() / 2, keys.size()):
			part[table][keys[i]] = base[table][keys[i]]
			(base[table] as Dictionary).erase(keys[i])
	_write(dir + "tail.json", part)
	DataParts.merge_textures(base, errors, dir)
	t.check(errors.is_empty(), "textures split into a part merge with no errors %s" % str(errors))
	t.check(_same(base, full), "textures.json split into a part merges back to the same data")


## Pages off the end of each chapter go into one part, the last chapter whole
## into another, half of sources and search_words into a third.
static func _split_guide(t) -> void:
	var errors: Array[String] = []
	var full := DataParts.read("res://data/guide.json", errors)
	var base: Dictionary = full.duplicate(true)
	var dir := _fresh("guide")
	var chapters: Array = base["chapters"]
	var last: Dictionary = chapters.pop_back()
	var tails := []
	for ch in chapters:
		var entries: Array = ch["entries"]
		var n := mini(2, entries.size() - 1)
		if n <= 0:
			continue
		tails.append({"id": ch["id"], "entries": entries.slice(entries.size() - n)})
		ch["entries"] = entries.slice(0, entries.size() - n)
	_write(dir + "a_pages.json", {"chapters": tails})
	_write(dir + "b_chapter.json", {"chapters": [last]})
	var more := {"sources": {}, "search_words": {}}
	for table in more:
		var keys: Array = (base[table] as Dictionary).keys()
		for i in range(keys.size() / 2, keys.size()):
			more[table][keys[i]] = base[table][keys[i]]
			(base[table] as Dictionary).erase(keys[i])
	_write(dir + "c_words.json", more)
	DataParts.merge_guide(base, errors, dir)
	t.check(errors.is_empty(), "guide split into parts merges with no errors %s" % str(errors))
	t.check(_same(base, full), "guide.json split into parts merges back to the same chapters, pages and words")


## An id defined twice, a bad key or a new chapter with no title is an error.
static func _twice(t) -> void:
	var errors: Array[String] = []
	var items := DataParts.read("res://data/items.json", errors)
	var some_id: String = (items["items"] as Dictionary).keys()[0]
	var kept = items["items"][some_id]
	var dir := _fresh("items_twice")
	_write(dir + "a.json", {"items": {some_id: {"name": "twice"}, "smoke_part_item": {"name": "x"}}})
	_write(dir + "b.json", {"items": {"smoke_part_item": {"name": "y"}}, "recipes": {}})
	DataParts.merge_items(items, errors, dir)
	t.check(_has(errors, "items '%s' is defined twice (also in data/items.json)" % some_id),
		"an item id in items.json and a part is an error %s" % str(errors))
	t.check(_has(errors, "items 'smoke_part_item' is defined twice"), "an item id in two parts is an error")
	t.check(_has(errors, "unknown key 'recipes'"), "an unknown key in an items part is an error")
	t.check(items["items"][some_id] == kept and items["items"]["smoke_part_item"]["name"] == "x",
		"the first definition stays; the second doesn't replace it")
	errors.clear()
	var tex := {"items": {"stick": {}}, "blocks": {}}
	dir = _fresh("textures_twice")
	_write(dir + "a.json", {"items": {"stick": {}}})
	DataParts.merge_textures(tex, errors, dir)
	t.check(_has(errors, "items 'stick' is defined twice"), "a texture key in textures.json and a part is an error")
	errors.clear()
	var guide := {"chapters": [{"id": "start", "title": "Start", "entries": [{"id": "fire", "text": []}]}], "sources": {"salt": "x"}}
	dir = _fresh("guide_twice")
	_write(dir + "a.json", {"chapters": [{"id": "start", "entries": [{"id": "fire", "text": []}]},
		{"id": "new_chapter", "entries": []}], "sources": {"salt": "y"}})
	DataParts.merge_guide(guide, errors, dir)
	t.check(_has(errors, "guide entry 'fire' is defined twice"), "a guide page defined twice is an error")
	t.check(_has(errors, "new chapter new_chapter needs a title"), "a new chapter with no title is an error")
	t.check(_has(errors, "sources 'salt' is defined twice"), "a source defined twice is an error")
	errors.clear()
	dir = _fresh("guide_bad")
	_write(dir + "a.json", {"pages": []})
	var f := FileAccess.open(dir + "b.json", FileAccess.WRITE)
	f.store_string("{\"chapters\": [")
	f.close()
	DataParts.merge_guide(guide, errors, dir)
	t.check(_has(errors, "unknown key 'pages'") and errors.size() == 2,
		"an unknown key and a part that doesn't parse are errors %s" % str(errors))


## The game's own data: the folders' parts are in, and nothing failed.
static func _live(t) -> void:
	var errors: Array[String] = []
	var items := DataParts.read("res://data/items.json", errors)
	DataParts.merge_items(items, errors)
	var guide := DataParts.read("res://data/guide.json", errors)
	DataParts.merge_guide(guide, errors)
	t.check(errors.is_empty(), "data/items/ and data/guide/ merge with no errors %s" % str(errors))
	t.check((items["items"] as Dictionary).keys() == GameData.items().keys(), "GameData's items are items.json plus data/items/")
	t.check(guide["chapters"].size() == GameData.guide_chapters().size(), "GameData's guide chapters are guide.json plus data/guide/")
	t.check(not GameData.errors().any(func(e: String) -> bool: return e.contains("defined twice")), "no id is defined twice in the game's data")
	t.check(not BlockTextures.errors().any(func(e: String) -> bool: return e.contains("defined twice")), "no texture key is defined twice")


static func _fresh(name: String) -> String:
	var dir := TMP + name + "/"
	_clear(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


static func _clear(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_clear(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


static func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t", false, true))
	f.close()


## Same data, whatever order a table's keys came in (lists keep their order).
static func _same(a: Dictionary, b: Dictionary) -> bool:
	return JSON.stringify(a, "", true, true) == JSON.stringify(b, "", true, true)


static func _has(errors: Array[String], text: String) -> bool:
	for e in errors:
		if e.contains(text):
			return true
	return false
