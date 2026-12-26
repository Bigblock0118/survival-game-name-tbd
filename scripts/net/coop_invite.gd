class_name CoopInvite
extends RefCounted
## The Co-op panel's Copy invite button (asked for by Block, 2026-12-23): while
## hosting, it puts a short invite on the clipboard for the host to paste to
## friends, with the address and port to type and how to join. Hosting copies
## it once by itself too (question 2601; `InviteMaker` waits for the answers).
##
## The address is the best one the game knows, built on the host's PC only
## (never written to a file or the log): the router's internet address when
## UPnP opened the port and that address is a public one; else this PC's
## Tailscale address (100.64/10) when it has one; else the public IP looked
## up online (question 2600, `LOOKUP_URL`); else its home network address,
## which works only in the same house.

## Where the public IP is looked up when the router didn't give one (Block,
## question 2600, 2026-12-23): answers with the address alone, as text.
const LOOKUP_URL := "https://api.ipify.org"


## Which address to invite with: {"address", "kind", "text", "note"}.
## `kind` is "internet" (the router's), "tailscale", "looked_up" (the public
## IP from LOOKUP_URL), "lan" or "none" (no address known). `st` and `res`
## are RouterPort's state and answer; `lan` and `tailnet` this PC's home
## network and Tailscale addresses; `looked_up` the public IP looked up.
## `with_password`: the host set a join password; the invite says so but
## never holds it (it is often pasted where others read).
static func build(port: int, st: String, res: Dictionary, lan: PackedStringArray, tailnet: PackedStringArray, looked_up := "", with_password := false) -> Dictionary:
	var addr := ""
	var k := "none"
	if router_public(st, res):
		addr = str(res.get("external", ""))
		k = "internet"
	elif not tailnet.is_empty():
		addr = tailnet[0]
		k = "tailscale"
	elif JoinHelp.kind(looked_up) == "internet":
		addr = looked_up
		k = "looked_up"
	elif not lan.is_empty():
		addr = lan[0]
		k = "lan"
	var shown := with_port(addr if addr != "" else "YOUR-IP", port)
	var lines := PackedStringArray()
	lines.append("Join my Stone and Embers game!")
	lines.append("Address: %s" % shown)
	lines.append("In the game: Join a co-op game on the start screen (or Esc, Co-op...), type the address in Host address and press Join.")
	match k:
		"tailscale":
			lines.append("This is a Tailscale address (Tailscale is a free private network app): you need it on, signed in to my network.")
		"lan":
			lines.append("This is my home network address: it works only on my network.")
	if with_password:
		lines.append("The game has a password: I'll send it to you on its own. Type it in Password before you press Join.")
	lines.append("We both need the same build of the game (save version %d; build %s)." % [SaveSystem.VERSION, CoopBuild.label()])
	return {"address": shown, "kind": k, "text": "\n".join(lines), "note": note(k, port, st == "open")}


## True when UPnP opened the port and the router gave a public address.
static func router_public(st: String, res: Dictionary) -> bool:
	var ext := str(res.get("external", ""))
	return st == "open" and ext != "" and JoinHelp.kind(ext) == "internet"


## True when the invite would be better with the public IP looked up online:
## the router gave none and this PC has no Tailscale address. Not when the
## router opened the port but its own address is a shared or home one: the
## address looked up then belongs to the provider's shared router, which
## players can't reach.
static func needs_lookup(st: String, res: Dictionary, tailnet: PackedStringArray) -> bool:
	if router_public(st, res) or not tailnet.is_empty():
		return false
	var ext := str(res.get("external", ""))
	return not (st == "open" and ext != "")


## The public IP in LOOKUP_URL's answer, or "" when it isn't one.
static func read_lookup(code: int, body: String) -> String:
	var a := body.strip_edges()
	if code != 200 or a.length() > 45 or not a.is_valid_ip_address() or JoinHelp.kind(a) != "internet":
		return ""
	return a


## The address as typed in Host address: the port after it unless it is the
## default one (an IPv6 address goes in brackets first).
static func with_port(addr: String, port: int) -> String:
	if port == NetSession.DEFAULT_PORT:
		return addr
	if addr.contains(":"):
		return "[%s]:%d" % [addr, port]
	return "%s:%d" % [addr, port]


## The panel's line after copying, for the kind of address used.
static func note(k: String, port: int, opened := false) -> String:
	match k:
		"internet":
			return "Invite copied: paste it to your friends."
		"looked_up":
			if opened:
				return "Invite copied with your public IP, looked up online: paste it to your friends."
			return "Invite copied with your public IP, looked up online. Players over the internet can join once UDP port %d is forwarded on your router to this PC (the router didn't open it itself)." % port
		"tailscale":
			return "Invite copied with your Tailscale address: friends need Tailscale on and in your network."
		"lan":
			return "Invite copied with your home network address, which works only for players in your house. Your public IP couldn't be found (by the router or online): for players over the internet, look it up by searching \"what is my IP\", put it in place of the address and forward UDP port %d on your router to this PC." % port
	return "Invite copied, but this PC has no network address the game can see: put your IP address in place of YOUR-IP."


## This PC's Tailscale addresses (100.64/10), sorted.
static func tailnet_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for ip in IP.get_local_addresses():
		if JoinHelp.kind(ip) == "shared":
			out.append(ip)
	out.sort()
	return out


## The invite for a hosting session, from what it knows now.
static func for_session(net: NetSession, looked_up := "") -> Dictionary:
	return build(net.net_port, net.router.state, net.router.answer, net.lan_addresses, tailnet_addresses(), looked_up, net.guard.has_password())


## True where there is a clipboard (not in headless runs).
static func has_clipboard() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)


## Put `text` on the clipboard; false where there is none (headless runs).
static func copy(text: String) -> bool:
	if not has_clipboard():
		return false
	DisplayServer.clipboard_set(text)
	return true
