# M6: soft landings (Block, question 3292)

Lying snow, bedding, bough roofs and thatch roofs now reduce the effective fall height before both damage and sprains are calculated.
The host checks its existing snow depth and a placed piece's actual collision boxes at a landing, including pieces on half steps; adjacent or distant soft pieces do not count.
Initial tuning: 1 m per 30 cm of snow, capped at 1 m, or 0.5 m for a soft piece, never stacked with another cushion.
The field guide and feedback name the soft landing; water, carried load and sprain healing stay unchanged.
No save or network protocol change.

Godot 4.8 focused smoke (smoke_fall_damage): 81 passed, 0 failed.
An isolated Godot check also tested snow depth and overhead cover: 31 passed, 0 failed.
JSON keys and question-number checks passed.
Next: full CI and a real playtest to tune the strength.
