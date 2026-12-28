class_name DetailLines
## Which lines of an item's details are the working-out of its quality: hidden
## behind a button on the inventory screen, so what the item is and does reads
## first (Block, 2026-12-28: "somewhat simplified... as well as the exact data
## for when it's needed").

const STARTS: Array[String] = ["Stage: ", "Weighted mean ", "How it was made: ", "Limited by the ", "Stack average "]


## {"short": lines always shown, "full": every line}. `ranking` is how the
## item's materials rank (MaterialAdvice), part of the full view only.
static func split(lines: PackedStringArray, ranking: PackedStringArray) -> Dictionary:
	var short := PackedStringArray()
	for l in lines:
		if not _working(l) and not ranking.has(l) and l != "How its materials rank:":
			short.append(l)
	return {"short": short, "full": lines}


static func _working(l: String) -> bool:
	# Indented lines are the parts' own figures; what a basket holds stays.
	if l.begins_with("  ") and not l.begins_with("  contains: "):
		return true
	for s in STARTS:
		if l.begins_with(s):
			return true
	return false
