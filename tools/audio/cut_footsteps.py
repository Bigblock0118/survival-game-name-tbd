"""Cut single footsteps out of a walking recording (footsteps, 2026-12-21).

    python3 tools/audio/cut_footsteps.py SRC OUT_PREFIX --count 3
        [--len 0.45] [--hp 60] [--lp 9000] [--denoise 1.0] [--peak 0.8]
        [--min-gap 0.35] [--skip N] [--rms DB]

Needs numpy and ffmpeg (to decode the source). Like `cut_recording.py`, it
band-limits the recording and takes out steady background hiss with a spectral
gate (noise profile: the quietest 0.4 s). It then finds the footfalls (sudden
rises of the sound's level at least --min-gap seconds apart), keeps the ones
whose --len seconds are not broken into by the next footfall, ranks them by how
clearly they stand out from the sound around them, and writes the best --count
to OUT_PREFIX_1.wav, OUT_PREFIX_2.wav ... (22 050 Hz mono 16-bit WAV, each
levelled to --rms dBFS over the whole file (peak at most --peak), faded in and out). --skip N leaves out the N best first.
A source that is already one step (a few tenths of a second) gives one file.
The sources and settings used for each file are listed in
assets/sounds/footsteps/SOURCES.md."""
import sys, subprocess, wave, argparse, numpy as np
R = 22050
ap = argparse.ArgumentParser()
ap.add_argument("src"); ap.add_argument("out")
ap.add_argument("--count", type=int, default=3); ap.add_argument("--len", type=float, default=0.45)
ap.add_argument("--hp", type=float, default=60); ap.add_argument("--lp", type=float, default=9000)
ap.add_argument("--denoise", type=float, default=1.0); ap.add_argument("--peak", type=float, default=0.8)
ap.add_argument("--rms", type=float, default=-21.0)
ap.add_argument("--min-gap", type=float, default=0.35); ap.add_argument("--skip", type=int, default=0)
ap.add_argument("--start", type=float, default=0.0); ap.add_argument("--end", type=float, default=-1.0)
a = ap.parse_args()
raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", a.src, "-ac", "1", "-ar", str(R), "-f", "f32le", "-"],
                     capture_output=True).stdout
x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)
x = x[int(a.start * R):(int(a.end * R) if a.end > 0 else None)]
S = np.fft.rfft(x); f = np.maximum(np.fft.rfftfreq(len(x), 1 / R), 1)
S = S / np.sqrt(1 + (a.hp / f) ** 4) / np.sqrt(1 + (f / a.lp) ** 8)
x = np.fft.irfft(S, len(x))
hop = int(0.005 * R)
n = len(x) // hop
env = np.sqrt(np.array([np.mean(x[i * hop:(i + 1) * hop] ** 2) for i in range(n)]) + 1e-12)
db = 20 * np.log10(env + 1e-9)
db = np.maximum(db, db.max() - 60)  # digital silence is not a step
# onset strength: rise of the level over the last 50 ms
k = 10
flux = np.zeros(n)
flux[k:] = db[k:] - np.minimum.reduce([db[i:n - k + i] for i in range(0, k)]) if n > k else 0
cand = []
gap = int(a.min_gap / 0.005)
order = np.argsort(-flux)
taken = np.zeros(n, bool)
for i in order:
    if flux[i] < 8 or taken[max(0, i - gap):i + gap].any():
        continue
    taken[i] = True
    cand.append(i)
cand.sort()
L = int(a.len * R)
steps = []
for j, i in enumerate(cand):
    # start of the rise: walk back to where the level was lowest in the last 60 ms
    s = max(0, i - 8)
    b = (s) * hop
    if b + L > len(x):
        continue
    nxt = cand[j + 1] * hop if j + 1 < len(cand) else len(x)
    if nxt - b < L * 0.9:  # next footfall breaks in
        continue
    seg = x[b:b + L]
    prom = flux[i] + (np.max(np.abs(seg)) / (np.median(np.abs(x[max(0, b - 2 * R):b + 2 * R])) + 0.003)) * 0.1
    steps.append((prom, b))
if not steps:
    # a source that is already a single step
    steps = [(1.0, 0)]
    L = min(L, len(x))
steps.sort(reverse=True)
steps = steps[a.skip:a.skip + a.count]
steps.sort(key=lambda t: t[1])
# spectral gate profile from the quietest 0.4 s of the whole file
prof = None
if a.denoise > 0 and len(x) > 2 * R:
    win = 1024; hp_ = 256; W = np.hanning(win)
    q = int(0.4 / 0.005)
    qi = int(np.argmin(np.convolve(env, np.ones(q), "valid")))
    nseg = x[qi * hop:qi * hop + q * hop]
    frames = [np.abs(np.fft.rfft(nseg[i:i + win] * W)) for i in range(0, len(nseg) - win, hp_)]
    prof = np.mean(frames, axis=0) if frames else None
def gate(seg):
    win = 1024; hp_ = 256; W = np.hanning(win)
    out = np.zeros(len(seg) + win); norm = np.zeros(len(seg) + win)
    pad = np.concatenate([seg, np.zeros(win)])
    for i in range(0, len(seg), hp_):
        F = np.fft.rfft(pad[i:i + win] * W); mag = np.abs(F)
        g = np.clip((mag - a.denoise * prof * 1.5) / (mag + 1e-9), 0.05, 1.0)
        out[i:i + win] += np.fft.irfft(F * g, win) * W; norm[i:i + win] += W ** 2
    return (out / np.maximum(norm, 1e-6))[:len(seg)]
for n_, (p, b) in enumerate(steps, 1):
    seg = x[b:b + L].copy()
    if prof is not None:
        seg = gate(seg)
    m = int(0.004 * R); seg[:m] *= np.linspace(0, 1, m)
    m = int(0.12 * R); seg[-m:] *= np.linspace(1, 0, m)
    # level by the loudness of the whole file (its rms), the peak capped at --peak, so a
    # long wash of snow is not as loud at its peak as a single knock of wood
    seg = seg * (10 ** (a.rms / 20) / np.sqrt(np.mean(seg ** 2)))
    seg = seg * min(1.0, a.peak / np.max(np.abs(seg)))
    path = f"{a.out}_{n_}.wav"
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((seg * 32767).astype("<i2").tobytes())
    print(f"{path.split('/')[-1]:18} {len(seg) / R:4.2f}s at {(b / R) + a.start:7.2f}s (rise {p:4.1f} dB) of {len(x) / R:6.1f}s")
