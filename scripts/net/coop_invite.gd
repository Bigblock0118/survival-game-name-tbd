class_name CoopInvite
extends RefCounted
## The Co-op panel's Copy invite button (asked for by Block, 2026-12-23): while
## hosting, it puts a short invite on the clipboard for the host to paste to
## friends, with the address and port to type and how to join.
##
## The address is the best one the game knows, built on the host's PC only
## (never written anywhere else): the router's internet address when UPnP
## opened the port and that address is a public one; else this PC's
## Tailscale address (100.64/10) when it has one; else its home network
## address, which works only in the same house. The game never asks an
## outside service for the public IP, so without UPnP the panel says the
## invite has a home address and how to swap in the public one.


## Which address to invite with: {"address", "kind", "text", "note"}.
## `kind` is "internet", "tailscale", "lan" or "none" (no address known).
## `st` and `res` are RouterPort's state and answer; `lan` and `tailnet`
## this PC's home network and Tailscale addresses.
static func build(port: int, st: String, res: Dictionary, lan: PackedStringArray, tailnet: PackedStringArray) -> Dictionary:
	var ext := str(res.get("external", ""))
	var addr := ""
	var k := "none"
	if st == "open" and ext != "" and JoinHelp.kind(ext) == "internet":
		addr = ext
		k = "internet"
	elif not tailnet.is_empty():
		addr = tailnet[0]
		k = "tailscale"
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
	lines.append("We both need the same build of the game (save version %d)." % SaveSystem.VERSION)
	return {"address": shown, "kind": k, "text": "\n".join(lines), "note": note(k, port)}


## The address as typed in Host address: the port after it unless it is the
## default one (an IPv6 address goes in brackets first).
static func with_port(addr: String, port: int) -> String:
	if port == NetSession.DEFAULT_PORT:
		return addr
	if addr.contains(":"):
		return "[%s]:%d" % [addr, port]
	return "%s:%d" % [addr, port]


## The panel's line after copying, for the kind of address used.
static func note(k: String, port: int) -> String:
	match k:
		"internet":
			return "Invite copied: paste it to your friends."
		"tailscale":
			return "Invite copied with your Tailscale address: friends need Tailscale on and in your network."
		"lan":
			return "Invite copied with your home network address, which works only for players in your house. Your router didn't give your public IP (turn on UPnP above, or look it up by searching \"what is my IP\"): for players over the internet, put it in place of the address and forward UDP port %d on your router to this PC." % port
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
static func for_session(net: NetSession) -> Dictionary:
	return build(net.net_port, net.router.state, net.router.answer, net.lan_addresses, tailnet_addresses())


## Put `text` on the clipboard; false where there is none (headless runs).
static func copy(text: String) -> bool:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return false
	DisplayServer.clipboard_set(text)
	return true
