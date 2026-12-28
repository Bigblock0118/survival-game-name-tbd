class_name MaterialAdvice
extends RefCounted
## Which materials work best for which tools (Block, 2026-12-23: "we need
## clearer indication of which material work best for which tools").
##
## Every part of an item has a role (an edge, a haft, a binding) that scores
## its material 0-100 (Quality.suitability). This helper ranks the materials a
## part can really be made of, traced back through how the item is made, and
## words the ranking for the field guide (each item's "Best materials", the
## "Choosing materials" page), the inventory details ("Good for", "This tool's
## parts") and the knapping and carving list ("This flint: ...").
##
## A part's possible materials: the item's own "material", the part's
## "materials" list, the item's "by_material" stones (the knapping stone), or
## what the recipes that make it pass on from their stock (a stick's wood to
## the haft, the haft's wood to the axe). Raw stock nobody makes (a stick
## picked up) keeps its own default material, except wood (sticks, poles and
## billets come from any tree) and the items in VARIES.
##
## Materials are scored in the part's own condition (seasoned wood, sound
## stone, retted fibre); one of another category (copper or bone for an edge)
## in its best condition. Edge life is the durability factor of the edge
## material (ToolDefs.edge_mult): it counts only on the part the tool's form
## names as its edge.

## A material scoring below this for a part is no real choice (soil for a clay body).
const MIN_Q := 10.0
## Item categories whose parts the "Good for" lines and the guide table rank.
const TOOL_CATEGORIES := ["tool", "ammo"]
## How a category's materials are counted ("the best of 6 stones").
const PLURALS := {"stone": "stones", "wood": "woods", "fibre": "fibres", "bone": "bone and antler kinds",
	"metal": "metals", "hide": "hides", "bulk": "materials"}
const CACHE := "material_advice_cache"
## What each role's tools are, for the crosshair box's short line
## ("Yew: the best wood for bows and hafts"); other roles use their name.
const ROLE_USES := {"cutting_edge": "blades", "chopping_edge": "axes", "haft": "hafts",
	"digging_point": "digging sticks", "spade_blade": "spades", "club": "clubs",
	"bow_limb": "bows", "shaft": "arrows", "friction": "fire drills", "binding": "bindings",
	"percussor": "hammerstones", "bone_tool": "awls and needles", "withy": "maul handles", "vessel_wall": "panning dishes"}
## Uses named in that line at most ("... and more" past them).
const SHORT_USES := 3
## How one material of a category is called in that line.
const SINGULARS := {"stone": "stone", "wood": "wood", "fibre": "fibre", "bone": "bone", "metal": "metal", "hide": "hide"}
## Raw stock nobody makes whose material still varies besides wood, and what
## it can be. None now: the bank cobbles a hammerstone is struck from are
## knapping stones, whose by_material lists their stones (Block, 2026-12-25),
## and a recipe's "stones" keeps only the ones it takes.
const VARIES := {}


static func _cache() -> Dictionary:
	if not Engine.has_meta(CACHE):
		Engine.set_meta(CACHE, {})
	return Engine.get_meta(CACHE)


## The index of the part of `iid` with `role`, else 0 for a one-part item, else -1.
static func _part_index(iid: String, role: String) -> int:
	var parts: Array = GameData.item(iid).get("parts", [])
	for i in parts.size():
		if str((parts[i] as Dictionary).get("role", "")) == role:
			return i
	return 0 if parts.size() == 1 else -1


