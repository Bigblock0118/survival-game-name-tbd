extends RefCounted
## Smoke checks for the Co-op panel's Copy invite button (asked for by Block,
## 2026-12-23): the invite names the best address the host knows (the
## router's public address, else Tailscale, else the public IP looked up
## online (question 2600), else the home network one), puts the port after
## it unless it is 7777, says how to join, and the button shows only while
## hosting; hosting makes one by itself once (question 2601). No network:
## the lookup's answer is made up. Documentation addresses only (203.0.113.x,
## 192.168.1.x, 100.100.x.x): never a real one. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- Co-op: invite")
	_build(t)
	_lookup(t)
	_maker(t)
	_panel(t)
	_build_id(t)


static func _build(t) -> void:
	var lan := PackedStringArray(["192.168.1.20"])
	var tail := PackedStringArray(["100.100.1.2"])
	var none := PackedStringArray()
	var pub := CoopInvite.build(7777, "open", {"external": "203.0.113.5"}, lan, tail)
	t.check(pub["kind"] == "internet" and pub["address"] == "203.0.113.5" and str(pub["text"]).contains("Address: 203.0.113.5\n")
		and str(pub["text"]).contains("press Join") and str(pub["text"]).contains("save version %d" % SaveSystem.VERSION)
		and str(pub["text"]).contains("build %s" % CoopBuild.label()),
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


## Question 2600: when the public IP is looked up, and what is taken from
## the answer.
static func _lookup(t) -> void:
	var lan := PackedStringArray(["192.168.1.20"])
	var tail := PackedStringArray(["100.100.1.2"])
	var none := PackedStringArray()
	var pub := {"external": "203.0.113.5"}
	t.check(not CoopInvite.needs_lookup("open", pub, none) and not CoopInvite.needs_lookup("none", {}, tail)
		and not CoopInvite.needs_lookup("open", {"external": "100.70.0.9"}, none),
		"invite lookup: not when the router gave a public address, a Tailscale address is there, or the router sits behind a shared one")
	t.check(CoopInvite.needs_lookup("none", {}, none) and CoopInvite.needs_lookup("refused", {"result": 1}, none)
		and CoopInvite.needs_lookup("", {}, none) and CoopInvite.needs_lookup("open", {}, none),
		"invite lookup: when no router answered, it refused, UPnP is off or it gave no address")
	t.check(CoopInvite.read_lookup(200, "203.0.113.9\n") == "203.0.113.9" and CoopInvite.read_lookup(500, "203.0.113.9") == ""
		and CoopInvite.read_lookup(200, "<html>busy</html>") == "" and CoopInvite.read_lookup(200, "192.168.1.1") == "",
		"invite lookup: only a public address answered with 200 is taken")
	var got := CoopInvite.build(7777, "none", {}, lan, none, "203.0.113.9")
	t.check(got["kind"] == "looked_up" and got["address"] == "203.0.113.9" and str(got["note"]).contains("forwarded"),
		"invite lookup: the address looked up comes before the home one, and the note says to forward the port (%s)" % got["note"])
	var opened := CoopInvite.build(7777, "open", {}, lan, none, "203.0.113.9")
	t.check(opened["kind"] == "looked_up" and not str(opened["note"]).contains("forwarded"),
		"invite lookup: no forwarding line when the router opened the port but didn't give its address")
	t.check(CoopInvite.build(7777, "none", {}, lan, tail, "203.0.113.9")["kind"] == "tailscale"
		and CoopInvite.build(7777, "open", pub, lan, none, "203.0.113.9")["address"] == "203.0.113.5",
		"invite lookup: the router's address and a Tailscale one still come first")


## InviteMaker waits for the router, looks up once, and makes one invite by
## itself when hosting starts (question 2601).
static func _maker(t) -> void:
	var net := NetSession.new()
	var m := InviteMaker.new()
	m.setup(net)
	m.use_network = false
	m.fake_lookup = "203.0.113.9"
	m.by_itself_needs_clipboard = false
	var made := []
	m.made.connect(func(inv, itself): made.append([inv, itself]))
	net.net_port = 7777
	net.lan_addresses = PackedStringArray(["192.168.1.20"])
	net.router.state = "asking"
	m._process(0.0)
	t.check(made.is_empty(), "invite maker: nothing while playing solo")
	net.mode = "host"
	m._process(0.0)
	t.check(made.is_empty() and m.waiting_for() == "router", "invite maker: hosting waits while the router is being asked")
	net.router.state = "none"
	m._process(0.0)
	var ok: bool = made.size() == 1 and made[0][1] == true
	if ok and CoopInvite.tailnet_addresses().is_empty():   # a test machine on Tailscale invites with that
		ok = str(made[0][0]["address"]) == "203.0.113.9"
	t.check(ok, "invite maker: once the router answered, hosting makes one invite by itself with the address looked up (%s)" % str(made))
	m._process(0.0)
	m.fake_lookup = "203.0.113.10"
	m.ask()
	t.check(made.size() == 2 and made[1][1] == false and made[1][0]["address"] == made[0][0]["address"],
		"invite maker: one by itself only, and the button makes another without looking up again")
	net.mode = ""
	m._process(0.0)
	net.mode = "host"
	m.by_itself = false
	m._process(0.0)
	t.check(made.size() == 2 and m.looked_up == "", "invite maker: a new hosting session forgets the address looked up")
	net.router.state = ""
	m.free()
	net.free()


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


## Question 3025: the build shown in the invite and checked by the host
## before it sends its world (`CoopBuild`).
static func _build_id(t) -> void:
	var own := CoopBuild.info()
	var p := str(own["data"])
	t.check(p.length() == 8 and p.is_valid_hex_number() and CoopBuild.data_print() == p
		and CoopBuild.data_print_of(CoopBuild.DATA_DIR) == p,
		"build: the game data fingerprint is 8 hex characters and the same each time (%s)" % p)
	var dir := "user://smoke_coop_build"
	DirAccess.make_dir_recursive_absolute(dir)
	_write(dir + "/a.json", "{\n  \"stick\": 1\n}\n")
	_write(dir + "/b.json", "[1, 2]\n")
	_write(dir + "/notes.txt", "not hashed")
	var lf := CoopBuild.data_print_of(dir)
	_write(dir + "/a.json", "{\r\n  \"stick\": 1\r\n}\r\n")
	var crlf := CoopBuild.data_print_of(dir)
	_write(dir + "/notes.txt", "changed, still not hashed")
	var txt := CoopBuild.data_print_of(dir)
	_write(dir + "/b.json", "[1, 2, 3]\n")
	var changed := CoopBuild.data_print_of(dir)
	t.check(lf == crlf and lf == txt and changed != lf,
		"build: Windows line ends and other files don't change the fingerprint; a changed data file does (%s %s %s %s)" % [lf, crlf, txt, changed])
	# The per-feature folders (`DataParts`) count too: a part that is added,
	# changed, or only differs by CRLF or in a folder the game doesn't merge.
	var base := CoopBuild.data_print_of(dir)
	var part_names: Array[String] = ["items/salt.json", "guide/salt.json", "textures/salt.json"]
	var seen := {base: true}
	var parts_ok := true
	for rel in part_names:
		var sub := rel.get_base_dir()
		DirAccess.make_dir_recursive_absolute(dir + "/" + sub)
		_write(dir + "/" + rel, "{\n  \"_about\": \"one\"\n}\n")
		var added := CoopBuild.data_print_of(dir)
		_write(dir + "/" + rel, "{\r\n  \"_about\": \"one\"\r\n}\r\n")
		var added_crlf := CoopBuild.data_print_of(dir)
		_write(dir + "/" + rel, "{\n  \"_about\": \"two\"\n}\n")
		var edited := CoopBuild.data_print_of(dir)
		parts_ok = parts_ok and not seen.has(added) and added == added_crlf and edited != added
		seen[added] = true
		seen[edited] = true
	DirAccess.make_dir_recursive_absolute(dir + "/other")
	var before_other := CoopBuild.data_print_of(dir)
	_write(dir + "/other/x.json", "{}\n")
	_write(dir + "/items/notes.txt", "not hashed")
	var after_other := CoopBuild.data_print_of(dir)
	t.check(parts_ok and before_other == after_other,
		"build: a data/items, data/guide or data/textures file changes the fingerprint (added or edited), other folders and non-json files don't")
	for sub in ["items", "guide", "textures", "other"]:
		for f in DirAccess.get_files_at(dir + "/" + sub):
			DirAccess.remove_absolute(dir + "/" + sub + "/" + f)
		DirAccess.remove_absolute(dir + "/" + sub)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	var host :={"commit": "abc1234", "data": "1a2b3c4d"}
	t.check(CoopBuild.refusal(NetSession.PROTOCOL, SaveSystem.VERSION, {"commit": "9f9f9f9", "data": "1a2b3c4d"}, host) == "",
		"build: the same game data joins even from another commit (exact commits aren't required)")
	var data_why := CoopBuild.refusal(NetSession.PROTOCOL, SaveSystem.VERSION, {"commit": "", "data": "deadbeef"}, host)
	t.check(data_why.contains("game data is different") and data_why.contains("abc1234, game data 1a2b3c4d")
		and data_why.contains("unknown commit, game data deadbeef"),
		"build: different game data is refused, naming both builds (%s)" % data_why)
	var old_why := CoopBuild.refusal(NetSession.PROTOCOL - 1, SaveSystem.VERSION, {}, host)
	var save_why := CoopBuild.refusal(NetSession.PROTOCOL, SaveSystem.VERSION - 1, host, host)
	t.check(old_why.contains("different version") and save_why.contains("save version %d, yours %d" % [SaveSystem.VERSION, SaveSystem.VERSION - 1])
		and save_why.contains("abc1234"),
		"build: an older protocol or another save version is refused with the host's build (%s)" % save_why)
	t.check(CoopBuild.refusal(NetSession.PROTOCOL, SaveSystem.VERSION, own) == "", "build: this copy joins itself")


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
