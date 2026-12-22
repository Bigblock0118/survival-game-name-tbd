# Questions 1950 to 1959

Raised by building and measuring question 1910's far shadow cut (`docs/report/2026-12-22-far-shadows.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1950. **The far shadow cut saves almost nothing once nearby shadows stay right: what next for the shadow pass?** Built as Block chose in question 1910 (a), cutting everything past the shadow distance plus 32 m took 6 to 35 % of the shadow pass's draws on lavapipe but only 0.5 to 13 % of its triangles, and on High a 7 a.m. sun lost a far hill's shadow on ground about 30 m away.
      Keeping things toward the sun casting while their shadow can reach put that shadow back, and then the cut saved 0 to 6 % of the shadow draws and under 1 % of the triangles, and added up to 28 camera draws; Godot already leaves out casters that can't shadow the area its shadow map covers.
      The branch `claude/project-thread-7tsbfp-shadows` holds it, not merged.
      Options: (a) **leave the cut unmerged and wait for the M8's F10 run on today's `main`** (recommended: its new "Shadow cost" and sun height lines say how much of the M8's shadow time is left to win, at what hour, before anything changes how shadows look); (b) one shadow split instead of two on Medium (question 1910 b), so the shadow map is drawn once a frame instead of twice, with blurrier shadows far off; (c) Medium turns shadows off on integrated graphics (question 1910 c); (d) merge the cut anyway for its few percent of draws at a high sun.
      **Answered by Block (2026-12-22, on a card): (a) wait for the M8's F10 run first.** The cut stays unmerged on its branch; the next shadow change is chosen from the M8's F10 run on `main` (its "Shadow cost" and sun height lines).
