class_name ButcheryCuts
extends RefCounted
## Butchery worked place by place (asked for by Block, 2026-12-29: "You follow
## lines on the carcass and the hide peels back. Clean cuts give a better hide,
## ragged ones a worse one."; docs/design/butchery.md). Each step of a carcass
## has one place for each of the swings in data/animals.json "carcass", and
## "butchery" there says how each verb looks. A stroke works the place it was
## aimed at, and as many of the next ones as practice covers (HandMoves.pace).
##
## Kept on the carcass: "work" how many places of this step are done, "spots"
## which ones in the order they were worked, and "rough", "thin" and "over" as
## on a hide (HandMoves). All but "work" go when the step is done. Only a skin
## or pelt gains or loses by how it was cut; nothing is ever lost.
##
## Rules only, no models: where the places lie is CarcassShape, how they look
## CarcassMarks.

const SKILL := "butcher"
## On a skin's stack, and what is made of it up to leather and fur: the factor
## its quality had from the cuts, since raw stock doesn't pass its quality on.
const CUT := "cut"
const SKILL_LINE := "Butchery skill"
const KEPT := ["spots", "rough", "thin", "over"]
const LOOKS := ["skin", "pluck", "open", "strips", "joint", "ring", "dots", "head"]


static func cfg() -> Dictionary:
	return GameData.animals_cfg("butchery")


## How the current step of carcass `e` is worked: {"look", "move", "hint", ...}, or {}.
static func look(e: Dictionary) -> Dictionary:
	return look_of(str(Butchery.current(e).get("verb", "")))


static func look_of(verb: String) -> Dictionary:
	var v: Dictionary = (cfg().get("verbs", {}) as Dictionary).get(verb, {})
	if v.is_empty():
		return {}
	var out: Dictionary = (cfg()["looks"][str(v["look"])] as Dictionary).duplicate()
	out.merge(v, true)
	return out


