# Stained and dyed cloth (2026-12-21)

Asked for by Block (question 1496, answered on a card 2026-12-21: straining stains the cloth red or purple, which later counts as a dyed cloth; questions 1463 and 1497 (c): berry juice as a cloth dye, and paint and jam).
Branch `claude/stained-cloth-dye`.
Design: `docs/design/dyes.md`.

## What the player sees

- Mash strained through a cloth stains that cloth: red for raspberry and blackberry, purple for elderberry.
- Cloth, cloth garments, blankets and bags dipped in a set-down container of berry juice come out dyed, deeper than a stain.
- Stained and dyed pieces are named so (`[stained red]`, `[dyed purple]`), stack only with the same, and look it: in the inventory icon, lying on the ground and worn on the player.
- Art preview posted in the thread (`previews/fibre-dye-press/stained_dyed_cloth_v1.png`): no new art files, the look is the cloth's own icon and model tinted at its own lightness.

## How it works

- `Dyes` helper; `ItemDefs.look_id` returns a `<item>~dye:<colour>:<how>` key that the stone-look pipeline (`StoneLooks`) already resolves for icons and ground models.
- `data/survival.json` "dyes" (colours, strengths, `dip_l`), `dye` on the two juices, `dyeable` on seven cloth items; `GameData` checks every liquid's dye is a colour.
- No new `request_*` (a `request_place` on a vessel), no save version change (optional keys on a stack).

## Tested

- New step `smoke_dyes` (stain, no double stain, purple, dip, refusals, labels, stacking, look keys, icon colours, worn look); `smoke_juicing` still passes.

## Left

- Berry juice as a paint and jam (questions 1463 and 1497) and berry mead, in their own pull request.
- Questions 1750 to 1752: should berry dye fade, dyed thread, more dye plants.
