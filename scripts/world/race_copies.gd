class_name RaceCopies
extends RefCounted
## The running channels (WaterRaces) as a save keeps them and as co-op
## clients get them (NetSync "races").


## The running channels as the save and co-op clients read them: number ->
## {"at": x, z, top cell of each column, "v": its current, "falls": x, z, "h":
## their heights}, all in packed arrays.
static func to_save(a: GameAuthority) -> Dictionary:
	var out := {}
	var list: Dictionary = WaterRaces._state(a)["list"]
	for id in list:
		var rec: Dictionary = list[id]
		if not rec.has("form"):
			var at := PackedInt32Array()
			var v := PackedVector2Array()
			for c: Vector2i in rec["cols"]:
				at.append_array([c.x, c.y, int(rec["cols"][c][0])])
				v.append(rec["cols"][c][1])
			var falls := PackedInt32Array()
			var h := PackedFloat32Array()
			for c: Vector2i in rec["falls"]:
				falls.append_array([c.x, c.y])
				h.append(float(rec["falls"][c]))
			rec["form"] = {"at": at, "v": v, "falls": falls, "h": h}   # a channel laid never changes: a new one takes its place
		out[id] = rec["form"]
	return out


## The columns still to look at (x, block height, z), with those of a look
## under way.
static func checks_to_save(a: GameAuthority) -> PackedInt32Array:
	var st := WaterRaces._state(a)
	var out := PackedInt32Array()
	for c: Vector2i in st["checks"]:
		out.append_array([c.x, int(st["checks"][c][1]), c.y])
	var job: Dictionary = st["job"]
	if not job.is_empty():
		var c: Vector2i = job["todo"][0]
		out.append_array([c.x, int(job["node"][0]["y"]), c.y])
	return out


## Take every channel's current out of the world and read the saved ones, or
## the host's (`checks` left out). Each part is read only as the packed
## numbers `to_save` writes; a channel in another shape is left out.
static func from_save(a: GameAuthority, data: Variant, checks: Variant = null) -> void:
	var st := WaterRaces._state(a)
	for id in (st["list"] as Dictionary).keys():
		WaterRaces._take_out(a, id)
	st["checks"] = {}
	st["job"] = {}
	st["next"] = 1
	if typeof(checks) == TYPE_PACKED_INT32_ARRAY:
		var p: PackedInt32Array = checks
		for i in p.size() / 3:
			WaterRaces._ask(a, Vector2i(p[i * 3], p[i * 3 + 2]), p[i * 3 + 1])
	if typeof(data) != TYPE_DICTIONARY:
		return
	for k in data:
		var s = data[k]
		if typeof(k) != TYPE_INT or typeof(s) != TYPE_DICTIONARY:
			continue
		if typeof(s.get("at")) != TYPE_PACKED_INT32_ARRAY or typeof(s.get("v")) != TYPE_PACKED_VECTOR2_ARRAY \
				or typeof(s.get("falls")) != TYPE_PACKED_INT32_ARRAY or typeof(s.get("h")) != TYPE_PACKED_FLOAT32_ARRAY:
			continue
		var at: PackedInt32Array = s["at"]
		var v: PackedVector2Array = s["v"]
		var falls: PackedInt32Array = s["falls"]
		var h: PackedFloat32Array = s["h"]
		if v.is_empty() or at.size() != v.size() * 3 or falls.size() != h.size() * 2:
			continue
		var rec := {"cols": {}, "falls": {}}
		for i in v.size():
			if v[i].is_finite():
				rec["cols"][Vector2i(at[i * 3], at[i * 3 + 1])] = [at[i * 3 + 2], v[i].limit_length(5.0)]
		for i in h.size():
			if is_finite(h[i]):
				rec["falls"][Vector2i(falls[i * 2], falls[i * 2 + 1])] = clampf(h[i], 0.0, 8.0)
		if not (rec["cols"] as Dictionary).is_empty():
			WaterRaces._lay(a, int(k), rec)
			st["next"] = maxi(int(st["next"]), int(k) + 1)
