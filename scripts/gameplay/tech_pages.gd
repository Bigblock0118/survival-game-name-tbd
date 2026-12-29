class_name TechPages
extends RefCounted
## How the tech tree's chapter pages are laid out (Block, 2026-12-28: tabs, an
## overview of the turning points and one page per age, branches that fork
## from their parents). `TechTreeView` draws what this returns, in grid cells:
## {"pos": {nid: Vector2(column, row)}, "cols": columns, "edges": [[from, to]],
## "pills": [{"era", "ids"}]}. Rows are not whole numbers: a box sits level
## with what it comes from. An age page also has "building": the parts listed
## under its tree (`TechBuilding.columns`).

const OVERVIEW := "overview"
const COLS := 6   # columns on a page with no earlier ages beside it
const COLS_PILLS := 5   # and with the column of pills
const MIN_ROWS := 5
const SPARE_ROWS := 1.5   # gaps a page may have over its fullest column


## The tabs, in order: the overview, then the ages.
static func ids() -> Array:
	return [OVERVIEW] + TechGraph.era_order()


static func layout(g: Dictionary, vis: Dictionary, page: String) -> Dictionary:
	return _overview(g) if page == OVERVIEW else _age(g, vis, page)


## The turning points, one column an age (data/discovery.json "keystones").
## A line joins two when the one is on the way to the other with no third
## turning point between.
static func _overview(g: Dictionary) -> Dictionary:
	var nodes: Dictionary = g["nodes"]
	var order := TechGraph.era_order()
	var marks: Array[String] = []
	for k in TechGraph.cfg().get("keystones", []):
		if nodes.has(str(k)):
			marks.append(str(k))
	var before := {}   # mark -> the marks on its way
	for m in marks:
		var set_ := {}
		for x in TechGraph.way_to(g, m):
			if x != m and marks.has(x):
				set_[x] = true
		before[m] = set_
	var edges: Array = []
	for m in marks:
		for a: String in before[m]:
			var between := false
			for b: String in before[m]:
				if b != a and (before[b] as Dictionary).has(a):
					between = true
			if not between:
				edges.append([a, m])
	var cols := {}
	for m in marks:
		var c := maxi(0, order.find(str(nodes[m]["era"])))
		if not cols.has(c):
			cols[c] = []
		(cols[c] as Array).append(m)
	var from := {}
	for m in marks:
		from[m] = []
	for e: Array in edges:
		(from[e[1]] as Array).append(e[0])
	var col := {}
	for c in cols:
		for m: String in cols[c]:
			col[m] = c
	var list: Array = marks.duplicate()
	list.sort_custom(func(a: String, b: String) -> bool:
		if int(nodes[a]["depth"]) != int(nodes[b]["depth"]):
			return int(nodes[a]["depth"]) < int(nodes[b]["depth"])
		return a < b)
	return {"pos": _rows(g, list, col, order.size(), from, edges), "cols": order.size(), "edges": edges, "pills": []}


## One age: its own boxes left to right by how many steps in, each near what it
## is made from, and what it takes from earlier ages named at the left.
static func _age(g: Dictionary, vis: Dictionary, page: String) -> Dictionary:
	var nodes: Dictionary = g["nodes"]
	var order := TechGraph.era_order()
	var here := {}
	for nid in vis:
		if str(nodes[nid]["era"]) == page and not bool(nodes[nid]["leaf"]) and not bool(nodes[nid].get("part", false)):
			here[nid] = true
	var from := {}   # nid -> its parents on this page
	var earlier := {}   # box of an earlier age -> true
	var edges: Array = []
	for nid: String in here:
		var ps: Array[String] = []
		for p: String in nodes[nid]["main"]:
			if here.has(p):
				ps.append(p)
				edges.append([p, nid])
			elif not bool(nodes[p]["leaf"]) and order.find(str(nodes[p]["era"])) < order.find(page):
				earlier[p] = true
		from[nid] = ps
	var pills: Array = []
	for era in order:
		var from_era: Array = earlier.keys().filter(func(x: String) -> bool: return str(nodes[x]["era"]) == era)
		if from_era.is_empty():
			continue
		from_era.sort_custom(func(a: String, b: String) -> bool: return str(nodes[a]["name"]) < str(nodes[b]["name"]))
		pills.append({"era": era, "ids": from_era})
	var k := COLS if pills.is_empty() else COLS_PILLS
	var rank := {}
	var ranks := 1
	for nid: String in here:
		ranks = maxi(ranks, _rank(from, nid, rank, {}) + 1)
	var list: Array = here.keys()
	list.sort_custom(func(a: String, b: String) -> bool:
		if rank[a] != rank[b]:
			return int(rank[a]) < int(rank[b])
		return a < b)
	# A long chain is folded to fit the columns: two or three of its steps
	# share one and stand under each other. A full column passes boxes on.
	var cap := maxi(MIN_ROWS, ceili(float(list.size()) / k))
	var col := {}
	var count := {}
	for nid: String in list:
		var c := int(rank[nid]) if ranks <= k else int(rank[nid]) * k / ranks
		for p: String in from[nid]:
			c = maxi(c, int(col[p]))
		while int(count.get(c, 0)) >= cap and c < k - 1:
			c += 1
		col[nid] = c
		count[c] = int(count.get(c, 0)) + 1
	var cols := 0
	for nid: String in list:
		cols = maxi(cols, int(col[nid]) + 1)
	return {"pos": _rows(g, list, col, cols, from, edges), "cols": cols, "edges": edges, "pills": pills,
		"building": TechBuilding.columns(g, vis, page, TechPrefs.off())}


