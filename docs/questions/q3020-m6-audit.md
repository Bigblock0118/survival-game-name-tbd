# Questions 3020 to 3029: M6 repository audit follow-up

Raised by Codex in the [M6 repository audit](../report/2026-12-22-m6-repository-audit.md) requested by Block.
These are recommendations, not decisions; both developers retain their existing authority.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3020. **Should the existing co-op terrain bug be the first M6 release blocker?**
      PR 468 is a draft addressing a real playtest report.
      Recommended: bring the existing branch up to date, test different host/guest seeds and rejoin, review it rather than duplicate it, and then run the fresh progression test.
      **Answered by Block (2026-12-23): yes; he merged the terrain fix (PR 468), so it no longer blocks M6.**
3021. **Should the three reproduced woodpile issues be fixed in one focused regression branch?**
      Mixed bundle tallies can lose tree kinds after partial withdrawal, a stale selection can substitute green for seasoned wood, and the shared stacking function accepts wood on covered charcoal clamps.
      Recommended: preserve exact material/condition tallies even with partial inventory room, reject stale selections and refresh, and enforce charcoal restrictions before mutating inventory or the pile.
      Retain storage capacities, inputs and existing rules.
      **Answered by Block (2026-12-23): yes; he merged the focused woodpile fixes (PR 537) and the placed storage recovery fixes (PR 544).**
3022. **Should survival warnings show the most urgent cause and one useful next action?**
      Existing status badges, meters, death messages and progress hints already exist; waking in the cold still shows obsolete F6 guidance.
      Recommended: extend the existing feedback to explain cold, wetness, exhaustion, thirst, illness and immediate danger, with situational remedies and rate-limited messages.
      No new meters, forced tutorial, or new balance numbers.
      **Answered by Block (2026-12-23): yes, as recommended; he asked Codex for the survival clarity pass and merged it (PR 551, through PR 559).**
3023. **Should the first pass of Q/RMB clarity add contextual examples without remapping inputs?**
      This follows Block's request in the storage roadmap and the decisions in questions 2310–2317.
      Recommended: audit sticks, raw timber, kindling, bark, fibre, clay, baskets and firewood; show both loose-drop work and targeted workpiece or storage use where they apply, and show whether placement is possible.
      Coordinate with open PRs 530 and 524 and preserve the established Q, RMB, Shift+RMB, E and hold-E meanings.
      **Answered by Block (2026-12-23): (a), add contextual examples without remapping inputs.** First draft on main (pull request 610).

3024. **Should the next fresh co-op playtest be a measured night-1 through night-3 progression run?**
      Recommended: two players, fresh seed, no F6 or developer coaching, recording time/actions/refusals and questions for fire, storage, a hafted tool, food/water and an enclosed hut; verify save/load and rejoin, then try 3–4 players over the internet.
      Keep the existing M6 finish criteria rather than inventing new numeric balance targets.
      **Answered by Block (2026-12-23): (a), yes: a measured night-one to night-three co-op run.** Not run yet: two players, a fresh seed, no F6 or coaching.
3025. **Should co-op expose a build identifier in addition to protocol and save versions?**
      Recommended: identify whether same-version but incompatible builds can currently connect, then display a build identifier in the invite and, if needed, reject incompatible builds before applying the snapshot.
      Do not require exact commits for compatible development builds without agreement.
      **Answered by Block (2026-12-23): (a), show a build identifier in the invite and reject incompatible builds before the snapshot.** First draft on main (pull request 601): the invite shows the commit and a game data fingerprint, and the host refuses different game data, protocol or save version before the snapshot (`CoopBuild`); same-version builds with the same data but other commits still join, as Block decided in question 3480.

3026. **Should additional content and new stockpile types wait for the progression playtest findings?**
      Recommended: finish the agreed fire/storage/building usability pass and verify it together first; continue separate already-approved work only where it does not risk or duplicate the test.
      Use the results to choose the next storage and balance tasks.
      **Answered by Block (2026-12-23): (b), build approved content alongside the playtest.** Keep separate already-approved work going where it does not duplicate the test.
