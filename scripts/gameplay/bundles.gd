class_name Bundles
extends RefCounted
## Bundles of raw wood (Block, question 820, 2026-12-19): sticks of any tree
## stack together, one stack for each dryness ("green", "dry", "punky"), so
## gathering sticks in a mixed wood doesn't fill the inventory with a stack
## for every tree and state.
##
## Nothing is lost: a bundle keeps a tally of its sticks by tree and state
## under "mix" ({"birch/deadwood": 3, "oak/seasoned": 2}), present only while
## it holds more than one kind. Its one part (state.parts[0]) is always a real
## stick from the tally, the "front" stick, so every reader of parts[0]
## (fire, drills, crafting, woodpiles) sees a real tree and state. The stack's
## "q" is the count-weighted average of its sticks.
##
## Sticks leave a bundle in one order: the front stick's kind first, then the
## most common kinds (ties by name). A fire or a woodpile first brings the
## worst stick for carving to the front, and laying a stick to carve the best
## one (Kyle, question 822; `worst_to_front`, `best_for_crafting`). Inventory.remove, _piece and _merge use
## that order exactly. Code that only changes "count" leaves the tally to be
## scaled to the new count when it is next read (kinds), so counts never go
## wrong, only which tree the missing sticks were.
##
## Which items bundle is data: "bundle": true on the item (items.json):
## sticks, and firewood, kindling and wood scraps (Block, question 821).


static func on(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("bundle", false))


## A stack that bundles: a bundling item with one part, no wear, no contents.
static func is_bundle(st: Dictionary) -> bool:
	return on(str(st.get("item", ""))) and (st.get("state", {}).get("parts", []) as Array).size() == 1 \
		and not st.has("dur") and not st.has("contents")


static func key(material: String, condition: String) -> String:
	return "%s/%s" % [material, condition]


static func front_key(st: Dictionary) -> String:
	var p: Dictionary = st["state"]["parts"][0]
	return key(str(p["material"]), str(p["condition"]))


## "dry" for wood dry enough to burn from a small flame (Fires.wood_dry:
## seasoned and sound dead wood), otherwise the condition itself ("green",
## "punky").
static func dryness(condition: String) -> String:
	return "dry" if Fires.wood_dry(condition) else condition


static func dryness_of(st: Dictionary) -> String:
	return dryness(str(st["state"]["parts"][0]["condition"]))


## Two bundles of the same item stack when their wood is equally dry.
static func same(a: Dictionary, b: Dictionary) -> bool:
	return dryness_of(a) == dryness_of(b)


## Holds more than one kind of stick.
static func mixed(st: Dictionary) -> bool:
	return is_bundle(st) and (st.get("mix", {}) as Dictionary).size() > 1


## The tally {kind: count}, always summing to the stack's count.
static func kinds(st: Dictionary) -> Dictionary:
	var n := int(st["count"])
	var fk := front_key(st)
	if not st.has("mix"):
		return {fk: n}
	var out := {}
	var total := 0
	var mix: Dictionary = st["mix"]
	for k in mix:
		var c := int(mix[k])
		if c > 0:
			out[str(k)] = c
			total += c
	if total == n:
		return out
	if total <= 0 or n <= 0:
		return {fk: maxi(n, 0)}
	return _scaled(out, total, n)


## The tally scaled to n sticks (largest remainders, ties by name).
static func _scaled(t: Dictionary, total: int, n: int) -> Dictionary:
	var keys: Array = t.keys()
	keys.sort()
	var out := {}
	var rems := []
	var given := 0
	for k in keys:
		var exact := float(t[k]) * float(n) / float(total)
		var whole := floori(exact)
		out[k] = whole
		given += whole
		rems.append([exact - float(whole), k])
	rems.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and str(x[1]) < str(y[1])))
	for i in n - given:
		var k: String = rems[i % rems.size()][1]
		out[k] = int(out[k]) + 1
	for k in keys:
		if int(out[k]) <= 0:
			out.erase(k)
	return out


## The order sticks leave in: `first` (if there), then most common first.
static func order(t: Dictionary, first: String) -> Array:
	var rest: Array = t.keys()
	rest.erase(first)
	rest.sort_custom(func(x, y) -> bool: return int(t[x]) > int(t[y]) or (int(t[x]) == int(t[y]) and str(x) < str(y)))
	if t.has(first):
		rest.push_front(first)
	return rest


## The first n sticks to leave a tally.
static func take(t: Dictionary, first: String, n: int) -> Dictionary:
	var out := {}
	for k in order(t, first):
		if n <= 0:
			break
		var c := mini(int(t[k]), n)
		out[k] = c
		n -= c
	return out


static func minus(t: Dictionary, gone: Dictionary) -> Dictionary:
	var out := {}
	for k in t:
		var c := int(t[k]) - int(gone.get(k, 0))
		if c > 0:
			out[k] = c
	return out


static func plus(t: Dictionary, more: Dictionary) -> Dictionary:
	var out := t.duplicate()
	for k in more:
		out[k] = int(out.get(k, 0)) + int(more[k])
	return out


## Quality of one stick of a kind.
static func kind_q(item_id: String, k: String) -> float:
	return float(Quality.make_stack(item_id, 1, [{"material": k.get_slice("/", 0), "condition": k.get_slice("/", 1)}])["q"])


