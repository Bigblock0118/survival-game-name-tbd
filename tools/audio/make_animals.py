"""Generate the animals' sounds that have no free recording yet.

Calls, alarm sounds and footsteps for the animals on the map (asked for by
Block, playtest 2026-12-19). The first draft made all of them here; Block
then chose free CC0 recordings (question 790), so most files in
assets/sounds/animals/ are now cut from recordings (tools/audio/
cut_recording.py; sources in assets/sounds/animals/SOURCES.md). By default
this script only remakes the ones still generated (GENERATED below): naming
another sound overwrites its recording. Like tools/audio/make_ambient.py, every sound is
synthesised here: no recordings and no third-party samples, so the output
belongs to the project (see assets/sounds/animals/SOURCES.md). Run from the
repository root:

    python3 tools/audio/make_animals.py

Needs Python 3 and numpy. The output is 22 050 Hz mono 16-bit WAV.

How the voices are made (source and filter, the way speech synthesis works):
a pulse train from the vocal folds (`folds`: a glottal pulse at the pitch
curve f0, with jitter, shimmer, breath noise and roughness) goes through a few
resonances of the throat and mouth (`tract`: formants, each a two-pole
resonator whose frequency can move over the call). A howl is smooth pulses
through an open "oo-ah" tract; a growl is a low, rough, noisy source through a
low tract; a bleat is a pulse train wobbling 15-20 times a second; a quack is
a buzzy, nasal pulse train through narrow formants. Footsteps are short thuds
and scuffs laid out in each gait's rhythm, looped seamlessly.

Every sound has its own random generator (seeded from its name), so remaking
one never changes another.
"""
import os
import sys
import wave
import zlib

import numpy as np

RATE = 22050
OUT = os.path.join("assets", "sounds", "animals")


def rng_for(name):
    return np.random.default_rng(20261901 + zlib.crc32(name.encode()) % 100000)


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
    print("%-14s %5.2f s" % (name, len(x) / RATE))


# --- building blocks -----------------------------------------------------------

def secs(s):
    return int(round(s * RATE))


def curve(points, n):
    """A smooth curve through (time 0-1, value) points, n samples long."""
    t = np.linspace(0, 1, n)
    xs = np.array([p[0] for p in points], dtype=float)
    ys = np.array([p[1] for p in points], dtype=float)
    lin = np.interp(t, xs, ys)
    k = max(1, n // 60)   # soften the corners a little
    return np.convolve(np.pad(lin, k, mode="edge"), np.ones(2 * k + 1) / (2 * k + 1), mode="same")[k:-k]


def slow_noise(r, n, rate_hz):
    """Smooth random wander, about rate_hz changes a second, -1..1."""
    pts = max(2, int(n / RATE * rate_hz) + 2)
    v = r.uniform(-1, 1, pts)
    return np.interp(np.linspace(0, pts - 1, n), np.arange(pts), v)


def noise(r, n, lo, hi, slope=2.0):
    """Band-limited noise (frequency-domain shaping)."""
    spec = np.fft.rfft(r.standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1.0 / RATE), 1.0)
    g = 1.0 / (1.0 + (lo / f) ** slope) / (1.0 + (f / hi) ** slope)
    out = np.fft.irfft(spec * g, n)
    return out / (np.std(out) + 1e-12)


def folds(r, f0, amp, oq=0.6, jitter=0.01, shimmer=0.05, breath=0.05, rough=0.0, sub=0.0):
    """The voice source: glottal pulses following the pitch curve f0 (Hz per
    sample), shaped by amp (per sample).

    oq: open share of each cycle (high = smooth and fluty, low = buzzy).
    jitter / shimmer: random cycle-to-cycle pitch / loudness wobble.
    breath: noise let through while the folds are open.
    rough: harsh chaotic voice (big random jitter plus noise pulsed by the
    cycle), for growls, screams and squeals.
    sub: every other pulse weaker (a subharmonic: the creak of a roar)."""
    n = len(f0)
    jit = 1.0 + jitter * slow_noise(r, n, 80) + rough * 0.08 * slow_noise(r, n, 220)
    f = np.maximum(f0 * jit, 20.0)
    ph = np.cumsum(f) / RATE
    cyc = np.floor(ph).astype(np.int64)
    frac = ph - cyc
    # Rosenberg pulse: opening 2/3 of the open phase, closing 1/3.
    tp = oq * 0.66
    tn = oq * 0.34
    g = np.where(frac < tp, 0.5 * (1 - np.cos(np.pi * frac / tp)),
                 np.where(frac < tp + tn, np.cos(0.5 * np.pi * (frac - tp) / tn), 0.0))
    # Per-cycle loudness: shimmer, and the subharmonic's weak pulses.
    ncyc = int(cyc[-1]) + 2
    per = 1.0 + shimmer * r.standard_normal(ncyc)
    if sub > 0:
        per[1::2] *= (1.0 - sub)
    g = g * per[cyc]
    src = np.diff(g, prepend=0.0) * RATE / np.maximum(f, 1.0) * 0.15   # lip radiation (differentiated)
    open_gate = (frac < oq).astype(float)
    hiss = noise(r, n, 100, 5500, 1.5)   # breath: soft above 5 kHz
    src = src + breath * hiss * (0.3 + 0.7 * open_gate)
    if rough > 0:
        src = src + rough * 0.6 * hiss * g
    return src * amp


