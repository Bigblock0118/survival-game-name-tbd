class_name Mods
extends RefCounted
## Data-only mods from a folder (decided by Block, 2026-12-24;
## docs/design/mods.md). No scripts: only these files of a mod are read.
##
## Each mod is a folder in the mods folder (`root()`: user://mods, beside the
## saves), named for the mod:
## - mod.json (optional): {"name": "Shown name", "version": "1.0", "about": "..."}.
## - items.json: {"items": {id: {...}}}, like a data/items/ part.
## - recipes.json: {"recipes": {id: {...}}}, like data/recipes.json's table.
## - guide.json: "chapters", "sources" and "search_words", like a data/guide/
##   part (a page can join a chapter the game has, or start a new one).
## - textures.json: {"items": {id: "icons/name"}}: an icon for one of the
##   mod's own items, a PNG in the mod's folder (the path without ".png").
## Mods load in folder-name order after the game's own data and its parts,
## through the same merges (`DataParts`), so an id the game or an earlier mod
## already has is refused, never replaced. A mod with any error is left out
## whole, with the reason (`skipped`, shown on the start screen and in play):
## a file that doesn't parse, an id defined twice, an icon that won't load, or
## items and recipes that fail the game's own checks (`GameData.reload_data`).
## The mods loaded count in the co-op data fingerprint (`fingerprint`,
## `CoopBuild.data_print`), so both players need the same ones.
## Main thread only.

const ROOT := "user://mods"
## Tests point the mods folder somewhere else (`use_root`).
const ROOT_META := "mods_root"
## {"loaded": [folder names], "skipped": {folder: [reasons]}}, set by GameData.
const STATE_META := "mods_state"
const KINDS := ["items", "recipes", "guide", "textures"]
## Reasons kept for a mod left out.
const MAX_REASONS := 4


static func root() -> String:
	return str(Engine.get_meta(ROOT_META)) if Engine.has_meta(ROOT_META) else ROOT


## Tests: read mods from `dir` instead ("" goes back to the real folder).
static func use_root(dir: String) -> void:
	if dir == "":
		if Engine.has_meta(ROOT_META):
			Engine.remove_meta(ROOT_META)
	else:
		Engine.set_meta(ROOT_META, dir.trim_suffix("/"))


## The mod folders there, by name (a name starting with "." or "_" is skipped,
## so a mod can be turned off by renaming its folder).
static func found() -> Array[String]:
	var out: Array[String] = []
	var r := root()
	if not DirAccess.dir_exists_absolute(r):
		return out
	for d in DirAccess.get_directories_at(r):
		if not d.begins_with(".") and not d.begins_with("_"):
			out.append(d)
	out.sort()
	return out


## A mod's file of one kind ("items", "recipes", "guide", "textures"), or "".
static func file_of(mod: String, kind: String) -> String:
	var p := root().path_join(mod).path_join(kind + ".json")
	return p if FileAccess.file_exists(p) else ""


static func files_of(mods: Array[String], kind: String) -> Array[String]:
	var out: Array[String] = []
	for m in mods:
		var p := file_of(m, kind)
		if p != "":
			out.append(p)
	return out


## The name a mod shows: mod.json's "name", or its folder's.
static func title(mod: String) -> String:
	var p := root().path_join(mod).path_join("mod.json")
	if FileAccess.file_exists(p):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) == OK and typeof(json.data) == TYPE_DICTIONARY \
				and String((json.data as Dictionary).get("name", "")) != "":
			return String(json.data["name"])
	return mod


## GameData: merge each mod in `mods` into the parsed items, recipes and guide.
## A mod whose merge has any error is left out whole: `skipped[mod]` gets the
## reasons and nothing of it goes in. Returns the mods merged.
static func merge_data(it: Dictionary, rc: Dictionary, gd: Dictionary, mods: Array[String], skipped: Dictionary) -> Array[String]:
	var used: Array[String] = []
	var origin := {}   # "items:id" / "recipes:id" -> the mod file that added it
	for m in mods:
		var e: Array[String] = []
		var one: Array[String] = [m]
		var it2 := _copy_tables(it, ["items"])
		var rc2 := _copy_tables(rc, ["recipes"])
		var gd2 := _copy_guide(gd)
		var own := {}
		var items_file := file_of(m, "items")
		if items_file != "":
			var ignore: Array[String] = []   # the merge below reports these
			var got = DataParts.read(items_file, ignore).get("items", {})
			if typeof(got) == TYPE_DICTIONARY:
				own = got
		DataParts.merge_items(it2, e, "", files_of(one, "items"))
		DataParts.merge_recipes(rc2, e, "", files_of(one, "recipes"))
		DataParts.merge_guide(gd2, e, "", files_of(one, "guide"))
		_check_icons(m, own, e)
		if not e.is_empty():
			skipped[m] = _name_earlier(e, origin).slice(0, MAX_REASONS)
			continue
		for kind in ["items", "recipes"]:
			var p := file_of(m, kind)
			if p == "":
				continue
			var ignore: Array[String] = []
			var got = DataParts.read(p, ignore).get(kind, {})
			if typeof(got) == TYPE_DICTIONARY:
				for id in (got as Dictionary):
					origin["%s:%s" % [kind, id]] = DataParts.label_of(p)
		it["items"] = it2["items"]
		rc["recipes"] = rc2["recipes"]
		for k in ["chapters", "sources", "search_words"]:
			gd[k] = gd2[k]
		used.append(m)
	return used


