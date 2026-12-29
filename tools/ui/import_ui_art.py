"""Copy Block's UI art pack (survival_ui_art_v01) into the game at the sizes
the HUD and field guide draw it, so nine-patch corners stay in proportion.

    python3 tools/ui/import_ui_art.py /path/to/survival_ui_art_v01

Writes assets/ui/*.png, assets/fonts/*.ttf (+ licences) and the guide plates
in assets/guide/, then soots the frames (soot_ui_art.py). Margins below are the pack's SPRITE_MANIFEST margins times
the scale; UiStyle uses the same numbers (UiStyle.ART).
"""
import os
import shutil
import sys

from PIL import Image

from soot_ui_art import soot_all

SCALES = {
    # name in the pack: (scale, output name)
    "hud/status_panel.png": (0.5, "panel"),
    "hud/interaction_panel.png": (0.5, "panel_wide"),
    "hud/status_chip.png": (0.5, "chip"),
    "hud/slot_normal.png": (0.5, "slot_normal"),
    "hud/slot_hover.png": (0.5, "slot_hover"),
    "hud/slot_selected.png": (0.5, "slot_selected"),
    "hud/slot_disabled.png": (0.5, "slot_disabled"),
    "hud/keycap.png": (0.5, "keycap"),
    "hud/keycap_dark.png": (0.5, "keycap_dark"),
    "hud/keycap_disabled.png": (0.5, "keycap_disabled"),
    "hud/bar_track.png": (0.375, "bar_track"),
    "handbook/guide_leather_frame.png": (0.6, "guide_frame"),
    "handbook/guide_page.png": (0.6, "guide_page"),
    "handbook/index_hover.png": (0.5, "index_hover"),
    "handbook/index_selected.png": (0.5, "index_selected"),
    "handbook/search_field.png": (0.5, "search_field"),
    "handbook/tab_normal.png": (0.5, "tab_normal"),
    "handbook/tab_selected.png": (0.5, "tab_selected"),
    "handbook/scroll_track.png": (0.5, "scroll_track"),
    "handbook/scroll_thumb.png": (0.5, "scroll_thumb"),
}
BARS = ["body", "water", "food", "rest", "clothes", "health", "durability"]
ICONS = ["body", "water", "food", "rest", "clothes", "health", "warmth", "shelter",
         "field_guide", "search", "close", "chevron", "crosshair"]
PLATES = {"smokehouse_cutaway": "smokehouse_cutaway", "wild_grains": "wild_grains",
          "primitive_tools": "primitive_tools", "foraged_food": "foraged_food"}
FONTS = ["Merriweather_400Regular.ttf", "Merriweather_700Bold.ttf", "OpenSans-Regular.ttf",
         "OpenSans-Bold.ttf", "OFL.txt", "Apache-2.0.txt", "OpenSans_NOTICE.txt"]


def scaled(src, scale, dst):
    im = Image.open(src).convert("RGBA")
    w, h = im.size
    im = im.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)
    im.save(dst, optimize=True)


def main(pack, repo):
    ui = os.path.join(repo, "assets", "ui")
    os.makedirs(os.path.join(ui, "icons"), exist_ok=True)
    for name, (scale, out) in SCALES.items():
        scaled(os.path.join(pack, name), scale, os.path.join(ui, out + ".png"))
    for b in BARS:
        scaled(os.path.join(pack, "hud", "bar_%s.png" % b), 0.375, os.path.join(ui, "bar_%s.png" % b))
    for i in ICONS:
        scaled(os.path.join(pack, "icons", i + ".png"), 0.25, os.path.join(ui, "icons", i + ".png"))
    for name, out in PLATES.items():
        shutil.copy(os.path.join(pack, "illustrations", name + ".png"),
                    os.path.join(repo, "assets", "guide", out + ".png"))
    for f in FONTS:
        shutil.copy(os.path.join(pack, "fonts", f), os.path.join(repo, "assets", "fonts", f))
    soot_all(ui)   # the dreary mood


if __name__ == "__main__":
    main(sys.argv[1], os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
