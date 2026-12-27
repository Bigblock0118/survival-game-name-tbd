extends RefCounted
## Smoke checks for prospecting finds saved to the map (asked for by Block,
## 2026-12-27; ProspectFinds): a good panful, a nugget and copper ore rock
## studied with I each mark themselves on the map you carry, one sign per
## metal per square that a richer find moves and renames, outside the hand
## sign cap; and a companion awake within the teaching distance gets your
## finds once, with whose find it was (Block, question 95504 (a)). Found by
## tests/step_finder.gd; `t` is the smoke test.


static func _finds_on(st: Dictionary) -> Array:
	var out := []
	for pg in Maps.data(st)["pages"]:
		for sg in (pg as Dictionary).get("signs", []):
			if str((sg as Dictionary).get("auto", "")) == "find":
				out.append(sg)
	return out


static func _named(signs: Array, part: String) -> Dictionary:
	for sg in signs:
		if str(sg["name"]).contains(part):
			return sg
	return {}


static func run(t) -> void:
	print("-- prospecting finds on the map")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(180, 140)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the prospecting finds tests")
	var saved_p: Dictionary = a.players[1].duplicate(true)
	a.survival_frozen = true
	t._clear_inv()
	var inv := a.inventory(1)
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(me)
	a.players[1]["name"] = "Block"
	a.players[1].erase("finds")
	a.players[1].erase("finds_got")
	a.give_stack(1, Quality.make_stack("map_bark"))
	var bark: Dictionary = inv["map"][0]
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	t.check(bool(Maps.current_page(bark).get("anchored", false)), "the bark map in the map slot has a marked page round the site")

	# --- panning finds
	var m := float(ProspectFinds.cfg().get("cell_m", 64.0))
	var spot := Vector3(floorf(me.x / m) * m + 8.0, me.y, floorf(me.z / m) * m + 8.0)
	t.check(not ProspectFinds.note(a, 1, "pan_copper", spot, 0.1) and _finds_on(bark).is_empty(), "a few faint specks in the pan mark nothing")
	t.check(ProspectFinds.note(a, 1, "pan_copper", spot, 0.25), "a good trail of copper in the pan is a find")
	var f := _finds_on(bark)
	t.check(f.size() == 1 and str(f[0]["name"]) == "Copper in the pan" and str(f[0]["icon"]) == "find" and int(f[0]["by"]) == 1,
		"it marks itself on the map in the slot (%s)" % [f])
	t.check(MapSigns.has("find") and MapSigns.auto_only("find") and MapSigns.rows("find").size() > 0, "the find sign has its picture")
	t.check(not ProspectFinds.note(a, 1, "pan_copper", spot + Vector3(3, 0, 3), 0.3) and _finds_on(bark).size() == 1, "another trail in the same stretch adds no second sign")
	t.check(ProspectFinds.note(a, 1, "pan_copper", spot + Vector3(2, 0, 0), 0.5), "a richer pan there is noted")
	f = _finds_on(bark)
	t.check(f.size() == 1 and str(f[0]["name"]) == "Copper in the pan, rich" and is_equal_approx(float(f[0]["x"]), spot.x + 2.0), "and moves and renames the one sign (%s)" % [f])
	t.check(ProspectFinds.note(a, 1, "pan_tin", spot, 0.2) and _finds_on(bark).size() == 2, "a dark line of tin sand there gets a tin sign of its own")
	t.check(Maps._live_signs(a, bark, Maps.current_page(bark)["signs"]) == 0, "finds don't count against the page's hand sign cap")
	var far := spot + Vector3(m * 2.0, 0, 0)
	ProspectFinds.on_pan(a, 1, far, 0.0, 1, 0.0)
	t.check(not _named(_finds_on(bark), "nugget").is_empty(), "a nugget in an otherwise empty pan is a find too")
	var cfg := ProspectFinds.cfg()
	var was: Array = (cfg["marks"] as Array).duplicate()
	(cfg["marks"] as Array).erase("pan_tin")
	t.check(not ProspectFinds.note(a, 1, "pan_tin", far, 0.9), "a kind taken out of the marks list marks nothing (question 95503 is data)")
	cfg["marks"] = was

	# --- copper ore rock studied with I
	var rock := Vector3i(site.x + 1, site.y, site.z)
	var old_block := a.world.get_block_raw(rock.x, rock.y, rock.z)
	a.world.set_block(rock.x, rock.y, rock.z, BlockRegistry.id("copper_ore"))
	var mc := Vector3i(rock.x * 2, rock.y * 2 + 1, rock.z * 2)
	t.check(ProspectFinds.wants_study(a, {"kind": "voxel", "micro": mc}) and not ProspectFinds.wants_study(a, {"kind": "voxel", "micro": Vector3i(site.x * 2 - 6, site.y * 2 + 1, site.z * 2)}),
		"I studies copper ore rock and not other ground")
	var r: Dictionary = a.request_study_outcrop(1, mc)
	t.check(r.get("ok", false) and bool(r.get("noted", false)), "studying the ore rock notes it (%s)" % [r])
	var ore := _named(_finds_on(bark), "rock")
	t.check(not ore.is_empty() and str(ore["name"]) == "Copper ore in the rock", "the map marks the ore rock (%s)" % [_finds_on(bark)])
	t.check(not a.request_study_outcrop(1, Vector3i(site.x * 2 - 6, site.y * 2 + 1, site.z * 2)).get("ok", false), "studying plain ground notes nothing")
	t.check(ReplicaAuthority.args_ok("request_study_outcrop", [mc]), "co-op clients study ore rock through the forwarded request")
	a.world.set_block(rock.x, rock.y, rock.z, old_block)

	# --- shared with a companion beside you, once
	var mine := _finds_on(bark).size()
	a.add_player(7, me + Vector3(2, 0, 0))
	a.players[7]["name"] = "Kyle"
	a.give_stack(7, Quality.make_stack("map_bark"))
	var kb: Dictionary = a.inventory(7)["map"][0]
	a.players[7].erase("map_live_at")
	Maps.step_live(a)
	var got := ProspectFinds.share_near(a, 1)
	var theirs := _finds_on(kb)
	t.check(got == [7] and theirs.size() == mine, "a companion within the teaching distance gets your finds on their map (%d of %d)" % [theirs.size(), mine])
	t.check(not theirs.is_empty() and str(theirs[0]["name"]).ends_with("(Block's find)") and int(theirs[0]["by"]) == 1, "each keeps whose find it was (%s)" % [theirs])
	var pg: Dictionary = Maps.current_page(kb)
	var kept := []
	for sg in pg["signs"]:
		if str(sg.get("auto", "")) != "find":
			kept.append(sg)
	pg["signs"] = kept   # Kyle scrapes them all off
	t.check(ProspectFinds.share_near(a, 1).is_empty() and _finds_on(kb).is_empty(), "they are given once: scraped off, they stay off")
	a.update_player_position(7, me + Vector3(20, 0, 0))
	var far2 := spot + Vector3(0, 0, m * 2.0)
	ProspectFinds.note(a, 1, "pan_tin", far2, 0.5)
	t.check(ProspectFinds.share_near(a, 1).is_empty(), "a companion 20 m off gets nothing")
	a.update_player_position(7, me + Vector3(1, 0, 1))
	t.check(ProspectFinds.share_near(a, 1) == [7] and _finds_on(kb).size() == 1, "come back beside you, they get the new find only")
	a.players.erase(7)
	a.players[1] = saved_p
	t._stand(me)
