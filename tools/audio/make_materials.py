"""Make the game's action sounds (assets/sounds/materials/*.wav): stone struck,
a stick snapping, a fired pot tapped, wet wood hissing, a place worked well or
badly, and the everyday chops, thuds and hurts (Block, 2026-12-28).

    python3 tools/audio/make_materials.py SRC_DIR

SRC_DIR holds the Freesound recordings (CC0) listed in
assets/sounds/materials/SOURCES.md, saved as NAME.mp3 (the high-quality
previews). The hiss and the two work ticks are synthesised here. Needs numpy
and ffmpeg. Output is 22 050 Hz mono 16-bit WAV; a fixed seed makes every run
give the same files.
"""
import os
import subprocess
import sys
import wave

import numpy as np

RATE = 22050
OUT = os.path.join("assets", "sounds", "materials")
rng = np.random.default_rng(20261228)

# name: (source, start s, length s, high-pass Hz, low-pass Hz, pitch, fade-out s)
CUTS = {
    "stone_ring_1": ("flint_539973", 0.0, 0.30, 500, 9000, 1.0, 0.08),
    "stone_ring_2": ("swordstone_390771", 0.02, 0.35, 700, 9000, 0.8, 0.10),
    "stone_ring_3": ("tinyhammer_389692", 1.49, 0.22, 500, 9000, 0.85, 0.05),
    "stone_thud_1": ("brickdirt_325268", 2.77, 0.22, 60, 1100, 0.85, 0.08),
    "stone_thud_2": ("crumble_262118", 0.06, 0.30, 60, 1400, 0.9, 0.12),
    "stone_thud_3": ("brickdirt_325268", 1.02, 0.24, 60, 1200, 0.9, 0.08),
    "wood_snap_1": ("twig_364699", 0.0, 0.16, 200, 9000, 1.0, 0.04),
    "wood_snap_2": ("twig_251464", 0.03, 0.22, 200, 9000, 0.95, 0.06),
    "wood_snap_3": ("twig_322416", 0.03, 0.25, 200, 9000, 0.9, 0.08),
    "pot_ring_hard": ("bowl_444347", 1.31, 0.90, 250, 9000, 1.15, 0.45),
    "pot_ring": ("cup_368614", 0.02, 0.40, 150, 6000, 0.95, 0.15),
    "pot_thud": ("cup_368613", 0.07, 0.22, 50, 520, 0.62, 0.08),
    "pot_crack": ("tile_583310", 0.0, 0.55, 150, 9000, 0.85, 0.20),
    # The everyday action sounds (ActionFeedback).
    "thud_1": ("thud_319222", 0.27, 0.28, 40, 2500, 0.9, 0.10),
    "thud_2": ("thud_536766", 0.11, 0.26, 40, 3000, 0.95, 0.10),
    "chip_1": ("chip_431019", 0.03, 0.22, 300, 9000, 1.0, 0.08),
    "chip_2": ("chip_760567", 0.0, 0.16, 300, 9000, 0.95, 0.05),
    "chip_3": ("chip_638696", 0.0, 0.24, 300, 9000, 1.0, 0.08),
    "chop_1": ("chop_421928", 0.03, 0.24, 70, 9000, 1.0, 0.08),
    "chop_2": ("chop_421929", 0.03, 0.22, 70, 9000, 1.0, 0.08),
    "chop_3": ("chop_452554", 0.03, 0.45, 70, 9000, 1.0, 0.15),
    "ring_1": ("ring_270589", 0.0, 0.75, 250, 9000, 1.0, 0.35),   # hammer on the anvil (Smithing)
    "ring_2": ("ring_270588", 0.0, 0.75, 250, 9000, 1.0, 0.35),
    "ui_bag_1": ("bag_556319", 0.0, 0.45, 120, 7000, 1.0, 0.15),   # menus (UiSounds)
    "ui_bag_2": ("bag_743265", 0.0, 0.29, 120, 7000, 1.0, 0.08),
    "ui_page_1": ("page_442858", 0.0, 0.45, 200, 9000, 1.0, 0.12),
    "ui_page_2": ("page_842183", 0.0, 0.45, 200, 9000, 1.0, 0.12),
    "ui_click_1": ("click_840321", 0.0, 0.11, 100, 6000, 0.9, 0.04),
    "ui_click_2": ("click_878238", 0.0, 0.14, 100, 6000, 0.9, 0.05),
    "crumble_1": ("crumble_569510", 0.0, 0.70, 60, 7000, 1.0, 0.30),
    "crumble_2": ("crumble_691986", 1.41, 0.70, 60, 7000, 1.0, 0.30),
    "crash": ("crash_139952", 0.0, 3.4, 30, 8000, 1.0, 1.0),
    "place_1": ("place_495645", 0.0, 0.20, 60, 5000, 0.8, 0.08),
    "place_2": ("place_389630", 0.17, 0.25, 40, 3000, 1.0, 0.10),
    "whiff": ("whiff_422513", 0.02, 0.28, 150, 6000, 1.0, 0.08),
    "swoosh": ("swoosh_352719", 0.08, 0.34, 120, 4500, 1.0, 0.12),
    "hurt_1": ("hurt_413186", 0.01, 0.36, 70, 7000, 0.95, 0.08),
    "hurt_2": ("hurt_547209", 0.01, 0.31, 70, 7000, 0.95, 0.08),
    "heartbeat": ("heart_22440", 0.0, 0.55, 25, 900, 1.0, 0.15),
    # Hand jobs that work a material (ProcessSounds).
    "slice_1": ("knife_429225", 0.19, 0.36, 150, 9000, 1.0, 0.10),
    "slice_2": ("knife_429225", 0.97, 0.44, 150, 9000, 1.0, 0.12),
    "scrape_1": ("scrape_398405", 0.78, 0.44, 150, 8000, 1.0, 0.12),
    "scrape_2": ("scrape_398405", 2.96, 0.34, 150, 8000, 1.0, 0.10),
    "carve_1": ("carve_594298", 0.55, 0.45, 150, 9000, 1.0, 0.12),
    "carve_2": ("carve_594298", 2.27, 0.45, 150, 9000, 1.0, 0.12),
    "rustle_1": ("leaves_489941", 0.12, 0.24, 200, 9000, 1.0, 0.08),
    "rustle_2": ("leaves_538152", 0.0, 0.34, 200, 9000, 1.0, 0.10),
    "rustle_3": ("bush_327894", 0.03, 0.22, 200, 9000, 1.0, 0.08),
    "dig_1": ("trowel_696531", 5.90, 0.55, 60, 7000, 1.0, 0.15),
    "dig_2": ("trowel_696531", 4.22, 0.45, 60, 7000, 1.0, 0.12),
    "dig_3": ("trowel_696531", 7.36, 0.44, 60, 7000, 1.0, 0.12),
    "grind_1": ("mortar_337619", 3.84, 0.36, 80, 8000, 1.0, 0.10),
    "grind_2": ("mortar_337619", 1.20, 0.28, 80, 8000, 1.0, 0.08),
    "pour_1": ("water_427392", 0.05, 0.90, 120, 9000, 1.0, 0.35),
    "pour_2": ("water_427392", 1.60, 0.90, 120, 9000, 1.0, 0.35),
    "slosh_1": ("slosh_388014", 3.87, 0.62, 80, 8000, 1.0, 0.20),
    "slosh_2": ("slosh_388014", 4.68, 0.80, 80, 8000, 1.0, 0.25),
    "creak_1": ("leather_734598", 7.76, 0.34, 120, 8000, 1.0, 0.10),
    "creak_2": ("leather_734598", 10.18, 0.60, 120, 8000, 1.0, 0.18),
    "bellows": ("bellows_368498", 0.30, 1.10, 60, 8000, 1.0, 0.40),
    "sizzle": ("sizzle_234124", 0.16, 0.90, 300, 10000, 1.0, 0.40),
}


