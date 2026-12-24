# Questions 3400 to 3409: old work sites

Raised while building old work sites that teach a technique (decided by Block, question 2212, 2026-12-22: all four kinds; `docs/design/old-work-sites.md`).
These are suggestions, not decisions: each is built as its recommended option until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3400. **How common are old work sites?**
      Numbers are a first guess: each 512 m region rolls once per kind (charcoal mound 60%, fire-set adit 50% when a rock face is found, slag heap 45%, kiln ring 40%), so about one site of each kind every two regions; a site keeps 70 m from the other old sites of its region and 25 m from its region's camps.
      Options: (a) **as built** (recommended: one every few hundred metres of walking, rarer than the five camps a region); (b) rarer, about a quarter of that; (c) commoner, every kind in every region.
      **Answered by Block (2026-12-23): (a), as built.** Built as the first draft already is (PR 578).

3401. **Does finding a site only write the journal, or also change the hints?**
      Block's decision says finding one writes its step in the journal and unlocks its hint.
      Built: the journal line (with a link to the guide page about the step) and one message when you walk up to it; the next-step hints (`ProgressHints`) still follow what you carry, not what you have seen.
      Options: (a) **as built** (recommended: the hint ladder stays one simple ladder); (b) also show the step's hint in the tips box once a site of that kind has been found, whatever you carry; (c) also mark the site on a map you carry.
      **Answered by Block (2026-12-23): (c), also mark the site on a map you carry.** First draft on main (pull request 650): every map you carry that covers the site marks it with an "Old work site" sign; the hints stay as they are (questions 3790 and 3791).

3402. **Is the ruined kiln only scenery, or the start of a kiln?**
      Built as the firebox's first courses (four bricks, kiln stage one) standing on a cold pit, so a player with fireclay bricks can build it on, with a few bricks and failed pots lying about.
      Options: (a) **as built** (recommended: it shows the first step and rewards finding it); (b) scenery only: bricks lying in a ring, no pit that can be built on; (c) a whole kiln, only needing its joints sealed.
      **Answered by Block (2026-12-23): (a), the start of a kiln.** Built as the first draft already is (PR 578).

3403. **The slag heap has no slag item.**
      Block decided there is no slag item (question 658), so the heap is a mound of dark basalt rubble beside an old hearth with potsherds of broken crucibles, charcoal, and sometimes a leftover bit of picked ore or a copper bead.
      Options: (a) **as built** (recommended); (b) a real slag block and item later, with the secondary outputs plan (`docs/roadmap/feature-expansion.md`); (c) no copper left lying, sherds and charcoal only.
      **Answered by Block (2026-12-23): (a), as built, no slag item.** Built as the first draft already is (PR 578).

3404. **How much is left lying?**
      Before this change: the mound holds six charcoal and some ash (more charcoal and sticks sometimes), the adit a worn-out antler pick, four charcoal and now and then a stone maul, the heap four to six potsherds, charcoal and sometimes ore or a bead, the kiln ring two or three fireclay bricks and three potsherds.
      Options: (a) **as built** (recommended: enough to show the step, too little to skip the work); (b) nothing but the signs, no loot; (c) more, so a site is a real find.
      **Answered by Block (2026-12-23): (c), more, so a site is a real find.** First draft on branch `codex/site-supplies`.
      For playtesting, the mound guarantees 10 charcoal and 4 wood ash, the adit 8 charcoal and the worn pick, the slag heap 7 potsherds and 6 charcoal, and the kiln ring 4 loose fireclay bricks and 5 potsherds.
      The chances and quantities of extra finds stay the same.

3405. **Should the sites have pictures in the guide?**
      The new guide page "Old work sites" is text only; a picture of each site needs a preview shown to Block first.
      Options: (a) **text now, pictures after Block sees previews** (recommended); (b) no pictures.
      **Answered by Block (2026-12-23): (a), text now, pictures after Block sees previews.** The guide page stays text only for now.

3406. **Which later sites come next?**
      The four built are the Stone Age to copper path.
      Options: (a) **wait until the next age's systems are built** (recommended: a quarry, a bloomery with iron slag and a smithy come with iron); (b) add a quarry and a fish weir ruin now.
      **Answered by Block (2026-12-23): (a), wait until the next age's systems are built.** Built as the first draft already is: no later sites yet.
