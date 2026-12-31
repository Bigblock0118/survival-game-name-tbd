class_name InviteMaker
extends Node
## Makes the host's co-op invite when its answers are in (Block, questions
## 2600 and 2601, 2026-12-23): it waits while the router is still being
## asked to open the port (UPnP), then, when the router gave no public
## address and this PC has no Tailscale one, looks the public IP up online
## (CoopInvite.LOOKUP_URL, once per hosting session, on the HTTPRequest's
## own thread), and hands the invite on with `made`.
##
## Copy invite asks for one (`ask`); hosting asks for one by itself once,
## where there is a clipboard to put it on (question 2601). The address
## looked up stays in memory for the session only: it is never saved or
## written to the log.

## The invite is ready: CoopInvite.build's dictionary, and whether hosting
## asked for it by itself (true) or the Copy invite button did (false).
signal made(invite: Dictionary, by_itself: bool)

const LOOKUP_TIMEOUT_S := 6.0

var net: NetSession
## Hosting makes an invite by itself (tests turn it off or on as they need).
var by_itself := true
## Only where there is a clipboard (tests set it false to check the rest).
var by_itself_needs_clipboard := true
## Tests answer the lookup themselves instead of asking online.
var fake_lookup := ""
var use_network := true

## This hosting session's public IP from the lookup ("" none or not asked).
var looked_up := ""
var _looked := false        # the lookup has answered (or failed) this session
var _looking := false       # the lookup is under way
var _want := ""             # "" nothing, "button" or "itself"
var _was_host := false
var _http: HTTPRequest = null


func setup(n: NetSession) -> void:
	net = n


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = LOOKUP_TIMEOUT_S
	add_child(_http)
	_http.request_completed.connect(_on_lookup)


## The Copy invite button: make one as soon as its answers are in.
func ask() -> void:
	if net != null and net.mode == "host":
		_want = "button"
		step()


## What the invite still waits for: "router", "lookup" or "".
func waiting_for() -> String:
	if net == null or net.mode != "host":
		return ""
	if net.router.state == "asking":
		return "router"
	if _looking:
		return "lookup"
	return ""


func _process(_delta: float) -> void:
	if net == null:
		return
	var hosting := net.mode == "host" and not net.via_steam   # a Steam session has no address to give
	if hosting and not _was_host:
		looked_up = ""
		_looked = false
		if by_itself and (CoopInvite.has_clipboard() or not by_itself_needs_clipboard):
			_want = "itself"
	elif not hosting and _was_host:
		_want = ""
		if _looking and _http != null:
			_http.cancel_request()
		_looking = false
	_was_host = hosting
	if _want != "":
		step()


## Make the invite when nothing is still to come in.
func step() -> void:
	if _want == "" or net == null or net.mode != "host":
		return
	if net.router.state == "asking" or _looking:
		return
	if not _looked and CoopInvite.needs_lookup(net.router.state, net.router.answer, CoopInvite.tailnet_addresses()):
		_lookup()
		if _looking:
			return
	var inv := CoopInvite.for_session(net, looked_up)
	var itself := _want == "itself"
	_want = ""
	made.emit(inv, itself)


func _lookup() -> void:
	if not use_network:
		looked_up = CoopInvite.read_lookup(200, fake_lookup)
		_looked = true
		return
	if _http == null or _http.request(CoopInvite.LOOKUP_URL) != OK:
		_looked = true
		return
	_looking = true


func _on_lookup(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_looking = false
	_looked = true
	looked_up = CoopInvite.read_lookup(code, body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS else ""
	step()
