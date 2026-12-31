class_name NetSession
extends Node
## Co-op transport for the M6 Stone Age playtest: a listen server over ENet
## (Godot's high-level multiplayer), or over Steam's relay when a friend is
## invited through Steam (SteamLink; a session is one or the other). The host plays as player 1 and runs the
## only real GameAuthority; clients run a ReplicaAuthority that forwards every
## request_* here, and receive the world as deltas from NetSync.
##
## Player ids are not ENet peer ids: a client says its name when it joins, and
## the host gives that name the same player id every time (NetSync.join_player),
## so a player who drops and rejoins gets their character back.
##
## Must sit at the same node path on host and clients (Main/Net), because
## RPCs are addressed by path.

signal status(text: String)
## Client: the host accepted us as `pid` and the world is loaded.
signal connected   # a client reached its host, whose world is on its way
signal joined(pid: int)
## Client: the connection is gone (refused, lost or closed).
signal left(reason: String)
## Client: the host's answer to a forwarded call.
signal result_arrived(method: String, args: Array, res: Dictionary)
## Host and clients: another player did something visible (a swing, a scoop,
## a strike on a workpiece...): main plays their swing and its sounds.
signal acted(pid: int, method: String, res: Dictionary, target: Dictionary)
## Host and clients: the host paused or resumed the world for everyone.
signal world_pause_changed(paused: bool, by: String)
## Client: the host moved us back down (flying with the world's cheats off).
signal put_back(pos: Vector3)

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 3          # 2-4 players with the host
const PROTOCOL := 14            # 14: a message too big for Steam goes in pieces (_h_part); 13: where each player looks up or down goes with their position (LookPitch); 12: the host's cheats switch, and a flying joined player put back (_h_put_back); 11: request_map_sign carries the waypoint tick; 10: request_guard (a shield raised; Guard); 9: a long step ahead is told to the other side (_c_busy, _h_busy); 8: hello carries the join password and player key (JoinGuard); 7: request_hold_e (pot bellows pumped by holding E); 6: guarded trade rows; 5: guarded storage transfers; 4: hello carries the build (CoopBuild, question 3025); 3: woodpile row key instead of item ID; 2: shared state changes (question 1604)
const TICK_S := 0.1             # reliable deltas, 10 per second
const FAST_S := 1.0 / 15.0      # positions and animals, 15 per second
const CLIENT_RATE_SLACK := 0.75   # see GameAuthority._rate_ok
## Calls the other players see as a motion of the body (ActionMotions; and
## hear, for swings and scoops at a target).
const ACTIONS := ["request_swing", "request_scoop", "request_place", "request_throw", "request_throw_ready", "request_thrust",
	"request_craft_strike", "request_craft_weave", "request_map_stroke",
	"request_map_touch", "request_spin", "request_wheel_spin", "request_grind", "request_eat", "request_drink", "request_emote", "request_take_up", "request_hold_e", "request_haul_line", "request_fish", "request_farm_work"]

var world: VoxelWorld
var entities: EntityManager
var authority: GameAuthority
var clock: GameClock
var spawn_point := Vector3.ZERO
var _hellos: Dictionary = {}   # host: peer -> a held hello's arguments, answered once the land where the joiner stands is made (Arrivals)
var sync: NetSync
var interest := NetInterest.new()   # host: what each client gets now, and what waits until it comes near

var mode := ""                  # "", "host" or "client"
var local_pid := 1
var player_name := "Player"
## The host paused the world for everyone (Block, question 88). Not saved.
var world_paused := false
var paused_by := ""
var _peer_pid := {}             # host: ENet peer id -> player id (joined peers only)
var _ignore_moves_until := {}   # host: pid -> msec (after a respawn)
var _flight := {}   # host: pid -> what FlightGuard has seen of them
var _tick := 0.0
var _fast := 0.0
var _pending := []              # client: [method, args] waiting for an answer, in order
var _joined := false            # client: the host's world has arrived
var _address := ""
var net_port := DEFAULT_PORT   # the port hosted on or joined
## The Steam link when this copy has Steam on (SteamLink), else null.
var steam: SteamLink
## This session's link is Steam's: hosting for invited friends, or joined by invite.
var via_steam := false
var part_bytes := SteamLink.PART_BYTES   # tests cut it small
var _parts := PackedByteArray()          # client: pieces of a big message so far (_h_part)
var _lobby_by := 0                       # client: msec by which the lobby must have answered
const LOBBY_WAIT_MS := 30000
## Host: this computer's addresses on its own network (JoinHelp), read once
## when hosting starts, for the Co-op panel.
var lan_addresses := PackedStringArray()
## Host: the port forward asked of the home router (UPnP; Block, question
## 2080), when hosting with the switch on.
var router := RouterPort.new()
## Host: the join password and whose character is whose (JoinGuard, Block,
## 2026-12-25), new each time hosting starts.
var guard := JoinGuard.new()
## Client: the password typed to join ("" for none), and this copy's player
## key ("" reads JoinGuard.my_key; tests give each client its own).
var join_password := ""
var player_key := ""
## Why a link dropped (playtest reports, 2026-12-20): when each side last heard
## from the other, the longest frames here, and ENet's round trip and loss,
## printed with the drop. Real time on purpose: this is about the connection,
## not the game.
const LINK_WAIT_MS := 60000     # no answer for this long drops a link (ENet's own is about 5 s)
const JOIN_WAIT_MS := 300000    # the same while a client makes the host's world: one frame of 40 s on Kyle's PC (2026-12-22), longer on a slow one
const LONG_FRAME_MS := 1000     # a frame this long is logged while online
const WORST_KEEP_MS := 30000    # how far back the drop report looks for long frames
var _joining := {}              # ENet peer id -> msec it began playing (0: still making the host's world): its link waits JOIN_WAIT_MS
const SETTLE_MS := 30000        # playing this long before a link goes back to LINK_WAIT_MS
var _heard_ms := {}             # host: ENet peer id -> msec; client: 1 -> msec
var _link := {}                 # ENet peer id -> {"rtt": ms, "loss": %} (sampled)
var _link_t := 0.0
var _poll_ms := 0               # msec of the last poll while online
var _frames := []               # [msec when, frame ms] of frames over 100 ms, last WORST_KEEP_MS


