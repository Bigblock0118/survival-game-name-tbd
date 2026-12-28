"""The red ochre seams and pyrite nodules lying on bare limestone (Kyle's art
pack, 2026-12-28): two voxel looks each, 21 mm cells.

The pack's own geometry and colour code (`generate`) with its numbers kept as
they came; only the output side was fitted to the project. Used by
plants_voxel.py like the other species modules; run alone from the repository
root it writes just these four models into assets/models/voxel_plants.json:
    python3 tools/plants/limestone_deposits_models.py
Then bake their far sprites: python3 tools/plants/far_sprites.py ochre_seam,pyrite_nodules
"""
import json
from math import cos, sin

OUT = "assets/models/voxel_plants.json"


def pal(s):return [tuple(bytes.fromhex(a)) for a in s.split()]
stone=pal('4e4641 615850 756959 8d7f6d 9f907a b4a58d c8bda3 dad0b5 e4dabe')
slate=pal('423c37 514a41 62594b 766956 8e7d67 a7967d bbad93 d4c8ab e6dbbc')
iron=pal('421f20 5c2420 782e20 943722 a13824 b74428 cf512d de6838 ef874d')
stain=pal('4a3129 633c2e 7c4731 975234 ae6740 bf8051 d29968 dfae79 eac995')
brass=pal('493d2c 695836 836e45 998252 b49f65 cab479 dbc78d ebdba9 f8ecbf')


def noise(x,y,z,t=0):
    n=(int(x)*374761393+int(y)*668265263+int(z)*1836311903+t*239141)&4294967295
    n=((n^(n>>13))*1274126177)&4294967295
    return ((n^(n>>16))%65536)/65535


def pick(p,k):return p[min(8,max(0,round(k)))]
# Every listed plate has its own bedding angle, eroded shoulders and weathering.
rocks=[
    [(-6,-2,8,6,11,.23,.11,-.25),(5,-1,6,5,8,-.15,-.23,-.13),(10,2,4,4,5,.26,-.35,-.13),(-8,4,5,3,5,.10,.1,-.55),(-1,5,5,3,4,.15,-.25,-.16),(3,-6,5,3,5,.23,-.1,.2),(-14,0,3,3,3,-.2,.34,0)],
    [(4,-3,8,5,8,-.34,-.32,.12),(-4,0,7,6,7,-.36,.21,-.19),(-1,5,6,3,4,-.13,.03,-.26),(-10,3,5,4,5,-.38,.2,-.16),(10,2,3,3,4,-.29,-.29,-.22),(-4,-6,4,3,4,-.37,.37,.2)],
    [(-3,-2,7,5,7,.19,.14,-.21),(5,1,5,5,5,.17,-.29,-.22),(-6,3,5,3,4,-.12,.2,-.32),(9,-3,3,3,3,.32,-.27,.15),(-10,-2,3,3,3,.16,.31,.04)],
    [(4,-2,6,6,7,-.45,-.22,.16),(-4,1,6,4,5,-.28,.27,-.25),(-9,4,4,3,3,-.34,.22,-.12),(6,5,3,3,3,-.3,-.34,-.16),(-1,-6,3,3,4,-.18,.2,0)]]
chips=[
    [(-14,5,2),(-10,8,1),(-4,9,2),(5,7,2),(9,8,1),(15,4,2),(14,-4,1),(10,-6,2),(0,-10,1),(-15,-5,1)],
    [(-15,1,2),(-9,8,2),(-6,9,1),(5,7,2),(9,6,1),(13,1,2),(-10,-5,2),(-12,-3,1),(11,-8,2)],
    [(-11,4,2),(-6,8,1),(0,7,2),(9,6,1),(12,3,2),(-12,-6,1),(3,-8,2)],
    [(-12,0,1),(-6,7,2),(-1,7,1),(2,8,2),(11,2,2),(-6,-6,2),(11,-5,1)]]
# Brass-rich pyrite forms nested cubic faces on a separate bed of pale limestone.
crystals=[
    [(-7,-3,4,4),(-4,-4,7,5),(2,-2,4,3),(-7,1,3,3),(-2,2,3,2),(3,2,3,3),(7,0,3,2),(5,-5,3,2),(-9,-1,3,2)],
    [(2,-5,5,4),(5,-1,4,3),(-4,-2,3,4),(-7,1,3,3),(-9,3,2,2),(1,1,4,3),(7,-5,3,3),(2,4,2,2),(-2,-5,4,3)]]


