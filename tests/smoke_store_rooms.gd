extends RefCounted
## Smoke checks for store rooms (StoreRooms; asked for by Kyle, 2026-12-24:
## "add store rooms and stuff to keep food longer"): a closed room with no
## open gaps and no fire inside keeps stored food cooler when sunk into the
## ground, keeps foxes and wolves out, says so in the target box and the
## Surroundings panel, and stops counting with a fire inside or a gap to
## the sky.


static func run(t, site: Vector3i) -> void:
	print("-- Store rooms (Kyle, 2026-12-24)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	a.survival_frozen = true
	t._clear_inv()
	var changed: Array = []
	var put := func(x: int, y: int, z: int, m: int) -> void:
		changed.append([Vector3i(x, y, z), w.get_block_raw(x, y, z)])
		w.set_block(x, y, z, m)
	t.check(not StoreRooms.cfg().is_empty() and float(StoreRooms.cfg()["raid_mult"]) < 1.0, "store room numbers are in the shelter data")
	# A 4 x 4 room dug 3 blocks down under the turf: closed, no gaps, too
	# shallow for a cellar.
	var f := site.y - 2
	for x in 4:
		for z in 4:
			for y in [f, f + 1]:
				put.call(site.x + x, y, site.z + z, VoxelDefs.AIR)
	var b := Vector3i(site.x + 1, f, site.z + 1)
	var room := Shelters.room_at(w, b)
	var r := StoreRooms.judge(w, room)
	t.check(bool(room["closed"]) and str(r["kind"]) == "store" and not bool(Cellars.check(w, room)["ok"]),
		"a sealed room dug in shallow is a store room, not a cellar (%s, %s)" % [str(r["kind"]), str(r["why"])])
	var cc := Cellars.cfg()
	var full := lerpf(float(cc["share_min"]), float(cc["share_max"]), clampf(float(room["insulation"]), 0.0, 1.0))
	t.check(float(r["earth"]) > 0.0 and float(r["earth"]) < full, "sunk %s, it leans toward the ground's cool, less than a cellar would (%.2f of %.2f)" % [
		Units.length(float(r["depth"])), float(r["earth"]), full])
	t.check(float(r["even"]) > 0.0, "its walls even out the day")
	t.check(StoreRooms.keep_c(22.0, a.clock.hours, float(r["earth"]), float(r["even"])) < 22.0, "on a warm day it keeps food cooler than the air")
	var info := StoreRooms.room_info(w, b)
	t.check(StoreRooms.room_info(w, b + Vector3i(1, 0, 1)) == info, "one flood answers for the whole room")
	# Food in a box in it keeps longer than the same box out in the open.
	var down := {"type": "storage", "pos": Vector3(b) + Vector3(0.5, 0.0, 0.5), "item": Quality.make_stack("bark_box")}
	down["item"]["contents"][0] = Quality.make_stack("crab_apples")
	var up := {"type": "storage", "pos": Vector3(site.x + 0.5, site.y + 1, site.z + 8.5), "item": Quality.make_stack("bark_box")}
	up["item"]["contents"][0] = Quality.make_stack("crab_apples")
	Storage.step(a, down, 200.0, 212.0)
	Storage.step(a, up, 200.0, 212.0)
	t.check(Spoilage.frac(Storage.contents(down)[0]) < Spoilage.frac(Storage.contents(up)[0]), "crab apples stored in the store room keep longer than out in the open")
	# Raiders seldom get in.
	var basket := {"type": "storage", "pos": Vector3(b) + Vector3(0.5, 0.0, 0.5), "item": Quality.make_stack("bark_basket")}
	basket["item"]["contents"][0] = Quality.make_stack("acorns")
	var outside := basket.duplicate(true)
	outside["pos"] = Vector3(site.x + 0.5, site.y + 1, site.z + 8.5)
	var p_in := Raiders.hour_chance(a, basket)
	var p_out := Raiders.hour_chance(a, outside)
	t.check(p_out > 0.0 and p_in < p_out * 0.5, "foxes and wolves seldom get into a store room (%.4f against %.4f an hour)" % [p_in, p_out])
	# It says so.
	t.check(StoreRooms.storage_line(a, down).begins_with("In a store room"), "the target box says the store is in a store room")
	t.check(StoreRooms.status_text(a, room, room["interior"], 22.0, a.clock.hours).begins_with("Store room: yes"), "the Surroundings panel says it's a store room")
	# Wild animals never appear inside (Kyle, 2026-12-24: "make sure the animals dont just spawn in the store room").
	t.check(StoreRooms.indoors(w, down["pos"]) and not StoreRooms.indoors(w, up["pos"]), "the store room counts as indoors, open ground doesn't")
	var leader := Animals.make("wolf", Vector3(b) + Vector3(1.5, 0.0, 1.5))
	var lid := a.entities.add(leader)
	var members := AnimalGroups.spawn_members(a, lid, leader, 4)
	var inside_n := 0
	for mid in members:
		if StoreRooms.indoors(w, a.entities.get_entity(mid)["pos"]):
			inside_n += 1
		a.entities.remove(mid)
	a.entities.remove(lid)
	t.check(inside_n == 0, "a pack spawning beside the room puts none of its members inside (%d of %d)" % [inside_n, members.size()])
	# A fire inside makes it a heated room.
	var fid := a.entities.add(Fires.make_fire(Vector3(b) + Vector3(2.5, 0.0, 1.5)), true)
	a.entities.get_entity(fid)["stage"] = "fuel"
	var hot := StoreRooms.at(a, down["pos"])
	t.check(str(hot["kind"]) == "" and bool(hot.get("heated", false)) and StoreRooms.status_text(a, room, room["interior"], 22.0, a.clock.hours).contains("no fire"),
		"a fire burning inside means it isn't a store room")
	t.check(StoreRooms.storage_line(a, down).contains("fire"), "and the target box says why")
	# The fire warms the food stored there (Kyle, question 4300 (a)).
	t.check(float(hot.get("heat_c", 0.0)) > 0.0 and Storage.keep_air_c(Storage.keep_place(a, down), 212.0) > Storage.keep_air_c(Storage.keep_place(a, up), 212.0),
		"a fire in the room warms the food stored in it (%s warmer)" % Units.temp_diff(float(hot.get("heat_c", 0.0))))
	var warm := {"type": "storage", "pos": down["pos"], "item": Quality.make_stack("bark_box")}
	warm["item"]["contents"][0] = Quality.make_stack("crab_apples")
	Storage.step(a, warm, 48.0, 260.0)
	a.entities.remove(fid)
	var cool := {"type": "storage", "pos": down["pos"], "item": Quality.make_stack("bark_box")}
	cool["item"]["contents"][0] = Quality.make_stack("crab_apples")
	Storage.step(a, cool, 48.0, 260.0)
	t.check(Spoilage.frac(Storage.contents(warm)[0]) > Spoilage.frac(Storage.contents(cool)[0]), "food beside the fire spoils sooner than in the cold store")
	t.check(str(StoreRooms.at(a, down["pos"])["kind"]) == "store", "the fire gone, it is a store room again")
	_damp(t, a, w, down, up)
	# A hole to the sky is an open gap.
	put.call(site.x + 3, site.y, site.z + 3, VoxelDefs.AIR)
	var r2 := StoreRooms.judge(w, Shelters.room_at(w, b))
	t.check(str(r2["kind"]) == "" and (str(r2["why"]).contains("open gaps") or str(r2["why"]).contains("closed")), "a gap to the sky means it isn't a store room (%s)" % str(r2["why"]))
	t.check(float(StoreRooms.at(a, down["pos"])["raid"]) == 1.0, "and raiders get in as usual")
	# A full cellar stays a cellar.
	var deep := StoreRooms.judge(w, {"closed": true, "openings": 0, "shutters": 0, "doors": 0, "floor_y": roundi(Shelters.ground_avg(w, b.x, b.z)) - 6,
		"lo": b, "hi": b, "insulation": 0.6})
	t.check(str(deep["kind"]) == "cellar" and float(deep["raid"]) < 1.0, "a room deep enough is still a cellar, sealed against raiders too")
	t.check(GuideBook.exists("entry:store_rooms") and GuideBook.chapter_of("entry:store_rooms") == GuideBook.chapter_of("entry:cellars"), "the field guide has a store rooms page in the building chapter, beside cellars")
	changed.reverse()
	for c in changed:
		var p: Vector3i = c[0]
		w.set_block(p.x, p.y, p.z, int(c[1]))
	a.survival_frozen = false


## Damp and dry stores (Kyle, question 4301 (a)): the sunk store is damp,
## dried food moulds there and roots keep; sealed or raised stores keep dry;
## rain gets into open storage under the sky.
static func _damp(t, a: GameAuthority, w: VoxelWorld, down: Dictionary, up: Dictionary) -> void:
	var room := StoreRooms.at(a, down["pos"])
	t.check(float(room["depth"]) >= float(DampStores.cfg()["damp_depth_m"]) and DampStores.damp_place(down, room, 0.0), "a store dug %s down is damp" % Units.length(float(room["depth"])))
	t.check(not DampStores.damp_place(up, StoreRooms.at(a, up["pos"]), 0.0), "a box out on the ground is not damp in dry weather")
	t.check(DampStores.mult("fish_dried", true) > 1.0 and DampStores.mult("acorn_meal", true) > 1.0 and DampStores.mult("cattail_root", true) < 1.0
		and DampStores.mult("crab_apples", true) == 1.0 and DampStores.mult("fish_dried", false) == 1.0, "damp moulds dried food and meal, keeps roots, leaves the rest")
	var sealed := {"type": "storage", "pos": down["pos"], "item": Quality.make_stack("bark_box")}
	sealed["item"]["sealed"] = true
	t.check(not DampStores.damp_place(sealed, room, 0.0) and not DampStores.damp_place({"type": "storage", "pos": down["pos"], "item": Quality.make_stack("storage_jar")}, room, 0.0),
		"a sealed bark box or a lidded jar keeps its food dry in the damp")
	t.check(DampStores.keeps_dry({"type": "storage", "pos": up["pos"], "item": Quality.make_stack("raised_cache")}), "the raised cache keeps dry")
	t.check(DampStores.damp_place({"type": "storage", "pos": up["pos"], "pit": "cut_grass", "contents": []}, {}, 0.0)
		and not DampStores.damp_place({"type": "storage", "pos": up["pos"], "pit": "birch_bark", "contents": []}, {}, 0.0), "a grass-lined pit is damp, a bark-lined one dry")
	t.check(DampStores.damp_place(up, {"kind": "cellar"}, 0.0) and DampStores.damp_place(up, {}, 0.5), "cellars and caves are damp")
	# Dried fish keeps worse in the damp store than in a sealed box beside it.
	var open_box := {"type": "storage", "pos": down["pos"], "item": Quality.make_stack("bark_box")}
	open_box["item"]["contents"][0] = Quality.make_stack("fish_dried")
	sealed["item"]["contents"][0] = Quality.make_stack("fish_dried")
	var plain_mult := Storage.spoil_mult(open_box) / Storage.spoil_mult(sealed)
	Storage.step(a, open_box, 300.0, 600.0)
	Storage.step(a, sealed, 300.0, 600.0)
	t.check(Spoilage.frac(Storage.contents(open_box)[0]) > Spoilage.frac(Storage.contents(sealed)[0]) * plain_mult * 1.3,
		"dried fish goes mouldy in the open box in the damp, not in the sealed one")
	t.check(Storage.damp_line(a, open_box).begins_with("Damp"), "the target box says the store is damp")
	# Rain gets into open storage under the sky.
	Climate.set_fixed(false)
	Climate.set_weather_override("rain")
	var place := Storage.keep_place(a, up)
	t.check(bool(place["open_sky"]) and DampStores.rained_on(true, place["where"], a.clock.hours), "rain falls on a box standing open to the sky")
	up["item"]["contents"][0] = Quality.make_stack("fish_dried")
	t.check(Storage.damp_line(a, up).begins_with("Rain"), "and the target box says rain is getting in")
	t.check(not bool(Storage.keep_place(a, down)["open_sky"]), "but not on the store room's box under its roof")
	Climate.set_weather_override("")
	Climate.set_fixed(true)