## An id an earlier mod added is reported by the merge as the game's own
## (the earlier mod is merged in by then): name that mod's file instead.
static func _name_earlier(errors: Array[String], origin: Dictionary) -> Array[String]:
	var re := RegEx.create_from_string("(items|recipes) '([^']+)' is defined twice \\(also in [^)]+\\)")
	var out: Array[String] = []
	for e in errors:
		var m := re.search(e)
		var key := "" if m == null else "%s:%s" % [m.get_string(1), m.get_string(2)]
		if key != "" and origin.has(key):
			e = e.replace(m.get_string(0), "%s '%s' is defined twice (also in %s)" % [m.get_string(1), m.get_string(2), origin[key]])
		out.append(e)
	return out


## A mod's textures.json: icons only, each for one of the mod's own items, and
## each picture loads.
static func _check_icons(mod: String, own: Dictionary, errors: Array[String]) -> void:
	var p := file_of(mod, "textures")
	if p == "":
		return
	var part := DataParts.read(p, errors)
	var label := DataParts.label_of(p)
	for key in part:
		var k := String(key)
		if k.begins_with("_"):
			continue
		if k != "items" or typeof(part[k]) != TYPE_DICTIONARY:
			errors.append("%s: a mod's textures hold item icons only (\"items\": {id: picture})" % label)
			continue
		for iid in (part[k] as Dictionary):
			if String(iid).begins_with("_"):
				continue
			if not own.has(iid):
				errors.append("%s: an icon for '%s', which isn't one of this mod's items" % [label, iid])
				continue
			var png := icon_path(mod, String(part[k][iid]))
			if not FileAccess.file_exists(png):
				errors.append("%s: missing picture %s" % [label, png.trim_prefix("user://")])
			elif Image.load_from_file(png) == null:
				errors.append("%s: %s isn't a picture that loads" % [label, png.trim_prefix("user://")])


## Where a mod's icon picture is: `name` is a path in the mod's folder without
## ".png".
static func icon_path(mod: String, name: String) -> String:
	return root().path_join(mod).path_join(name + ".png")


## BlockTextures: the loaded mods' icons into the parsed textures table, each
## as the picture's full path.
static func merge_textures(data: Dictionary, errors: Array[String]) -> void:
	if not data.has("items") or typeof(data["items"]) != TYPE_DICTIONARY:
		data["items"] = {}
	var into: Dictionary = data["items"]
	for m in loaded():
		var p := file_of(m, "textures")
		if p == "":
			continue
		var icons = DataParts.read(p, errors).get("items", {})
		if typeof(icons) != TYPE_DICTIONARY:
			continue
		for iid in (icons as Dictionary):
			if String(iid).begins_with("_"):
				continue
			if into.has(iid):
				errors.append("%s: items '%s' is defined twice" % [DataParts.label_of(p), iid])
				continue
			into[iid] = icon_path(m, String(icons[iid])).trim_suffix(".png")


## GameData: the mods it loaded and the ones it left out.
static func note(used: Array[String], skipped: Dictionary) -> void:
	Engine.set_meta(STATE_META, {"loaded": used.duplicate(), "skipped": skipped.duplicate(true)})


static func _state() -> Dictionary:
	GameData.ensure_loaded()
	return Engine.get_meta(STATE_META) if Engine.has_meta(STATE_META) else {}


## The mods loaded, by folder name.
static func loaded() -> Array[String]:
	var out: Array[String] = []
	for m in (_state().get("loaded", []) as Array):
		out.append(String(m))
	return out


