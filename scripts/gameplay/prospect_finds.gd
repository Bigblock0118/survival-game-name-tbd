class_name ProspectFinds
extends RefCounted
## Prospecting finds saved to the map, and shared in co-op (asked for by Block,
## 2026-12-27, from the Vintage Story mod ideas; docs/design/maps.md).
## A good find marks itself on every map you carry with a marked page round
## the spot: a panful with a green trail or a dark line of tin sand, a native
## copper nugget, and copper ore rock studied with I. Like the other signs a
## map marks itself ("auto") it doesn't count against the page's sign cap,
## fades on bark with the page and can be scraped off. One sign per metal per
## `cell_m` square: a richer find there moves and renames it.
## Each player keeps their own finds (players[pid]["finds"]), and a companion
## awake within the teaching distance gets them written on their carried maps
## once, with whose find it was (Block, question 95504 (a)); what they were
## given is kept in players[pid]["finds_got"] so a sign they scrape off stays
## off. Which finds mark themselves is data/metal.json "finds" marks (question
## 95503, built to its recommended option until Block answers). Host only.


static func cfg() -> Dictionary:
	return GameData.metal_cfg("finds")


## Whether finds of `kind` ("pan_copper", "pan_tin", "nugget", "outcrop")
## mark themselves.
static func marks(kind: String) -> bool:
	return kind in (cfg().get("marks", []) as Array)


## The map key of a find of `metal` at (x, z): one per metal per cell_m square.
static func key_of(metal: String, x: float, z: float) -> String:
	var m := maxf(1.0, float(cfg().get("cell_m", 64.0)))
	return "find:%s:%d,%d" % [metal, floori(x / m), floori(z / m)]


## The level a find of `kind` with this amount reaches ({} below the least).
static func level(kind: String, amount: float) -> Dictionary:
	var k: Dictionary = (cfg().get("kinds", {}) as Dictionary).get(kind, {})
	for lv in k.get("levels", []):
		if amount >= float((lv as Dictionary).get("min", 0.0)):
			return lv
	return {}


## Note a find of `kind` by pid at pos (amount: the richness read, 1 for a
## nugget or rock). Kept in the player's finds and written on their carried
## maps. Returns whether it was new, or richer than the one noted there.
static func note(a: GameAuthority, pid: int, kind: String, pos: Vector3, amount := 1.0) -> bool:
	if a is ReplicaAuthority or not a.players.has(pid) or not marks(kind):
		return false
	var lv := level(kind, amount)
	if lv.is_empty():
		return false
	var metal := str(((cfg().get("kinds", {}) as Dictionary).get(kind, {}) as Dictionary).get("metal", kind))
	var key := key_of(metal, pos.x, pos.z)
	var p: Dictionary = a.players[pid]
	var finds: Dictionary = p.get("finds", {})
	var rank := int(lv.get("rank", 1))
	if finds.has(key) and int((finds[key] as Dictionary).get("rank", 0)) >= rank:
		return false
	var f := {"x": pos.x, "z": pos.z, "name": str(lv.get("name", "")), "rank": rank, "metal": metal,
		"t": a.clock.hours if a.clock != null else 0.0}
	finds.erase(key)
	finds[key] = f   # newest last, so the oldest go first past the cap
	var cap := int(cfg().get("max_finds", 200))
	while finds.size() > cap:
		finds.erase(finds.keys()[0])
	p["finds"] = finds
	var maps := write(a, pid, key, f, pid)
	if not maps.is_empty():
		a.feedback.emit(pid, "Your %s marks the spot: %s." % [" and ".join(maps), str(f["name"]).to_lower()])
	return true


## Write find `f` (key) on every map pid carries, by player `by`: a new sign
## on the first marked page holding the spot, or a sign already there for the
## key moved and renamed when the find is richer. A find another player
## gave names them. Returns the names of the maps written on.
static func write(a: GameAuthority, pid: int, key: String, f: Dictionary, by: int) -> Array:
	var out := []
	var sign_name := str(f["name"])
	if by != pid:
		sign_name = "%s (%s's find)" % [sign_name, str(a.players.get(by, {}).get("name", "Player %d" % by))]
	var t := a.clock.hours if a.clock != null else 0.0
	for st in Maps.carried(a.inventory(pid)):
		var pages: Array = Maps.data(st)["pages"]
		var had: Dictionary = {}
		var at := -1
		for i in pages.size():
			var pg: Dictionary = pages[i]
			for sg in pg.get("signs", []):
				if str((sg as Dictionary).get("place", "")) == key:
					had = sg
			if at < 0 and Maps.cell_of(pg, float(f["x"]), float(f["z"])).x >= 0:
				at = i
		if not had.is_empty():
			if int(had.get("rank", 0)) >= int(f["rank"]):
				continue
			had.merge({"x": float(f["x"]), "z": float(f["z"]), "name": sign_name, "rank": int(f["rank"]), "by": by, "t": t}, true)
		elif at >= 0:
			var pg: Dictionary = pages[at]
			var signs: Array = pg.get("signs", [])
			signs.append({"x": float(f["x"]), "z": float(f["z"]), "icon": str(cfg().get("icon", "find")), "name": sign_name, "by": by,
				"t": t, "auto": "find", "place": key, "rank": int(f["rank"])})
			pg["signs"] = signs
		else:
			continue
		out.append(ItemDefs.item_name(str(st["item"])).to_lower())
	if not out.is_empty():
		a.inventory_changed.emit(pid)
	return out


