extends RefCounted
## The authority request and F6 debug forwarding surface stays covered.

const HOST_ONLY_DEBUG_EXCEPTIONS := {
	"debug_set_jimbo": "The host owns the Jimbo switch; its state is shared with clients (docs/design/jimbo-debuff.md).",
}
const CLIENT_ALLOWED_DEBUG_EXCEPTIONS := {
	"debug_set_block_prank": "PRANK: remove before release; any player can flip it, the last change wins (Kyle, 2026-12-24).",
}
const DEBUG_MENU_SOURCES := [
	"res://scripts/ui/debug_menu.gd",
	"res://scripts/ui/spawn_panel.gd",
]
const TYPE_NAMES := {
	"int": TYPE_INT,
	"float": TYPE_FLOAT,
	"bool": TYPE_BOOL,
	"String": TYPE_STRING,
	"Vector2": TYPE_VECTOR2,
	"Vector2i": TYPE_VECTOR2I,
	"Vector3": TYPE_VECTOR3,
	"Vector3i": TYPE_VECTOR3I,
	"Dictionary": TYPE_DICTIONARY,
	"Array": TYPE_ARRAY,
}


static func run(t) -> void:
	var authority_source := FileAccess.get_file_as_string("res://scripts/gameplay/game_authority.gd")
	var replica_source := FileAccess.get_file_as_string("res://scripts/net/replica_authority.gd")
	var ga_sigs := _declared_signatures(authority_source)
	var replica_methods := _declared_methods(replica_source, "")
	var requests: Array[String] = []
	var ga_debug: Array[String] = []
	for method: String in ga_sigs:
		if method.begins_with("request_"):
			requests.append(method)
		elif method.begins_with("debug_") or method == "give_test_kit":
			ga_debug.append(method)

	var missing_requests: Array[String] = []
	for method in requests:
		if not replica_methods.has(method):
			missing_requests.append(method + " (no ReplicaAuthority override)")
		if not ReplicaAuthority.FORWARDED.has(method):
			missing_requests.append(method + " (no FORWARDED entry)")
	t.check(not requests.is_empty() and missing_requests.is_empty(),
		"every GameAuthority request is overridden and forwarded (%s)" % ", ".join(missing_requests))

	var debug_calls: Array[String] = []
	for path in DEBUG_MENU_SOURCES:
		var src := FileAccess.get_file_as_string(path)
		for method in _debug_menu_calls(src):
			if not debug_calls.has(method):
				debug_calls.append(method)
	for method in ga_debug:
		if not debug_calls.has(method):
			debug_calls.append(method)

	var missing_debug: Array[String] = []
	var unguarded_debug: Array[String] = []
	for method in debug_calls:
		if HOST_ONLY_DEBUG_EXCEPTIONS.has(method):
			if not replica_methods.has(method) or ReplicaAuthority.FORWARDED.has(method):
				missing_debug.append(method + " (host-only exception changed)")
			if ClientDebug.METHODS.has(method):
				unguarded_debug.append(method + " (host-only exception listed in ClientDebug.METHODS)")
		else:
			if not replica_methods.has(method) or not ReplicaAuthority.FORWARDED.has(method):
				missing_debug.append(method)
			if not CLIENT_ALLOWED_DEBUG_EXCEPTIONS.has(method) and not ClientDebug.METHODS.has(method):
				unguarded_debug.append(method + " (missing from ClientDebug.METHODS)")
	for method in HOST_ONLY_DEBUG_EXCEPTIONS:
		if not debug_calls.has(method):
			missing_debug.append(method + " (exception is no longer called or declared)")
	for method in CLIENT_ALLOWED_DEBUG_EXCEPTIONS:
		if not debug_calls.has(method):
			unguarded_debug.append(method + " (exception is no longer called or declared)")
	t.check(not debug_calls.is_empty() and missing_debug.is_empty(),
		"every F6 debug call is overridden and forwarded except documented host-only calls (%s)" % ", ".join(missing_debug))
	t.check(unguarded_debug.is_empty(),
		"every forwarded F6 debug call is gated by ClientDebug (%s)" % ", ".join(unguarded_debug))

	var bad_forwarded: Array[String] = []
	for method: String in ReplicaAuthority.FORWARDED:
		if not ga_sigs.has(method):
			bad_forwarded.append(method + " (missing on GameAuthority)")
			continue
		if not replica_methods.has(method):
			bad_forwarded.append(method + " (missing on ReplicaAuthority)")
		var mismatch := _signature_mismatch(ga_sigs[method], ReplicaAuthority.FORWARDED[method])
		if mismatch != "":
			bad_forwarded.append(method + " (" + mismatch + ")")
	for method: String in ClientDebug.METHODS:
		if not ReplicaAuthority.FORWARDED.has(method):
			bad_forwarded.append(method + " (ClientDebug entry not in FORWARDED)")
	t.check(bad_forwarded.is_empty(),
		"every FORWARDED and ClientDebug entry matches GameAuthority (%s)" % ", ".join(bad_forwarded))


