extends RefCounted
## Smoke checks for a co-op game holding a long frame (Kyle and Block,
## 2026-12-28, test build 6): a joined game froze 63.8 s on an F6 jump that
## made far land, the host gave up on it at LINK_WAIT_MS, and the joined game,
## never told, played on alone. Now the side about to hold a long frame tells
## the other first (`NetSession.long_step_ahead`), which waits for it as it
## waits for a join. Called from the smoke test's co-op run once a client has
## joined (`joined`), with its host and client sessions on a real loopback
## link; `t` = the smoke test.


static func joined(t, hnet: NetSession, cnet: NetSession, nets: Array, apis: Array) -> void:
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var dbg := main_src.get_slice("func _debug_action(", 1).get_slice("\n\tmatch what:", 0)
	t.check(dbg.contains("if what.begins_with(\"to_\"):") and dbg.contains("net.long_step_ahead()"),
		"co-op: every F6 jump tells the other side first that this game is about to hold a long frame")
	var rr := main_src.get_slice("func _ready_regions(", 1).get_slice("\nfunc ", 0)
	t.check(rr.find("net.long_step_ahead()") >= 0 and rr.find("net.long_step_ahead()") < rr.find("WorldStart.ready_regions("),
		"co-op: land made at once while online (a far jump, a load, a longer view) tells the other side first (Kyle, pull request 1029)")
	var peer: int = hnet._peer_pid.keys()[0] if not hnet._peer_pid.is_empty() else 0
	if peer == 0:
		t.check(false, "co-op long step: the host has the client's link")
		return
	var hmp := hnet.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var hp := hmp.get_peer(peer)
	# The host's patience cut short, so a frozen client would be dropped
	# within the test: 1.5 s stands in for LINK_WAIT_MS.
	hp.set_timeout(0, 1500, 1500)
	hnet._joining.erase(peer)
	cnet._joining.erase(1)
	cnet.long_step_ahead()
	var client_api: SceneMultiplayer = apis[1]
	var host_api: SceneMultiplayer = apis[0]
	# The client holds one long frame: only the host runs, for twice that limit.
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3500:
		host_api.poll()
		hnet.poll(0.05)
		OS.delay_msec(10)
	var heard_busy := hnet._joining.has(peer) and int(hnet._joining[peer]) == 0
	t.check(heard_busy and cnet._joining.has(1), "co-op: told before a long frame, the host waits for the client as for a join (%s, %s)" % [str(hnet._joining.get(peer)), str(cnet._joining.get(1))])
	# The client runs again: the link is still up on both sides.
	t._coop_settle(nets, apis, 15)
	t.check(hnet._peer_pid.has(peer) and cnet.online() and cnet._joined and hmp.get_peer(peer) != null
		and hmp.get_peer(peer).get_state() == ENetPacketPeer.STATE_CONNECTED,
		"co-op: a client frozen past the host's patience keeps its link when it said so first")
	# The host goes back to its usual patience once the client has played a while again (`_settle`).
	t.check(int(hnet._joining.get(peer, -1)) > 0, "co-op: the host counts the client's play again once it moves (%s)" % str(hnet._joining.get(peer)))
	hnet._joining[peer] = Time.get_ticks_msec() - NetSession.SETTLE_MS - 1
	var settled: bool = t._coop_pump(nets, apis, func(): return not hnet._joining.has(peer), 3000)
	t.check(settled, "co-op: after SETTLE_MS of play the host waits LINK_WAIT_MS again")

	# The host about to hold a long frame tells its clients the same.
	cnet._joining.erase(1)
	hnet.long_step_ahead()
	var told: bool = t._coop_pump(nets, apis, func(): return cnet._joining.has(1), 3000)
	t.check(told and hnet._joining.has(peer), "co-op: a host about to hold a long frame tells its clients, who wait for it")
	# A client counts its settling time only while it hears the host: a host
	# frozen for longer than SETTLE_MS would otherwise be given up on.
	var now := Time.get_ticks_msec()
	cnet._joining[1] = now - NetSession.SETTLE_MS - 1
	cnet._heard_ms[1] = now - 5000
	cnet._poll_ms = now
	cnet._watch_link(0.016)
	t.check(cnet._joining.has(1) and int(cnet._joining[1]) >= now, "co-op: a client doesn't settle while the host is silent")
	cnet._joining[1] = Time.get_ticks_msec() - NetSession.SETTLE_MS - 1
	cnet._heard_ms[1] = Time.get_ticks_msec()
	cnet._poll_ms = Time.get_ticks_msec()
	cnet._watch_link(0.016)
	t.check(not cnet._joining.has(1), "co-op: and settles once it has heard the host through SETTLE_MS")
	# A long frame on the host counts a waiting link's play again from its
	# next word (Kyle, pull request 1029).
	var hnow := Time.get_ticks_msec()
	hnet._joining[peer] = hnow - 1000
	hnet._poll_ms = hnow - NetSession.LONG_FRAME_MS - 10
	hnet._watch_link(0.016)
	t.check(int(hnet._joining.get(peer, -1)) == 0, "co-op: a long frame on the host starts a waiting link's settling again")
	# Back as before for the rest of the co-op run.
	hnet._patient(peer)
	cnet._patient(1)
	client_api.poll()
