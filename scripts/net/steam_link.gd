class_name SteamLink
extends Node
## The only code that names Steam: a trial of Steam invites on Valve's free
## test game (Spacewar, app id 480), before there is a Steamworks account
## (docs/roadmap/coop-full.md). It reaches the GodotSteam add-on by name, so
## the game parses and plays without it, and Steam is on only when
## `APPID_FILE` sits beside the game, so ordinary builds never start it.
##
## One node for the whole run, on the tree's root, so an invite accepted on
## the start screen or in a world is heard (`invited`, `take_invite`). The
## node sits in Engine metadata (CLAUDE.md on static vars); tests put a
## stand-in of their own there.

## An invite was accepted in Steam: `take_invite()` hands it over once.
signal invited
## Host: the lobby asked for by `create_lobby` is there, or couldn't be made.
signal lobby_ready(ok: bool)
## Joiner: inside the lobby (`host_id` is who to connect to), or refused.
signal entered(ok: bool, host_id: int)

const META := "steam_link"
const APPID_FILE := "steam_appid.txt"
const SINGLETON := "Steam"
const PEER_CLASS := "SteamMultiplayerPeer"
const ROOM_JOINED := 1          # CHAT_ROOM_ENTER_RESPONSE_SUCCESS
const LOBBY_INVITE_ONLY := 0    # LOBBY_TYPE_PRIVATE: only an invite gets in
const DONE := 1                 # EResult OK
const FRIENDS_REAL := 4         # FRIEND_FLAG_IMMEDIATE
## Steam sends at most 512 KB in one message and, unlike ENet, splits
## nothing: NetSession cuts bigger ones into pieces of this size.
const PART_BYTES := 384 * 1024
## Room for a whole world's pieces on the way, and for what arrives while a
## game is held in one long frame.
const BUFFER_BYTES := 32 * 1024 * 1024
const BUFFER_MESSAGES := 32000

var api: Object = null   # the add-on's "Steam" singleton
var lobby := 0           # the lobby hosted or joined (0: none)
var _entering := false   # a join of someone's lobby is under way
var _invite := {}        # {"lobby": int, "from": String}
var _link_wait := 0


## The running link, or null when Steam is off.
static func current() -> SteamLink:
	if not Engine.has_meta(META):
		return null
	var v: Variant = Engine.get_meta(META)
	return v as SteamLink if v is SteamLink and is_instance_valid(v) else null


