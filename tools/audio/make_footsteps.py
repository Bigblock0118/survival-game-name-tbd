"""Generate the player's footstep sounds.

Footsteps (asked for by Block, 2026-12-21; first draft): one short sound per
step, three variants for each surface so a run of steps doesn't repeat, made
the way tools/audio/make_ambient.py makes everything else: synthesised here
from noise, grains and sine waves, no recordings and no third-party samples,
so the files belong to the project (see assets/sounds/footsteps/SOURCES.md).
Run from the repository root:

    python3 tools/audio/make_footsteps.py

Needs Python 3 and numpy. The output is 22 050 Hz mono 16-bit WAV, named
<surface>_1 to <surface>_3 (the surfaces are the keys of `SURFACES` below and
of data/sound.json "footsteps" "surfaces").

How a step is built: a footstep is a heel or ball of the foot hitting the
ground (a low *thud*, its pitch set by how hard and hollow the ground is) plus
what the ground itself does under the weight (a *scuff*: grass swishes, sand
and snow crunch, gravel clicks, stone ticks, wood knocks, leaves rustle). Each
surface is a recipe of the two: a body (frequency, decay, level) and a texture
(a band of noise, its envelope and an optional grain rate). Every sound has its
own random generator (seeded from its name), so remaking one never changes
another.
"""
import os
import wave
import zlib

import numpy as np

RATE = 22050
OUT = os.path.join("assets", "sounds", "footsteps")


def rng_for(name):
    return np.random.default_rng(20262101 + zlib.crc32(name.encode()) % 100000)


def write(name, x, peak=0.8):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("%-12s %5.2f s" % (name, len(x) / RATE))


