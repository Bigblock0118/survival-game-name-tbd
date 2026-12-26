"""Original block-built mushroom assets; deterministic, game-native voxel cells.
Run from this directory or specify the game's checkout with --repo.
"""
import math, random, json, sys, os
from pathlib import Path
from collections import deque
ROOT = Path(__file__).resolve().parent
REPO = Path(os.environ.get("GAME_REPO", ROOT.parent / "moor_source"))
sys.path.insert(0, str(REPO / "tools/plants"))
from plants_voxel import Grid, _group
from far_sprites import render as far_render
from PIL import Image
SPECS = {
    'field_mushroom': ((3,5),.14,2000,.006,.045,.043),
    'death_cap': ((2,4),.16,2100,.006,.05,.082),
    'chanterelle': ((5,7),.13,2200,.006,.035,.028),
    'false_chanterelle': ((5,7),.13,2300,.006,.03,.033),
    'cep': ((2,3),.16,2400,.006,.06,.058),
    'fly_agaric': ((2,3),.18,2500,.006,.06,.093),
    'morel': ((3,4),.14,2600,.0045,.022,.034),
    'false_morel': ((2,4),.14,2700,.0045,.03,.030),
}
def mix(a,b,t):
    t=max(0,min(1,t))
    return tuple(round(x+(y-x)*t) for x,y in zip(a,b))
def tint(c,d):
    return tuple(max(0,min(255,round(x+d))) for x in c)
def circle(r, x0=0,z0=0):
    for x in range(math.floor(x0-r),math.ceil(x0+r)+1):
        for z in range(math.floor(z0-r),math.ceil(z0+r)+1):
            d=math.hypot(x-x0,z-z0)
            if d<=r+.14: yield x,z,d
def stem(g, cx,cz,h,r,kind, rng,lean):
    pale=(231,224,204); brown=(191,169,135)
    if kind in ('death_cap','fly_agaric'): pale=(246,243,229);brown=(214,207,184)
    if kind=='chanterelle':pale=(235,173,57);brown=(188,126,31)
    if kind=='false_chanterelle':pale=(224,125,42);brown=(143,78,29)
    if kind=='cep':pale=(232,216,184);brown=(188,165,129)
    for y in range(h+1):
        t=y/max(h,1); x0=cx+round(lean[0]*t);z0=cz+round(lean[1]*t)
        if kind=='cep': rr=r*(1.57-.68*t+.14*math.sin(t*math.pi))
        elif kind in ('death_cap','fly_agaric'):rr=r*(1+.65*max(0,1-t*4)-.19*t)
        elif kind=='chanterelle':rr=r*(.66+.50*t**2)
        elif kind=='false_chanterelle':rr=r*(.85+.23*t)
        else:rr=r*(1.09-.22*t)
        rr=max(.8,rr)
        for x,z,d in circle(rr,x0,z0):
            col=mix(pale,brown,.15+.22*(1-t))
            if kind=='cep' and d>rr-.8 and (x+z+2*y)%4==0:col=mix(col,brown,.42)
            col=tint(col,rng.choice([-4,-2,0,2,4]))
            g.c[x,y,z]=col
        if y:
            prev=(cx+round(lean[0]*(y-1)/max(h,1)),y,cz+round(lean[1]*(y-1)/max(h,1)))
            g.c.setdefault(prev,pale)
    return cx+lean[0],cz+lean[1]
def skirt(g,cx,cz,y,r,rng,kind):
    # Draped, broken-edged veil attached to the stem, not a floating disc.
    for x,z,d in circle(r,cx,cz):
        a=math.atan2(z-cz,x-cx);edge=r*(.91+.09*math.sin(5*a+1.6))
        if d>edge: continue
        yy=y-(1 if d>r*.66 else 0)
        if yy<0:continue
        col=tint((242,237,219) if kind=='field_mushroom' else (246,242,230),rng.randint(-7,4))
        g.c[x,yy,z]=col
        if d<r*.73:g.c[x,yy+1,z]=col
