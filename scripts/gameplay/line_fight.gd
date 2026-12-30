class_name LineFight
extends RefCounted
## The fight with a fish on a line (Block, 2026-12-29: "give and pull line or
## the cord snaps"; docs/design/line-fishing.md): numbers only, no world, so it
## can be played through in a test. The fish runs and rests by turns. Pulling
## while it rests brings it in; pulling while it runs strains the cord. Letting
## go while it runs lets it tire itself; letting go for long while it rests
## gives it slack to throw the hook. Numbers in data/animals.json
## "hand_lines" "fight".
##
## A fight is {"s" strength, "e" strength left 0..1, "d" metres out, "strain"
## 0..1, "slack" 0..1, "run", "left" seconds of this run or rest, "seed", "n"}.

const SALT := 77310


static func cfg() -> Dictionary:
	return HandLines.cfg()["fight"]


## How strong a fish is: 1 is a pike.
static func strength(species: String) -> float:
	var c := cfg()
	return clampf(float(Animals.spec(species).get("hp", 4.0)) / float(c["hp"]), float(c["least"]), float(c["most"]))


static func start(species: String, d: float, seed_n: int) -> Dictionary:
	var f := {"s": strength(species), "e": 1.0, "d": d, "strain": 0.2, "slack": 0.0, "run": false, "left": 0.0, "age": 0.0, "seed": seed_n, "n": 0}
	_turn(f)
	return f


## The next run or rest: it starts with a run, and its runs get shorter as it tires.
static func _turn(f: Dictionary) -> void:
	var c := cfg()
	f["n"] = int(f["n"]) + 1
	f["age"] = 0.0
	var u := WorldGenerator.hash3(int(f["seed"]), int(f["n"]), 3, SALT)
	f["run"] = not bool(f["run"]) and float(f["e"]) > float(c["spent"])
	var span: Array = c["run_s"] if f["run"] else c["rest_s"]
	f["left"] = lerpf(float(span[0]), float(span[1]), u) * (lerpf(0.5, 1.0, float(f["e"])) if f["run"] else 1.0)


static func spent(f: Dictionary) -> bool:
	return float(f["e"]) <= float(cfg()["spent"])


## A moment of the fight. `hold` is how much the cord takes (1 a fair hand
## line), `most_m` how much line there is. Returns "", "snap", "slack" (it threw
## the hook) or "in" (tired out and close).
static func step(f: Dictionary, pulling: bool, dt: float, hold: float, most_m: float) -> String:
	var c := cfg()
	f["left"] = float(f["left"]) - dt
	f["age"] = float(f["age"]) + dt
	if float(f["left"]) <= 0.0:
		_turn(f)
	var s: float = f["s"]
	var e: float = f["e"]
	var push := s * lerpf(0.35, 1.0, e)
	var strain: float = f["strain"]
	if f["run"]:
		f["slack"] = 0.0
		var held := pulling or float(f["d"]) >= most_m
		e -= dt * float(c["tire_held"] if held else c["tire_run"]) / sqrt(s)
		if held:   # a moment's grace when it sets off: time to let go
			strain += 0.0 if float(f["age"]) < float(c["grace_s"]) else dt * (float(c["strain_run"]) + float(c["strain_push"]) * push) / hold
		else:
			f["d"] = minf(most_m, float(f["d"]) + dt * float(c["run_mps"]) * minf(1.6, push))
			strain -= dt * float(c["ease"])
	elif pulling:
		f["slack"] = maxf(0.0, float(f["slack"]) - dt * 2.0)
		e -= dt * float(c["tire_pull"]) / sqrt(s)
		f["d"] = maxf(0.0, float(f["d"]) - dt * float(c["pull_mps"]) * (1.0 - 0.6 * clampf(push / 2.0, 0.0, 1.0)))
		strain = move_toward(strain, minf(0.6, 0.45 * push / hold), dt * float(c["ease"]))
	else:
		strain -= dt * float(c["ease"])
		f["slack"] = float(f["slack"]) + dt / float(c["slack_s"])
	f["e"] = clampf(e, 0.0, 1.0)
	f["strain"] = clampf(strain, 0.0, 1.0)
	if strain >= 1.0:
		return "snap"
	if float(f["slack"]) >= 1.0:
		return "slack"
	if float(f["d"]) <= float(c["land_m"]) and not f["run"]:
		return "in"
	return ""
