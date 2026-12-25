"""Reference-based fen and bog voxel models for PR 556.

The game uses metres, Y-up and RGB cells. The five functions return the same
Grid interface as plants_voxel.py. Only these five plant families are changed.
"""
import math
from collections import deque
from plants_voxel import Grid, dirv, ring

# Subtle, grouped colour variation: readable at game scale (no rainbow noise).
def rgb(*s):
    return [tuple(bytes.fromhex(c)) for c in s]

def add(p, d, l):
    return tuple(p[i]+d[i]*l for i in range(3))

def mix(p,q,t):
    return tuple(p[i]+(q[i]-p[i])*t for i in range(3))

def cell(g,p):
    return (g.i(p[0]),max(0,g.i(p[1])),g.i(p[2]))

def center(g,k):
    return tuple((x+.5)*g.v for x in k)

def put(g,k,c,keep=False):
    if not keep or k not in g.c:
        g.c[k]=c

def link(g,p,q,cols,radius=0,keep=False):
    """Face-connected staircase, not merely diagonally touching cubes."""
    a=list(cell(g,p)); b=cell(g,q)
    start=tuple(a)
    n=sum(abs(b[i]-a[i]) for i in range(3))
    for j in range(n+1):
        k=tuple(a)
        col=g.pick(cols)
        put(g,k,col,keep)
        if radius:
            for i in range(-radius,radius+1):
                for z in range(-radius,radius+1):
                    if i*i+z*z<=radius*radius:
                        put(g,(k[0]+i,k[1],k[2]+z),col,keep)
        if k==b: break
        # Choose the coordinate with greatest discrepancy from ideal line.
        target=mix(start,b,min(1,(j+1)/max(1,n)))
        candidates=[i for i in range(3) if a[i]!=b[i]]
        ix=max(candidates,key=lambda i:abs(target[i]-a[i]))
        a[ix]+=1 if b[ix]>a[ix] else -1
    return q

def path(g,pts,cols,radius=0,keep=False):
    for p,q in zip(pts,pts[1:]): link(g,p,q,cols,radius,keep)
    return pts[-1]

def bow(g,p,a,length,pitch,drop,cols,steps=8,radius=0):
    d=dirv(a,pitch)
    pts=[(p[0]+d[0]*length*t, p[1]+d[1]*length*t-drop*t*t,p[2]+d[2]*length*t) for t in (i/steps for i in range(steps+1))]
    path(g,pts,cols,radius)
    return pts

def leaf(g,p,a,length,width,pitch,drop,cols,shape='oval',rib=None):
    """A single block-thick connected leaf with a central vein and stepped margins."""
    d=dirv(a,pitch)
    side=(-math.sin(a),0,math.cos(a))
    n=max(3,math.ceil(length/g.v*1.5))
    last=p
    for i in range(n+1):
        t=i/n
        mid=(p[0]+d[0]*length*t,p[1]+d[1]*length*t-drop*t*t,p[2]+d[2]*length*t)
        if shape=='oblong':
            profile=math.sin(math.pi*t)**.55*(.65+.45*t)
        elif shape=='strap':
            profile=(.8+.2*t) if t<.7 else (1-t)/.3
        else:
            profile=math.sin(math.pi*t)**.68
        link(g,last,mid,rib or cols)
        for sign in (-1,1):
            end=add(mid,side,sign*width*.5*profile)
            link(g,mid,end,cols)
        if rib: put(g,cell(g,mid),g.pick(rib))
        last=mid
    return last

def berry(g,p,r,cols):
    k=cell(g,p)
    for x in range(-r,r+1):
        for y in range(-r,r+1):
            for z in range(-r,r+1):
                if x*x+y*y+z*z<=r*r+.5 and k[1]+y>=0:
                    put(g,(k[0]+x,k[1]+y,k[2]+z),g.pick(cols))

CR_W=rgb('855340','754937','98604a')
CR_L=rgb('41684a','527b4c','476d46','3a593c')
CR_NEW=rgb('688b4d','547c44','759757')
CR_WIN=rgb('80554e','70463e','765744','536747')
CR_PINK=rgb('e89cb9','d885ad','f3b9cb')
CR_BERRY=rgb('b52f3b','c83d48','d64a52','962630')