## Start Steam once a run, if this copy is set up for it; null when it isn't.
static func ensure(tree: SceneTree) -> SteamLink:
	if Engine.has_meta(META):
		return current()
	Engine.set_meta(META, false)   # asked once: not again this run
	var id := app_id_in([OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://")])
	if id <= 0:
		return null
	if not Engine.has_singleton(SINGLETON) or not ClassDB.class_exists(PEER_CLASS):
		print("[steam] %s is here but the GodotSteam add-on isn't: joining is by address." % APPID_FILE)
		return null
	var steam := Engine.get_singleton(SINGLETON)
	var res: Variant = steam.call("steamInitEx", id, false)
	if res is Dictionary and int((res as Dictionary).get("status", 1)) != 0:
		print("[steam] Steam isn't available (%s): joining is by address." % str((res as Dictionary).get("verbal", "is Steam running?")))
		return null
	var link := SteamLink.new()
	link.name = "SteamLink"
	link.use(steam)
	Engine.set_meta(META, link)
	tree.root.add_child.call_deferred(link)
	return link


## The app id in the first `APPID_FILE` found in `folders`, or 0.
static func app_id_in(folders: Array) -> int:
	for f in folders:
		var path := str(f).path_join(APPID_FILE)
		if str(f) != "" and FileAccess.file_exists(path):
			return maxi(FileAccess.get_file_as_string(path).strip_edges().to_int(), 0)
	return 0


## Listen to `steam`'s answers (the add-on's singleton).
func use(steam: Object) -> void:
	api = steam
	process_mode = Node.PROCESS_MODE_ALWAYS   # answers arrive while the game is paused too
	api.connect("lobby_created", _on_lobby_created)
	api.connect("lobby_joined", _on_lobby_joined)
	api.connect("join_requested", _on_join_requested)
	api.call("initRelayNetworkAccess")   # ready before the first connection needs it
	_config("SEND_BUFFER_SIZE", BUFFER_BYTES)
	_config("RECV_BUFFER_SIZE", BUFFER_BYTES)
	_config("RECV_BUFFER_MESSAGES", BUFFER_MESSAGES)


func _process(_delta: float) -> void:
	api.call("run_callbacks")


# --- the lobby -----------------------------------------------------------------

## Host: a lobby to invite friends into. `lobby_ready` answers.
func create_lobby(members: int) -> void:
	leave_lobby()
	api.call("createLobby", LOBBY_INVITE_ONLY, members)


## Joiner: into the lobby an invite named. `entered` answers.
func join_lobby(id: int) -> void:
	leave_lobby()
	_entering = true
	api.call("joinLobby", id)


func leave_lobby() -> void:
	_entering = false
	if lobby != 0:
		api.call("leaveLobby", lobby)
		lobby = 0


func _on_lobby_created(result: int, id: int) -> void:
	lobby = id if result == DONE else 0
	lobby_ready.emit(result == DONE)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if not _entering:
		return   # the host hears itself enter its own lobby
	_entering = false
	if response != ROOM_JOINED:
		entered.emit(false, 0)
		return
	lobby = id
	entered.emit(true, int(api.call("getLobbyOwner", id)))


# --- invites -------------------------------------------------------------------

func _on_join_requested(id: int, friend: int) -> void:
	_invite = {"lobby": id, "from": str(api.call("getFriendPersonaName", friend))}
	invited.emit()


## The invite waiting to be acted on ({} for none), handed over once.
func take_invite() -> Dictionary:
	var out := _invite
	_invite = {}
	return out


## The launch that joins through `invite` (NetSession.set_launch).
static func join_launch(invite: Dictionary, player_name: String, password: String) -> Dictionary:
	return {"mode": "join", "lobby": int(invite["lobby"]), "from": str(invite.get("from", "")), "address": "",
		"port": NetSession.DEFAULT_PORT, "name": player_name, "password": password}


## Open Steam's own invite window; false when its overlay isn't in this game
## (it often isn't unless Steam started it), and the panel lists friends.
func open_overlay_invite() -> bool:
	if lobby == 0 or not bool(api.call("isOverlayEnabled")):
		return false
	api.call("activateGameOverlayInviteDialog", lobby)
	return true


## Friends online now, by name: [[steam id, name], ...].
func friends_online() -> Array:
	var out := []
	for i in int(api.call("getFriendCount", FRIENDS_REAL)):
		var id := int(api.call("getFriendByIndex", i, FRIENDS_REAL))
		if int(api.call("getFriendPersonaState", id)) != 0:   # 0: offline
			out.append([id, str(api.call("getFriendPersonaName", id))])
	out.sort_custom(func(a, b): return str(a[1]).naturalnocasecmp_to(str(b[1])) < 0)
	return out


func invite(friend: int) -> bool:
	return lobby != 0 and bool(api.call("inviteUserToLobby", lobby, friend))


# --- the connection --------------------------------------------------------------

## The host's end of the link, or null if Steam refused it.
func host_peer() -> MultiplayerPeer:
	var peer := ClassDB.instantiate(PEER_CLASS) as MultiplayerPeer
	if peer == null or int(peer.call("create_host", 0)) != OK:
		return null
	peer.set("server_relay", true)
	return peer


## A joiner's end, to the player with `host_id`; null if it couldn't start.
func client_peer(host_id: int) -> MultiplayerPeer:
	var peer := ClassDB.instantiate(PEER_CLASS) as MultiplayerPeer
	if peer == null or int(peer.call("create_client", host_id, 0)) != OK:
		return null
	peer.set("server_relay", true)
	return peer


## Who `id` is, for counting wrong passwords (never printed).
func peer_key(peer: MultiplayerPeer, id: int) -> String:
	return str(peer.call("get_steam_id_for_peer_id", id)) if peer != null else str(id)


## How long a silent link waits, to start and once up (NetSession's waits:
## Steam's own is 10 s, too short for a game held in one long frame).
func set_link_wait(ms: int) -> void:
	if ms == _link_wait:
		return
	_link_wait = ms
	_config("TIMEOUT_INITIAL", ms)
	_config("TIMEOUT_CONNECTED", ms)


## Set one of Steam's networking values for every connection, by the add-on's
## name for it (a name it doesn't have is left alone).
func _config(value_name: String, value: int) -> void:
	var c := "NETWORKING_CONFIG_" + value_name
	if not ClassDB.class_exists(SINGLETON) or not ClassDB.class_has_integer_constant(SINGLETON, c):
		print("[steam] The add-on has no %s setting." % c)
		return
	api.call("setGlobalConfigValueInt32", ClassDB.class_get_integer_constant(SINGLETON, c), value)
