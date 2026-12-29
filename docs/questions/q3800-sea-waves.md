# Questions 3800 to 3809: waves on the deep sea

Only 3802's bigger boats are still open, for when they exist; issue #1240 is closed.

Raised by Kyle's ask of 2026-12-23: "can we add bigger waves in storms in the deep seas", then "keep in mind we have to add boats later".
The first draft is in `docs/design/sea.md` ("Waves") and `docs/roadmap/ocean-and-coasts.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3800. **How high should the waves stand?**
      Built as a draft: crests about 0.1 m over still water on a calm day, about 0.85 m in a thunderstorm's wind and 1.2 m in a full gale (so up to 2.4 m from trough to crest), over water 6 m deep or more, fading to nothing where the sea is 2 m deep (`data/climate.json` "waves").
      Options:
      (a) Keep these until Kyle has seen them on his graphics card (recommended).
      (b) Higher storm seas (crests about 2 m): the sea is 6 to 12 m deep, so the troughs still clear the bed, but a swimmer is under most crests.
      (c) Lower (crests about 0.7 m in a gale).
      **Answered by Kyle (2026-12-26): higher, "bigger waves and swells in the deep sea with bad weather".**
      Built: crests up to 3 m in a gale and about 2.1 m in a thunderstorm, 22 to 80 m from crest to crest; at the lowest tide the deepest trough still leaves water over the bed.
      The exact heights are as built until a playtest (Block's rule, 2026-12-24).
3801. **Does a rough sea make swimming harder?**
      **Answered by Block (2026-12-26, on a card): (b), swimming in a rough sea also tires you faster and the waves carry you downwind. First draft on main (pull request 966).**
      Built: a swimmer rides up and down with the waves, and a crest over the eyes counts as under water for breath. The host supplies downwind drift and charges the extra energy cost.
      Options:
      (a) Leave it at that.
      (b) Swimming in a rough sea also tires you faster and the waves carry you downwind (recommended, once the heights are settled: it makes a storm at sea a danger of its own and matches what boats will meet).
3802. **What do storm waves do to a boat?** (boats are a later stage; Kyle, 2026-12-23: "keep in mind we have to add boats later")
      The waves are made so a boat can ride them: game code can ask the water's height and how rough the sea is at any spot (`SeaWaves.height`, `roughness`), the same for every player.
      What a storm does to a boat is not chosen.
      Options:
      (a) A small boat takes on water in a rough sea and must be bailed or brought to shore; a big one rides it out (recommended).
      (b) A small boat can capsize outright past a wave height.
      (c) Waves only rock a boat, with no danger.
      **Answered for the dugout canoe by Kyle (2026-12-23):** "make them rise with the waves" and "if the waves are too big and they are sideways to them they can flip off the canoe": a canoe rides the waves, and a big wave from the side throws the paddler out (`docs/design/canoes.md`).
      Still open for bigger boats, which don't exist yet.
3803. **Surf on the shore, and waves on big lakes?**
      Built: no waves in water under 2 m deep, so the sea lies flat along the beach, and none on fresh water.
      Options:
      (a) Leave both flat for now (recommended).
      (b) Low breaking waves along sea beaches in a storm (a look of its own: foam lines running up the sand).
      (c) Low wind waves on lakes too.
      **Answered by Block (2026-12-24, on a card): (a), leave both flat for now.** As built.
3804. **Should things on the water ride the waves?**
      **Answered by Block (2026-12-26, on a card): (a), floating items bob with the waves; the rest stays as it is. First draft on main (pull request 1000, carrying 969).**
      Only the drawn height of floating items changes, leaving sea ice, fish, seaweed and crabs as they were.
      Options:
      (a) Floating items bob with the waves; the rest stays as it is, being under water or in the shallows where there are no waves (recommended).
      (b) Leave it.
      Since the bigger storm waves (2026-12-26) swimming sea animals ride the waves too, or a trough would leave them hanging in the air; floating items are still open.
3805. **How fast does the sea rise and lie down?**
      Built: the waves follow the mean of the wind now and over the last 3 game hours (6 real minutes), so a storm sea comes up over a few minutes and outlasts the storm by as long.
      Options:
      (a) Keep it (recommended).
      (b) Follow the wind at once.
      (c) A long swell that lasts a game day after a storm.
      **Answered by Block (2026-12-24, on a card): (a), keep it.** As built.
3806. **How easily should a wave throw you out of a canoe?** (Kyle decided that it can, 2026-12-23; the numbers are a first guess)
      Built: the paddler is thrown out when the water's slope across the canoe passes 0.2 (about 11 degrees; 0.15 until the bigger storm waves of 2026-12-26), with a warning from 0.85 of that.
      With that a gale or a thunderstorm from the side does it within a short while, bow or stern on to the waves never, a calm sea never.
      The canoe stays upright and afloat with its load, and you can swim back and get in.
      Options:
      (a) As built.
      (b) Harder to tip: only a gale's waves from the side do it.
      (c) The canoe turns over too and must be righted before you can get back in.
      Claude's suggestion, not decided: (a) until it has been played.
      **Answered by Block (2026-12-24, on a card): (a), as built.**
