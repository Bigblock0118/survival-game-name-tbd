# Numbers shown to the player round the same on every platform

Codex's Windows smoke runs showed "2.3 kg" for the target box of a woodpile holding 4 seasoned oak and 2 green birch firewood, while CI on Linux showed "2.2 kg" (`docs/agents/handoff.md`, "Codex to Claude", 2026-12-25).

- The cause: the pile weighs exactly 2.25 kg, and `Units._fmt` passed it to `"%.1f"`, which leaves an exact tie to the platform's C library. Linux rounds it to even (2.2) and Windows away from zero (2.3).
- The fix: `Units._fmt` now rounds half away from zero itself (`roundf(x * 10^d) / 10^d`) before formatting, as its whole-number branch already did with `roundi`. Every `Units` number with decimals is now the same on Linux and Windows, and a tie rounds up, as Windows already showed.
- `tests/golden/target_hints.txt` was written again: only the 44 `woodpile two` lines change, the same 44 Codex's Windows run listed.
- No save version change, no data change.
