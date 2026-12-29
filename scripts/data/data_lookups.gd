class_name DataLookups
extends RefCounted
## Look-ups the other way round through the game data: which recipes make,
## start from or use an item, which need a tool action, which items cook,
## boil or fire into another, and which written guide pages name an item or
## a recipe.
##
## Each used to be found by reading through every recipe or item for every
## question. A field guide item page asks a dozen of them, so the guide's
## search index, built a page a frame from the start of a world, cost 30 to
## 100 ms in one frame on a slow machine once the data grew (the walk check,
## 2026-12-26: main failed "at most 6 frames over 100 ms" with "field guide
## search index" the biggest part of most of them).
##
## Every table is built on its first question and kept in `Engine` metadata
## (a static var on a class_name script can be re-initialised), for the data
## as loaded: `GameData.reload_data()` makes new tables, so the old ones are
## dropped when the recipes, items or guide chapters are no longer the same
## dictionaries, or their sizes change. Lists come back in the data's own
## order (recipes in file order, guide pages in reading order), which is the
## order the scans gave.
##
## Read-only: callers get the table's own array, and must not change it.

const META := "data_lookups"
## The characters that end an `{item:ID}` or `{recipe:ID|text}` token's id.
const TOKEN_ENDS := ["}", "|"]


static func _tables() -> Dictionary:
	var rs := GameData.recipes()
	var its := GameData.items()
	var guide := GameData.guide_chapters()
	if Engine.has_meta(META):
		var t: Dictionary = Engine.get_meta(META)
		if is_same(t["_recipes"], rs) and is_same(t["_items"], its) and is_same(t["_guide"], guide) \
				and int(t["_sizes"]) == _sizes(rs, its, guide):
			return t
	var fresh := {"_recipes": rs, "_items": its, "_guide": guide, "_sizes": _sizes(rs, its, guide)}
	Engine.set_meta(META, fresh)
	return fresh


static func _sizes(rs: Dictionary, its: Dictionary, guide: Array) -> int:
	return rs.size() + 100000 * its.size() + 1000000000 * guide.size()


## Forget the tables (a test that changes a recipe or an item in place).
static func reset() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


## Build every table now, behind the loading screen (`MaterialAdvice.warm`),
## so the first guide page indexed while playing doesn't build them in its
## frame (about 12 ms together on the machine the tests run on).
static func warm() -> void:
	_recipes()
	_items()
	_guide()


static func _list(table: Dictionary, key: String) -> Array[String]:
	if table.has(key):
		return table[key]
	var none: Array[String] = []
	return none


static func _add(table: Dictionary, key: String, value: String) -> void:
	if not table.has(key):
		var fresh: Array[String] = []
		table[key] = fresh
	(table[key] as Array[String]).append(value)


## The recipe tables, built in one pass over the recipes: "making" (its
## output, repairs left out), "input" (its stock), "using" (an extra part of
## any stage that isn't optional, `Crafting.all_uses`), "touching" (any of
## the three, repairs included), "tool" (the tool actions it and its steps need) and
## "order" (its place in the file).
static func _recipes() -> Dictionary:
	var t := _tables()
	if t.has("recipes"):
		return t["recipes"]
	var making := {}
	var input := {}
	var using := {}
	var touching := {}
	var tool := {}
	var order := {}
	var rs: Dictionary = t["_recipes"]
	var n := 0
	for rid: String in rs:
		if not rs[rid] is Dictionary:
			continue   # broken data: GameData's own checks report it
		var r: Dictionary = rs[rid]
		order[rid] = n
		n += 1
		var touched := {}
		var out := str(r.get("output", ""))
		touched[out] = true
		if r.get("kind", "") != "repair" and r.get("output", "") is String:
			_add(making, out, rid)
		var stock: Variant = r.get("input", "")
		if stock is String:
			_add(input, stock, rid)
		touched[str(stock)] = true
		for k: Variant in Crafting.all_uses(r):
			_add(using, str(k), rid)
			touched[str(k)] = true
		for iid: String in touched:
			_add(touching, iid, rid)
		for need: String in _tools_of(r):
			_add(tool, need, rid)
	var built := {"making": making, "input": input, "using": using, "touching": touching, "tool": tool, "order": order}
	t["recipes"] = built
	return built


