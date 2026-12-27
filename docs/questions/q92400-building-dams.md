# Questions about building dams (pull request 924)

Block's 2026-12-26 playtest. See [Water power and dams](../design/water-power-and-dams.md).

92401. **What happens below a closed dam while its pool fills?** The test stream stays at its generated level. (a) Keep the downstream stream as it is. (b) Reduce the current and wheel power until the pool spills. (c) Also lower the water surface, stopping at the next tributary or pool. I recommend (b) first. It makes closing the dam matter to a mill without stranding boats or fish on newly dry ground.
   **Answered by Block (2026-12-27, on a card): (b), the stream below a closed dam keeps its level, but its current and the power it gives a waterwheel drop until the pool spills.** First draft on branch `codex/dam-flow-188` (draft pull request 972).

92402. **Should a player be able to start a log or dry stone dam underwater?** Whole dirt blocks already work against the bed. Loose material sinking is separate work in pull requests 684 and 902. (a) Keep logs and fitted stone on dry ground. (b) Let a supported log wall be driven into the bed, keeping fitted stone dry. (c) Allow both on a solid bed. I recommend (b) so players can start a dam with logs while still needing to divert the current to lay fitted stone.
   **Answered by Block (2026-12-27, on a card): (c), log walls and fitted stone can both be started underwater on a solid bed.** First draft on branch `codex/dam-flow-188` (draft pull request 972).
