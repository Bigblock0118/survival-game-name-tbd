# Tool materials in inspect (Block, Q2217)

Tool inventory details show a short Made from line before the existing quality breakdown, using the actual saved part materials rather than recipe defaults.
For example: Made from: flint head, oak haft, sinew binding.
Single-material tools show only the material; stock, parts and ammunition do not get the summary.
The current smelting state does not track ore origin, so the line never guesses an originating ore for copper or bronze.
No new item metadata, art, save version or protocol is needed.

Godot 4.8 quality and material-advice focused smoke: 101 passed, 0 failed.
An isolated check across all material-bearing tools: 61 passed, 0 failed.
JSON and question-number checks passed; the real-scene boot test checks the hovered tool's actual line.
First draft on main (pull request 639), reviewed by Claude Code (question 3520) and merged with pull requests 655, 646 and 635 in one branch on Block's word (2026-12-24); full CI passed.
Next: check its readability in the playtest.