## Where part `idx` of `iid` gets its material: {"mats": the materials it can
## be (null: any the role takes), "chain": the items its material passes
## through on the way, `iid` first}.
static func part_source(iid: String, idx: int, depth := 0) -> Dictionary:
	var key := "src|%s|%d" % [iid, idx]
	var cache := _cache()
	if depth == 0 and cache.has(key):
		return cache[key]
	var d := GameData.item(iid)
	var parts: Array = d.get("parts", [])
	var chain: Array[String] = [iid]
	var res := {"mats": null, "chain": chain}
	if idx < 0 or idx >= parts.size():
		res["mats"] = []
	elif d.has("material"):
		res["mats"] = [str(d["material"])]
	elif (parts[idx] as Dictionary).has("materials"):
		res["mats"] = ((parts[idx] as Dictionary)["materials"] as Array).duplicate()
	elif parts.size() == 1 and d.has("by_material") and str(GameData.material(str((parts[0] as Dictionary).get("default", ""))).get("category", "")) == "metal":
		res["mats"] = [str((parts[0] as Dictionary)["default"])]   # a metal piece is whatever metal was worked (copper, bronze, iron): no choice to advise
	elif parts.size() == 1 and d.has("by_material"):
		res["mats"] = (d["by_material"] as Dictionary).keys()
	elif depth <= 5:
		var role := str((parts[idx] as Dictionary).get("role", ""))
		var mats := []
		var traced := false
		var any_mat := false
		var sources: Array = []   # [item, part index] its material comes from
		for other in DataLookups.fired_from(iid):
			sources.append([other, _part_index(other, role)])
		for rid in GameData.recipes_making(iid):
			var r := GameData.recipe(rid)
			var rparts: Array = r.get("parts", [])
			if idx >= rparts.size():
				any_mat = true
				continue
			var rp: Dictionary = rparts[idx]
			if rp.has("material"):
				mats.append(str(rp["material"]))   # the recipe sets it: the stock's material doesn't pass on
				traced = true
				continue
			var from := str(rp.get("from", ""))
			var src := str(r.get("input", "")) if from == "input" else from
			if src == "" or GameData.item(src).is_empty():
				any_mat = true
				continue
			sources.append([src, _part_index(src, role), r.get("stones", [])])   # "stones": only those (the hammerstone)
		for s in sources:
			if GameData.item(str(s[0])).has("material"):
				mats.append(str(GameData.item(str(s[0]))["material"]))   # raw clay: no parts, one material
				traced = true
				continue
			if int(s[1]) < 0:
				any_mat = true
				continue
			var sub := part_source(str(s[0]), int(s[1]), depth + 1)
			for c in sub["chain"]:
				if not chain.has(c):
					chain.append(c)
			if sub["mats"] == null:
				any_mat = true
			elif s.size() > 2 and not (s[2] as Array).is_empty():
				for m in sub["mats"]:
					if (s[2] as Array).has(m):
						mats.append(m)
			else:
				mats.append_array(sub["mats"])
			traced = true
		if not traced and not any_mat:
			# Raw stock nobody makes: its own material, unless it comes in many.
			var dm := str((parts[idx] as Dictionary).get("default", ""))
			if VARIES.has(iid):
				mats.append_array(VARIES[iid])
				traced = true
			elif str(GameData.material(dm).get("category", "")) != "wood":
				mats.append(dm)
				traced = true
		if traced and not any_mat:
			var uniq := []
			for m in mats:
				if not uniq.has(m):
					uniq.append(m)
			res["mats"] = uniq
	if depth == 0:
		cache[key] = res
	return res


## The condition a material is scored in for a part: the part's own when the
## material's category has it, else the category's best for the role.
static func _cond_for(mid: String, role: String, part_cond: String) -> String:
	var cat := str(GameData.material(mid).get("category", ""))
	if not GameData.condition(cat, part_cond).is_empty():
		return part_cond
	var best := ""
	var best_q := -1.0
	for cid in GameData.conditions_of(cat):
		var q := Quality.suitability(mid, str(cid), role)
		if q > best_q:
			best_q = q
			best = str(cid)
	return best


## The durability factor an edge of `mid` gives item `iid` (ToolDefs.edge_mult),
## or -1 when its form has no edge part of `role`.
static func edge_factor(iid: String, role: String, mid: String) -> float:
	var form := ToolDefs.form_of(iid)
	if form == "" or str(GameData.form(form).get("edge_role", "")) != role:
		return -1.0
	return ToolDefs.edge_mult({"item": iid, "state": {"parts": [{"role": role, "material": mid}]}})


## The materials part `idx` of `iid` can be, best first:
## [{"mat", "name", "q", "cond", "edge" (-1 when it doesn't count), "cut"}].
static func ranked(iid: String, idx: int) -> Array:
	var key := "rank|%s|%d" % [iid, idx]
	var cache := _cache()
	if cache.has(key):
		return cache[key]
	var out := []
	var d := GameData.item(iid)
	var parts: Array = d.get("parts", [])
	if idx >= 0 and idx < parts.size():
		var p: Dictionary = parts[idx]
		var role := str(p["role"])
		var src := part_source(iid, idx)
		var mats: Array = GameData.materials_for_role(role) if src["mats"] == null else src["mats"]
		var lasts := Durability.has_durability(iid)
		for mid in mats:
			var md := GameData.material(str(mid))
			if md.is_empty() or not GameData.role_takes(role, str(md.get("category", ""))):
				continue
			var cond := _cond_for(str(mid), role, str(p.get("default_condition", "")))
			var q := Quality.suitability(str(mid), cond, role)
			if q < MIN_Q:
				continue
			var edge := edge_factor(iid, role, str(mid)) if lasts and (md.get("traits", {}) as Dictionary).has("edge_retention") else -1.0
			out.append({"mat": str(mid), "name": str(md.get("name", mid)), "q": q, "cond": cond,
				"edge": edge, "cut": float(md.get("cut_speed", 1.0))})
		out.sort_custom(func(a, b): return float(a["q"]) > float(b["q"]) or (float(a["q"]) == float(b["q"]) and str(a["name"]) < str(b["name"])))
	cache[key] = out
	return out