## Is this a carcass with a step left to cut?
static func applies(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "carcass" and not look(e).is_empty()


## What to do now, for the crosshair box.
static func words(e: Dictionary) -> String:
	var lk := look(e)
	if lk.is_empty():
		return ""
	var out := "%s." % lk["work_hint" if str(lk["look"]) == "skin" and done(e).size() >= line_of(total(e)) and line_of(total(e)) < total(e) else "hint"]
	var n := int(e.get("rough", 0))
	if n > 0:
		out += "\n%d nick%s so far: a little less quality" % [n, "" if n == 1 else "s"]
	return out


## The hands' move at place `k`: a skin is cut, then worked loose by hand.
static func move_at(e: Dictionary, k: int) -> String:
	var lk := look(e)
	return str(lk["work_move"]) if str(lk["look"]) == "skin" and k >= line_of(total(e)) else str(lk["move"])


## How many places the current step has.
static func total(e: Dictionary) -> int:
	return int(Butchery.current(e).get("swings", 0))


## The places done, in the order they were worked. A carcass from before
## (or one the tests start half done) counts its "work" from the first place.
static func done(e: Dictionary) -> Array:
	var n := total(e)
	return HandMoves.done(e, mini(int(e.get("work", 0)), n - 1), n)


## The places of a step in the groups they are worked in, [from, up to]: a
## skin's cut line and then its patches, the strips one beside the other, the
## joints one by one.
static func groups(lk: String, n: int) -> Array:
	match lk:
		"skin":
			var m := line_of(n)
			return [[0, n]] if m == n else [[0, m], [m, n]]
		"strips":
			return _split(n, clampi(roundi(n / 4.0), 1, 10))
		"joint":
			return _split(n, mini(n, 4 if n < 20 else 6))
		"head":
			return _split(n, mini(n, 2))
	return [[0, n]]


## `n` places in `k` groups as even as can be, the first ones the larger.
static func _split(n: int, k: int) -> Array:
	var out := []
	var at := 0
	for i in k:
		var size := n / k + (1 if i < n % k else 0)
		out.append([at, at + size])
		at += size
	return out


## How many of a skin's places are the cut along the belly and down the legs;
## the rest are patches to work loose.
static func line_of(n: int) -> int:
	return n if n <= 3 else maxi(2, roundi(n * float(cfg().get("line_share", 0.45))))


## The places that can be aimed at now. A belly is opened and a strip cut from
## one end on, so only the next place of each is there; a skin's patches come
## up once the cut round them is made. Along the cut any place can be reached,
## but one out of turn nicks the skin.
static func open_spots(lk: String, n: int, did: Array) -> Array:
	var out := []
	for g: Array in groups(lk, n):
		for k in range(int(g[0]), int(g[1])):
			if did.has(k):
				continue
			out.append(k)
			if lk == "open" or lk == "strips":
				break
		if lk == "skin" and not out.is_empty():
			break
	return out


## The places a stroke on a skin's cut line left ragged (drawn as nicks).
static func ragged(e: Dictionary) -> Array:
	var did := done(e)
	var out := HandMoves.loose_of(did.filter(func(k: int) -> bool: return k < line_of(total(e))))
	for k in e.get("thin", []):
		if not out.has(int(k)):
			out.append(int(k))
	return out


## One stroke of `pid` on carcass `e` at place `spot` (-1: the next one).
## Returns {"places", "untidy", "full"}, or {"no": true} for a place that is done.
static func stroke(a: GameAuthority, pid: int, e: Dictionary, spot: int) -> Dictionary:
	var n := total(e)
	var did := done(e)
	if HandMoves.refused(did, n, spot):
		return {"no": true}
	var lk := look(e)
	var cut := did.size()
	var skin := str(lk.get("look", "")) == "skin"
	var count := HandMoves.pace(a.skill_level(pid, SKILL)) if spot >= 0 else 1
	var loose := HandMoves.stroke(did, n, spot, count, skin and HandMoves.next_spot(did, n) < line_of(n))
	e["spots"] = did
	e["work"] = did.size()
	e.erase("over")
	if loose > 0:
		e["rough"] = int(e.get("rough", 0)) + loose
	return {"places": did.size() - cut, "untidy": loose > 0, "full": did.size() >= n}


## Going on over a patch that is loose already: the first time warns, the next
## nicks the skin (HandMoves.wear). Returns what the swing answers.
static func over(a: GameAuthority, pid: int, id: int, e: Dictionary, spot: int) -> Dictionary:
	var lk := look(e)
	if spot < line_of(total(e)) or str(lk.get("look", "")) != "skin":
		return {"ok": false, "reason": "spot"}
	var got := HandMoves.wear(e, lk, done(e), spot)
	if got == "":
		return {"ok": false, "reason": "spot"}
	a.feedback.emit(pid, str(lk["warn"] if got == "warn" else lk["worn"]))
	if got == "thin":
		a.entities.changed(id)
	return {"ok": true, "action": "butcher", "verb": Butchery.current(e)["verb"], "move": str(lk["work_move"]),
		"progress": float(e["work"]) / maxf(1.0, total(e))}


## The quality lines for a skin or pelt cut this way, [[label, factor], ...]:
## ragged places take a little off, a clean job adds a little, and so does skill.
static func hide_mods(a: GameAuthority, pid: int, e: Dictionary) -> Array:
	var lv := a.skill_level(pid, SKILL)
	var out := []
	var n := int(e.get("rough", 0))
	if n > 0:
		out.append(["%d nick%s in it, so a little less quality" % [n, "" if n == 1 else "s"], float(HandMoves.quality_line(e, lv)[1])])
	elif e.has("spots"):
		out.append(["Skinned cleanly, so a little better quality", float(cfg()["clean_bonus"])])
	if Skills.quality_mod(lv) > 1.0:
		out.append([SKILL_LINE, Skills.quality_mod(lv)])
	return out


## Marks the skin `st` with how it was cut, for what is made of it.
static func mark(st: Dictionary, mods: Array) -> void:
	if not mods.is_empty() and str(mods[0][0]) != SKILL_LINE:
		st[CUT] = float(mods[0][1])


## The quality line of a thing made from a skin cut this way.
static func cut_line(f: float) -> Array:
	return ["Cleanly skinned hide" if f >= 1.0 else "Nicked hide", f]


## Is this still a hide, leather or fur to make things from?
static func keeps_cut(st: Dictionary) -> bool:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return str(GameData.item(str(st["item"])).get("category", "")) == "material" and not parts.is_empty() \
		and str(GameData.material(str(parts[0]["material"])).get("category", "")) == "hide"


## Is item `id` the skin itself, whose quality follows the cuts?
static func is_hide(id: String) -> bool:
	return (cfg()["hides"] as Array).has(id)


## The step is over: what was kept about its cuts goes.
static func clear(e: Dictionary) -> void:
	for k: String in KEPT:
		e.erase(k)


## data/animals.json "butchery": every carcass verb has a look, every look its
## words, and "hides" lists each skin a Skin step gives.
static func validate(an: Dictionary, items: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = an.get("butchery", {})
	var looks: Dictionary = c.get("looks", {})
	var verbs: Dictionary = c.get("verbs", {})
	for k: String in looks:
		if not LOOKS.has(k):
			errors.append("animals.json butchery: nothing draws look '%s'" % k)
		if not HandMoves.MOVES.has(str((looks[k] as Dictionary).get("move", ""))):
			errors.append("animals.json butchery: look '%s' has no known move" % k)
		if str((looks[k] as Dictionary).get("hint", "")) == "":
			errors.append("animals.json butchery: look '%s' needs a hint" % k)
	for k in ["warn", "worn", "work_move", "work_hint"]:
		if str((looks.get("skin", {}) as Dictionary).get(k, "")) == "":
			errors.append("animals.json butchery: look 'skin' needs '%s'" % k)
	for v: String in verbs:
		if not looks.has(str((verbs[v] as Dictionary).get("look", ""))):
			errors.append("animals.json butchery: verb '%s' has unknown look '%s'" % [v, (verbs[v] as Dictionary).get("look", "")])
	if float(c.get("clean_bonus", 0.0)) < 1.0 or float(c.get("clean_bonus", 0.0)) > 1.1:
		errors.append("animals.json butchery: 'clean_bonus' must be 1 to 1.1")
	var hides: Array = c.get("hides", [])
	for h in hides:
		if not items.has(h):
			errors.append("animals.json butchery: unknown hide '%s'" % h)
	var carc: Dictionary = an.get("carcass", {})
	for kind: String in carc:
		if not carc[kind] is Dictionary:
			continue
		for st: Dictionary in (carc[kind] as Dictionary).get("steps", []):
			if not verbs.has(str(st.get("verb", ""))):
				errors.append("animals.json carcass %s: verb '%s' has no look under 'butchery'" % [kind, st.get("verb", "")])
			elif str((verbs[str(st["verb"])] as Dictionary)["look"]) == "skin" and not (st.get("gives", []) as Array).is_empty() \
					and not hides.has(st["gives"][0][0]):
				errors.append("animals.json carcass %s: '%s' isn't in butchery 'hides'" % [kind, st["gives"][0][0]])
