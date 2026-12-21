# Questions 1800 to 1809: one life in co-op, watching and looking around

Raised while building Block's 2026-12-21 answers to questions 1390 (b), 1700 (a), 1391 (c) and 1392 (b); branch `claude/project-thread-02vby8`, design in `docs/design/survival.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1800. **When does a one-life co-op world end?** Built: when every player who has played in it is out, those here and those away (`authority.away`), so a friend who is offline and alive keeps it going and can play on when they come back; alone it is the first death, as before.
      Options: (a) **every player, here or away** (recommended: "the others play on" includes a friend who is offline); (b) every player here when the last death comes, so the world ends even if someone away is still alive (they could never come back).
      **Answered by Block (2026-12-21, on a card): (a), every player, here or away, as built.**
1801. **How does looking round an ended world work?** Built: Look around opens the world's last save (made as it ended, with the end in it) and flies freely from above where the last player fell (WASD, Space up, Ctrl down, Shift faster), through walls; nobody in it is in play, so the land stands still (nothing grows, animals aren't made); it is never saved, played or hosted.
      Options: (a) **free flying over a still world** (recommended: you see it as it ended, and nothing in it changes behind your back); (b) the same, but the world goes on (time passes, animals move), still never saved; (c) walking on the ground as a ghost instead of flying.
      **Answered by Block (2026-12-21, on a card): (a), free flying over a still world, as built.**
1802. **What can a host who is out do?** Built: the host watches the others like anyone out, and the world goes on while they stay; if the host leaves, the world closes for the others too (the death screen warns them), and when the host opens it again they come in watching (flying while nobody else is there) and can host it so the others play on.
      Options: (a) **as built** (recommended: a listen server needs the host's game running, and this lets the others finish); (b) a host who is out can't host that world again, so it ends for everyone when the host leaves; (c) hand the world to another player (not possible with a listen server today).
      **Answered by Block (2026-12-21, on a card): (a), as built: an out host watches and can keep hosting so the others play on.**
1803. **Which picture does the one-life badge use?** Built with (a); previews in `/mnt/project-files/previews/one-life/`, drawn by `tools/ui/one_life_badge.py`.
      Options: (a) **a glowing voxel ember** (recommended: reads at its small size, fits the game's name, and isn't the Health meter's heart); (b) the ember lying on a flat stone; (c) a voxel heart.
      **Answered by Block (2026-12-21, in the thread): (a), the ember.** Built that way (`assets/ui/icons/one_life.png`).
