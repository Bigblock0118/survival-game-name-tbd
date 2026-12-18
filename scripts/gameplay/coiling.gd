class_name Coiling
extends RefCounted
## Coil-built pottery (asked for by Block, 2026-12-17; Block chose hands-on
## coiling rows over ordered steps or a carving outline). A "coil" recipe has
## "coil": the pot's wall seen from the side, rows written top to bottom like
## a pattern ("..####.."), each row symmetric about the middle. The pot is
## built from the base up, one coil per row, in the crafting panel:
## - Left click a cell in the row being built lays that row's coil out to it
##   (mirrored on the other side). A coil laid wider or narrower than the
##   outline is an uneven wall: one mistake per cell off. A coil laid more
##   than one cell further out than the coil under it has nothing to sit on:
##   the wall sags (one more mistake).
## - Right click smooths the last coil down into the one under it. A coil
##   that is never smoothed in leaves a weak seam, which raises the chance the
##   pot cracks in the firing (Pottery). The base needs no smoothing.
## More than max_mistakes and the wall slumps: the clay comes back as a lump
## (the temper kneaded into it is lost). The recipe's "extras" (the rest of
## the clay) are taken when it is finished; the temper is kneaded in when the
## first coil is laid (Pottery.knead_temper) and kept in "taken" so
## abandoning the pot gives it back. Called through Workpieces.
##
## Workpiece keys: "w", "h", "laid": half-widths of the coils laid, from the
## base up; "joined": whether each was smoothed in; "mistakes", "strikes".


static func is_coil(r: Dictionary) -> bool:
	return not r.is_empty() and r.get("kind", "") == "coil"


static func start(wp: Dictionary, r: Dictionary) -> void:
	var rows: Array = r["coil"]
	wp["h"] = rows.size()
	wp["w"] = (rows[0] as String).length()
	wp["laid"] = []
	wp["joined"] = []
	wp["mistakes"] = 0


## Half the width (in cells) the outline wants for coil k, counted from the
## base (k = 0 is the bottom row).
static func target_half(r: Dictionary, k: int) -> int:
	var rows: Array = r["coil"]
	return (rows[rows.size() - 1 - k] as String).count("#") / 2


static func total(r: Dictionary) -> int:
	return (r["coil"] as Array).size()


static func laid_count(wp: Dictionary) -> int:
	return (wp.get("laid", []) as Array).size()


## The grid row (0 = top) of coil k.
static func row_of(wp: Dictionary, k: int) -> int:
	return int(wp["h"]) - 1 - k


## The coil a cell's row belongs to (0 = base), from its grid index.
static func coil_of(wp: Dictionary, cell: int) -> int:
	return int(wp["h"]) - 1 - cell / int(wp["w"])


## Half-width a click on this cell asks for: the cells from the middle out
## to it, whichever side it is on.
static func half_at(wp: Dictionary, cell: int) -> int:
	var w := int(wp["w"])
	var x := cell % w
	var mid := w / 2
	return x - mid + 1 if x >= mid else mid - x


## Whether coil k still needs smoothing into the one under it.
static func needs_join(wp: Dictionary, k: int) -> bool:
	var joined: Array = wp.get("joined", [])
	return k > 0 and k < joined.size() and not bool(joined[k])


static func seams(wp: Dictionary) -> int:
	var n := 0
	for k in laid_count(wp):
		if needs_join(wp, k):
			n += 1
	return n


static func done(wp: Dictionary) -> bool:
	var r := Crafting.recipe_of(wp)
	var n := laid_count(wp)
	return n >= total(r) and not needs_join(wp, n - 1)


## Why this click can't be done, or "". lay: left click (lay a coil) or right
## click (smooth the last one in).
static func refuse(wp: Dictionary, cell: int, lay: bool) -> String:
	var r := Crafting.recipe_of(wp)
	if not is_coil(r):
		return "This isn't coil-built."
	if cell < 0 or cell >= int(wp["w"]) * int(wp["h"]):
		return "Nothing there."
	var n := laid_count(wp)
	if not lay:
		if n == 0:
			return "Lay the base coil first (left click)."
		if n == 1:
			return "The base needs no smoothing: lay the next coil on it (left click)."
		if not needs_join(wp, n - 1):
			return "That coil is already smoothed in: lay the next one (left click)."
		return ""
	if n >= total(r):
		return "Every coil is laid: right click to smooth the rim in." if needs_join(wp, n - 1) else "The pot is built."
	if coil_of(wp, cell) != n:
		return "Build from the base up: lay coil %d of %d next (the lit row)." % [n + 1, total(r)]
	return ""


