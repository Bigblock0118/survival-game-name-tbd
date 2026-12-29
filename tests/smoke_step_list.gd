extends RefCounted
## Smoke check for how the steps are found and split into shards
## (`tests/step_finder.gd`; asked for by Block, 2026-12-24): the four CI shards
## together run exactly the steps a full run does, each once, every listed
## and every found step among them, and no `tests/smoke_*.gd` file is left
## out. This file is itself a found step: it isn't a row in `_steps()`.

const FINDER := preload("res://tests/step_finder.gd")


static func run(t) -> void:
	var steps: Array = t._steps()
	var n: int = t.SHARD_STARTS.size() + 1
	var listed := {}
	var twice: Array[String] = []
	for s in steps:
		if listed.has(s[0]):
			twice.append(str(s[0]))
		listed[s[0]] = true
	t.check(twice.is_empty(), "no step name listed twice in _steps() (%s)" % ", ".join(twice))
	var missing_starts: Array[String] = []
	for name in t.SHARD_STARTS:
		if not listed.has(name):
			missing_starts.append(str(name))
	t.check(missing_starts.is_empty(), "every SHARD_STARTS name is a row in _steps() (%s)" % ", ".join(missing_starts))

	var found: Array = FINDER.found(t)
	var found_names: Array[String] = []
	var both: Array[String] = []
	for f in found:
		found_names.append(str(f[0]))
		if listed.has(f[0]):
			both.append(str(f[0]))
	t.check(both.is_empty(), "no found step is also a listed step (%s)" % ", ".join(both))
	t.check(found_names.has("smoke_step_list"), "smoke_step_list is found as a step of its own (found: %s)" % ", ".join(found_names))

	# The shards in turn give the full run, in the same order, each step once.
	var full := _names(FINDER.plan(t, 0))
	var joined: Array[String] = []
	for s in range(1, n + 1):
		var part := _names(FINDER.plan(t, s))
		for name in found_names:
			if part.has(name):
				t.check(FINDER.shard_of(name, n) == s, "found step %s runs in shard %d, the one its name gives" % [name, s])
		joined.append_array(part)
	t.check(joined == full, "the %d shards together run the full run's %d steps in order (%d)" % [n, full.size(), joined.size()])
	var seen := {}
	var dup: Array[String] = []
	for name in full:
		if seen.has(name):
			dup.append(name)
		seen[name] = true
	t.check(dup.is_empty(), "a full run takes no step twice (%s)" % ", ".join(dup))
	var left_out: Array[String] = []
	for name in listed:
		if not seen.has(name):
			left_out.append(str(name))
	for name in found_names:
		if not seen.has(name):
			left_out.append(name)
	t.check(left_out.is_empty(), "every listed and found step runs (%s)" % ", ".join(left_out))
	t.check(full.size() == listed.size() + found_names.size(),
		"a full run is the listed steps and the found ones: %d = %d + %d" % [full.size(), listed.size(), found_names.size()])

	var strays: Array[String] = FINDER.strays()
	t.check(strays.is_empty(), "every tests/smoke_*.gd file not named in smoke_test.gd has static func run(t) or no run at all (%s)" % ", ".join(strays))

	# The fast tier's list (`-- --fast`): a renamed or removed step would drop
	# out of it without a word, and a step that needs a fixture world can't run
	# there.
	var quick: Array[String] = FINDER.fast_names()
	var unknown: Array[String] = []
	var fresh: Array[String] = []
	var repeated: Array[String] = []
	var named := {}
	for name in quick:
		if not seen.has(name):
			unknown.append(name)
		if t.FRESH_STEPS.has(name):
			fresh.append(name)
		if named.has(name):
			repeated.append(name)
		named[name] = true
	t.check(not quick.is_empty() and unknown.is_empty(), "every name in tests/fast_steps.txt is a step (%s)" % ", ".join(unknown))
	t.check(fresh.is_empty() and repeated.is_empty(), "no fixture step or repeated name in tests/fast_steps.txt (%s)" % ", ".join(fresh + repeated))

	# The hash is fixed: changing it would move every found step to another shard.
	t.check(FINDER.shard_of("smoke_step_list", 4) == 2 and FINDER.shard_of("smoke_b", 4) == 3
			and FINDER.shard_of("smoke_c", 4) == 4 and FINDER.shard_of("smoke_d", 4) == 1,
		"a found step's shard comes from a fixed hash of its name")


static func _names(plan: Array) -> Array[String]:
	var out: Array[String] = []
	for s in plan:
		out.append(str(s[0]))
	return out
