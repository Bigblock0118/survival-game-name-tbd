"""Seamless 64 px native block art for granite moor: heath, peat, cut peat.
Replace only the seven named ground textures after approval. Original,
procedural art; no photo pixels incorporated. Flat colour, restrained detail.
Usage: python moor_ground_art.py BLOCK_DIR OUT_DIR
"""
from pathlib import Path
import sys, math
import numpy as np
from PIL import Image
N=64
SRC=Path(sys.argv[1]); OUT=Path(sys.argv[2]) if len(sys.argv)>2 else SRC;OUT.mkdir(parents=True,exist_ok=True)
def R(seed):return np.random.default_rng(seed)
def C(x): return np.array(x,np.float32)
def band(seed,lo,hi,sx=1,sy=1):
    r=R(seed)
    a=r.normal(0,1,(N,N))
    ky=np.fft.fftfreq(N)[:,None]*N*sy;kx=np.fft.fftfreq(N)[None,:]*N*sx
    k=np.hypot(kx,ky);f=np.fft.fft2(a)
    f[(k<lo)|(k>hi)]=0
    a=np.fft.ifft2(f).real
    return ((a-a.mean())/max(a.std(),1e-6)).astype(np.float32)
def smooth(v,low,high):
    x=np.clip((v-low)/(high-low),0,1)
    return x*x*(3-2*x)
def mix(a,b,w):return a+(C(b)-a)*w[...,None]
def read(name):return np.asarray(Image.open(SRC/(name+'.png')).convert('RGB'),np.float32)
def save(name,a):
    p=OUT/(name+'.png')
    Image.fromarray(np.clip(np.rint(a),0,255).astype(np.uint8),'RGB').save(p)
    assert Image.open(p).size==(N,N)
def pix(a,x,y,c,alpha=1):
    a[y%N,x%N]=(1-alpha)*a[y%N,x%N]+alpha*C(c)
def stroke(a,x,y,l,ang,c,alpha=.6):
    for step in range(l):
        dx=round(math.cos(ang)*step);dy=round(math.sin(ang)*step)
        pix(a,x+dx,y+dy,c,alpha)
def heath_top(v):
    seed=802+13*v
    a=np.zeros((N,N,3),np.float32)+C((86,82,54))
    low=band(seed,1,4); mid=band(seed+1,4,10); detail=band(seed+2,9,26)
    moss=smooth(low+.31*mid,-.35,.96)
    dry=smooth(band(seed+3,2,6)+.24*mid,-.12,1.18)
    soil=smooth(band(seed+4,3,8),.65,1.55)
    a=mix(a,(72,92,49),moss*.81)
    a=mix(a,(108,94,57),dry*.82*(1-moss*.55))
    a=mix(a,(70,61,44),soil*.67)
    # Keep the old grass drawing's scale and fine, block-friendly structure.
    lum=read(f'grass_top_{v}').mean(axis=2)
    lum=(lum-lum.mean())/max(lum.std(),1e-6)
    a+=((.86*lum+detail*.62+mid*.30)*4.7)[...,None]
    r=R(seed+12)
    # Short, subtle straw and dark wiry strokes in organic patches.
    for i in range(285):
        x,y=map(int,r.integers(0,N,2)); k=dry[y,x]
        if r.random()<moss[y,x]*.70:
            color=[(79,97,54),(87,103,60),(67,82,46)][int(r.integers(0,3))]
        elif k>.38:
            color=[(113,102,69),(121,109,74),(96,83,55)][int(r.integers(0,3))]
        else:
            color=[(92,83,56),(66,63,45),(104,91,62)][int(r.integers(0,3))]
        stroke(a,x,y,int(r.integers(1,4)),float(r.uniform(0,math.tau)),color,float(r.uniform(.32,.63)))
    # Small granite chips (grey-tan), only a few; no chunky white stones.
    for i in range(21):
        x,y=map(int,r.integers(0,N,2));col=[(119,116,95),(107,105,88),(131,126,106)][int(r.integers(0,3))]
        pix(a,x,y,col,.72)
        if i%3==0:pix(a,x+1,y,col,.55)
    return a

