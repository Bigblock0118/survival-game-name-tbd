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

const MOVES := ["cut", "slice", "tie", "fit", "strike", "rub", "mix", "heat"]
const PARTS_DIR := "res://data/hand_moves/"


static func cfg() -> Dictionary:
	return GameData.hand_moves()


## Puts data/hand_moves/*.json (one file per slice) into `hm`: "looks",
## "shapes", "sets" and "forms" beside its own, and each recipe of a "groups" entry as a
## recipe of its own. A name given twice is an error.
static func merge_parts(hm: Dictionary, errors: Array[String]) -> void:
	for path in DataParts.files(PARTS_DIR):
		var d := DataParts.read(path, errors)
		var add := {"looks": d.get("looks", {}), "shapes": d.get("shapes", {}), "sets": d.get("sets", {}), "forms": d.get("forms", {}), "recipes": {}}
		for g: Dictionary in d.get("groups", []):
			var entry := g.duplicate()
			entry.erase("recipes")
			for rid in g.get("recipes", []):
				if (add["recipes"] as Dictionary).has(rid):
					errors.append("%s: recipe '%s' is in two groups" % [path.get_file(), rid])
				add["recipes"][rid] = entry
		for t in add:
			if not hm.has(t):
				hm[t] = {}
			for k in add[t]:
				if (hm[t] as Dictionary).has(k):
					errors.append("%s: %s '%s' is there already" % [path.get_file(), t, k])
				hm[t][k] = add[t][k]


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
	var sg: Dictionary = ss[i] if ss[i] is Dictionary else {"look": ss[i]}   # a group's stages are just names
	var out: Dictionary = (cfg()["looks"][str(sg["look"])] as Dictionary).duplicate()
	out.merge(sg, true)
	return out


## The look of a workpiece's current stage, or {}. A big thing laid down before
## it was put up piece by piece (BuildSites) goes on as counted hits.
static func stage_look(e: Dictionary) -> Dictionary:
	if craft(str(e.get("recipe", ""))).has("site") and not BuildSites.is_site(e):
		return {}
	return look_of(str(e.get("recipe", "")), int(e.get("stage", 0)))


## Is this workpiece worked by aiming at spots now?
static func applies(e: Dictionary) -> bool:
	return e.get("type", "workpiece") == "workpiece" and not stage_look(e).is_empty()


## The spot a swing's target names, or -1 (none, or not a number).
static func spot_of(target: Dictionary) -> int:
	var s = target.get("spot", -1)
	return int(s) if typeof(s) == TYPE_INT else -1


## Whether a swing's target says the aim stayed on a patch that is done (wear).
static func over_of(target: Dictionary) -> bool:
	var v = target.get("over", false)
	return v is bool and v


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


## Staying on a patch of skin that is done already ("wears" looks: "a hide
## scraped thin gives a worse item, but you never lose it", question 109103).
## The first stroke too many only warns, the next wears the patch thin, once a
## patch: "warn", "thin" or "" for nothing to wear.
static func wear(holder: Dictionary, look: Dictionary, did: Array, spot: int) -> String:
	if not bool(look.get("wears", false)) or not did.has(spot) or (holder.get("thin", []) as Array).has(spot):
		return ""
	if int(holder.get("over", -1)) != spot:
		holder["over"] = spot
		return "warn"
	holder.erase("over")
	var thin: Array = holder.get("thin", [])
	thin.append(spot)
	holder["thin"] = thin
	holder["rough"] = int(holder.get("rough", 0)) + 1
	return "thin"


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
	return ["%d loose, thin or uneven place%s" % [n, "" if n == 1 else "s"], f]


