# Steps to Commit Your Changes in GitHub Desktop

## Step 1: Import/Clone the Repository
1. Open GitHub Desktop for the first time (or if you already have it installed)
2. Click **"File" → "Import project..."** or use the folder icon
3. Browse to this project folder and select it
4. Wait for it to download history

## Step 2: Stage Your Changes
1. In GitHub Desktop, click the green **+** button (or press `Ctrl+K` on Windows)
2. Make sure these files are checked:
   - `scripts/data/game_data.gd`
   - `scripts/ui/item_slot.gd`
   - `FIX_INVENTORY_TEXTURES.md`

## Step 3: Commit with a Message
1. Enter commit message: `Fix inventory color fallback for items without textures`
2. Add description (optional):
   ```
   - Add GameData.color(item_id) to read colors from items.json
   - Update _draw_icon() to use GameData.color instead of non-existent ItemDefs.color
   - Items now display colored placeholders matching their look.color values
   ```
3. Click **"Commit to main"**

## Step 4: Push to GitHub
1. Scroll to "Push changes" section at the bottom
2. Click **"Push origin"**

---

## Troubleshooting

### Why "Commit changes" might not show:
- Repository hasn't been imported into GitHub Desktop yet (see Step 1)
- You've made no local commits before (GitHub Desktop remembers this for future sessions)
- You're on a branch without any staged changes

### Quick fix - Start Fresh:
1. Close GitHub Desktop completely
2. Open it again, import the project
3. Stage files and commit as above