## A ranking cut to the materials of `mid`'s own category (a knapping stone
## ranks among stones, not against copper).
static func same_kind(r: Array, mid: String) -> Array:
	var cat := str(GameData.material(mid).get("category", ""))
	var out := []
	for e in r:
		if str(GameData.material(str(e["mat"])).get("category", "")) == cat:
			out.append(e)
	return out


## Whether a ranking is a real choice: two or more materials that differ in
## quality or edge life.
static func is_choice(r: Array) -> bool:
	if r.size() < 2:
		return false
	for e in r:
		if roundi(float(e["q"])) != roundi(float(r[0]["q"])) or absf(float(e["edge"]) - float(r[0]["edge"])) > 0.005:
			return true
	return false


## "stones", "woods"... for the materials of a ranking ("materials" when mixed).
static func plural(r: Array) -> String:
	var cat := ""
	for e in r:
		var c := str(GameData.material(str(e["mat"])).get("category", ""))
		if cat != "" and c != cat:
			return "materials"
		cat = c
	return str(PLURALS.get(cat, "materials"))


static func _pct(f: float) -> String:
	return "%d%%" % roundi(f * 100.0)


## The part's label as the player reads it ("Head", "Haft", or the role's name).
static func part_label(iid: String, idx: int) -> String:
	var p: Dictionary = (GameData.item(iid).get("parts", []) as Array)[idx]
	return str(p.get("label", GameData.role(str(p["role"])).get("name", p["role"])))


## "1st of 6", "the best of 6 stones"... where `mid` stands in ranking `r`
## (0 when it isn't in it).
static func rank_of(r: Array, mid: String) -> int:
	for i in r.size():
		if str(r[i]["mat"]) == mid:
			return i + 1
	return 0


static func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suffix]


## "the best of 6 stones" / "3rd of 6 stones".
static func standing(r: Array, mid: String) -> String:
	var n := rank_of(r, mid)
	if n == 0:
		return ""
	return "%s of %d %s" % ["the best" if n == 1 else _ordinal(n), r.size(), plural(r)]


## Edge life and cutting speed for the materials of a ranking, longest first,
## or "" when the edge doesn't count or every material lasts the same.
static func _edge_text(r: Array) -> String:
	var edged := []
	for e in r:
		if float(e["edge"]) >= 0.0:
			edged.append(e)
	if edged.size() < 2:
		return ""
	edged.sort_custom(func(a, b): return float(a["edge"]) > float(b["edge"]))
	if absf(float(edged[0]["edge"]) - float(edged[edged.size() - 1]["edge"])) < 0.005:
		return ""
	var ls := PackedStringArray()
	for e in edged:
		var s := "%s %s" % [str(e["name"]), _pct(float(e["edge"]))]
		if float(e["cut"]) > 1.0:
			s += " (cuts %d%% faster)" % roundi((float(e["cut"]) - 1.0) * 100.0)
		ls.append(s)
	return "Edge lasts (chert's = 100%): " + "  ·  ".join(ls)


## The conditions a ranking was scored in, in words: "seasoned wood".
static func _cond_text(r: Array) -> String:
	var seen := PackedStringArray()
	for e in r:
		var cat := str(GameData.material(str(e["mat"])).get("category", ""))
		var s := "%s %s" % [str(GameData.condition(cat, str(e["cond"])).get("name", e["cond"])).to_lower(), cat]
		if not seen.has(s):
			seen.append(s)
	return ", ".join(seen)