func setup(w: VoxelWorld, e: EntityManager, a: GameAuthority, c: GameClock) -> void:
	world = w
	entities = e
	authority = a
	clock = c
	sync = NetSync.new(w, e, a, c)
	steam = SteamLink.current()
	_connect_once(a.chat_said, _on_chat_said)


func online() -> bool:
	return mode != ""


func is_client() -> bool:
	return mode == "client"


func client_count() -> int:
	return _peer_pid.size()


## Names of everyone connected, host first.
func roster() -> Array:
	var out := []
	for pid in authority.players:
		out.append([pid, str(authority.players[pid].get("name", "Host" if pid == 1 else "Player %d" % pid))])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out


# --------------------------------------------------------------------------
# Starting and stopping
# --------------------------------------------------------------------------

## `open_port`: ask the home router to forward the port (RouterPort, on a
## thread); its answer comes as a status message and in the Co-op panel.
## `password`: joiners must type it too ("" lets anyone join; JoinGuard).
## `through_steam`: friends are invited through Steam instead (no address,
## port or router), when this copy has Steam on.
func host(port := DEFAULT_PORT, host_name := "Host", open_port := false, password := "", through_steam := false) -> Error:
	if online():
		return ERR_ALREADY_IN_USE
	via_steam = through_steam and steam != null
	var peer: MultiplayerPeer
	if via_steam:
		peer = steam.host_peer()
		if peer == null:
			via_steam = false
			_say("Could not host through Steam.")
			return ERR_CANT_CREATE
	else:
		var enet := ENetMultiplayerPeer.new()
		var err := enet.create_server(port, MAX_CLIENTS)
		if err != OK:
			_say("Could not host on port %d (error %d)." % [port, err])
			return err
		peer = enet
	multiplayer.multiplayer_peer = peer
	_connect_once(multiplayer.peer_connected, _on_peer_connected)
	_connect_once(multiplayer.peer_disconnected, _on_peer_disconnected)
	mode = "host"
	local_pid = 1
	ClientDebug.set_allowed(authority, false)   # joined players get no debug tools until the host allows them
	guard = JoinGuard.new()
	guard.set_password(password)
	authority.players[1]["name"] = host_name
	NetSync.park_absent(authority, [1])
	sync.start()
	net_port = port
	if via_steam:
		lan_addresses = PackedStringArray()
		steam.set_link_wait(LINK_WAIT_MS)
		_connect_once(steam.lobby_ready, _on_lobby_ready)
		steam.create_lobby(MAX_CLIENTS + 1)
		return OK
	lan_addresses = JoinHelp.lan_addresses()
	_say(JoinHelp.hosting(port, lan_addresses))
	if open_port:
		router.start(port)
		_say(router.text())
	return OK


func _on_lobby_ready(ok: bool) -> void:
	if mode != "host" or not via_steam:
		return
	_say("Hosting through Steam. Esc → Co-op... → Invite Steam friend." if ok else \
		"Steam could not open a room for friends: stop hosting and try again.")


## Join through an accepted Steam invite: into its lobby first, then the
## link to its owner (`_on_lobby_entered`).
func join_steam(lobby: int, p_name := "Player", password := "") -> Error:
	if online():
		return ERR_ALREADY_IN_USE
	if steam == null:
		var why := "Steam isn't running, so the invite can't be joined."
		_say(why)
		left.emit(why)
		return ERR_UNAVAILABLE
	via_steam = true
	mode = "client"
	player_name = p_name
	join_password = password
	(authority as ReplicaAuthority).forward = _forward
	_lobby_by = Time.get_ticks_msec() + LOBBY_WAIT_MS
	_connect_once(steam.entered, _on_lobby_entered)
	_say("Joining through Steam...")
	steam.join_lobby(lobby)
	return OK


func _on_lobby_entered(ok: bool, host_id: int) -> void:
	if mode != "client" or not via_steam:
		return
	_lobby_by = 0
	var peer: MultiplayerPeer = steam.client_peer(host_id) if ok else null
	if peer == null:
		_drop("That invite no longer works: ask the host to invite you again." if not ok else \
			"Could not reach the host through Steam.")
		return
	steam.set_link_wait(JOIN_WAIT_MS)
	multiplayer.multiplayer_peer = peer
	_connect_once(multiplayer.connected_to_server, _on_connected)
	_connect_once(multiplayer.connection_failed, _on_connection_failed)
	_connect_once(multiplayer.server_disconnected, _on_server_disconnected)


## An address typed with its port (`203.0.113.5:7777`) joins on that port
## (Block, question 2082); an empty one asks for the host's address.
func join(address: String, port := DEFAULT_PORT, p_name := "Player", password := "") -> Error:
	if online():
		return ERR_ALREADY_IN_USE
	var split := JoinHelp.split_address(address, port)
	address = str(split[0])
	port = int(split[1])
	if address == "":
		var ask := JoinHelp.failed("", port)
		_say(ask)
		left.emit(ask)
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		var why: String = JoinHelp.failed(address, port) if err == ERR_CANT_RESOLVE else "Could not reach %s:%d (error %d)." % [address, port, err]
		_say(why)
		left.emit(why)   # back to the start screen with it, not a loading screen waiting for nothing
		return err
	via_steam = false
	multiplayer.multiplayer_peer = peer
	_connect_once(multiplayer.connected_to_server, _on_connected)
	_connect_once(multiplayer.connection_failed, _on_connection_failed)
	_connect_once(multiplayer.server_disconnected, _on_server_disconnected)
	_address = address
	net_port = port
	mode = "client"
	player_name = p_name
	join_password = password
	(authority as ReplicaAuthority).forward = _forward
	_say("Connecting to %s:%d..." % [address, port])
	return OK


