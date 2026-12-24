# Field guide: the first search no longer stops the game (2026-12-24)

Found by Kyle's overnight bug hunt on main `b7704cca`: pressing G while aiming at something for the first time in a session froze the game for 3.4 to 3.8 seconds, and so did the first letter typed in the guide's search box.

- The guide's search index (`GuideBook._index`) writes out all 1,133 pages to read their words, which takes about 3 seconds, most of it making the item pages' text.
  The design says it is built behind the loading screen, but nothing there asked for it, so it was built by whatever searched first: G on a target looks the target up by name (`GuideTarget`).
- It is now built in the background from the start of a world: `GuidePanel._process` gives `GuideBook.index_some` a little of the frame's shared budget (`FrameBudget`) each frame, at least one page a frame.
  It is ready about 20 seconds after the world opens; a search that comes sooner finishes the rest at once (the old freeze, shorter by what is done).
  A change of units starts it again the same way.
- An empty search box lists every page without the index.
- Measured headless: the first search takes 3 ms once the index is ready; while it is built a frame's share is mostly 2 to 5 ms, with a few item pages (fur clothing) at 20 to 27 ms.
- Not changed: an item page's text takes up to 25 ms to make, which is where the time goes; making those pages cheaper would shorten the build.
- No save version change.

## Tests

- `tests/smoke_guide.gd`: an empty search builds no index, and the index built one page a call is equal to the one built in one go.
