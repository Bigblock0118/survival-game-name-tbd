class_name JoinHelp
extends RefCounted
## Words for co-op connection trouble (Kyle's "could not connect", 2026-12-22):
## a failed join says what to check for the kind of address typed, and the
## host is told its address on its own network and that the port is UDP and
## must be forwarded for players over the internet. Words only: how the game
## connects is NetSession's and is not changed here.


## What kind of address `address` is: "self" (this computer), "lan" (a home
## network address), "shared" (100.64/10: a Tailscale address or an internet
## provider's shared address), "port" (a port typed into the address),
## "blank", or "internet" (anything else, a public IP or a name).
static func kind(address: String) -> String:
	var a := address.strip_edges().to_lower()
	if a == "":
		return "blank"
	if a == "localhost" or a == "::1" or a.begins_with("127."):
		return "self"
	if a.count(":") == 1 and a.get_slice(":", 1).is_valid_int():
		return "port"
	if not a.is_valid_ip_address():
		return "internet"
	if a.begins_with("10.") or a.begins_with("192.168.") or a.begins_with("169.254."):
		return "lan"
	var parts := a.split(".")
	if parts.size() == 4:
		var p0 := int(parts[0])
		var p1 := int(parts[1])
		if p0 == 172 and p1 >= 16 and p1 <= 31:
			return "lan"
		if p0 == 100 and p1 >= 64 and p1 <= 127:
			return "shared"
	return "internet"


## The message when no answer came from `address`:`port`.
static func failed(address: String, port: int) -> String:
	var head := "Could not connect to %s:%d: no answer from the host." % [address, port]
	match kind(address):
		"blank":
			return "No host address was given: type the host's IP address."
		"self":
			return head + " That address is this computer: type the host's IP address instead."
		"port":
			return head + " Type only the IP address in Host address and the port in the Port box."
		"lan":
			return head + " That is a home network address: it works only on the host's own network. Over the internet use the host's public IP, with UDP port %d forwarded on the host's router." % port
		"shared":
			return head + " Check that the host pressed Host this game, that you are both signed in to Tailscale, and that the host's firewall lets the game take UDP port %d." % port
	return head + " Check that the host pressed Host this game, that UDP port %d (not TCP) is forwarded on the host's router to their PC, and that the host's Windows Firewall lets the game take it." % port


## This computer's addresses on its own network (IPv4, no loopback), for
## the host to read out to players in the same house.
static func lan_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for ip in IP.get_local_addresses():
		if kind(ip) == "lan" and not ip.begins_with("169.254."):
			out.append(ip)
	out.sort()
	return out


## The line the host sees once hosting on `port`.
static func hosting(port: int, lan: PackedStringArray) -> String:
	var here := ""
	if not lan.is_empty():
		here = "Players in your home join with %s." % " or ".join(lan)
	var to_pc := " to this PC"
	if not lan.is_empty():
		to_pc = " to " + lan[0]
	var line := "Hosting on UDP port %d. %s Over the internet they join with your public IP, after you forward UDP port %d on your router%s." % [
		port, here, port, to_pc]
	return line.replace(".  ", ". ")
