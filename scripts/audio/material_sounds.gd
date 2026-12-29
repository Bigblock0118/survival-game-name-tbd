class_name MaterialSounds
extends RefCounted
## The game's action sounds, recorded or built (assets/sounds/materials, made by
## tools/audio/make_materials.py; see SOURCES.md there), some in a few takes.
## ActionFeedback plays them by name like its own.

const DIR := "res://assets/sounds/materials/"
## name -> how many takes (NAME_1.wav ...), 0 for a single NAME.wav.
const SOUNDS := {"stone_ring": 3, "stone_thud": 3, "wood_snap": 3, "pot_ring_hard": 0, "pot_ring": 0,
	"pot_thud": 0, "pot_crack": 0, "wet_hiss": 0, "work_clean": 0, "work_loose": 0,
	"ui_bag": 2, "ui_page": 2, "ui_click": 2,
	"thud": 2, "ring": 2, "chip": 3, "chop": 3, "crumble": 2, "crash": 0, "place": 2, "whiff": 0, "swoosh": 0,
	"hurt": 2, "heartbeat": 0,
	"slice": 2, "scrape": 2, "carve": 2, "rustle": 3, "dig": 3, "grind": 2, "pour": 2, "slosh": 2, "creak": 2,
	"bellows": 0, "sizzle": 0}


static func has(name: String) -> bool:
	return SOUNDS.has(name)


static func path(name: String, take: int) -> String:
	return DIR + (name if int(SOUNDS[name]) == 0 else "%s_%d" % [name, take + 1]) + ".wav"


## A take of `name` at random, or null. `loop` gives a copy that repeats.
static func stream(name: String, loop := false) -> AudioStreamWAV:
	if not has(name):
		return null
	var p := path(name, randi() % maxi(1, int(SOUNDS[name])))
	if not ResourceLoader.exists(p):
		return null
	var s := load(p) as AudioStreamWAV
	if s != null and loop:
		s = s.duplicate() as AudioStreamWAV
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s
