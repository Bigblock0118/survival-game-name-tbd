# Status: what the next playtest needs

The top priorities for the next Stone Age playtest (M6), on one short page.
The full plan is in [`ROADMAP.md`](ROADMAP.md); this page only points into it.
Last checked against `main` on 2026-12-23.

The order follows Block's M6 assessment (2026-12-22, in [M6 playtest](docs/roadmap/m6-stone-age-playtest.md)): survival is rough (players can't tell what to do or why they are suffering), building is rough, and co-op works.
Block or Kyle can reorder this list, add to it or take a line off; nobody else does.

**Owner** is the developer who asked for the work and decides how it should go; **driven by** is the agent or person doing it now.
A line's progress lives in its pull request and its roadmap file, not here.

**Played** says when a priority was last played in a tagged weekly playtest build, and what came of it (`docs/playtest/README.md`).
Whoever files a playtest's results changes the priorities' Played lines the same day, to the build's tag, the date and a short result, so a line with no date or an old one is a priority nobody has played lately.

## Priorities

1. **Early survival clarity: why am I suffering, and what do I do next?**
   Owner: Block (M6 assessment, 2026-12-22).
   Driven by: Codex.
   State: first draft on main (pull requests 551 and 559; Block asked to tackle survival, crafting, building and storage, 2026-12-23).
   Stage-change explanations and one persistent next action use the existing survival stages, including the needs preventing natural healing; no meter or balance changes.
   Next: review and verify that new co-op players can act on the hints without coaching (Block's merges answered question 3022 with this pass).
   The out-of-date "fire and shelter come later; F6 has a stand-in" line on waking from cold is fixed on main (pull request 537).
   The gaps a 2026-12-24 review found on the path to night 3 (the drink key, no hafted tool step, shelter lines asking for rafters and cordage a small hut doesn't need, the night lines, the journal's suggestion, badge tooltips that couldn't be read) are fixed in a first draft on main (pull request 673; Block answered questions 3880 to 3882 as built).
   Played: playtest-2026-12-26b, 2026-12-26, partly (Block, solo): start tips had a leftover digging-stick tip, a first-fire wood count and wood types unexplained, and no shelter built by night 3; see `docs/playtest/results/2026-12-26.md`.
2. **Camp storage that keeps gathered stock in order.**
   Owner: Block (questions 2310 to 2317, 2026-12-22).
   Driven by: Codex.
   State: first draft on main (pull requests 497, 502 and 510); the woodpile mix-ups and stale co-op choices are fixed on main (pull request 537), as are placed storage contents, pit linings and hauler cargo recovery (pull request 544).
   Next: check the merged storage changes in the playtest ([storage and carrying](docs/roadmap/storage-and-carrying.md)); live Q/RMB/E hints are a first draft on main (pull request 595).
   Played: playtest-2026-12-26b, 2026-12-26, yes (Block, solo): every storage line marked, with no notes (solo, so no co-op storage).
3. **Fire that lasts and tells you when it needs fuel.**
   Owner: Block (questions 2300 to 2303, 2026-12-22).
   Driven by: Claude Code.
   State: first draft on main (pull request 495): wood burns twice as long, embers last and can be banked, the fire shows its fuel and when it is low, and it takes fuel in bulk.
   Next: check it in the playtest ([early-game easing](docs/roadmap/m6-early-game-easing.md)).
   Played: playtest-2026-12-26b, 2026-12-26, yes (Block, solo): the fire lasted and said when it needed fuel, with no notes.
4. **Simpler building.**
   Owner: Block (option C, question 2100, 2026-12-22).
   Driven by: Claude Code.
   State: all five planned steps are first drafts on main (pull requests 474, 482, 483 and 484): placement previews with reasons, walls continuing their line, roofs placed straight onto walls, level beams in one click, and full-block log, wattle-and-daub and mud-brick walls.
   Automatic roof corners (question 2102, Block and Kyle, 2026-12-23; the hip's ridge end, Block, question 3540) are a first draft on main (pull request 642): hips and valleys come by themselves, a gable's overhang stays straight, and there is no corner key.
   Next: check it in the playtest ([building simplification](docs/roadmap/building-simplification.md)); the partial roof-layer refund fix is on main (pull request 597).
   Played: playtest-2026-12-26b, 2026-12-26, partly (Block, solo): better than before, but the building parts are confusing and hard to place; see `docs/playtest/results/2026-12-26.md`.
5. **A field guide and inspect that show the next step without digging.**
   Owner: Block (field guide, questions 3000 to 3007; wording, questions 2700 to 2710; 2026-12-23).
   Driven by: Claude Code.
   State: first draft on main (pull request 530): better search, G opens the page for what you look at, a bigger window, folders and navigation, a controls chapter; its new pictures wait for Block's approval.
   The plain-wording review is on main (pull request 524).
   Next: check it in the playtest ([field guide](docs/roadmap/m6-field-guide.md)).
   Played: playtest-2026-12-26b, 2026-12-26, partly (Block, solo): search and G worked; the Blocks tab needs pictures and the tech tree should be a true tree; see `docs/playtest/results/2026-12-26.md`.

## The playtest itself

- Goal (decided, M6): by night 3 a player can have a hafted tool, a fire that keeps going and an enclosed shelter, and night 1 is dangerous but fair.
- Proposed, not decided: a first-night checkpoint, where the players can keep their stock in order and keep a fire going by the first night (recorded with Block's assessment in [M6 playtest](docs/roadmap/m6-stone-age-playtest.md)), and an uncoached fresh-seed two-player run through night 3 (Codex's open question 3024, on main since pull request 533).
- New systems can carry on beside this list; this page says what the playtest is waiting on, not what else may be built.
