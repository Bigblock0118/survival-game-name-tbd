# Claude Code and Codex: roadmap accuracy check (2026-12-22)

Block said Codex is now also updating the roadmap, and asked that Claude and Codex both report accurately what is being done.
This checks `ROADMAP.md` and `docs/roadmap/` against `main` (`1860e78e`) and the open pull requests, and adds shared rules for every agent.

## What Codex has done, as far as the repository shows

- Codex isn't named in any commit, branch or pull request.
- Claude Code's commits are authored as `Claude` and its pull requests start with a "Requested by" line and end with "Generated with Claude Code"; one open pull request has none of these, its commits authored as Block: pull request 490, "Document balanced feature expansion direction and priorities" (branch `claude/feature-expansion-direction`, draft, opened 2026-12-22 20:59 UTC under Block's login, three commits two seconds apart).
  It is taken here to be Codex's; nothing else in the last six days looks like Codex's work.
- Its branch name starts with `claude/`, so it reads as a Claude thread's work; the new rules give Codex `codex/`.

## Pull request 490 against the plan

Pull request 490 adds `docs/roadmap/feature-expansion.md` (Block's direction: a balance of survival, crafting, building and exploration, light simulation, no XP levels; then a tiered backlog of proposals), a line in the `ROADMAP.md` index and a section in `CLAUDE.md`.
Most of what it says about the existing plan matches `main` (irrigation with Iron, soaking vessels under later ages, the dugout canoe, full co-op last).
Where it doesn't:

- **Falls and sprains.** It lists them as a small, opportunistic immersion idea, "not standalone priorities"; Block put falls and sprains first of the Stone Age suggestions (question 330, `docs/questions/q330-vintage-story-and-terrafirmacraft-comparison.md`).
- **Footprints and tracks** "extending existing tracking work": no footprint or tracking work is on `main` or in an open pull request; pull request 489 lists snow footprints as decided but without a branch.
- **Dairy and cheese** are "planned work to continue"; a first draft is on `main` (pull request 446, `docs/design/dairy.md`).
- **It overlaps pull request 489** (Claude, "Check Vintage Story feature ideas against the plan"), which checked the same comparison and opened questions 2210 to 2218 for game and fish thinning where hunted (2210), crop rotation and weeds (2211) and old work sites that teach (2212); pull request 490 lists the same ideas as proposals without those question numbers.
  Whichever merges second should point its lines at the other's questions instead of keeping two lists.
- **Form.** The `CLAUDE.md` section puts several sentences on one line (the docs rules ask for one per line, so parallel branches merge), and the proposals have no open questions in `docs/questions/`, although the file says their mechanics and placement stay open.

These are flagged here, not changed: the rules ask agents not to edit another agent's open work.

## Stale lines on `main`, fixed in this branch

Every one of these is Claude Code's own writing: a line written while its pull request was a draft, never changed when it merged.

- `ROADMAP.md` status table: Mills and Mechanical power said "First draft on a branch"; both are on `main` (pull requests 366, 369, 395, 421, 444, 462).
- `docs/roadmap/mills.md` still said the work stays on a branch until Block's playtest.
- `docs/roadmap/mechanical-power.md` called the saw mill, mill bellows, trip hammer, copper clutches and pulleys, bar and sheet, and nails, wire and hinges "partly built" on a branch, some "local" or waiting for previews Block had approved.
- One-pot stews (447), wild berries (365), mushrooms (452), the flint sickle (450), footsteps (340, 359), salt (449) and the map look (328) were each still called a draft pull request or "ready for review".
- `docs/roadmap/m6-stone-age-playtest.md` still called falls and injuries "suggested, not decided", although Block answered question 330.

Lines that name a merged branch as where a first draft was built were left alone: they are history, not status.

## Rules added

- `CLAUDE.md`, Workflow, "Several AI agents work here": mark your work (`claude/` or `codex/` branches, an `Agent:` line in the pull request body), open pull requests are the list of who is working on what, don't edit another agent's work in flight, write status as it is on `main` and change your own lines before your pull request is marked ready, decisions only from Block or Kyle, unique question numbers, fix stale lines you come across.
- `AGENTS.md` (read by Codex): sends Codex to `CLAUDE.md` and repeats those rules in short.
- `CONVENTIONS.md` (the local model's short rules): the same in four lines.
- `.githooks/pre-commit`: `AGENTS.md` added to the allowed top-level files.

No shared "who is working on what" table was added: one file every branch edits would conflict the way `ROADMAP.md` did before the 2026-12-18 split, so the open pull requests are that list.
