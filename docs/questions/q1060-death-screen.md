# Questions 1060 to 1069: the death screen

Raised while building the death screen (asked for by Kyle, 2026-12-20; branch `claude/project-thread-6lu1cu`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1060. **Should the world wait while the death screen is up?** First draft: playing alone, the world pauses until you press Get up (like the Esc menu); online it never pauses, as with the Esc menu.
     Options: (a) keep it (recommended: nothing happens to your dropped things while you read); (b) the world keeps running behind the screen alone too.
     **Answered by Block (2026-12-21): (a), keep it: playing alone the world pauses on the death screen until Get up; online it never pauses.**
1061. **What should be behind the dark?** First draft: the world as seen from where you wake, under a dark red shade.
     Options: (a) keep it (recommended for now); (b) a slow camera looking down at where you fell, then a cut to where you wake; (c) a plain black screen.
     **Answered by Block (2026-12-21): (a), keep it: the world seen from where you wake, under a dark red shade.**
1062. **Should there be a hardcore choice where death ends the world?** Not built: death always respawns you.
     Options: (a) no, respawn only (recommended until the playtest says otherwise); (b) a "one life" option when making a new world, where death ends that world's save.
     **Answered by Block (2026-12-21): (b), add a one-life option when making a new world: death ends that world's save. NEEDS CODE (new-world option, save flag, death screen wording).**
     **Built (2026-12-21, `OneLife`; questions 1390 to 1392 cover what the answer left open).**