## The mods left out: {folder: [reasons]}.
static func skipped() -> Dictionary:
	return _state().get("skipped", {})


## One line per mod left out, for the player.
static func problems() -> Array[String]:
	var out: Array[String] = []
	var sk := skipped()
	var names: Array = sk.keys()
	names.sort()
	for m in names:
		out.append("Mod %s left out: %s" % [title(m), "; ".join(PackedStringArray(sk[m]))])
	return out


## The start screen's lines: "" with no mods, else "Mods: A, B" and a line
## for each mod left out, with why.
static func status_line() -> String:
	var names: Array[String] = []
	for m in loaded():
		names.append(title(m))
	var lines: Array[String] = []
	if not names.is_empty():
		lines.append("Mods: " + ", ".join(PackedStringArray(names)))
	lines.append_array(problems())
	return "\n".join(PackedStringArray(lines))


## The mods a save notes it was made with (Block, question 82603): the
## folder names loaded, as a plain list.
static func for_save() -> Array:
	var out := []
	out.append_array(loaded())
	return out


## What to tell the player when a save made with `saved` mods is loaded with
## these ("" when they are the same): which are missing and which are new.
## The world still opens; things from a missing mod stay under their ids,
## shown by id, until they are used up or thrown away (question 82603 (a)).
static func save_note(saved) -> String:
	var was := PackedStringArray()
	if typeof(saved) == TYPE_ARRAY:
		for m in (saved as Array):
			was.append(str(m))
	var now := PackedStringArray(loaded())
	var missing := PackedStringArray()
	for m in was:
		if not now.has(m):
			missing.append(m)
	var added := PackedStringArray()
	for m in now:
		if not was.has(m):
			added.append(m)
	if missing.is_empty() and added.is_empty():
		return ""
	var parts: Array[String] = []
	if not missing.is_empty():
		parts.append("it was made with %s, which %s not loaded now: things from %s may be missing or show only by their ids" % [
			", ".join(missing), "is" if missing.size() == 1 else "are", "it" if missing.size() == 1 else "them"])
	if not added.is_empty():
		parts.append("%s %s loaded now but wasn't when it was saved" % [", ".join(added), "is" if added.size() == 1 else "are"])
	return "This world's mods have changed: " + "; ".join(PackedStringArray(parts)) + "."


## The loaded mods' fingerprint for co-op: their folder names and every file
## in them, in name order ("" with none loaded). Line ends in .json files are
## dropped, as `CoopBuild` does for the game's own data.
static func fingerprint() -> String:
	var used := loaded()
	if used.is_empty():
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for m in used:
		ctx.update(("mod:" + m).to_utf8_buffer())
		for f in _all_files(root().path_join(m), ""):
			ctx.update(f.to_utf8_buffer())
			var path := root().path_join(m).path_join(f)
			if f.get_extension() == "json":
				ctx.update(CoopBuild.text_bytes(FileAccess.get_file_as_string(path)))
			else:
				ctx.update(FileAccess.get_file_as_bytes(path))
	return ctx.finish().hex_encode().left(8)


## Every file under `dir` as a path relative to it, sorted.
static func _all_files(dir: String, rel: String) -> Array[String]:
	var out: Array[String] = []
	var here := dir.path_join(rel) if rel != "" else dir
	for f in DirAccess.get_files_at(here):
		out.append(rel.path_join(f) if rel != "" else f)
	for d in DirAccess.get_directories_at(here):
		out.append_array(_all_files(dir, rel.path_join(d) if rel != "" else d))
	out.sort()
	return out


static func _copy_tables(base: Dictionary, tables: Array) -> Dictionary:
	var c := base.duplicate()
	for t in tables:
		if typeof(c.get(t)) == TYPE_DICTIONARY:
			c[t] = (c[t] as Dictionary).duplicate()
	return c


## A copy of the guide that a merge can add pages to without touching the
## original: the chapter list, each chapter and its pages list are copied.
static func _copy_guide(gd: Dictionary) -> Dictionary:
	var c := _copy_tables(gd, ["sources", "search_words"])
	var chapters := []
	for ch in (gd.get("chapters", []) as Array):
		if typeof(ch) == TYPE_DICTIONARY:
			var cc: Dictionary = (ch as Dictionary).duplicate()
			if typeof(cc.get("entries")) == TYPE_ARRAY:
				cc["entries"] = (cc["entries"] as Array).duplicate()
			chapters.append(cc)
		else:
			chapters.append(ch)
	c["chapters"] = chapters
	return c