def volva(g,cx,cz,r,rng,kind):
    for y in range(max(2,round(r*.95))+1):
        rr=r*(.80+.19*math.sin(y/max(r,1)*2.4))
        for x,z,d in circle(rr,cx,cz):
            a=math.atan2(z-cz,x-cx)
            if d>rr*.54 and (y<2 or math.sin(a*3+1.2)+.24*y<1.24):
                g.c[x,y,z]=tint((241,235,219) if kind=='death_cap' else (235,229,215),rng.randint(-8,4))
def cap(g,cx,cz,h,r,kind,rng,young):
    phase=rng.uniform(0,math.tau)
    columns={}
    if kind=='field_mushroom': top=(246,237,218); center=(234,221,198); underside=(129,75,62) if not young else (188,117,109); dome=.48 if not young else .66; wave=.05
    elif kind=='death_cap':top=(210,209,155);center=(139,151,87);underside=(244,240,220);dome=.37 if not young else .61;wave=.05
    elif kind=='cep':top=(158,101,61);center=(115,69,42);underside=(221,211,153);dome=.65 if not young else .80;wave=.06
    elif kind=='fly_agaric':top=(224,68,35);center=(184,29,25);underside=(246,239,216);dome=.42 if not young else .63;wave=.05
    elif kind=='chanterelle':top=(247,191,63);center=(216,151,37);underside=(226,157,38);dome=0;wave=.17
    else:top=(239,139,43);center=(149,64,23);underside=(236,112,28);dome=0;wave=.045
    for x,z,d in circle(r*1.23,cx,cz):
        a=math.atan2(z-cz,x-cx)
        rad=r*(1+wave*(.67*math.cos(5*a+phase)+.33*math.sin(3*a-phase)))
        q=d/rad
        if q>1.025:continue
        if kind in ('chanterelle','false_chanterelle'):
            true=kind=='chanterelle'
            rise=(.35 if true else .23)*r
            # Depression and raised irregular lips; thick folds versus fine gill blades.
            mid=h+round(rise*q**1.65+(r*.13 if true else r*.035)*q**2*math.sin(5*a+phase))
            bottom=max(0,mid-1)
            t=mid+max(1,round((.12 if true else .10)*r*(1-.45*q)))
            n=8 if true else 16
            rib=math.cos(n*a+q*1.4+phase)>(.23 if true else .63)
            if rib and q>.33:bottom=max(0,bottom-1)
        else:
            bottom=h+round(max(0,q-.72)*r*.19)
            t=h+max(1,round(r*dome*max(0,1-q*q)**.55))
            if t<=bottom:t=bottom+1
            n=12 if kind=='field_mushroom' else 16
            rib=math.cos(n*a+phase+q*.9)>.43
            if rib and .34<q<.93 and kind!='cep':bottom-=1
        # Cut cap in vertical columns; exterior colours follow radial gradients.
        for y in range(max(0,bottom),t+1):
            if y==bottom:
                color=tint(underside, (10 if rib else -13) if kind!='cep' else rng.choice([-9,-4,0,5]))
                if kind=='field_mushroom' and q>.93: color=mix(color,(222,210,190),.48)
            elif kind=='cep' and y==bottom+1 and q>.72:
                color=(205,177,125)
            else:
                color=mix(center,top,q**(.58 if kind=='false_chanterelle' else 1.55))
                if kind=='field_mushroom':color=mix(center,top,.55+.45*q)
                if kind=='fly_agaric':color=mix(center,top,.24+.76*q**1.8)
                if kind=='cep':color=mix(center,top,.39+.61*q)
                color=tint(color,round(4*math.sin(x*.78+z*.64+phase))+rng.choice([-5,-2,0,2,5]))
            g.c[x,y,z]=color
        columns[x,z]=t
    if kind=='fly_agaric':
        # Raised angular veil fragments scattered in clusters, spaced irregularly.
        coords=list(columns);rng.shuffle(coords);selected=[]
        count=max(5,round(len(coords)*.12))
        for x,z in coords:
            if math.hypot(x-cx,z-cz)>r*.94 or any((x-a)**2+(z-b)**2<3.2 for a,b in selected):continue
            selected.append((x,z)); y=columns[x,z]
            g.c[x,y+1,z]=tint((245,238,218),rng.randint(-5,6))
            if rng.random()<.34:
                da,db=rng.choice([(1,0),(-1,0),(0,1),(0,-1)])
                if (x+da,z+db) in columns and abs(columns[x+da,z+db]-y)<=1:
                    yy=columns[x+da,z+db]
                    g.c[x+da,yy+1,z+db]=(238,231,214)
            if len(selected)>=count:break