def cranberry(stage,var):
    g=Grid(.016,37712+var)
    young=stage=='young'
    n=4 if young else 8
    reach=.145 if young else .29
    for j,a in enumerate(ring(g,n,1.3)):
        p=(0,.012,0)
        length=reach*g.r.uniform(.72,1.18)
        segs=5 if young else 8
        # Each trailing stem wanders; avoid radial symmetry.
        for i in range(segs):
            a+=g.r.uniform(-.45,.45)
            q=add(p,dirv(a,.0),length/segs)
            q=(q[0],g.r.uniform(.014,.048),q[2])
            link(g,p,q,CR_W)
            if i>0:
                leaf_angle=a+(-1 if (i+j)%2 else 1)*g.r.uniform(.8,1.45)
                l=g.r.uniform(.031,.05)*(.85 if young else 1)
                leaf(g,q,leaf_angle,l,l*.57,.14,.003,CR_WIN if stage=='dormant' else (CR_NEW if i>=segs-2 else CR_L))
            if i>=2 and stage=='flowering' and (i+j)%4==0:
                h=g.r.uniform(.071,.102)
                stem=add(q,dirv(a+1.5,1.21),h)
                link(g,q,stem,CR_W)
                # The small corolla hangs from a hooked stalk; reflexed petals point back/up.
                heart=(stem[0]+.012,stem[1]-.016,stem[2])
                link(g,stem,heart,CR_W)
                put(g,cell(g,heart),(183,86,100))
                for aa in (a,a+math.pi/2,a+math.pi,a-math.pi/2):
                    pet=add(heart,dirv(aa,.47),.029)
                    link(g,heart,pet,CR_PINK)
            if i>=2 and stage in ('fruiting','dormant') and (i+j*2)% (3 if stage=='fruiting' else 5)==0:
                b=add(q,dirv(a+1.40,.10),.033)
                b=(b[0],max(.027,b[1]),b[2])
                link(g,q,b,CR_W)
                berry(g,b,1,CR_BERRY)
                k=cell(g,b); put(g,(k[0],k[1]+1,k[2]),(141,48,48))
            p=q
    return g

MY_W=rgb('87604c','764f40','98674d','6d4d3d')
MY_L=rgb('6e845c','81966d','718b64','5d7551')
MY_N=rgb('94a679','869b72','a0ad7d')
MY_CAT=rgb('aa733b','c78b47','d2a257','94602d')
MY_BUD=rgb('97643d','b17b50')

def bog_myrtle(stage,var):
    g=Grid(.025,19351+var)
    young=stage=='young'
    growth=.48 if young else 1.
    n=5 if young else 8
    # A woody central crown with red-brown wands and uneven open canopy.
    berry(g,(0,.018,0),1,MY_W)
    shoots=[]
    for j,a in enumerate(ring(g,n,1.2)):
        base=(math.cos(a)*g.r.uniform(.035,.105),0,math.sin(a)*g.r.uniform(.035,.105))
        link(g,(0,.025,0),base,MY_W)
        h=g.r.uniform(.66,1.02)*growth
        pts=bow(g,base,a,h,g.r.uniform(.88,1.38),h*.025,MY_W,12)
        shoots.append((pts,a))
        for ix in ([6,9] if young else [4,6,8,10]):
            p=pts[ix]
            ya=a+(-1 if ix%4==0 else 1)*g.r.uniform(.75,1.55)
            l=(1-ix/14)*h*g.r.uniform(.42,.67)
            sub=bow(g,p,ya,l,g.r.uniform(.64,1.13),l*.055,MY_W,7)
            shoots.append((sub,ya))
            if not young and ix in (4,8):
                spr=bow(g,sub[4],ya+g.r.choice([-1,1])*1.2,l*.48,1.0,.015,MY_W,5)
                shoots.append((spr,ya+1.2))
    for k,(pts,aa) in enumerate(shoots):
        for i,p in enumerate(pts):
            t=i/(len(pts)-1)
            if t<.28 or i%2==0 and len(pts)>8: continue
            a=aa+i*2.399
            if stage in ('young','mature'):
                l=g.r.uniform(.069,.115)*(.84 if young else 1)
                # Myrica's leaves are narrower at the petiole, wider near the tip.
                leaf(g,p,a,l,l*.38,g.r.uniform(.22,.63),.009,MY_N if t>.82 else MY_L,'oblong')
            elif stage=='flowering' and t>.60 and (i+k)%2==0:
                st=add(p,dirv(a,.05),.027)
                link(g,p,st,MY_W)
                tip=add(st,dirv(a,1.18),g.r.uniform(.055,.085))
                link(g,st,tip,MY_CAT)
                p2=add(mix(st,tip,.53),dirv(a+.8,0),.019)
                link(g,mix(st,tip,.53),p2,MY_CAT)
            elif stage=='dormant' and t>.53 and i%2:
                bud=add(p,dirv(a,.78),.029)
                link(g,p,bud,MY_BUD)
    return g

