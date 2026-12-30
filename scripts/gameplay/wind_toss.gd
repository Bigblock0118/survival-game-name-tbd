class_name WindToss
extends RefCounted
## Timing the toss of grain with the wind (asked for by Block, 2026-12-29:
## "Toss when the wind gusts, or steadily in still air"; numbers in
## data/survival.json "pounding", the toss step's "wind"). The longer the basket
## rests before a toss the more is heaped for it, up to `heap_s`, so waiting
## for a gust costs nothing. In a wind a toss in a gust counts `gust` and one in
## a lull `lull`; tossing on without looking comes to about what it did before.
## In still air (indoors too) only the steady beat counts.


const REST_S := 12.0   # longer away than this and the basket is not being heaped


## How much this toss counts next to one of the old ones. Asked once a toss.
static func mult(a: GameAuthority, pid: int, pos: Vector3, sc: Dictionary) -> float:
	var w: Dictionary = sc["wind"]
	var p: Dictionary = a.players[pid]
	var now: int = a.now_ms.call()
	var beat := float(sc.get("swing_s", 1.0)) * Classes.mult(a, pid, "pound_speed")
	var rested := (now - int(p.get("toss_ms", -1000000))) / 1000.0
	p["toss_ms"] = now
	var heaped := clampf(rested / beat, 1.0, float(w["heap_s"]) / float(sc.get("swing_s", 1.0))) if rested < REST_S else 1.0
	return heaped * at(a, pos, w)


## 1 in still air, else by whether it gusts at `pos` now.
static func at(a: GameAuthority, pos: Vector3, w: Dictionary) -> float:
	match state(a, pos, w):
		"gust":
			return float(w["gust"])
		"lull":
			return float(w["lull"])
	return 1.0


## "still", "gust" or "lull" at `pos` now.
static func state(a: GameAuthority, pos: Vector3, w: Dictionary) -> String:
	if a.clock == null or Pounding.indoors(a.world, pos):
		return "still"
	var wind := Wind.at(a.clock.hours, Weather.place(a.world, pos))
	if float(wind["mean_ms"]) < float(w["breeze_ms"]):
		return "still"
	return "gust" if float(wind["gust"]) >= float(w["gust_from"]) else "lull"


## Put a toss's work into the grain, what one portion doesn't need into the next
## (a heaped basket is more than one). As Pounding.work_step.
static func pour(a: GameAuthority, id: int, e: Dictionary, step: String, amount: float) -> Dictionary:
	var out := {"ok": false}
	var key := str(Pounding.steps_of(str(e["kind"]))[step]["key"])
	var portions := 0
	for i in 8:
		var st := Pounding._next(e, step)
		if st.is_empty() or amount <= 0.001:
			break
		var need := maxf(0.1, float(Pounding.how(str(st["item"]), key).get("work", 4))) - float((e["work"] as Dictionary).get(step, 0.0))
		var r := Pounding.work_step(a, id, e, step, minf(amount, need + 0.0001))
		if not r.get("ok", false):
			break
		amount -= need
		portions += 1 if r.get("completed", false) else 0
		if not out.get("completed", false) or r.get("completed", false):
			out = r
	if portions > 1:
		out["text"] = "Tossed %d portions clean. Press E to take them." % portions
	return out


## Which way and how hard the husks blow off a toss, for the look of it.
static func drift(a: GameAuthority, pos: Vector3) -> Vector3:
	if a.clock == null or Pounding.indoors(a.world, pos):
		return Vector3(0, -0.6, 0)
	var wind := Wind.at(a.clock.hours, Weather.place(a.world, pos))
	var push := minf(6.0, float(wind["mean_ms"]) * (1.0 + float(wind["gust"])) * 0.6)
	var d: Vector2 = wind["dir"]
	return Vector3(d.x * push, -0.6, d.y * push)


## The crosshair box's line for someone tossing here.
static func words(a: GameAuthority, pos: Vector3, w: Dictionary) -> String:
	match state(a, pos, w):
		"gust":
			return "a gust: toss now"
		"lull":
			return "a lull: wait for the next gust"
	return "still air%s: toss at a steady beat, it is slow work" % (" indoors" if Pounding.indoors(a.world, pos) else "")
