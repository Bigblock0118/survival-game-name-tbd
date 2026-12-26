extends RefCounted
## Smoke check that world generation still makes what it made when
## `SaveSystem.VERSION` was last set (question 2201, Block, 2026-12-22).
##
## A save keeps generated entities and chunks as changes against what the
## seed makes, so a branch that changes generation without bumping the save
## version makes older saves load wrong ("Leave alone" in CLAUDE.md). The
## shared setup takes a fingerprint of the smoke test's world as generated
## from its seed (the whole first 1024 m), and this compares it with
## tests/golden/generation.txt, which also names the save version it was
## taken at.
##
## The fingerprint is by name, not by number: for each chunk, how many blocks
## of every block state name it holds and where the first and last of each
## sit (and the cells of split blocks by name), and each generated entity's
## id, type, item or species and position to the centimetre. Adding a block state or a data key that generation doesn't use
## leaves it alone; moving ground, water, rock or an entity id changes it.
## Only the first 1024 m is made: changes that show only farther out aren't
## seen.
##
## When it fails because generation changed on purpose: bump
## `SaveSystem.VERSION` (by one; say why in the branch's report), then write the file again
## and commit it with the change:
##   godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden
## Any save version bump needs the file written again too.
## Floating-point maths can differ between platforms' builds of Godot, so the
## comparison fails only on Linux (CI and the cloud sessions); elsewhere a
## difference is printed as a note.
## Kept in its own file so parallel branches don't collide in smoke_test.gd.

const GOLDEN := "res://tests/golden/generation.txt"


static func run(t) -> void:
	print("-- world generation matches tests/golden/generation.txt for this save version")
	# Taken by the shared setup from the world as generated, before the
	# authority, game trails or any step touched it.
	var now: PackedStringArray = t.gen_fingerprint
	var write := OS.get_cmdline_user_args().has("--write-generation-golden")
	if write:
		var f := FileAccess.open(GOLDEN, FileAccess.WRITE)
		f.store_string("\n".join(now) + "\n")
		f.close()
		print("  wrote %s" % GOLDEN)
	var gold := FileAccess.get_file_as_string(GOLDEN).split("\n", false)
	var strict := OS.get_name() == "Linux"
	var gold_version := -1
	var gold_lines := {}
	for l in gold:
		var kv := l.split(" ", false, 1)
		if kv.size() == 2:
			gold_lines[kv[0]] = kv[1]
	if gold_lines.has("save_version"):
		gold_version = int(gold_lines["save_version"])
	t.check(gold_version == SaveSystem.VERSION,
		"tests/golden/generation.txt was written at this save version (%d, the file says %d): after a bump, write it again with --write-generation-golden" % [SaveSystem.VERSION, gold_version])
	var changed := PackedStringArray()
	for l in now:
		var kv := l.split(" ", false, 1)
		if kv[0] != "save_version" and str(gold_lines.get(kv[0], "")) != kv[1]:
			changed.append("%s (was %s, now %s)" % [kv[0], gold_lines.get(kv[0], "missing"), kv[1]])
	var msg := "world generation makes the same start area as when save version %d was set%s" % [gold_version,
		"" if changed.is_empty() else ": changed %s. If that's on purpose, bump SaveSystem.VERSION and write the file again with --write-generation-golden" % ", ".join(changed)]
	if strict:
		t.check(changed.is_empty(), msg)
	elif not changed.is_empty():
		print("  note (not Linux, so not failed): " + msg)
	t.check(int(str(gold_lines.get("chunks", "0"))) > 100 and int(str(gold_lines.get("entities", "0"))) > 1000,
		"the fingerprint covers many chunks and entities (%s chunks, %s entities)" % [gold_lines.get("chunks", "?"), gold_lines.get("entities", "?")])


## Lines of "key value": the save version, how many chunks and generated
## entities, and a hash of each.
static func fingerprint(w: VoxelWorld) -> PackedStringArray:
	var keys := w.chunks.keys()
	keys.sort()
	var chunk_lines := PackedStringArray()
	for k in keys:
		var c: ChunkData = w.chunks[k]
		var counts := {}
		# Count each palette index with a sort and a search per value present,
		# not a pass over the chunk per palette entry.
		var sorted := c.blocks.duplicate()
		sorted.sort()
		var i := 0
		while i < sorted.size():
			var v: int = sorted[i]
			var j: int = sorted.size() if v >= 255 else sorted.bsearch(v + 1)
			var name := "(split)" if v == ChunkData.SUBDIV else BlockRegistry.state_name(c.palette[v])
			# Where the first and last of it sit too, so ground that moves
			# within a chunk without changing its counts still shows.
			counts[name] = "%d@%d-%d" % [j - i, c.blocks.find(v), c.blocks.rfind(v)]
			i = j
		var cell_counts := {}
		for bi in c.micro:
			var cells: PackedByteArray = c.micro[bi]
			for idx in cells:
				var cell_name := "cell " + BlockRegistry.state_name(c.state(idx))
				cell_counts[cell_name] = int(cell_counts.get(cell_name, 0)) + 1
		for cn in cell_counts:
			counts[cn] = str(cell_counts[cn])
		var names := counts.keys()
		names.sort()
		var parts := PackedStringArray()
		for n in names:
			parts.append("%s=%s" % [n, counts[n]])
		chunk_lines.append("%s %s" % [k, ",".join(parts)])
	var ent_lines := PackedStringArray()
	for e in w.generated_entities:
		var kind: String = str(e.get("item", e.get("species", "")))
		var p: Vector3 = e["pos"]
		ent_lines.append("%d %s %s %d,%d,%d" % [int(e["id"]), e["type"], kind,
			roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0)])
	ent_lines.sort()
	var out := PackedStringArray()
	out.append("save_version %d" % SaveSystem.VERSION)
	out.append("chunks %d" % chunk_lines.size())
	out.append("blocks %s" % "\n".join(chunk_lines).sha256_text())
	out.append("entities %d" % ent_lines.size())
	out.append("entity_ids %s" % "\n".join(ent_lines).sha256_text())
	return out
