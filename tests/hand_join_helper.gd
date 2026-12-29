extends RefCounted
## For tests: put a tool together part by part in the hands (HandAssembly;
## Block, 2026-12-26). The stock (or a metal head worked ready to haft) goes
## in the off-hand and its first part in the main hand, hold R; then each
## later part carried goes in the off-hand and R is held again, optional parts
## not carried passed over, and an empty off-hand finishes a piece with only
## optional parts left. Returns the last result of request_hand_work.
## Not a smoke step (no smoke_ prefix): load it from a test.


static func make(t, a: GameAuthority, rid: String, pid := 1) -> Dictionary:
	var r := GameData.recipe(rid)
	var inv := a.inventory(pid)
	var stock := _find(inv, func(st: Dictionary) -> bool: return HandAssembly.stock_ok(r, rid, st))
	if stock == "":
		return {"ok": false, "reason": "no %s to start the %s" % [str(r["input"]), rid]}
	_to_off(inv, stock)
	var u0 := HandAssembly._join_uses(r, 0)
	var part := _find(inv, func(st: Dictionary) -> bool: return HandAssembly._part_fits(u0, st))
	if part == "":
		return {"ok": false, "reason": "no first part for the %s" % rid}
	_to_main(inv, part)
	var res := _hold(t, a, pid)
	var js := HandAssembly.joins(r)
	for j in range(1, js.size()):
		if not res.has("piece"):
			return res
		var uj := HandAssembly._join_uses(r, j)
		var addr := _find(inv, func(st: Dictionary) -> bool: return HandAssembly._part_fits(uj, st))
		if addr == "":
			continue
		_to_off(inv, addr)
		if not HandAssembly.is_piece(Inventory.held(inv)):   # more of its first part is still in the hand
			_to_main(inv, _find(inv, func(st: Dictionary) -> bool: return HandAssembly.is_piece(st)))
		res = _hold(t, a, pid)
	if res.has("piece") and not res.get("completed", false):
		_clear_off(inv)
		res = _hold(t, a, pid)
	return res


## The first address outside the two hands whose stack passes `ok`, or "".
static func _find(inv: Dictionary, ok: Callable) -> String:
	for pair in Inventory.stacks(inv):
		var addr := str(pair[0])
		if addr == Hands.OFFHAND or addr == Inventory.selected_addr(inv):
			continue
		if ok.call(pair[1]):
			return addr
	var held = Inventory.held(inv)
	if held != null and ok.call(held):
		return Inventory.selected_addr(inv)
	return ""


static func _clear_off(inv: Dictionary) -> void:
	var off = Inventory.get_slot(inv, Hands.OFFHAND)
	if off != null:
		inv["offhand"][0] = null
		Inventory.add(inv, off)


## One of the stack at `addr` into the off-hand (what was there goes back in).
static func _to_off(inv: Dictionary, addr: String) -> void:
	var one := Inventory.remove(inv, addr, 1)
	_clear_off(inv)
	inv["offhand"][0] = one


## The stack at `addr` into the main hand (a free hotbar slot selected).
static func _to_main(inv: Dictionary, addr: String) -> void:
	if addr == Inventory.selected_addr(inv):
		return
	var st = Inventory.get_slot(inv, addr)
	var n := int(st["count"])
	var moved := Inventory.remove(inv, addr, n)
	for i in Inventory.hotbar_size(inv):
		if inv["hotbar"][i] == null:
			inv["hotbar"][i] = moved
			inv["sel"] = i
			return
	var held = Inventory.held(inv)
	inv["hotbar"][Inventory.selected(inv)] = moved
	if held != null:
		Inventory.add(inv, held)


## Hold R until a part is joined or the tool is made (or it stops).
static func _hold(t, a: GameAuthority, pid: int) -> Dictionary:
	var res := {}
	for i in 60:
		t.tick(5000)
		res = a.request_hand_work(pid)
		if res.get("completed", false) or res.has("piece"):
			return res
		if not res.get("ok", false) and str(res.get("reason", "")) != "rate":
			return res
	return res


## After a workpiece's ground stages: when `r` gave back a head ready to
## haft, haft it in the hands (a flake carried for the carving) and return
## that result; otherwise `r` as it was.
static func haft(t, a: GameAuthority, r: Dictionary, rid: String, pid := 1) -> Dictionary:
	if not r.has("prepared"):
		return r
	if a.count_item(pid, "chert_flake") == 0:
		a.give(pid, "chert_flake", 1)
	return make(t, a, rid, pid)
