class_name RouterPort
extends RefCounted
## Opening the host's port on a home router from the game (UPnP; Block,
## question 2080, 2026-12-22): while hosting with the switch on, the game asks
## the router to forward its UDP port to this computer, and takes the
## forward away again when hosting stops or the game closes. The Co-op panel
## and a message say whether the router agreed, and give the router's
## internet address for players to type.
##
## UPnP calls wait on the network (finding the router takes up to
## DISCOVER_MS), so they run on a thread of their own that touches only its
## locals (`_open`, `_close`); `poll` picks the answer up on the main thread.
## The forward is asked for LEASE_S and asked again every RENEW_MS while
## hosting (Block, 2026-12-25, replacing question 2430's no time limit), so a
## game that crashes leaves it on the router for at most LEASE_S. A router
## that takes only forwards with no time limit gets one (`answer.permanent`),
## as before. The next hosting on the same port asks for it again, which
## routers accept.

const DISCOVER_MS := 2000
const LEASE_S := 7200           # 2 hours (Block, 2026-12-25)
const RENEW_MS := 3600000       # asked again every hour while hosting (real time: the router's clock)
const DESCRIPTION := "Stone and Embers co-op"

## "" (never asked), "asking", "open" (the router agreed), "refused" (a
## router answered but would not), "none" (no router answered), "closed".
var state := ""
var port := 0
## The router's answer: {"result": UPNP result, "step", "external"}.
var answer := {}
var _upnp: UPNP = null
var _thread: Thread = null
var _closing: Thread = null
var _renewing: Thread = null
var _close_when_done := false
var _opened_ms := 0             # when the router last agreed (real time)


## Ask the router to forward UDP `p` to this computer (on a thread).
func start(p: int) -> void:
	finish()
	port = p
	state = "asking"
	answer = {}
	_close_when_done = false
	# Made here, not on the thread: the engine sets up a class the first time
	# one is made and refuses to do that from another thread.
	var upnp := UPNP.new()
	UPNPDevice.new()   # the devices the thread finds  # gdlint:ignore = expression-not-assigned
	_thread = Thread.new()
	_thread.start(RouterPort._open.bind(upnp, p, LEASE_S))


## Main thread, every frame: true once, when the router's answer has come in
## (or no router answered). A forward asked for after hosting stopped is
## taken away again at once.
func poll() -> bool:
	if _closing != null and not _closing.is_alive():
		_closing.wait_to_finish()
		_closing = null
	_renew_poll(Time.get_ticks_msec())
	if _thread == null or _thread.is_alive():
		return false
	var res: Dictionary = _thread.wait_to_finish()
	_thread = null
	take(res)
	if _close_when_done:
		close()
		return false
	return true


## Read an answer from `_open` (tests give one made up).
func take(res: Dictionary) -> void:
	answer = res
	_upnp = res.get("upnp") as UPNP
	answer.erase("upnp")
	var r := int(res.get("result", -1))
	if str(res.get("step", "")) == "map" and r == UPNP.UPNP_RESULT_SUCCESS:
		state = "open"
		_opened_ms = Time.get_ticks_msec()
	elif str(res.get("step", "")) == "map":
		state = "refused"
	else:
		state = "none"


## Hosting stopped: take the forward away (on a thread). While the router is
## still being asked, that happens when its answer comes.
func close() -> void:
	_renew_wait()
	if state == "asking":
		_close_when_done = true
		state = "closed"
		return
	if state == "open" and _upnp != null:
		if _closing != null:
			_closing.wait_to_finish()
		_closing = Thread.new()
		_closing.start(RouterPort._close.bind(_upnp, port))
	_upnp = null
	if state != "":
		state = "closed"


## The game is closing or the scene changing: wait for both threads, taking
## the forward away first if it is still open.
func finish() -> void:
	_renew_wait()
	if _thread != null:
		var res: Dictionary = _thread.wait_to_finish()
		_thread = null
		take(res)
		if _close_when_done:
			close()
	if state == "open":
		close()
	if _closing != null:
		_closing.wait_to_finish()
		_closing = null


