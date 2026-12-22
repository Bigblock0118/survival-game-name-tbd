# Roofs laid straight onto walls (2026-12-22)

Step 3 of the simpler building plan (option C, question 2100), built as Block chose on questions 2106 (any pitch, C picks it) and 2108 (Shift+C for corners until Kyle answers 2102).

- A covering right-clicked onto the top of a wall piece, a post or a built stone, cob or brick wall lays a roof piece in the block above, rising away from you (`Roofs.is_wall_top`, `Roofs.plan_lay`).
- C with a covering in hand picks the pitch it starts at: 1:1, then 2:1, then 1:2. Shift+C switches straight pieces and corners, straight first as Kyle chose (question 400).
- The top of the highest piece of a row with no rafter under it takes the next piece up the slope (`Roofs.slope_step`, `_next_up`) while that piece would be held; otherwise the top takes another layer, as before (question 105).
- A covering with no rafter under it now also holds by resting on a wall top, a post or a beam, or within its covering's reach (1 block along the ground for every covering today) of a piece that does, up or down its slope or along its row, or where its high edge or top leans on a ridge beam, wall or post (`Roofs.held`, `_rests`). The ground or a roof piece under it doesn't hold it.
  So a hut two blocks across is roofed from both walls without rafters, a ridge beam carries one more piece each side, and wider rooms still need rafters.
- The place preview says "Lay thatch bundle on the wall, 1:1, rising south" or "as the next piece up the slope", and shows red with the reason when it can't go.
- Field guide "Roofs" page updated (Shift+C for corners, roofs on walls, reach).

Tested: new checks in `tests/smoke_place_ghost.gd` (`_direct_roofs`: red with one bundle, green text, the piece and its pitch and facing, the next piece up, past reach a layer instead, a ridge beam holding the next piece, 2:1 picked); the roof, corner, layer, building joins and room steps pass unchanged.
