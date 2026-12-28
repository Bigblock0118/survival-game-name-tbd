# M6: PvP, players hurting each other (asked for by Kyle, 2026-12-28)

Part of the plan in `ROADMAP.md`. Record decisions, status and partly built work for this part of the plan here.

## Status

- First draft on branch `claude/project-thread-msypmk` (pull request 1021); next step: Kyle's answer to question 102101, then full smoke shards and ready.

## Plan

- PvP was asked for by Kyle (2026-12-28: "add pvp to the game").
  Before it, the playtest fixes said in passing that improvised blows hurt animals only ("no PvP"; `m6-playtest-fixes.md`), which was the scope of that change, not a decision against PvP.
- As built (first draft, Kyle's choice still open, question 102101): a host's switch, off by default, in the Co-op menu ("Players can hurt each other (PvP)"), saved with the world.
- With it on, everything that hurts an animal hurts another player: a strike or thrust along the look line, a throw, an arrow or a dart, judged by the host, at the blow's own damage times `pvp.damage_mult` (question 102102).
- A player killed by another dies as from anything else: what they carried is left where they fell; in a one-life world they are out.
- Not built, open: anything that stops a player being picked on (a safe time after respawning, a camp no one can be hurt at, no harm while asleep; question 102104), and whether clothing or armour lessens a blow (question 102103).
- Design: `docs/design/pvp.md`; questions: `docs/questions/q102100-pvp.md`.
