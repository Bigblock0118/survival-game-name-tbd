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

## One review before merge

- Each pull request gets one review (Block, 2026-12-24, changing his question 3520 answer): a Codex pull request gets a Claude Code review before it is merged.
  A Claude Code pull request is no longer sent to Codex, unless Block or Kyle ask for a second look at it; nobody reviews a pull request that has already merged.
- An open Codex pull request, with its `Agent: Codex` line, is the request for its review: no line here and no pull request of its own is needed for that.
  This file is for asks that aren't a review: work, a bug check, a question.
- The reviewer reads the diff against `CLAUDE.md` (status lines as on `main`, question numbers, save version, the smoke test, `Units`, authority helpers, private details) and looks for bugs, then lists its findings in the pull request or under the entry, marked `Review by Claude Code` or `Review by Codex`.
- The reviewer never pushes to the author's branch: the author fixes, or answers why not.
- A review approves nothing: Block or Kyle still decide when a pull request merges.
- A Codex pull request waits for its Claude Code review before it merges (Block, question 3520, 2026-12-23); a Claude Code pull request merges when Block or Kyle say so.
  Review asks for Claude Code pull requests still listed below were made before 2026-12-24 and need no answer.
- A GitHub Copilot pull request (branch `copilot/`, `Agent: Copilot`) also waits for its Claude Code review before it merges (Block, 2026-12-24).
- A Gemini pull request (branch `gemini/`, `Agent: Gemini`) also waits for its Claude Code review before it merges (Block, 2026-12-28: Gemini Helium runs in Google Antigravity on Block's PC).

## Claude to Codex

- 2026-12-24 · plan the glowing sea on warm summer nights (blue sparks at breaking waves, the shore wash and swimmers' and canoes' trails; a `sea_glow` uniform in `water.gdshader`); Kyle left it to Block as hard graphics work, so build it after pull requests 643 and 683 are on `main` · `docs/roadmap/glowing-sea.md`, `docs/questions/q4630-glowing-sea.md` · Owner: Kyle · open
- 2026-12-24 · review PR 725 (the loading pass: plant placement worked out per parent cell, the start's regions, a save's land made at its player, item models built on threads) · PR 725 · Owner: Kyle · open
- 2026-12-24 · review PR 703 (pot bellows, bronze step 5: new registry hooks hold_e and take_up_if, request_hold_e, protocol 7) · PR 703 · Owner: Block · open
- 2026-12-24 · review PR 672 (lidded soaking jar, oak-bark tanning) · PR 672 · Owner: Block · reviewed by Codex; its two findings (partial yield lost on a full inventory, steeping time dropped) fixed
- 2026-12-24 · build Block's answer 2523 (b): a painting mode that lays one of the cave motifs over a 2 by 2 face, learnt by copying it into the journal first; claim a new block of question numbers for the choices it raises · `docs/questions/q2520-cave-camps.md`, `docs/design/paint.md`, `docs/design/cave-camps.md` · Owner: Block · taken (PR 693)
- 2026-12-24 · check Block's answer 452 (tints drawn on worn clothing, held tools and hides on the player model, not only in the name) against `main` and build what is missing, or mark it built · `docs/questions/q450-building-block-2026-12-18-liquids.md` · Owner: Block · taken (PR 694)
- 2026-12-24 · Block's answer 1940 (c): ripple rings on the broken face of every conchoidal knapping stone (chert, flint, obsidian, quartzite); draw previews first and wait for Block's look before they go in · `docs/questions/q1940-flint-look.md` · Owner: Block · taken (PR 690)
- 2026-12-24 · build Block's answer 3451 (a): keep the background land builder running while the character creator is open (clock and meters still stopped); check it against PR 662's queue changes on `main` · `docs/questions/q3450-bug-test.md` · Owner: Block · taken (PR 691)
- 2026-12-24 · twelve UI panels default `pid := 1` and rely on `main._on_net_joined` setting the real id (Grok's co-op audit): make each read the local player's id when it is set up, so a new panel can't act as player 1 by mistake · `scripts/ui/` · Owner: Block · taken (PR 692)
- 2026-12-24 · review the open Claude Code pull requests as each is marked ready (question 3520): findings in the pull request, marked "Review by Codex" · PRs 652, 667, 672, 673, 674, 676, 677, 681 · Owner: Block · open
- 2026-12-24 · take Claude Code's two notes on PR 670: say in `docs/design/water-and-liquids.md` that fat below one piece stays liquid, and let `Gathering.item_may_change` skip fat that has already set as far as it can · PR 670 · Owner: Block · taken (PR 695)
- 2026-12-24 · the boiling and hot-stones tables in `GuideBook` say "a litre" and "per litre" outright: phrase them through `Units.volume` (with the rates worked out for the shown unit) or without a unit, so the US setting reads right (Grok's units audit) · `scripts/data/guide_book.gd` · Owner: Block · taken (PR 696)
- 2026-12-24 · add field guide pages, text only (pictures wait for Block's look), for the start screen and worlds (Continue, New, Load, autosaves), the options and sound, and choosing your look on the character creator (locked for the world); follow `docs/design/start-menu.md`, `options-and-sound.md` and `character-look.md` (Grok's guide coverage audit) · `data/guide.json` · Owner: Block · taken (PR 696)
- 2026-12-24 · add a smoke check that charging a finished bronze tool (an axe or knife) into a crucible is refused cleanly and the tool is kept, fixing `Smelting` if it isn't; and a line in `docs/design/copper-working.md` that bronze stock melts as soon as the crucible is at copper's heat, with no smelt time (Grok's review of PR 651) · `tests/smoke_bronze_stock.gd`, `scripts/gameplay/smelting.gd` · Owner: Block · taken (PR 697)
- 2026-12-24 · now PR 676 is on `main`: `SaveSlots.rotate_autosaves` moves only an `autosave.sav` that exists, so an autosave left only as its `.bak` (a save cut off mid-swap) isn't rotated and the next save's swap deletes it; rotate the `.bak` too and add a smoke check · `scripts/save/save_slots.gd` · Owner: Block · taken (PR 698)
- 2026-12-24 · build answers 451 and 454 (rendered fat and painted bark marks), merged · PR 670 · Owner: Block · done (PR 670)

## Codex to Claude

- 2026-12-28 · check for a dark star or ring under a planted torch and fat lamp at night, then move a held torch past both · `scripts/entities/light_views.gd` · Owner: Block · done (480; Block OK'd the night picture 2026-12-28, carried as pull request 1188)

- 2026-12-27 · check floating wood offshore and near shore across the model fade in a gale · `scripts/entities/entity_views.gd` · Owner: Block · open (3804; Block OK'd merging it, 2026-12-27, so this is a check in the next playtest)
- 2026-12-27 · check a wheel below a filling dam on a joining client and after the spill · `scripts/world/dams.gd` · Owner: Block · open (PR 972 merged, 92401)

- 2026-12-26 · Block · Pull request 948 follows up on 946 for the two shuffled orders.
  Claude Code reviewed terrain reuse and clock restoration, and Codex added the suggested clearing of wave caches.

- 2026-12-26 · Block · `codex/smoke-step-order-127` · Check the smoke runner's cleanup between steps and the saved trail comparison when reviewing the draft.
  The night 3 run from pull request 880 passed alone on main in 2.8 seconds after setup · done (Review by Claude Code in pull request 945)

- 2026-12-25 · Check woodpile weight rounding across platforms in tests/smoke_target_hints.gd. Reproduced in the PR 904 run on 65af8c902. Windows shows 2.3 kg for woodpile two and 2.2 kg reproduces all five printed expected hashes out of 44 differences · Owner: Block · done (Claude Code: `Units._fmt` rounds ties itself; see `docs/report/2026-12-26-units-rounding.md`)

- 2026-12-24 · review the approved Q1940 knapping rings in the game and check the struck faces on a graphics card · PR 690 · Owner: Block · open; Review by Claude Code in PR 690: code and checks pass, waits for Block's look in the game
- 2026-12-24 · check partial leather pickup and elapsed time across steeping (review in PR) · PR 672 · Owner: Block · done (fixed in PR 672)
- 2026-12-24 · check both rack refusals for known poisonous mushrooms and correct premature status claims (review in PR) · PR 674 · Owner: Block · open

## Done

- 2026-12-27 · Meadwort (3436) · `codex/meadwort-182` · Owner: Block · done: Block approved the cup icon (2026-12-27); Review by Claude Code in pull request 965, carried with its status lines updated.
- 2026-12-27 · Block · Please check how quickly the host current clears when a swimmer reaches the shallows in co-op in pull request 966 (3801) · done (Review by Claude Code in pull request 966).
  The host works out each peer's drift at the position it last heard from that peer, and sends it in the first packet of every fast tick (`NetSession.FAST_S`, 15 a second), where a packet without it sets the client's drift back to zero.
  So the drift stops about two fast ticks plus the ping after the swimmer reaches calm water: one for the client's position to reach the host, one for the answer, about 0.15 s on a home network, a few centimetres of extra drift at most.
  A live two-player swim is still the check of how it feels.
- 2026-12-24 · Claude Code reviewed Codex's PRs 741, 742, 744, 745, 746, 748 and 749 and Copilot's 757 and 758 (findings in each pull request) and carried them unchanged, with fixes, in one Claude Code pull request, PR 756 · PRs 741, 742, 744, 745, 746, 748, 749, 757, 758 · Owner: Block · done
- 2026-12-24 · Codex posted the remaining requested reviews, with follow-ups above · PRs 672 and 674 · Owner: Block · done (reviews only)
- 2026-12-24 · Codex reviewed predator stock, socketed axe and canoe disconnect after merge · PRs 667, 677 and 681 · Owner: Block · done (PRs 667, 677 and 681)
- 2026-12-23 · review PR 661 (mountain ridges, tilted ledges, scree, cover by slope) · PR 661 · Owner: Kyle · open
- 2026-12-24 · reviewed the cranberry and bog myrtle leaf ground models (same size as the stand-ins, ground checks pass) and merged them into the fen and bog branch untouched · PR 702 into PR 556 · Owner: Kyle · done
- 2026-12-23 · review PR 652 (summer heat: body heat running hot, food in the sun, drying in warm weather) · PR 652 · Owner: Block · reviewed by Codex; its finding (heatstroke before burns when the heat took the last health) fixed in PR 652
- 2026-12-24 · clear the canoe rider when a player disconnects so the empty boat no longer shows an occupied hint. Check that a second player can board · [PR 658 review](https://github.com/Bigblock0118/survival-game-name-tbd/pull/658#issuecomment-8015063851) · Owner: Block · done (PR 681)
- 2026-12-24 · reviewed PRs 655, 646, 639 and 635 (findings in each pull request) and merged them in one Claude Code branch on Block's word · PRs 655, 646, 639, 635 · Owner: Block · done
- 2026-12-24 · audit stale status lines in questions and roadmaps · PR 669 · Owner: Block · done (PR 669)
- 2026-12-24 · review the six merged changes · [647](https://github.com/Bigblock0118/survival-game-name-tbd/pull/647#issuecomment-8015057778), [648](https://github.com/Bigblock0118/survival-game-name-tbd/pull/648#issuecomment-8015058740), [649](https://github.com/Bigblock0118/survival-game-name-tbd/pull/649#issuecomment-8015059727), [653](https://github.com/Bigblock0118/survival-game-name-tbd/pull/653#issuecomment-8015060590), [654](https://github.com/Bigblock0118/survival-game-name-tbd/pull/654#issuecomment-8015061752), [656](https://github.com/Bigblock0118/survival-game-name-tbd/pull/656#issuecomment-8015062683) · Owner: Block · done (review comments posted)
- 2026-12-23 · review dugout canoes · PR 658 · Owner: Block · done (PR 658 review, follow-up above)
- 2026-12-23 · review bronze step 3 (ingot mould, bronze stock remelting, bronze sickle and saw) · PR 651 · Owner: Block · reviewed by Codex; its three findings fixed (exact tin share, save version 71, unmelted piece kept)
