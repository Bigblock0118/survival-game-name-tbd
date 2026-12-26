extends RefCounted
## Items never lie on a lit fire (Block, 2026-12-24, finding 26 of the Stone
## Age playtest; FireClear): spawned and dropped items slide off a lit
## campfire to just past its edge, and a fire that is out keeps what lands on it.


static func run(t) -> void:
	var a: GameAuthority = t.authority
	var pid := 7340
	var site: Vector3 = a.players[1]["pos"] + Vector3(-5.0, 0.0, 5.0)
	site.y = a.world.ground_height_at(site.x, site.z, site.y + 4.0)
	a.add_player(pid, site)
	var fpos := site + Vector3(0.0, 0.0, -1.5)
	fpos.y = a.world.ground_height_at(fpos.x, fpos.z, site.y + 2.0)
	var fid := a.entities.add(Fires.make_fire(fpos), true)
	var fe := a.entities.get_entity(fid)
	var r := FireClear.clear_m()
	var made: Array[int] = []
	# A fire that is out keeps what is dropped on it.
	var cold := a._spawn_item(Quality.make_stack("stick", 1), fpos)
	made.append(cold)
	t.check((a.entities.get_entity(cold)["pos"] as Vector3).distance_to(fpos) < 0.01,
		"an item dropped on a fire that is out stays where it fell")
	# Lit: an item landing in the middle or near the edge slides off.
	fe["stage"] = "fuel"
	a.entities.changed(fid)
	var bad := []
	for off in [Vector3.ZERO, Vector3(0.3, 0.0, 0.1), Vector3(-0.2, 0.0, -0.5)]:
		var id := a._spawn_item(Quality.make_stack("wooden_post", 1), fpos + off)
		made.append(id)
		var p: Vector3 = a.entities.get_entity(id)["pos"]
		if Vector2(p.x - fpos.x, p.z - fpos.z).length() < r:
			bad.append(p)
	t.check(bad.is_empty(), "items spawned on a lit fire slide off past its edge (%s)" % str(bad))
	var far := a._spawn_item(Quality.make_stack("stick", 1), fpos + Vector3(2.0, 0.0, 0.0))
	made.append(far)
	t.check(Vector2((a.entities.get_entity(far)["pos"] as Vector3).x - fpos.x - 2.0, 0.0).length() < 0.01,
		"an item landing clear of the fire stays where it fell")
	# Q aimed at the lit fire: set down beside it, not on it.
	var inv := a.inventory(pid)
	inv["hotbar"][0] = Quality.make_stack("stick", 3)
	var res := a.request_drop(pid, "hotbar:0", -1, fpos)
	var dp: Vector3 = a.entities.get_entity(int(res.get("id", -1))).get("pos", fpos) if res.get("ok", false) else fpos
	if res.get("ok", false):
		made.append(int(res["id"]))
	t.check(res.get("ok", false) and Vector2(dp.x - fpos.x, dp.z - fpos.z).length() >= r - 0.01,
		"Q aimed at a lit fire sets the thing down beside it (%s, %s)" % [str(res), str(dp)])
	inv["hotbar"][1] = Quality.make_stack("hewn_beam", 1)
	var long := a.request_drop(pid, "hotbar:1", -1, fpos)
	if long.get("ok", false):
		var lp: Vector3 = a.entities.get_entity(int(long["id"]))["pos"]
		made.append(int(long["id"]))
		t.check(Vector2(lp.x - fpos.x, lp.z - fpos.z).length() >= r - 0.01, "a long piece aimed at the fire lies beside it (%s)" % str(lp))
	else:
		t.check(str(long.get("reason", "")).contains("Not on the lit fire"),
			"a long piece with no room beside the fire says why (%s)" % str(long))
	var piles_on := 0
	for it in a.entities.near(fpos, 3.0, "item"):
		var p: Vector3 = it["pos"]
		if Vector2(p.x - fpos.x, p.z - fpos.z).length() < r and int(it["id"]) != cold:
			piles_on += 1
	t.check(piles_on == 0, "nothing new lies on the lit fire (%d)" % piles_on)
	for id in made:
		a.entities.remove(id)
	a.entities.remove(fid)
	a.players.erase(pid)
