extends RefCounted
## The first-time tips for added content (Block, 2026-12-28: "make sure tips
## and hints follow through all added content"; FirstTips, data/tips.json).
## Every field guide page has a tip or a reason in no_tip, so a new feature
## can't arrive without one; each tip's triggers name things the game has;
## and a tip shows once.

## The HUD badges' names a tip may wait for (HudStatus), and "ill" for any
## food poisoning.
const STATUS := ["Smoky", "Losing heat", "Warming up", "Heating up", "Cooling down", "Heavy load", "Mending",
	"Aches eased", "Sprained ankle", "Asleep", "ill", "friend asleep"]
## Entity types the target box handles itself (TargetHints._entity), beside
## the registered systems', and the trading people.
const ENTITY_TYPES := ["animal", "beehive", "carcass", "fire", "item", "light", "log", "mortar", "plant", "rack",
	"storage", "stump", "trap", "tree", "vessel", "woodpile", "workpiece", "person"]


static func run(t) -> void:
	print("-- first-time tips for added content")
	_coverage(t)
	_triggers(t)
	_once(t)
	_beside_the_ladder(t)


static func _coverage(t) -> void:
	var tipped := {}
	for id in GameData.tips():
		tipped[str(GameData.tips()[id]["page"])] = true
	var missing: Array = []
	var both: Array = []
	for ch in GameData.guide_chapters():
		for e in (ch as Dictionary).get("entries", []):
			var page := str(e["id"])
			if not tipped.has(page) and not GameData.no_tip().has(page):
				missing.append(page)
			if tipped.has(page) and GameData.no_tip().has(page):
				both.append(page)
	t.check(missing.is_empty(), "every field guide page has a tip or a reason for none: add one in data/tips/<feature>.json (missing: %s)" % str(missing))
	t.check(both.is_empty(), "no page is both tipped and listed as needing no tip (%s)" % str(both))


static func _triggers(t) -> void:
	var types := ENTITY_TYPES.duplicate()
	types.append_array(Systems.types())
	var bad: Array = []
	for id in GameData.tips():
		var when: Dictionary = GameData.tips()[id]["when"]
		for type in when.get("aim_entity", []):
			if not types.has(str(type)):
				bad.append("%s: %s" % [id, type])
		for name in when.get("status", []):
			if not STATUS.has(str(name)):
				bad.append("%s: %s" % [id, name])
		for kind in when.get("aim", []):
			if not ["water", "voxel", "entity", "channel", "frost", "raided", "milkable", "moulting", "camp_work", "camp_fire", "camp_visitor", "village", "stone_village"].has(str(kind)):
				bad.append("%s: %s" % [id, kind])
	t.check(bad.is_empty(), "tip triggers name entity types, badges and targets the game has (%s)" % str(bad))


## Run the clock on in quarter seconds, as frames would; what showed last.
static func _run_for(first: FirstTips, f: Dictionary, gone: Dictionary, tips: Dictionary, seconds: float) -> Dictionary:
	var out := {}
	for i in roundi(seconds / 0.25):
		f["now"] = float(f["now"]) + 0.25
		out = first.next(f, gone, tips)
	return out


static func _once(t) -> void:
	var tips := {
		"held": {"page": "pottery", "when": {"have": ["clay"]}, "text": "carried"},
		"seen": {"page": "traps", "when": {"aim_entity": ["trap"]}, "text": "looked at"},
	}
	var first := FirstTips.new()
	var f := {"have": {"clay": 2}, "aim": "entity", "aim_entity": "trap", "aim_blocks": [], "status": []}
	t.check(first.next(f, {}, tips).is_empty(), "without a time, nothing runs")
	f["now"] = 100.0
	var shown := first.next(f, {}, tips)
	t.check(shown.get("id", "") == "tip:seen", "what is looked at comes before what is carried (%s)" % str(shown))
	f["aim_entity"] = ""
	f["quiet"] = true
	t.check(_run_for(first, f, {}, tips, 30.0).is_empty() and not first.met.has("seen"), "while the box shows no hints a tip isn't used up")
	f["quiet"] = false
	t.check(_run_for(first, f, {}, tips, FirstTips.MET_S + 0.5).get("id", "") == "tip:seen" and first.met.has("seen"),
		"a tip stays after the thing is out of sight, and counts as met")
	_run_for(first, f, {}, tips, FirstTips.SHOW_S)
	t.check(first.current == "" and first.next(f, {}, tips).is_empty(), "then a quiet spell for the next-step hint")
	t.check(_run_for(first, f, {}, tips, FirstTips.GAP_S + 1.0).get("id", "") == "tip:held", "then the next unmet tip")
	first.dismissed("tip:held")
	f["aim_entity"] = "trap"
	t.check(_run_for(first, f, {"tip:held": true}, tips, FirstTips.GAP_S + 5.0).is_empty(), "H closes it, and neither it nor a met tip comes back")
	first.forget()
	t.check(first.next(f, {}, tips).get("id", "") == "tip:seen", "turning hints back on shows them again")


static func _beside_the_ladder(t) -> void:
	var h := ProgressHints.new(false)
	var f := {"have": {"clay": 2, "fire_drill": 1, "chert_flake": 1}, "held": "", "aim": "", "pos": Vector3(108, 40, 128),
		"fire": true, "sheltered": false, "now": 5.0, "aim_entity": "", "aim_blocks": [], "status": []}
	var got := h.hint(f)
	t.check(str(got.get("id", "")).begins_with(FirstTips.PREFIX), "after the first fire, a new thing's tip comes before the next step (%s)" % str(got))
	h.dismiss(str(got.get("id", "")))
	f["now"] = 5.25
	f["hidden"] = {str(got.get("id", "")): true}
	t.check(not str(h.hint(f).get("id", "")).begins_with(FirstTips.PREFIX), "H closes it and the next-step hint is back")
	var a: GameAuthority = t.authority
	var facts := ProgressHints.facts(a, 1, {}, {"class": "none"})
	t.check(facts.has("aim_entity") and facts.has("aim_blocks") and not facts.has("now"),
		"the facts carry what the tips read; only the live HUD adds the time that runs them")