BE_ST=rgb('66884d','779b5c','5b7945')
BE_L=rgb('5b914c','6c9f54','80a95c','56884a')
BE_V=rgb('91ae6a','7da158')
BE_WHITE=rgb('f2edde','e6e8d9','f9f3eb')
BE_PINK=rgb('d5a1ad','e6b2bd','c68fa1')
BE_DEAD=rgb('806747','98784e','6e593c')

def bogbean(stage,var):
    g=Grid(.020,28665+var)
    young=stage=='young'
    count=3 if young else 6
    root=(0,.01,0)
    if stage=='dormant':
        for a in ring(g,6):
            base=add(root,dirv(a,0),g.r.uniform(.06,.16))
            link(g,root,base,BE_DEAD)
            bow(g,base,a,g.r.uniform(.08,.18),g.r.uniform(.50,1.0),.045,BE_DEAD,5)
        return g
    for a in ring(g,count,1.7):
        base=add(root,dirv(a,0),g.r.uniform(.035,.13))
        link(g,root,base,BE_ST)
        h=g.r.uniform(.17,.32)*(.67 if young else 1)
        stalk=bow(g,base,a,h,g.r.uniform(1.10,1.42),.007,BE_ST,9)[-1]
        l=g.r.uniform(.115,.165)*(.76 if young else 1)
        # Three distinct leaflets on a single petiole junction.
        for off in (-1.95,0,1.95):
            p=add(stalk,dirv(a+off,.04),.035)
            link(g,stalk,p,BE_ST)
            leaf(g,p,a+off,l*(1 if off==0 else .9),l*.58,.14,.017,BE_L,'oval',BE_V)
    if stage=='flowering':
        for k,a in enumerate(ring(g,var+1,1.0)):
            base=add(root,dirv(a,0),.045)
            link(g,root,base,BE_ST)
            h=g.r.uniform(.47,.59)
            pts=bow(g,base,a,h,1.43,.002,BE_ST,20)
            for j,p in enumerate(pts[-8:]):
                aa=a+j*2.4
                neck=add(p,dirv(aa,.06),.026 if j>4 else .045)
                link(g,p,neck,BE_ST)
                if j>=5:
                    berry(g,neck,1,BE_PINK)
                    continue
                # Five connected white petal rays with pink backs.
                put(g,cell(g,neck),g.pick(BE_PINK))
                for z in range(5):
                    da=aa+z*math.tau/5
                    end=add(neck,dirv(da,.26),.035)
                    link(g,neck,end,BE_WHITE)
                    end2=add(end,dirv(da+1.25,.28),.012)
                    link(g,end,end2,BE_WHITE)
    return g

SE_G=rgb('809b4a','92aa58','68873e','7a9846')
SE_T=rgb('abbb69','97ad5c','8fa655')
SE_OLD=rgb('b29a60','bba66e','947e4b','a58e58')
SE_F=rgb('766344','654f37','887451','725b3a')
SE_SPIKE=rgb('71533b','8c6844','a17e4e')

