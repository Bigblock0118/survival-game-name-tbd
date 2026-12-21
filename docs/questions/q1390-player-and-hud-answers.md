# Questions 1390 to 1399: one life, hit marks and Shift+E

Raised while building Block's 2026-12-21 answers to questions 1062 (one life only), 1112 (a mark toward what hit you) and 1160 (Shift+E takes a stack); branch `claude/project-thread-27kcd0`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1390. **In a one-life co-op world, whose death ends the world?** Built: any player's death ends the world for everyone, and everyone gets the end screen with Main menu only (the dying player's names the cause, the others' says who died).
      Options: (a) **any death ends it for all** (recommended: "death ends that world's save" read plainly, one rule for solo and co-op); (b) only that player is out for good and the others play on; (c) the world ends only when every player is dead.
      **Answered by Block (2026-12-21, on a card): (b), only the player who dies is out for good and the others play on.** Built on branch `claude/project-thread-02vby8` (PR 397): only the dead player is out, and the world ends when every player, here or away, is out (question 1800).
      What the dead player can do afterwards (watch the others, leave, see their own end screen) is open: question 1700.
1391. **What happens to an ended one-life world's files?** Built: the world stays in the Load game list, marked "Ended: ... died of ... on Day N. It can't be played again.", with no Load, and Delete still works; its saves stay on disk, and no more saves are made after the death.
      While a one-life world is going, Load last save (F9, Esc menu) is refused and its Older saves list is hidden, so a death can't be taken back by loading.
      Options: (a) **keep it as built** (recommended: you can still see how it ended, and nothing is deleted without you); (b) delete the saves at once when the world ends; (c) keep it loadable for looking around but not for playing.
      **Answered by Block (2026-12-21, on a card): (c), keep it loadable for looking around but not for playing.** Built on branch `claude/project-thread-02vby8` (PR 397): Look around in Load game and on the end screen flies over the world as it ended; how it works is open as question 1801.
1392. **Should the HUD remind you the world is one life?** Built: only the New game switch and the Load game list say so.
      Options: (a) **no badge** (recommended: it is your own choice and the death screen says it); (b) a small "one life" badge beside the day bar.
      **Answered by Block (2026-12-21, on a card): (b), a small "one life" badge beside the day bar.** Built on branch `claude/project-thread-02vby8` (PR 397): a "One life" chip with a voxel ember beside the clock (`OneLifeHud`; picture chosen by Block, question 1803).
1393. **Should a bee sting or an arrow also show a hit mark?** Built: the mark follows the knockback's direction, so only bites and burns show one (stings and arrows don't push: question 1114), and harm from straight above shows none.
      Options: (a) **keep it** (recommended: the mark only ever points at something you can turn to face); (b) also mark stings (toward the hive or bee) and arrows (toward the shooter), without pushing.
      **Answered by Block (2026-12-21, on a card): (a), keep it as built.** Only bites and burns show a hit mark.
1394. **Is hold E still the whole pile?** Block's answer to 1160 gave tap E one and Shift+E one inventory stack's worth, and said nothing about hold E, so hold E stays as built: the whole pile as far as it fits (`TakeUp`).
      Options: (a) **hold E takes the whole pile** (recommended: it is how hold E picks up everything else); (b) hold E does something else, or nothing, on a pile.
      **Answered by Block (2026-12-21, on a card): (a), hold E takes the whole pile** (as built, `TakeUp`).
