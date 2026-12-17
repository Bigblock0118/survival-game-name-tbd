import json

# Load items.json and extract item IDs
with open("data/items.json", "r", encoding="utf-8") as f:
    items_data = json.load(f)

items = set(items_data["items"].keys())

# Check if textures.json exists and is valid
import os
if not os.path.exists("data/textures.json"):
    print("ERROR: data/textures.json not found!")
    exit(1)

with open("data/textures.json", "r", encoding="utf-8") as f:
    textures_data = json.load(f)

items_textures = set(textures_data.get("items", {}).keys())

# Find missing textures (items that have no texture defined)
missing = items - items_textures
extra_textures = items_textures - items

print("=" * 70)
print("MISSING TEXTURES (items in items.json but not in textures.json)")
print("=" * 70)
if missing:
    print(f"Total items without textures: {len(missing)}")
    for name in sorted(missing):
        print(f"  - {name}")
else:
    print("All items have textures defined!")

print()
print("=" * 70)
print("EXTRA TEXTURES (in textures.json but not used by items)")
print("=" * 70)
if extra_textures:
    print(f"Extra item textures: {len(extra_textures)}")
    for name in sorted(extra_textures):
        print(f"  - {name}")
else:
    print("All texture names are used by items!")

print()
print("=" * 70)
print("BLOCK TEXTURE CHECK")
print("=" * 70)

block_keys = items_data.get("blocks", {})
block_texture_names = textures_data.get("blocks", {})

missing_blocks = set(block_keys.keys()) - set(block_texture_names.keys())
extra_block_textures = set(block_texture_names.keys()) - set(block_keys.keys())

if missing_blocks:
    print(f"Missing block textures: {len(missing_blocks)}")
    for name in sorted(missing_blocks):
        print(f"  - {name}")
else:
    print("All blocks have textures defined!")

if extra_block_textures:
    print(f"Extra block textures: {len(extra_block_textures)}")
    for name in sorted(extra_block_textures):
        print(f"  - {name}")
else:
    print("All block texture names are used by blocks!")

print()
print("=" * 70)
print("ENTITIES TEXTURE CHECK")
print("=" * 70)
entity_names = set(textures_data["entities"].keys())
missing_entities = entity_names - {"surface.wood", "surface.char", "surface.ash"}  # These are not items in items.json
extra_entities = {"surface.wood", "surface.char", "surface.ash"}

print(f"Total entities defined: {len(entity_names)}")
if extra_entities:
    print("Notable non-entity textures (used for surfaces):")
    for name in sorted(extra_entities):
        print(f"  - {name}")
