class_name Chat
extends RefCounted
## In-game text chat for co-op (asked for by Block, 2026-12-23; first draft).
## A player types a line (Enter opens the chat line, ChatBox); it goes to
## GameAuthority.request_chat like every other request, so on a client it is
## forwarded to the host (ReplicaAuthority.FORWARDED) and the host's
## authority checks it here. A line that passes is said through the
## authority's `chat_said` signal: the host's HUD shows it and NetSession
## sends it to every client, the sender too, so everyone sees the lines in
## the same order. Joins and leaves are said the same way as system lines
## (pid 0, no name).
##
## Nothing is saved and nothing in the world changes (live only, question
## 3231): the only thing kept is when each player last spoke and what they
## said, in the authority's meta (real time, like Emotes), for the limits.
## Everyone in the world sees every line (question 3232). The chat never
## writes anything outside the game: no file, no log of its own, no web.

## The longest line, in characters.
const MAX_CHARS := 200
## The least time between two lines from one player.
const GAP_MS := 600
## At most BURST lines from one player in any WINDOW_MS.
const BURST := 5
const WINDOW_MS := 10000
## The same line again from the same player this soon is refused.
const REPEAT_MS := 20000
## Real-time records in the authority's meta (not saved).
const META := "chat_ms"

## Why the host refused a line, as the sender reads it.
const REFUSALS := {
	"empty": "",
	"rate": "Not sent: slow down a little.",
	"repeat": "Not sent: you just said that.",
	"refused": "Not sent.",
}


## The line as it will be shown: no control characters (a line break, a tab,
## escape codes), runs of spaces kept to one, trimmed and cut to MAX_CHARS.
static func clean(text: String) -> String:
	var out := ""
	var space := false
	for i in text.length():
		var c := text.unicode_at(i)
		if c < 32 or c == 127 or (c >= 0x80 and c < 0xA0) or c == 0x2028 or c == 0x2029:
			c = 32
		if c == 32:
			if space:
				continue
			space = true
		else:
			space = false
		out += String.chr(c)
	return out.strip_edges().left(MAX_CHARS)


## A player's name as chat shows it.
static func name_of(a: GameAuthority, pid: int) -> String:
	var p: Dictionary = a.players.get(pid, {})
	var n := str(p.get("name", ""))
	if n == "":
		n = "Host" if pid == 1 else "Player %d" % pid
	return n


## The authority's side of request_chat: a known player, a line with
## something in it, not faster than GAP_MS apart, at most BURST lines in
## WINDOW_MS, and not the same line twice in REPEAT_MS. Says it through
## `chat_said` and answers {"ok", "action": "chat", "text"}, or a refusal
## with its "reason" (a key of REFUSALS).
static func request(a: GameAuthority, pid: int, text: String) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false, "reason": "refused"}
	var line := clean(text.left(MAX_CHARS * 4))   # a client's string can be any length
	if line == "":
		return {"ok": false, "reason": "empty"}
	var now: int = a.now_ms.call()
	var rec: Dictionary = a.get_meta(META, {})
	var mine: Dictionary = rec.get(pid, {"times": [], "last": "", "last_ms": -REPEAT_MS})
	var times: Array = []
	for ms in mine["times"]:
		if now - int(ms) < WINDOW_MS:
			times.append(int(ms))
	if (not times.is_empty() and now - int(times.back()) < GAP_MS) or times.size() >= BURST:
		return {"ok": false, "reason": "rate"}
	if line.to_lower() == str(mine["last"]).to_lower() and now - int(mine["last_ms"]) < REPEAT_MS:
		return {"ok": false, "reason": "repeat"}
	times.append(now)
	rec[pid] = {"times": times, "last": line, "last_ms": now}
	a.set_meta(META, rec)
	a.chat_said.emit(pid, name_of(a, pid), line)
	return {"ok": true, "action": "chat", "text": line}


## A system line everyone sees (a join, a leave): said on the host only, and
## NetSession passes it on.
static func system(a: GameAuthority, text: String) -> void:
	if text != "":
		a.chat_said.emit(0, "", text)


## What the sender reads when the host refused their line ("" for nothing).
static func refusal_text(res: Dictionary) -> String:
	if res.get("ok", false):
		return ""
	return str(REFUSALS.get(str(res.get("reason", "")), REFUSALS["refused"]))


# --- typed commands (handled on the typing player's screen only) -------------

## A typed line that starts with "/" is a command for this screen only and is
## never sent: [command, argument], or [] for a plain line. "//" sends a line
## starting with "/".
static func command(typed: String) -> Array:
	var t := typed.strip_edges()
	if not t.begins_with("/") or t.begins_with("//"):
		return []
	var sp := t.find(" ")
	var cmd := (t.substr(1) if sp < 0 else t.substr(1, sp - 1)).to_lower()
	var arg := "" if sp < 0 else t.substr(sp + 1).strip_edges()
	return [cmd, arg]


## What is sent for a plain line ("//" becomes "/").
static func outgoing(typed: String) -> String:
	var t := typed.strip_edges()
	return t.substr(1) if t.begins_with("//") else t


## The help line for "/help" (and an unknown command).
static func help_text() -> String:
	return "Chat: Enter sends, Esc closes, Page Up/Down or the mouse wheel scroll back. /mute Name hides a player's lines on your screen, /unmute Name shows them again."
