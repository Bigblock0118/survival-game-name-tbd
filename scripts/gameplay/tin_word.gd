class_name TinWord
extends RefCounted
## Where the far tin lies, told by a band's elder (Block, 2026-12-28: "A camp's
## elder tells you"; docs/roadmap/tin-expedition.md, docs/design/tin-camp.md).
## Once a player has poured a first casting and the band is glad to see them,
## speaking to its elder (E, Settlements.interact) brings out what the old
## people said: the direction and the days of walking to the nearest granite
## moor, and what to look for. It is said once a player, and stays in their
## journal; nothing is marked on a map and no arrow points there.
## Numbers and texts in data/discovery.json "tin_camp" "word". Host only.

const KEY := "tin_word"      # journal: "tin_word:north-west|2|Asha's band"
const COMPASS: Array[String] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


static func cfg() -> Dictionary:
	return TinCamps.cfg().get("word", {})


static func told(a: GameAuthority, pid: int) -> bool:
	for en in Journal.entries(a, pid):
		if str(en["k"]).begins_with(KEY + ":"):
			return true
	return false


## Player pid speaks to `e`, one of band `rec`'s people: an elder who likes them
## tells a caster of copper where the tin is. True when it was told now.
static func hear(a: GameAuthority, pid: int, e: Dictionary, rec: Dictionary) -> bool:
	var c := cfg()
	if c.is_empty() or str(e.get("role", "")) != "elder" or not Journal.has(a, pid, "casting"):
		return false
	if Journal.has(a, pid, TinCamps.FOUND) or told(a, pid):
		return false
	if Settlements.goodwill(rec, pid) < float(c.get("likes", 4.0)):
		a.feedback.emit(pid, str(c.get("stranger", "")))
		return false
	var from: Vector3 = e["pos"]
	var at := Geology.nearest_dome(a.world.world_seed, Vector2(from.x, from.z))
	if at == Vector2.INF:
		return false
	var to := at - Vector2(from.x, from.z)
	var way := compass(to)
	var days := maxi(1, roundi(to.length() / maxf(1.0, float(c.get("walk_m_a_day", 2500.0)))))
	if not Journal.note(a, pid, "%s:%s|%d|%s" % [KEY, way, days, str(rec.get("name", "")).replace(":", "").replace("|", "")]):
		return false
	a.feedback.emit(pid, str(c.get("say", "%s, %s")) % [str(e.get("name", "")), way, days_words(days)])
	a.feedback.emit(pid, str(c.get("look", "")))
	return true


## The compass word for a direction on the ground (x east, y south).
static func compass(d: Vector2) -> String:
	return COMPASS[posmod(roundi(d.angle() / (TAU / 8.0)), 8)]


static func days_words(n: int) -> String:
	return "about a day's walk" if n <= 1 else "about %d days' walk" % n


## The journal line for a told direction ("north-west|2|Asha's band").
static func journal_text(id: String) -> String:
	var parts := id.split("|")
	if parts.size() < 3:
		return id
	return str(cfg().get("journal", "%s %s %s")) % [parts[2], parts[0], days_words(int(parts[1]))]
