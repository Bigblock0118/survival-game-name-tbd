# Questions 3510 to 3519: islands in the sea

Nothing here waits on an answer; issue #1232 is closed.

Raised by Kyle's ask for islands (2026-12-23: "add islands", "i want there to be a reason the use boats later on"); the plan is in `docs/roadmap/ocean-and-coasts.md` and the design in `docs/design/sea.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3510. **What should islands have that the mainland doesn't, so boats are worth it?**
      Options: (a) **seabird colonies: nesting seabirds with eggs, feathers and down in spring, only on islands** (recommended: true to life, and eggs, feathers and down feed food, fletching and bedding that already exist); (b) untouched game and old sites: full game stocks and a likelier old camp or work site; (c) both, seabirds first; (d) nothing special yet, planned when boats come.
      **Answered by Kyle (2026-12-23, on a card): (c), both, seabird colonies first, then untouched game and old sites.** First draft on main (pull request 638).

3511. **How many islands, and how big?** First draft: four sea basins in five hold one to three islands (none 20%, one 35%, two 30%, three 15%), each 40 to 200 m across its middle (most nearer 40), rising 3 to 16 m, no steeper than an eighth of its size.
      Options: (a) **keep the first draft until a playtest** (recommended); (b) fewer, bigger islands (up to 400 m across, room for a valley or a pond); (c) more, smaller ones, scattered like skerries.
      **Answered by Block (2026-12-24, in words and then on a card): "we need more larger and smaller islands"; picked "Mix of larger and smaller": a few larger islands up to 400 m across, and more small ones, the first draft's range widened.**
      The first draft's 40 to 200 m was each island's radius, so it already ran from 80 to about 400 m across (median about 150 m; measured over eight seeds, 2026-12-24).
      Built as a first draft on branch `claude/project-thread-zfockj`: a large island 300 to 400 m across in about half the sea basins, one or two medium ones in most, one to four small ones 60 to 100 m across, about three a basin (`docs/design/sea.md`); questions 4210 and 4211 follow from it.

3512. **How far out do islands lie?** First draft: every island's shore keeps at least 120 m out from the mainland's, and most lie 250 to 500 m out, in the middle of their sea.
      Swimming that far in cold sea water already costs warmth (`data/survival.json` water), so the far ones want a boat.
      Options: (a) **keep it** (recommended); (b) some close enough to wade to at low tide (a tidal island); (c) all far out, beyond any swim.
      Open.
      **Answered by Block (2026-12-24, on a card): (b), some islands close enough to wade to at low tide.**

3513. **What grows on an island?** First draft: the same as the mainland round it (its biome's trees and plants are placed as on any land), and no rivers, ponds or springs.
      Options: (a) **keep it for now; the shore biomes give islands their own look later** (recommended); (b) islands mostly grass and scrub, with few trees, wind-bent; (c) some islands bare rock.
      Open.
      **Answered by Block (2026-12-24, on a card): (a), keep it for now; the shore biomes give islands their own look later.**

3514. **What do the seabirds sound like?** First draft: the eider borrows the mallard's quack, lower; the gull the goose's honk, higher; the puffin the grouse's flush.
      Options: (a) **record or find free gull, eider and puffin calls for their own sounds** (recommended: a gull colony is one of the most recognisable sounds of a coast); (b) keep the borrowed sounds.
      Open.
      **Answered by Block (2026-12-24, on a card): (a), find their own gull, eider and puffin calls.**

3515. **What do the seabirds give when butchered?** First draft: the eider and gull as the mallard (feathers, down, a little meat), the puffin as the grouse.
      Options: (a) **keep it** (recommended); (b) give each its own butchery (the gull tough and little worth eating, the puffin fat).
      Open.
      **Answered by Block (2026-12-24, on a card): (a), keep the draft.**

3516. **Which other animals keep off small islands?** Kyle decided (2026-12-23) that deer and boar live only on the larger islands (first draft: 120 m round or more); wolves, bears, foxes, badgers, hares and grouse still turn up on any island.
      Options: (a) **wolves and bears also only on the larger islands; small game anywhere** (recommended: a pack or a bear can't live on a skerry); (b) keep it as it is; (c) only birds on small islands.
      Answered 2026-12-23: (a), decided by Kyle ("keep them off"); wolves and bears added to `big_island_only`.

3517. **How common are shoals, and how far out?** Kyle asked for shoals off the beach with small islets as a base spot (2026-12-23); first draft: none to three a sea basin (about 4 in 5 basins have one), the first islet 45 to 110 m out, 10 to 28 m round.
      Options: (a) **keep the draft until a playtest** (recommended); (b) more of them, closer together; (c) fewer, so each is a find.
      Open.
      **As built until a playtest (Block's rule, 2026-12-24).**
      **Answered by Block (2026-12-24, on a card): (a), keep the draft until a playtest.**
