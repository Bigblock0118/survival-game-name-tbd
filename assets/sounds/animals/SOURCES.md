# Animal sound sources

Every file here is **generated** by `tools/audio/make_animals.py` (numpy; each
sound has its own seed, taken from its name). No recordings, samples or
third-party sounds are used, so the files belong to the project with no licence
terms to follow. These are placeholders (Block, 2026-12-19: to be improved;
question 790). To change a sound, edit the script and run
`python3 tools/audio/make_animals.py [name ...]` from the repository root, then
run `godot --headless --path . --import` to re-import.

Voices use a source-and-filter model: glottal pulses following a pitch curve
(with jitter, shimmer, breath noise, roughness and sometimes a subharmonic)
through a few formant resonances that can move over the call.

| File | What it is | How it is made |
|---|---|---|
| `wolf_howl.wav` | a lone wolf howling | smooth pulses swooping 300 to 500 Hz with a slow waver, through a dark "oo-ah" tract |
| `wolf_chorus.wav` | wolves howling together | three howls on their own pitches, overlapping |
| `wolf_growl.wav` | a growl | a rough, creaky voice under 100 Hz through a closed low throat |
| `wolf_snarl.wav` | a snarl as it bites | a harsh open-mouthed rasp and a click of teeth |
| `wolf_yelp.wav` | a yelp of pain | a high cry jumping up and falling away |
| `fox_bark.wav` | a fox barking at night | four hoarse "wow" calls a beat apart |
| `fox_scream.wav` | a vixen's scream | a long harsh wavering shriek near 1 kHz |
| `fox_yelp.wav` | a yelp of pain | like the wolf's, higher and shorter |
| `deer_roar.wav` | a stag roaring in the rut | a deep rough roar with sinking formants, then three grunts |
| `deer_bark.wav` | a deer's alarm bark | two short hoarse "boh" barks (roe deer play it higher) |
| `deer_bleat.wav` | a deer bleating | a nasal wavering "mehh" |
| `boar_grunt_1.wav` | a boar rooting | a run of short low nasal grunts |
| `boar_grunt_2.wav` | a boar's deep grunt | one long rumbling grunt |
| `boar_snort.wav` | a boar's alarm snort | two blasts of noise through snout resonances |
| `boar_squeal.wav` | a squeal | a very high harsh piercing cry |
| `goat_bleat.wav` | a goat bleating | a bright pulse train quavering 17 times a second, "m" into "eh" |
| `goat_snort.wav` | a goat's snort | a sharp sneezing burst of noise |
| `sheep_baa_1.wav` | a ewe's "baa" | a lower, fuller bleat with a slower waver |
| `sheep_baa_2.wav` | a young sheep's "baa" | higher and shorter |
| `duck_quack.wav` | a mallard's call | a loud buzzy nasal quack, then a falling run of softer ones |
| `duck_alarm.wav` | a startled duck | six quick loud quacks |
| `goose_honk.wav` | geese honking | three nasal two-toned honks |
| `goose_hiss.wav` | a goose hissing | a long hiss with a faint rasp of voice |
| `wings_flap.wav` | a duck or goose taking off | a splash and slowing whooshing wingbeats |
| `grouse_call.wav` | a red grouse's "go-back" | croaking runs of fast clicks through formants, quickening |
| `grouse_flush.wav` | a grouse bursting up | a whirr of very fast wingbeats |
| `hare_scream.wav` | a hare's scream | a shrill rough cry |
| `hare_thump.wav` | a hare's warning thumps | two low thuds |
| `beaver_slap.wav` | a beaver's tail slap | a sharp crack and a heavy splash with bubbles |
| `fish_splash.wav` | a fish darting off | a small splash with bubbles |
| `run_hooves.wav` | loop: galloping hooves | four hoofbeats a stride (thud and scuff) |
| `walk_hooves.wav` | loop: hooves walking | four soft footfalls a stride and grass brushing |
| `run_paws.wav` | loop: paws running | quick soft padded footfalls and grass |
| `walk_paws.wav` | loop: paws walking | soft pads and grass brushing |
| `run_hop.wav` | loop: a hare bounding | paired hind-foot thumps and light fore-foot touches |
