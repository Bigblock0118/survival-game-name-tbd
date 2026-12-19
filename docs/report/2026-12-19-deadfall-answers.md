# 2026-12-19: the deadfall's open questions built

Block answered questions 800 to 803 on cards (recorded by PR 267), and this branch (`claude/project-thread-1hscq4`, after PR 263 finished the deadfall) builds them.

- **False springs (800).** In any game hour it catches nothing, a set deadfall may fall on nothing (wind, a mouse, a thief at the bait): about 1 in 100 an hour for an average trigger.
  The bait is gone, and E finds it fallen empty and props it up again.
- **Trigger cracking (802).** Each fall, on a catch or on nothing, may crack the trigger's notches (6% for an average trigger).
  A cracked trigger is spent: E takes the catch (if any) and gives back the stone, and the trap is gone.
  Both chances scale with the trigger's quality: quality 50 is the base, a poor trigger up to 3 times as often, a fine one down to half.
- **A log as the weight (801).** Set the trigger within about 1.5 m of a felled log no longer than 3 m, or right-click the log with it, and the log is propped on it instead of a stone.
  A log weighs tens of kilograms, so it kills foxes too.
  Taking the deadfall up (or a spent trigger) lays the log back where it lay; a longer log must be cut short first.
  It is drawn propped over the trigger with its far end on the ground, and flat once fallen.
- **Field guide picture (803).** Block approved the preview: the figure-4 set under a slab, and the slab fallen on a hare (`tools/guide/guide_art7.py`, `assets/guide/deadfall.png`).
  The traps page also explains empty falls, cracked triggers and log weights.
- **Tests.** `tests/smoke_deadfall.gd` gains false springs, cracking on a catch and on nothing, trigger quality, log weights (short, too long, right-clicked onto a log, put back) and the log's look.

No save format change: the new trap fields (`fell_empty`, `cracked`, `log`) are optional.
