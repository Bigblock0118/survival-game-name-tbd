extends RefCounted
## Smoke checks for the Co-op panel's Copy invite button (asked for by Block,
## 2026-12-23): the invite names the best address the host knows (the
## router's public address, else Tailscale, else the home network one), puts
## the port after it unless it is 7777, says how to join, and the button
## shows only while hosting. Documentation addresses only (203.0.113.x,
## 192.168.1.x, 100.100.x.x): never a real one. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- Co-op: invite")
	_build(t)
	_panel(t)


static func _build(t) -> void:
	var lan := PackedStringArray(["192.168.1.20"])
	var tail := PackedStringArray(["100.100.1.2"])
	var none := PackedStringArray()
	var pub := CoopInvite.build(7777, "open", {"external": "203.0.113.5"}, lan, tail)
	t.check(pub["kind"] == "internet" and pub["address"] == "203.0.113.5" and str(pub["text"]).contains("Address: 203.0.113.5\n")
		and str(pub["text"]).contains("press Join") and str(pub["text"]).contains("save version %d" % SaveSystem.VERSION),
		"invite: the router's public address first, without the default port (%s)" % str(pub["text"]).replace("\n", " | "))
	var other := CoopInvite.build(7800, "open", {"external": "203.0.113.5"}, lan, none)
	t.check(other["address"] == "203.0.113.5:7800", "invite: another port goes after the address (%s)" % other["address"])
	var cgnat := CoopInvite.build(7777, "open", {"external": "100.70.0.9"}, lan, none)
	t.check(cgnat["kind"] == "lan" and cgnat["address"] == "192.168.1.20" and str(cgnat["note"]).contains("public IP")
		and str(cgnat["text"]).contains("only on my network"),
		"invite: a router behind a shared address isn't invited with; the home address is, and the note says so")
	var ts := CoopInvite.build(7777, "none", {}, lan, tail)
	t.check(ts["kind"] == "tailscale" and ts["address"] == "100.100.1.2" and str(ts["text"]).contains("Tailscale"),
		"invite: with no router answer, a Tailscale address before the home one")
	var off := CoopInvite.build(7790, "", {}, lan, none)
	t.check(off["kind"] == "lan" and off["address"] == "192.168.1.20:7790" and str(off["note"]).contains("UDP port 7790"),
		"invite: UPnP off gives the home address and how to swap in the public one (%s)" % off["note"])
	var bare := CoopInvite.build(7777, "", {}, none, none)
	t.check(bare["kind"] == "none" and bare["address"] == "YOUR-IP" and str(bare["note"]).contains("YOUR-IP"),
		"invite: no address known leaves a place for it and says so")
	t.check(CoopInvite.with_port("2001:db8::1", 7800) == "[2001:db8::1]:7800", "invite: an IPv6 address goes in brackets before its port")


## The button: hidden solo and joined, shown hosting; pressing it builds the
## invite and the panel says which address it used.
static func _panel(t) -> void:
	var net := NetSession.new()
	net.authority = ReplicaAuthority.new()
	var p := CoopPanel.new()
	p.persist = false
	p.setup(net, {"name": "Ada", "address": "", "port": 7777, "upnp": true})
	p.refresh()
	t.check(not p._invite_btn.visible, "invite: no Copy invite button while playing solo")
	net.mode = "client"
	p.refresh()
	t.check(not p._invite_btn.visible, "invite: none for a player who joined")
	net.mode = "host"
	net.net_port = 7777
	net.lan_addresses = PackedStringArray(["192.168.1.20"])
	net.router.state = "open"
	net.router.answer = {"external": "203.0.113.5"}
	p.refresh()
	t.check(p._invite_btn.visible, "invite: the host has a Copy invite button")
	p._invite_btn.pressed.emit()
	t.check(p.invite_text.contains("Address: 203.0.113.5\n") and p._state.text.contains("nvite"),
		"invite: pressing it makes the invite and the panel says so (%s)" % p._state.text.replace("\n", " | "))
	net.mode = ""
	p.refresh()
	t.check(not p._invite_btn.visible and not p._state.text.contains("nvite"), "invite: stopping hosting hides it and its line")
	net.router.state = ""
	p.free()
	net.authority.free()
	net.free()
