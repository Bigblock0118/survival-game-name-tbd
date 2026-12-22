# Questions 2040 to 2049: the flint sickle

Raised while building the flint sickle, which Block chose on 2026-12-22 from the ranking of survival systems missing against Vintage Story ("cuts grass and grain faster and loses less seed than by hand").
Built on branch `claude/project-thread-af2csy` on the recommended option of each question while the cards wait.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2040. **How does the sickle make reaping faster?** Gathering grass and grain is instant today, so there is no time to shorten.
     Options: (a) **each stroke takes a sweep** (recommended, built): one E with the sickle reaps the stand aimed at and the stands beside it (tall grass: 3 blocks across the way the player faces; wild or sown grain: up to 5 ripe stands of the same kind within 1.1 m), and the sickle wears once a stroke; (b) reaping takes time: a short hold, about 1.5 s by hand, 0.8 s with a flake and 0.4 s with the sickle (slows all gathering there is today); (c) both.
     **Answered by Block (2026-12-22): (a) each stroke takes a sweep.** Built as above.
2041. **How much seed does reaping lose without a sickle?** Wild einkorn and barley shatter when ripe.
     Options: (a) **hand and flake lose a quarter** (recommended, built): 3 ears instead of 4 by hand, flake or knife, all 4 with the sickle, sown plots the same way (`shatter` 0.25 in `data/plants.json` "reaping"; today's hand yield drops); (b) keep the hand at 4 and the sickle gives 5; (c) three steps: hand 3, flake or knife 4, sickle 5.
     **Answered by Block (2026-12-22): (a) hand and flake lose a quarter.** Built as above.
2042. **How is the sickle made?**
     Options: (a) **flakes set in a grooved haft** (recommended, built): carve a stick into a haft, cut a groove, fill it with pitch, birch tar or ochre pitch (not optional: inset blades can't be bound), press in 3 sharp flakes; (b) one blade bound on like the stone knife, glue optional; (c) as (a) on a bent green branch, so it has the hooked shape.
     **Answered by Block (2026-12-22): (a) flakes set in a grooved haft, glue required.** Built as above.
2043. **What stone, and what name?** Built: any knappable stone's flakes; the sickle is named by its flakes' stone ("Flint sickle", "Chert sickle", `by_material`) and drawn in it (`StoneLooks`); the plain item name is "Stone sickle".
     Options: (a) **as built** (recommended: flint, chert, obsidian and the rest all made real sickles); (b) flint flakes only; (c) one name, "Flint sickle", whatever the stone.
     **Answered by Block (2026-12-22, on a card): (a), as built: any knappable stone's flakes, the sickle named and drawn by its stone.**
2044. **Should the sickle cut more than grass and grain?** Built: tall grass and wild or sown einkorn and barley only. Reeds and rushes were cut with sickles too; flax is pulled, not cut, to keep the long fibre.
     Options: (a) **grass and grain only for now** (recommended); (b) also sweep reeds and rushes; (c) also cut flax (shorter fibre, faster).
     **Answered by Block (2026-12-22, on a card): (b), the sickle also sweeps reeds and rushes; flax stays pulled.** First draft on branch `claude/project-thread-emhzzg`, pull request 506 (the `sweeps` list in `data/plants.json` "reaping").
2045. **Should a worn sickle take new flakes?** Built: no repair recipe; when it breaks the haft is often left (a stick, 60%).
     Options: (a) **as built** (recommended: a new sickle is a stick, 3 flakes and pitch); (b) a repair that swaps in 3 new flakes and pitch, like re-flaking the stone knife; (c) a retouch of the edges with a pressure flaker or hammerstone.
     **Answered by Block (2026-12-22, on a card): (c), a retouch of the edges with a pressure flaker or hammerstone.** First draft on branch `claude/project-thread-emhzzg`, pull request 506 (repairs `retouch_sickle` and `retouch_sickle_flaker`).
2046. **Field guide picture for the sickle page?** Built: text only (`reaping` page in "Working the land").
     Options: (a) **a picture of the haft, groove and flakes, and a sweep across three stands** (recommended; preview first); (b) text only.
     **Answered by Block (2026-12-22, on a card): (a), a picture of the haft, groove and flakes and a sweep across three stands, shown to Block as a preview first.** Drawn (`tools/guide/guide_art11.py`, preview `previews/sickle/guide_sickle_v1.png`), waiting on Block's OK before it goes in.