## The field guide item page's "Best materials" block (BBCode), or "".
static func guide_lines(iid: String) -> String:
	var d := GameData.item(iid)
	var parts: Array = d.get("parts", [])
	var lines := PackedStringArray()
	var ceiling := GameData.stage_ceiling(str(d.get("stage", "raw")))
	for i in parts.size():
		var r := ranked(iid, i)
		if not is_choice(r):
			continue
		var ls := PackedStringArray()
		for e in r:
			ls.append("%s %d" % [str(e["name"]), roundi(float(e["q"]))])
		var head := ("  •  %s: " % part_label(iid, i)) if parts.size() > 1 else "  •  "
		lines.append("%s%s  (%s)." % [head, "  ·  ".join(ls), _cond_text(r)])
		var edge := _edge_text(r)
		if edge != "":
			lines.append("      %s." % edge)
		if parts.size() == 1 and ceiling < 100.0:
			var top := 0
			for e in r:
				if float(e["q"]) >= ceiling:
					top += 1
			if top >= 2:
				var stage := GameData.stage_name(str(d.get("stage", ""))).to_lower()
				lines.append("      %s %s %s tops out at quality %d: anything scoring that or more makes it equally good%s." % [
					"An" if "aeiou".contains(stage.left(1)) else "A", stage, "tool" if TOOL_CATEGORIES.has(str(d.get("category", ""))) else "item",
					int(ceiling), ", so only the edge life sets them apart" if edge != "" else ""])
	if lines.is_empty():
		return ""
	return "Higher is better: quicker work and longer wear (see %s).\n%s" % [GuideBook.link("entry:materials", "choosing materials"), "\n".join(lines)]


## Every tool part that can take its material from `iid`: [[tool item, part index], ...].
static func targets(iid: String) -> Array:
	var cache := _cache()
	if not cache.has("targets"):
		var map := {}
		for tid in GameData.items():
			if not TOOL_CATEGORIES.has(str(GameData.item(tid).get("category", ""))):
				continue
			var parts: Array = GameData.item(tid).get("parts", [])
			for i in parts.size():
				for c in part_source(tid, i)["chain"]:
					if not map.has(c):
						map[c] = []
					(map[c] as Array).append([tid, i])
		cache["targets"] = map
	return (cache["targets"] as Dictionary).get(iid, [])


## One ranking for every tool part of `role` (each material at its best score
## among them), best first.
static func role_ranking(role: String, tools: Array) -> Array:
	var best := {}
	for t in tools:
		for e in ranked(str(t[0]), int(t[1])):
			if not best.has(e["mat"]) or float(e["q"]) > float(best[e["mat"]]["q"]):
				best[e["mat"]] = e
	var out := best.values()
	out.sort_custom(func(a, b): return float(a["q"]) > float(b["q"]) or (float(a["q"]) == float(b["q"]) and str(a["name"]) < str(b["name"])))
	return out


## A few tool names for a list of [tool, part] pairs ("hafted stone axe, stone knife and 3 more").
static func _tool_names(tools: Array, shown := 3) -> String:
	var names := PackedStringArray()
	for t in tools:
		var n := ItemDefs.item_name(str(t[0])).to_lower()
		if not names.has(n):
			names.append(n)
	var more := names.size() - shown
	var ls := names.slice(0, shown)
	return ", ".join(ls) + ((" and %d more" % more) if more > 0 else "")


