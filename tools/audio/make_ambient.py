"""Generate the game's ambient sounds (assets/sounds/ambient/*.wav).

Every sound is synthesised here from noise and sine waves: no recordings and
no third-party samples, so the output belongs to the project (see
assets/sounds/ambient/SOURCES.md). Run from the repository root:

    python3 tools/audio/make_ambient.py

Needs Python 3 and numpy. The output is 22 050 Hz mono 16-bit WAV. Loops
(wind, stream, pond, fire) are seamless: their noise is shaped in the
frequency domain, which is circular, and every swell or crackle wraps round
the loop's end. A fixed seed makes every run give the same files.
"""
import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join("assets", "sounds", "ambient")
rng = np.random.default_rng(20261217)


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
    print("%-14s %5.1f s" % (name, len(x) / RATE))


def shaped_noise(n, gain_fn):
    """Periodic noise of n samples whose spectrum is gain_fn(freq_hz)."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    return np.fft.irfft(spec * gain_fn(f), n)


def band(lo, hi, slope=2.0):
    """A soft band-pass gain curve."""
    def g(f):
        f = np.maximum(f, 1.0)
        return 1.0 / (1.0 + (lo / f) ** slope) / (1.0 + (f / hi) ** slope)
    return g


def periodic_env(n, cycles_and_depths, base=1.0):
    """A slow envelope built from whole cycles over the loop (seamless)."""
    t = np.arange(n) / n
    e = np.full(n, base)
    for cyc, depth in cycles_and_depths:
        e += depth * np.sin(2 * np.pi * (cyc * t + rng.random()))
    return np.maximum(e, 0.0)


def place_wrapped(buf, start, grain):
    """Add a short grain into the loop, wrapping past its end."""
    n = len(buf)
    idx = (start + np.arange(len(grain))) % n
    np.add.at(buf, idx, grain)


# --- loops -------------------------------------------------------------------

def wind(seconds=16.0):
    n = int(seconds * RATE)
    low = shaped_noise(n, band(60, 420, 1.6)) * periodic_env(n, [(1, 0.35), (3, 0.25), (7, 0.15)], 0.8)
    hiss = shaped_noise(n, band(500, 2200, 2.0)) * periodic_env(n, [(2, 0.5), (5, 0.3)], 0.4) * 0.45
    whistle = shaped_noise(n, band(700, 900, 6.0)) * periodic_env(n, [(1, 0.6), (4, 0.4)], 0.1) * 0.25
    write("wind", low + hiss + whistle, 0.7)


def stream(seconds=10.0):
    n = int(seconds * RATE)
    base = shaped_noise(n, band(150, 3000, 1.5)) * periodic_env(n, [(5, 0.1), (11, 0.08)], 1.0)
    buf = base * 0.6
    # Bubbles and gurgles: short rising sine blips.
    for _ in range(int(seconds * 22)):
        dur = rng.uniform(0.015, 0.06)
        m = int(dur * RATE)
        t = np.arange(m) / RATE
        f0 = rng.uniform(250, 900)
        f = f0 * (1 + rng.uniform(0.3, 1.2) * t / dur)
        ph = 2 * np.pi * np.cumsum(f) / RATE
        env = np.sin(np.pi * np.arange(m) / m) ** 2
        place_wrapped(buf, int(rng.integers(n)), np.sin(ph) * env * rng.uniform(0.15, 0.6))
    write("stream", buf, 0.7)


def waterfall(seconds=12.0):
    n = int(seconds * RATE)
    # A steady roar: deep rumble, broad white-water rush and a bright spray
    # hiss, each swelling a little on its own cycle.
    rumble = shaped_noise(n, band(40, 260, 1.6)) * periodic_env(n, [(3, 0.12), (7, 0.08)], 1.0)
    rush = shaped_noise(n, band(250, 2500, 1.4)) * periodic_env(n, [(5, 0.1), (13, 0.06)], 1.0) * 0.8
    spray = shaped_noise(n, band(2500, 7000, 2.0)) * periodic_env(n, [(4, 0.2), (9, 0.1)], 0.8) * 0.3
    write("waterfall", rumble + rush + spray, 0.75)


def pond(seconds=12.0):
    n = int(seconds * RATE)
    # Slow lapping: low noise that swells and falls a few times per loop.
    lap = shaped_noise(n, band(80, 700, 2.0))
    t = np.arange(n) / n
    swell = np.zeros(n)
    for cyc in (6, 9):
        swell += np.maximum(0, np.sin(2 * np.pi * (cyc * t + rng.random()))) ** 3
    buf = lap * (0.15 + swell)
    # Now and then a soft plop.
    for _ in range(5):
        m = int(0.08 * RATE)
        tt = np.arange(m) / RATE
        f = 380 * np.exp(-tt * 9)
        g = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-tt * 40)
        place_wrapped(buf, int(rng.integers(n)), g * 0.5)
    write("pond", buf, 0.6)


def fire(seconds=8.0):
    n = int(seconds * RATE)
    roar = shaped_noise(n, band(40, 260, 1.5)) * periodic_env(n, [(3, 0.2), (8, 0.15), (13, 0.1)], 1.0)
    hiss = shaped_noise(n, band(1500, 6000, 2.0)) * 0.05
    buf = roar * 0.8 + hiss
    # Crackles: very short filtered clicks, some in quick clusters.
    for _ in range(int(seconds * 9)):
        start = int(rng.integers(n))
        for k in range(int(rng.integers(1, 4))):
            m = int(rng.uniform(0.002, 0.012) * RATE)
            click = rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.25))
            amp = rng.uniform(0.3, 1.6) * (1.0 if k == 0 else 0.5)
            place_wrapped(buf, start + int(k * rng.uniform(0.01, 0.05) * RATE), click * amp)
    # A soft pop now and then (resin, a settling stick).
    for _ in range(3):
        m = int(0.05 * RATE)
        tt = np.arange(m) / RATE
        pop = np.sin(2 * np.pi * 140 * tt) * np.exp(-tt * 70)
        place_wrapped(buf, int(rng.integers(n)), pop * 1.2)
    write("fire", buf, 0.75)


# --- one-shots ---------------------------------------------------------------

def tone(freqs, amps, harmonics=((1, 1.0), (2, 0.25), (3, 0.08))):
    """A pitched call: freqs and amps are per-sample arrays."""
    ph = 2 * np.pi * np.cumsum(freqs) / RATE
    out = np.zeros(len(freqs))
    for h, a in harmonics:
        out += np.sin(ph * h) * a
    return out * amps


def note(f_start, f_end, dur, curve=1.0, vib=(0, 0)):
    m = int(dur * RATE)
    x = np.linspace(0, 1, m)
    f = f_start + (f_end - f_start) * x ** curve
    if vib[0] > 0:
        f = f * (1 + vib[1] * np.sin(2 * np.pi * vib[0] * x * dur))
    env = np.sin(np.pi * x) ** 0.6
    return tone(f, env)


def gap(sec):
    return np.zeros(int(sec * RATE))


def bird_trill():
    """A descending finch-like trill ending in a flourish."""
    parts = []
    for i in range(9):
        f = 4200 - i * 120
        parts += [note(f, f - 900, 0.035), gap(0.03)]
    parts += [note(3000, 4600, 0.08), note(4600, 2500, 0.12)]
    return np.concatenate(parts)


def bird_tweets():
    """Two or three bright 'tsip' notes."""
    parts = []
    for _ in range(3):
        f = rng.uniform(5200, 6200)
        parts += [note(f, f - 1800, 0.05, 0.6), gap(rng.uniform(0.12, 0.2))]
    return np.concatenate(parts)


def bird_warble():
    """A low, fluting warble (thrush-like phrase)."""
    parts = []
    for f in (1900, 2400, 2100, 2700, 2300):
        parts += [note(f, f * rng.uniform(0.9, 1.15), 0.11, 1.0, (18, 0.03)), gap(0.025)]
    return np.concatenate(parts)


def bird_whistle():
    """A clear two-note whistle, high then low."""
    return np.concatenate([note(3100, 3200, 0.22), gap(0.08), note(2500, 2400, 0.28)])


def bird_chatter():
    """Fast scratchy chatter (a wren or a tit scolding)."""
    parts = []
    for _ in range(14):
        f = rng.uniform(3500, 5500)
        g = note(f, f * 0.7, 0.025)
        g = g + rng.standard_normal(len(g)) * 0.15 * np.sin(np.linspace(0, np.pi, len(g)))
        parts += [g, gap(0.018)]
    return np.concatenate(parts)


def bird_coo():
    """A woodpigeon-like coo phrase."""
    h = ((1, 1.0), (2, 0.12))
    parts = []
    for dur in (0.35, 0.5, 0.3, 0.3):
        m = int(dur * RATE)
        x = np.linspace(0, 1, m)
        f = 520 + 60 * np.sin(np.pi * x)
        env = np.sin(np.pi * x) ** 1.5
        parts += [tone(f, env, h), gap(0.12)]
    return np.concatenate(parts)


def owl(long_call):
    """A tawny-owl-like hoot: a hoot, a pause, then a long quavering one."""
    h = ((1, 1.0), (2, 0.1), (3, 0.03))
    def hoot(dur, f0, quaver):
        m = int(dur * RATE)
        x = np.linspace(0, 1, m)
        f = f0 * (1 + 0.04 * np.sin(np.pi * x))
        env = np.sin(np.pi * x) ** 0.8
        if quaver:
            env = env * (0.7 + 0.3 * np.sin(2 * np.pi * 9 * x * dur))
        breath = shaped_noise(m, band(300, 1200, 2.0)) * 0.04
        return tone(f, env, h) + breath * env
    if long_call:
        return np.concatenate([hoot(0.45, 480, False), gap(0.6), hoot(0.15, 470, False), gap(0.1), hoot(1.1, 455, True)])
    return np.concatenate([hoot(0.5, 470, False), gap(0.25), hoot(0.4, 440, False)])


def rain(seconds=12.0):
    """Steady rain (seasons and weather): a broad hiss, a soft low wash and
    many small drop ticks. Its own generator, run last so the other sounds
    keep their random numbers."""
    r = np.random.default_rng(20261218)
    n = int(seconds * RATE)
    hiss = shaped_noise(n, band(900, 7000, 1.4)) * periodic_env(n, [(3, 0.12), (7, 0.08)], 1.0)
    wash = shaped_noise(n, band(120, 600, 1.8)) * 0.35
    buf = hiss * 0.7 + wash
    for _ in range(int(seconds * 160)):
        m = int(r.uniform(0.002, 0.008) * RATE)
        tick = r.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.2))
        place_wrapped(buf, int(r.integers(n)), tick * r.uniform(0.05, 0.4))
    for _ in range(int(seconds * 6)):   # a few heavier drops on leaves
        m = int(0.03 * RATE)
        tt = np.arange(m) / RATE
        f = r.uniform(900, 1800) * np.exp(-tt * 30)
        drop = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-tt * 120)
        place_wrapped(buf, int(r.integers(n)), drop * r.uniform(0.2, 0.5))
    write("rain", buf, 0.7)


# --- weather effects (better weather effects and wind, 2026-12-18) -----------
# Each has its own generator and runs after rain(), so every older file keeps
# its exact samples.

def noise_r(r, n, gain_fn):
    """shaped_noise with its own generator r."""
    spec = np.fft.rfft(r.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    return np.fft.irfft(spec * gain_fn(f), n)


def env_r(r, n, cycles_and_depths, base=1.0):
    t = np.arange(n) / n
    e = np.full(n, base)
    for cyc, depth in cycles_and_depths:
        e += depth * np.sin(2 * np.pi * (cyc * t + r.random()))
    return np.maximum(e, 0.0)


def rain_heavy(seconds=12.0):
    """A downpour: a dense roaring hiss, a strong low wash and very many drop
    ticks, with slow surges."""
    r = np.random.default_rng(20261219)
    n = int(seconds * RATE)
    hiss = noise_r(r, n, band(600, 8000, 1.2)) * env_r(r, n, [(2, 0.18), (5, 0.12)], 1.0)
    wash = noise_r(r, n, band(80, 500, 1.6)) * env_r(r, n, [(1, 0.2), (3, 0.15)], 1.0) * 0.7
    buf = hiss * 0.8 + wash
    for _ in range(int(seconds * 420)):
        m = int(r.uniform(0.002, 0.007) * RATE)
        tick = r.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.2))
        place_wrapped(buf, int(r.integers(n)), tick * r.uniform(0.05, 0.35))
    write("rain_heavy", buf, 0.75)


def rain_roof(seconds=10.0):
    """Rain on a roof overhead (thatch, bark, sod): dull close patter of soft
    knocks, a muffled wash and slow drips off the eaves."""
    r = np.random.default_rng(20261220)
    n = int(seconds * RATE)
    wash = noise_r(r, n, band(150, 1400, 1.8)) * env_r(r, n, [(2, 0.15), (5, 0.1)], 1.0) * 0.5
    buf = wash.copy()
    for _ in range(int(seconds * 220)):
        m = int(r.uniform(0.006, 0.02) * RATE)
        tt = np.arange(m) / RATE
        knock = r.standard_normal(m) * np.exp(-tt * r.uniform(180, 400))
        knock = np.convolve(knock, np.ones(6) / 6.0, mode="same")   # soften: a dull tap
        place_wrapped(buf, int(r.integers(n)), knock * r.uniform(0.2, 0.9))
    for _ in range(int(seconds * 1.5)):   # drips off the eaves
        m = int(0.06 * RATE)
        tt = np.arange(m) / RATE
        f = r.uniform(500, 900) * np.exp(-tt * 12)
        drip = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-tt * 60)
        place_wrapped(buf, int(r.integers(n)), drip * r.uniform(0.4, 0.8))
    write("rain_roof", buf, 0.7)


def thunder(near, seconds):
    """A thunderclap: near, a sharp tearing crack then a long rolling rumble;
    far, only a low rumble swelling in slowly."""
    r = np.random.default_rng(20261221 if near else 20261222)
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    rumble = noise_r(r, n, band(25, 180 if near else 110, 2.0))
    rolls = np.zeros(n)
    for _ in range(9 if near else 6):   # rolling swells as the sound arrives from along the bolt
        c = r.uniform(0.2, seconds * 0.7)
        w = r.uniform(0.3, 1.2)
        rolls += r.uniform(0.4, 1.0) * np.exp(-((t - c) / w) ** 2)
    attack = 0.02 if near else 0.8
    env = (1 - np.exp(-t / attack)) * np.exp(-t / (seconds * 0.35)) * (0.5 + rolls)
    buf = rumble * env
    if near:
        m = int(0.35 * RATE)
        tt = np.arange(m) / RATE
        crack = noise_r(r, m, band(300, 6000, 1.0)) * np.exp(-tt * 14)
        crack += noise_r(r, m, band(60, 800, 1.2)) * np.exp(-tt * 6) * 0.8
        buf[:m] += crack * 2.5
    write("thunder_near" if near else "thunder_far", fade(buf, 0.05), 0.9)


def leaves(seconds=10.0):
    """Leaves rustling in the wind: bright noise in gusty bursts."""
    r = np.random.default_rng(20261223)
    n = int(seconds * RATE)
    rustle = noise_r(r, n, band(1500, 7000, 1.6))
    flutter = noise_r(r, n, band(0.5, 6, 1.0))
    flutter = np.maximum(flutter / (np.max(np.abs(flutter)) + 1e-9), 0.0) ** 1.5
    gust = env_r(r, n, [(1, 0.4), (3, 0.3), (7, 0.2)], 0.6)
    body = noise_r(r, n, band(400, 1500, 1.6)) * 0.3
    write("leaves", (rustle + body) * (0.25 + flutter) * gust, 0.6)


def fade(x, sec=0.01):
    m = min(len(x) // 2, int(sec * RATE))
    x = x.copy()
    x[:m] *= np.linspace(0, 1, m)
    x[-m:] *= np.linspace(1, 0, m)
    return x


# --- cave sounds (asked for by Block, 2026-12-18) ------------------------------
# Each has its own generator and runs after waterfall(), so every older file
# keeps its exact samples.

def cave_air(seconds=14.0):
    """The still air of a cave: a very low, slowly breathing rumble (air
    moving through the passages far off) and a faint hollow hum, with no
    hiss. Quiet under the drips."""
    r = np.random.default_rng(20261224)
    n = int(seconds * RATE)
    rumble = noise_r(r, n, band(25, 140, 2.0)) * env_r(r, n, [(1, 0.25), (2, 0.2), (5, 0.1)], 1.0)
    hum = noise_r(r, n, band(160, 190, 8.0)) * env_r(r, n, [(1, 0.5), (3, 0.3)], 0.5) * 0.25
    hollow = noise_r(r, n, band(250, 600, 2.5)) * env_r(r, n, [(2, 0.4), (3, 0.3)], 0.3) * 0.12
    write("cave_air", rumble + hum + hollow, 0.6)


def bubble(radius_mm, rise, amp=1.0, seconds=0.25):
    """The ring of the air bubble a falling drop traps under the water
    (van den Doel 2005, "Physically based models for liquid sounds"): a sine
    at the bubble's Minnaert pitch (about 3.26 / radius Hz) that glides up as
    it rises to the surface and dies away fast, damping d = 0.13 / r +
    0.0072 / r^1.5 per second (r in metres). This upward 'bloop' is what makes
    a drop sound like water."""
    r_m = radius_mm / 1000.0
    f0 = 3.26 / r_m
    d = 0.13 / r_m + 0.0072 * r_m ** -1.5
    n = int(seconds * RATE)
    tt = np.arange(n) / RATE
    f = f0 * (1.0 + rise * d * tt)
    return amp * np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-d * tt) * (1 - np.exp(-tt / 0.0004))


def drop(r, radius_mm, rise, thump, second):
    """One drop landing in a small puddle: a soft low impact tap, the bubble
    ring, and sometimes a smaller second bubble a few hundredths later."""
    n = int(0.3 * RATE)
    tt = np.arange(n) / RATE
    tap = noise_r(r, n, band(150, 900, 2.0)) * np.exp(-tt / 0.003) * thump
    out = tap + np.concatenate([np.zeros(int(0.002 * RATE)), bubble(radius_mm, rise, 1.0, 0.3)])[:n]
    if second:
        at = int(r.uniform(0.012, 0.04) * RATE)
        b2 = bubble(radius_mm * r.uniform(0.55, 0.8), rise * 1.2, r.uniform(0.25, 0.45), 0.3)
        out[at:] += b2[:n - at]
    return fade(out, 0.004)


def drips():
    """Water dripping from a cave roof into small puddles (three drops, each
    its own bubble size) and into a pool (a bigger, deeper bubble with a soft
    plop). Dry: the game's cave echo (Ambience.apply_echo) adds the ring."""
    r = np.random.default_rng(20261226)
    drop(r, 1.9, 0.35, 0.10, True)   # the first drip_1 (Block: not right); drawn so the others keep their samples
    write("drip_1", drop(np.random.default_rng(20261227), 2.2, 0.22, 0.06, False), 0.7)
    write("drip_2", drop(r, 1.5, 0.45, 0.08, False), 0.7)
    write("drip_3", drop(r, 2.4, 0.30, 0.12, True), 0.7)
    write("drip_pool", drop(r, 3.6, 0.40, 0.30, True), 0.75)

if __name__ == "__main__":
    wind()
    stream()
    pond()
    fire()
    for name, fn in (("bird_trill", bird_trill), ("bird_tweets", bird_tweets), ("bird_warble", bird_warble),
                     ("bird_whistle", bird_whistle), ("bird_chatter", bird_chatter), ("bird_coo", bird_coo)):
        write(name, fade(fn()), 0.7)
    write("owl_short", fade(owl(False)), 0.7)
    write("owl_long", fade(owl(True)), 0.7)
    rain()
    rain_heavy()
    rain_roof()
    thunder(True, 7.0)
    thunder(False, 8.0)
    leaves()
    waterfall()
    cave_air()
    drips()
