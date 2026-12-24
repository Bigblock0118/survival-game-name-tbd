# M6: Stone Age playtest and tuning

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **M6** (moved from the status table in `ROADMAP.md`, 2026-12-18): Co-op playtest (listen server, join by address, remote players, world and entity sync, rejoin, other players' held tools, swings and work sounds): first draft on main (PRs 85, 86); host pause for everyone on main (PR 99). First playtest held (2026-12-17); its first batch of bug fixes and tuning is on main (PR 120; see M6). Progression hints and "Leads to" lines: first draft on main (PRs 123, 126). Action animations (first person and co-op bodies): first draft on main; Block's motion pack v03 baked onto them: first draft on main (PR 189). Co-op emotes (hold B; wave, come here, yes, look there, cheer, stop, no, shrug): first draft on main. More tuning: planned

## Plan

- Success criteria: by night 3 a player can have a hafted tool, a fire that keeps going and an enclosed shelter. Night 1 is dangerous but fair.
- A friction budget: find the steps that are tedious rather than interesting, and cut or speed them up.
- **Weekly playtest from a tagged build (asked for by Block, 2026-12-24; first draft on branch `claude/playtest-kit`):** tag `playtest-YYYY-MM-DD` on `main` publishes the Windows export as a GitHub prerelease; a short check sheet and the routine are in [`docs/playtest/README.md`](../playtest/README.md), results go in `docs/playtest/results/`, and `STATUS.md` shows a `Played` line per priority.
  Reason: about 390 pull requests merged between 2026-12-21 and 2026-12-24 while every priority still ended with "check it in the playtest".
  Not decided: the weekday and time of the playtest, who tags it, and whether the playtest is the team's one required look before a priority counts as done; those stay with Block and Kyle.
- **Current M6 assessment (Block, 2026-12-22):** survival rough (unclear what to do or why suffering, and repetitive gathering/maintenance), building rough, multiplayer working in co-op testing.
  The concrete survival priorities are early camp storage and fire maintenance: [combined early storage](storage-and-carrying.md) (started by Codex, taken over by Claude Code at Block's request, 2026-12-22) and [fire upkeep and feedback](m6-early-game-easing.md) (first draft on main, PR 495).
  Existing hints and goals are first drafts, not evidence that progression is understood; observe whether players can understand the next action and cause of suffering without developer coaching.
  Keep the building follow-up in [building simplification](building-simplification.md) and use co-op to verify the survival fixes.
  Proposed playtest checkpoint: by the first night the players can organize their gathered stock and maintain a fire while making meaningful progress, without excessive repetitive clicks.
  The existing night-3 milestone success criteria remain unchanged.
  The priorities that follow from this assessment, with who owns and drives each, are listed in [`STATUS.md`](../../STATUS.md).
- **Settled in the playtest (decided by Block):** curing times (1 game day to ret, 2 to season), mistake tolerance (each mistake ×0.92, 2–3 allowed per recipe) and the crafting-depth numbers (a flaw next to a strike adds 40% fracture chance and one left inside costs ×0.90; re-edging costs ×0.90 quality; skill reaches 50 after about 200 strikes).

- **Stabilization priorities (asked for by Block, 2026-12-23):** high priority: explain suffering and how to recover, audit crafting material and tool consumption, and check building placement, dismantling and recovery; medium priority: audit drying racks, vessels and remaining storage for item loss.
  First draft on main (Codex's pull request 551, merged through pull request 559): actionable survival warnings and a single current recovery reminder, exact mixed-part crafting refunds, recovery of surviving parts from broken carried tools, partial beam returns, and clear full-inventory collection refusals for cooking vessels.
  Follow-up first draft on main (Block, 2026-12-23; pull request 597): preserve exact mixed raw wood when shaving kindling or collecting from a hoist, and recover the remainder of a roof layer when only part of it fits.
  Held actions that kept repeating after their job ended (Block's Stone Age playtest, 2026-12-24, findings 7, 18 and 23: the drill on a lit fire, the scraper on a scraped pelt, E on clay with no room) now say why once and stop until the key is pressed again (`HeldStop`; `docs/design/action-animations.md`): first draft on main (pull request 848); next: playtest.
  Craft interruption follow-up (Block, 2026-12-23): first draft on main (pull request 618), preventing unfinishable weaving after ingredients are spent, with regression checks for refusal and resupply.
  Next: review tests, confirm the reminders in an uncoached co-op playtest, then continue the unresolved consumption and building audit.
- **Falls and injuries (Vintage Story and TerraFirmaCraft comparison, added as a suggestion at Block's request, 2026-12-18; decided: Block put falls and sprains first, question 330; first draft on main (pull request 564; `docs/design/falls.md`, questions 3290 to 3299)).** Fall damage by height and load, and a sprain that slows you for a few game hours, so health and the early healing remedies have injuries to deal with (health planned falls "later"; both games hurt you on a fall).
- **Items never hide a lit fire (decided by Block, 2026-12-24, on a card: "Block it").** Finding 26 of the Stone Age playtest: the F6 building kit fell onto a lit fire, hid it, and walking into it burned the player from 100 to 78 health. Items that would land on a lit campfire slide off to just past its edge, and Q never sets anything down on one (`FireClear`, `docs/design/fire.md`). First draft on branch `claude/fire-items-slide-off`; next: check it in the playtest.
  Block asked for fall damage on 2026-12-23 and decided on cards: sprains, worse for higher falls, with broken bones and a splint a later step (question 3290), and only time heals a sprain, not willow bark (question 3291).
  Block found sprains and fall damage happening too often (2026-12-24): running or jumping down a slope counted the whole hillside passed over as one fall, fixed so a fall counts no more than you were above the ground under you; Block then raised the heights (question 4050): harm from 4 m and a sprain on every fall from 6 m (first draft on branch `claude/project-thread-co3fm9`; next step: playtest).
  Snow, bedding, boughs and thatch soften a fall a little (Block, question 3292, 2026-12-23): first draft on main (pull request 635); next: playtest the cushion strength.
  Animals take fall damage by the same table, so herds can be driven over an edge (Block, question 3293, 2026-12-23; asked to be built the same day): first draft on main (pull request 654) (`AnimalFalls`); next: Block plays a cliff drive, open questions 3680 to 3689.
