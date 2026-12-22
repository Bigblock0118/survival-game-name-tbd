# One-pot stews (2026-12-22)

Built on branch `claude/project-thread-hjqnq6` from main `ff13bcd`, after Block picked one-pot stews to build in "Rank missing survival systems vs Vintage Story" (question 330).
Design: `docs/design/stews.md`. Questions: `docs/questions/q2000-one-pot-stews.md` (Block answered 2000 to 2002 on cards: clay pots only, +10% energy a kind past the first up to +30%, meal thickens with the broth; 2003 and 2004 open).

- `Stews` (new helper, called from `Boiling`): two or more different foods boiled together in a fired clay pot become stew portions; each carries its share of the parts' food values (plus 10% energy for each kind past the first, up to 30%) in `meal`, its parts and whether it is thick.
- Meal or flour thickens a stew: it takes up to 0.2 l of the pot's liquid a portion, with that share of the broth's energy and some hydration.
- E won't take parts out of a stew still cooking; it ladles out the stew portions once done (`take_stew`).
- Eating a stew uses its own values (`Survival.eat`, `refuse_eat` and `describe_food` take an optional food dict), from a bowl like porridge; stew stacks merge only with the same values.
- A poisonous mushroom (death cap, false morel, fly agaric) boiled into a stew poisons it: each portion carries its share of the dose and eating it starts the illness (`Stews.after_eating`, added after mushrooms and food poisoning merged to main).
- `PotContents` (new view helper): a clay pot on a fire shows its water, broth or stew in its neck.
- Art: the `stew` icon and ground model from `tools/items/stew_art.py` (Block's sheet 08 porridge bowl); previews in the project files `previews/stews/` (`stew_icon_v1.png`, `pot_contents_v1.png`, shot script `_shot_pot.gd`, rendered on Vulkan with lavapipe).
- Field guide: new "One-pot stews" entry after boiling, and a source line for the stew item.
- Data: `data/fire.json` "stew", item `stew` in `data/items.json`, its icon in `data/textures.json`.
- Tests: `tests/smoke_stews.gd` (step `smoke_stews`, runs alone with `--only`).
- No save version change: the new keys are optional on pot entries and stacks.
- No new `request_*`: the pot lives in the fire entity and stews are inventory stacks, so co-op syncs them on the existing paths.