## Tell the player (main shows it) and the log (playtest reports).
func _say(text: String) -> void:
	print("[co-op] ", text)
	status.emit(text)


static func _connect_once(sig: Signal, c: Callable) -> void:
	if not sig.is_connected(c):
		sig.connect(c)


func _on_connection_failed() -> void:
	_drop("Could not reach the host through Steam: check that they are still hosting." if via_steam else JoinHelp.failed(_address, net_port))


func _on_server_disconnected() -> void:
	print("[co-op] Link to the host dropped: " + link_report(1))
	_drop("The host closed the game or the connection was lost.")


## Host: pause or resume the world for everyone. Main stops the scene tree
## on the signal; while paused the host runs no client calls or moves.
func set_world_paused(p: bool) -> bool:
	if mode != "host" or p == world_paused:
		return false
	world_paused = p
	paused_by = str(authority.players[1].get("name", "The host")) if p else ""
	print("[co-op] ", "World paused by the host." if p else "World resumed.")
	flush(false)
	for peer in _peer_pid:
		_h_paused.rpc_id(peer, p, paused_by)
	world_pause_changed.emit(p, paused_by)
	return true


func _clear_pause() -> void:
	if world_paused:
		world_paused = false
		paused_by = ""
		world_pause_changed.emit(false, "")


func stop() -> void:
	router.close()
	if mode == "host":
		for pid in _peer_pid.values():
			NetSync.leave_player(authority, pid)
		sync.stop()
	interest.clear()
	_peer_pid.clear()
	_heard_ms.clear()
	_link.clear()
	_hellos.clear()   # joins still waiting for their land: answered in the next game hosted, to whoever has that number then
	_joining.clear()
	_ignore_moves_until.clear()
	Arrivals.clear(authority)
	_joined = false
	_pending.clear()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = ""
	_end_steam()
	_clear_pause()


## Out of the Steam lobby, and nothing left of this session's Steam link.
func _end_steam() -> void:
	_parts = PackedByteArray()
	_lobby_by = 0
	if via_steam and steam != null:
		steam.leave_lobby()
	via_steam = false


func _drop(reason: String) -> void:
	if mode != "client":
		return
	mode = ""
	_joined = false
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_end_steam()
	print("[co-op] ", reason)
	left.emit(reason)


# --------------------------------------------------------------------------
# Per frame
# --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if router.poll() and mode == "host":
		_say(router.text())
	poll(delta)


func _exit_tree() -> void:
	router.finish()   # take the router's forward away before the game closes


## Send what is due. Called every frame (tests call it directly).
func poll(delta: float) -> void:
	if not online():
		return
	if _lobby_by > 0 and Time.get_ticks_msec() > _lobby_by:
		_drop("Steam did not answer the invite: try it again.")
		return
	_watch_link(delta)
	_tick += delta
	_fast += delta
	if mode == "host":
		for peer in Arrivals.joins_ready(authority):   # held hellos whose land is made (Arrivals)
			if _hellos.has(peer):
				_take_hello(peer, _hellos[peer], true)
				_hellos.erase(peer)
		if _tick >= TICK_S:
			_tick = 0.0
			flush()
		if _fast >= FAST_S:
			_fast = 0.0
			if not _peer_pid.is_empty():
				var tf := Time.get_ticks_usec()
				sync.note_animals()
				for peer in _peer_pid:
					for f in sync.fast(int(_peer_pid[peer])):
						_h_fast.rpc_id(peer, f)
				FrameTimes.add(CoopBench.FT_FAST, tf)
	elif mode == "client" and _joined and _fast >= FAST_S:
		_fast = 0.0
		var ra := authority as ReplicaAuthority
		if authority.players.has(local_pid):
			_c_move.rpc_id(1, ra.local_pos, ra.local_yaw, ra.local_pitch)


## Host: `data` as it goes in the call that carries it. Over Steam, data too
## big for one message goes ahead in pieces (`_h_part`, in order on the same
## channel) and the call carries nothing.
func _in_parts(peer: int, data: PackedByteArray) -> PackedByteArray:
	if not via_steam or data.size() <= part_bytes:
		return data
	for at in range(0, data.size(), part_bytes):
		_h_part.rpc_id(peer, data.slice(at, at + part_bytes))
	return PackedByteArray()


## Client: what a call carried, or the pieces sent ahead of it.
func _whole(data: PackedByteArray) -> PackedByteArray:
	if not data.is_empty():
		return data
	var out := _parts
	_parts = PackedByteArray()
	return out