## data/hand_moves.json: every recipe is a steps recipe with a look for each
## stage, and every look is known here and to HandMoveModels.
static func validate(hm: Dictionary, recipes: Dictionary, errors: Array[String]) -> void:
	var looks: Dictionary = hm.get("looks", {})
	for k in looks:
		if not MOVES.has(str(looks[k].get("move", ""))):
			errors.append("hand_moves.json: look '%s' has no known move" % k)
		if str(looks[k].get("hint", "")) == "":
			errors.append("hand_moves.json: look '%s' needs a hint" % k)
		if not HandMoveModels.LOOKS.has(k) and not HideMoveModels.LOOKS.has(k) and not ClayMoveModels.LOOKS.has(k) \
				and not VesselMoveModels.LOOKS.has(k) and not HaftMoveModels.LOOKS.has(k) and not PieceMoveModels.LOOKS.has(k) \
				and not BuildParts.LOOKS.has(k) and not SoftMoveModels.LOOKS.has(k):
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
		var ss := Crafting.stages(recipes[rid])   # a repair is one stage
		var ls: Array = c.get("stages", [])
		var rods: Array = c.get("rods", [])
		if ss.is_empty() or ls.size() != ss.size():
			errors.append("hand_moves.json: %s needs a look for each of its %d stages" % [rid, ss.size()])
			continue
		if c.has("site"):
			BuildParts.validate(rid, c, recipes[rid], looks, errors)
			continue
		if c.has("clay"):
			_validate_clay(hm, rid, c, ss, errors)
			continue
		if c.has("piece"):
			PieceForms.validate(hm, rid, c, errors)
			continue
		if c.has("vessel"):
			for l in ls:
				if not VesselMoveModels.LOOKS.has(str(l)):
					errors.append("hand_moves.json: %s has look '%s', which a vessel can't show" % [rid, l])
			continue
		if c.has("soft"):
			if SoftMoveModels.form(str((c["soft"] as Dictionary).get("form", ""))) == null:
				errors.append("hand_moves.json: %s has unknown form '%s'" % [rid, c["soft"].get("form", "")])
			for i in ls.size():
				if not SoftMoveModels.LOOKS.has(str((ls[i] as Dictionary).get("look", "") if ls[i] is Dictionary else ls[i])):
					errors.append("hand_moves.json: %s has look '%s', which isn't one of a basket's, net's, cord's or bundle's" % [rid, ls[i]])
			continue
		var sheet := str(c.get("sheet", ""))
		if sheet == "" and rods.is_empty():
			errors.append("hand_moves.json: %s needs rods or a sheet" % rid)
		if sheet != "" and sheet != "hide" and not (hm.get("shapes", {}) as Dictionary).has(sheet):
			errors.append("hand_moves.json: %s has unknown shape '%s'" % [rid, sheet])
		for i in ls.size():
			var l: Dictionary = ls[i] if ls[i] is Dictionary else {"look": ls[i]}
			if sheet != "":
				if not HideMoveModels.LOOKS.has(str(l["look"])):
					errors.append("hand_moves.json: %s has look '%s', which a sheet can't show" % [rid, l["look"]])
				continue
			if not looks.has(str(l.get("look", ""))):
				errors.append("hand_moves.json: %s has unknown look '%s'" % [rid, l.get("look", "")])
			if int(l.get("rod", 0)) >= rods.size():
				errors.append("hand_moves.json: %s stage %d names a rod it doesn't have" % [rid, i])
			if str(l.get("look", "")) == "notches" and (l.get("at", []) as Array).size() != int(ss[i]["hits"]):
				errors.append("hand_moves.json: %s stage %d needs a notch for each of its %d hits" % [rid, i, int(ss[i]["hits"])])


## A craft that starts from clay: its start and looks are drawn, the shapes
## are there, and a set has a brick or stone for each hit.
static func _validate_clay(hm: Dictionary, rid: String, c: Dictionary, ss: Array, errors: Array[String]) -> void:
	if not ClayMoveModels.STARTS.has(str(c["clay"])):
		errors.append("hand_moves.json: %s has unknown start '%s'" % [rid, c["clay"]])
	var ls: Array = c["stages"]
	for i in ls.size():
		var l: Dictionary = ls[i] if ls[i] is Dictionary else {"look": ls[i]}
		var look := str(l.get("look", ""))
		if not ClayMoveModels.LOOKS.has(look):
			errors.append("hand_moves.json: %s has look '%s', which clay can't show" % [rid, look])
		for w in ["lay", "smooth"]:   # the words for the two clicks (ClayForm)
			if not ClayForm.PLAIN.has(look) and str((hm.get("looks", {}) as Dictionary).get(look, {}).get(w, "")) == "" and not (w == "smooth" and ClayForm.SINGLE.has(look)):
				errors.append("hand_moves.json: look '%s' needs '%s', what that click does" % [look, w])
		if l.has("tone") and not Color.html_is_valid(str(l["tone"])):
			errors.append("hand_moves.json: %s has a tone that is no colour, '%s'" % [rid, l["tone"]])
		if look in ["shape", "hollow", "pegs"] and not (hm.get("shapes", {}) as Dictionary).has(str(l.get("shape", ""))):
			errors.append("hand_moves.json: %s has unknown shape '%s'" % [rid, l.get("shape", "")])
		if look == "set" and ((hm.get("sets", {}) as Dictionary).get(str(l.get("set", "")), []) as Array).size() != int(ss[i]["hits"]):
			errors.append("hand_moves.json: %s stage %d needs a set with a piece for each of its %d hits" % [rid, i, int(ss[i]["hits"])])
