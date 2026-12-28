# Report: polishing the tech tree page

Asked for by Block, 2026-12-28: "I like the current style, it just needs polishing, the tech tree needs a lot more polishing then the inventory system".

## What changes

Only how the page looks; the boxes, lines and layout the data gives are as in the trunk tree (pull request 1031).

- The tree takes the whole book: the guide's page list is hidden on this page, and Contents brings it back.
- The column of sixteen buttons is one bar over the tree, with the segments in one drop-down.
- Columns are named by their step from the start.
- Boxes are rounded cards filled by their state, with a larger picture and name; made boxes carry a tick and what can be made now glows.
- Lines have arrows, are dashed for a tool, and fade when they cross columns.
- The key runs along the foot of the tree instead of a paragraph under it.
- A picked box opens a card beside the tree, with the way there one step a line with pictures.
- The page no longer runs off the bottom of the book (at 1920x1080 the old one cut off its last buttons and text).

## Status

Partly built on branch `claude/project-thread-8q5h23`: waits for Block's look at the before and after pictures.
