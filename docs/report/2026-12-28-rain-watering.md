# Rain waters farm plots (2026-12-28)

Asked for by Block: plots needed hand watering even when it rained.

- `RainWater` (`scripts/gameplay/rain_water.gd`) works out what rain has left in a plot from the last 96 hours of weather, so nothing is saved and the save version stays.
- `Farming.moisture` adds it; `Farming.suits_over` averages a catching-up crop's fit over the days it missed.
- Numbers in `data/soil.json` "rain_water" (question 105801, as built until a playtest).
- Checks: `tests/smoke_rain_water.gd`.

Not built: irrigation (Iron Age), thatch leaks, crops harmed by too much rain.
A roof is judged as it is now: taking it down shows the rain of the last few days at once.
