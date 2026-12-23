# Questions 2440 to 2449: the Update button pulling a developer's clone

Raised while making the Update button pull a git clone (Block, 2026-12-23: "an update button for our use to pull the most recent build from git", "developer use only"; `docs/design/updates.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2440. **What should the button do in a clone that is on a branch other than `main`?**
      Built as (a): it never moves the clone, and the page says main has moved and to switch to main or merge it.
      Options: (a) **leave the branch alone, as built** (recommended: a developer's own work in progress is never switched or merged by a button); (b) offer "Switch to main and pull" when the clone has no uncommitted changes; (c) merge main into the current branch.
      **Answered by Block (2026-12-23, on a card): (a), leave the branch alone, as built.**
2441. **Should a clone look for an update by itself when the start screen opens?**
      Built as yes: question 2151 has the start screen check by itself for a copy that can install updates, and a clone on main now can, so it checks once when the start screen opens (one request to GitHub, never in a headless run).
      Options: (a) **yes, as built** (recommended: the button reads "a new version is out" after each merge); (b) a clone checks only when Update is pressed, as before.
      **Answered by Block (2026-12-23, on a card, together with question 2151): (a), yes, as built.**