def resonator(x, f, bw, peak=False):
    """A two-pole resonance at frequency f (Hz) with bandwidth bw (Hz); f
    and bw may be arrays (a moving formant). Unity gain at 0 Hz, or with
    peak=True unity gain at f (a band-pass)."""
    n = len(x)
    f = np.broadcast_to(np.asarray(f, dtype=float), (n,))
    bw = np.broadcast_to(np.asarray(bw, dtype=float), (n,))
    rr = np.exp(-np.pi * bw / RATE)
    th = 2 * np.pi * f / RATE
    b1 = 2 * rr * np.cos(th)
    b2 = -rr * rr
    if peak:
        a0 = (1.0 - rr) * np.sqrt(1.0 - 2.0 * rr * np.cos(2.0 * th) + rr * rr)
    else:
        a0 = 1.0 - b1 - b2
    xs = x.tolist()
    a0s = a0.tolist()
    b1s = b1.tolist()
    b2s = b2.tolist()
    out = [0.0] * n
    y1 = 0.0
    y2 = 0.0
    for i in range(n):
        v = a0s[i] * xs[i] + b1s[i] * y1 + b2s[i] * y2
        out[i] = v
        y2 = y1
        y1 = v
    return np.array(out)


def tract(src, formants, cascade=False, gains=(1.0, 0.7, 0.5, 0.35, 0.25), bypass=0.04):
    """The throat and mouth: resonances [(f, bw), ...], each f a number or a
    list of (time 0-1, Hz) points (a moving formant).

    By default the formants sit in parallel (band-passes summed, with a
    little of the source straight through), which keeps the bright upper
    harmonics of a bleat, quack, honk or scream. cascade=True chains them
    instead, which rolls the top off: a closed, dark throat for growls,
    roars and grunts."""
    fs = []
    for f, bw in formants:
        fs.append((curve(f, len(src)) if isinstance(f, (list, tuple)) else f, bw))
    if cascade:
        y = src
        for f, bw in fs:
            y = resonator(y, f, bw)
        return y
    y = src * bypass
    for i, (f, bw) in enumerate(fs):
        y = y + resonator(src, f, bw, True) * gains[min(i, len(gains) - 1)]
    return y


def nasal(x, at=250.0, depth=0.5):
    """A nasal dip: take out a band near `at` Hz (the nose's anti-resonance)."""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    g = 1.0 - depth * np.exp(-((f - at) / (at * 0.25)) ** 2)
    return np.fft.irfft(spec * g, n)


def highpass(x, hz):
    spec = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1.0 / RATE), 1.0)
    return np.fft.irfft(spec / (1.0 + (hz / f) ** 2), len(x))


def env_adsr(n, a, r_, shape=1.0):
    """Attack a seconds, release r_ seconds, held in between."""
    e = np.ones(n)
    na = max(1, secs(a))
    nr = max(1, secs(r_))
    e[:na] = np.linspace(0, 1, na) ** shape
    e[-nr:] *= np.linspace(1, 0, nr) ** shape
    return e


def fade(x, sec=0.01):
    m = min(len(x) // 2, max(1, secs(sec)))
    x = x.copy()
    x[:m] *= np.linspace(0, 1, m)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def gap(s):
    return np.zeros(secs(s))


def mix_at(total_s, parts):
    """Lay [(start_s, signal), ...] into one buffer total_s long."""
    buf = np.zeros(secs(total_s))
    for st, sig in parts:
        i = secs(st)
        j = min(len(buf), i + len(sig))
        buf[i:j] += sig[:j - i]
    return buf


def place_wrapped(buf, start, grain):
    n = len(buf)
    idx = (start + np.arange(len(grain))) % n
    np.add.at(buf, idx, grain)


def bubble(radius_mm, rise, amp=1.0, seconds=0.25):
    """An air bubble's ring in water (van den Doel 2005), as in the cave
    drips: the Minnaert pitch gliding up as it rises."""
    r_m = radius_mm / 1000.0
    f0 = 3.26 / r_m
    d = 0.13 / r_m + 0.0072 * r_m ** -1.5
    n = secs(seconds)
    tt = np.arange(n) / RATE
    f = f0 * (1.0 + rise * d * tt)
    return amp * np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-d * tt) * (1 - np.exp(-tt / 0.0004))


# --- one voiced call -------------------------------------------------------------

