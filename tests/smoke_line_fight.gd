extends RefCounted
## The fight with a fish on a line, numbers only (LineFight; Block, 2026-12-29):
## played by a careful hand, by one that never lets go and by one that never
## pulls.


static func run(t) -> void:
	print("-- the fight on a line")
	var careful := {}
	var greedy := {}
	for sp: String in ["perch", "trout", "pike", "salmon"]:
		careful[sp] = _play(sp, 0.35, false)
		greedy[sp] = _play(sp, 0.0, true)
	t.check(LineFight.strength("perch") < LineFight.strength("pike") and LineFight.strength("pike") < LineFight.strength("sturgeon"), "a pike pulls harder than a perch, a sturgeon harder still")
	t.check(careful.values().all(func(v: Array) -> bool: return int(v[0]) >= 18), "letting go as it runs lands nearly every fish on a fair line (%s of 20)" % str(careful))
	t.check(float(careful["perch"][1]) < float(careful["salmon"][1]) and float(careful["salmon"][1]) < 45.0, "a perch comes in sooner than a salmon, and neither takes a minute")
	t.check(int(greedy["pike"][0]) + int(greedy["salmon"][0]) <= 12, "never letting go snaps the cord on most big fish (%s)" % str(greedy))
	var f := LineFight.start("trout", 7.0, 5)
	var end := ""
	for i in 900:
		end = LineFight.step(f, false, 0.1, 1.0, 14.0)
		if end != "":
			break
	t.check(end == "slack", "never pulled, a trout throws the hook")
	t.check(float((HandLines.cfg()["pole"] as Dictionary)["hold"]) > 1.0 and float(LineFight.cfg()["hold_q100"]) > float(LineFight.cfg()["hold_q0"]), "a pole and a well made line hold more")


## Twenty fights: [landed, mean seconds]. `slow` is how late the hand follows
## what the fish does.
static func _play(sp: String, slow: float, always: bool) -> Array:
	var landed := 0
	var took := 0.0
	for n in 20:
		var f := LineFight.start(sp, 7.0, n * 77)
		var pull := false
		var seen: bool = f["run"]
		var since := 0.0
		for i in 2400:
			since = 0.0 if bool(f["run"]) != seen else since + 0.05
			seen = f["run"]
			if since >= slow:
				pull = always or not seen
			var end := LineFight.step(f, pull, 0.05, 1.0, 14.0)
			if end != "":
				landed += 1 if end == "in" else 0
				took += i * 0.05 / 20.0
				break
	return [landed, snappedf(took, 0.1)]
