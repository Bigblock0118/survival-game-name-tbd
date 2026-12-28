# Automation step 1: moving things between stores and machines

Asked for by Block (2026-12-28): "we need more machines and mechanical components to add automation".
Plan: `docs/roadmap/automation.md`; questions 100801 to 100807, all answered by Block on cards; design: `docs/design/chutes.md`.

## Built (pull request 1008)

- Plank hopper, chute and sorting gate (`Chutes`, a registered placed system, entity type `chute`), made with stone tools.
- Machine outlets: a hopper with its back to a machine or mill, or a chute with its high end against one, takes what it makes.
- Belt conveyor and bucket elevator, new `Machines` kinds `conveyor` and `elevator`, made with copper tools, carrying under a mill's power (`Chutes.carry`).
- Things move a batch at a time; chutes show three of the batch sliding, carriers show up to three riding.
- Art and models from `tools/items/chute_art.py` (Block: "the art looks good"), provenance in `docs/release/provenance/2026-12-28-chutes.md`.
- Field guide page "Hoppers, chutes and conveyors" in the Mills and machines chapter (`data/guide/chutes.json`).
- Smoke step `smoke_chutes`: recipes and tools, setting down, the hopper to chute to stamp mill line, outlets into a basket and a hopper, the gate's sorting, low ends, a step down, the conveyor and elevator with and without power, taking things back.

## Save version

Taken as 104 (main was at 103): saves now hold `chute` entities (hoppers with their `contents`, gates with `sort`) and the `conveyor` and `elevator` machine kinds, which an older build doesn't know.
