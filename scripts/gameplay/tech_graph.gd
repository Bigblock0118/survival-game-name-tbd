class_name TechGraph
extends RefCounted
## The drawn tech tree's graph (asked for by Block, 2026-12-26: "a true tree
## showing what each tool unlocks and growing to aid direction to progress,
## toggleable settings to only show certain segments"). It reads the same
## recipes as Kyle's tech tree page (`TechTree`) and adds what a list of
## recipes leaves out: the tool each recipe's work needs, and the items a
## process makes from another (drying, firing, casting, ...).
##
## A node is an item, or a group of items drawn as one box (every animal's
## pelt, say; data/discovery.json "tech_graph" "groups"). An edge goes from
## what a node needs to the node: an "input" (a recipe's stock or part), a
## "tool" (each item that does the work) or a "process" (the item it is made
## from). `ins` holds all of them, for the text of a picked box.
##
## The recipes alone don't say all of progression: a station smelts, iron is
## behind bronze, and a bronze or iron tool is the copper item with another
## metal on the stack. data/discovery.json says those: "steps" (what a box
## really takes), "boxes" (steps with no item of their own, such as "Bronze
## pick" or "Forge hearth") and "metal_stock" (Block, 2026-12-28: "keep it
## covering all progression, but still be easy enough to follow").
##
## What is drawn is a smaller graph made from it (Block, 2026-12-28, question
## 103101: "A, plus B's path on click", after "too difficult to follow the
## tech tree through progression"): the trunk is every box that leads to a
## tool (or to a station in "trunk_extra"), finished goods are drawn only when
## asked, a box has one line per real need (`main`: an input or a process, else
## the one tool that does the most work), a material that many boxes take
## (cordage; "common_ids") is named in the box (`common`) and not drawn as lines, and the
## column is how many steps the box is from the start (`depth`).
##
## Only reveals: the graph says what a player has come across, what they can
## make now and what is one or two things short. Nothing is locked.
##
## Worked out once from the data and kept in `Engine` metadata. Nothing here
## touches the world, so the guide panel reads it on host and clients alike.

const META := "tech_graph_data"
## The states a node can be in for a player, best first.
const MADE := "made"
const HAVE := "have"
const READY := "ready"
const SHORT := "short"
const FAR := "far"
## A recipe within this many missing things (and with something of it already
## found) is "short": one step from what the player has.
const SHORT_MAX := 1
const MODE_NEXT := "next"
const MODE_FOUND := "found"
const MODE_ALL := "all"
## Process fields that make a graph edge (CraftOrder's, without spoiling).
const SKIP_PROCESS := ["spoil"]
## The stock a forging or casting recipe names, whatever its metal.
const COPPER_STOCK := ["copper_cake", "copper_bar", "copper_sheet"]



static func cfg() -> Dictionary:
	return GameData.discovery().get("tech_graph", {})


## {"nodes": {nid: node}, "of": {item id: nid}, "segments": [{id, name}]}.
## node: id, name, icon (an item id), members, step, seg, ways, ins {nid:
## kind}, outs {nid: true}, leaf.
static func graph() -> Dictionary:
	var sig := GameData.items().size() * 10000 + GameData.recipes().size()
	if Engine.has_meta(META):
		var cached: Dictionary = Engine.get_meta(META)
		if int(cached.get("sig", -1)) == sig:
			return cached
	var built := build()
	built["sig"] = sig
	Engine.set_meta(META, built)
	return built


## A text of the drawn tree (data/discovery.json "tech_graph" "labels").
static func label(key: String) -> String:
	return str((cfg().get("labels", {}) as Dictionary).get(key, key))


# --- naming: segments and groups ----------------------------------------------

## The segment id an item belongs to (the first rule that matches), or the
## "other" one.
static func segment_of(id: String) -> String:
	var it := GameData.item(id)
	for rule in cfg().get("segments", []):
		if _matches(rule, id, it):
			return str(rule["id"])
	return str((cfg().get("other", {}) as Dictionary).get("id", "parts"))


static func _matches(rule: Dictionary, id: String, it: Dictionary) -> bool:
	if (rule.get("ids", []) as Array).has(id):
		return true
	if (rule.get("category", []) as Array).has(str(it.get("category", ""))):
		return true
	for f in rule.get("flag", []):
		if it.has(str(f)):
			return true
	for p in rule.get("prefix", []):
		if id.begins_with(str(p)):
			return true
	for s in rule.get("suffix", []):
		if id.ends_with(str(s)):
			return true
	for k in rule.get("contains", []):
		if id.contains(str(k)):
			return true
	return false


