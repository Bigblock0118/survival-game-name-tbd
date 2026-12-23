"""Cut a clean call out of a field recording (animal sounds, 2026-12-19).

    python3 tools/audio/cut_recording.py SRC OUT.wav --len SECONDS [--start S]
        [--rank N] [--loop] [--hp HZ] [--lp HZ] [--denoise D] [--peak P] [--rms DB]
        [--fade S]

Needs numpy and ffmpeg (to decode the source). Band-limits the recording
(--hp / --lp), finds the --len seconds window with the most sound above the
recording's quiet floor (or takes --start; --rank 1, 2 take the next-best
windows), takes out steady background hiss with a spectral gate whose noise
profile is the quietest 0.4 s of the file (--denoise scales it, 0 = off),
trims quiet ends, fades (--fade seconds out, for long tails such as
thunder), and writes 22 050 Hz mono 16-bit WAV at --peak.
--loop keeps the whole window and cross-fades its tail into its head, for
seamless footstep loops. The sources and settings used for each file are
listed in assets/sounds/animals/SOURCES.md (thunder: assets/sounds/ambient/SOURCES.md)."""
import sys, subprocess, wave, argparse, numpy as np
R=22050
ap=argparse.ArgumentParser(); ap.add_argument("src"); ap.add_argument("out")
ap.add_argument("--len",type=float,default=2.0); ap.add_argument("--start",type=float,default=-1)
ap.add_argument("--loop",action="store_true"); ap.add_argument("--hp",type=float,default=80)
ap.add_argument("--lp",type=float,default=10000); ap.add_argument("--denoise",type=float,default=1.0)
ap.add_argument("--rank",type=int,default=0); ap.add_argument("--peak",type=float,default=0.8)
ap.add_argument("--trim",type=float,default=-40)
ap.add_argument("--rms",type=float,default=None)  # level by loudness (dBFS) instead of by peak (footstep swim strokes, 2026-12-21)
ap.add_argument("--fade",type=float,default=0.06)  # fade-out seconds (thunder's rolling tail, 2026-12-23)
a=ap.parse_args()
raw=subprocess.run(["ffmpeg","-v","quiet","-i",a.src,"-ac","1","-ar",str(R),"-f","f32le","-"],capture_output=True).stdout
x=np.frombuffer(raw,dtype=np.float32).astype(np.float64)
def bandlimit(x):
    S=np.fft.rfft(x); f=np.maximum(np.fft.rfftfreq(len(x),1/R),1)
    S=S/np.sqrt(1+(a.hp/f)**4)/np.sqrt(1+(f/a.lp)**8); return np.fft.irfft(S,len(x))
x=bandlimit(x)
hop=int(0.02*R); n=len(x)//hop
env=np.sqrt(np.array([np.mean(x[i*hop:(i+1)*hop]**2) for i in range(n)])+1e-12)
L=int(a.len/0.02)
if a.start>=0:
    s0=int(a.start/0.02)
else:
    floor=np.percentile(env,20)
    score=np.convolve(np.maximum(env-floor*1.5,0)**2,np.ones(L),"valid")
    picks=[]; sc=score.copy()
    for k in range(a.rank+1):
        i=int(np.argmax(sc)); picks.append(i); sc[max(0,i-L):i+L]=-1
    s0=picks[a.rank]
seg=x[s0*hop:(s0+L)*hop].copy()
# spectral gating with the quietest 0.4 s of the whole file as the noise profile
if a.denoise>0:
    win=1024; hp_=256; W=np.hanning(win)
    q=int(0.4/0.02); qi=int(np.argmin(np.convolve(env,np.ones(q),"valid")))
    nseg=x[qi*hop:qi*hop+q*hop]
    frames=[np.abs(np.fft.rfft(nseg[i:i+win]*W)) for i in range(0,len(nseg)-win,hp_)]
    prof=np.mean(frames,axis=0) if frames else np.zeros(win//2+1)
    out=np.zeros(len(seg)+win); norm=np.zeros(len(seg)+win)
    pad=np.concatenate([seg,np.zeros(win)])
    for i in range(0,len(seg),hp_):
        F=np.fft.rfft(pad[i:i+win]*W); mag=np.abs(F)
        g=np.clip((mag-a.denoise*prof*1.5)/(mag+1e-9),0.05,1.0)
        out[i:i+win]+=np.fft.irfft(F*g,win)*W; norm[i:i+win]+=W**2
    seg=(out/np.maximum(norm,1e-6))[:len(seg)]
if not a.loop:
    # trim quiet ends
    e=np.sqrt(np.convolve(seg**2,np.ones(hop)/hop,"same"))
    thr=e.max()*10**(a.trim/20); idx=np.where(e>thr)[0]
    if len(idx): seg=seg[max(0,idx[0]-int(0.03*R)):min(len(seg),idx[-1]+int(0.12*R))]
    m=int(0.01*R); seg[:m]*=np.linspace(0,1,m); m=min(int(a.fade*R),len(seg)); seg[-m:]*=np.linspace(1,0,m)**2 if a.fade>0.06 else np.linspace(1,0,m)
else:
    # seamless: crossfade the tail into the head
    m=int(0.3*R); head=seg[:m].copy(); tail=seg[-m:].copy()
    t=np.linspace(0,1,m); seg=seg[:-m].copy(); seg[:m]=head*np.sqrt(t)+tail*np.sqrt(1-t)
if a.rms is None: seg=seg/np.max(np.abs(seg))*a.peak
else:
    seg=seg*(10**(a.rms/20)/np.sqrt(np.mean(seg**2))); seg=seg*min(1.0,a.peak/np.max(np.abs(seg)))
with wave.open(a.out,"wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((seg*32767).astype("<i2").tobytes())
print(f"{a.out.split('/')[-1]:22} {len(seg)/R:5.2f}s from {s0*0.02:6.2f}s of {len(x)/R:6.1f}s")