## Host: send every joined client what changed near it, and what was kept
## for it that it has come near (NetInterest, question 1604). Clients that
## get the same share one packed message.
func flush(sweep := true) -> void:
	if _peer_pid.is_empty():
		# Nobody to send to: what changed is dropped, not gathered (a joining
		# player gets the whole world in the snapshot). Gathering it anyway
		# hashed changed entities and packed edited chunks for no one, up to
		# 11 to 18 ms in a frame in Block's F10 runs as a host on his own.
		sync.drop_changes()
		return
	var d := sync.collect(Time.get_ticks_msec(), sweep)   # marks its own parts (CoopBench, question 2090)
	var t0 := Time.get_ticks_usec()
	var shared := []
	for peer in _peer_pid:
		var pid: int = _peer_pid[peer]
		var at: Vector3 = authority.players[pid]["pos"] if authority.players.has(pid) else Vector3.ZERO
		var mine := interest.take(pid, at, d, entities, authority.trails)
		if mine.is_empty():
			continue
		var pk: Array
		if is_same(mine, d):
			if shared.is_empty():
				shared = NetSync.pack(d)
			pk = shared
		else:
			pk = NetSync.pack(mine)
		_h_delta.rpc_id(peer, pk[0], _in_parts(peer, pk[1]))
	FrameTimes.add(CoopBench.FT_SEND, t0)


# --------------------------------------------------------------------------
# Host side
# --------------------------------------------------------------------------

func _on_peer_connected(peer: int) -> void:
	_patient(peer, true)   # it says hello (with its name) once connected, then makes the world


## Give the link to `peer` (1 is the host) time for a long frame: a joining
## client is silent while it loads the host's world, and ENet's own limit
## (about 5 s without an answer) dropped it before it could play (Kyle's
## playtest, 2026-12-20).
## While the client makes the host's world (`joining`) the link waits
## JOIN_WAIT_MS: that is one frame as long as making a world takes, and on a
## slow PC it passed LINK_WAIT_MS. The host goes back to LINK_WAIT_MS when the
## client first says where it stands (`_c_move`), the client when the world
## is in (`_h_welcome`).
func _patient(peer: int, joining := false) -> void:
	if not via_steam:
		var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if mp == null:
			return
		var pp := mp.get_peer(peer)
		if pp != null:
			var ms := link_wait_ms(joining)
			pp.set_timeout(0, ms, ms)
	if joining:
		_joining[peer] = 0
	else:
		_joining.erase(peer)
	_steam_wait()


## Steam's wait is one value for every link: the long one while any is waiting.
func _steam_wait() -> void:
	if via_steam and steam != null:
		steam.set_link_wait(link_wait_ms(not _joining.is_empty()))


## A joined peer goes back to LINK_WAIT_MS only once it has played SETTLE_MS:
## the frame that makes the host's world ends after the join itself, with
## the land drawn (71 s on Kyle's PC, 2026-12-23), and going back to 60 s
## when the world was in dropped the link as that frame ended.
func _settle(peer: int, now: int) -> void:
	var t0 := int(_joining[peer])
	if t0 == 0:
		_joining[peer] = now
	elif now - t0 >= SETTLE_MS:
		_patient(peer)


static func link_wait_ms(joining: bool) -> int:
	return JOIN_WAIT_MS if joining else LINK_WAIT_MS


## Before a step that holds this game in one frame for many seconds (an F6
## jump that makes far land behind its loading screen, a longer view made
## while playing): the other side is asked to wait for this game as it waits
## for a join (JOIN_WAIT_MS), and the ask is sent before the frame stops.
## A joined game that froze 63.8 s on a jump lost its link: the host gave up
## at LINK_WAIT_MS and played on without that player, while the joined game,
## never told, played on alone seeing the host stand still until its own
## side timed out 90 s later (Kyle and Block, 2026-12-28, test build 6).
## Each side goes back to LINK_WAIT_MS once the other has played SETTLE_MS
## again (`_settle`), as after a join.
## Called before any land is made at once while online (main._ready_regions:
## a far jump, a save loaded, a longer view; Kyle, pull request 1029) and
## before an F6 jump's search for its place.
func long_step_ahead() -> void:
	if mode == "client" and _joined:
		_patient(1, true)
		_c_busy.rpc_id(1)
		_send_now()
	elif mode == "host":
		_host_busy()


## Host: every link waits, and every client is told to (Kyle, pull request 1029).
func _host_busy() -> void:
	if _peer_pid.is_empty():
		return
	for peer in _peer_pid:
		_patient(peer, true)
		_h_busy.rpc_id(peer)
	_send_now()


## Put what is waiting to be sent on the wire now: the next chance to send
## is after the long frame.
func _send_now() -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp != null and mp.host != null:
		mp.host.flush()


func _on_peer_disconnected(peer: int) -> void:
	_joining.erase(peer)
	_steam_wait()
	_hellos.erase(peer)
	Arrivals.drop_join(authority, peer)
	if not _peer_pid.has(peer):
		return
	var pid: int = _peer_pid[peer]
	_peer_pid.erase(peer)
	interest.forget(pid)
	var who := str(authority.players.get(pid, {}).get("name", "A player"))
	print("[co-op] Link to %s dropped: %s" % [who, link_report(peer)])
	_heard_ms.erase(peer)
	_link.erase(peer)
	NetSync.leave_player(authority, pid)
	_announce("%s left the game." % who)
	flush(false)


## Host: a client says who it is, and which build it runs (`CoopBuild`,
## question 3025): a different build is refused before the world is sent.
## `build` has a default so an older client's three-argument hello still
## arrives and gets the refusal instead of an error. `cred` carries the
## password's hash and the copy's player key (JoinGuard).
@rpc("any_peer", "call_remote", "reliable")
func _c_hello(p_name: String, protocol: int, save_version: int, build: Dictionary = {}, cred: Dictionary = {}) -> void:
	if mode != "host":
		return
	_take_hello(multiplayer.get_remote_sender_id(), [p_name, protocol, save_version, build, cred])