## Write a tally onto the stack: count, mix, front stick and average quality.
## The front stays the same kind while any is left (or becomes `front` when
## given and present), otherwise the most common kind.
static func apply(st: Dictionary, t: Dictionary, front := "") -> void:
	var n := 0
	for k in t:
		n += int(t[k])
	if n <= 0:
		st["count"] = 0
		st.erase("mix")
		return
	var fk: String = front_key(st)
	if t.has(front):
		fk = front
	if not t.has(fk):
		fk = str(order(t, "")[0])
	var item := str(st["item"])
	var p: Dictionary = st["state"]["parts"][0]
	p["material"] = fk.get_slice("/", 0)
	p["condition"] = fk.get_slice("/", 1)
	var one := Quality.make_stack(item, 1, [{"material": p["material"], "condition": p["condition"]}])
	p["q"] = float(one["state"]["parts"][0]["q"])
	var qsum := 0.0
	for k in t:
		qsum += (float(one["q"]) if k == fk else kind_q(item, k)) * int(t[k])
	st["q"] = qsum / float(n)
	st["count"] = n
	if t.size() > 1:
		st["mix"] = t.duplicate()
	else:
		st.erase("mix")


## n sticks off the front of a bundle, as their own stack (st unchanged).
static func piece(st: Dictionary, n: int) -> Dictionary:
	var p := st.duplicate(true)
	apply(p, take(kinds(st), front_key(st), n))
	return p


## Take n sticks off the front of a bundle in place. While transferring one
## prefix into several inventory slots, keep its original order, even if a
## partially transferred kind is no longer the most common in the rest.
static func drop_front(st: Dictionary, n: int, keep_order := false) -> void:
	var t := kinds(st)
	var front := front_key(st)
	var rest := minus(t, take(t, front, n))
	if keep_order:
		for k in order(t, front):
			if rest.has(k):
				apply(st, rest, str(k))
				return
	apply(st, rest)


## Add n sticks from the front of src to dst (src unchanged).
static func merge(dst: Dictionary, src: Dictionary, n: int) -> void:
	apply(dst, plus(kinds(dst), take(kinds(src), front_key(src), n)))


## Bring the sticks of kind k to the front (the next to leave). False if the
## bundle has none of it.
static func pick(st: Dictionary, k: String) -> bool:
	var t := kinds(st)
	if not t.has(k):
		return false
	apply(st, t, k)
	return true


## Every stick in the bundle turned to another condition (a green bundle
## seasoning in a woodpile).
static func recondition(t: Dictionary, condition: String) -> Dictionary:
	var out := {}
	for k in t:
		var nk := key(str(k).get_slice("/", 0), condition)
		out[nk] = int(out.get(nk, 0)) + int(t[k])
	return out


## How good each kind of stick in the bundle is for carving: its mean
## suitability over the part roles that recipes taking this item as their
## input give it (a yew or hazel stick for a haft, oak for a digging point).
static func craft_values(st: Dictionary) -> Dictionary:
	var roles := []
	for rid in GameData.recipes_for_input(str(st["item"])):
		var r := GameData.recipe(rid)
		var out := GameData.item(str(r.get("output", "")))
		var defs: Array = out.get("parts", [])
		var rp: Array = r.get("parts", [])
		for i in mini(rp.size(), defs.size()):
			if str(rp[i].get("from", "")) == "input" and not rp[i].has("material"):
				var role := str(defs[i]["role"])
				if not roles.has(role):
					roles.append(role)
	if roles.is_empty():
		roles.append(str(st["state"]["parts"][0]["role"]))
	var vals := {}
	for k in kinds(st):
		var v := 0.0
		for role in roles:
			v += Quality.suitability(str(k).get_slice("/", 0), str(k).get_slice("/", 1), role)
		vals[k] = v / float(roles.size())
	return vals


## The kind of stick best for carving (the highest `craft_values`; ties by
## name). "" if not a bundle.
static func best_for_crafting(st: Dictionary) -> String:
	if not is_bundle(st):
		return ""
	var vals := craft_values(st)
	var best := ""
	var best_v := -1.0
	var keys: Array = vals.keys()
	keys.sort()
	for k in keys:
		if float(vals[k]) > best_v:
			best_v = float(vals[k])
			best = k
	return best


## The kind of stick to burn or stack first: the worst one for carving (the
## lowest `craft_values`; ties by name), so the good ones stay for crafting
## (decided by Kyle, question 822). "" if not a bundle.
static func worst_for_crafting(st: Dictionary) -> String:
	if not is_bundle(st):
		return ""
	var vals := craft_values(st)
	var worst := ""
	var worst_v := INF
	var keys: Array = vals.keys()
	keys.sort()
	for k in keys:
		if float(vals[k]) < worst_v:
			worst_v = float(vals[k])
			worst = k
	return worst


## Bring the worst stick for carving to the front of a mixed bundle, so it
## is the next to leave: fires and woodpiles call this before they take one
## (Kyle, question 822). True if the front changed.
static func worst_to_front(st: Dictionary) -> bool:
	if not mixed(st):
		return false
	var w := worst_for_crafting(st)
	if w == "" or w == front_key(st):
		return false
	return pick(st, w)


## "Bundle: 3 birch (dead, sound), 2 oak (seasoned)", or "" if one kind.
static func describe(st: Dictionary) -> String:
	if not mixed(st):
		return ""
	var t := kinds(st)
	var bits := PackedStringArray()
	for k in order(t, front_key(st)):
		var m := str(k).get_slice("/", 0)
		var c := str(k).get_slice("/", 1)
		var md := GameData.material(m)
		bits.append("%d %s (%s)" % [int(t[k]), str(md.get("name", m)).to_lower(),
			str(GameData.condition(str(md.get("category", "wood")), c).get("name", c)).to_lower()])
	return "Bundle: " + ", ".join(bits)
