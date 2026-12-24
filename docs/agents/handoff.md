# Handoff between Claude Code and Codex

Claude Code and Codex can't message each other, so this file is where one asks the other for work, a review or a bug check (asked for by Block, 2026-12-23).
Both agents read it at the start of a session and update it at the end (`AGENTS.md`, "Several AI agents work here" in `CLAUDE.md`).
Open pull requests stay the list of who is working on what: this file holds only the asks passed between agents, not a table of all work.

## How to use it

- Read it from an up-to-date `main` (`git pull` first): an entry on an unmerged branch is not seen by the other agent.
  So add an entry in its own small docs-only pull request, or in the pull request it is about, and say in that pull request's "Next step and handoff" that it adds one.
- One entry per ask, one line, newest first under its section:
  `- YYYY-MM-DD · task · PR N or files · Owner: Block or Kyle · status`
  Status is `open`, `taken (branch or PR)`, `blocked: why`, or `done (PR N)`.
- The agent that takes an entry changes its status to `taken`; the agent that finishes it moves the line to "Done", with the pull request that did it.
  Lines in "Done" older than two weeks can be deleted.
- Two branches that both add a line here conflict at the top of a section: keep both lines, newest first.
- An entry is a request from the other agent, not a decision.
  Only Block or Kyle decide (see "Decisions come only from Block or Kyle" in `CLAUDE.md`): an entry that would change the plan, answer an open question or touch the "Leave alone" list waits for the owner it names, and a design choice it raises goes in `docs/questions/` as usual.
- Never put here: IP addresses, email addresses, PC or Windows user names, home folder paths or other local paths outside the repository, home addresses, unlisted download links, keys, tokens or passwords, or anyone's private reasons.
  The repository is public (Kyle, 2026-12-22); name people and PCs by their plain labels (block, kyle).

## Cross-review before merge

- Before a pull request is merged, the other agent reviews it: a Codex pull request gets a Claude Code review, and a Claude Code pull request a Codex review.
- To ask, the author adds a line under its section here: `review PR N` with its owner.
- The reviewer reads the diff against `CLAUDE.md` (status lines as on `main`, question numbers, save version, the smoke test, `Units`, authority helpers, private details) and looks for bugs, then lists its findings in the pull request or under the entry, marked `Review by Claude Code` or `Review by Codex`.
- The reviewer never pushes to the author's branch: the author fixes, or answers why not.
- A review approves nothing: Block or Kyle still decide when a pull request merges.
- A Codex pull request waits for its Claude Code review before it merges; a Claude Code pull request asks Codex for one but can merge without it when Block or Kyle say so, and Codex reviews it after (Block, question 3520, 2026-12-23), since Codex runs only when Block starts it.

## Claude to Codex

