# Questions 3810 to 3819: sea terrain (skerries, sea stacks and what comes after)

Nothing here waits on an answer; issue #1241 is closed.

Kyle asked for "diff sea terrain like the shoals" (2026-12-23) and chose skerries and sea stacks first on a card; he asked to "keep the rest for plans" (rock shelves with tide pools, sea cliffs with caves, salt marsh and mudflats).
Design: `docs/design/sea.md`; plan: `docs/roadmap/ocean-and-coasts.md`.

3810. **How common are skerries and sea stacks, and how big?** First draft: about 7 in 10 sea basins have one or two clusters of three to eight skerries 90 to 260 m out on a reef, and about half have one to three stacks 8 to 20 m tall, 18 to 55 m off the shore.
      Options: (a) **keep the draft until a playtest** (recommended); (b) more stacks, fewer skerries; (c) rarer, so each is a landmark.
      Open.
      **Answered by Block (2026-12-24, on a card): (a), keep the draft until a playtest.**

3811. **Should seabirds nest on skerries and stacks?** Real seabird colonies favour stacks and skerries; today the eider, gull and puffin keep to the islands out at sea (pull request 638).
      Options: (a) **yes, gulls and puffins on stacks and skerries too, once 638 merges** (recommended); (b) keep them to the far islands, so boats have more reason.
      Answered 2026-12-23: yes, decided by Kyle ("yes they sould"); the eider, gull and puffin spawn on skerries and stacks too (`Animals.on_island`).

3812. **What rock are skerries and stacks?** First draft: whatever rock the generator lays under the sea there, bare.
      Options: (a) **keep the local rock** (recommended); (b) always a hard rock (granite or basalt), as real skerries are what the sea couldn't wear away.
      Open.
      **Answered by Block (2026-12-24, on a card): (a), keep the local rock.** As built.

3813. **How many seabird nests, and only in season?** First draft (Kyle asked for the art of pull request 679 to go in, 2026-12-24): nests stand all year at the densities in `data/plants.json` (eider and gull 0.006, puffin 0.004: a tenth of the first draft's, after Kyle found a beach crowded with them, 2026-12-25: "crazy amount of sea nests") and regrow their eggs in two to three weeks; the birds lay only in their nesting months.
      Options: (a) **nests hold eggs only in the nesting months, empty nests the rest of the year (the art's empty nests)** (recommended); (b) keep the draft; (c) fewer nests.
      Answered (a), decided for Kyle on the recommendation, 2026-12-24; it may change after a playtest.
      Built: eider and gull nests hold eggs from mid spring to mid summer and puffin burrows from late spring to mid summer (`months`, `gives_stage` "eggs", as berry bushes), and show the art's empty nests the rest of the year and once picked; densities unchanged.
