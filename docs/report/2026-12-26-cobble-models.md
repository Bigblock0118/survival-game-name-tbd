# Granite and limestone cobbles drawn like the other knapping stones

Block's playtest of 2026-12-26: a granite cobble's model was different from the other knapping stones'.
The granite and limestone cobbles were a smooth egg of their own; the quartzite and basalt cobbles are a rougher, ridged lump.
Both now use the quartzite cobble's shape (the same as the basalt cobble's), with each tone scaled to the rock's own colour and a few dark and light grains.
The icons are the quartzite icon recoloured the same way.
`tools/items/bank_cobble_art.py` makes the models and icons from the quartzite cobble, so they stay a match.
Block then said ridged lumps and egg shapes can both spawn as the same item (2026-12-26): each of the four cobble rocks (quartzite, basalt, granite, limestone) also has an egg-shaped ground model (`<look>_egg`), and a loose cobble is drawn as the ridged lump or the egg by whether its id is odd (`GroundLook.variant`), the same every time. The item, icon and everything else are unchanged.
Art only: no save version change.
Preview pictures: `previews/cobbles/cobbles_v2.png` (ridged above, egg below, for each rock), `cobbles_v1.png` and `cobble_icons_v1.png` in the project files.
