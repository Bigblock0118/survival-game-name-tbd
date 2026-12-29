class_name CoopBuild
extends RefCounted
## Which build of the game a co-op player runs (Block, question 3025,
## 2026-12-23): shown in the Copy invite, and checked by the host before it
## sends its world, so two copies that would not play together are refused
## with a message naming both builds instead of joining and going wrong.
##
## Two parts:
## - the commit the copy was made from (`GameUpdate.local_commit`: a clone's
##   HEAD, a downloaded zip's or the Windows export's `build_commit.txt`), shown
##   only, since a developer's branch is often a different commit that plays
##   together fine (question 3025 asks that exact commits aren't required
##   without agreement);
## - the game data's fingerprint (`data_print`): every `data/*.json` file and
##   every file in the per-feature folders `data/items/`, `data/recipes/`,
##   `data/hand_moves/`, `data/guide/` and `data/textures/` (`DataParts`) hashed in name order. Two copies with the same protocol and save version
##   but different items, recipes or blocks (a branch that adds an item) joined
##   before this and then disagreed about what things are. A different
##   fingerprint is refused.
## Only the data must match, the commit is shown (Block, question 3480).

const DATA_DIR := "res://data"
## The per-feature folders under the data folder that the game merges into the
## big files (`DataParts`): they count in the fingerprint like the big files.
const PART_DIRS: Array[String] = ["items", "recipes", "hand_moves", "guide", "textures"]
const META := "coop_build_data_print"


## This copy's build: {"commit": "abc1234" or "", "data": 8 hex characters,
## "mods": [mod folder names loaded]}.
static func info() -> Dictionary:
	return {"commit": GameUpdate.local_commit().left(7), "data": data_print(), "mods": Mods.loaded()}


## The build as shown to players: "abc1234, game data 1a2b3c4d", or
## "unknown commit, game data 1a2b3c4d".
static func label(b: Dictionary = {}) -> String:
	if b.is_empty():
		b = info()
	var c := str(b.get("commit", ""))
	return "%s, game data %s" % [c if c != "" else "unknown commit", str(b.get("data", "?"))]


## The fingerprint of this copy's game data, worked out once a run (about
## 1.5 MB of text, a few milliseconds). Line ends are dropped before hashing,
## so a Windows checkout made with CRLF gives the same answer. With mods
## loaded (`Mods.fingerprint`; Block, 2026-12-24), theirs is joined in, so
## both players need the same mods; with none it is the game's alone.
static func data_print() -> String:
	if Engine.has_meta(META):
		return str(Engine.get_meta(META))
	var p := data_print_of(DATA_DIR)
	var mp := Mods.fingerprint()
	if mp != "":
		p = (p + ":" + mp).md5_text().left(8)
	Engine.set_meta(META, p)
	return p


## The fingerprint of the `.json` files in `dir` and in its `items/`, `recipes/`,
## `hand_moves/`, `guide/` and `textures/` folders, by name (a part file's name starts with its folder).
static func data_print_of(dir: String) -> String:
	var names: Array[String] = _json_names(dir, "")
	for sub in PART_DIRS:
		names.append_array(_json_names(dir + "/" + sub, sub + "/"))
	names.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for f in names:
		ctx.update(f.to_utf8_buffer())
		ctx.update(text_bytes(FileAccess.get_file_as_string(dir + "/" + f)))
	return ctx.finish().hex_encode().left(8)


## The `.json` files in `dir` (none when it isn't there), each named `prefix`
## plus its file name.
static func _json_names(dir: String, prefix: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(prefix + f)
	return out


## A file's text as hashed: without carriage returns.
static func text_bytes(text: String) -> PackedByteArray:
	return text.replace("\r", "").to_utf8_buffer()


## Host: why a player saying hello can't join, or "" when they can. Checked
## before the host sends its world (`NetSession._c_hello`). `build` is the
## joiner's `info()`; `host` is the host's (left out: this copy's).
static func refusal(protocol: int, save_version: int, build: Dictionary, host: Dictionary = {}) -> String:
	if host.is_empty():
		host = info()
	if protocol != NetSession.PROTOCOL or save_version != SaveSystem.VERSION:
		return "The host runs a different version of the game (save version %d, yours %d; host build %s): both need the same build to play together. Press Update on the start screen, or get the host's copy of the game." % [
			SaveSystem.VERSION, save_version, label(host)]
	if str(build.get("data", "")) != str(host.get("data", "")):
		var why := "The host's game data is different from yours (host build %s, yours %s): both need the same build to play together. Press Update on the start screen, or get the host's copy of the game." % [
			label(host), label(build)]
		var theirs := _mods_of(build)
		var ours := _mods_of(host)
		if theirs != ours:
			why += " Mods: the host has %s, you have %s; both need the same mods." % [_mods_text(ours), _mods_text(theirs)]
		return why
	return ""


## A build's mod names (a copy from before mods sends none).
static func _mods_of(b: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var l = b.get("mods", [])
	if typeof(l) == TYPE_ARRAY:
		for m in (l as Array):
			out.append(str(m))
	return out


static func _mods_text(mods: PackedStringArray) -> String:
	return "none" if mods.is_empty() else ", ".join(mods)


## Work the fingerprint out again next time (after the mods change).
static func forget() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)
