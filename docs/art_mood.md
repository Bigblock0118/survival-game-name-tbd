# Art mood: dreary industrial

Block's direction for how the whole game looks (2026-12-28).
It applies to every art thread, together with the per-texture rules in [texture_style.md](texture_style.md).
The light is built (how it works: [dreary-days.md](design/dreary-days.md)).

![Now, the clear day look and the dreary day look](concepts/art-mood-2026-12-28.jpg)

The top row is the game as it was, the middle row the clear day look and the bottom row the dreary day look.
The middle row is rendered in the game with trial light values.
The bottom row is the same picture with a colour filter painted over it, so it shows the aim and not a finished render.

## The mood

- The game has an overall dreary industrial feel, and is not bright or cheerful (asked for by Block).
- Before there are machines it comes from soot, wear and hard work: things look stained, smoke-darkened and worn from the first day, in muted colours (decided by Block).
- Machine shapes only arrive in the ages that have machines (decided by Block).
- It comes from all of the art, with the light first: sky, haze and light, then textures, models and menus (decided by Block).

## Two looks

Not every day is dark (decided by Block: "some days should get the 3rd line look it shouldnt always be that dark").

- **Clear days** (the middle row): a spring or summer day with clear skies, with a greyer sky, haze and a weaker sun than before.
- **Dreary days** (the bottom row): an overcast fall or winter day, with much of the colour drained as well.

## What keeps its colour

Almost everything is muted, but flames, embers, blood, ripe food and fresh metal keep their colour (decided by Block).
So the draining of colour on a dreary day can't be one filter over the whole screen, which would grey the fire too.

## Menus and models

Block approved mock-up pictures on 2026-12-29 ("That looks good") and asked that menu text be improved as well.

- **Menus:** the leather, keycaps, slots and parchment are sootier and duller (`tools/ui/soot_ui_art.py`), the gold is a dull brass and the field guide's ink is darker.
  Icons, meter colours and the title logo keep their colour.
- **Menu text:** sizes of 15 px and under are set 2 px larger (`TextSize.shown`; question 132401), and labels are in short plain words.
  Options is drawn smaller if it would run off the screen.
- **Models:** made things, items and placed pieces alike, look used (`ModelWear`, `voxel_pixel.gdshader`; question 132402).
  Food, ore, raw stuff, fire, plants, natural things and fresh metal do not.
  A new voxel shape that isn't a made thing is built with `VoxelShapes.new(cell, true)`.

## For art threads

- Draw made things and people with soot and wear.
- For people, Block picked the "grim and sooty" level: colours clearly drained and soot on skin and clothes, while materials and dyes can still be told apart.
- Keep the things listed under "What keeps its colour" saturated.
- Don't add machine shapes to anything from an age without machines.
- Redrawn textures keep about today's colours, and only dreary weather drains them (decided by Block, question 120005).
- Made block faces look used, not sooty: dirt in the joints, stains and scratches at about today's brightness (picked by Block, 2026-12-29).

## Light, fog and colour strength

The values are in `data/lighting.json` (`keys`, `fog`, `exposure`, `agx` and `dreary`), set by eye in the running game from the trial behind the pictures above.
They are tuning numbers, open to change after a playtest (question 120006).

| Setting | Clear day, against the light before |
|---|---|
| Sky top | about two thirds of the way to grey, and brighter |
| Sky horizon and fog colour | nearly grey, a little warm |
| Sun strength | 0.7 times |
| Ambient light colour | most of the way to grey, 0.95 times as strong |
| Fog density | 1.3 times (the trial's 2.2 hid hills 100 m off) |
| Fog on the sky (`sky_affect`) | 0.75 by day, 0.5 at night, so the stars stay clear |
| Sun scatter in the fog | 0.04 |
| Exposure | 1.08 |

On a dreary day, on top of the clear day look:

| Setting | Dreary day |
|---|---|
| Colour strength | half |
| Colour cast | slightly warm and brown (red 1.01, green 0.99, blue 0.95) |
| Contrast | 1.07 times |
| Brightness | 0.93 times |

How dreary a day is follows its cloud: nothing changes under clear or fair skies, and the full dreary look comes with an overcast sky.
In spring and summer an overcast day gets half of it (question 120006).
With the weather as it is now, the sky is overcast about 31% of the time in autumn, 28% in winter and spring and 20% in summer (counted over five seeds).