def generate(i):
    cells={}; tops={}; seed=94+i*35
    for x in range(-18,19):
        for z in range(-12,13):
            h=0
            rough=noise(x//2,0,z//2,seed)-.5
            for j,(cx,cz,rx,rz,ht,angle,dx,dz) in enumerate(rocks[i]):
                u=(x-cx)*cos(angle)+(z-cz)*sin(angle)
                v=(z-cz)*cos(angle)-(x-cx)*sin(angle)
                a,b=abs(u)/rx,abs(v)/rz
                r=max(a,b,(a+b)*.67,(a*.81+b*.47))
                k=min(ht+dx*u+dz*v+(rough*.98), (1.11-r)*min(rx,rz)*3.05+rough*1.5)
                if round(k)>h: h=round(k)
            if h<1:continue
            h=min(h,12)
            tops[x,z]=h
            for y in range(h):
                n=noise(x,y,z,seed)
                m=noise(x//3,y//2,z//2,seed)
                k=(n-.5)*1.6+(m-.5)*1.65+.12*y+(.38 if y==h-1 else 0)
                layer=y+.19*x-.13*z+.38*sin(x*.62+z*.24)
                line=(z-(.22*x if i==0 else -.45*x) + (y-5)*.49 +1.18*sin(x*.42+i)+.5*sin(z*.7)+.76*(m-.5))
                width=(2.6 if i==0 else 2.13)+1.05*sin(x*.55-.33*y)+.46*n
                # The colour runs through the rock. Cuts across it expose thin beds.
                vein=abs(line)-width
                bed=abs(layer-(4.7 if i==0 else 3.3))-.95
                if i<2:
                    if vein<0 or (bed<0 and abs(line)<7.8):
                        col=pick(iron,3.92+k+(.66 if vein<-.95 else -.65)-(.95 if layer%4<.7 else 0))
                    elif vein<1.25 or bed<.72:
                        col=pick(stain,3.34+k)
                    else:
                        col=pick(stone,3.82+k+(.82 if layer%4<1.38 else 0)-(.85 if layer%4>3 else 0))
                else:
                    col=pick(slate,4.18+k+.71*sin(layer*1.43))
                    if abs(line)<2.7 and n>.78:col=pick(brass,2.85+2*m)
                if y==0 and h>=3:col=pick(slate,1.7+k)
                cells[x,y,z]=col
    if i>=2:
        for x,z,y,w in crystals[i-2]:
            for a in range(w):
                for b in range(w):
                    bot=min(y,tops.get((x+a,z+b),0))
                    for t in range(bot,y+w):
                        if t<y: cells.setdefault((x+a,t,z+b),pick(slate,3+noise(x+a,t,z+b)*2));continue
                        rim=(a==0 or b==0 or a==w-1 or b==w-1)
                        k=5.05 if t==y+w-1 else 3.35
                        k+= 1.15 if rim and t==y+w-1 else 0
                        k+= .84 if (a if t==y+w-1 else t)%3==0 else -.16
                        k+=noise(x+a,t,z+b,seed)*.95-.45
                        if b==0 and a==0:k=7 if t==y+w-1 else 5
                        cells[x+a,t,z+b]=pick(brass,k)
    for j,(x,z,w) in enumerate(chips[i]):
        for a,b,t in ([(0,0,0),(1,0,0),(0,1,0),(1,1,0),(0,0,1),(1,0,1)] if w==2 else [(0,0,0)]):
            p=stone if j%3==1 else (iron if i<2 else brass)
            cells.setdefault((x+a,t,z+b),pick(p,3.5+t+noise(x+a,t,z+b,seed)*1.5))
    lo=[min(c[k] for c in cells) for k in range(3)]
    hi=[max(c[k] for c in cells)+1 for k in range(3)]
    v=.021
    dims=[hi[k]-lo[k] for k in range(3)]
    o=[round(-dims[0]*v/2,5),0.,round(-dims[2]*v/2,5)]
    return {'v':v,'o':o,'c':[[x-lo[0],y,z-lo[2],*col] for (x,y,z),col in sorted(cells.items())]}


class Model:
    """A finished model with the `entry()` plants_voxel.py asks its species for."""

    def __init__(self, index):
        self.index = index

    def entry(self):
        return generate(self.index)


SPECIES = {
    "ochre_seam": (lambda stage, var: Model(var - 1), ["mature"]),
    "pyrite_nodules": (lambda stage, var: Model(var + 1), ["mature"]),
}


def main():
    """Puts the four models into OUT, every other line left as it is."""
    with open(OUT) as f:
        lines = f.read().rstrip().split("\n")
    new = {}
    for sp, (fn, stages) in SPECIES.items():
        for st in stages:
            for var in (1, 2):
                new["plant.%s_%s_%d" % (sp, st, var)] = fn(st, var).entry()
    kept = [ln.rstrip(",") for ln in lines[1:-1] if json.loads('"' + ln.split('"')[1] + '"') not in new]
    kept += ["  %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":"))) for k, v in new.items()]
    with open(OUT, "w") as f:
        f.write("{\n" + ",\n".join(kept) + "\n}\n")


if __name__ == "__main__":
    main()
