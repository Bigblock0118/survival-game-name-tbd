"""Make the material sounds (assets/sounds/materials/*.wav): stone struck, a
stick snapping, a fired pot tapped, wet wood hissing and a place worked well
or badly (Block, 2026-12-28).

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