## The tool actions a recipe asks for, each once: its own "tool" and its steps'.
static func _tools_of(r: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var from: Array = [r]
	var stages: Variant = r.get("stages", [])
	if stages is Array:
		from.append_array(stages)
	for d: Variant in from:
		var need: Variant = (d as Dictionary).get("tool", "") if d is Dictionary else ""
		if need is String and need != "" and not out.has(need):
			out.append(need)
	return out


## Recipe ids that make this item, in file order (repairs don't count).
static func making(iid: String) -> Array[String]:
	return _list(_recipes()["making"], iid)


## Recipe ids that start from this item as their stock, in file order.
static func for_input(iid: String) -> Array[String]:
	return _list(_recipes()["input"], iid)


## Recipe ids that take this item as an extra part (`Crafting.all_uses`), in
## file order.
static func using(iid: String) -> Array[String]:
	return _list(_recipes()["using"], iid)


## Recipe ids that make this item, start from it or take it as a part, in
## file order, repairs too.
static func touching(iid: String) -> Array[String]:
	return _list(_recipes()["touching"], iid)


## Recipe ids that ask, themselves or in one of their steps, for one of these
## tool actions (the keys of an item's tool data), each once, in file order.
## A step can also name a tool's form or edge: `Crafting.tool_ok` tells.
static func needing_tool(actions: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if actions.is_empty():
		return out
	var rc := _recipes()
	var tool: Dictionary = rc["tool"]
	for a: Variant in actions:
		if tool.has(a):
			for rid: String in tool[a]:
				if not out.has(rid):
					out.append(rid)
	if out.size() > 1:
		var order: Dictionary = rc["order"]
		out.sort_custom(func(x: String, y: String) -> bool: return int(order[x]) < int(order[y]))
	return out


## The item tables, built in one pass over the items: "cooks" and "boils"
## (the items that cook or boil into this one), "fires" (the greenware that
## fires into it) and "shoots" (the tools that shoot it as their ammo).
static func _items() -> Dictionary:
	var t := _tables()
	if t.has("items"):
		return t["items"]
	var cooks := {}
	var boils := {}
	var fires := {}
	var shoots := {}
	var its: Dictionary = t["_items"]
	for iid: String in its:
		if not its[iid] is Dictionary:
			continue
		var d: Dictionary = its[iid]
		var c: Variant = d.get("cooks_into", "")
		if c is String and c != "":
			_add(cooks, c, iid)
		var b: Variant = d.get("boils_into", "")
		if b is String and b != "":
			_add(boils, b, iid)
		var green: Variant = d.get("greenware", {})
		if green is Dictionary:
			var f := str((green as Dictionary).get("fires_into", ""))
			if f != "":
				_add(fires, f, iid)
		var shoot: Variant = ToolDefs.tool_data(iid).get("shoot", {})
		if shoot is Dictionary:
			var ammo := str((shoot as Dictionary).get("ammo", ""))
			if ammo != "":
				_add(shoots, ammo, iid)
	var built := {"cooks": cooks, "boils": boils, "fires": fires, "shoots": shoots}
	t["items"] = built
	return built


## The items that cook into this one, in file order.
static func cooked_from(iid: String) -> Array[String]:
	return _list(_items()["cooks"], iid)


## The items that boil into this one, in file order.
static func boiled_from(iid: String) -> Array[String]:
	return _list(_items()["boils"], iid)


## The greenware items that fire into this one, in file order.
static func fired_from(iid: String) -> Array[String]:
	return _list(_items()["fires"], iid)


## The tools that shoot this item as their ammo, in file order.
static func shot_by(iid: String) -> Array[String]:
	return _list(_items()["shoots"], iid)


## The ids a text names with `{KIND:ID}` or `{KIND:ID|words}` tokens, the way
## the guide's helpers always read it: an id counts when the first token in
## the text that starts with it is the id itself, so a page that says
## `{item:bark_bucket}` before `{item:bark}` names the bucket and not bark.
## `opener` is "{item:" or "{recipe:".
static func named_in(text: String, opener: String) -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Array[String] = []   # every token's text up to its end, in order
	var i := text.find(opener)
	while i >= 0:
		var from := i + opener.length()
		var end := -1
		for stop: String in TOKEN_ENDS:
			var k := text.find(stop, from)
			if k >= 0 and (end < 0 or k < end):
				end = k
		var id := text.substr(from) if end < 0 else text.substr(from, end - from)
		var first := true
		for earlier in seen:
			if earlier.begins_with(id):
				first = false
				break
		if first and end >= 0 and id != "":
			out.append(id)
		seen.append(id)
		i = text.find(opener, from)
	return out


## The guide tables, built in one pass over the written pages: "ids" (each
## page's "entry:ID" in reading order), "item" (the pages with a line that
## names the item) and "recipe" (the pages whose text names the recipe), both
## as places in "ids".
static func _guide() -> Dictionary:
	var t := _tables()
	if t.has("guide"):
		return t["guide"]
	var ids: Array[String] = []
	var item := {}     # item id -> places in `ids`, as a plain Array (a packed array in a Dictionary is a copy)
	var recipe := {}   # recipe id -> the same
	for ch: Dictionary in (t["_guide"] as Array):
		for en: Dictionary in ch.get("entries", []):
			var at := ids.size()
			ids.append("entry:" + str(en["id"]))
			var lines := PackedStringArray(en.get("text", []))
			var named := {}
			for line in lines:
				for iid in named_in(line, "{item:"):
					named[iid] = true
			for iid: String in named:
				if not item.has(iid):
					item[iid] = []
				(item[iid] as Array).append(at)
			var told := {}
			for rid in named_in(" ".join(lines), "{recipe:"):
				told[rid] = true
			for rid: String in told:
				if not recipe.has(rid):
					recipe[rid] = []
				(recipe[rid] as Array).append(at)
	var built := {"ids": ids, "item": item, "recipe": recipe}
	t["guide"] = built
	return built


## Written guide pages ("entry:ID") with a line that names the item, in
## reading order.
static func pages_naming_item(iid: String) -> Array[String]:
	var g := _guide()
	var out: Array[String] = []
	var ids: Array[String] = g["ids"]
	for at: int in (g["item"] as Dictionary).get(iid, []):
		out.append(ids[at])
	return out


## Written guide pages ("entry:ID") whose text names any of these recipes, in
## reading order, each once.
static func pages_naming_recipes(rids: Array[String]) -> Array[String]:
	var g := _guide()
	var recipe: Dictionary = g["recipe"]
	var places := {}
	for rid: String in rids:
		for at: int in recipe.get(rid, []):
			places[at] = true
	var sorted: Array = places.keys()
	sorted.sort()
	var out: Array[String] = []
	var ids: Array[String] = g["ids"]
	for at: int in sorted:
		out.append(ids[at])
	return out
