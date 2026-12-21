extends RefCounted
## Smoke checks for co-op sending less (efficiency audit, question 1604,
## asked for by Block 2026-12-21): shared state that grows with the land
## walked (trails, tall grass, dams) goes to clients as changes once they
## have it whole. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: shared state sent as changes (Q1604)")
	_delta_checks(t)
	_state_checks(t)


static func _delta_checks(t) -> void:
	var old := {"a": 1, "b": [1, 2], "c": {"x": 1, "y": {"deep": 1}}, "gone": true, "t": 1}
	var new := {"a": 1, "b": [1, 3], "c": {"x": 2, "y": {"deep": 2}, "z": 5}, "added": {"q": 1}, "t": "one"}
	var d := StateDelta.diff(old, new)
	var target: Dictionary = old.duplicate(true)
	StateDelta.patch(target, d)
	t.check(target == new, "StateDelta: patching the old form with its delta gives the new form (set, changed, nested, gone, type changed)")
	t.check(not (d.get("s", {}) as Dictionary).has("a") and (d.get("d", []) as Array) == ["gone"] and (d.get("n", {}) as Dictionary).has("c"),
		"StateDelta: only what changed is in the delta (%s)" % str(d))
	t.check(StateDelta.diff(new, new.duplicate(true)).is_empty(), "StateDelta: no change, empty delta")


static func _bytes(v) -> int:
	return var_to_bytes(v).compress(FileAccess.COMPRESSION_ZSTD).size()


static func _state_checks(t) -> void:
	var a: GameAuthority = t.authority
	var sync := NetSync.new(t.world, t.entities, a, t.clock)
	sync.start()
	var holder := RefCounted.new()   # stands in for a client's authority (keeps its copies in meta)
	var now := [100000000]
	var send := func() -> Dictionary:
		sync._state_next.clear()   # every key due now
		now[0] += 5000
		var dd: Dictionary = sync.collect(int(now[0]), false)
		var st: Dictionary = dd.get("state", {})
		var sd: Dictionary = dd.get("state_d", {})
		if not st.is_empty() or not sd.is_empty():
			holder.set_meta("last", NetSync.mirror_state(holder, st, sd))
		return dd
	var wear: Dictionary = a.trails["wear"]
	var keys: Array = []
	# A trails state of a few thousand worn blocks, as after a long walk.
	for i in 3000:
		var k := Vector2i(-90000 - i, -90000)
		keys.append(k)
		wear[k] = [10.0 + i % 50, t.clock.hours]
	var d1: Dictionary = send.call()
	t.check((d1.get("state", {}) as Dictionary).has("trails") and not (d1.get("state_d", {}) as Dictionary).has("trails"),
		"co-op: trails go whole the first time (no copy to change yet)")
	var whole_b := _bytes((d1.get("state", {}) as Dictionary).get("trails", {}))
	wear[keys[5]] = [55.0, t.clock.hours]
	wear[Vector2i(-91000, -91000)] = [1.0, t.clock.hours]
	var d2: Dictionary = send.call()
	var td: Dictionary = (d2.get("state_d", {}) as Dictionary).get("trails", {})
	var delta_b := _bytes(td)
	t.check(not td.is_empty() and not (d2.get("state", {}) as Dictionary).has("trails") and delta_b * 20 < whole_b,
		"co-op: two worn blocks later only they go (%d bytes, the whole was %d)" % [delta_b, whole_b])
	var last: Dictionary = holder.get_meta("last")
	t.check(last.get("trails", {}) == Trails.to_save(a.trails), "co-op: the client's trails, changed by the delta, match the host's")
	wear.erase(keys[7])
	send.call()
	last = holder.get_meta("last")
	t.check(last.get("trails", {}) == Trails.to_save(a.trails), "co-op: a worn block faded away on the host goes on the client too")
	# Tall grass cut and a dam's pool go the same way.
	var cut_k := Vector2i(-90500, -90500)
	(a.grass["cut"] as Dictionary)[cut_k] = t.clock.hours
	a.grass["version"] = int(a.grass["version"]) + 1
	var d3: Dictionary = send.call()
	last = holder.get_meta("last")
	t.check((d3.get("state", {}) as Dictionary).has("grass") or (d3.get("state_d", {}) as Dictionary).has("grass"), "co-op: a stand of grass cut is sent")
	(a.grass["cut"] as Dictionary).erase(cut_k)
	a.grass["version"] = int(a.grass["version"]) + 1
	var d4: Dictionary = send.call()
	last = holder.get_meta("last")
	t.check((d4.get("state_d", {}) as Dictionary).has("grass") and last.get("grass", {}) == TallGrass.to_save(a.grass),
		"co-op: the next grass change goes as a change and the client's grass matches the host's")
	# A newcomer has trails only from its snapshot: everyone gets them whole once more.
	sync.resend_whole()
	wear[keys[9]] = [33.0, t.clock.hours]
	var d5: Dictionary = send.call()
	t.check((d5.get("state", {}) as Dictionary).has("trails"), "co-op: after a player joins, the next trails change goes whole")
	# A change arriving before the whole state is refused, not applied to nothing.
	var fresh := RefCounted.new()
	var out := NetSync.mirror_state(fresh, {}, {"trails": {"s": {"fade_h": 1.0}}})
	t.check(not out.has("trails"), "co-op: a client with no copy of the trails ignores a change to them")
	t.script_errors.take()   # its warning, on purpose
	sync.stop()
	for k in keys:
		wear.erase(k)
	wear.erase(Vector2i(-91000, -91000))
