extends RefCounted
## Smoke checks for UnlockNotes (Block, question 4122: "One tips line, at most
## a minute" the first time a recipe unlocks). Auto-discovered by step_finder.


static func run(t) -> void:
	print("-- progression aids: recipe unlock tip line")
	var a: GameAuthority = t.authority
	var pos := Vector3(108.0, 40.0, 128.0)
	var saved_p2 = a.players.get(2, null)
	var saved_p3 = a.players.get(3, null)
	a.add_player(2, pos)
	a.add_player(3, pos)
	var p2: Dictionary = a.players[2]
	var p3: Dictionary = a.players[3]
	p2["known"] = {}
	p2["journal"] = []
	p3["known"] = {}
	p3["journal"] = []

	_prime_and_cache(t, a, p2)
	_cooldown_and_hints_off(t, a, p2)
	_dedup_outputs(t, a)
	_player_isolation(t, a, p2, p3)

	if saved_p2 == null:
		a.players.erase(2)
	else:
		a.players[2] = saved_p2
	if saved_p3 == null:
		a.players.erase(3)
	else:
		a.players[3] = saved_p3


static func _needs_of(rid: String) -> Array:
	return TechTree.graph()["needs"].get(rid, [])


static func _find_distinct_recipes(a_count: int) -> Array[String]:
	var found: Array[String] = []
	var used_outs := {}
	var needs: Dictionary = TechTree.graph()["needs"]
	for rid in needs:
		var list: Array = needs[rid]
		if list.is_empty():
			continue
		var oid := str(GameData.recipe(str(rid)).get("output", ""))
		if oid == "" or used_outs.has(oid):
			continue
		# Prefer single-need recipes so unlocking stays crisp and disjoint.
		if list.size() == 1:
			used_outs[oid] = true
			found.append(str(rid))
			if found.size() >= a_count:
				return found
	return found


static func _find_shared_output_pair() -> Array[String]:
	var by_out := {}
	var needs: Dictionary = TechTree.graph()["needs"]
	for rid in needs:
		var list: Array = needs[rid]
		if list.is_empty():
			continue
		var oid := str(GameData.recipe(str(rid)).get("output", ""))
		if oid == "":
			continue
		if by_out.has(oid):
			var first := str(by_out[oid])
			var f_needs: Array = needs[first]
			# Ensure the second recipe has at least one need the first does not.
			for id in list:
				if not f_needs.has(id):
					return [first, str(rid)]
			for id in f_needs:
				if not list.has(id):
					return [str(rid), first]
		else:
			by_out[oid] = str(rid)
	return []


static func _prime_and_cache(t, a: GameAuthority, p2: Dictionary) -> void:
	var rs := _find_distinct_recipes(1)
	t.check(rs.size() == 1, "found a recipe with one need for priming check")
	var rid := rs[0]
	var oid := str(GameData.recipe(rid).get("output", ""))
	var item := str(_needs_of(rid)[0])

	p2["known"] = {}
	p2["journal"] = []
	TechTree.learn(a, 2, item)
	var notes := UnlockNotes.new()
	var first := notes.poll(a, 2, 10.0, true)
	t.check(first == "", "first poll primes silently even when recipes are already unlocked (got '%s')" % first)
	t.check(notes.scans == 1, "first poll scans once (got %d)" % notes.scans)
	t.check(notes.poll(a, 2, 11.0, true) == "", "unchanged state emits nothing")
	t.check(notes.poll(a, 2, 200.0, true) == "", "unchanged state emits nothing even after cooldown")
	t.check(notes.scans == 1, "cache guard skips re-scanning when finds are unchanged (got %d)" % notes.scans)

	# Journal entry for already-known output does not re-emit.
	Journal.note(a, 2, "made:" + oid)
	t.check(notes.poll(a, 2, 201.0, true) == "", "already-unlocked recipe never re-emits")
	t.check(notes.scans == 2, "journal change triggers a single scan (got %d)" % notes.scans)


