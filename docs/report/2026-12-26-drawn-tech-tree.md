# Report: the drawn tech tree (draft, pull request 917)

Asked for by Block, 2026-12-26: "the tech tree needs to be a true tree showing what each tool unlocks and growing to aid direction to progress, toggleable settings to only show certain segments may keep it from becoming too cumbersome and overwhelming."
The plan and two mock-ups were approved on a card the same day ("Build it, reveal-only").

## What changed

- `TechGraph`: boxes, lines, states, what is shown and the layout, read from the recipes, the tool work they need and the item process fields.
- `TechTreeView`, `TechTreePanel`, `TechPrefs`: the drawn page, its choices and what it remembers.
- `GuidePanel.tech_state` and a "tech:tree" link: the drawing is the page, the old list is one click away.
- `data/discovery.json` "tech_graph": segments, groups, stage headings and texts.
- `TechTree.made_set`: what the journal notes as made.
- `tests/smoke_tech_graph.gd`.

## Not done

- Telling the player when something unlocks (Kyle's question 4122) is left open.
- Uses outside crafting (smelting, grinding, building pieces; question 4120) are not boxes yet.
- A tool box points at the earliest item that does the work, so a hafted axe shows no "opens" of its own where a hand axe does the same work; "Does the work of" says so in the text under the tree.

## Tested

See the pull request.