def write(name, x, peak=0.8):
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("%-15s %4.2f s" % (name, len(x) / RATE))


def filtered(x, hp, lp):
    spec = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1.0 / RATE), 1.0)
    spec = spec / np.sqrt(1 + (hp / f) ** 4) / np.sqrt(1 + (f / lp) ** 8)
    return np.fft.irfft(spec, len(x))


def cut(src, name, start, length, hp, lp, pitch, fade):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", os.path.join(src, name + ".mp3"),
                          "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)
    seg = x[int(start * RATE): int((start + length * pitch) * RATE)]
    if pitch != 1.0:   # played slower (lower) or faster
        seg = np.interp(np.arange(0, len(seg) - 1, pitch), np.arange(len(seg)), seg)
    seg = filtered(seg, hp, lp)
    n_in = min(len(seg), int(0.002 * RATE))
    n_out = min(len(seg), int(fade * RATE))
    seg[:n_in] *= np.linspace(0, 1, n_in)
    seg[-n_out:] *= np.linspace(1, 0, n_out) ** 2
    return seg


def hiss():
    """Sap boiling out of green wood: a steady hiss with small spits, seamless."""
    n = 2 * RATE
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1.0 / RATE), 1.0)
    x = np.fft.irfft(spec / (1 + (2600 / f) ** 4) / (1 + (f / 7500) ** 4), n)
    t = np.arange(n) / n
    x *= 0.8 + 0.2 * np.sin(2 * np.pi * (3 * t + 0.2)) + 0.12 * np.sin(2 * np.pi * (7 * t))
    x /= np.max(np.abs(x))
    x *= 0.45
    for at in rng.integers(0, n, 16):   # spits and pops
        m = int(RATE * rng.uniform(0.004, 0.018))
        pop = rng.standard_normal(m) * np.exp(-np.linspace(0, 6, m))
        x[(np.arange(m) + at) % n] += pop * rng.uniform(0.2, 0.45)
    return x


def tick(freqs, decays, length, noise):
    t = np.arange(int(length * RATE)) / RATE
    x = sum(np.sin(2 * np.pi * f * t) * np.exp(-d * t) * a for (f, a), d in zip(freqs, decays))
    x += filtered(rng.standard_normal(len(t)), 800, 5000) * np.exp(-260 * t) * noise
    x[:30] *= np.linspace(0, 1, 30)
    return x


def main():
    src = sys.argv[1]
    for out, spec in CUTS.items():
        write(out, cut(src, *spec))
    write("wet_hiss", hiss(), 0.6)
    # A place worked in turn: a light, clear knock that rings a moment.
    write("work_clean", tick([(1180, 1.0), (2360, 0.35), (3150, 0.2)], [22, 34, 48], 0.22, 0.25), 0.7)
    # One worked out of turn, sitting loose: low and short, no ring.
    write("work_loose", tick([(210, 1.0), (330, 0.45)], [55, 70], 0.12, 0.6), 0.7)


if __name__ == "__main__":
    main()
