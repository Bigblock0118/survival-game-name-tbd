extends RefCounted
## Which smoke test steps run, and in which CI shard.
## The steps are the rows of `_steps()` in `tests/smoke_test.gd`, split into
## shards at `SHARD_STARTS`, and also every `tests/smoke_*.gd` file the smoke
## test's source doesn't name that has a `static func run(t)`: such a file is a
## step of its own, named after the file, so adding a check is adding a file
## and no branch has to edit the shared list (asked for by Block, 2026-12-24,
## to stop the open pull requests that each add a row conflicting there).
## A found step runs at the end of the shard `shard_of(name, n)` gives, in name
## order. Once a found file is named in the list it is no longer found, so it
## never runs twice. Checked by `tests/smoke_step_list.gd`.

const DIR := "res://tests"
const SOURCE := "res://tests/smoke_test.gd"
## The steps of the fast tier (`-- --fast`; Block, 2026-12-28): a step name a
## line, "#" starts a comment. They run with no world, so a step goes in only if
## it passes that way and takes a few seconds at most; a new step counts as slow.
const FAST_LIST := "res://tests/fast_steps.txt"


## The names in FAST_LIST.
static func fast_names() -> Array[String]:
	var out: Array[String] = []
	for line in FileAccess.get_file_as_string(FAST_LIST).split("\n"):
		var name := line.get_slice("#", 0).strip_edges()
		if name != "":
			out.append(name)
	return out


## The shard (1 to n) a found step runs in: a fixed hash of its name, so a
## step keeps its shard however many other files are added.
static func shard_of(name: String, n: int) -> int:
	var h := 0
	for i in name.length():
		h = (h * 31 + name.unicode_at(i)) % 1000003
	return h % n + 1


## res:// paths of the test files that the smoke test's source names outside
## comments (its rows, its preloads and its own helpers).
static func named_paths() -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("res://tests/(\\w+)\\.gd")
	for line in FileAccess.get_file_as_string(SOURCE).split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		for m in re.search_all(line):
			out["%s/%s.gd" % [DIR, m.get_string(1)]] = true
	return out


## The `tests/smoke_*.gd` files the smoke test's source doesn't name, by name
## (sorted): {name: source text}.
static func unnamed_files() -> Dictionary:
	var named := named_paths()
	var names: Array[String] = []
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("smoke_") and f.ends_with(".gd") and not named.has("%s/%s" % [DIR, f]):
			names.append(f.get_basename())
	names.sort()
	var out := {}
	for n in names:
		out[n] = FileAccess.get_file_as_string("%s/%s.gd" % [DIR, n])
	return out


## True when a test file's source has `static func run(t)` (one argument).
static func has_run_t(src: String) -> bool:
	var re := RegEx.create_from_string("(?m)^static func run\\(\\s*\\w+\\s*(:\\s*[\\w.]+\\s*)?\\)")
	return re.search(src) != null


## True when a test file's source has any `func run(`.
static func has_any_run(src: String) -> bool:
	var re := RegEx.create_from_string("(?m)^(static\\s+)?func run\\(")
	return re.search(src) != null


## The found steps, sorted by name: [name, callable] like `_steps()` rows.
## The file is loaded only when its step runs, so a parse error in it fails
## that step and no other.
static func found(t) -> Array:
	var out := []
	var files := unnamed_files()
	for n in files:
		if not has_run_t(files[n]):
			continue
		var path := "%s/%s.gd" % [DIR, n]
		out.append([n, func() -> void: load(path).run(t)])
	return out


## Unnamed `smoke_*.gd` files with a `run` that takes something other than
## just `t` (a forgotten row, or a found step written like a listed one):
## they would never run, so the step list check fails on them.
static func strays() -> Array[String]:
	var out: Array[String] = []
	var files := unnamed_files()
	for n in files:
		if has_any_run(files[n]) and not has_run_t(files[n]):
			out.append(str(n))
	return out


## Where each shard begins in `_steps()`, plus its end: n + 1 indices. A start
## name missing from the list gives an empty shard (the step list check
## fails on it).
static func starts(steps: Array, shard_starts: Array) -> Array[int]:
	var out: Array[int] = [0]
	for name in shard_starts:
		var at := out[out.size() - 1]
		for i in steps.size():
			if steps[i][0] == name:
				at = i
				break
		out.append(at)
	out.append(steps.size())
	return out


## The steps a run takes, in order: shard `shard` (1 to n) is its slice of
## `_steps()` and then the found steps that shard_of puts in it; shard 0 (a
## full run) is every shard in turn.
static func plan(t, shard: int) -> Array:
	var steps: Array = t._steps()
	var n: int = t.SHARD_STARTS.size() + 1
	var at := starts(steps, t.SHARD_STARTS)
	var extra := found(t)
	var out := []
	for s in range(1, n + 1):
		if shard != 0 and s != shard:
			continue
		out.append_array(steps.slice(at[s - 1], at[s]))
		for f in extra:
			if shard_of(str(f[0]), n) == s:
				out.append(f)
	return out
