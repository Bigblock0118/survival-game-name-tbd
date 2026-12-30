class_name FirstTips
extends RefCounted
## One-line tips for added content (asked for by Block, 2026-12-28: "make
## sure tips and hints follow through all added content"). The first time the
## local player carries, looks at or feels something, its tip shows in the
## tips box for SHOW_S seconds, then never again (the coordinator's pick
## "Once, when first met", not yet Block's own). The tips are data:
## data/tips.json and data/tips/<feature>.json (docs/design/progression-hints.md).
## Read-only: ProgressHints asks it for the line and keeps what has been met.

const SHOW_S := 20.0   # seconds a tip stays in the box
const GAP_S := 30.0    # quiet after it, so the next-step hint gets a look in
const MET_S := 3.0     # shown this long, it counts as met
const PREFIX := "tip:"   # in the hint id, so H and the next-step ids never meet
## What a tip's "when" may name. Any one of them brings the tip up.
const TRIGGERS := ["aim_entity", "aim_block", "aim", "status", "have"]

var met := {}        # tip id -> true
var current := ""    # the tip showing, "" for none
var left := 0.0      # seconds it has left
var wait := 0.0      # quiet left before the next
var _last := -1.0
var _index := {}     # trigger -> name -> [tip ids], in file order
var _from: Variant = null


## {"id", "text"} of the tip to show now, or {}. f: "now" (seconds, added by
## main; without it nothing runs, so the journal and tests see the ladder alone), "quiet" (the box isn't showing hints), "have", "aim", "channel" (water in ground the player dug is looked at), "frost" (white ground is looked at),
## "aim_entity", "aim_blocks", "status". `gone` holds the ids hidden with H.
## True in "saved" when `met` changed.
func next(f: Dictionary, gone: Dictionary, tips: Dictionary) -> Dictionary:
	if not f.has("now"):
		return {}
	var now := float(f["now"])
	# A gap (paused, hints off, another line on top) doesn't use a tip up.
	var dt := 0.0 if _last < 0.0 else clampf(now - _last, 0.0, 0.25)
	_last = now
	if bool(f.get("quiet", false)):
		return {}
	var saved := false
	if current != "" and (gone.has(PREFIX + current) or not tips.has(current)):
		current = ""
		wait = GAP_S
		saved = true
	if current == "":
		if wait > 0.0:
			wait -= dt
			return {"saved": saved} if saved else {}
		current = _find(f, gone, tips)
		if current == "":
			return {}
		left = SHOW_S
		dt = 0.0
	left -= dt
	if not met.has(current) and left <= SHOW_S - MET_S:
		met[current] = true
		saved = true
	var out := {"id": PREFIX + current, "text": str(tips[current]["text"]), "saved": saved}
	if left <= 0.0:
		met[current] = true
		current = ""
		wait = GAP_S
		out["saved"] = true
	return out


## H on the tip showing: it closes at once. The world keeps it hidden
## (HiddenHints); it counts as met only if it was up MET_S seconds.
func dismissed(id: String) -> void:
	if current == id.trim_prefix(PREFIX):
		current = ""
		wait = GAP_S


## Every tip again (Options, hints turned back on).
func forget() -> void:
	met.clear()
	current = ""
	wait = 0.0


## The first unmet tip something here brings up: what is looked at first, then
## how the player feels, then what is carried.
func _find(f: Dictionary, gone: Dictionary, tips: Dictionary) -> String:
	if _from == null or not is_same(_from, tips):
		_build(tips)
	var here := {
		"aim_entity": [str(f.get("aim_entity", ""))],
		"aim_block": f.get("aim_blocks", []),
		"aim": [str(f.get("aim", ""))] + (["channel"] if f.get("channel", false) else []) + (["frost"] if f.get("frost", false) else []) + (["raided"] if f.get("raided", false) else []) + [str(f.get("herd", "")), str(f.get("camp", ""))],
		"status": f.get("status", []),
		"have": (f.get("have", {}) as Dictionary).keys(),
	}
	for trigger in TRIGGERS:
		var at: Dictionary = _index.get(trigger, {})
		for name in here[trigger]:
			for id in at.get(str(name), []):
				if not met.has(id) and not gone.has(PREFIX + str(id)):
					return str(id)
	return ""


func _build(tips: Dictionary) -> void:
	_from = tips
	_index = {}
	for id in tips:
		var when: Dictionary = tips[id].get("when", {})
		for trigger in when:
			var at: Dictionary = _index.get_or_add(trigger, {})
			for name in when[trigger]:
				(at.get_or_add(str(name), []) as Array).append(id)
