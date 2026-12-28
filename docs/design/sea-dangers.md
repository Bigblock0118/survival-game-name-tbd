# Sea animals that hurt you (current design)

Asked for by Kyle (2026-12-24): "sea animals that will hurt you", part 3 of the sea animals (`docs/roadmap/ocean-and-coasts.md`, stage 5).
Built on pull request 776 (out at sea), whose surfacing the orca uses.
All of it lives in `SeaDangers` (`scripts/gameplay/sea_dangers.gd`), called from `Animals.step` for every species with `stings`, `hunts` or `tips_canoes`, and from the survival tick for the weever, on the host.
Numbers are in `data/survival.json` "sea_stings" and on each species in `data/animals.json`.

## The animals

- **Lion's mane jellyfish** (`lions_mane_jellyfish`): a red-brown bell trailing a mane of long tentacles, two to four together, near the surface out where the water is 2 m deep or more, early to late summer (`months` {"sea": [3, 5]}).
  It stings a player in the water within 1.8 m, with a pause between stings: painful, never deadly from full health (question 4708).
- **Moon jellyfish** (`moon_jellyfish`): a clear bell with four lilac rings, in swarms of six to ten; its sting is a faint prickle.
- **Both jellyfish are hard to see from above the water (Kyle, 2026-12-28: "way too easy to see them in the water").**
  Their clear parts (`AnimalModels._glass`, `scripts/entities/jelly.gdshader`) are always drawn after the sea's surface and fade by the water between them and an eye in the air: a faint smudge just under the surface, gone about a metre and a half down.
  Under water they show as clear bells, so a swimmer who looks ahead can still go round them.
  Before, whether the sea covered them hung on the draw order, and their stacked see-through boxes added up to solid white.
  `StormSurge.show` tells them the sea's drawn height each frame (`AnimalModels.set_sea_surface`), and the joined far mesh keeps the same material.
- **They go down with the tide:** every swimmer at sea keeps at least 0.4 m under the surface as it stands now (`FishHabits.sink_with_tide`); before, a falling tide left jellyfish hanging over the water.
- **Common stingray** (`common_stingray`): lies on sand and mud from 0.4 to 8 m deep in summer.
  Walk up to it and come within 0.7 m and it lashes your foot, then swims off; sneak (shuffle your feet) and it glides off from 1.6 m without striking (question 5111).
  Speared, it gives raw fish and fish skin.
- **Conger eel** (`conger_eel`): big, grey, on rocky beds 1.5 m deep or more, out at night; it bites a swimmer within 1.1 m.
- **Weever**: never an entity.
  Wading barefoot (water at most 0.9 m deep) over sand in the sea in summer, each metre walked has a small chance (0.4%) of treading on one: a fierce sting and a limp.
- **Orca** (`orca`): family pods of three to five in deeper water, rare, surfacing like the dolphins (`surfaces`, `SeaSurfacing`); drawn with `AnimalModels._cetacean` plus its white eye patch, flank lobe and grey saddle.
  It puts porpoises and dolphins within 40 m to flight (`hunts`); seals join the list once they are on main (pull request 797).
  Passing within 4 m of a player's canoe it may tip them out (30%, then not again for 40 s: `tips_canoes`, `SeaDangers.tip_over`, which is `Canoes.get_out`; the client drops into the water when the seat goes).
  It never attacks a swimmer (question 4707).

## Stings

- A sting costs its health less a guard: worn hides keep part of a jellyfish sting or bite off as they do bee stings (`Stings.guard`); worn shoes keep all of a weever's and half of a stingray's off (`feet` on the kind).
- The pain stays in the vitals as `sea_sting` {kind, hours left}, the worse of two kept, shown as an effect ("Jellyfish stings", "Weever sting", "Stingray wound", "Eel bite"); weever and stingray wounds slow you (speed 0.7 and 0.6) and stop sprinting.
- A sting while one still hurts costs `again_mult` (1.5×) more, so swimming through a swarm adds up.
- The pain eases with game time (`SeaDangers.step` from `Survival.step`) and says so when it is gone.
- Death from a sting is possible only from low health; the cause is the animal's id.

Field guide entry "Sea animals that hurt you" (`sea_dangers`); item `jellyfish` (a dead one, melting within hours); art from `tools/items/sea_danger_art.py`; tests in `tests/smoke_sea_dangers.gd`; no save version change (the vitals key is optional).
Open questions 5110 to 5114 in `docs/questions/q5110-sea-dangers.md`.
