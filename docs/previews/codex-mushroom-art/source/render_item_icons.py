from mushroom_models import *
import numpy as np
from PIL import Image,ImageDraw,ImageFont
def icon(cells,cook):
    # Same rotated voxels as picked item models, exact exposed faces.
    A=256
    theta,phi=math.radians(38),math.radians(25)
    view=np.array([math.sin(theta)*math.cos(phi),math.sin(phi),math.cos(theta)*math.cos(phi)])
    right=np.array([math.cos(theta),0,-math.sin(theta)]);up=np.cross(view,right)
    aspect=np.array([1,.85 if cook else 1,1])
    points=np.array(list(cells))*aspect
    corners=np.concatenate([points+np.array([x,y,z])*aspect for x in (0,1) for y in (0,1) for z in (0,1)])
    X=corners@right;Y=corners@up
    scale=min((A-25)/np.ptp(X),(A-26)/np.ptp(Y))*(.88 if cook else 1)
    ox=A/2-(X.max()+X.min())*.5*scale;oy=A/2+(Y.max()+Y.min())*.5*scale
    def project(p):return(p@right*scale+ox,-p@up*scale+oy)
    fs=[]
    for k,c in cells.items():
      for a in range(3):
       n=list(k);n[a]+=1
       if tuple(n) in cells:continue
       p=np.array(k,dtype=float);p[a]+=1
       axes=[i for i in range(3) if i!=a]
       u=np.eye(3)[axes[0]];v=np.eye(3)[axes[1]]
       verts=np.array([p,p+u,p+u+v,p+v])*aspect
       color=cooked(c) if cook else c
       color=tuple(round(q*({0:.80,1:1,2:.89}[a])) for q in color)
       fs.append((verts.mean(axis=0)@view,[project(q) for q in verts],color+(255,)))
    im=Image.new('RGBA',(A,A),(0,0,0,0));d=ImageDraw.Draw(im)
    for _,poly,c in sorted(fs,key=lambda x:x[0]):d.polygon(poly,fill=c)
    im=im.resize((64,64),Image.Resampling.BOX)
    return im
out=ROOT/'pack/assets/textures/items';out.mkdir(parents=True,exist_ok=True)
W,H=1600,520
sheet=Image.new('RGB',(W,H),'#535c48');d=ImageDraw.Draw(sheet)
f='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
d.text((15,13),'Picked mushrooms · inventory icons from the new voxel models',font=ImageFont.truetype(f,31),fill='#f4f4e8')
for k,kind in enumerate(SPECS):
  cells,v=item_cells(kind)
  for j,cook in enumerate((False,True)):
    name=kind+('_cooked' if cook else '')
    im=icon(cells,cook);im.save(out/(name+'.png'))
    sample=im.resize((170,170),Image.Resampling.NEAREST)
    x=200*k+15;y=64+j*206
    sheet.paste(sample,(x,y),sample)
    d.text((x,y+170),kind.replace('_',' ').title() if not cook else 'Cooked',font=ImageFont.truetype(f,17),fill='#f4f4e8')
sheet.save(ROOT/'Mushrooms_Item_Icons.jpg',quality=95)