## Host: a hello's checks and the welcome (`args` as `_c_hello` takes them).
## A joiner who would stand in land not made yet waits for it (Arrivals):
## `held_done` once that land is made.
func _take_hello(peer: int, args: Array, held_done := false) -> void:
	var p_name: String = args[0]
	var protocol: int = args[1]
	var save_version: int = args[2]
	var build: Dictionary = args[3]
	var cred: Dictionary = args[4]
	if _peer_pid.has(peer):
		return   # already joined: a second hello is ignored (Block, 2026-12-25)
	var build_why := CoopBuild.refusal(protocol, save_version, build)
	if build_why != "":
		print("[co-op] Refused a join from another build: %s" % build_why)
		_h_refused.rpc_id(peer, build_why)
		return
	var pass_why := guard.password_refusal(str(cred.get("password", "")), _peer_address(peer), Time.get_ticks_msec())
	if pass_why != "":   # the host's join password (Block, 2026-12-25)
		_h_refused.rpc_id(peer, pass_why)
		return
	var key := str(cred.get("key", ""))
	var player_name_clean := join_name(authority, p_name)
	if name_taken(authority, player_name_clean, _peer_pid.values()):
		_h_refused.rpc_id(peer, "Someone called %s is already playing. Type another name in Your name and join again." % player_name_clean)
		return
	var out_why := OneLife.join_refusal(authority, player_name_clean, key)
	if out_why != "":   # out of a one-life world for good (Block, question 1700)
		_h_refused.rpc_id(peer, out_why)
		return
	var key_why := JoinGuard.key_refusal(authority, player_name_clean, key)
	if key_why != "":   # the character is another computer's (Block, 2026-12-25)
		_h_refused.rpc_id(peer, key_why)
		return
	if not held_done and Arrivals.join_held(authority, peer, JoinSpot.toward(authority, player_name_clean, spawn_point)):
		_hellos[peer] = args   # answered once the land where they'll stand is made (poll)
		return
	# Bring everyone else up to date first, so the snapshot and the deltas
	# that follow it line up.
	flush(false)
	sync.baseline()   # the first player to join: every entity hashed now, matching the snapshot
	var pid := NetSync.join_player(authority, player_name_clean, JoinSpot.place(authority, player_name_clean, spawn_point))
	JoinGuard.claim(authority, pid, key)
	interest.forget(pid)   # the snapshot has everything
	authority.players[pid]["rate_slack"] = CLIENT_RATE_SLACK
	var snap := SaveSystem.snapshot(world, entities, authority, clock)
	snap["weather"] = Climate.weather_override()   # F6 debug weather (not saved)
	snap["pvp"] = Pvp.is_on(authority)   # the host's PvP switch (also in the authority's save)
	snap["cheats"] = Cheats.is_on(authority)   # the host's "Allow debug / cheats" (not in the save)
	snap["jimbo"] = Jimbo.is_on(authority)   # the F6 Jimbo debuff (also in the authority's save, question 2901)
	snap["block_prank"] = BlockPrank.is_on(authority)   # PRANK: remove before release (Kyle, 2026-12-24)
	var pk := NetSync.pack(snap)
	sync.resend_whole()   # the newcomer has trails, grass and dams only from the snapshot
	_h_welcome.rpc_id(peer, pid, pk[0], _in_parts(peer, pk[1]))
	_peer_pid[peer] = pid
	if world_paused:
		_h_paused.rpc_id(peer, true, paused_by)
	_announce("%s joined the game." % player_name_clean)


## The name a joiner who typed `sent` plays under: "Player" for none, and a
## " 2" after the host's own name.
static func join_name(a: GameAuthority, sent: String) -> String:
	var out := sent.strip_edges().left(24)
	if out == "":
		out = "Player"
	if out == str(a.players[1].get("name", "")):
		out += " 2"
	return out


## Is one of the players connected now called `player_name`? Asked with the
## " 2" already on: two friends who both typed the host's name were both let
## in as it (Block, 2026-12-28).
static func name_taken(a: GameAuthority, player_name: String, connected: Array) -> bool:
	for pid in connected:
		if str((a.players.get(pid, {}) as Dictionary).get("name", "")) == player_name:
			return true
	return false


## A join or a leave: a system line in everyone's chat (Chat).
func _announce(text: String) -> void:
	print("[co-op] ", text)
	Chat.system(authority, text)


## Host: a chat line the authority said (Chat.request, or a system line)
## goes to every client, its sender too, so all see the same order. Only
## the line travels; nothing is kept.
func _on_chat_said(pid: int, p_name: String, text: String) -> void:
	if mode != "host":
		return
	for peer in _peer_pid:
		_h_chat.rpc_id(peer, pid, p_name, text)


## Host: a client's call to the authority. Only the calls ReplicaAuthority
## forwards are run, always as the sender's own player.
@rpc("any_peer", "call_remote", "reliable")
func _c_request(method: String, args: Array) -> void:
	if mode != "host":
		return
	var peer := multiplayer.get_remote_sender_id()
	if not _peer_pid.has(peer):
		return
	var pid: int = _peer_pid[peer]
	var talk := method == "request_chat"   # players can talk while paused, and when out of a one-life world
	if world_paused and not talk:
		_h_result.rpc_id(peer, method, args, {"ok": false, "reason": "paused"})
		return
	if not ReplicaAuthority.args_ok(method, args) or not authority.players.has(pid) \
			or not RequestCheck.near(method, args, authority.players[pid]["pos"]):
		_h_result.rpc_id(peer, method, args, {"ok": false, "reason": "refused"})
		return
	if not talk and OneLife.request_refusal(authority, pid) != "":   # out of a one-life world: watching only
		_h_result.rpc_id(peer, method, args, {"ok": false, "reason": "out"})
		return
	var debug_why := ClientDebug.refusal(authority, method)
	if debug_why != "":   # the F6 debug tools are the host's (Block, 2026-12-25)
		_h_result.rpc_id(peer, method, args, {"ok": false, "reason": "debug"})
		_h_feedback.rpc_id(peer, debug_why)
		return
	var t0 := Time.get_ticks_usec()
	var res = authority.callv(method, [pid] + args)
	FrameTimes.add(CoopBench.FT_REQUESTS, t0)
	flush(false)
	var rd: Dictionary = res if typeof(res) == TYPE_DICTIONARY else {"ok": true}
	_h_result.rpc_id(peer, method, args, rd)
	if ACTIONS.has(method):
		var tgt: Dictionary = args[args.size() - 1] if not args.is_empty() and typeof(args[args.size() - 1]) == TYPE_DICTIONARY else {}
		host_action(pid, method, rd, tgt)