static func _declared_methods(source: String, prefix: String) -> Array[String]:
	var methods: Array[String] = []
	for method: String in _declared_signatures(source):
		if method.begins_with(prefix):
			methods.append(method)
	return methods


static func _declared_signatures(source: String) -> Dictionary:
	var sigs := {}
	for line in source.split("\n"):
		var declaration := line.strip_edges()
		if not declaration.begins_with("func "):
			continue
		var open := declaration.find("(")
		var close := declaration.find(")", open)
		if open < 0 or close < 0:
			continue
		var method := declaration.substr(5, open - 5).strip_edges()
		var params: Array[String] = []
		var raw := declaration.substr(open + 1, close - open - 1).strip_edges()
		if raw != "":
			for part in raw.split(","):
				params.append(part.strip_edges())
		sigs[method] = params
	return sigs


static func _signature_mismatch(params: Array, want: Array) -> String:
	if params.size() < 1:
		return "missing pid parameter"
	var arg_params := params.slice(1)
	if arg_params.size() != want.size():
		return "expects %d args on GameAuthority, %d in FORWARDED" % [arg_params.size(), want.size()]
	for i in arg_params.size():
		var t := _param_type(str(arg_params[i]))
		if t >= 0 and t != int(want[i]):
			return "arg %d type mismatch" % i
	return ""


static func _param_type(param: String) -> int:
	var colon := param.find(":")
	if colon < 0:
		return -1
	var rest := param.substr(colon + 1).strip_edges()
	if rest.begins_with("="):
		var dv := rest.substr(1).strip_edges()
		if dv == "{}":
			return TYPE_DICTIONARY
		if dv == "[]":
			return TYPE_ARRAY
		if dv == "true" or dv == "false":
			return TYPE_BOOL
		if dv.begins_with("\""):
			return TYPE_STRING
		if dv.is_valid_int():
			return TYPE_INT
		if dv.is_valid_float():
			return TYPE_FLOAT
		return -1
	var eq := rest.find("=")
	var tname := (rest.substr(0, eq) if eq >= 0 else rest).strip_edges()
	return int(TYPE_NAMES.get(tname, -1))


static func _debug_menu_calls(source: String) -> Array[String]:
	var methods: Array[String] = []
	for prefix in ["authority.debug_", "authority.give_test_kit"]:
		for line in source.split("\n"):
			var cursor := 0
			while true:
				var call_at := line.find(prefix, cursor)
				if call_at < 0:
					break
				var start := call_at + "authority.".length()
				var end := start
				while end < line.length() and _is_ident_char(line[end]):
					end += 1
				if end < line.length() and line[end] == "(":
					var method := line.substr(start, end - start)
					if not methods.has(method):
						methods.append(method)
				cursor = end + 1
	return methods


static func _is_ident_char(ch: String) -> bool:
	var c := ch.unicode_at(0)
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95
