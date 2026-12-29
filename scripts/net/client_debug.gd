class_name ClientDebug
extends RefCounted
## Which F6 debug calls a joined co-op player may make (Block, 2026-12-25):
## only the host uses the debug tools, unless the host ticks "Let joined
## players use the debug tools" on the F6 Player page. The switch is the
## host's, off when hosting starts and never saved, so a world opened for
## outside players never starts with it on.
## NetSession._c_request asks `refusal` before it runs a client's call.

## The debug calls a client's F6 menu forwards (ReplicaAuthority.FORWARDED).
const METHODS := ["give_test_kit", "debug_give_stack", "debug_skip_hours", "debug_refill",
	"debug_set_weather", "debug_set_god", "debug_strand_whale", "debug_spawn_crab", "debug_bandits", "debug_bandit_camp"]
## Authority meta on the host: true while joined players may use them.
const META := "client_debug"
const REFUSED := "Only the host can use the debug tools (F6) in this game."


static func allowed(a: Object) -> bool:
	return a != null and a.has_meta(META) and bool(a.get_meta(META))


static func set_allowed(a: Object, on: bool) -> void:
	if on:
		a.set_meta(META, true)
	elif a.has_meta(META):
		a.remove_meta(META)


## "" when the host runs `method` for a joined player, else why not.
static func refusal(a: Object, method: String) -> String:
	if (METHODS.has(method) or method.begins_with("debug_")) and not Cheats.is_on(a):
		return Cheats.HOST_OFF   # the world's switch comes first (Block, 2026-12-28)
	if METHODS.has(method) and not allowed(a):
		return REFUSED
	return ""
