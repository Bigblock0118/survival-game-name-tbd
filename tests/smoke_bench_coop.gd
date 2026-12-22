extends RefCounted
## Smoke checks for what the F10 report says about co-op (Block, question
## 2090, 2026-12-22): the co-op line (solo, host or client, each link's round
## trip), the traffic line, co-op's work named in the frame breakdown, and
## work done between frames kept out of `_process`'s parts. The whole report
## is checked by the boot test, which runs F10 solo. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- F10 report: co-op line and co-op parts (Q2090)")
	t.check(CoopBench.line(null) == "Co-op: none (a solo game)", "F10 says a solo game is solo")
	var net := NetSession.new()
	net.authority = t.authority
	t.check(CoopBench.line(net).begins_with("Co-op: none"), "a session that isn't hosting or joined counts as solo")
	net.mode = "host"
	net._peer_pid = {7: 99}
	net._link = {7: {"rtt": 34, "loss": 1.5}}
	var line := CoopBench.line(net)
	t.check(line.contains("host, 1 other player connected") and line.contains("round trip 34 ms, loss 1.5%"),
		"F10 says it ran as a host, how many are connected and each link's round trip (%s)" % line)
	net.mode = "client"
	net._link = {1: {"rtt": 80, "loss": 0.0}}
	line = CoopBench.line(net)
	t.check(line.contains("client of a host") and line.contains("the host: round trip 80 ms"), "and as a client, the link to the host (%s)" % line)
	t.check(CoopBench.traffic(null, 20.0).is_empty() and CoopBench.traffic(net, 20.0).is_empty() and CoopBench.traffic_line({}) == "",
		"no ENet connection, no traffic line")
	t.check(CoopBench.traffic_line({"sent_kbs": 2.5, "recv_kbs": 0.75}).contains("sent 2.5 KB/s   received 0.8 KB/s"),
		"the traffic line gives kilobytes a second each way")
	net.free()
	# The host's gathering marks its parts while F10 records.
	var sync := NetSync.new(t.world, t.entities, t.authority, t.clock)
	FrameTimes.start()
	sync.collect(Time.get_ticks_msec(), false)
	FrameTimes.next_frame()
	var keys: Array = []
	for p in FrameTimes.stop()["parts"]:
		keys.append(String(p[0]))
	t.check(keys.has(CoopBench.FT_GATHER) and keys.has(CoopBench.FT_STATE),
		"gathering co-op changes marks its parts for F10, the shared state checks apart (%s)" % str(keys))
	# Work ENet hands over between frames stays out of _process's parts.
	var tree := Benchmark._part_tree([["player", 2.0], [CoopBench.FT_APPLIED, 1.0], [CoopBench.FT_SEND, 0.5]])
	t.check(tree.size() == 2 and tree[0] == [0, "player", 2.0] and tree[1] == [0, CoopBench.FT_SEND, 0.5],
		"co-op work between frames is not listed as a part of _process (%s)" % str(tree))