## The group an item is drawn in ("" for none).
static func group_of(id: String) -> String:
	for gr in cfg().get("groups", []):
		var pre: Array = gr.get("prefix", [])
		var pre_ok := pre.is_empty()
		for p in pre:
			pre_ok = pre_ok or id.begins_with(str(p))
		if not pre_ok:
			continue
		var suf: Array = gr.get("suffix", [])
		var suf_ok := suf.is_empty()
		for s in suf:
			suf_ok = suf_ok or id.ends_with(str(s))
		if suf_ok:
			return str(gr["id"])
	return ""


static func group_name(gid: String) -> String:
	for gr in cfg().get("groups", []):
		if str(gr["id"]) == gid:
			return str(gr["name"])
	return gid


# --- building ---------------------------------------------------------------------

static func _targets(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is String:
		out.append(v)
	elif v is Dictionary:
		for k in CraftOrder.TARGET_KEYS:
			if (v as Dictionary).get(k) is String:
				out.append(str(v[k]))
	elif v is Array:
		for x in v:
			out.append_array(_targets(x))
	return out


static func build() -> Dictionary:
	var items := GameData.items()
	var recipes := GameData.recipes()
	var needs: Dictionary = TechTree.graph()["needs"]
	var tool_ids: Array[String] = []
	for id in items:
		if not ToolDefs.tool_data(str(id)).is_empty():
			tool_ids.append(str(id))
	tool_ids.sort()
	# 1. Every way to come by an item: {"in": [item ids], "works": [{"word", "ok"}], "kind"}.
	var ways := {}
	var touched := {}   # items that take part in the graph
	for rid in needs:
		var r: Dictionary = recipes[rid]
		var outs: Array[String] = [str(r.get("output", ""))]
		for o in r.get("also", []):
			outs.append(str(o.get("item", "")) if o is Dictionary else str(o))
		var works := []
		for w in CraftChoices.tools_needed(r):
			var ok: Array[String] = []
			for t in tool_ids:
				if Crafting.tool_ok(w, t):
					ok.append(t)
			works.append({"word": Crafting.tool_word(w).get_slice(" (", 0), "ok": ok})
		var list: Array = needs[rid].duplicate()
		if not _from_metal(r, list):
			continue
		var way := {"in": list, "works": works, "kind": "input"}
		for o in outs:
			if items.has(o):
				if not ways.has(o):
					ways[o] = []
				(ways[o] as Array).append(way)
				touched[o] = true
		for i in way["in"]:
			touched[str(i)] = true
		for w in works:
			for t in w["ok"]:
				touched[t] = true
	for id in items:
		var it: Dictionary = items[id]
		for f in CraftOrder.PROCESS_FIELDS:
			if SKIP_PROCESS.has(f) or not it.has(f):
				continue
			for t in _targets(it[f]):
				if not items.has(t) or t == str(id):
					continue
				# Keep a process only where it joins the recipe graph: a cooked
				# or spoiled food is not part of the tree.
				if not (touched.has(t) or (touched.has(str(id)) and not GameData.item(t).has("food"))):
					continue
				if not ways.has(t):
					ways[t] = []
				(ways[t] as Array).append({"in": _process_needs(str(id), it[f]), "works": [], "kind": "process"})
				touched[t] = true
				touched[str(id)] = true
	# 2. Nodes: an item, or a group of items.
	var nodes := {}
	var of := {}
	_add_boxes(nodes, of)
	var ids: Array[String] = []
	for id in touched:
		if not of.has(id):
			ids.append(str(id))
	ids.sort()
	for id in ids:
		_add_item(nodes, of, id)
	# 3. Ways and edges.
	for id in ids:
		var n2: Dictionary = nodes[of[id]]
		for way in ways.get(id, []):
			(n2["ways"] as Array).append(way)
			n2["leaf"] = false
			for i in way["in"]:
				_link(nodes, of, str(i), str(of[id]), str(way["kind"]))
			for w in way["works"]:
				for t in w["ok"]:
					var does: Array = nodes[of[t]]["does"]
					if not does.has(w["word"]):
						does.append(w["word"])
					_link(nodes, of, t, str(of[id]), "tool")
	_skip_links(nodes, of)
	_steps(nodes, of)
	var trunk := _prune(nodes, of)
	var segs := []
	for rule in cfg().get("segments", []):
		segs.append({"id": str(rule["id"]), "name": str(rule["name"])})
	var other: Dictionary = cfg().get("other", {})
	segs.append({"id": str(other.get("id", "parts")), "name": str(other.get("name", "Other"))})
	return {"nodes": nodes, "of": of, "segments": segs, "trunk": trunk}


## A recipe whose metals leave out copper (data/recipes.json "metals") starts
## from that metal's box, not from the copper bar or sheet it names: changes
## `list` in place. False drops the recipe: an iron piece under a copper
## item's id would draw iron before copper, and the "Iron tools" box stands
## for it.
static func _from_metal(r: Dictionary, list: Array) -> bool:
	var metals: Array = r.get("metals", [])
	if metals.is_empty() or metals.has("copper"):
		return true
	var metal := "bronze" if metals.has("bronze") else str(metals[0])
	var shared: Dictionary = GameData.item(str(r.get("output", ""))).get("by_material", {})
	if metal != "bronze" and shared.has(metal):
		return false
	var stock := str((cfg().get("metal_stock", {}) as Dictionary).get(metal, ""))
	for i in list.size():
		if stock != "" and COPPER_STOCK.has(str(list[i])):
			list[i] = stock
	return true


## What a process takes: the item it is made from, and for a casting the
## crucible it is poured from, what the mould needs seated in it and the
## metal's box when only one metal will fill it.
static func _process_needs(src: String, v: Variant) -> Array:
	var out: Array = [src]
	if not (v is Dictionary and (v as Dictionary).has("casts")):
		return out
	out.append(str(cfg().get("cast_with", "crucible")))
	out.append_array((v.get("needs", {}) as Dictionary).keys())
	var metals: Array = v.get("metals", [])
	if metals.size() == 1:
		var stock := str((cfg().get("metal_stock", {}) as Dictionary).get(str(metals[0]), ""))
		if stock != "":
			out.append(stock)
	return out


static func _new_node(nid: String, name: String, icon: String, step: int, seg: String) -> Dictionary:
	return {"id": nid, "name": name, "icon": icon, "members": [], "step": step, "seg": seg,
		"ways": [], "ins": {}, "outs": {}, "does": [], "leaf": true}


## The box for item `id` (its group's, for a grouped item), made if need be.
static func _add_item(nodes: Dictionary, of: Dictionary, id: String) -> void:
	if of.has(id):
		return
	var gid := group_of(id)
	var nid := ("group:" + gid) if gid != "" else id
	of[id] = nid
	if not nodes.has(nid):
		nodes[nid] = _new_node(nid, group_name(gid) if gid != "" else ItemDefs.item_name(id), id,
			CraftOrder.item_step(id), segment_of(id))
	var n: Dictionary = nodes[nid]
	(n["members"] as Array).append(id)
	n["step"] = mini(int(n["step"]), CraftOrder.item_step(id))
	if gid != "" and CraftOrder.item_step(id) < CraftOrder.item_step(str(n["icon"])):
		n["icon"] = id


## The boxes with no item of their own (data/discovery.json "boxes"). Their
## members are what counts as having them (see `TechTree.known`).
static func _add_boxes(nodes: Dictionary, of: Dictionary) -> void:
	for box in cfg().get("boxes", []):
		var nid := str(box["id"])
		var n := _new_node(nid, str(box["name"]), str(box["icon"]), 0, str(box.get("seg", "metal")))
		n["virtual"] = true
		n["era"] = str(box.get("era", ""))
		n["page"] = str(box.get("page", ""))
		n["about"] = str(box.get("about", ""))
		if box.has("ready"):
			n["ready"] = str(box["ready"])
		n["members"] = (box.get("keys", []) as Array).duplicate()
		nodes[nid] = n
		of[nid] = nid
		for k in n["members"]:
			of[str(k)] = nid


## What a box really takes where the recipes can't say it (data/discovery.json
## "steps": {"to", "ways": [[needs], ...]}), in place of what they gave.
static func _steps(nodes: Dictionary, of: Dictionary) -> void:
	for step in cfg().get("steps", []):
		var to := str(step["to"])
		if not of.has(to):
			_add_item(nodes, of, to)
		var nid := str(of[to])
		var n: Dictionary = nodes[nid]
		for src in n["ins"]:
			(nodes[src]["outs"] as Dictionary).erase(nid)
		n["ins"] = {}
		n["ways"] = []
		n["leaf"] = false
		var far := 0
		for needs: Array in step["ways"]:
			(n["ways"] as Array).append({"in": needs.duplicate(), "works": [], "kind": "process"})
			for i in needs:
				_add_item(nodes, of, str(i))
				_link(nodes, of, str(i), nid, "process")
				far = maxi(far, int(nodes[of[str(i)]]["step"]))
		n["step"] = far + 1
		n["any_of"] = (step["ways"] as Array).size() > 1


## Lines the data makes but that are not a step: data/discovery.json
## "skip_links", [from item, to item] pairs (an iron bloom becomes an "iron
## bar", which is the copper bar item by material, so it is no step to copper
## bars).
static func _skip_links(nodes: Dictionary, of: Dictionary) -> void:
	for pair in cfg().get("skip_links", []):
		var a := str(pair[0])
		var b := str(pair[1])
		if not (of.has(a) and of.has(b)):
			continue
		var dst: Dictionary = nodes[of[b]]
		(dst["ways"] as Array).assign((dst["ways"] as Array).filter(func(w: Dictionary) -> bool: return not (w["in"] as Array).has(a)))
		(dst["ins"] as Dictionary).erase(str(of[a]))
		(nodes[of[a]]["outs"] as Dictionary).erase(str(of[b]))


## Works out what is drawn from the full graph (see the class comment): fills
## in each node's `main` (the sources it is drawn joined to), `common` (names
## of the materials it also takes), `depth` and `era`, and returns the trunk,
## {nid: true}.
static func _prune(nodes: Dictionary, of: Dictionary) -> Dictionary:
	var c := cfg()
	var common_nid := {}
	for id in c.get("common_ids", []):
		if of.has(str(id)):
			common_nid[str(of[str(id)])] = true
	var only: Dictionary = c.get("lines_only_to", {})
	var trunk := {}
	var stack: Array = []
	for nid in nodes:
		if not (nodes[nid]["does"] as Array).is_empty():
			stack.append(str(nid))
	for id in c.get("trunk_extra", []):
		if of.has(str(id)):
			stack.append(str(of[str(id)]))
	while not stack.is_empty():
		var x: String = stack.pop_back()
		if trunk.has(x):
			continue
		trunk[x] = true
		for src in nodes[x]["ins"]:
			stack.append(str(src))
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		var main: Array[String] = []
		var common: Array[String] = []
		var tools: Array[String] = []
		var real := false   # a box that is not just something found in the world
		for src in n["ins"]:
			var kind := str(n["ins"][src])
			if kind == "tool":
				tools.append(str(src))
			elif common_nid.has(src) or (only.has(src) and not (only[src] as Array).has(nid)):
				common.append(str(nodes[src]["name"]))
			else:
				main.append(str(src))
				real = real or not bool(nodes[src]["leaf"])
		if not real and not tools.is_empty():
			# Made from what is found with a tool: the one tool that does the
			# most work (a hammerstone before a rare hammer), the earliest first.
			tools.sort_custom(func(a: String, b: String) -> bool:
				var na: Dictionary = nodes[a]
				var nb: Dictionary = nodes[b]
				if int(na["step"]) != int(nb["step"]):
					return int(na["step"]) < int(nb["step"])
				var oa: int = (na["outs"] as Dictionary).size()
				var ob: int = (nb["outs"] as Dictionary).size()
				if oa != ob:
					return oa > ob
				return a < b)
			main.append(tools[0])
		main.sort()
		common.sort()
		n["main"] = main
		n["common"] = common
	var memo := {}
	for nid in nodes:
		nodes[nid]["depth"] = _depth(nodes, str(nid), memo, {})
		if str(nodes[nid].get("era", "")) == "":
			nodes[nid]["era"] = _era_of(nodes[nid])
	_ages(nodes)
	return trunk


## The page draws one band per age (Block, 2026-12-28), so no line may run
## back into an older one: a box is as late as its own era rule says, or as
## the latest thing it is drawn joined to. `age_depth` is its place inside the
## band (0 at the left edge).
static func _ages(nodes: Dictionary) -> void:
	var order := era_order()
	var by_depth: Array = nodes.keys()
	by_depth.sort_custom(func(a, b) -> bool: return int(nodes[a]["depth"]) < int(nodes[b]["depth"]))
	for nid in by_depth:
		var n: Dictionary = nodes[nid]
		var rank := maxi(0, order.find(str(n["era"])))
		for src in n["main"]:
			rank = maxi(rank, order.find(str(nodes[src]["era"])))
		n["era"] = order[rank]
		var inside := 0
		for src in n["main"]:
			if str(nodes[src]["era"]) == str(n["era"]):
				inside = maxi(inside, int(nodes[src]["age_depth"]) + 1)
		n["age_depth"] = inside


## The ages, oldest first (data/discovery.json "era_order").
static func era_order() -> Array:
	return cfg().get("era_order", ["stone"])


## Is box `nid` one of the turning points, drawn larger with a double frame
## (data/discovery.json "keystones")?
static func is_keystone(nid: String) -> bool:
	return (cfg().get("keystones", []) as Array).has(nid)


## Where in the world box `nid` is found, "" when nothing is written for it
## (data/discovery.json "clues").
static func clue(nid: String) -> String:
	return str((cfg().get("clues", {}) as Dictionary).get(nid, ""))


## The clues for what a box still misses: [[name, line], ...].
static func missing_clues(g: Dictionary, miss: Array) -> Array:
	var out := []
	for nid in cfg().get("clues", {}):
		var node_id := str((g["of"] as Dictionary).get(nid, ""))
		if node_id == "":
			continue
		var nm := str(g["nodes"][node_id]["name"])
		if miss.has(nm):
			out.append([nm, clue(str(nid))])
	return out


static func _depth(nodes: Dictionary, nid: String, memo: Dictionary, visiting: Dictionary) -> int:
	if memo.has(nid):
		return int(memo[nid])
	if visiting.has(nid):
		return 0
	visiting[nid] = true
	var d := 0
	for src in nodes[nid]["main"]:
		d = maxi(d, 1 + _depth(nodes, str(src), memo, visiting))
	visiting.erase(nid)
	memo[nid] = d
	return d


## The era id of a box: the first era rule (data/discovery.json "eras") that
## matches one of its items; the last rule takes the rest.
static func _era_of(n: Dictionary) -> String:
	var rules: Array = cfg().get("eras", [])
	for rule: Dictionary in rules:
		for m in n["members"]:
			if _matches(rule, str(m), GameData.item(str(m))):
				return str(rule["id"])
	return str(rules[rules.size() - 1]["id"]) if not rules.is_empty() else ""


static func era_name(id: String) -> String:
	for rule in cfg().get("eras", []):
		if str(rule["id"]) == id:
			return str(rule["name"])
	return id


static func era_color(id: String) -> Color:
	for rule in cfg().get("eras", []):
		if str(rule["id"]) == id:
			return Color.html(str(rule.get("color", "8d8a80")))
	return Color(0.55, 0.54, 0.5)


## The way to a box: it and everything it is drawn joined to, back to the
## start, in the order to do them (a box comes after what it needs).
static func way_to(g: Dictionary, nid: String) -> Array[String]:
	var nodes: Dictionary = g["nodes"]
	var seen := {}
	var stack: Array = [nid]
	while not stack.is_empty():
		var x: String = stack.pop_back()
		if seen.has(x) or not nodes.has(x):
			continue
		seen[x] = true
		for p in nodes[x]["main"]:
			stack.append(str(p))
	var out: Array[String] = []
	for x in seen:
		out.append(str(x))
	out.sort_custom(func(a: String, b: String) -> bool:
		var da: int = nodes[a]["depth"]
		var db: int = nodes[b]["depth"]
		if da != db:
			return da < db
		return str(nodes[a]["name"]) < str(nodes[b]["name"]))
	return out


static func _link(nodes: Dictionary, of: Dictionary, src: String, dst_nid: String, kind: String) -> void:
	if not of.has(src):
		return
	var a := str(of[src])
	if a == dst_nid:
		return
	var dst: Dictionary = nodes[dst_nid]
	if not (dst["ins"] as Dictionary).has(a) or kind == "input":
		dst["ins"][a] = kind
	(nodes[a]["outs"] as Dictionary)[dst_nid] = true


# --- what a player has ------------------------------------------------------------

## {nid: {"s": state, "miss": [names of what is missing]}} for a player who has
## come across `kn` ({item id: true}) and made `made` ({item id: true}).
static func states(g: Dictionary, kn: Dictionary, made: Dictionary) -> Dictionary:
	var nodes: Dictionary = g["nodes"]
	var of: Dictionary = g["of"]
	var out := {}
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		var made_any := false
		var known_any := false
		for m in n["members"]:
			made_any = made_any or made.has(m)
			known_any = known_any or kn.has(m)
		if made_any:
			out[nid] = {"s": MADE, "miss": []}
			continue
		if known_any:
			out[nid] = {"s": HAVE, "miss": []}
			continue
		if bool(n["leaf"]):
			out[nid] = {"s": FAR, "miss": []}
			continue
		var best: Array = []
		var best_score := 1 << 30
		for way in n["ways"]:
			var miss: Array[String] = []
			var hits := 0
			for i in way["in"]:
				if not _have(nodes, of, kn, str(i)):
					var nm := str(nodes[of[i]]["name"])
					if not miss.has(nm):
						miss.append(nm)
				else:
					hits += 1
			for w in way["works"]:
				var ok: Array = w["ok"]
				if ok.is_empty():
					continue
				var have := false
				for t in ok:
					if kn.has(t):
						have = true
						break
				if not have and not miss.has(str(w["word"])):
					miss.append(str(w["word"]))
				elif have:
					hits += 1
			# A way with nothing known in it is not within reach: "short"
			# means a step from what the player already has.
			var score := miss.size() + (1000 if hits == 0 and not miss.is_empty() else 0)
			if score < best_score:
				best = miss
				best_score = score
			if best_score == 0:
				break
		var s := FAR
		if best_score == 0:
			s = READY
		elif best_score <= SHORT_MAX:
			s = SHORT
		out[nid] = {"s": s, "miss": best}
	return out


## Has the player come across `i`, an item or a box with no item of its own?
static func _have(nodes: Dictionary, of: Dictionary, kn: Dictionary, i: String) -> bool:
	if kn.has(i):
		return true
	var n: Dictionary = nodes[of[i]]
	if not n.has("virtual") or str(n["id"]) != i:
		return false
	return (n["members"] as Array).any(func(m: Variant) -> bool: return kn.has(m))


static func _state(st: Dictionary, nid: String) -> String:
	return str((st.get(nid, {}) as Dictionary).get("s", FAR))


## The nodes to draw: {nid: true}. `off` holds the segment ids switched off.
## An end product: something that leads to no other box and is no tool.
## With `goods` false only the trunk is drawn (see the class comment): the
## finished goods stay out of the drawing, even when made or found, and are
## listed under the box that opens them.
static func is_end(n: Dictionary) -> bool:
	return (n["outs"] as Dictionary).is_empty() and (n["does"] as Array).is_empty()


static func visible(g: Dictionary, st: Dictionary, mode: String, off: Dictionary, goods := true) -> Dictionary:
	var nodes: Dictionary = g["nodes"]
	var trunk: Dictionary = g["trunk"]
	var vis := {}
	# How far along the player is: the latest making step of what they have or
	# can make. Boxes shown only as "???" stop one step past it, so the tree
	# grows with the player instead of showing all that lies ahead.
	var reach := 0
	for nid in nodes:
		var rs := _state(st, nid)
		if not bool(nodes[nid]["leaf"]) and (rs == MADE or rs == HAVE or rs == READY):
			reach = maxi(reach, int(nodes[nid]["step"]))
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		if bool(n["leaf"]) or off.has(n["seg"]):
			continue
		var s := _state(st, nid)
		if not goods and not trunk.has(nid):
			continue
		match mode:
			MODE_ALL:
				vis[nid] = true
			MODE_NEXT:
				if s == READY or s == SHORT:
					vis[nid] = true
			_:
				if s != FAR:
					vis[nid] = true
				elif int(n["step"]) <= reach + 1:
					for src in n["main"]:
						var ss := _state(st, str(src))
						if ss == MADE or ss == HAVE:
							vis[nid] = true
							break
	# What the shown boxes need is shown beside them: a leaf (something found
	# in the world), or in "next" mode the other parts as well.
	var main := vis.keys()
	for nid in main:
		var ns := _state(st, str(nid))
		for src in nodes[nid]["main"]:
			var sn: Dictionary = nodes[src]
			if vis.has(src):
				continue
			var ss := _state(st, str(src))
			if mode == MODE_NEXT:
				vis[src] = true
			elif bool(sn["leaf"]) and (mode == MODE_ALL or ss == HAVE or ns == READY or ns == SHORT):
				vis[src] = true
	return vis


## The box to point at next: the earliest thing that can be made now, else the
## closest to it. "" when nothing is in reach.
static func next_try(g: Dictionary, st: Dictionary) -> String:
	var nodes: Dictionary = g["nodes"]
	var best := ""
	var rank := 1 << 30
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		var s := _state(st, nid)
		if bool(n["leaf"]) or (s != READY and s != SHORT):
			continue
		var miss: int = (st[nid]["miss"] as Array).size()
		var r := int(n["step"]) * 100 + miss * 1000 * 100
		if best == "" or r < rank or (r == rank and str(n["name"]) < str(nodes[best]["name"])):
			best = str(nid)
			rank = r
	return best


# --- layout ---------------------------------------------------------------------------

## Where each shown box goes, in grid cells: {"pos": {nid: Vector2i(column,
## row)}, "cols": [{"step", "x0", "n", "era", "band"}] (one per age and place
## in it, oldest age first, `n` columns wide), "width": columns, "height":
## rows}. A column with many boxes is cut into several of `rows_per_column`;
## the order in a column follows the boxes it joins to, to keep the lines short.
static func layout(g: Dictionary, vis: Dictionary) -> Dictionary:
	var nodes: Dictionary = g["nodes"]
	var rows := maxi(4, int(cfg().get("rows_per_column", 14)))
	var seg_ix := {}
	for i in (g["segments"] as Array).size():
		seg_ix[g["segments"][i]["id"]] = i
	var by_step := {}   # age rank * 1000 + place in the age -> boxes
	var kids := {}   # nid -> the shown boxes drawn joined to it
	var order_of := era_order()
	var group := {}
	for nid in vis:
		var step: int = order_of.find(str(nodes[nid]["era"])) * 1000 + int(nodes[nid]["age_depth"])
		group[nid] = step
		if not by_step.has(step):
			by_step[step] = []
		(by_step[step] as Array).append(str(nid))
		for p in nodes[nid]["main"]:
			if vis.has(p):
				if not kids.has(p):
					kids[p] = []
				(kids[p] as Array).append(str(nid))
	var steps: Array = by_step.keys()
	steps.sort()
	var y := {}
	for step in steps:
		var arr: Array = by_step[step]
		arr.sort_custom(func(a, b):
			var sa: int = seg_ix.get(nodes[a]["seg"], 99)
			var sb: int = seg_ix.get(nodes[b]["seg"], 99)
			if sa != sb:
				return sa < sb
			return str(nodes[a]["name"]) < str(nodes[b]["name"]))
		_set_rows(arr, y)
	for sweep in 4:
		var forward := sweep % 2 == 0
		var order := steps if forward else steps.duplicate()
		if not forward:
			order.reverse()
		for step in order:
			var arr2: Array = by_step[step]
			var key := {}
			for nid in arr2:
				var tot := 0.0
				var cnt := 0
				var links: Array = []
				if forward:
					for p in nodes[nid]["main"]:
						if vis.has(p):
							links.append(p)
				else:
					links = kids.get(nid, [])
				for o in links:
					if int(group[o]) != int(step):
						tot += float(y[o])
						cnt += 1
				key[nid] = tot / cnt if cnt > 0 else float(y[nid])
			arr2.sort_custom(func(a, b):
				if key[a] != key[b]:
					return key[a] < key[b]
				return str(nodes[a]["name"]) < str(nodes[b]["name"]))
			_set_rows(arr2, y)
	var pos := {}
	var cols := []
	var x := 0
	var height := 0
	for step in steps:
		var arr3: Array = by_step[step]
		var n_sub := ceili(float(arr3.size()) / rows)
		for i in arr3.size():
			pos[arr3[i]] = Vector2i(x + i / rows, i % rows)
		var era := str(order_of[int(step) / 1000])
		height = maxi(height, mini(arr3.size(), rows))
		cols.append({"step": step, "x0": x, "n": n_sub, "era": era, "band": era_name(era)})
		x += n_sub
	return {"pos": pos, "cols": cols, "width": x, "height": height}


## Rows 0..n-1 in list order, scaled to 0..1 so columns of different lengths
## line up.
static func _set_rows(arr: Array, y: Dictionary) -> void:
	var span := maxf(1.0, float(arr.size() - 1))
	for i in arr.size():
		y[arr[i]] = float(i) / span
