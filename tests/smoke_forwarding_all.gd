extends RefCounted
## The authority request and F6 debug forwarding surface stays covered.

const HOST_ONLY_DEBUG_EXCEPTIONS := {
	"debug_set_jimbo": "The host owns the Jimbo switch; its state is shared with clients (docs/design/jimbo-debuff.md).",
}


static func run(t) -> void:
	var authority_source := FileAccess.get_file_as_string("res://scripts/gameplay/game_authority.gd")
	var replica_source := FileAccess.get_file_as_string("res://scripts/net/replica_authority.gd")
	var debug_menu_source := FileAccess.get_file_as_string("res://scripts/ui/debug_menu.gd")
	var requests := _declared_methods(authority_source, "request_")
	var replica_methods := _declared_methods(replica_source, "")
	var missing_requests: Array[String] = []
	for method in requests:
		if not replica_methods.has(method):
			missing_requests.append(method + " (no ReplicaAuthority override)")
		if not ReplicaAuthority.FORWARDED.has(method):
			missing_requests.append(method + " (no FORWARDED entry)")
	t.check(not requests.is_empty() and missing_requests.is_empty(),
		"every GameAuthority request is overridden and forwarded (%s)" % ", ".join(missing_requests))

	var debug_calls := _debug_menu_calls(debug_menu_source)
	var missing_debug: Array[String] = []
	for method in debug_calls:
		if HOST_ONLY_DEBUG_EXCEPTIONS.has(method):
			if not replica_methods.has(method) or ReplicaAuthority.FORWARDED.has(method):
				missing_debug.append(method + " (host-only exception changed)")
		elif not replica_methods.has(method) or not ReplicaAuthority.FORWARDED.has(method):
			missing_debug.append(method)
	for method in HOST_ONLY_DEBUG_EXCEPTIONS:
		if not debug_calls.has(method):
			missing_debug.append(method + " (exception is no longer called by the menu)")
	t.check(not debug_calls.is_empty() and missing_debug.is_empty(),
		"every F6 debug call is overridden and forwarded except documented host-only calls (%s)" % ", ".join(missing_debug))


static func _declared_methods(source: String, prefix: String) -> Array[String]:
	var methods: Array[String] = []
	for line in source.split("\n"):
		var declaration := line.strip_edges()
		if not declaration.begins_with("func "):
			continue
		var open := declaration.find("(")
		if open < 0:
			continue
		var method := declaration.substr(5, open - 5)
		if method.begins_with(prefix):
			methods.append(method)
	return methods


static func _debug_menu_calls(source: String) -> Array[String]:
	var methods: Array[String] = []
	const CALL_PREFIX := "authority."
	for line in source.split("\n"):
		var cursor := 0
		while true:
			var call_at := line.find(CALL_PREFIX + "debug_", cursor)
			if call_at < 0:
				break
			var start := call_at + CALL_PREFIX.length()
			var open := line.find("(", start)
			if open < 0:
				break
			methods.append(line.substr(start, open - start))
			cursor = open + 1
	return methods
