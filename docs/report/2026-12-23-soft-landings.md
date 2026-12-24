# M6: soft landings (Block, question 3292)

Lying snow, bedding, bough roofs and thatch roofs now reduce the effective fall height before both damage and sprains are calculated.
The host checks its existing snow depth and a placed piece's actual collision boxes at a landing, including pieces on half steps; adjacent or distant soft pieces do not count.
Initial tuning: 1 m per 30 cm of snow, capped at 1 m, or 0.5 m for a soft piece, never stacked with another cushion.
The field guide and feedback name the soft landing; water, carried load and sprain healing stay unchanged.
No save or network protocol change.

Godot 4.8 focused smoke (smoke_fall_damage): 81 passed, 0 failed.
An isolated Godot check also tested snow depth and overhead cover: 31 passed, 0 failed.
JSON keys and question-number checks passed.
First draft on main (pull request 635), reviewed by Claude Code (question 3520) and merged with pull requests 655, 646 and 639 in one branch on Block's word (2026-12-24); full CI passed, and with main merged in `smoke_fall_damage`, `smoke_winter` and `smoke_animal_falls` pass.
Next: a real playtest to tune the strength.