## Plain-text lines for the inventory details: for a tool, how each of its
## parts' materials ranks; for stock, the tool parts it is good for.
static func describe(st: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var iid := str(st.get("item", ""))
	var d := GameData.item(iid)
	var sparts: Array = st.get("state", {}).get("parts", [])
	if d.is_empty() or sparts.is_empty():
		return out
	if TOOL_CATEGORIES.has(str(d.get("category", ""))):
		for i in sparts.size():
			var r := ranked(iid, i)
			if not is_choice(r):
				continue
			var mid := str((sparts[i] as Dictionary).get("material", ""))
			var n := rank_of(r, mid)
			if n == 0:
				continue
			var label := part_label(iid, i) if sparts.size() > 1 else "Material"
			var s := "%s: %s, %s" % [label, str(GameData.material(mid).get("name", mid)).to_lower(), standing(r, mid)]
			if n > 1:
				s += " (%s is best: %d against %d)" % [str(r[0]["name"]).to_lower(), roundi(float(r[0]["q"])), roundi(float(r[n - 1]["q"]))]
			out.append(s)
		if not out.is_empty():
			out.insert(0, "How its materials rank:")
		return out
	if sparts.size() != 1:
		return out
	var mid := str((sparts[0] as Dictionary).get("material", ""))
	var cond := str((sparts[0] as Dictionary).get("condition", ""))
	var by_role := {}
	for t in targets(iid):
		var role := str(((GameData.item(str(t[0]))["parts"] as Array)[int(t[1])] as Dictionary)["role"])
		if not by_role.has(role):
			by_role[role] = []
		(by_role[role] as Array).append(t)
	var rows := []
	for role in by_role:
		var r := same_kind(role_ranking(str(role), by_role[role]), mid)
		var n := rank_of(r, mid)
		if n == 0 or not is_choice(r):
			continue
		var e: Dictionary = r[n - 1]
		var s := "  %s (%s): %d, %s" % [str(GameData.role(str(role)).get("name", role)).to_lower(), _tool_names(by_role[role]),
			roundi(float(e["q"])), standing(r, mid)]
		if n > 1:
			s += "; %s is best (%d)" % [str(r[0]["name"]).to_lower(), roundi(float(r[0]["q"]))]
		if float(e["edge"]) >= 0.0 and absf(float(e["edge"]) - 1.0) > 0.005:
			s += "; its edge lasts %s as long as chert's" % _pct(float(e["edge"]))
		if float(e["cut"]) > 1.0:
			s += "; cuts %d%% faster" % roundi((float(e["cut"]) - 1.0) * 100.0)
		var now := Quality.suitability(mid, cond, str(role))
		if cond != str(e["cond"]) and now < float(e["q"]) - 0.5:
			var cat := str(GameData.material(mid).get("category", ""))
			s += " (now %d, %s)" % [roundi(now), str(GameData.condition(cat, cond).get("name", cond)).to_lower()]
		rows.append([n, s])
	rows.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	if rows.is_empty():
		return out
	out.append("Where %s ranks in tools:" % str(GameData.material(mid).get("name", mid)).to_lower())
	for row in rows:
		out.append(str(row[1]))
	return out


## One line for the knapping and carving list: how good this stock's material
## is for the piece recipe `rid` makes from it ("" when there is no choice).
static func pick_line(rid: String, src: Dictionary) -> String:
	var r := GameData.recipe(rid)
	var out_id := str(r.get("output", ""))
	var sparts: Array = src.get("state", {}).get("parts", [])
	if out_id == "" or sparts.size() != 1:
		return ""
	var mid := str((sparts[0] as Dictionary).get("material", ""))
	var rparts: Array = r.get("parts", [])
	for i in rparts.size():
		var rp: Dictionary = rparts[i]
		if str(rp.get("from", "")) != "input" or rp.has("material"):
			continue
		var rk := ranked(out_id, i)
		var n := rank_of(rk, mid)
		if n == 0 or not is_choice(rk):
			return ""
		var e: Dictionary = rk[n - 1]
		var s := "This %s: %d for it, %s" % [str(GameData.material(mid).get("name", mid)).to_lower(), roundi(float(e["q"])), standing(rk, mid)]
		if n > 1:
			s += " (%s is best: %d)" % [str(rk[0]["name"]).to_lower(), roundi(float(rk[0]["q"]))]
		if float(e["edge"]) >= 0.0 and absf(float(e["edge"]) - 1.0) > 0.005:
			s += "; its edge lasts %s as long as chert's" % _pct(float(e["edge"]))
		return s + "."
	return ""


## Every role a tool or ammunition part has: {role: [[tool, part index], ...]}.
static func tool_roles() -> Dictionary:
	var cache := _cache()
	if not cache.has("roles"):
		var by_role := {}
		for tid in GameData.items():
			if not TOOL_CATEGORIES.has(str(GameData.item(tid).get("category", ""))):
				continue
			var parts: Array = GameData.item(tid).get("parts", [])
			for i in parts.size():
				var role := str((parts[i] as Dictionary)["role"])
				if not by_role.has(role):
					by_role[role] = []
				(by_role[role] as Array).append([tid, i])
		cache["roles"] = by_role
	return cache["roles"]


## The crosshair box's one line for a material (Block, question 3131): what
## it is the best of its kind for, or where it ranks for its best use.
## by_role: {role: [[tool, part], ...]} the material could go into.
static func short_line(mid: String, by_role: Dictionary) -> String:
	var firsts := []   # [tools using the role, its use]
	var best_role := ""
	var best_n := 0
	var best_r := []
	for role in by_role:
		var r := same_kind(role_ranking(str(role), by_role[role]), mid)
		var n := rank_of(r, mid)
		if n == 0 or not is_choice(r):
			continue
		if n == 1:
			firsts.append([(by_role[role] as Array).size(), str(ROLE_USES.get(role, str(GameData.role(str(role)).get("name", role)).to_lower()))])
		if best_n == 0 or n < best_n:
			best_n = n
			best_role = str(role)
			best_r = r
	if best_n == 0:
		return ""
	var md := GameData.material(mid)
	var kind := str(SINGULARS.get(str(md.get("category", "")), "material"))
	var name := str(md.get("name", mid))
	if not firsts.is_empty():
		firsts.sort_custom(func(a, b): return int(a[0]) > int(b[0]))   # the uses most tools share first
		var ls := PackedStringArray()
		for f in firsts.slice(0, SHORT_USES):
			ls.append(str(f[1]))
		var uses := ls[0]
		if firsts.size() > SHORT_USES:
			uses = ", ".join(ls) + " and more"
		elif ls.size() > 1:
			uses = ", ".join(ls.slice(0, ls.size() - 1)) + " and " + ls[ls.size() - 1]
		return "%s: the best %s for %s" % [name, kind, uses]
	return "%s: %s for %s (%s is best)" % [name, standing(best_r, mid), str(ROLE_USES.get(best_role, best_role)),
		str(best_r[0]["name"]).to_lower()]


## Work out every ranking now, so the first look at a tree or a stone while
## playing doesn't build them in one frame (60 to 120 ms on the Low walk
## check's slow machine). Called behind the loading screen (`WorldStart`).
static func warm() -> void:
	DataLookups.warm()   # the reverse look-ups the rankings and the guide's pages read
	for tid in GameData.items():
		if not TOOL_CATEGORIES.has(str(GameData.item(tid).get("category", ""))):
			continue
		var parts: Array = GameData.item(tid).get("parts", [])
		for i in parts.size():
			ranked(tid, i)
	var by_role := tool_roles()
	for role in by_role:
		role_ranking(str(role), by_role[role])
	for mid in GameData.materials():
		if str(GameData.material(str(mid)).get("category", "")) == "wood":
			tree_line(str(mid))


## The crosshair line for a standing tree of `species` (its wood), or "".
static func tree_line(species: String) -> String:
	var key := "tree|" + species
	var cache := _cache()
	if cache.has(key):
		return cache[key]
	var mid := species
	var line := ""
	if str(GameData.material(mid).get("category", "")) == "wood":
		var by_role := {}
		var all := tool_roles()
		for role in all:
			if GameData.role_takes(str(role), "wood"):
				by_role[role] = all[role]
		line = short_line(mid, by_role)
	cache[key] = line
	return line


## The crosshair line for stock lying on the ground (a knapping stone, a
## hammerstone, a stick), or "" when it feeds no tool or has no choice.
static func stock_line(st: Dictionary) -> String:
	var iid := str(st.get("item", ""))
	var sparts: Array = st.get("state", {}).get("parts", [])
	if sparts.size() != 1:
		return ""
	# The crosshair asks every frame it looks at the same thing: answer from
	# the cache after the first time (the line depends on the item and its one material).
	var key := "stock|%s|%s" % [iid, str((sparts[0] as Dictionary).get("material", ""))]
	var cache := _cache()
	if not cache.has(key):
		cache[key] = _stock_line(iid, sparts)
	return cache[key]


static func _stock_line(iid: String, sparts: Array) -> String:
	if TOOL_CATEGORIES.has(str(GameData.item(iid).get("category", ""))) and not VARIES.has(iid):
		return ""   # a finished tool: its own page and details rank it
	var by_role := {}
	var ts := targets(iid)
	for t in ts:
		var role := str(((GameData.item(str(t[0]))["parts"] as Array)[int(t[1])] as Dictionary)["role"])
		if not by_role.has(role):
			by_role[role] = []
		(by_role[role] as Array).append(t)
	return short_line(str((sparts[0] as Dictionary).get("material", "")), by_role)


## The field guide's "Choosing materials" table ({auto:materials}): every
## role a tool part has, its materials best first, and the tools that use it.
static func guide_table() -> String:
	var by_role := tool_roles()
	var lines := PackedStringArray()
	for role in by_role:
		var r := role_ranking(str(role), by_role[role])
		if not is_choice(r):
			continue
		var ls := PackedStringArray()
		for e in r:
			ls.append("%s %d" % [str(e["name"]), roundi(float(e["q"]))])
		lines.append("[b]%s[/b] (%s): %s." % [str(GameData.role(str(role)).get("name", role)), _tool_names(by_role[role], 4), "  ·  ".join(ls)])
		var edge := _edge_text(r)
		if edge != "":
			lines.append("      %s." % edge)
	return "\n".join(lines)
