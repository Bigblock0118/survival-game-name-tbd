class_name CoopBench
extends RefCounted
## What the F10 report says about co-op (Block, question 2090, 2026-12-22):
## his run as a co-op host showed a 43 ms frame every 4 s that the report
## couldn't name, and nothing said it was a co-op run at all. A header line
## says solo, host or client, who is connected and each link's round trip;
## a line after the sweep gives the kilobytes a second ENet sent and received;
## and co-op's work is named in the frame breakdown (the FT_* parts).

## Parts of `_process` (FrameTimes), marked by NetSession, NetSync and RemotePlayers.
const FT_GATHER := "co-op: changes gathered (entities, chunks, players)"
const FT_STATE := "co-op: shared state checks (trails, grass, dams...)"
const FT_SEND := "co-op: sending (who gets what, packing)"
const FT_FAST := "co-op: positions and animals (15 a second)"
const FT_BODIES := "other players' bodies (RemotePlayers)"
## Work done between frames, when ENet hands over what arrived (the engine
## polls the connection before any node's `_process`): shown under the
## between-frames span, not as a part of `_process`.
const BETWEEN_PREFIX := "between: "
const FT_APPLIED := "between: co-op: changes applied (client)"
const FT_REQUESTS := "between: co-op: other players' requests and moves (host)"


## The report's co-op line: solo, host or client, the players connected and
## each link's round trip and packet loss (sampled once a second by NetSession).
static func line(net: NetSession) -> String:
	if net == null or not net.online():
		return "Co-op: none (a solo game)"
	var links: Array[String] = []
	for peer in net._link:
		var l: Dictionary = net._link[peer]
		var who := "the host"
		if net.mode == "host":
			var pid := int(net._peer_pid.get(peer, 0))
			who = str((net.authority.players.get(pid, {}) as Dictionary).get("name", "player %d" % pid))
		links.append("%s: round trip %d ms, loss %.1f%%" % [who, int(l["rtt"]), float(l["loss"])])
	var what := ""
	if net.mode == "host":
		what = "host, %d other player%s connected" % [net.client_count(), "" if net.client_count() == 1 else "s"]
	else:
		what = "client of a host (player %d), %d players in the world" % [net.local_pid, net.authority.players.size()]
	if links.is_empty():
		return "Co-op: %s" % what
	return "Co-op: %s (%s)" % [what, "; ".join(links)]


## Start counting ENet's traffic: what it counted before is dropped.
static func traffic_start(net: NetSession) -> void:
	var c := _connection(net)
	if c == null:
		return
	c.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	c.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)


## Kilobytes a second sent and received since `traffic_start`, over `seconds`
## ({"sent_kbs", "recv_kbs"}); {} when not online.
static func traffic(net: NetSession, seconds: float) -> Dictionary:
	var c := _connection(net)
	if c == null or seconds <= 0.0:
		return {}
	return {"sent_kbs": c.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) / 1024.0 / seconds,
		"recv_kbs": c.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA) / 1024.0 / seconds}


static func traffic_line(t: Dictionary) -> String:
	if t.is_empty():
		return ""
	return "  co-op traffic during the sweep: sent %.1f KB/s   received %.1f KB/s (every link, ENet's own count)" % [
		float(t["sent_kbs"]), float(t["recv_kbs"])]


static func _connection(net: NetSession) -> ENetConnection:
	if net == null or not net.online() or not net.is_inside_tree():
		return null
	var mp := net.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return null
	return mp.host
