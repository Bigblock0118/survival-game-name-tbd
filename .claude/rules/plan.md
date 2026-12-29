---
paths:
  - "ROADMAP.md"
  - "STATUS.md"
  - "REPORT.md"
  - "docs/roadmap/**"
  - "docs/questions/**"
  - "docs/design/**"
---

# Plan files, questions and status

These rules were moved here word for word from `CLAUDE.md` (Block, 2026-12-28), except that per-change report files are no longer written.
They bind every agent like `CLAUDE.md`; read this before changing the plan, a question, a design file or `STATUS.md` another way.

## Docs layout (changed 2026-12-18, asked for by Block): read this first

The plan, the design notes and the open questions used to live in three very long files, and nearly every pull request edited the same lines in them, so merging one PR made the others conflict.
They are now split into small files, one per part of the game:

- `ROADMAP.md` is a short index: the vision, the status table and links. The plan for each milestone or system is in `docs/roadmap/<part>.md`.
- Open questions are GitHub issues labelled `decision:needed` (Block, 2026-12-28); answered ones and tuning numbers are in `docs/questions/q<NNN>-<topic>.md` (see "Open questions" in `ROADMAP.md`).
- Each system's design is in `docs/design/<system>.md`, indexed one line per system in `docs/design/README.md` (the "Current design" list, moved there on 2026-12-27 at Block's request); the list of authority helpers is in `docs/design/authority-helpers.md`.
- No per-change report files are written (Block, 2026-12-28): the pull request description and git history are the build log. `docs/report/` keeps the old ones.
- `docs/MOVED.md` maps every old heading to its new file, and says how to bring a branch started before the split up to date.

Wherever this file says to record something in `ROADMAP.md`, that means the plan file in `docs/roadmap/` (or `docs/questions/`) for that part of the game; update the index in `ROADMAP.md` only when a milestone's stage changes or a new file is added.
Wherever it says "Current design", that means the system's file in `docs/design/` and its line in `docs/design/README.md`.
Updating those files is what keeps `ROADMAP.md` and `CLAUDE.md` current.

How to edit these files so parallel branches merge cleanly:

- Put a change in the file for the part of the game it belongs to. Make a new file for a new system rather than growing an unrelated one.
- Write one sentence per line. Markdown joins the lines into one paragraph, and git can then merge two branches that change different sentences.
- Add new lines to a list in their sorted or plan-order place, not at the end.
- Why each save version was bumped is in `docs/design/save-versions.md` (up to 85), then in report files and pull request descriptions.

## Deciding what to do next: follow ROADMAP.md

`ROADMAP.md` is the agreed plan for this game.
Base every decision about what to build, and how a feature should work, on it.
Don't work from a general idea of what a survival game needs.

- **Choose work from the roadmap.** Take the next milestone in its status table, or an item the person you're working with names.
  `STATUS.md` lists the top priorities for the next playtest on one short page.
  Anything the roadmap doesn't list is new scope: propose it before building it.
  - Some planned systems carry detailed expectations from Block (2026-12-16): maps, freeform building and room evaluation (M5), seasons and latitude climates (world generation phase 2), food cleanliness, soil traits, husbandry and equipment depth.
    Build to those sections, and ask about their open questions (49–57) before choosing.
    Concept art for planned items is in `docs/concepts/` (ignored by Godot through its `.gdignore`).