static func _cooldown_and_hints_off(t, a: GameAuthority, p2: Dictionary) -> void:
	p2["known"] = {}
	p2["journal"] = []
	var notes := UnlockNotes.new()
	t.check(notes.poll(a, 2, 0.0, true) == "", "empty first poll primes silently")

	# Pick two single-need recipes with distinct needs and outputs.
	var picked: Array[String] = []
	var used_needs := {}
	var used_outs := {}
	var needs: Dictionary = TechTree.graph()["needs"]
	for rid in needs:
		var list: Array = needs[rid]
		if list.size() != 1:
			continue
		var need := str(list[0])
		var oid := str(GameData.recipe(str(rid)).get("output", ""))
		if oid == "" or used_outs.has(oid) or used_needs.has(need):
			continue
		used_needs[need] = true
		used_outs[oid] = true
		picked.append(str(rid))
		if picked.size() == 2:
			break
	t.check(picked.size() == 2, "found two disjoint single-need recipes")
	if picked.size() < 2:
		return

	TechTree.learn(a, 2, str(_needs_of(picked[0])[0]))
	TechTree.learn(a, 2, str(_needs_of(picked[1])[0]))

	# Hints off: nothing emits, queued lines stay waiting.
	t.check(notes.poll(a, 2, 100.0, false) == "", "nothing emits when hints are hidden")
	t.check(notes.poll(a, 2, 200.0, false) == "", "still quiet while hints stay hidden")

	# Hints on: emits first line immediately, waits COOLDOWN_S for the next.
	var line1 := notes.poll(a, 2, 201.0, true)
	t.check(line1.begins_with("Unlocked: ") and line1.ends_with(" (field guide)"),
		"newly unlocked recipe formats 'Unlocked: ... (field guide)' (got '%s')" % line1)
	t.check(notes.poll(a, 2, 201.0 + UnlockNotes.COOLDOWN_S - 0.1, true) == "",
		"second unlock waits during the 60s cooldown")
	var line2 := notes.poll(a, 2, 201.0 + UnlockNotes.COOLDOWN_S, true)
	t.check(line2.begins_with("Unlocked: ") and line2.ends_with(" (field guide)") and line2 != line1,
		"second unlock emits once 60s have passed (got '%s')" % line2)
	var seen_lines := {line1: true, line2: true}
	var expected_outs := {}
	for rid in TechTree.unlocked(TechTree.known(a, 2)):
		var oid := str(GameData.recipe(str(rid)).get("output", ""))
		if oid != "":
			expected_outs[oid] = true
	var t_next := 201.0 + UnlockNotes.COOLDOWN_S * 2.0
	for _i in range(expected_outs.size()):
		var more := notes.poll(a, 2, t_next, true)
		if more == "":
			break
		t.check(not seen_lines.has(more), "queued unlock never duplicates '%s'" % more)
		seen_lines[more] = true
		t_next += UnlockNotes.COOLDOWN_S
	t.check(seen_lines.size() == expected_outs.size(),
		"every unlocked output emitted exactly once (%d of %d)" % [seen_lines.size(), expected_outs.size()])
	t.check(notes.poll(a, 2, t_next + UnlockNotes.COOLDOWN_S, true) == "",
		"no extra line emits once queue is empty")


static func _dedup_outputs(t, a: GameAuthority) -> void:
	var pair := _find_shared_output_pair()
	if pair.is_empty():
		print("  (skipped shared-output pair check: no duplicate-output recipe pair found)")
		return
	var r1 := pair[0]
	var r2 := pair[1]
	var oid := str(GameData.recipe(r1).get("output", ""))
	var p2: Dictionary = a.players[2]
	p2["known"] = {}
	p2["journal"] = []
	for id in _needs_of(r1):
		TechTree.learn(a, 2, str(id))
	var notes := UnlockNotes.new()
	t.check(notes.poll(a, 2, 10.0, true) == "", "prime with first recipe of shared output")
	for id in _needs_of(r2):
		TechTree.learn(a, 2, str(id))
	var dup_line := "Unlocked: %s (field guide)" % ItemDefs.item_name(oid).to_lower()
	var emitted: Array[String] = []
	var t_cur := 100.0
	for _i in range(50):
		var got := notes.poll(a, 2, t_cur, true)
		if got == "":
			break
		emitted.append(got)
		t_cur += UnlockNotes.COOLDOWN_S
	t.check(not emitted.has(dup_line),
		"second recipe for already-unlocked output '%s' never re-emits (got %s)" % [oid, str(emitted)])


static func _player_isolation(t, a: GameAuthority, p2: Dictionary, p3: Dictionary) -> void:
	# Pick a single-need recipe whose need unlocks only one output, so p2_line is exact.
	var rid := ""
	var need := ""
	var oid := ""
	var needs: Dictionary = TechTree.graph()["needs"]
	var uses: Dictionary = TechTree.graph()["uses"]
	for cand in needs:
		var list: Array = needs[cand]
		if list.size() != 1:
			continue
		var cand_need := str(list[0])
		if (uses.get(cand_need, []) as Array).size() != 1:
			continue
		var cand_oid := str(GameData.recipe(str(cand)).get("output", ""))
		if cand_oid == "":
			continue
		rid = str(cand)
		need = cand_need
		oid = cand_oid
		break
	if rid == "":
		var rs := _find_distinct_recipes(1)
		if rs.is_empty():
			return
		rid = rs[0]
		oid = str(GameData.recipe(rid).get("output", ""))
		need = str(_needs_of(rid)[0])
	var expect := "Unlocked: %s (field guide)" % ItemDefs.item_name(oid).to_lower()

	p2["known"] = {}
	p2["journal"] = []
	p3["known"] = {}
	p3["journal"] = []
	var notes := UnlockNotes.new()
	notes.poll(a, 2, 0.0, true)
	notes.poll(a, 3, 0.0, true)

	# Unlock only for pid 2 (never literal 1).
	TechTree.learn(a, 2, need)
	var p2_line := notes.poll(a, 2, 50.0, true)
	var p3_line := notes.poll(a, 3, 50.0, true)
	t.check(p2_line == expect, "pid 2 receives its unlock line (got '%s', expected '%s')" % [p2_line, expect])
	t.check(p3_line == "", "pid 3 does not receive pid 2's unlock line (got '%s')" % p3_line)

	# Unlock for pid 3 immediately: pid 3 has its own cooldown and state.
	TechTree.learn(a, 3, need)
	var p3_own := notes.poll(a, 3, 51.0, true)
	t.check(p3_own == expect, "pid 3 has its own cooldown independent of pid 2 (got '%s')" % p3_own)
	t.check(notes.poll(a, 2, 51.0, true) == "", "pid 2 does not re-emit")
