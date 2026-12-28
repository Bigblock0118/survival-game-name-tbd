# Hunting hit and wound feedback (2026-12-28)

Asked for by Block (the "Hunting and wildlife feedback" part of Block's audit).

The audit said there was no wounded sound and no blood trail.
Both were already on main (`AnimalSounds` "hurt", `Wounds`), as was slowing when wounded, so this adds what was missing:

- A flinch when struck, timed to the swing or the spear's arrival.
- A visible limp under 40% health, an occasional cry, and a closer blood trail for some hours.
- Tracks with blood by them read "spotted with blood".
- An aim cue round the crosshair while a throw or bow is drawn.
- Bows, spear-throwers and slings are drawn by holding right click (question 115502).

No save version change (one new optional key on animals, `hurt_h`) and no co-op protocol change.
Arrows still have no flight drawn, and an animal killed by a throw still drops at the release, before the spear arrives.