## Host: tell everyone but `pid` itself that `pid` did something visible.
## Main calls it for the host's own swings; _c_request for the clients'.
func host_action(pid: int, method: String, res: Dictionary, target: Dictionary) -> void:
	if mode != "host" or res.get("reason", "") == "rate":
		return
	if pid != local_pid:
		acted.emit(pid, method, res, target)
	for peer in _peer_pid:
		if _peer_pid[peer] != pid:
			_h_act.rpc_id(peer, pid, method, res, target)


## Host: a client is about to hold its game for a long frame
## (`long_step_ahead`): its link waits JOIN_WAIT_MS until it has played a
## while again (`_c_move`, `_settle`). The host may be next (a client that
## jumps far can have the host make the land round its new place), so every
## other link waits too (Kyle, pull request 1029).
@rpc("any_peer", "call_remote", "reliable")
func _c_busy() -> void:
	if mode != "host" or not _peer_pid.has(multiplayer.get_remote_sender_id()):
		return
	_host_busy()


## Host: where a client's player stands and faces.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _c_move(pos: Vector3, yaw: float, pitch := 0.0) -> void:
	if mode != "host":
		return
	var peer := multiplayer.get_remote_sender_id()
	if not _peer_pid.has(peer):
		return
	var pid: int = _peer_pid[peer]
	_heard_ms[peer] = Time.get_ticks_msec()
	if _joining.has(peer):
		_settle(peer, Time.get_ticks_msec())   # its world is made: it is playing
	if not authority.players.has(pid) or Time.get_ticks_msec() < int(_ignore_moves_until.get(pid, 0)):
		return
	if not RequestCheck.place_ok(world, pos) or not is_finite(yaw) or world_paused:
		return
	var t0 := Time.get_ticks_usec()
	if _put_back_flyer(peer, pid, pos):
		return
	if not Arrivals.hold(authority, pid, pos):   # into land not made yet: held until it is (Arrivals)
		authority.update_player_position(pid, pos)
	authority.update_player_facing(pid, yaw, pitch)
	FrameTimes.add(CoopBench.FT_REQUESTS, t0)


## Host: with the world's cheats off, a joined player who flies is put back
## where something held them up (FlightGuard). True when they were.
func _put_back_flyer(peer: int, pid: int, pos: Vector3) -> bool:
	if Cheats.is_on(authority) or (authority.players[pid] as Dictionary).has("out"):
		_flight.erase(pid)
		return false
	var st: Dictionary = _flight.get_or_add(pid, {})
	var now := Time.get_ticks_msec()
	var back: Variant = FlightGuard.check(st, pos, now, FlightGuard.held_up(authority, world, entities, pid, pos))
	if back == null:
		return false
	_ignore_moves_until[pid] = now + 500   # the reports already on their way are from before
	authority.update_player_position(pid, back)
	_h_put_back.rpc_id(peer, back)
	return true


## Host: authority signals that a client needs to hear (main connects these).
func host_feedback(pid: int, text: String) -> void:
	var peer := _peer_of(pid)
	if peer > 0:
		_h_feedback.rpc_id(peer, (GameAuthority.WARN_MARK if authority.refusing else "") + text)


func host_respawned(pid: int, pos: Vector3) -> void:
	_ignore_moves_until[pid] = Time.get_ticks_msec() + 1500
	_flight.erase(pid)   # moved by the host, not by flying
	var peer := _peer_of(pid)
	if peer > 0:
		flush(false)
		_h_respawned.rpc_id(peer, pos)


func host_pushed(pid: int, push: Vector3) -> void:
	var peer := _peer_of(pid)
	if peer > 0:
		_h_pushed.rpc_id(peer, push)


## Host: the Block prank's bolt goes to every client, so all see and hear it.
# PRANK: remove before release (Kyle, 2026-12-24)
func host_prank_struck(pid: int, at: Vector3) -> void:
	if mode != "host":
		return
	for peer in _peer_pid:
		_h_prank_struck.rpc_id(peer, pid, at)


func host_died(pid: int, cause: String, at: Vector3) -> void:
	var peer := _peer_of(pid)
	if peer > 0:
		_h_died.rpc_id(peer, cause, at, authority.one_life)


## Host: a peer's address (its Steam id over Steam), for counting wrong
## passwords (never printed).
func _peer_address(peer: int) -> String:
	if via_steam:
		return steam.peer_key(multiplayer.multiplayer_peer, peer)
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return str(peer)
	var pk := mp.get_peer(peer)
	return pk.get_remote_address() if pk != null else str(peer)


func _peer_of(pid: int) -> int:
	for peer in _peer_pid:
		if _peer_pid[peer] == pid:
			return peer
	return 0


# --------------------------------------------------------------------------
# Client side
# --------------------------------------------------------------------------

func _on_connected() -> void:
	_patient(1, true)
	_say("Connected. Loading the host's world...")
	connected.emit()
	var cred := {"password": JoinGuard.hash_password(join_password), "key": player_key if player_key != "" else JoinGuard.my_key()}
	_c_hello.rpc_id(1, player_name, PROTOCOL, SaveSystem.VERSION, CoopBuild.info(), cred)


