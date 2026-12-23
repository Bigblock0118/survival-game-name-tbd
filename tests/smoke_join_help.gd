extends RefCounted
## Smoke checks for the co-op connection words (JoinHelp; Kyle's "could not
## connect", 2026-12-22): a failed join says what to check for the address
## typed, and the host is told its home network address and that the port is
## UDP. Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Co-op: connection help words")
	var kinds := {"127.0.0.1": "self", "localhost": "self", "": "blank", "192.168.1.20": "lan",
		"10.0.0.5": "lan", "172.20.1.1": "lan", "172.32.1.1": "internet", "100.101.5.6": "shared",
		"203.0.113.5": "internet", "203.0.113.5:7777": "port", "example.org": "internet"}
	var wrong := []
	for a in kinds:
		if JoinHelp.kind(a) != kinds[a]:
			wrong.append("%s -> %s" % [a, JoinHelp.kind(a)])
	t.check(wrong.is_empty(), "join help: addresses sorted by kind (%s)" % str(wrong))
	var msg := JoinHelp.failed("203.0.113.5", 7777)
	t.check(msg.contains("203.0.113.5:7777") and msg.contains("UDP port 7777") and msg.contains("forwarded") and msg.contains("Firewall"),
		"join help: a public address that gets no answer names the host, the forwarded UDP port and the firewall")
	t.check(JoinHelp.failed("127.0.0.1", 7777).contains("this computer"), "join help: 127.0.0.1 is called this computer")
	t.check(JoinHelp.failed("192.168.1.20", 7777).contains("public IP"), "join help: a home network address says to use the public IP over the internet")
	t.check(JoinHelp.failed("203.0.113.5:99999", 7777).contains("after the colon is the port"), "join help: a port that can't be one says what the number after the colon must be")
	var line := JoinHelp.hosting(7777, PackedStringArray(["192.168.1.23"]))
	t.check(line.contains("UDP port 7777") and line.contains("192.168.1.23") and not line.contains("  "),
		"join help: the hosting line names UDP, the port and the home address (%s)" % line)
	t.check(not JoinHelp.hosting(7777, PackedStringArray()).contains("  "), "join help: the hosting line reads cleanly with no home address")
	var lan := JoinHelp.lan_addresses()
	var bad := []
	for ip in lan:
		if JoinHelp.kind(ip) != "lan":
			bad.append(ip)
	t.check(bad.is_empty(), "join help: this computer's listed addresses are all home network ones (%s)" % str(lan))