## Lay coil out to this cell (lay) or smooth the last coil in. Already
## checked with refuse. Returns {"mistake": int, "sag": bool, "done", "ruined"}.
static func work(wp: Dictionary, cell: int, lay: bool) -> Dictionary:
	var r := Crafting.recipe_of(wp)
	wp["strikes"] = int(wp.get("strikes", 0)) + 1
	var mistakes := 0
	var sag := false
	if lay:
		var k := laid_count(wp)
		var half := half_at(wp, cell)
		mistakes = absi(half - target_half(r, k))
		if k > 0 and half > int(wp["laid"][k - 1]) + 1:
			sag = true
			mistakes += 1
		(wp["laid"] as Array).append(half)
		(wp["joined"] as Array).append(k == 0)
	else:
		var joined: Array = wp["joined"]
		joined[joined.size() - 1] = true
	wp["mistakes"] = int(wp.get("mistakes", 0)) + mistakes
	var ruined := int(wp["mistakes"]) > int(r.get("max_mistakes", 3))
	return {"mistake": mistakes, "sag": sag, "done": not ruined and done(wp), "ruined": ruined}


## 0..1: coils laid and smoothed, out of all of them.
static func progress(wp: Dictionary) -> float:
	var r := Crafting.recipe_of(wp)
	var n := total(r)
	var got := 0
	for k in laid_count(wp):
		got += 1 if (k == 0 or not needs_join(wp, k)) else 0
	return float(got + laid_count(wp)) / float(maxi(2 * n, 1))


static func describe_line(wp: Dictionary) -> String:
	var r := Crafting.recipe_of(wp)
	var n := laid_count(wp)
	var next := "smooth coil %d in (right click)" % n if needs_join(wp, n - 1) else (
		"lay coil %d of %d (left click)" % [n + 1, total(r)] if n < total(r) else "done")
	var weak := seams(wp) - (1 if needs_join(wp, n - 1) else 0)
	return "%d of %d coils laid; next: %s.%s  Mistakes %d (more than %d and the wall slumps)." % [n, total(r), next,
		"" if weak <= 0 else "  %d weak seam%s." % [weak, "" if weak == 1 else "s"], int(wp.get("mistakes", 0)), int(r.get("max_mistakes", 3))]


## Hover text in the crafting panel for this cell.
static func hover_text(wp: Dictionary, cell: int) -> String:
	var r := Crafting.recipe_of(wp)
	var why := refuse(wp, cell, true)
	if why != "":
		var why2 := refuse(wp, cell, false)
		return why if why2 != "" else "Right click to smooth the last coil down into the one under it."
	var k := laid_count(wp)
	var half := half_at(wp, cell)
	var want := target_half(r, k)
	var bits := PackedStringArray()
	bits.append("Lay coil %d out to here: %d cells across (the outline wants %d)." % [k + 1, half * 2, want * 2])
	if half != want:
		bits.append("Uneven wall: %d mistake%s." % [absi(half - want), "" if absi(half - want) == 1 else "s"])
	if k > 0 and half > int(wp["laid"][k - 1]) + 1:
		bits.append("Too far out over the coil below: the wall sags (1 more mistake).")
	if needs_join(wp, k - 1):
		bits.append("The coil under it isn't smoothed in yet (right click first, or it leaves a weak seam).")
	return " ".join(bits)


## Data check for a coil recipe; returns error strings.
static func validate(w: String, r: Dictionary) -> Array:
	var out := []
	var rows: Array = r.get("coil", [])
	if rows.size() < 2:
		return ["%s: a coil recipe needs at least 2 'coil' rows" % w]
	var n := (rows[0] as String).length()
	if n % 2 != 0:
		out.append("%s: coil rows must be an even number of cells wide" % w)
	for y in rows.size():
		var row := str(rows[y])
		var hashes := row.count("#")
		var lead := row.length() - row.lstrip(".").length()
		var tail := row.length() - row.rstrip(".").length()
		if row.length() != n or row.replace("#", "").replace(".", "") != "" or hashes < 2 or lead != tail \
				or row.substr(lead, hashes) != "#".repeat(hashes):
			out.append("%s: coil row %d must be %d cells, one even run of # centred in dots" % [w, y, n])
	if float(r.get("seconds", 0.0)) <= 0.0:
		out.append("%s: a coil recipe needs seconds > 0 per coil" % w)
	return out