## Thread: find the router, forward the port, read its internet address.
## Only its arguments and locals here.
static func _open(upnp: UPNP, p: int, lease: int) -> Dictionary:
	var r := upnp.discover(DISCOVER_MS, 2, "InternetGatewayDevice")
	if r != UPNP.UPNP_RESULT_SUCCESS:
		return {"result": r, "step": "discover"}
	var gw := upnp.get_gateway()
	if gw == null or not gw.is_valid_gateway():
		return {"result": UPNP.UPNP_RESULT_INVALID_GATEWAY, "step": "gateway"}
	var permanent := lease == 0
	r = upnp.add_port_mapping(p, p, DESCRIPTION, "UDP", lease)
	if r == UPNP.UPNP_RESULT_ONLY_PERMANENT_LEASE_SUPPORTED:
		permanent = true
		r = upnp.add_port_mapping(p, p, DESCRIPTION, "UDP", 0)
	if r != UPNP.UPNP_RESULT_SUCCESS:
		return {"result": r, "step": "map"}
	return {"result": r, "step": "map", "external": upnp.query_external_address(), "upnp": upnp, "permanent": permanent}


## Thread: ask for the same forward again before its lease runs out.
static func _renew(upnp: UPNP, p: int, lease: int) -> int:
	return upnp.add_port_mapping(p, p, DESCRIPTION, "UDP", lease)


## True when the forward is due to be asked for again at `now_ms`: open,
## with a time limit, RENEW_MS after the router last agreed.
func renew_due(now_ms: int) -> bool:
	return state == "open" and _upnp != null and not bool(answer.get("permanent", false)) \
		and _renewing == null and now_ms - _opened_ms >= RENEW_MS


## Main thread: start the renewal when it is due, and pick its answer up.
## A router that says no now keeps the old forward until its lease runs out;
## the next renewal asks again.
func _renew_poll(now_ms: int) -> void:
	if _renewing != null and not _renewing.is_alive():
		var r: int = _renewing.wait_to_finish()
		_renewing = null
		if r == UPNP.UPNP_RESULT_SUCCESS:
			_opened_ms = now_ms
		else:
			_opened_ms = now_ms - RENEW_MS + 60000   # try again in a minute
	if renew_due(now_ms):
		_renewing = Thread.new()
		_renewing.start(RouterPort._renew.bind(_upnp, port, LEASE_S))


func _renew_wait() -> void:
	if _renewing != null:
		_renewing.wait_to_finish()
		_renewing = null


## Thread: take the forward away.
static func _close(upnp: UPNP, p: int) -> int:
	return upnp.delete_port_mapping(p, "UDP")


## The line for the Co-op panel and the host's message.
func text() -> String:
	return RouterPort.words(state, port, answer)


## Words for a state, its port and the router's answer (static for tests).
static func words(st: String, p: int, res: Dictionary) -> String:
	match st:
		"asking":
			return "Asking your router to open UDP port %d (UPnP)..." % p
		"open":
			var ext := str(res.get("external", ""))
			var k := JoinHelp.kind(ext)
			if k == "lan" or k == "shared":
				return "Your router opened UDP port %d, but its own internet address (%s) is not a public one: your provider shares it, or there is a second router in front. Players over the internet still can't reach you: use a free private network app such as Tailscale, or ask your provider for a public IP." % [p, ext]
			if ext == "" or k != "internet":
				return "Your router opened UDP port %d. Players over the internet join with your public IP." % p
			return "Your router opened UDP port %d. Players over the internet join with %s:%d." % [p, ext, p]
		"refused":
			return "Your router would not open UDP port %d (%s): forward it to this PC in the router's settings." % [p, refusal(int(res.get("result", -1)))]
		"none":
			return "No router answered UPnP (it may be turned off in the router's settings): forward UDP port %d to this PC there, if players join over the internet." % p
	return ""


## Why a router said no, in a few words.
static func refusal(r: int) -> String:
	match r:
		UPNP.UPNP_RESULT_NOT_AUTHORIZED:
			return "opening ports from games is turned off in it"
		UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING, UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MECHANISM:
			return "the port is already forwarded, maybe to another computer"
		UPNP.UPNP_RESULT_NO_PORT_MAPS_AVAILABLE:
			return "it has no room for another forward"
	return "it answered with error %d" % r
