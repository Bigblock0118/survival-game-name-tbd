# M6: recover placed storage without losing materials (2026-12-23)

Block asked Codex to continue the M6 bug fixes after the storage and woodpile audit.
First draft on branch `codex/m6-ground-storage-integrity`; separate from the woodpile integrity pull request (537) and the interaction wording work (524).
These enforce the existing take-up and hauling rules rather than changing the controls or adding new storage mechanics.

- A partly emptied big basket or lined pit now removes exactly the sticks put into the inventory, in order, rather than counting down a mixed bundle and proportionally scaling its remaining species and quality (`Inventory.drop_front`).
- An empty lined pit is only removed once the one recoverable piece of lining actually enters the player's inventory.
- The panel and hold-E requests share `Storage.take_entity`; failed world pickup no longer leaves an unseen storage grid open, and picking up one store does not close a different open store.
- Both paths refuse to pick up a hitched hauler or a hauler with a lashed log, before changing its contents; unhitch the hauler or use Cut loose to recover the log and any reusable rope first (`Haulers.take_up_refusal`).
- The storage placing smoke step adds regression checks for partial transfers into two almost-full slots, full-inventory refusals and retries, open-store context, and a second player's attempt to pick up each kind of hitched hauler.
- The focused request-level recovery harness passed 30 checks with 0 failures; the regular storage smoke step exercises the same cases on the generated world.
- The same focused tests on unchanged main failed 10 of the 20 checks reached.
- The Godot 4.8 targeted smoke run on the generated world passed 358 checks with 0 failures (exit 0), including storage, racks, take-up, bundles, both hauler types, woodwork, ground spots/groups, co-op workpieces/sync and the no-free-items sweep.
- Full GitHub CI and review remain to be completed.
- No new network messages, art assets, control bindings or save format changes.
- Still to do: soak test these cases in a real two-player game and review the remaining container/rack recovery routes alongside the M6 survival and placement feedback work.
