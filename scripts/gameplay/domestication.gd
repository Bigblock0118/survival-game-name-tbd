class_name Domestication
extends RefCounted
## Wild crops domesticated over generations of saved seed (Block, question
## 2215 (a), 2026-12-22): the grains, and peas, lentils and flax. Numbers live in data/soil.json "farming"
## "domestication" (as built until a playtest, Block's rule, 2026-12-24).
##
## No per-tick work: the seed line changes only when a crop is sown and
## harvested. Saved seed carries an integer "line" (0 .. threshold - 1, omitted
## when 0 so untouched wild stacks stay identical). Sowing carries the line
## onto the crop entity; as it rises, ears shatter less and yield more.
## Harvesting a well-grown plot (mean fit >= good_fit) raises the line by 1;
## reaching threshold turns the harvest into the domestic crop's ears (wild
## einkorn -> emmer, wild barley -> domestic barley; wild peas and lentils,
## which are their own seed, into field peas and lentils). Threshing and
## winnowing carry the line forward from ears to threshed grain to clean grain.
## A species with a "seed" entry (wild flax) keeps the line on its seed back
## instead of on its gives, and that seed turns into the domestic seed.

const KEY := "line"


static func cfg() -> Dictionary:
	return Farming.cfg().get("domestication", {})


static func species_map() -> Dictionary:
	return cfg().get("species", {})


static func entry(species: String) -> Dictionary:
	return species_map().get(species, {})


static func tracks(species: String) -> bool:
	return not entry(species).is_empty()


static func threshold() -> int:
	return maxi(1, int(cfg().get("threshold", 5)))


static func good_fit() -> float:
	return float(cfg().get("good_fit", 0.75))


static func yield_bonus() -> float:
	return float(cfg().get("yield_bonus", 0.35))


static func line_of(d: Dictionary) -> int:
	return maxi(0, int(d.get(KEY, 0)))


static func set_line(d: Dictionary, line: int) -> void:
	var clamped := maxi(0, line)
	if clamped > 0:
		d[KEY] = clamped
	else:
		d.erase(KEY)


## Carry a seed line from `src` to `dst` (threshing ears -> threshed -> grain).
static func copy_line(src: Dictionary, dst: Dictionary) -> void:
	var ln := line_of(src)
	if ln > 0:
		set_line(dst, ln)


## Stacks of different seed lines stay in separate inventory slots.
static func same(a: Dictionary, b: Dictionary) -> bool:
	return line_of(a) == line_of(b)


## Short tag for inventory labels, or "" for untouched wild stacks (line 0).
static func tag(st: Dictionary) -> String:
	var ln := line_of(st)
	return "" if ln <= 0 else " (line %d/%d)" % [ln, threshold()]


## Fraction of the species' base shatter still active at `line` (1.0 at line 0,
## linearly down to 0.0 at threshold).
static func shatter_frac(species: String, line: int) -> float:
	if not tracks(species) or line <= 0:
		return 1.0
	return clampf(1.0 - float(line) / float(threshold()), 0.0, 1.0)


## Yield multiplier bonus from domestication progress on a tracked wild crop.
static func yield_mult(species: String, line: int) -> float:
	if not tracks(species) or line <= 0:
		return 1.0
	return 1.0 + yield_bonus() * clampf(float(line) / float(threshold()), 0.0, 1.0)


## Outcome of harvesting a tracked wild grain crop sown at `sown_line` with
## plot mean fit `fit`. Returns:
##   {"line", "domestic_ears", "domestic_species", "became_domestic", "advanced"}
static func next_harvest(species: String, sown_line: int, fit: float) -> Dictionary:
	var en := entry(species)
	if en.is_empty():
		return {"line": 0, "domestic_ears": "", "domestic_seed": "", "on_seed": false, "domestic_species": "", "became_domestic": false, "advanced": false}
	var base := maxi(0, sown_line)
	var rose := fit >= good_fit()
	var nxt := base + (1 if rose else 0)
	if nxt >= threshold():
		return {
			"line": 0,
			"domestic_ears": str(en.get("ears", "")),
			"domestic_seed": str(en.get("seed", "")),
			"on_seed": en.has("seed"),
			"domestic_species": str(en.get("domestic", "")),
			"became_domestic": true,
			"advanced": true,
		}
	return {
		"line": nxt,
		"domestic_ears": "",
		"domestic_seed": "",
		"on_seed": en.has("seed"),
		"domestic_species": "",
		"became_domestic": false,
		"advanced": rose,
	}


## Extra line for `Farming.crop_info` when a crop carries a saved seed line.
static func crop_note(e: Dictionary) -> String:
	var sp := str(e.get("species", ""))
	var ln := line_of(e)
	if not tracks(sp) or ln <= 0:
		return ""
	var gain := "less shattering, higher yield" if Reaping.shatters(sp) else "higher yield"
	return " Saved seed line %d/%d (%s)." % [ln, threshold(), gain]
