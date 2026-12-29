---
name: run-tests
description: Run this game's smoke test, boot test, walk test, GDScript lint and data checks locally, on a PC or in a fresh cloud container with no Godot installed. Use before pushing game code, before marking a pull request ready, or when a CI check fails.
---

# Run the tests

The gate is "The smoke test is the gate" in `CLAUDE.md`; `.claude/rules/ci.md` has the CI detail.

## Tools

Godot 4.8 stable and gdlint 4.8 are needed.
A cloud container may have neither; this is what CI installs.

```
command -v godot || {
  curl -fsSL -o /tmp/godot.zip https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
  unzip -q -o /tmp/godot.zip -d /tmp/godot
  ln -sf /tmp/godot/Godot_v4.8-stable_linux.x86_64 /usr/local/bin/godot
}
command -v gdlint || pip install gdtoolkit==4.8.0
```

## Before any run

```
godot --headless --path . --import
```

Run it once in a fresh copy (about a minute and a half), and again after adding a `class_name` or merging main: without it a new class is "not declared".
It writes `.uid` files for scripts that have none yet.
Stage only the files you mean to commit, not `git add -A`.

## Quick checks (seconds)

```
python3 .github/scripts/data_keys.py
python3 .github/scripts/doc_links.py
python3 tools/lint/gdlint_changed.py
python3 tools/lint/untyped_new_lines.py   # notes on untyped declarations you added; never fails
python3 tools/lint/known_traps.py --strict   # the traps in CLAUDE.md "Engine and code"; fails
python3 tools/progression/progression_check.py --against origin/main   # a new item nothing gives or uses; fails
```

## The smoke test

While you work, the fast tier (the steps in `tests/fast_steps.txt`, no world, under a minute; the push hook and draft pull requests run it):

```
godot --headless --path . -s res://tests/smoke_test.gd -- --fast
```

It never replaces the shards below.

One system while you work, by step name (the rows of `_steps()` in `tests/smoke_test.gd`):

```
godot --headless --path . -s res://tests/smoke_test.gd -- --only=NAME,NAME
```

A new step must pass alone this way before it is pushed.

Before a pull request is marked ready, the four shards CI runs:

```
for i in 1 2 3 4; do godot --headless --path . -s res://tests/smoke_test.gd -- --shard=$i/4 > /tmp/shard$i.log 2>&1; echo "shard $i: exit $?"; done
grep -h "failed" /tmp/shard*.log | tail -4
```

Each must exit 0 and end with "0 failed".
Judge by the shards, not by one run of the whole suite in one process: steps from different shards can disturb each other there.
On a small machine, shard 2 is by far the longest; run the shards one after another, since timing checks fail when they share the processor.
A timing check that fails on a slow machine is compared with `origin/main` on the same machine before the branch is blamed.

## Boot and walk

CI runs the boot test on every ready pull request (about 5 minutes); run it here after a UI or input change:

```
godot --headless --path . -s res://tests/boot_test.gd    # prints "BOOT TEST DONE"
```

After a change to work that can land in one frame while playing (new land, columns, regions):

```
godot --headless --path . -s res://tests/walk_test.gd    # "WALK TEST: 0 failed"
taskset -c 0,1 godot --headless --path . -s res://tests/walk_test.gd -- --preset=0 --threads=2
```

## Golden files

Rewrite one only when the change is meant, and read the diff afterwards.

```
godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden
godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_target_hints --write-target-hints-golden
```

The first goes with a save version bump (skill `bump-save-version`).

## Re-running

After a failure, run only what failed while fixing it.
Never weaken or delete a check to make it pass.
If no file changed since a run passed, use that result.