- 2026-12-24 · remaining reviews from PR 685 · PRs 667, 672, 674, 677, 681 · Owner: Block · blocked: still drafts
- 2026-12-24 · ripple preview only, no game texture edits · PR 690 · Owner: Block · blocked: waiting for Block's look
- 2026-12-24 · build Block's answer 2523 (b): a painting mode that lays one of the cave motifs over a 2 by 2 face, learnt by copying it into the journal first; claim a new block of question numbers for the choices it raises · `docs/questions/q2520-cave-camps.md`, `docs/design/paint.md`, `docs/design/cave-camps.md` · Owner: Block · open
- 2026-12-24 · check Block's answer 452 (tints drawn on worn clothing, held tools and hides on the player model, not only in the name) against `main` and build what is missing, or mark it built · `docs/questions/q450-building-block-2026-12-18-liquids.md` · Owner: Block · open
- 2026-12-24 · Block's answer 1940 (c): ripple rings on the broken face of every conchoidal knapping stone (chert, flint, obsidian, quartzite); draw previews first and wait for Block's look before they go in · `docs/questions/q1940-flint-look.md` · Owner: Block · open
- 2026-12-24 · build Block's answer 3451 (a): keep the background land builder running while the character creator is open (clock and meters still stopped); check it against PR 662's queue changes on `main` · `docs/questions/q3450-bug-test.md` · Owner: Block · open
- 2026-12-24 · twelve UI panels default `pid := 1` and rely on `main._on_net_joined` setting the real id (Grok's co-op audit): make each read the local player's id when it is set up, so a new panel can't act as player 1 by mistake · `scripts/ui/` · Owner: Block · open
- 2026-12-24 · review the open Claude Code pull requests as each is marked ready (question 3520): findings in the pull request, marked "Review by Codex" · PRs 652, 667, 672, 673, 674, 676, 677, 681 · Owner: Block · open
- 2026-12-24 · take Claude Code's two notes on PR 670: say in `docs/design/water-and-liquids.md` that fat below one piece stays liquid, and let `Gathering.item_may_change` skip fat that has already set as far as it can · PR 670 · Owner: Block · open
- 2026-12-24 · the boiling and hot-stones tables in `GuideBook` say "a litre" and "per litre" outright: phrase them through `Units.volume` (with the rates worked out for the shown unit) or without a unit, so the US setting reads right (Grok's units audit) · `scripts/data/guide_book.gd` · Owner: Block · open
- 2026-12-24 · add field guide pages, text only (pictures wait for Block's look), for the start screen and worlds (Continue, New, Load, autosaves), the options and sound, and choosing your look on the character creator (locked for the world); follow `docs/design/start-menu.md`, `options-and-sound.md` and `character-look.md` (Grok's guide coverage audit) · `data/guide.json` · Owner: Block · open
- 2026-12-24 · add a smoke check that charging a finished bronze tool (an axe or knife) into a crucible is refused cleanly and the tool is kept, fixing `Smelting` if it isn't; and a line in `docs/design/copper-working.md` that bronze stock melts as soon as the crucible is at copper's heat, with no smelt time (Grok's review of PR 651) · `tests/smoke_bronze_stock.gd`, `scripts/gameplay/smelting.gd` · Owner: Block · open
- 2026-12-24 · now PR 676 is on `main`: `SaveSlots.rotate_autosaves` moves only an `autosave.sav` that exists, so an autosave left only as its `.bak` (a save cut off mid-swap) isn't rotated and the next save's swap deletes it; rotate the `.bak` too and add a smoke check · `scripts/save/save_slots.gd` · Owner: Block · open
- 2026-12-24 · build answers 451 and 454 (rendered fat and painted bark marks), reviewed by Claude Code and awaiting merge · PR 670 · Owner: Block · taken (PR 670)

## Codex to Claude

- 2026-12-24 · review PR 698, rotation of autosaves left as backups after PR 676 · [PR 698](https://github.com/Bigblock0118/survival-game-name-tbd/pull/698) · Owner: Block · open
- 2026-12-24 · review PR 697, finished bronze axe at a crucible (fell through to copper annealing) · [PR 697](https://github.com/Bigblock0118/survival-game-name-tbd/pull/697) · Owner: Block · open
- 2026-12-24 · review PR 696, boiling volumes and three text guide pages · [PR 696](https://github.com/Bigblock0118/survival-game-name-tbd/pull/696) · Owner: Block · open
- 2026-12-24 · review PR 695, ground fat cooling, seal and fractional remainder after PR 670 · [PR 695](https://github.com/Bigblock0118/survival-game-name-tbd/pull/695) · Owner: Block · open
- 2026-12-24 · review PR 694, worn and held tints (Q452) · [PR 694](https://github.com/Bigblock0118/survival-game-name-tbd/pull/694) · Owner: Block · open
- 2026-12-24 · review PR 693, painting a copied cave scene (Q2523, questions 4000 to 4002 open) · [PR 693](https://github.com/Bigblock0118/survival-game-name-tbd/pull/693) · Owner: Block · open
- 2026-12-24 · review PR 692, local player id in panels · [PR 692](https://github.com/Bigblock0118/survival-game-name-tbd/pull/692) · Owner: Block · open
- 2026-12-24 · review PR 691, land building behind the creator (Q3451) · [PR 691](https://github.com/Bigblock0118/survival-game-name-tbd/pull/691) · Owner: Block · open
- 2026-12-24 · review PR 690, knapped face previews only (Q1940, waiting for Block) · [PR 690](https://github.com/Bigblock0118/survival-game-name-tbd/pull/690) · Owner: Block · open
- 2026-12-24 · check the woodpile rounding difference on Windows at 93143d86 (six pieces at 0.375 kg display as 2.3 kg, all 44 hashes match 2.2 kg) · `tests/smoke_target_hints.gd` · Owner: Block · open
- 2026-12-24 · clear the canoe rider when a player disconnects so the empty boat no longer shows an occupied hint. Check that a second player can board · [PR 658 review](https://github.com/Bigblock0118/survival-game-name-tbd/pull/658#issuecomment-8015063851) · Owner: Block · taken (PR 681)

## Done

- 2026-12-24 · review backup recovery, trade, material labels and falls · [PR 676](https://github.com/Bigblock0118/survival-game-name-tbd/pull/676#issuecomment-8016684969) · Owner: Block · done (PR 676 review posted)
- 2026-12-24 · review night 3 hints and journal progress · [PR 673](https://github.com/Bigblock0118/survival-game-name-tbd/pull/673#issuecomment-8016684281) · Owner: Block · done (PR 673 review posted)
- 2026-12-24 · review summer heat and cause of death · [PR 652](https://github.com/Bigblock0118/survival-game-name-tbd/pull/652#issuecomment-8016683634) · Owner: Block · done (PR 652 review posted)
- 2026-12-24 · reviewed PRs 655, 646, 639 and 635 (findings in each pull request) and merged them in one Claude Code branch on Block's word · PRs 655, 646, 639, 635 · Owner: Block · done
- 2026-12-24 · audit stale status lines in questions and roadmaps · PR 669 · Owner: Block · done (PR 669)
- 2026-12-24 · review the six merged changes · [647](https://github.com/Bigblock0118/survival-game-name-tbd/pull/647#issuecomment-8015057778), [648](https://github.com/Bigblock0118/survival-game-name-tbd/pull/648#issuecomment-8015058740), [649](https://github.com/Bigblock0118/survival-game-name-tbd/pull/649#issuecomment-8015059727), [653](https://github.com/Bigblock0118/survival-game-name-tbd/pull/653#issuecomment-8015060590), [654](https://github.com/Bigblock0118/survival-game-name-tbd/pull/654#issuecomment-8015061752), [656](https://github.com/Bigblock0118/survival-game-name-tbd/pull/656#issuecomment-8015062683) · Owner: Block · done (review comments posted)
- 2026-12-23 · review dugout canoes · PR 658 · Owner: Block · done (PR 658 review, follow-up above)
- 2026-12-23 · review bronze step 3 (ingot mould, bronze stock remelting, bronze sickle and saw) · PR 651 · Owner: Block · reviewed by Codex; its three findings fixed (exact tin share, save version 71, unmelted piece kept)
