class_name BuildInfo
extends RefCounted
## Which build the game was run from, for the F10 report (Block, question
## 1921: none of the reports named the commit they were built from, so two
## runs couldn't be matched to the code they measured).
##
## Read from the git clone the game runs from (`.git` beside project.godot),
## without running git: HEAD names a branch or a commit, and a branch's commit
## is in its ref file or in packed-refs. When there is no clone (an exported
## build or zip download), `line()` falls back to the commit stamped into
## `scripts/update/build_commit.txt` (Block, question 2092).


const COMMIT_FILE := "res://scripts/update/build_commit.txt"


## "abc1234def (branch name)", "abc1234def (detached)", or "" with no clone.
static func commit() -> String:
	var git := _git_dir(ProjectSettings.globalize_path("res://").trim_suffix("/"))
	if git == "":
		return ""
	var head := _read(git + "/HEAD").strip_edges()
	if head == "":
		return ""
	if not head.begins_with("ref:"):
		return "%s (detached)" % head.left(10)
	var ref := head.trim_prefix("ref:").strip_edges()
	var sha := _ref_sha(git, ref)
	var branch := ref.trim_prefix("refs/heads/")
	return "%s (%s)" % [sha.left(10), branch] if sha != "" else "unknown commit (%s)" % branch


## Short commit stamped into `build_commit.txt` by the export workflow or
## `git archive` (`export-subst`), or "" if missing or unexpanded (`$Format:%H$`).
static func stamped_commit(path: String = COMMIT_FILE) -> String:
	var t := _read(path).strip_edges()
	if t.length() >= 7 and t.length() <= 40 and t.is_valid_hex_number():
		return t.left(10)
	return ""


## The report's line about the build.
static func line() -> String:
	return line_for(commit(), stamped_commit())


static func line_for(clone_commit: String, stamped: String) -> String:
	if clone_commit != "":
		return "Build: commit %s" % clone_commit
	if stamped != "":
		return "Build: commit %s (exported)" % stamped
	return "Build: not run from a git clone (an exported build), so no commit is known"


## The clone's git folder: `.git` itself, or the folder a `.git` file points
## to (a worktree or submodule). "" with neither.
static func _git_dir(project: String) -> String:
	if project == "":
		return ""
	var dot := project + "/.git"
	if DirAccess.dir_exists_absolute(dot):
		return dot
	if FileAccess.file_exists(dot):
		var t := _read(dot).strip_edges()
		if t.begins_with("gitdir:"):
			var p := t.trim_prefix("gitdir:").strip_edges()
			if p.is_relative_path():
				p = project + "/" + p
			return p if DirAccess.dir_exists_absolute(p) else ""
	return ""


## A ref's commit: its own file, then packed-refs, then a worktree's common
## folder (`commondir`).
static func _ref_sha(git: String, ref: String) -> String:
	var dirs: Array[String] = [git]
	var common := _read(git + "/commondir").strip_edges()
	if common != "":
		dirs.append(common if not common.is_relative_path() else git + "/" + common)
	for d in dirs:
		var own := _read(d + "/" + ref).strip_edges()
		if own != "":
			return own
		for l in _read(d + "/packed-refs").split("\n"):
			var bits := l.strip_edges().split(" ")
			if bits.size() == 2 and bits[1] == ref:
				return bits[0]
	return ""


static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t