def pitted_cap(g,cx,cz,h,r,hh,kind,rng):
    phase=rng.uniform(0,math.tau); false=kind=='false_morel'
    for j in range(hh+1):
        t=j/max(hh,1); y=h-1+j
        if false:
            rad=r*(.62+.43*math.sin(math.pi*(t*.90+.08)))*(1-.63*max(0,(t-.78)/.22))
        else: rad=r*(.79+.25*math.sin(math.pi*min(1,t*1.5)))*(1-.82*t**2.1)
        rad=max(.65,rad)
        for x,z,d in circle(rad*1.35,cx,cz):
            a=math.atan2(z-cz,x-cx)
            if false:
                # Broad meandering folds, asymmetrical rounded lobes and deep creases.
                lobe=.12*math.cos(3*a+phase+t*6)+.14*math.sin(5*a-phase+t*4.7)
                warp=math.sin(6*a+3.4*math.sin(t*7.2+phase)+phase)
                valley=warp<-.39 and .10<t<.94
                rr=max(.7,rad*(1+lobe)-(.83 if valley else 0))
                base=(151,65,42); bright=(175,83,52); dark=(83,34,24)
                if d>rr+.12:continue
                if d>rr-1.0:col=mix(dark,bright, .20 if valley else .62+.28*warp)
                else:col=base
            else:
                # Staggered alveoli patterned around the cap, actually recessed by a voxel.
                n=max(3,round(rad*1.7))
                ay=n*a/(math.tau)+(.45*(j//3)%1)+.12*math.sin(j*1.4+phase)
                vert=abs((ay+.5)%1-.5)
                cross=(j+(.60 if int(math.floor(ay))%2 else 0))%3.1
                ridge=vert<.17 or cross<.72 or cross>2.65
                rr=max(.7,rad-(0 if ridge else 1.04))
                if d>rr+.10:continue
                if d>rr-.95: col=(191,158,102) if ridge else (98,71,42)
                else:col=(134,104,63)
            g.c[x,y,z]=tint(col,rng.randint(-5,5))
def one(kind,scale,seed,young=False,cell=None):
    counts,spread,base_seed,v,R,H=SPECS[kind]
    v=cell or v; rng=random.Random(seed);g=Grid(v,seed)
    r=max(2.4,R*scale/v);h=max(3,round(H*scale/v))
    stemr={'field_mushroom':.011,'death_cap':.0095,'chanterelle':.009,'false_chanterelle':.0058,'cep':.016,'fly_agaric':.011,'morel':.011,'false_morel':.012}[kind]*scale/v
    lean=rng.choice([(-1,0),(1,0),(0,-1),(0,1),(0,0)])
    cx,cz=stem(g,0,0,h,stemr,kind,rng,lean)
    if kind in ('field_mushroom','death_cap','fly_agaric'):
        skirt(g,cx,cz,max(2,h-round((.015 if kind=='field_mushroom' else .021)*scale/v)),max(stemr+1,(.017 if kind=='field_mushroom' else .022)*scale/v),rng,kind)
    if kind in ('death_cap','fly_agaric'):volva(g,0,0,max(2.0,.020*scale/v),rng,kind)
    if kind in ('morel','false_morel'):
        pitted_cap(g,cx,cz,h,r,max(5,round((.065 if kind=='morel' else .045)*scale/v)),kind,rng)
    else: cap(g,cx,cz,h,r,kind,rng,young)
    # Keep only cells face-connected to a grounded cell. Repair diagonally separate
    # details only by bridging to the existing body, never by leaving floating cells.
    grounded={k for k in g.c if k[1]==0};q=deque(grounded)
    while q:
        k=q.popleft()
        for axis in range(3):
            for sign in (-1,1):
                p=list(k);p[axis]+=sign;p=tuple(p)
                if p in g.c and p not in grounded:grounded.add(p);q.append(p)
    missing=set(g.c)-grounded
    for k in missing: del g.c[k]
    return g
def group(kind,var):
    counts,spread,seed,v,R,H=SPECS[kind]
    layout=Grid(.008,seed+var)
    bodies=_group(layout,var,counts[var-1],spread)
    g=Grid(v,seed+var)
    for k,(pos,s) in enumerate(bodies):
        body=one(kind,s,seed*13+var*49+k,k!=0)
        ox,oz=round(pos[0]/v),round(pos[2]/v)
        for (x,y,z),c in body.c.items():g.c[x+ox,y,z+oz]=c
    return g
def cooked(col):
    r,g,b=col;m=(r+g+b)/765
    base=(112*(.5+.5*m),70*(.5+.5*m),36*(.5+.5*m))
    return tuple(round(a*.30+c*.70) for a,c in zip(col,base))
def item_cells(kind):
    body=one(kind,1,SPECS[kind][2]*13+49,False,.006 if kind not in ('morel','false_morel') else .0045)
    out={(-y,x,z):c for (x,y,z),c in body.c.items()}
    lo=min(k[1] for k in out)
    # Godot VoxelItems._boxes_mesh creates one surface per unique RGB colour.
    # Its 256-surface cap can be exceeded by granular shading on picked items.
    # Keep the exact approved voxel shape; consolidate only nearby RGB shades.
    coordinates=list(out)
    rgb=Image.new("RGB",(len(coordinates),1))
    rgb.putdata([out[k] for k in coordinates])
    pal=rgb.quantize(colors=32,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert("RGB")
    shades=list(pal.getdata())
    return {(k[0],k[1]-lo,k[2]):shades[i] for i,k in enumerate(coordinates)},body.v
def item_boxes(cells,v,cook=False):
    # Same dimensions and cooking scale conventions as the existing art pipeline.
    rows={}
    for (x,y,z),c in cells.items():rows.setdefault((y,z),[]).append((x,cooked(c) if cook else c))
    s=v*1.6*(.88 if cook else 1);yk=.85 if cook else 1
    boxes=[]
    for (y,z),xs in sorted(rows.items()):
        xs.sort();start,prev,col=xs[0][0],xs[0][0],xs[0][1]
        for x,c in xs[1:]+[(None,None)]:
            if x is not None and x==prev+1 and c==col:prev=x;continue
            boxes.append([start*s,y*s*yk,z*s,(prev+1)*s,(y+1)*s*yk,(z+1)*s,*col])
            if x is not None:start,prev,col=x,x,c
    cx=(min(b[0] for b in boxes)+max(b[3] for b in boxes))/2
    cz=(min(b[2] for b in boxes)+max(b[5] for b in boxes))/2
    return [[round(b[0]-cx,4),round(b[1],4),round(b[2]-cz,4),round(b[3]-cx,4),round(b[4],4),round(b[5]-cz,4),*b[6:]] for b in boxes]
def main():
    out=ROOT/'pack';out.mkdir(exist_ok=True)
    sprites=out/'assets/textures/entities';sprites.mkdir(parents=True,exist_ok=True)
    models={};frames={};singles={};items={}
    for kind in SPECS:
        for var in (1,2):
            m=group(kind,var).entry();key=f'plant.{kind}_fruiting_{var}';models[key]=m
            name=key.replace('.','_')
            img,frame=far_render(m);Image.fromarray(img,'RGBA').save(sprites/(name+'.png'));frames[name]=frame
        b=one(kind,1,SPECS[kind][2]*13+49);singles[kind]=b.entry()
        c,v=item_cells(kind)
        for cook in (False,True):items[kind+('_cooked' if cook else '')]=item_boxes(c,v,cook)
    for name,db in [('mushroom_voxel_models.json',models),('mushroom_voxel_items.json',items),('sprite_frames.json',frames)]:
        (out/name).write_text(json.dumps(db,separators=(',',':'))+'\n')
    (ROOT/'single_previews.json').write_text(json.dumps(singles,separators=(',',':')))
if __name__=='__main__':main()
