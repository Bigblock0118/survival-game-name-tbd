class_name Ownership
## Whose things are whose in co-op (Q530, answered by Block 2026-12-18:
## everything stays shared like one camp, but the owner is told).
##
## Anyone can finish or take apart another player's workpiece, empty or take
## up their trap, take from or pick up their storage, and kill their kept
## animals. Whoever does it gets what comes of it (taking a piece apart gives
## every part to whoever takes it apart). The owner is told who did what: at
## once when they are in the game, or when they next join when they are away
## (kept in their player dict under "news").
##
## Things record their owner as "by" (workpieces, traps, storage) or "owner"
## (kept animals). Things made before this have none, and nobody is told.

## Most messages kept for a player who is away.
const NEWS_MAX := 20


## The player id that owns entity `e`, or 0 when it records none.
static func owner_of(e: Dictionary) -> int:
	return int(e.get("by", e.get("owner", 0)))


## The name players see for `pid` ("Player 3" when it has none).
static func name_of(a: GameAuthority, pid: int) -> String:
	var p: Dictionary = a.players.get(pid, a.away.get(pid, {}))
	return str(p.get("name", "The host" if pid == 1 else "Player %d" % pid))


## Tell `owner` that `pid` did something to their thing: `what` is the rest
## of the sentence after the name ("took apart your clay pot."). Nothing when
## the owner did it, or nobody owns it. Returns true when a message was sent
## or kept.
static func tell(a: GameAuthority, owner: int, pid: int, what: String) -> bool:
	if owner <= 0 or owner == pid:
		return false
	var text := "%s %s" % [name_of(a, pid), what]
	if a.players.has(owner):
		a.feedback.emit(owner, text)
		return true
	if a.away.has(owner):
		var p: Dictionary = a.away[owner]
		var news: Array = p.get("news", [])
		news.append(text)
		while news.size() > NEWS_MAX:
			Crumb.n = 70
			news.pop_front()
		p["news"] = news
		return true
	return false


## Tell `owner` of `e` (see tell).
static func tell_owner(a: GameAuthority, e: Dictionary, pid: int, what: String) -> bool:
	return tell(a, owner_of(e), pid, what)


## Give a player who has just come back what happened to their things while
## they were away. Called from GameAuthority.tick, so they are connected.
static func deliver(a: GameAuthority, pid: int) -> void:
	var p: Dictionary = a.players[pid]
	if not p.has("news"):
		return
	var news: Array = p["news"]
	p.erase("news")
	if news.is_empty():
		return
	var text := "While you were away: " + " ".join(PackedStringArray(news))
	a.feedback.emit(pid, text)
