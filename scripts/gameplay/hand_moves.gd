class_name HandMoves
extends RefCounted
## Crafting by hand moves (asked for by Block, 2026-12-28: "make all crafting
## an actual player process beyon just clicking"; question 109101: aim at the
## places that need work and sweep over them). A stage of a listed recipe
## (data/hand_moves.json) has one work spot for each of its hits, in order
## along the piece. A swing works the spot it was aimed at, and as many of the
## next ones as the player's practice covers (question 109102). In moves that
## go in order (winding, rolling) a spot done before an earlier one sits loose
## and costs a little quality, never the piece (question 109103).
##
## The spots done are a list of indexes in the order they were worked, kept
## where the hits are: the workpiece's "spots" on the ground, the job's in the
## hands (HandAssembly). A swing without a spot (a trip hammer, a test) works
## the next one. How the spots look and where they lie: HandMoveModels.

const MOVES := ["cut", "tie", "fit", "strike", "rub", "mix", "heat"]


static func cfg() -> Dictionary:
	return GameData.hand_moves()


## A recipe's entry in data/hand_moves.json, or {} when its steps are still
## counted hits.
static func craft(rid: String) -> Dictionary:
	return (cfg().get("recipes", {}) as Dictionary).get(rid, {})


## The look of stage `i` of a recipe: {"look", "move", "order", "hint", and
## what the recipe adds ("rod", "at")}, or {}.
static func look_of(rid: String, i: int) -> Dictionary:
	var ss: Array = craft(rid).get("stages", [])
	if i < 0 or i >= ss.size():
		return {}
	var out: Dictionary = (cfg()["looks"][str(ss[i]["look"])] as Dictionary).duplicate()
	out.merge(ss[i], true)
	return out


## The look of a workpiece's current stage, or {}.
static func stage_look(e: Dictionary) -> Dictionary:
	return look_of(str(e.get("recipe", "")), int(e.get("stage", 0)))


## Is this workpiece worked by aiming at spots now?
static func applies(e: Dictionary) -> bool:
	return e.get("type", "workpiece") == "workpiece" and not stage_look(e).is_empty()


## The spot a swing's target names, or -1 (none, or not a number).
static func spot_of(target: Dictionary) -> int:
	var s = target.get("spot", -1)
	return int(s) if typeof(s) == TYPE_INT else -1


## The spots done of a stage with `n` of them, in the order they were worked.
## `hits` decides how many: hits made without spots (an older save, a trip
## hammer) count from the first spot on.
static func done(holder: Dictionary, hits: int, n: int) -> Array:
	var out: Array = (holder.get("spots", []) as Array).duplicate()
	if out.size() > hits:
		out.resize(hits)
	var k := 0
	while out.size() < mini(hits, n) and k < n:
		if not out.has(k):
			out.append(k)
		k += 1
	return out


## The first spot not done yet, or -1.
static func next_spot(did: Array, n: int) -> int:
	for k in n:
		if not did.has(k):
			return k
	return -1


## True when a swing aimed at `spot` has nothing to do there.
static func refused(did: Array, n: int, spot: int) -> bool:
	return spot >= n or (spot >= 0 and did.has(spot))


## How many spots one stroke covers at this skill (question 109102).
static func pace(lv: float) -> int:
	var out := 1
	for p in cfg().get("pace", []):
		if lv >= float(p[0]):
			out = maxi(out, int(p[1]))
	return out


## One stroke: work `spot` (-1: the next one) and the ones after it, `count`
## in all. Changes `did` and returns how many places it left loose.
static func stroke(did: Array, n: int, spot: int, count: int, ordered: bool) -> int:
	var at := spot if spot >= 0 else next_spot(did, n)
	var loose := 0
	for c in count:
		if at < 0:
			break
		if ordered and next_spot(did, n) < at:
			loose = 1   # one jump is one mistake, however far the stroke reaches
		did.append(at)
		at = _after(did, n, at)
	return loose


## The next spot to do after `at`, going on along the piece and then back to
## what was left out; -1 when all are done.
static func _after(did: Array, n: int, at: int) -> int:
	for k in range(at + 1, n):
		if not did.has(k):
			return k
	return next_spot(did, n)


## Which of the spots done sit loose: worked while an earlier one was open.
static func loose_of(did: Array) -> Array:
	var out := []
	for i in did.size():
		for k in int(did[i]):
			var at := did.find(k)
			if at < 0 or at > i:
				out.append(did[i])
				break
	return out


## The quality line for loose places: [label, factor], or [] for none.
static func quality_line(wp: Dictionary, skill: float) -> Array:
	var n := int(wp.get("rough", 0))
	if n <= 0:
		return []
	var f := maxf(float(cfg()["rough_floor"]), 1.0 - float(cfg()["rough_loss"]) * n * Skills.mistake_mult(skill))
	return ["%d loose or uneven place%s" % [n, "" if n == 1 else "s"], f]


## data/hand_moves.json: every recipe is a steps recipe with a look for each
## stage, and every look is known here and to HandMoveModels.
static func validate(hm: Dictionary, recipes: Dictionary, errors: Array[String]) -> void:
	var looks: Dictionary = hm.get("looks", {})
	for k in looks:
		if not MOVES.has(str(looks[k].get("move", ""))):
			errors.append("hand_moves.json: look '%s' has no known move" % k)
		if str(looks[k].get("hint", "")) == "":
			errors.append("hand_moves.json: look '%s' needs a hint" % k)
		if not HandMoveModels.LOOKS.has(k):
			errors.append("hand_moves.json: nothing draws look '%s'" % k)
	for k in ["pace", "rough_loss", "rough_floor"]:
		if not hm.has(k):
			errors.append("hand_moves.json: needs '%s'" % k)
	var rs: Dictionary = hm.get("recipes", {})
	for rid in rs:
		var c: Dictionary = rs[rid]
		if not recipes.has(rid):
			errors.append("hand_moves.json: unknown recipe '%s'" % rid)
			continue
		var ss: Array = recipes[rid].get("stages", [])
		var ls: Array = c.get("stages", [])
		var rods: Array = c.get("rods", [])
		if ss.is_empty() or ls.size() != ss.size():
			errors.append("hand_moves.json: %s needs a look for each of its %d stages" % [rid, ss.size()])
			continue
		if rods.is_empty():
			errors.append("hand_moves.json: %s needs rods" % rid)
		for i in ls.size():
			var l: Dictionary = ls[i]
			if not looks.has(str(l.get("look", ""))):
				errors.append("hand_moves.json: %s has unknown look '%s'" % [rid, l.get("look", "")])
			if int(l.get("rod", 0)) >= rods.size():
				errors.append("hand_moves.json: %s stage %d names a rod it doesn't have" % [rid, i])
			if str(l.get("look", "")) == "notches" and (l.get("at", []) as Array).size() != int(ss[i]["hits"]):
				errors.append("hand_moves.json: %s stage %d needs a notch for each of its %d hits" % [rid, i, int(ss[i]["hits"])])