def band(x, lo, hi):
    """Keep the part of x between lo and hi Hz (FFT filter with soft edges)."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    gain = np.ones_like(f)
    if lo > 0:
        gain *= 1.0 / (1.0 + (lo / np.maximum(f, 1.0)) ** 4)
    if hi < RATE / 2:
        gain *= 1.0 / (1.0 + (f / hi) ** 4)
    return np.fft.irfft(spec * gain, len(x))


def env(n, attack, decay):
    t = np.arange(n) / RATE
    return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / decay)


def thud(rng, n, hz, decay, level, drop=0.55):
    """A low body: a sine that falls in pitch as the ground gives."""
    t = np.arange(n) / RATE
    f = hz * (drop + (1.0 - drop) * np.exp(-t / 0.03))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    return level * np.sin(phase) * env(n, 0.002, decay)


def scuff(rng, n, lo, hi, attack, decay, level, grains=0.0, grain_decay=0.01):
    """What the ground does under the foot: shaped noise, optionally broken
    into `grains` per second (crunch, clicks)."""
    x = band(rng.standard_normal(n), lo, hi)
    x *= env(n, attack, decay)
    if grains > 0:
        t = np.arange(n) / RATE
        g = np.zeros(n)
        count = int(grains * n / RATE)
        for k in rng.integers(0, n, count):
            m = min(n - k, int(grain_decay * RATE * 4))
            g[k:k + m] += rng.uniform(0.3, 1.0) * np.exp(-np.arange(m) / (grain_decay * RATE))
        x *= 0.25 + g
    return level * x / max(np.max(np.abs(x)), 1e-6)


def tone(rng, n, hz, decay, level, hz2=None):
    t = np.arange(n) / RATE
    x = np.sin(2 * np.pi * hz * t)
    if hz2:
        x += 0.5 * np.sin(2 * np.pi * hz2 * t + rng.uniform(0, 6))
    return level * x * env(n, 0.001, decay)


# Each recipe takes (rng, variant) and returns the step as an array.

def grass(rng, v):
    n = int(RATE * 0.26)
    f = 1.0 + 0.12 * (v - 2)
    return (thud(rng, n, 85 * f, 0.05, 0.55)
            + scuff(rng, n, 900, 3200 * f, 0.012, 0.07, 0.55, grains=40, grain_decay=0.006))


def dirt(rng, v):
    n = int(RATE * 0.22)
    f = 1.0 + 0.1 * (v - 2)
    return (thud(rng, n, 105 * f, 0.07, 0.95)
            + scuff(rng, n, 200, 1400, 0.004, 0.05, 0.45, grains=25, grain_decay=0.008))


def sand(rng, v):
    n = int(RATE * 0.34)
    f = 1.0 + 0.1 * (v - 2)
    return (thud(rng, n, 70 * f, 0.05, 0.3)
            + scuff(rng, n, 500, 2800 * f, 0.02, 0.12, 0.8, grains=110, grain_decay=0.004))


def gravel(rng, v):
    n = int(RATE * 0.36)
    f = 1.0 + 0.1 * (v - 2)
    return (thud(rng, n, 95 * f, 0.05, 0.5)
            + scuff(rng, n, 1200, 7000, 0.003, 0.14, 0.9, grains=170, grain_decay=0.003))


def stone(rng, v):
    n = int(RATE * 0.3)
    f = 1.0 + 0.15 * (v - 2)
    return (thud(rng, n, 120 * f, 0.04, 0.7)
            + scuff(rng, n, 1500, 8000, 0.001, 0.025, 0.7)
            + tone(rng, n, 780 * f, 0.03, 0.2, hz2=1350 * f))


def snow(rng, v):
    n = int(RATE * 0.42)
    f = 1.0 + 0.1 * (v - 2)
    squeak = tone(rng, n, 2300 * f, 0.05, 0.12)
    return (thud(rng, n, 60 * f, 0.06, 0.25)
            + scuff(rng, n, 350, 4200 * f, 0.025, 0.16, 0.9, grains=90, grain_decay=0.007)
            + squeak)


def wood(rng, v):
    n = int(RATE * 0.3)
    f = 1.0 + 0.12 * (v - 2)
    return (thud(rng, n, 150 * f, 0.05, 0.9, drop=0.8)
            + tone(rng, n, 330 * f, 0.07, 0.45, hz2=520 * f)
            + scuff(rng, n, 900, 5000, 0.001, 0.02, 0.35))


def soft(rng, v):
    """Leaf litter, woven mats, bedding, cloth: a quiet rustle."""
    n = int(RATE * 0.3)
    f = 1.0 + 0.1 * (v - 2)
    return (thud(rng, n, 75 * f, 0.04, 0.3)
            + scuff(rng, n, 2000, 8500, 0.02, 0.1, 0.7, grains=70, grain_decay=0.005))


def wade(rng, v):
    """A foot pushed through shallow water: a splash and a few bubbles."""
    n = int(RATE * 0.45)
    f = 1.0 + 0.1 * (v - 2)
    x = scuff(rng, n, 250, 3000 * f, 0.015, 0.14, 0.9)
    t = np.arange(n) / RATE
    for _ in range(5):
        t0 = rng.uniform(0.02, 0.25)
        hz = rng.uniform(500, 1500)
        x += 0.18 * np.sin(2 * np.pi * (hz + 2500 * (t - t0)) * (t - t0)) * np.where(t > t0, np.exp(-(t - t0) / 0.015), 0.0)
    return thud(rng, n, 80 * f, 0.06, 0.25) + x


def swim(rng, v):
    """An arm or leg stroke: a slow wash of water."""
    n = int(RATE * 0.8)
    f = 1.0 + 0.1 * (v - 2)
    return scuff(rng, n, 150, 1800 * f, 0.12, 0.25, 0.9)


SURFACES = {
    "grass": grass, "dirt": dirt, "sand": sand, "gravel": gravel, "stone": stone,
    "snow": snow, "wood": wood, "soft": soft, "wade": wade, "swim": swim,
}


def main():
    for name, make in SURFACES.items():
        for v in (1, 2, 3):
            fname = "%s_%d" % (name, v)
            write(fname, make(rng_for(fname), v))


if __name__ == "__main__":
    main()
