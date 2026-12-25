extends RefCounted
## Smoke checks for the Block prank (Kyle, 2026-12-24): off by default; with
## the F6 switch on, players with "block" in their name are struck and set alight.


static func run(t, site: Vector3i) -> void:
	print("-- Block prank: the F6 playtest joke")
	var a: GameAuthority = t.authority
	if site == Vector3i(-1, -1, -1):
		t.check(false, "found a flat site for the Block prank tests")
		return
	var p: Dictionary = a.players[1]
	var had_name := p.has("name")
	var old_name := str(p.get("name", ""))
	var saved_pos: Vector3 = p["pos"]
	var saved_vitals: Dictionary = (p["vitals"] as Dictionary).duplicate(true)
	var gy: int = t.world.surface_block_y(site.x + 1, site.z + 1) + 1
	t._stand(Vector3(site.x + 1.5, gy, site.z + 1.5))
	t.check(not BlockPrank.is_on(a), "the Block prank starts off")
	t.check(BlockPrank.is_block_name("Block") and BlockPrank.is_block_name("xxBLOCKxx") and not BlockPrank.is_block_name("Kyle") and not BlockPrank.is_block_name(""),
		"names with block in them count, whatever the capitals")
	p["name"] = "Kyle"
	var h0 := Survival.health(p["vitals"])
	a.debug_set_block_prank(1, true)
	BlockPrank.step(a, 1000.0)
	t.check(Survival.health(p["vitals"]) == h0, "a player without block in their name is left alone")
	p["name"] = "Big Block"
	var fires0 := a.entities.typed("fire").size()
	BlockPrank.step(a, 1000.0)
	t.check(Survival.health(p["vitals"]) < h0, "a Block is struck by lightning")
	t.check(a.entities.typed("fire").size() > fires0, "a fire is lit at a Block's feet")
	p["vitals"]["health"] = 10.0
	BlockPrank.step(a, 1000.0)
	BlockPrank.step(a, 1000.0)
	t.check(Survival.health(p["vitals"]) >= float(BlockPrank.cfg()["min_health"]) - 0.001, "the strike never takes health below the floor")
	t.check(ReplicaAuthority.args_ok("debug_set_block_prank", [true]) and not ReplicaAuthority.args_ok("debug_set_block_prank", []),
		"a joined player's call to flip the prank is one the host accepts")
	a.debug_set_block_prank(1, false)
	var h1 := Survival.health(p["vitals"])
	BlockPrank.step(a, 1000.0)
	t.check(Survival.health(p["vitals"]) == h1, "with the switch off nothing happens")
	if had_name:
		p["name"] = old_name
	else:
		p.erase("name")
	p["vitals"] = saved_vitals
	p["pos"] = saved_pos
