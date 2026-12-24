extends RefCounted
## Smoke check for the open question files (`docs/questions/q<NNN>-<topic>.md`):
## no question number is used twice. Each feature takes its own block of
## numbers and a question is never renumbered (`ROADMAP.md`, "Open questions"),
## so two branches that took the same block leave a number that means two
## things for good; this stops a new one at the pull request (asked for by
## Block, 2026-12-21, after the bug check found seven). Since 2026-12-24 a new
## question takes its number from its pull request (pull request 812's are
## 81201 to 81299), so two branches can't pick the same one; numbers run to
## six digits. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.

const DIR := "res://docs/questions"
## Numbers already used twice on main when the check was added. They stay as
## they are (never renumber): cite one with its file. Don't add to this list.
const KNOWN_TWICE := {
	580: ["q580-blocky-art.md", "q580-building-joins.md"],
	910: ["q910-spear-thrust.md", "q910-spring-growth.md"],
	1040: ["q1040-honeycomb.md", "q1040-knapping-stones.md"],
	1041: ["q1040-honeycomb.md", "q1040-knapping-stones.md"],
	1042: ["q1040-honeycomb.md", "q1040-knapping-stones.md"],
	1043: ["q1040-honeycomb.md", "q1040-knapping-stones.md"],
	1044: ["q1040-honeycomb.md", "q1040-knapping-stones.md"],
}


static func run(t) -> void:
	print("-- question numbers: none used twice")
	var files := question_files()
	t.check(files.size() >= 100, "the question files are found (%d)" % files.size())
	var used := {}
	for f in files:
		for n in numbers_in(FileAccess.get_file_as_string(DIR + "/" + f)):
			if not used.has(n):
				used[n] = []
			(used[n] as Array).append(f)
	t.check(used.size() >= 400, "questions are read from the files (%d numbers)" % used.size())
	var twice := duplicates(used)
	var new_twice := {}
	for n in twice:
		var files_of: Array = twice[n]
		if not KNOWN_TWICE.has(n) or files_of != KNOWN_TWICE[n]:
			new_twice[n] = files_of
	t.check(new_twice.is_empty(),
		"no question number is used twice; number the new ones from their pull request's number (pull request 812: 81201, 81202...) %s" % str(new_twice))
	# The reader itself: both ways a question is written, and what isn't one.
	var sample := "# Questions 580 to 582\n\n580. **Doors** (answered): text 12. not one\n     Options: (a) 3. no\n- **581. Roofs?** Open.\n  1. a step in a list\n\n582. Third\n582. Again\n"
	var got := numbers_in(sample)
	t.check(got == [580, 581, 582, 582], "question numbers are read at the very start of a line, plain or in a bold bullet %s" % str(got))
	var by_pr := numbers_in("# Pull request 812\n\n81201. **A** Open.\n- **81202. B?** Open.\n100301. Past pull request 1000\n1234567. too long to be one\n")
	t.check(by_pr == [81201, 81202, 100301], "numbers taken from a pull request's number (five or six digits) are read too %s" % str(by_pr))
	t.check(duplicates({7: ["a.md"], 8: ["b.md", "a.md"], 9: ["c.md", "c.md"]}) == {8: ["a.md", "b.md"], 9: ["c.md", "c.md"]},
		"a number in two files, or twice in one, counts as used twice")


static func question_files() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("q") and f.ends_with(".md"):
			out.append(f)
	out.sort()
	return out


## The question numbers a file's text opens a line with: "580. ..." or
## "- **580. ...", with no indent (an indented "1." is a list inside a question).
static func numbers_in(text: String) -> Array:
	var re := RegEx.new()
	re.compile("^(?:[-*] +)?(?:\\*\\*)?(\\d{1,6})\\. +\\S")
	var out: Array = []
	for line in text.split("\n"):
		var m := re.search(line)
		if m != null:
			out.append(int(m.get_string(1)))
	return out


## {number: [files, sorted]} for every number used more than once.
static func duplicates(used: Dictionary) -> Dictionary:
	var out := {}
	for n in used:
		var fs: Array = (used[n] as Array).duplicate()
		if fs.size() > 1:
			fs.sort()
			out[n] = fs
	return out