func _forward(method: String, args: Array) -> void:
	if mode != "client" or not _joined:
		return
	_pending.append([method, args])
	_c_request.rpc_id(1, method, args)


@rpc("authority", "call_remote", "reliable")
func _h_refused(reason: String) -> void:
	_drop(reason)


@rpc("authority", "call_remote", "reliable")
func _h_part(data: PackedByteArray) -> void:
	_heard_ms[1] = Time.get_ticks_msec()
	_parts.append_array(data)


@rpc("authority", "call_remote", "reliable")
func _h_welcome(pid: int, size: int, data: PackedByteArray) -> void:
	data = _whole(data)
	var snap = NetSync.unpack(size, data)
	if typeof(snap) != TYPE_DICTIONARY:
		_drop("The host's world did not arrive whole.")
		return
	local_pid = pid
	Climate.set_weather_override(str((snap as Dictionary).get("weather", "")))
	Jimbo.set_on(authority, bool((snap as Dictionary).get("jimbo", false)))
	Pvp.set_on(authority, bool((snap as Dictionary).get("pvp", false)))
	Cheats.set_on(authority, bool((snap as Dictionary).get("cheats", false)))
	authority.set_meta(BlockPrank.META, bool((snap as Dictionary).get("block_prank", false)))   # PRANK: remove before release (Kyle, 2026-12-24)
	var hv := int((snap as Dictionary).get("version", 0))
	if hv != SaveSystem.VERSION:
		_drop("The host runs a different build of the game (save version %d, yours %d): both need the same build to play together." % [hv, SaveSystem.VERSION])
		return
	if authority.has_meta("net_state"):
		authority.remove_meta("net_state")   # the host sends shared state whole before any change to it
	if authority.has_meta("net_players"):
		authority.remove_meta("net_players")   # and each player
	# The land is made round where the host has this player, not round the
	# map's start: a host far from it cost the join a second set of regions.
	var near: Array = []
	var me = (((snap as Dictionary).get("authority", {}) as Dictionary).get("players", {}) as Dictionary).get(pid)
	if me is Dictionary and (me as Dictionary).get("pos") is Vector3:
		near = [(me as Dictionary)["pos"]]
	# Only the regions the first view draws are made now, as at a load
	# (`WorldStart.start_reach`), and the rest of the land kept round this
	# player is begun in the background (`ReplicaAuthority._make_land_ahead`):
	# the snapshot made every region within keep_m, a few seconds each
	# (view + 160 m, at least 384 m, against the load's view + 48 m;
	# 2026-12-28).
	var keep := world.keep_m
	world.keep_m = minf(keep, WorldStart.start_reach())
	var r := SaveSystem.apply_snapshot(snap, world, entities, authority, clock, true, near)
	world.keep_m = keep
	if not r["ok"]:
		_drop(str(r["error"]))
		return
	(authority as ReplicaAuthority).local_pos = authority.players[pid]["pos"]
	(authority as ReplicaAuthority).land_ahead = true   # the host's world is in: make the land ahead in the background from here on
	_joined = true   # the link keeps JOIN_WAIT_MS until this game has run a while (`_settle`)
	print("[co-op] Joined as player %d (%d bytes of world)." % [pid, data.size()])
	joined.emit(pid)


@rpc("authority", "call_remote", "reliable")
func _h_delta(size: int, data: PackedByteArray) -> void:
	_heard_ms[1] = Time.get_ticks_msec()
	var t0 := Time.get_ticks_usec()
	var d = NetSync.unpack(size, _whole(data))
	if typeof(d) == TYPE_DICTIONARY:
		NetSync.apply(d, world, entities, authority, local_pid)
	FrameTimes.add(CoopBench.FT_APPLIED, t0)


## Client: the host is about to hold its game for a long frame
## (`long_step_ahead`): the link to it waits JOIN_WAIT_MS until the host has
## been heard from for a while again (`_watch_link`, `_settle`).
@rpc("authority", "call_remote", "reliable")
func _h_busy() -> void:
	if mode == "client" and _joined:
		_patient(1, true)


@rpc("authority", "call_remote", "unreliable_ordered")
func _h_fast(d: Dictionary) -> void:
	_heard_ms[1] = Time.get_ticks_msec()
	var t0 := Time.get_ticks_usec()
	NetSync.apply_fast(d, entities, authority, clock, local_pid)
	FrameTimes.add(CoopBench.FT_APPLIED, t0)


@rpc("authority", "call_remote", "reliable")
func _h_result(method: String, args: Array, res: Dictionary) -> void:
	if not _pending.is_empty():
		_pending.pop_front()
	result_arrived.emit(method, args, res)


@rpc("authority", "call_remote", "reliable")
func _h_act(pid: int, method: String, res: Dictionary, target: Dictionary) -> void:
	if pid != local_pid:
		acted.emit(pid, method, res, target)


@rpc("authority", "call_remote", "reliable")
func _h_paused(p: bool, by: String) -> void:
	world_paused = p
	paused_by = by if p else ""
	world_pause_changed.emit(p, paused_by)


@rpc("authority", "call_remote", "reliable")
func _h_feedback(text: String) -> void:
	authority.feedback.emit(local_pid, text)


## Client: a chat line from the host, said on this game's authority for the
## chat box to show.
@rpc("authority", "call_remote", "reliable")
func _h_chat(pid: int, p_name: String, text: String) -> void:
	authority.chat_said.emit(pid, p_name, Chat.clean(text))