def sedge(stage,var):
    g=Grid(.022,4723+var)
    young=stage=='young'
    dead=stage=='dormant'
    foot=.04 if young else g.r.uniform(.16,.22)
    rad=.065 if young else .125
    # Dark tussock stool, irregular fibrous base.
    for y in range(int(foot/g.v)+1):
        t=y*g.v/foot
        r=rad*(1.05-.30*t)
        for x in range(-int(rad/g.v)-1,int(rad/g.v)+2):
            for z in range(-int(rad/g.v)-1,int(rad/g.v)+2):
                if math.hypot(x,z)*g.v<=r*(1+.08*math.sin(1.9*x+z)):
                    put(g,(x,y,z),g.pick(SE_F))
    for a in ring(g,8 if young else 19,1.2):
        root=(math.cos(a)*rad*.72,foot,math.sin(a)*rad*.72)
        bow(g,root,a,g.r.uniform(.17,.29)*(.65 if young else 1),g.r.uniform(.05,.45),g.r.uniform(.10,.19),SE_OLD,10)
    groups=[(10 if young else 22,.70,1.09,.43,.68),(7 if young else 15,1.14,1.45,.15,.34)]
    for count,p0,p1,d0,d1 in groups:
        for a in ring(g,count,1.7):
            q=(math.cos(a)*rad*g.r.uniform(.05,.65),foot,math.sin(a)*rad*g.r.uniform(.05,.65))
            link(g,(0,foot,0),q,SE_F)
            l=g.r.uniform(.47,.76)*(.53 if young else 1)
            pitch=g.r.uniform(p0,p1)
            drop=l*g.r.uniform(d0,d1)
            if dead: pitch-=.20; drop+=.06
            pts=bow(g,q,a,l,pitch,drop,SE_OLD if dead else SE_G,13)
            if not dead:
                for p in pts[-4:]:
                    put(g,cell(g,p),g.pick(SE_T))
    if stage=='flowering':
        for a in ring(g,4+var,1.2):
            base=(math.cos(a)*.032,foot,math.sin(a)*.032)
            link(g,(0,foot,0),base,SE_F)
            pts=bow(g,base,a,g.r.uniform(.59,.78),g.r.uniform(1.17,1.43),.018,SE_G,16)
            for i in (11,14,16):
                p=pts[i]; q=add(p,dirv(a+.5,1.24),g.r.uniform(.045,.083))
                link(g,p,q,SE_SPIKE)
                berry(g,mix(p,q,.55),1,SE_SPIKE)
    return g

SN_W=rgb('a39d91','b5b0a4','8f8b82','c4bfb1')
SN_D=rgb('6c6256','7d7466','594f45')
SN_B=rgb('79604b','8d7460','9a7d61')
SN_END=rgb('b5a18a','c5af94','9e896f')
SN_L=rgb('89917a','a1a58a')