def call(r, dur, f0_pts, formants, amp_pts=((0, 0), (0.08, 1), (0.85, 1), (1, 0)), cascade=False, **kw):
    """One voiced sound: dur seconds, pitch through f0_pts, formants
    [(f or pts, bw), ...] where pts is a list of (time 0-1, Hz)."""
    n = secs(dur)
    f0 = curve(f0_pts, n)
    amp = curve(amp_pts, n)
    return tract(folds(r, f0, amp, **kw), formants, cascade)


# --- wolves ------------------------------------------------------------------------

def wolf_howl():
    """A lone wolf's howl: a smooth, nearly pure tone that swoops up, holds
    with a slow waver and sinks away; open 'oo-ah' mouth."""
    r = rng_for("wolf_howl")
    dur = 4.6
    n = secs(dur)
    f0 = curve([(0, 300), (0.12, 470), (0.2, 500), (0.55, 485), (0.8, 470), (0.93, 420), (1, 360)], n)
    f0 = f0 * (1 + 0.012 * np.sin(2 * np.pi * 4.5 * np.arange(n) / RATE)) * (1 + 0.01 * slow_noise(r, n, 2))
    amp = curve([(0, 0), (0.1, 0.8), (0.25, 1), (0.8, 0.9), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.85, jitter=0.002, shimmer=0.01, breath=0.012)
    y = tract(src, [([(0, 450), (0.2, 750), (0.8, 700), (1, 450)], 200), (1150, 250), (2600, 400)], True)
    return fade(highpass(y, 150), 0.05)


def wolf_chorus():
    """Two or three wolves howling together, each on its own pitch: a pack
    calling in the night."""
    r = rng_for("wolf_chorus")
    voices = []
    for k, (st, base, dur) in enumerate([(0.0, 480, 4.2), (0.9, 560, 3.6), (1.8, 410, 3.4)]):
        n = secs(dur)
        f0 = curve([(0, base * 0.7), (0.15, base), (0.6, base * 0.98), (0.9, base * 0.9), (1, base * 0.78)], n)
        f0 = f0 * (1 + 0.014 * np.sin(2 * np.pi * (4 + k) * np.arange(n) / RATE + k))
        amp = curve([(0, 0), (0.12, 0.9), (0.8, 0.8), (1, 0)], n) * (1.0 - 0.2 * k)
        src = folds(r, f0, amp, oq=0.85, jitter=0.003, shimmer=0.01, breath=0.012)
        voices.append((st, tract(src, [(700, 220), (1200, 260), (2600, 400)], True)))
    return fade(highpass(mix_at(5.4, voices), 150), 0.05)


def wolf_growl():
    """A low rumbling growl: a rough, creaky voice under 100 Hz through a
    closed, low throat, swelling and easing."""
    r = rng_for("wolf_growl")
    dur = 1.7
    n = secs(dur)
    f0 = curve([(0, 80), (0.3, 95), (0.7, 90), (1, 75)], n) * (1 + 0.06 * slow_noise(r, n, 6))
    amp = curve([(0, 0), (0.15, 0.8), (0.4, 1), (0.6, 0.7), (0.75, 1), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.4, jitter=0.04, shimmer=0.25, breath=0.15, rough=0.9, sub=0.4)
    return fade(tract(src, [(380, 150), (950, 200), (2100, 300)], True), 0.03)


def wolf_snarl():
    """A snarl and snap as it bites: a harsh open-mouthed rasp ending in a
    click of teeth."""
    r = rng_for("wolf_snarl")
    dur = 0.55
    n = secs(dur)
    f0 = curve([(0, 160), (0.4, 240), (1, 180)], n)
    amp = curve([(0, 0), (0.1, 1), (0.8, 0.8), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.35, jitter=0.05, shimmer=0.3, breath=0.4, rough=1.2, sub=0.3)
    y = tract(src, [(900, 250), (1800, 300), (3000, 500)])
    click = noise(r, secs(0.02), 1500, 7000) * np.exp(-np.arange(secs(0.02)) / secs(0.003))
    return fade(mix_at(0.62, [(0, y), (0.56, click * 0.6 * np.max(np.abs(y)))]), 0.005)


def yelp(name, f_hi, dur):
    """A sharp yelp of pain: a high cry that jumps up and falls away."""
    r = rng_for(name)
    y = call(r, dur, [(0, f_hi * 0.7), (0.2, f_hi * 1.1), (0.5, f_hi), (1, f_hi * 0.6)],
             [(f_hi * 1.1, 300), (f_hi * 2.2, 400), (3200, 500)],
             amp_pts=[(0, 0), (0.08, 1), (0.5, 0.8), (1, 0)], oq=0.5, jitter=0.02, shimmer=0.1, breath=0.1, rough=0.4)
    return fade(y, 0.005)


# --- foxes ---------------------------------------------------------------------------

def fox_bark():
    """A fox's night bark: three or four hoarse 'wow' calls a beat apart."""
    r = rng_for("fox_bark")
    parts = []
    t = 0.0
    for k in range(4):
        dur = r.uniform(0.13, 0.17)
        top = r.uniform(620, 720) * (1.0 - 0.03 * k)
        y = call(r, dur, [(0, top * 0.75), (0.35, top), (1, top * 0.7)],
                 [([(0, 500), (0.4, 1000), (1, 800)], 220), ([(0, 900), (0.4, 1700), (1, 1400)], 300), (3000, 500)],
                 amp_pts=[(0, 0), (0.15, 1), (0.6, 0.9), (1, 0)], oq=0.45, jitter=0.03, shimmer=0.15, breath=0.2, rough=0.5)
        parts.append((t, fade(y, 0.004) * (1.0 - 0.1 * k)))
        t += dur + r.uniform(0.3, 0.42)
    return mix_at(t + 0.1, parts)


def fox_scream():
    """A vixen's scream on a winter night: a long, harsh, wavering shriek."""
    r = rng_for("fox_scream")
    dur = 1.1
    n = secs(dur)
    f0 = curve([(0, 700), (0.15, 1000), (0.6, 950), (1, 650)], n) * (1 + 0.04 * slow_noise(r, n, 12))
    amp = curve([(0, 0), (0.1, 0.9), (0.4, 1), (0.85, 0.8), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.4, jitter=0.05, shimmer=0.25, breath=0.35, rough=1.3, sub=0.25)
    return fade(tract(src, [(1200, 350), (2500, 450), (3600, 600)]), 0.02)


# --- deer ------------------------------------------------------------------------------

def deer_roar():
    """A red deer stag roaring in the autumn rut: a long, deep, rough roar
    with the larynx drawn down (the formants sink), then a few grunts."""
    r = rng_for("deer_roar")
    dur = 1.7
    n = secs(dur)
    f0 = curve([(0, 90), (0.2, 130), (0.6, 120), (1, 85)], n) * (1 + 0.05 * slow_noise(r, n, 8))
    amp = curve([(0, 0), (0.12, 0.8), (0.3, 1), (0.85, 0.9), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.45, jitter=0.03, shimmer=0.2, breath=0.25, rough=0.8, sub=0.5)
    roar = tract(src, [([(0, 420), (0.4, 300), (1, 260)], 120), ([(0, 950), (0.4, 650), (1, 600)], 150),
                       ([(0, 1700), (0.4, 1350), (1, 1250)], 220), (2400, 300)], True)
    parts = [(0, fade(roar, 0.02))]
    t = dur + 0.25
    for k in range(3):
        g = call(r, 0.28 - 0.03 * k, [(0, 120), (0.3, 110), (1, 80)], [(300, 120), (650, 150), (1300, 220)],
                 amp_pts=[(0, 0), (0.1, 1), (0.5, 0.8), (1, 0)], cascade=True, oq=0.45, jitter=0.04, shimmer=0.2, breath=0.3, rough=0.9, sub=0.5)
        parts.append((t, fade(g, 0.01) * (0.8 - 0.15 * k)))
        t += 0.42
    return mix_at(t + 0.1, parts)


def deer_bark():
    """A deer's alarm bark ('boh'): short, hoarse and loud, twice. Roe deer
    play it higher (pitch in data/sound.json)."""
    r = rng_for("deer_bark")
    parts = []
    t = 0.0
    for k in range(2):
        dur = 0.24
        y = call(r, dur, [(0, 340), (0.3, 380), (1, 260)], [([(0, 500), (0.3, 750), (1, 600)], 250), (1300, 300), (2600, 500)],
                 amp_pts=[(0, 0), (0.05, 1), (0.4, 0.8), (1, 0)], oq=0.4, jitter=0.04, shimmer=0.2, breath=0.9, rough=0.7)
        parts.append((t, fade(y, 0.004) * (1.0 - 0.15 * k)))
        t += dur + 0.75
    return mix_at(t, parts)


def deer_bleat():
    """A deer's bleat (a hind calling its calf, or in pain): a nasal,
    wavering 'mehh'."""
    r = rng_for("deer_bleat")
    dur = 0.55
    n = secs(dur)
    f0 = curve([(0, 330), (0.3, 450), (1, 320)], n) * (1 + 0.03 * np.sin(2 * np.pi * 11 * np.arange(n) / RATE))
    amp = curve([(0, 0), (0.1, 1), (0.8, 0.8), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.5, jitter=0.015, shimmer=0.08, breath=0.15, rough=0.2)
    y = tract(src, [([(0, 350), (0.2, 750), (1, 650)], 180), ([(0, 1200), (0.2, 1900), (1, 1700)], 250), (2800, 400)])
    return fade(nasal(y, 600, 0.5), 0.01)


# --- boar ----------------------------------------------------------------------------------

def grunt(r, dur, f, rough=0.6):
    y = call(r, dur, [(0, f * 1.1), (0.3, f * 1.2), (1, f * 0.8)], [(320, 140), (900, 200), (2000, 350)],
             amp_pts=[(0, 0), (0.1, 1), (0.6, 0.8), (1, 0)], cascade=True, oq=0.4, jitter=0.03, shimmer=0.2, breath=0.3, rough=rough, sub=0.3)
    return fade(nasal(y, 600, 0.6), 0.008)


def boar_grunt_1():
    """A boar rooting about: a run of short, low, nasal grunts."""
    r = rng_for("boar_grunt_1")
    parts = []
    t = 0.0
    for k in range(4):
        dur = r.uniform(0.1, 0.17)
        parts.append((t, grunt(r, dur, r.uniform(80, 105)) * r.uniform(0.7, 1.0)))
        t += dur + r.uniform(0.18, 0.32)
    return mix_at(t + 0.05, parts)


def boar_grunt_2():
    """One longer, deeper rumbling grunt ('hrronk')."""
    r = rng_for("boar_grunt_2")
    return mix_at(0.55, [(0, grunt(r, 0.45, 75, 0.9))])


def boar_snort():
    """A boar's alarm snort: a sharp blast of air through the snout,
    and a second, shorter one."""
    r = rng_for("boar_snort")
    def blast(dur, k):
        m = secs(dur)
        tt = np.arange(m) / RATE
        e = (1 - np.exp(-tt / 0.004)) * np.exp(-tt / (dur * 0.35))
        y = noise(r, m, 250, 2500, 1.5) * e
        y = resonator(y, 700, 300) * 0.6 + resonator(y, 1600, 500) * 0.4
        return y * k
    return mix_at(0.75, [(0, blast(0.32, 1.0)), (0.42, blast(0.22, 0.6))])


def boar_squeal():
    """A pig's squeal (hurt, or a sow charging): a very high, harsh,
    piercing cry."""
    r = rng_for("boar_squeal")
    dur = 0.9
    n = secs(dur)
    f0 = curve([(0, 800), (0.15, 1300), (0.6, 1250), (1, 900)], n) * (1 + 0.04 * slow_noise(r, n, 15))
    amp = curve([(0, 0), (0.08, 1), (0.7, 0.9), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.35, jitter=0.05, shimmer=0.3, breath=0.4, rough=1.2, sub=0.2)
    return fade(tract(src, [(1500, 400), (3000, 500), (4200, 700)]), 0.01)


# --- goats and sheep -------------------------------------------------------------------------

def bleat(name, dur, f_lo, f_hi, trem_hz, trem, formants, onset_m=True, rough=0.25, breath=0.12):
    """A goat's or sheep's bleat: a pulse train wobbling trem_hz times a
    second (pitch and loudness together), from a closed 'm' into an open
    vowel."""
    r = rng_for(name)
    n = secs(dur)
    t = np.arange(n) / RATE
    wob = np.sin(2 * np.pi * trem_hz * t * (1 + 0.05 * slow_noise(r, n, 3)))
    f0 = curve([(0, f_lo), (0.25, f_hi), (0.7, f_hi * 0.97), (1, f_lo * 0.9)], n) * (1 + 0.035 * trem * wob)
    amp = curve([(0, 0), (0.08, 0.7), (0.2, 1), (0.8, 0.9), (1, 0)], n) * (1 - 0.5 * trem * (0.5 + 0.5 * wob))
    src = folds(r, f0, amp, oq=0.5, jitter=0.02, shimmer=0.08, breath=breath, rough=rough)
    fm = []
    for f, bw in formants:
        if onset_m:
            f = curve([(0, f * 0.45), (0.12, f), (1, f * 0.95)], n)
        fm.append((f, bw))
    return fade(nasal(tract(src, fm), 500, 0.4), 0.015)


def goat_bleat():
    """A goat's bleat: a bright, fast-quavering 'mehhh'."""
    return bleat("goat_bleat", 0.75, 260, 330, 17, 1.0, [(750, 200), (1750, 260), (2700, 400)])


def sheep_baa_1():
    """A ewe's 'baa': lower, longer and fuller, with a slower waver."""
    return bleat("sheep_baa_1", 0.95, 170, 205, 9, 0.7, [(820, 180), (1300, 220), (2500, 350)], rough=0.12, breath=0.06)


def sheep_baa_2():
    """A lamb's or young sheep's 'baa': higher and shorter."""
    return bleat("sheep_baa_2", 0.7, 260, 320, 11, 0.8, [(850, 200), (1500, 240), (2700, 380)], rough=0.12, breath=0.06)


def goat_snort():
    """A goat's alarm: a sharp sneezing snort through the nose."""
    r = rng_for("goat_snort")
    m = secs(0.2)
    tt = np.arange(m) / RATE
    y = noise(r, m, 600, 5000, 1.5) * (1 - np.exp(-tt / 0.002)) * np.exp(-tt / 0.05)
    y = resonator(y, 2200, 800) * 0.5 + y * 0.3
    return mix_at(0.3, [(0, y)])


# --- water birds -----------------------------------------------------------------------------

def quack(r, dur, f, loud=1.0):
    """One quack: a buzzy, nasal 'qwek' with narrow formants."""
    y = call(r, dur, [(0, f * 0.9), (0.2, f * 1.05), (1, f * 0.85)],
             [([(0, 700), (0.25, 1050), (1, 950)], 120), ([(0, 1300), (0.25, 1800), (1, 1650)], 150), (2800, 220), (3800, 300)],
             amp_pts=[(0, 0), (0.06, 1), (0.5, 0.85), (1, 0)], oq=0.25, jitter=0.03, shimmer=0.15, breath=0.12, rough=0.5)
    return fade(nasal(y, 500, 0.6), 0.004) * loud


def duck_quack():
    """A mallard duck's call: a loud quack, then a falling run of softer,
    shorter ones."""
    r = rng_for("duck_quack")
    parts = []
    t = 0.0
    for k in range(5):
        dur = 0.2 - 0.025 * k
        parts.append((t, quack(r, dur, 330 - 12 * k, 1.0 - 0.15 * k)))
        t += dur + 0.09
    return mix_at(t + 0.05, parts)


def duck_alarm():
    """A startled duck: quick, loud quacks as it takes off."""
    r = rng_for("duck_alarm")
    parts = []
    t = 0.0
    for k in range(6):
        dur = r.uniform(0.07, 0.1)
        parts.append((t, quack(r, dur, r.uniform(380, 430), r.uniform(0.8, 1.0))))
        t += dur + r.uniform(0.04, 0.08)
    return mix_at(t + 0.05, parts)


def goose_honk():
    """A greylag goose: a few loud, nasal, two-toned honks ('aahng-ung')."""
    r = rng_for("goose_honk")
    parts = []
    t = 0.0
    for k, f in enumerate([420, 520, 430]):
        dur = r.uniform(0.2, 0.26)
        y = call(r, dur, [(0, f * 0.92), (0.3, f), (1, f * 0.97)],
                 [(850, 150), (1500, 180), (2600, 260), (3500, 350)],
                 amp_pts=[(0, 0), (0.08, 1), (0.7, 0.9), (1, 0)], oq=0.3, jitter=0.02, shimmer=0.1, breath=0.08, rough=0.35)
        parts.append((t, fade(nasal(y, 600, 0.6), 0.006)))
        t += dur + r.uniform(0.12, 0.2)
    return mix_at(t + 0.05, parts)


def goose_hiss():
    """A goose standing its ground: a long open-billed hiss with a faint
    rasp of voice in it."""
    r = rng_for("goose_hiss")
    n = secs(1.0)
    e = curve([(0, 0), (0.1, 1), (0.6, 0.9), (1, 0)], n)
    h = noise(r, n, 1800, 8000, 1.5) * e
    v = folds(r, np.full(n, 140.0), e * 0.3, oq=0.4, jitter=0.05, breath=0.0, rough=0.8)
    return fade(h + tract(v, [(1000, 300), (2400, 400)]) * 0.5, 0.02)


def wingbeats(r, dur, rate_hz, lo, hi, decay_s, splash=False):
    """Wings beating: a whoosh on each downstroke, rate_hz a second, the
    beats easing off over decay_s."""
    n = secs(dur)
    buf = np.zeros(n)
    t = 0.0
    k = 0
    while t < dur - 0.05:
        m = secs(0.6 / rate_hz)
        tt = np.arange(m) / RATE
        g = noise(r, m, lo, hi, 1.5) * np.sin(np.pi * tt / tt[-1]) ** 2
        amp = np.exp(-t / decay_s) * r.uniform(0.8, 1.0)
        i = secs(t)
        j = min(n, i + m)
        buf[i:j] += g[:j - i] * amp
        t += 1.0 / rate_hz * r.uniform(0.95, 1.05)
        k += 1
    if splash:
        buf[:secs(0.5)] += splash_body(r, 0.5, 0.6)[:secs(0.5)]
    return buf


def wings_flap():
    """A duck or goose taking off: a splash and heavy, slowing wingbeats."""
    r = rng_for("wings_flap")
    return fade(wingbeats(r, 1.4, 7.0, 150, 2500, 0.9, splash=True), 0.02)


def grouse_flush():
    """A grouse bursting from cover: a whirr of very fast wingbeats, then a
    glide."""
    r = rng_for("grouse_flush")
    w = wingbeats(r, 1.1, 19.0, 250, 4000, 0.5)
    return fade(w, 0.01)


def grouse_call():
    """A red grouse's 'go-back, go-back, back-back-back': croaking runs of
    fast clicks, quickening at the end."""
    r = rng_for("grouse_call")
    def croak(dur, rate, f1):
        n = secs(dur)
        clicks = np.zeros(n)
        t = 0.0
        while t < dur:
            i = secs(t)
            clicks[i] = r.uniform(0.7, 1.0)
            t += 1.0 / rate * r.uniform(0.9, 1.1)
        clicks *= curve([(0, 0.5), (0.2, 1), (0.8, 0.9), (1, 0.3)], n)
        y = tract(clicks, [(f1, 250), (f1 * 2.1, 400)])
        return fade(y, 0.005)
    parts = [(0.0, croak(0.18, 55, 900)), (0.22, croak(0.24, 70, 1200)),
             (0.65, croak(0.16, 55, 900)), (0.85, croak(0.22, 70, 1200))]
    t = 1.25
    for k in range(4):
        dur = 0.12 - 0.01 * k
        parts.append((t, croak(dur, 75, 1250) * (1.0 - 0.12 * k)))
        t += dur + 0.06 - 0.008 * k
    return mix_at(t + 0.05, parts)


# --- hares, beavers, fish -----------------------------------------------------------------------

def hare_scream():
    """A hare's scream when caught or hurt: shrill and child-like."""
    r = rng_for("hare_scream")
    dur = 0.8
    n = secs(dur)
    f0 = curve([(0, 900), (0.15, 1350), (0.5, 1300), (1, 950)], n) * (1 + 0.03 * slow_noise(r, n, 10))
    amp = curve([(0, 0), (0.08, 1), (0.75, 0.85), (1, 0)], n)
    src = folds(r, f0, amp, oq=0.45, jitter=0.03, shimmer=0.2, breath=0.25, rough=0.8)
    return fade(tract(src, [(1400, 350), (2800, 450), (4000, 600)]), 0.01)


def thud(r, dur, f, crunch=0.3, lo=60, hi=500):
    """A foot striking the ground: a low knock with a little scuff of
    grit or litter on top."""
    m = secs(dur)
    tt = np.arange(m) / RATE
    body = np.sin(2 * np.pi * f * tt * (1 - 0.3 * tt / dur)) * np.exp(-tt / (dur * 0.2))
    body += noise(r, m, lo, hi, 1.5) * np.exp(-tt / (dur * 0.15)) * 0.6
    scuff = noise(r, m, 900, 5000, 1.5) * np.exp(-tt / 0.012) * crunch
    return (body + scuff) * (1 - np.exp(-tt / 0.0015))


def hare_thump():
    """A hare's warning: two hard thumps of the hind feet."""
    r = rng_for("hare_thump")
    return mix_at(0.5, [(0, thud(r, 0.12, 75, 0.1)), (0.22, thud(r, 0.12, 80, 0.1) * 0.8)])


def splash_body(r, dur, size):
    """White water: a slap, a spray of noise and a few bubbles."""
    n = secs(dur)
    tt = np.arange(n) / RATE
    y = noise(r, n, 300, 6000, 1.2) * np.exp(-tt / (dur * 0.25)) * (1 - np.exp(-tt / 0.002))
    for _ in range(int(6 + 10 * size)):
        at = r.uniform(0.01, dur * 0.6)
        b = bubble(r.uniform(1.5, 5.0) * (0.6 + size * 0.6), r.uniform(0.2, 0.5), r.uniform(0.2, 0.5) * np.exp(-at / (dur * 0.4)), 0.2)
        i = secs(at)
        j = min(n, i + len(b))
        y[i:j] += b[:j - i] * 3.0
    return y


def beaver_slap():
    """A beaver's alarm: the flat tail smacked hard on the water (a sharp
    crack and a heavy splash) before it dives."""
    r = rng_for("beaver_slap")
    m = secs(0.04)
    tt = np.arange(m) / RATE
    crack = noise(r, m, 150, 4000, 1.0) * np.exp(-tt / 0.006) * 2.5
    crack += np.sin(2 * np.pi * 110 * tt) * np.exp(-tt / 0.02) * 2.0
    return fade(mix_at(1.0, [(0, crack), (0.004, splash_body(r, 0.9, 1.0))]), 0.01)


def fish_splash():
    """A fish darting away near the surface: a small swirl and splash."""
    r = rng_for("fish_splash")
    return fade(mix_at(0.5, [(0, splash_body(r, 0.45, 0.4) * 0.8)]), 0.01)


# --- footsteps (seamless loops) ------------------------------------------------------------------

def gait_loop(name, strides, stride_s, offsets, step_fn, rustle=0.0):
    """A loop of `strides` strides, each footfall at stride_s x offsets,
    every step a little different; rustle adds a bed of grass brushing."""
    r = rng_for(name)
    n = secs(strides * stride_s)
    buf = np.zeros(n)
    for s in range(strides):
        for k, off in enumerate(offsets):
            t = (s + off + r.uniform(-0.015, 0.015)) * stride_s
            place_wrapped(buf, secs(t), step_fn(r, k))
    if rustle > 0:
        spec = np.fft.rfft(r.standard_normal(n))
        f = np.maximum(np.fft.rfftfreq(n, 1.0 / RATE), 1.0)
        g = 1.0 / (1.0 + (1200 / f) ** 1.6) / (1.0 + (f / 6000) ** 1.6)
        bed = np.fft.irfft(spec * g, n)
        bed /= np.std(bed) + 1e-9
        # The brushing swells with each stride (periodic, so it loops).
        tt = np.arange(n) / n
        bed *= 0.4 + 0.6 * np.maximum(0, np.sin(2 * np.pi * strides * 2 * tt)) ** 2
        buf += bed * rustle * np.std(buf) * 2
    return buf


def run_hooves():
    """Deer, boar, goats and sheep at a gallop: four hard hoofbeats a stride
    and a moment in the air."""
    return gait_loop("run_hooves", 8, 0.42, [0.0, 0.09, 0.22, 0.3],
                     lambda r, k: thud(r, 0.09, r.uniform(95, 130), 0.5) * (1.0 if k % 2 == 0 else 0.8), rustle=0.05)


def walk_hooves():
    """Hoofed animals walking: four soft footfalls a stride in grass."""
    return gait_loop("walk_hooves", 4, 1.1, [0.0, 0.25, 0.5, 0.75],
                     lambda r, k: thud(r, 0.07, r.uniform(110, 150), 0.6, 80, 700) * r.uniform(0.35, 0.5), rustle=0.35)


def run_paws():
    """Wolves and foxes running: quick, soft padded footfalls and the swish
    of grass."""
    return gait_loop("run_paws", 10, 0.32, [0.0, 0.07, 0.2, 0.26],
                     lambda r, k: thud(r, 0.06, r.uniform(80, 110), 0.9, 100, 900) * 0.6, rustle=0.35)


def walk_paws():
    """Padded feet walking: a soft pad and a brush of grass each step."""
    return gait_loop("walk_paws", 4, 0.85, [0.0, 0.25, 0.5, 0.75],
                     lambda r, k: thud(r, 0.05, r.uniform(90, 120), 1.0, 150, 1200) * r.uniform(0.25, 0.35), rustle=0.5)


def run_hop():
    """A hare bounding away: paired thumps of the hind feet, light touches
    of the fore feet."""
    return gait_loop("run_hop", 10, 0.3, [0.0, 0.05, 0.4, 0.45],
                     lambda r, k: thud(r, 0.06, r.uniform(90, 120), 0.6, 80, 800) * (1.0 if k < 2 else 0.45), rustle=0.3)


SOUNDS = {
    "wolf_howl": (wolf_howl, 0.75), "wolf_chorus": (wolf_chorus, 0.75), "wolf_growl": (wolf_growl, 0.8),
    "wolf_snarl": (wolf_snarl, 0.85), "wolf_yelp": (lambda: yelp("wolf_yelp", 950, 0.35), 0.8),
    "fox_bark": (fox_bark, 0.8), "fox_scream": (fox_scream, 0.75), "fox_yelp": (lambda: yelp("fox_yelp", 1250, 0.25), 0.8),
    "deer_roar": (deer_roar, 0.85), "deer_bark": (deer_bark, 0.85), "deer_bleat": (deer_bleat, 0.75),
    "boar_grunt_1": (boar_grunt_1, 0.8), "boar_grunt_2": (boar_grunt_2, 0.8), "boar_snort": (boar_snort, 0.8),
    "boar_squeal": (boar_squeal, 0.75),
    "goat_bleat": (goat_bleat, 0.75), "goat_snort": (goat_snort, 0.75),
    "sheep_baa_1": (sheep_baa_1, 0.75), "sheep_baa_2": (sheep_baa_2, 0.75),
    "duck_quack": (duck_quack, 0.75), "duck_alarm": (duck_alarm, 0.8), "goose_honk": (goose_honk, 0.75),
    "goose_hiss": (goose_hiss, 0.7), "wings_flap": (wings_flap, 0.75),
    "grouse_call": (grouse_call, 0.75), "grouse_flush": (grouse_flush, 0.8),
    "hare_scream": (hare_scream, 0.75), "hare_thump": (hare_thump, 0.8),
    "beaver_slap": (beaver_slap, 0.85), "fish_splash": (fish_splash, 0.7),
    "run_hooves": (run_hooves, 0.75), "walk_hooves": (walk_hooves, 0.6), "run_paws": (run_paws, 0.7),
    "walk_paws": (walk_paws, 0.6), "run_hop": (run_hop, 0.7),
}


# No free CC0 recording found yet (2026-12-19; the fox yelp is recorded since 2026-12-24): these stay generated.
GENERATED = ["goat_snort", "hare_scream", "beaver_slap", "run_hop"]


if __name__ == "__main__":
    names = sys.argv[1:] or GENERATED
    for nm in names:
        fn, peak = SOUNDS[nm]
        write(nm, fn(), peak)
