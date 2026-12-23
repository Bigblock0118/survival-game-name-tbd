"""Photo-informed revised granite-moor plant geometry; native RGB voxel cells.
Five existing species, original growth-stage keys, two deterministic looks.
Uses the same Grid API as the project's plants_voxel.py.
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

# --- heather (Calluna vulgaris) ---
H_W=rgb('69523f','775c44','80634e')
H_L=rgb('405d39','496b42','527044','385338')
H_N=rgb('5b7748','658051','526d43')
H_B=rgb('82667c','a07399','895b86')
H_F=rgb('ae74a7','bf83b4','a0649c','cc91be','925d8d')
H_D=rgb('655d43','766449','7e6c4f','585d44')
H_S=rgb('9e8a7a','b29a87','a08b77','8c7964')

def _heather_shoot(g,p,a,l,pitch,stage,floral):
    pts=bow(g,p,a,l,pitch,l*.055,H_W, max(5,int(l/g.v*1.3)))
    for j,q in enumerate(pts[1:],1):
        t=j/(len(pts)-1)
        if t<.24:continue
        flowering_zone=t> .40 and floral
        if stage=='flowering' and flowering_zone:
            # Short, paired flowerlets attach along the erect spike.
            col=H_F
            q2=add(q,dirv(a+j*2.39,.10),g.v*.92)
            link(g,q,q2,col)
            if j%3==0:
                q3=add(q,dirv(a+j*2.39+2.8,.22),g.v*.88)
                link(g,q,q3,col)
            if j%3==0:put(g,cell(g,q),g.pick(H_F))
        elif stage=='dormant' and t>.64 and floral:
            link(g,q,add(q,dirv(a+j*2.39,.1),g.v*.78),H_S)
        else:
            cols=H_D if stage=='dormant' else (H_N if t>.8 else H_L)
            put(g,cell(g,q),g.pick(cols))
            for side in ((0,math.pi) if j%3==0 else (0,)):
                leaf_a=a+j*math.pi*.5+side
                dest=add(q,dirv(leaf_a,.45),g.v*.78)
                link(g,q,dest,cols)
            if stage=='mature' and t>.88 and floral:
                put(g,cell(g,q),g.pick(H_B))
    return pts

def heather(stage,var):
    g=Grid(.027,4038+var)
    young=stage=='young'; grow=.42 if young else 1
    # A flattened, open woody mound, not a spherical flower ball.
    n=7 if young else 16
    for i,a in enumerate(ring(g,n,1.4)):
        base=(math.cos(a)*g.r.uniform(.015,.055)*grow,0,math.sin(a)*g.r.uniform(.015,.055)*grow)
        link(g,(0,0,0),base,H_W)
        inside=i%4==0
        pitch=g.r.uniform(1.15,1.43) if inside else g.r.uniform(.45,.88)
        l=g.r.uniform(.34,.48)*grow*(1.05 if not inside else 1)
        trunk=bow(g,base,a,l*.53,pitch,.01*grow,H_W,6)
        for j,ix in enumerate([3,5,6] if not young else [4,6]):
            p=trunk[ix]
            sa=a+(-1 if j%2 else 1)*g.r.uniform(.25,.9)
            length=l*g.r.uniform(.51,.77)
            pch=g.r.uniform(.94,1.49)
            _heather_shoot(g,p,sa,length,pch,stage,g.r.random()<.86)
        if i%3==0:
            _heather_shoot(g,trunk[-1],a-.3,l*.43,1.43,stage,True)
    return g

# --- bilberry (Vaccinium myrtillus) ---
BI_W=rgb('6f9d49','54823b','83a550','5a873d')
BI_L=rgb('60983e','74a94b','58903a','80b44e')
BI_N=rgb('8bb65a','75a94a')
BI_A=rgb('b85139','9f4734','bf6841','87543b')
BI_P=rgb('e4a5ae','cf8d9b','f0bdba')
BI_B=rgb('38496c','415379','485d8e','2f3655')
BI_BLOOM=rgb('677d9f','536c96','8594af')

def bilberry(stage,var):
    g=Grid(.022,5482+var)
    young=stage=='young'; grow=.48 if young else 1
    shoots=[]
    for j,a in enumerate(ring(g,4 if young else 7,1.5)):
        p=(math.cos(a)*g.r.uniform(.02,.055),0,math.sin(a)*g.r.uniform(.02,.055))
        link(g,(0,0,0),p,BI_W)
        # Narrow green stems, visibly angular rather than rounded sticks.
        pts=[p]; yaw=a
        for i in range(3 if young else 5):
            yaw+=g.r.uniform(-.85,.85)
            p=add(p,dirv(yaw,g.r.uniform(.83,1.27)),g.r.uniform(.067,.093)*grow)
            pts.append(p)
        path(g,pts,BI_W)
        shoots.append((pts,a))
        if not young:
            for ix in (2,4):
                b=pts[ix]
                ya=a+g.r.choice((-1,1))*g.r.uniform(.8,1.6)
                q=add(b,dirv(ya,g.r.uniform(.60,1.04)),g.r.uniform(.065,.09))
                t=add(q,dirv(ya+g.r.uniform(-.4,.4),g.r.uniform(.8,1.3)),g.r.uniform(.055,.085))
                path(g,[b,q,t],BI_W)
                shoots.append(([b,q,t],ya))
    # Alternate leaves attached to nodes; fruit hangs from short pedicels.
    for j,(pts,a) in enumerate(shoots):
        for i,(p,q) in enumerate(zip(pts,pts[1:])):
            for k,t in enumerate((.73,) if i>0 or len(pts)<=3 else (.94,)):
                node=mix(p,q,t)
                angle=a+(1 if (i+k+j)%2 else -1)*g.r.uniform(.95,1.70)
                if stage=='dormant' and g.r.random()>.13:continue
                length=g.r.uniform(.074,.096)*(.81 if young else 1.0)
                pet=add(node,dirv(angle,.13),g.v*.78)
                link(g,node,pet,BI_W)
                leaf(g,pet,angle,length,length*.50,g.r.uniform(.07,.38),.009,BI_A if stage=='dormant' else (BI_N if i>=len(pts)-3 else BI_L),'oval')
                if stage in ('flowering','fruiting') and (i+j)%2==0 and node[1]>.12:
                    stalk=add(node,dirv(angle+.08,-.40),g.v*2.1)
                    link(g,node,stalk,BI_W)
                    end=(stalk[0],max(g.v,stalk[1]-g.v*.5),stalk[2])
                    link(g,stalk,end,BI_W)
                    if stage=='fruiting':
                        # Deep blue fruit; blooms appear as one lighter crown face.
                        put(g,cell(g,end),g.pick(BI_B))
                        k0=cell(g,end)
                        if (j+i)%2==0:
                            put(g,(k0[0],k0[1],k0[2]+1),g.pick(BI_B))
                        put(g,(k0[0],k0[1]+1,k0[2]),g.pick(BI_BLOOM))
                    else:
                        put(g,cell(g,end),g.pick(BI_P))
                        if (j+i)%2==0:put(g,(cell(g,end)[0],max(0,cell(g,end)[1]-1),cell(g,end)[2]),g.pick(BI_P))
    return g

# --- common gorse (Ulex europaeus) ---
G_W=rgb('6f5943','82684b','927455','65503c')
G_D=rgb('736149','847250','9b8057')
G_S=rgb('365e39','426c3d','4e7842','315434')
G_T=rgb('63834a','74894d','567944')
G_Y=rgb('dba92e','eec54a','f4cd5b','ca942a')
G_GOLD=rgb('e7b32e','f6d257')

def gorse(stage,var):
    g=Grid(.047,7832+var)
    young=stage=='young'; grow=.36 if young else 1
    root=(0,.02,0)
    n=5 if young else 10
    for i,a in enumerate(ring(g,n,1.3)):
        base=add(root,dirv(a,0),g.r.uniform(.02,.12)*grow)
        base=(base[0],0,base[2])
        link(g,root,base,G_W)
        inside=i%3==0
        L=g.r.uniform(1.16,1.56)*grow
        trunk=bow(g,base,a,L,g.r.uniform(1.12,1.39) if inside else g.r.uniform(.67,1.04),L*.08,G_W,14,0)
        if not young: path(g,trunk[:4],G_W,1)
        for j,ix in enumerate(range(5,15,2) if not young else (5,9,13)):
            p=trunk[ix]
            ya=a+(-1 if j%2==0 else 1)*g.r.uniform(.6,1.6)
            sl=g.r.uniform(.24,.43)*grow*(1.1 if inside else 1)
            if young:sl=max(.085,sl)
            dead=ix<7 and not young and i%3!=0
            cols=G_D if dead else G_S
            branch=bow(g,p,ya,sl,g.r.uniform(.35,.90),sl*.06,cols,max(5,round(sl/g.v*1.3)))
            for k,q in enumerate(branch[1:],1):
                t=k/(len(branch)-1)
                if t<.18:continue
                az=ya+(-1 if k%2 else 1)*g.r.uniform(.75,1.7)
                spike_len=g.r.uniform(.07,.13)*(max(.65,grow))
                spike=add(q,dirv(az,g.r.uniform(.16,.75)),spike_len)
                link(g,q,spike,cols)
                if not dead:
                    put(g,cell(g,spike),g.pick(G_T))
                    # Secondary spine tips cluster along forked green branchlets.
                    if k%3==0 and not young:
                        q2=add(q,dirv(az+math.pi*.72,g.r.uniform(.4,.95)),spike_len*.78)
                        link(g,q,q2,G_S)
                    # The flowers cluster at the outer leaf axils, not as random confetti.
                    prob=.66 if stage=='flowering' else (.055 if stage=='mature' else 0)
                    if t>.40 and g.r.random()<prob:
                        fp=mix(q,spike,.55)
                        pet=add(fp,dirv(az+.4,.52),g.v*.92)
                        link(g,fp,pet,G_Y)
                        if (i+k+j)%3==0:
                            f2=add(pet,dirv(az-1.0,.5),g.v*.85)
                            link(g,pet,f2,G_GOLD)
    return g

# --- bracken (Pteridium aquilinum) ---
F_ST=rgb('758c48','889e54','6b8147')
F_L=rgb('4f893d','619b48','43773b','568b42')
F_T=rgb('70a850','5e9849','7aaa53')
F_DEAD=rgb('a36637','b77a42','99572e','c08549','8c592f')
F_DT=rgb('a97645','c18a4b','99663c')
F_C=rgb('9a945b','a6a466','8a8d52','a99867')

def _pinna(g,p,az,length,pitch,dead):
    stem=F_DEAD if dead else F_ST
    col=F_DEAD if dead else F_L
    tip=F_DT if dead else F_T
    n=max(3,round(length/g.v*.85))
    pts=bow(g,p,az,length,pitch,length*.10,stem,n)
    # Rachis with deliberately separated serrated/pinnate subdivisions.
    for k,q in enumerate(pts[1:],1):
        t=k/(len(pts)-1)
        if t>.95:put(g,cell(g,q),g.pick(tip));continue
        if k%2==0 and len(pts)>8:continue
        ll=max(g.v*.86,length*.20*(1-t)**.80)
        for side in (-1,1):
            if dead and g.r.random()<.15:continue
            yaw=az+side*g.r.uniform(.75,1.12)
            leaf(g,q,yaw,ll,ll*.36,-.08,ll*.13,col,'lance',None)
    return pts

def bracken(stage,var):
    young=stage=='young'; dead=stage=='dormant'
    g=Grid(.027 if young else .036,9946+var)
    for i,a in enumerate(ring(g,5 if young else 4,1.2)):
        base=add((0,0,0),dirv(a+1.1,0),g.r.uniform(.055,.22))
        if young:
            h=g.r.uniform(.22,.41)
            top=add(base,dirv(a,1.42),h)
            link(g,base,top,F_C)
            # Continuous, decreasing spiral of a real fiddlehead.
            rad=g.r.uniform(.038,.052)
            prev=top
            for j in range(27):
                t=j/26
                ang=math.pi+math.tau*1.04*t
                rr=rad*(1-.58*t)
                x=rad+rr*math.cos(ang); y=-rr*math.sin(ang)
                p=(top[0]+math.cos(a)*x,top[1]+y,top[2]+math.sin(a)*x)
                link(g,prev,p,F_C)
                prev=p
            continue
        h=g.r.uniform(.65,.99)*(.67 if dead else 1)
        p=add(base,dirv(a,g.r.uniform(1.25,1.45) if not dead else g.r.uniform(.85,1.15)),h)
        stem=F_DEAD if dead else F_ST
        link(g,base,p,stem)
        l=g.r.uniform(.67,.91)
        d=g.r.uniform(.18,.37) if not dead else -.14
        blade=bow(g,p,a,l,d,l*(.25 if not dead else .40),stem,18)
        # Broad triangular blade; longest basal pinnae divide again into pinnules.
        for j,ix in enumerate((1,4,7,10,13,16)):
            q=blade[ix]
            t=ix/18
            pl=l*(.54*(1-t)**.91+.05)
            for side in (-1,1):
                if dead and j>2 and g.r.random()<.20:continue
                az=a+side*g.r.uniform(1.04,1.28)
                _pinna(g,q,az,pl,-.09 if not dead else -.23,dead)
    return g

# --- hare's-tail cotton grass (Eriophorum vaginatum) ---
C_W=rgb('72523a','826347','8c6b45')
C_L=rgb('45663b','547a43','62884b','3d6039')
C_T=rgb('7e7448','925f41','a37145')
C_ST=rgb('77914f','8d9c58','6a8249')
C_DEAD=rgb('a68751','b59862','987b49','bd9c67','8b6d43')
C_WHITE=rgb('e7e8df','f0f0e6','f6f6eb','d7dacf','e4e4d9')

def cotton_grass(stage,var):
    young=stage=='young';dead=stage=='dormant';seed=stage=='seeding'
    g=Grid(.020,18755+var)
    grow=.48 if young else 1
    root=(0,0,0)
    # Small, dense raised hummock with a bronze fringe and arching fine blades.
    berry(g,(0,g.v,0),1 if young else 2,C_W)
    for i,a in enumerate(ring(g,16 if young else 38,1.8)):
        start=(math.cos(a)*g.r.uniform(.0,.045)*grow,g.v,math.sin(a)*g.r.uniform(.0,.045)*grow)
        link(g,root,start,C_W)
        L=g.r.uniform(.24,.43)*grow
        if dead:L*=.8
        pitch=g.r.uniform(.65,1.36) if i%3 else g.r.uniform(1.12,1.46)
        if dead:pitch-=.18
        bend=L*g.r.uniform(.19,.48)
        pts=bow(g,start,a,L,pitch,bend,C_DEAD if dead else C_L,10)
        if not dead:
            for q in pts[-2:]:
                if i%4==0:put(g,cell(g,q),g.pick(C_T))
            if i%4==1:put(g,cell(g,pts[1]),g.pick(C_W))
    if seed:
        for j,a in enumerate(ring(g,5+var,1.5)):
            base=add(root,dirv(a,0),g.r.uniform(.012,.055))
            link(g,root,base,C_W)
            h=g.r.uniform(.38,.54)
            stalk=bow(g,base,a,h,g.r.uniform(1.29,1.48),.008,C_ST,13)[-1]
            # A single oval drooping cotton tuft per stalk, subtle feathered
            # perimeter and connected block lobes; not an unanchored white sphere.
            centre=add(stalk,dirv(a,-.52),g.v*.68)
            link(g,stalk,centre,C_ST)
            basecell=cell(g,centre)
            for dx in range(-2,3):
                for dy in range(-2,3):
                    for dz in range(-2,3):
                        if dx*dx/2.6+dz*dz/2.6+dy*dy/3.5<=1.0:
                            if basecell[1]+dy>=0:
                                put(g,(basecell[0]+dx,basecell[1]+dy,basecell[2]+dz),g.pick(C_WHITE))
            for k in (0,1,2):
                q=add(centre,dirv(a+k*1.9,-.48),g.v*1.6)
                link(g,centre,q,C_WHITE)
            link(g,stalk,centre,C_WHITE)
    return g

SPECIES={
'heather':(heather,['young','mature','flowering','dormant']),
'bilberry':(bilberry,['young','mature','flowering','fruiting','dormant']),
'gorse':(gorse,['young','mature','flowering']),
'bracken':(bracken,['young','mature','dormant']),
'cotton_grass':(cotton_grass,['young','mature','seeding','dormant']),
}

def validate_grid(g):
    grounded={p for p in g.c if p[1]==0}
    seen=set(grounded); q=deque(grounded)
    while q:
        p=q.popleft()
        for i in range(3):
            for sign in (-1,1):
                n=list(p);n[i]+=sign;n=tuple(n)
                if n in g.c and n not in seen:
                    seen.add(n);q.append(n)
    return len(g.c)-len(seen)

if __name__=='__main__':
    import json,sys
    out={}
    for name,(fn,stages) in SPECIES.items():
        for stage in stages:
            for v in (1,2):
                g=fn(stage,v)
                broken=validate_grid(g)
                print(name,stage,v,len(g.c),'cells,',broken,'disconnected',file=sys.stderr)
                out[f'plant.{name}_{stage}_{v}']=g.entry()
                assert broken==0
    json.dump(out,sys.stdout,separators=(',',':'))
