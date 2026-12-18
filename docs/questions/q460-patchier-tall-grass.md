# Questions 460 and 461

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by patchier tall grass (2026-12-18):

460. **How patchy should tall grass be?** Block asked for grass spread more across single blocks and a more random density.
     As built: about 60% of grass blocks carry a stand on average (was about 70%), in wide swaths with small clumps and gaps inside them, from near bare with lone tufts to thick, and each clump varies in size and spot on its block.
     Options: (a) keep these numbers; (b) sparser overall (about 45%, more lone tufts); (c) denser overall (about 70% again, keeping the new clumps and gaps).
     Recommended: (a) until a playtest, since every number is in `data/plants.json` "tall_grass".
     **Answered by Kyle (2026-12-18): (c), denser, about 70% again,** keeping the swaths, clumps and gaps.
     **Built:** `density` 0.75 in `data/plants.json` "tall_grass": the swaths and clumps swing far either way and are clamped, so the real share sits under the setting (0.6 gave about 58% of open grass blocks, 0.75 gives about 70%; tree shade thins it further).
     The tall grass smoke check now compares the stands with the site density (shade and water included) instead of the raw setting, and the patchiness check asks for at least 3% near-bare ground (was 5%; denser grass leaves about 5%).
     **Block chose (a), keep about 60%** (2026-12-18, on a card, at about the same time).
     Block then agreed to Kyle's 70% (2026-12-18, on a card), so **(c) stands, decided by Kyle and Block.**
461. **Gaps between grass on neighbouring blocks:** Kyle (2026-12-18) doesn't like how much space is left between the grass on one block and the grass beside it.
     Today each stand is shrunk on thinner ground (`fill_min` 0.5, `fill_jitter` 0.3) and set off-centre at random (`TallGrass.fill_at`), as Block asked for (patchier and more random, 2026-12-18), and even a full clump stays within 0.445 m of its block's centre.
     Kyle's view: stands should reach their neighbours, so the patchiness comes from which blocks are bare rather than from shrunken tufts.
     Block's recorded view: smaller off-centre tufts on thin ground.
     Options: (a) keep as built; (b) full-size, centred clumps on every grass block that has grass (`fill_min` 1.0, `fill_jitter` 0), patchiness only from bare blocks; (c) between them: clumps nearly full (`fill_min` 0.85, `fill_jitter` 0.1), kept closer to the centre, so lone tufts on thin ground still look a little smaller.
     Recommended: (c), which keeps Block's variety while closing the gaps; each is a data change in `data/plants.json` "tall_grass" (with (b) or (c) the clump-size checks in `tests/smoke_grass_scatter.gd` change too).
     Needs both developers (changes Block's 2026-12-18 direction); built as (a) until then.
     **Block chose (c) (2026-12-18, on a card):** nearly full clumps kept closer to the centre.
     Kyle asked for (b); once Kyle agrees to (c), it is a data change in `data/plants.json` "tall_grass" (`fill_min` 0.85, `fill_jitter` 0.1) plus the clump-size checks.
     **Decided by both (2026-12-18): (b), Kyle's choice.** Block agreed to Kyle's full-size, centred clumps on every grass block, so grass reaches its neighbours and the patchiness comes only from bare blocks.
     Built: `data/plants.json` "tall_grass" `fill_min` 1.0 and `fill_jitter` 0, with the clump checks in `tests/smoke_grass_scatter.gd` updated.