# --- the finds ---------------------------------------------------------------------

## After a full panful (Panning.use): r and rt are the copper and tin
## richness read, nuggets how many nuggets came up.
static func on_pan(a: GameAuthority, pid: int, pos: Vector3, r: float, nuggets: int, rt: float) -> void:
	if nuggets > 0:
		note(a, pid, "nugget", pos)
	note(a, pid, "pan_copper", pos, r)
	note(a, pid, "pan_tin", pos, rt)


static func _outcrop_states() -> Array:
	var out := []
	for n in cfg().get("outcrop_blocks", []):
		out.append(BlockRegistry.id(str(n)))
	return out


## Whether I at this target studies ore rock (the authority reads it again).
static func wants_study(a: GameAuthority, target: Dictionary) -> bool:
	if not marks("outcrop") or str(target.get("kind", "")) != "voxel" or not target.has("micro") or a.world == null:
		return false
	var mc: Vector3i = target["micro"]
	return a.world.get_micro(mc.x, mc.y, mc.z) in _outcrop_states()


## I at ore rock: look the stained rock over, and the maps you carry mark
## it. Host only (request_study_outcrop).
static func study(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	if not a.players.has(pid) or a._asleep(pid) or not marks("outcrop"):
		return a._fail(pid, "")
	if not (a.world.get_micro(mc.x, mc.y, mc.z) in _outcrop_states()):
		return a._fail(pid, "")
	var pos := GameAuthority.micro_center(mc)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "")
	var fresh := note(a, pid, "outcrop", pos)
	return {"ok": true, "action": "study_outcrop", "noted": fresh}


# --- sharing in co-op --------------------------------------------------------------

## Every player's finds written once on the maps of companions awake within
## the teaching distance. Checked every share_every_h game hours; called from
## the host's tick.
static func step(a: GameAuthority) -> void:
	if a is ReplicaAuthority or a.players.size() < 2 or a.clock == null:
		return
	var c := cfg()
	var every := float(c.get("share_every_h", 0.02))
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		if (p.get("finds", {}) as Dictionary).is_empty():
			continue
		if a.clock.hours - float(p.get("finds_shared_h", -INF)) < every:
			continue
		p["finds_shared_h"] = a.clock.hours
		share_near(a, int(pid))


## pid's finds written on the maps of companions awake within the teaching
## distance who haven't had them (or a richer one there). Returns the pids
## given at least one.
static func share_near(a: GameAuthority, pid: int) -> Array:
	var out := []
	if not a.players.has(pid) or a._asleep(pid) or OneLife.is_out(a, pid):
		return out
	var p: Dictionary = a.players[pid]
	var finds: Dictionary = p.get("finds", {})
	var pos: Vector3 = p["pos"]
	var near := float(Teaching.cfg().get("near_m", 6.0))
	var who := str(p.get("name", "Player %d" % pid))
	for other in a.players:
		var o := int(other)
		if o == pid:
			continue
		var op: Dictionary = a.players[o]
		if a._asleep(o) or OneLife.is_out(a, o) or (op["pos"] as Vector3).distance_to(pos) > near:
			continue
		var got: Dictionary = op.get("finds_got", {})
		var own: Dictionary = op.get("finds", {})
		var n := 0
		for key in finds:
			var f: Dictionary = finds[key]
			var rank := int(f.get("rank", 1))
			if int(got.get(key, 0)) >= rank or int((own.get(key, {}) as Dictionary).get("rank", 0)) >= rank:
				continue
			if write(a, o, key, f, pid).is_empty():
				continue   # no map of theirs holds the spot yet: tried again later
			got[key] = rank
			n += 1
		if n == 0:
			continue
		op["finds_got"] = got
		out.append(o)
		a.feedback.emit(o, "%s shows you where they found ore, and you mark %d find%s on your map." % [who, n, "" if n == 1 else "s"])
		a.feedback.emit(pid, "You show %s where you found ore." % str(op.get("name", "Player %d" % o)))
	return out