- **Every game mechanic is an early draft.** Everything built so far (M0 to M3.2 and M4's fire, described in `docs/design/`) may be updated as the game progresses.
  Improve it when the work calls for it, and propose a large rework before starting it.
  When you change a mechanic, say what changed and why in the pull request, and update its `docs/design/` file and `ROADMAP.md` in the same branch.
- **Leave alone only what would break the game or is certain to cause conflicts.** Those things are listed under "Leave alone" below.
  Change one only with approval from Block or Kyle (either one is enough; decided by Block with Kyle's agreement, 2026-12-18).
- **Open questions stay open until someone answers them.** Don't pick an answer for a question listed under "Open questions" in the roadmap.
  Ask the person you're working with, and offer options with a recommendation.
  A choice that the roadmap doesn't cover is handled the same way: ask, don't guess.
  - **A question that only asks about a number is recorded "as built until a playtest" instead of being sent on a card (decided by Block, 2026-12-24).** About a third of the answers so far were "keep it as built", and each one cost a card.
    A tuning number is a value where the mechanic is already decided and only how much is open: a time, an amount, a chance, a distance, a multiplier, in `data/*.json` or a constant.
    Write the question in the branch's question file as usual, with the value built and why, and end it with the line `**As built until a playtest (Block's rule, 2026-12-24).**`: it counts as answered for building, and nobody is asked about it on a card.
    `python3 .github/scripts/tuning_questions.py` lists every such question for the playtest's check sheet; after a playtest Block or Kyle keep or change each one, and its line becomes `**Answered by ...**` like any other.
    This covers numbers only: whether a mechanic exists, how it works, what the player sees, anything under "Leave alone" and anything that changes a decision the other developer recorded are still asked.
    Block or Kyle can have any number put to them, and either can change one at any time; a number that Block or Kyle gave is their decision, not a tuning number to re-open.
- **Change the plan only in the open.** Record an answered question, a new decision, a new feature, or a milestone added, moved or split in `ROADMAP.md` in the same pull request.
  That way both developers see it and review it.
  Update the roadmap's status table when a milestone ends.
- **Record every plan and direction you're given in `ROADMAP.md`.** When anyone working on the game (either developer, or anyone else contributing) gives you a decision, a plan for a feature, a change of priority or a rule for how something should work, add it to `ROADMAP.md` on the branch you're working on, in the same pull request as any code that follows from it.
  That way every contributor, and every Claude session, works from the same direction.
  - Put it where it belongs (its milestone or section), mark it decided, and close the open question it answers.
  - Say who it came from, so others know whom to ask about it.
    In the roadmap the two developers are **Block** and **Kyle**: for example "(decided by Block)" or "(asked for by Kyle)".
  - A pull request description, commit message, chat or `REPORT.md` is not enough on its own: `REPORT.md` says what was built, `ROADMAP.md` says what is intended.
  - Rules for how to work on the project, rather than what the game should be, go in this file instead.
  - Your own suggestions are not direction: list them as open questions until someone agrees to them.
- **Both developers (Block and Kyle) have equal authority.** Each of them can decide how a feature works and how it is implemented, and their decisions count the same.
  Treat direction from either one alike, whichever of them you're working with.
  - Changing or reversing a decision the other developer made (as recorded in `ROADMAP.md`) needs both to agree.
    Until they do, record it as an open question with both views, and keep building to the recorded decision.
  - Changes to anything under "Leave alone" need approval from either developer (see below).
- **If the code and the plan disagree,** `ROADMAP.md` and this file say what is intended.
  When the code or `REPORT.md` doesn't match them, point out the mismatch instead of silently picking one.

## Status and records

- **Write status as it is on `main`.** "Built", "first draft on main" or "done" only for what has merged to `main`; work on a branch is "partly built" or "first draft on branch `X` (pull request N)" with its next step.
  Before a pull request is marked ready, change its own lines to how they read once it merges ("first draft on main (pull request N)"), and the status table row if the milestone's stage changes, so nothing is left saying "draft pull request" after the merge.
- **A new question that needs an answer is an issue (Block, 2026-12-28):** labelled `decision:needed`, one per group, referred to as `#N`; only a comment Block or Kyle typed answers it (from their account, with no agent's footer or `Agent:` line).
- **A tuning number recorded as built keeps a question number from the pull request's number (Block, 2026-12-24):** number it from that number times 100 (pull request 812: 81201 to 81299, in `docs/questions/q81200-<topic>.md`).
  CI fails a new question file numbered from another pull request's hundred.
- **Check the roadmap against `main` when you touch it.** When a line you read is out of date (a merged branch still called a draft, a decision still called a suggestion), fix it in your branch and say so in the pull request.
- **Keep `STATUS.md` current (suggested by an outside review Block shared, 2026-12-23).** It lists the top three to five priorities for the next playtest, each with its owner (the developer who asked for it), who is driving it, its state and its next step, linking into `docs/roadmap/`.
  Only Block or Kyle choose, reorder, add or drop a priority; record their choice there with who made it.
  A pull request that finishes a priority, starts one, changes who drives it or merges its pull request updates that priority's lines in the same branch.
  Per-branch progress stays in the pull request and the roadmap file: `STATUS.md` is not a table of all work, which would conflict the way `ROADMAP.md` did before the split.
- **Keep `ROADMAP.md` and `CLAUDE.md` current in every pull request (asked for by Block)**, so Kyle (or any session) can pick up where work stopped, including half-finished systems.
  Since 2026-12-18 that means the small files they link to (see "Docs layout" above):
  - The part's file in `docs/roadmap/` gets what's built, what's partly built (with its branch and next step) and what's waiting on what.
    The status table in `ROADMAP.md` changes only when a milestone's stage changes.
  - The system's file in `docs/design/` gets its current design; `CLAUDE.md` or a rules file gets any workflow change, and `docs/design/README.md` gets a line for a new system.
  - No per-change report file (Block, 2026-12-28): say what was built and why in the pull request description.
- **Work in milestones.** At the end of each one:
  - update `REPORT.md` (from the pull requests merged since the last one, `python3 tools/playtest/change_notes.py`) and the status in `ROADMAP.md`;
  - stop for review.
  - If the user asks for a zip, build it in `dist/`, which is git-ignored (exclude `.godot/` and `dist/`).
