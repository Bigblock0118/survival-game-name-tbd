class_name JoinGuard
extends RefCounted
## Who may join a hosted game (Block, 2026-12-25, before outside testers):
##
## - An optional host password. The host types one when hosting; a joiner
##   types it too, and blank lets anyone join. Only a hash travels, so the
##   typed text is not on the wire, and a few wrong tries from one connection
##   make it wait a while (`MAX_WRONG`, `WAIT_MS`). Nothing is saved: the host
##   types it each time they host.
## - Each character is kept for the computer that made it. Every copy of the
##   game makes a random player key once (`KEY_FILE`) and sends it with its
##   name; the host keeps only a hash of it in that player's save entry
##   (`KEY_HASH`), and gives an away player's character back only to the key
##   that made it. A character from before this, with no hash, is claimed by
##   the next copy that joins with its name.
##
## NetSession holds one for each hosting session and asks it in `_c_hello`.

const KEY_FILE := "user://coop_player.key"
## The player dict's field: the hash of the key that made the character.
const KEY_HASH := "key_hash"
const PASSWORD_SALT := "stone-and-embers join password:"
const KEY_SALT := "stone-and-embers player key:"
const KEY_MIN := 32             # hex characters (16 random bytes)
const MAX_WRONG := 5            # wrong passwords from one connection ...
const WAIT_MS := 600000         # ... make it wait this long (real time: it is about the connection)

## Host: the password's hash, "" when anyone may join.
var password_hash := ""
## Host: remote address -> [wrong tries, msec of the first]. Memory only,
## never printed or saved.
var _wrong := {}


func set_password(text: String) -> void:
	password_hash = hash_password(text)
	_wrong.clear()


func has_password() -> bool:
	return password_hash != ""


## What a joiner sends for the password they typed ("" for none).
static func hash_password(text: String) -> String:
	var t := text.strip_edges()
	return "" if t == "" else (PASSWORD_SALT + t).sha256_text()


static func hash_key(key: String) -> String:
	return (KEY_SALT + key).sha256_text()


## This copy's player key, made the first time it is asked for.
static func my_key(path := KEY_FILE) -> String:
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var k := f.get_as_text().strip_edges()
			if k.length() >= KEY_MIN:
				return k
	var made := Crypto.new().generate_random_bytes(KEY_MIN / 2).hex_encode()
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w != null:
		w.store_string(made)
	return made


## Host: "" when the join may go on, else why not (sent to the joiner).
## `sent` is the joiner's `hash_password`, `address` its connection's
## address, `now_ms` real time.
func password_refusal(sent: String, address: String, now_ms: int) -> String:
	if password_hash == "":
		return ""
	var w: Array = _wrong.get(address, [0, now_ms])
	if now_ms - int(w[1]) > WAIT_MS:
		w = [0, now_ms]
		_wrong[address] = w
	if int(w[0]) >= MAX_WRONG:
		return "Too many wrong passwords: wait %d minutes, check the password with the host and join again." % ceili(float(WAIT_MS - (now_ms - int(w[1]))) / 60000.0)
	if sent == password_hash:
		_wrong.erase(address)
		return ""
	if sent == "":
		return "This game has a password: type the one the host gave you in Password and join again."
	w[0] = int(w[0]) + 1
	_wrong[address] = w
	return "Wrong password: check it with the host and join again."


## Host: "" when a joiner with `key` may play `player_name`, else why not.
## A name kept for another computer's key is refused.
static func key_refusal(a: GameAuthority, player_name: String, key: String) -> String:
	if key.length() < KEY_MIN:
		return "Your game did not send its player key: press Update on the start screen and join again."
	var h := hash_key(key)
	for pid in a.away:
		var p: Dictionary = a.away[pid]
		if str(p.get("name", "")) != player_name:
			continue
		var kept := str(p.get(KEY_HASH, ""))
		if kept != "" and kept != h:
			return "%s in this world is another player's character, kept for their computer. Type another name in Your name and join again." % player_name
	return ""


## Host: the joined player's character is now kept for `key`.
static func claim(a: GameAuthority, pid: int, key: String) -> void:
	if a.players.has(pid):
		a.players[pid][KEY_HASH] = hash_key(key)
