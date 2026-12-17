"""
Texture Report: Check for missing textures in the survival game project.
"""

import json
import subprocess
import os
from collections import defaultdict

def read_json(path):
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)

print("=" * 70)
print("TEXTURE STATUS REPORT")
print("=" * 70)
print()

# Count PNG files on disk
result = subprocess.run(['powershell', '-NoProfile', '-Command',
    'if (Test-Path "assets/textures/items") { Get-ChildItem "assets/textures/items" -Filter "*.png" | Measure-Object | ForEach-Object { $_.Count } } else { 0 }'],
    capture_output=True, text=True, shell=True)
item_png_count = int(result.stdout.strip()) if result.stdout.strip() else 0

# Load required files
items_data = read_json("data/items.json")
textures_data = read_json("data/textures.json")

# Extract item textures from textures.json
item_textures = set(textures_data.get("items", {}).keys())

print(f"PNG files in assets/textures/items/: {item_png_count}")
print()

missing_count = len(item_textures) - item_png_count
extra_count = len(items_data.get("items", {})) - missing_count - item_png_count

# Items using color instead of texture
items_by_look = defaultdict(list)
for item_id, item_data in items_data.get("items", {}).items():
    if "look" in item_data and "color" in item_data["look"]:
        color_val = item_data["look"]["color"]
        if isinstance(color_val, (list, tuple)):
            color_str = ",".join(map(str, color_val))
        else:
            color_str = str(color_val)
        items_by_look[color_str].append(item_id)

total_color_items = sum(len(v) for v in items_by_look.values())

print("=" * 70)
print("SUMMARY")
print("=" * 70)
print()
print(f"Total textures defined: {len(item_textures)}")
print(f"PNG files present: {item_png_count}")
print(f"MISSING PNGs: {missing_count}")
print()

if missing_count > 0:
    print("INVENTORY ICONS NOT DISPLAYING - CAUSE: Missing PNG files")
    print()
    print("To fix:")
    print(f"  1. Generate {missing_count} PNG images in assets/textures/items/")
    print("     Run the following script to create placeholder colors:")
    print("       python scripts/generate_item_icons.py")
    print("  2. Import all PNGs via File -> Import in Godot")
else:
    print("All item textures are present.")

print()