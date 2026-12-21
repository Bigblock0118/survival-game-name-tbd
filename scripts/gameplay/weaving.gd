class_name Weaving
extends RefCounted
## Weaving and twining (M4.1, placed by Block: "its own pattern system (over and
## under on a grid), for mats, baskets and fish traps from withies"; Block chose
## clicking each crossing to match, 2026-12-16). A "weave" recipe has "weave":
## rows of "X" (the weft passes over the warp there) and "O" (under). The grid
## is worked row by row: left click passes the weft over a crossing, right
## click under it. A crossing that doesn't match the pattern is a mistake (it
## costs quality like a knapping mistake); more than max_mistakes and the work
## is unpicked: you get the stock back, nothing else is used. The "extras" are
## taken when it is finished. Called through Workpieces and GameAuthority.
##
## Workpiece keys: "w", "h", "woven": one character per crossing, " " not yet
## woven, "X"/"O" as woven (lower case "x"/"o" where it doesn't match).


static func is_weave(r: Dictionary) -> bool:
	return not r.is_empty() and r.get("kind", "") == "weave"


static func start(wp: Dictionary, r: Dictionary) -> void:
	var rows: Array = r["weave"]
	wp["h"] = rows.size()
	wp["w"] = (rows[0] as String).length()
	wp["woven"] = " ".repeat(int(wp["w"]) * int(wp["h"]))
	wp["mistakes"] = 0


static func target(r: Dictionary, wp: Dictionary, i: int) -> String:
	var w := int(wp["w"])
	return (r["weave"][i / w] as String)[i % w]


static func total(r: Dictionary) -> int:
	var rows: Array = r["weave"]
	return rows.size() * (rows[0] as String).length()


static func woven_count(wp: Dictionary) -> int:
	var s: String = wp.get("woven", "")
	return s.length() - s.count(" ")


## The row being worked: the first with a crossing not yet woven.
static func current_row(wp: Dictionary) -> int:
	var s: String = wp.get("woven", "")
	var i := s.find(" ")
	return -1 if i < 0 else i / int(wp["w"])


static func refuse(wp: Dictionary, i: int) -> String:
	var r := Crafting.recipe_of(wp)
	if not is_weave(r):
		return "This isn't woven."
	var s: String = wp.get("woven", "")
	if i < 0 or i >= s.length():
		return "Nothing there."
	if s[i] != " ":
		return "That turn is already twisted." if Twisting.is_twist(r) else "That crossing is already woven."
	if i / int(wp["w"]) != current_row(wp):
		if Twisting.is_twist(r):
			return "Twist strand by strand: finish strand %d first." % (current_row(wp) + 1)
		return "Weave row by row: finish row %d first." % (current_row(wp) + 1)
	return ""


## Pass the weft over (true) or under (false) crossing i (already checked
## with refuse). Returns {"mistake": bool, "done": bool, "ruined": bool}.
static func cross(wp: Dictionary, i: int, over: bool) -> Dictionary:
	var r := Crafting.recipe_of(wp)
	var want := target(r, wp, i)
	var got := "X" if over else "O"
	var bad := got != want
	var s: String = wp["woven"]
	wp["woven"] = s.substr(0, i) + (got.to_lower() if bad else got) + s.substr(i + 1)
	wp["strikes"] = int(wp.get("strikes", 0)) + 1
	if bad:
		wp["mistakes"] = int(wp.get("mistakes", 0)) + 1
	var ruined := int(wp["mistakes"]) > int(r.get("max_mistakes", 3))
	return {"mistake": bad, "done": not ruined and current_row(wp) < 0, "ruined": ruined}


static func progress(wp: Dictionary) -> float:
	var r := Crafting.recipe_of(wp)
	return float(woven_count(wp)) / float(maxi(total(r), 1))


static func describe_line(wp: Dictionary) -> String:
	var r := Crafting.recipe_of(wp)
	var row := current_row(wp)
	var wd := Twisting.words(r)
	return "%d of %d %s %s%s.  Mistakes %d (more than %d and it %s)." % [woven_count(wp), total(r), wd["units"], wd["done"],
		"" if row < 0 else ", %s %d of %d" % [wd["row"], row + 1, int(wp["h"])], int(wp.get("mistakes", 0)), int(r.get("max_mistakes", 3)),
		"comes apart" if Twisting.is_twist(r) else "must be unpicked"]


## Data check for a weave recipe; returns error strings.
static func validate(w: String, r: Dictionary) -> Array:
	var out := []
	var rows: Array = r.get("weave", [])
	if rows.is_empty():
		return ["%s: a weave recipe needs 'weave' rows" % w]
	var n := (rows[0] as String).length()
	for y in rows.size():
		var row := str(rows[y])
		if row.length() != n or row.replace("X", "").replace("O", "") != "":
			out.append("%s: weave row %d must be %d crossings of X (over) or O (under)" % [w, y, n])
	if float(r.get("seconds", 0.0)) <= 0.0:
		out.append("%s: a weave recipe needs seconds > 0 per crossing" % w)
	return out
