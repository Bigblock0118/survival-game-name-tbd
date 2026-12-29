class_name CKeyHints
extends RefCounted
## What C is set to for the held item, shown at the end of the right-click
## line so a setting never works silently (Block, question 2104 (a)). The
## order follows Player._cycle_pitch: the first meaning that applies to the
## item is the one C changes. `s` is Player.c_settings(): inset, roof_pitch,
## fitted, marker, mark, beam_pitch, flip (BuildFlip's words for a big thing
## picked to go up either way round). "" when C means nothing
## for it.


static func text(item: String, s: Dictionary) -> String:
	if item == "":
		return ""
	if str(s.get("flip", "")) != "":
		return str(s["flip"])
	var first := ItemDefs.places_shape(item)
	if first >= 0 and BlockRegistry.property(first, "inset") != "":
		return "flush" if str(s.get("inset", "middle")) == "flush" else "middle"
	if Roofs.is_cover_item(item) and not Roofs.cover_of(item).has("over"):
		var t := "%s pitch" % Beams.pitch_words(str(s.get("roof_pitch", "1_1")))
		return t
	if bool(s.get("marker", false)) and TrailMarkers.marks_with(item):
		return "trail cairn" if TrailMarkers.is_stone(item) else "trail marker"   # TrailMarkers (question 2110)
	if DryStone.fits(item):
		var fit := bool(s.get("fitted", false))
		if DryStone.mortar_of(item) != "":
			return "brick wall" if fit else "hearth"
		return "fitted" if fit else "loose"
	if Paint.is_paint(item):
		var mark := str(s.get("mark", "hand"))
		return Paint.mark_name(mark)
	if Beams.is_run_item(item):
		var p := str(s.get("beam_pitch", ""))
		if p != "":
			return "rafter, %s" % Beams.pitch_words(p)
		return "level beam" if Beams.can_level(item) else "pitch automatic"
	return ""


## True when C changes something about `item` in the main hand.
static func sets(item: String, s: Dictionary) -> bool:
	return TrailMarkers.marks_with(item) or text(item, s) != ""


## The right-click action with C's setting added to its text.
static func add_to(action: Array, item: String, s: Dictionary) -> Array:
	if action.size() < 2 or s.is_empty():
		return action
	var c := text(item, s)
	if c == "":
		return action
	var out := action.duplicate()
	out[1] = "%s  (C: %s)" % [str(action[1]), c]
	return out