def heath_side():
    # Compatible grass-side top interface, now with a shallow fibrous brown
    # organic layer transitioning into the original mineral dirt underneath.
    a=read('grass_side').copy()
    grass=heath_top(1); gmask=(a[...,1]>a[...,0]*1.04)&(a[...,1]>a[...,2]*1.2)
    y=np.arange(N)[:,None]; x=np.arange(N)[None,:]; organic=np.zeros((N,N),np.float32)
    for j in range(N):
        top=np.flatnonzero(gmask[:,j])
        edge=int(top.max()) if top.size else 10
        organic[:,j]=np.exp(-np.maximum(0,np.arange(N)-edge)**2/19.0)*~gmask[:,j]
    mineral=a*.62+C((93,79,61))*.38
    mineral=mix(mineral,(75,66,50),np.clip(organic*.67,0,1))
    mineral+= (band(381,8,28)*2.2)[...,None]
    moss=grass[(y+7)%N,(x+3)%N]
    result=np.where(gmask[...,None],moss,mineral)
    r=R(803)
    for i in range(50):
        xx=int(r.integers(0,N)); yy=int(r.integers(8,29))
        if organic[yy,xx]>.2:
            stroke(result,xx,yy,int(r.integers(2,4)),float(r.uniform(.9,1.9)),(91,82,52),.45)
    return result

def peat_surface(seed):
    # Dark organic soil with compressed clumps, shallow hollows and broken
    # tan fibre specks. No shiny highlights baked into albedo.
    a=np.zeros((N,N,3),np.float32)+C((57,43,31))
    low=band(seed,1,4);mid=band(seed+1,4,10);fine=band(seed+2,11,29)
    a=mix(a,(33,29,23),smooth(low*.65+.60*mid,.02,1.3)*.51)
    a=mix(a,(83,61,41),smooth(-low*.68+.62*mid,-.1,1.3)*.48)
    a+=((fine*2.8+mid*2.8))[...,None]
    r=R(seed+9)
    for i in range(145):
        x,y=map(int,r.integers(0,N,2))
        c=[(84,66,44),(109,84,53),(76,60,40),(46,37,28)][int(r.integers(0,4))]
        stroke(a,x,y,int(r.integers(1,5)),float(r.uniform(0,math.tau)),c,float(r.uniform(.24,.51)))
    # Sparse minute olive moss on wetter surface, not red noise.
    patch=band(seed+3,2,6)
    for i in range(110):
        x,y=map(int,r.integers(0,N,2))
        if patch[y,x]>.75 and r.random()<.56:
            pix(a,x,y,(71,79,43),.60)
            if i%4==0:pix(a,x+1,y,(83,87,49),.50)
    return a

def peat_side():
    seed=976
    a=np.zeros((N,N,3),np.float32)+C((56,42,31))
    # Periodic, irregular fine peat layers with minor cross-fibres.
    layer=band(seed,2,13,sx=.12);soft=band(seed+1,2,8,sx=.33)
    a=mix(a,(35,29,23),smooth(layer+.3*soft,-.1,1.10)*.76)
    a=mix(a,(83,64,44),smooth(-layer+.50*soft,.03,1.2)*.57)
    a+=(band(seed+2,10,30)*2.5)[...,None]
    r=R(seed+3)
    for i in range(155):
        x,y=map(int,r.integers(0,N,2))
        col=[(96,78,52),(77,62,43),(113,90,60),(44,34,26)][int(r.integers(0,4))]
        stroke(a,x,y,int(r.integers(2,7)),float(r.uniform(-.24,.24)+(math.pi if i%2 else 0)),col,float(r.uniform(.20,.48)))
    return a

def cut_peat():
    a=peat_surface(1051)*.94
    # Keep cut turves readable as an existing cut block; 16-pixel courses,
    # staggered grooves, exact wrapping at the tile edge.
    for row in range(4):
        y=row*16
        a[y,:]*=.62;a[(y+1)%N,:]*=.83
        offset=0 if row%2==0 else 8
        for x in range(offset,N,16):
            a[y:y+16,x]*=.64
            a[y:y+16,(x+1)%N]*=.87
    return a
def aligned_variants(top_a,top_b):
    # The two variants use a shared seamless border neighbourhood; interior
    # patterns differ. This prevents hard rectangular boundaries when mixed.
    y,x=np.indices((N,N))
    edge=np.minimum(np.minimum(x,N-1-x),np.minimum(y,N-1-y))
    w=smooth(edge.astype(np.float32),2.,11.)
    return top_a,mix(top_a,top_b,w)
for name,(a,b) in [('heath',aligned_variants(heath_top(1),heath_top(2))),
                   ('peat',aligned_variants(peat_surface(917),peat_surface(934)))]:
    save(name+'_top_1',a)
    save(name+'_top_2',b)
save('heath_side',heath_side())
save('peat_side',peat_side())
save('cut_peat',cut_peat())
