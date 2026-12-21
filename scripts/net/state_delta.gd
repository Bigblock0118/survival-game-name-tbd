class_name StateDelta
extends RefCounted
## What changed between two saved forms of a piece of shared state, so co-op
## sends only that (efficiency audit, question 1604). The trails state alone
## grew to 20 KB compressed after a few hundred metres of walking and was sent
## whole every 4 s while it changed; most sends changed a handful of keys.
##
## A delta is a dictionary: "s" the keys set (new or changed, with their new
## values), "d" the keys gone, "n" the keys whose dictionary values changed,
## each with its own delta one level down. Values are compared whole with
## `==` (Godot compares dictionaries and arrays by content).
##
## `diff(old, new)` is {} when nothing changed; `patch(target, delta)` makes
## `target` equal to `new` again, in place, when it was equal to `old`.


static func diff(old: Dictionary, new: Dictionary, depth := 2) -> Dictionary:
	var s := {}
	var n := {}
	var d := []
	for k in new:
		var v = new[k]
		if not old.has(k):
			s[k] = v
			continue
		var o = old[k]
		if depth > 1 and typeof(v) == TYPE_DICTIONARY and typeof(o) == TYPE_DICTIONARY:
			var sub := diff(o, v, depth - 1)
			if not sub.is_empty():
				n[k] = sub
		elif typeof(o) != typeof(v) or o != v:
			s[k] = v
	for k in old:
		if not new.has(k):
			d.append(k)
	var out := {}
	if not s.is_empty():
		out["s"] = s
	if not n.is_empty():
		out["n"] = n
	if not d.is_empty():
		out["d"] = d
	return out


static func patch(target: Dictionary, delta: Dictionary) -> void:
	for k in delta.get("d", []):
		target.erase(k)
	var s: Dictionary = delta.get("s", {})
	for k in s:
		var v = s[k]
		target[k] = v.duplicate(true) if typeof(v) == TYPE_DICTIONARY or typeof(v) == TYPE_ARRAY else v
	var n: Dictionary = delta.get("n", {})
	for k in n:
		if typeof(target.get(k)) != TYPE_DICTIONARY:
			target[k] = {}
		patch(target[k], n[k])