def bog_pine_snag(stage,var):
    g=Grid(.066,6067+var)
    h=3.6+.53*var
    a=g.r.uniform(0,math.tau)
    lean=.46+.09*var
    def axis(t):
        return (math.cos(a)*lean*t*t+.065*math.sin(8*t),h*t,math.sin(a)*lean*t*t+.056*math.sin(5*t))
    # Tapered asymmetric column with vertical wood grain and residual bark.
    N=math.ceil(h/g.v)
    for yy in range(N+1):
        t=yy/N
        c=axis(t)
        k=cell(g,c)
        radius=(.185*(1-t)**.75+.040)
        if t<.08: radius+=.055*(1-t/.08)
        rr=math.ceil(radius/g.v)
        for x in range(-rr,rr+1):
            for z in range(-rr,rr+1):
                phase=math.atan2(z,x)
                r=radius*(1+.12*math.sin(3*phase+1.1))
                if math.hypot(x,z)*g.v<=r:
                    v=math.sin(phase*4.1+t*2.0)+.45*math.sin(phase*7.0-t*2)
                    palette=SN_B if t<.23 and v<.45 else SN_D if v<-.72 else SN_W
                    if t<.55 and v>.45 and math.sin(17*t+phase*2)> .7:palette=SN_L
                    put(g,(k[0]+x,k[1],k[2]+z),g.pick(palette))
    # Continuous core ensures a solid trunk through horizontal voxel steps.
    path(g,[axis(i/N) for i in range(N+1)],SN_W,keep=True)
    # Foot roots taper into bog surface, no foliage.
    for r in ring(g,4,1.3):
        start=axis(.045)
        mid=add(start,dirv(r,-.10),.25)
        q=(mid[0]+math.cos(r)*.10,0,mid[2]+math.sin(r)*.10)
        link(g,start,mid,SN_B,1);link(g,mid,q,SN_B)
    # Whorls of broken crooked branches, asymmetric survivor limbs and forks.
    for i,(t,az,l) in enumerate([
        (.22,a+2.0,.42),(.31,a-1.9,.72),(.39,a+.7,.83),(.43,a+3.0,.54),
        (.54,a-1.1,1.04),(.59,a+1.7,.72),(.67,a+3.65,.59),(.76,a+.3,.65),
        (.82,a-1.6,.42),(.90,a+2.2,.29)]):
        if var==2 and i in (1,4,7): continue
        p=axis(t+g.r.uniform(-.023,.025)); l*=g.r.uniform(.7,1.12)
        q=add(p,dirv(az,.29),l*.33)
        r=add(q,dirv(az+g.r.uniform(-.23,.23),-.11),l*.39)
        tip=add(r,dirv(az+g.r.uniform(-.45,.45),.45 if i%3 else -.13),l*.28)
        link(g,p,q,SN_W,1 if l>.70 else 0)
        path(g,[q,r,tip],SN_W)
        put(g,cell(g,tip),g.pick(SN_END))
        if l>.55 and (i%2 or var==2):
            b=add(r,dirv(az+g.r.choice([-1,1])*.83,.70),l*.36)
            link(g,r,b,SN_W);put(g,cell(g,b),g.pick(SN_END))
    if var==2:
        anchor=axis(.71)
        fork=add(anchor,dirv(a+2.0,.77),.64)
        elbow=add(fork,dirv(a+2.4,1.31),.44)
        link(g,anchor,fork,SN_W,1);link(g,fork,elbow,SN_W);put(g,cell(g,elbow),g.pick(SN_END))
    top=axis(1)
    for i in range(3):
        p=add(top,dirv(a+i*2.3,.03),g.v*.72)
        link(g,top,p,SN_END)
        q=add(p,dirv(a+i*2.3,1.12),g.r.uniform(.09,.23))
        link(g,p,q,SN_W)
    return g

SPECIES={
    'cranberry':(cranberry,['young','mature','flowering','fruiting','dormant']),
    'bog_myrtle':(bog_myrtle,['young','mature','flowering','dormant']),
    'bogbean':(bogbean,['young','mature','flowering','dormant']),
    'sedge':(sedge,['young','mature','flowering','dormant']),
    'bog_pine_snag':(bog_pine_snag,['mature'])
}

def validate_grid(g):
    # Every occupied cube must have a face-connected route to the ground.
    grounded={p for p in g.c if p[1]==0}
    seen=set(grounded); queue=deque(grounded)
    while queue:
        p=queue.popleft()
        for i in range(3):
            for sign in (-1,1):
                q=list(p);q[i]+=sign;q=tuple(q)
                if q in g.c and q not in seen:
                    seen.add(q);queue.append(q)
    return len(g.c)-len(seen)

if __name__=='__main__':
    import json,sys
    models={}
    for sp,(fn,stages) in SPECIES.items():
        for stage in stages:
            for var in (1,2):
                g=fn(stage,var)
                broken=validate_grid(g)
                if broken:
                    print(f'{sp} {stage} {var}: {broken} cells disconnected',file=sys.stderr)
                else:
                    print(f'{sp} {stage} {var}: {len(g.c)} cells, all grounded',file=sys.stderr)
                models[f'plant.{sp}_{stage}_{var}']=g.entry()
    json.dump(models,sys.stdout,separators=(',',':'))