## Each box's cell: its column, and a row level with what it is joined to.
## Parents first, then pulled towards their children, then parents once more;
## the whole page is then drawn no taller than its fullest column and a few.
static func _rows(g: Dictionary, list: Array, col: Dictionary, cols: int, from: Dictionary, edges: Array) -> Dictionary:
	var kids := {}
	for e: Array in edges:
		if not kids.has(e[0]):
			kids[e[0]] = []
		(kids[e[0]] as Array).append(e[1])
	var y := {}
	for c in cols:
		_place(g, list, col, c, from, {}, y)
	for c in range(cols - 2, -1, -1):
		_place(g, list, col, c, from, kids, y)
	for c in range(1, cols):
		_place(g, list, col, c, from, {}, y)
	var top := INF
	var bottom := -INF
	var count := {}
	var fullest := 0
	for nid: String in y:
		top = minf(top, float(y[nid]))
		bottom = maxf(bottom, float(y[nid]))
		count[col[nid]] = int(count.get(col[nid], 0)) + 1
		fullest = maxi(fullest, int(count[col[nid]]))
	var tall := fullest + SPARE_ROWS - 1.0   # the last row a box may take
	var squeeze := minf(1.0, tall / maxf(1.0, bottom - top))
	var stacks := {}   # column -> its boxes, from the top
	for nid: String in y:
		if not stacks.has(col[nid]):
			stacks[col[nid]] = []
		(stacks[col[nid]] as Array).append(nid)
	var pos := {}
	for c in stacks:
		var stack: Array = stacks[c]
		stack.sort_custom(func(a: String, b: String) -> bool: return float(y[a]) < float(y[b]))
		var rows := PackedFloat32Array()
		for nid: String in stack:
			var row := (float(y[nid]) - top) * squeeze
			rows.append(row if rows.is_empty() else maxf(row, rows[rows.size() - 1] + 1.0))
		# push back up what ran past the foot of the page
		var limit := tall
		for i in range(rows.size() - 1, -1, -1):
			rows[i] = minf(rows[i], limit)
			limit = rows[i] - 1.0
		for i in stack.size():
			pos[stack[i]] = Vector2(float(c), rows[i])
	return pos


static func _rank(from: Dictionary, nid: String, memo: Dictionary, visiting: Dictionary) -> int:
	if memo.has(nid):
		return int(memo[nid])
	if visiting.has(nid):
		return 0
	visiting[nid] = true
	var r := 0
	for p: String in from[nid]:
		r = maxi(r, _rank(from, p, memo, visiting) + 1)
	visiting.erase(nid)
	memo[nid] = r
	return r


## Rows for column `c`: each box as near as it can to what it wants to be
## level with (its parents, or with `kids` its children), one row apart, a box
## made from one in the same column straight under it.
static func _place(g: Dictionary, list: Array, col: Dictionary, c: int, from: Dictionary, kids: Dictionary, y: Dictionary) -> void:
	var nodes: Dictionary = g["nodes"]
	var mine: Array = list.filter(func(x: String) -> bool: return int(col[x]) == c)
	var want := {}
	var under := {}   # parent in this column -> the boxes under it
	var roots: Array = []
	for nid: String in mine:
		var same := ""
		for p: String in from[nid]:
			if int(col[p]) == c:
				same = p
		if same != "":
			if not under.has(same):
				under[same] = []
			(under[same] as Array).append(nid)
			continue
		roots.append(nid)
		var near: Array = kids.get(nid, []) if not kids.is_empty() else from[nid]
		var sum := 0.0
		var n := 0
		for o: String in near:
			if int(col[o]) != c and y.has(o):
				sum += float(y[o])
				n += 1
		if n > 0:
			want[nid] = sum / n
		elif y.has(nid):
			want[nid] = float(y[nid])
	roots.sort_custom(func(a: String, b: String) -> bool:
		var wa := float(want.get(a, INF))
		var wb := float(want.get(b, INF))
		if wa != wb:
			return wa < wb
		if nodes[a]["seg"] != nodes[b]["seg"]:
			return str(nodes[a]["seg"]) < str(nodes[b]["seg"])
		return str(nodes[a]["name"]) < str(nodes[b]["name"]))
	var seq: Array = []
	var stack := roots.duplicate()
	stack.reverse()
	while not stack.is_empty():
		var x: String = stack.pop_back()
		seq.append(x)
		var below: Array = under.get(x, [])
		below.reverse()
		stack.append_array(below)
	var at := -INF
	var drift := 0.0
	var wanted := 0
	for nid: String in seq:
		var here := maxf(at + 1.0, float(want.get(nid, at + 1.0))) if at > -INF else float(want.get(nid, 0.0))
		y[nid] = here
		at = here
		if want.has(nid):
			drift += here - float(want[nid])
			wanted += 1
	# pushed down by crowding: move the column back so it sits centred on what it wants
	if wanted > 0:
		for nid: String in seq:
			y[nid] = float(y[nid]) - drift / wanted