@rpc("authority", "call_remote", "reliable")
func _h_respawned(pos: Vector3) -> void:
	if authority.players.has(local_pid):
		authority.players[local_pid]["pos"] = pos
	(authority as ReplicaAuthority).local_pos = pos
	authority.player_respawned.emit(local_pid, pos)


## Client: the host put us back where we last had something under us.
@rpc("authority", "call_remote", "reliable")
func _h_put_back(pos: Vector3) -> void:
	if not pos.is_finite() or not authority.players.has(local_pid):
		return
	authority.players[local_pid]["pos"] = pos
	(authority as ReplicaAuthority).local_pos = pos
	put_back.emit(pos)


@rpc("authority", "call_remote", "reliable")
func _h_pushed(push: Vector3) -> void:
	if push.is_finite():
		authority.player_pushed.emit(local_pid, push)


@rpc("authority", "call_remote", "reliable")
# PRANK: remove before release (Kyle, 2026-12-24)
func _h_prank_struck(pid: int, at: Vector3) -> void:
	if at.is_finite():
		authority.prank_struck.emit(pid, at)


@rpc("authority", "call_remote", "reliable")
func _h_died(cause: String, at: Vector3, one_life: Dictionary) -> void:
	OneLife.mirror(authority, one_life)   # a one-life world that this death ended (Block, question 1062)
	authority.player_died.emit(local_pid, cause, at)


# --------------------------------------------------------------------------
# Why a link dropped (log only)
# --------------------------------------------------------------------------

## Each frame online: log a long frame, keep the recent slow ones, and sample
## ENet's round trip and packet loss once a second (the peer is gone by the
## time a drop is reported).
func _watch_link(delta: float) -> void:
	var now := Time.get_ticks_msec()
	# Real time between polls: the engine caps the frame delta it reports.
	var ms := 0 if _poll_ms == 0 else now - _poll_ms
	_poll_ms = now
	if ms >= 100:
		_frames.append([now, ms])
		if ms >= LONG_FRAME_MS:
			print("[co-op] Long frame: %.1f s (a link drops after %d s with no answer)." % [ms / 1000.0, LINK_WAIT_MS / 1000])
	if mode == "host" and ms >= LONG_FRAME_MS:
		for peer in _joining:
			_joining[peer] = 0   # a long frame here: a waiting link counts again from its next word (Kyle, pull request 1029)
	if mode == "client" and _joined and _joining.has(1):
		if ms >= LONG_FRAME_MS or now - int(_heard_ms.get(1, now)) >= LONG_FRAME_MS:
			_joining[1] = 0   # still drawing the host's land, or the host is in a long frame of its own (`_h_busy`): count from the next frame
		_settle(1, now)
	while not _frames.is_empty() and now - int(_frames[0][0]) > WORST_KEEP_MS:
		_frames.pop_front()
	_link_t += delta
	if _link_t < 1.0:
		return
	_link_t = 0.0
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var ids: Array = [1] if mode == "client" else _peer_pid.keys()
	for id in ids:
		var pp := mp.get_peer(int(id))
		if pp != null:
			_link[id] = {"rtt": int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)),
				"loss": pp.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / float(ENetPacketPeer.PACKET_LOSS_SCALE) * 100.0}


## One line on the state of the link to `peer` (1 is the host), for the log.
func link_report(peer: int) -> String:
	var now := Time.get_ticks_msec()
	var parts: Array[String] = []
	if _heard_ms.has(peer):
		parts.append("last heard %.1f s ago" % ((now - int(_heard_ms[peer])) / 1000.0))
	else:
		parts.append("nothing heard yet")
	var worst := 0
	for f in _frames:
		worst = maxi(worst, int(f[1]))
	parts.append("longest frame here in the last %d s: %d ms" % [WORST_KEEP_MS / 1000, worst])
	if via_steam:
		parts.append("through Steam")
	if _link.has(peer):
		var l: Dictionary = _link[peer]
		parts.append("round trip %d ms, packet loss %.1f%%" % [int(l["rtt"]), float(l["loss"])])
	return ", ".join(parts) + "."


# --------------------------------------------------------------------------
# How the game was started: solo, host or join (command line or Co-op menu)
# --------------------------------------------------------------------------

## {"mode": "host"|"join"|"", "address", "port", "name"}. The Co-op menu sets
## it and restarts the scene to join; command line: `-- --host` or
## `-- --join=203.0.113.5 --name=Kyle [--port=7777]`.
static func launch() -> Dictionary:
	if Engine.has_meta("net_launch"):
		return Engine.get_meta("net_launch")
	# The address starts as the last one joined, not 127.0.0.1, which is
	# this computer (Block, question 2081), and the name as the last one used
	# for joining or hosting, not "Player" (Block, question 2431).
	var out := {"mode": "", "address": CoopPrefs.last_address(), "port": DEFAULT_PORT, "name": CoopPrefs.last_name(), "upnp": CoopPrefs.upnp()}
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			out["mode"] = "host"
		elif arg.begins_with("--join="):
			out["mode"] = "join"
			out["address"] = arg.get_slice("=", 1)
		elif arg.begins_with("--port="):
			out["port"] = int(arg.get_slice("=", 1))
		elif arg.begins_with("--name="):
			out["name"] = arg.get_slice("=", 1)
	return out


static func set_launch(d: Dictionary) -> void:
	Engine.set_meta("net_launch", d)


## A join the host took or hosting that started under this name: remember it
## for the next run (CoopPrefs, question 2431) and in this run's launch, which
## the start screen reads when the game goes back to it.
static func remember_name(n: String, persist := true) -> void:
	CoopPrefs.remember_name(n, persist)
	if CoopPrefs.clean_name(n) != "" and Engine.has_meta("net_launch"):
		set_launch(launch().merged({"name": CoopPrefs.clean_name(n)}, true))
