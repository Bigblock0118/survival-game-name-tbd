# Review of Codex's work (2026-12-22)

Asked for by Block (2026-12-22): "Review everything codex added to the github and continue on where it left off."
Agent: Claude Code.
Checked against main `a84cef85` and the open pull requests at 22:40 UTC.

## What Codex has added

- Pull request 490 (merged, branch `claude/feature-expansion-direction`, before the `codex/` prefix rule): `docs/roadmap/feature-expansion.md` and the "Design direction" section of `CLAUDE.md`.
- Pull request 497 (draft, `codex/m6-fire-storage-roadmap`): Block's storage answers, questions 2310 to 2317, and the M6 storage plan.
- Pull request 502 (draft, `codex/m6-camp-storage-access`): the first storage build (Set it down at the back slot, one placement check for the hint and the authority, Q versus right-click feedback, the bark box in the first-day guide).
- Pull request 500 (ready, `codex/player-visual-polish`): stance crossfades and walk weight shift for other players' bodies, question 473's eat clip smoothing, six new player material textures.
- Branch `codex/m6-woodpile-bulk` (no commits yet): the next storage step, Shift+right-click deposits on woodpiles (question 2316).

## Findings

- Pull request 490 merged without Block's answers to questions 2210 to 2218, which came in through pull request 489 at nearly the same time, so several of its lines were out of date as soon as it merged.
  This branch adds each answer under the line it settles in `docs/roadmap/feature-expansion.md`, and leaves Codex's proposals in place.
- The feature plan calls falls and sprains opportunistic, while question 330 put them first; that is question 2400, and question 330 stands until Block answers.
- Pull request 497: its fire lines say pull request 495 is not built on main, but it has merged; its question file's header still says the choices are open, although all are answered; its new top section of `CLAUDE.md` holds game direction, which belongs in `docs/roadmap/`.
- Pull request 502: the code goes through `request_place`, so co-op forwarding is unchanged, and its tests cover a second player, refusals keeping the basket's contents and a view with no camera; its storage roadmap line calls 36 kg the "carrying limit" (it is the woodpile's limit); its lines link questions 2310 to 2317, which are only in pull request 497, so 497 merges first.
- Pull request 500: no problems found in the code; it waits for Block's look in the game, as its description says.
- Claude Code's own stale lines, fixed here: questions 2300 to 2303 and the fire plan still said "on branch" after pull request 495 merged, and the dairy line still named its branch after pull request 446 merged.

## Left to Codex

Storage was handed to Codex (pull request 499), so this branch builds no storage code; the woodpile step is on Codex's branch.
Codex's open pull requests are not edited here.
