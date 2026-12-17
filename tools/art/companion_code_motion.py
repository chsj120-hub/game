import sys,json,numpy as np
from PIL import Image
D="C:/Users/USER/Desktop/koreanmap/game/assets/_drafts/companion_code/"
R="C:/Users/USER/Desktop/koreanmap/game/assets/characters/%s/idle.png"
FX="C:/Users/USER/Desktop/koreanmap/game/assets/fx/slash.png"
face=json.load(open(D+"facing.json")); face["cp_c03"]=1
def bbox(a):
    ys,xs=np.where(a[:,:,3]>0); return xs.min(),xs.max(),ys.min(),ys.max()
def pose(a,dx,shear,sy,sx=1.0,ghost=0,lift=0):
    x0,x1,y0,y1=bbox(a); h=y1-y0+1
    sp=np.array(Image.fromarray(a[y0:y1+1,x0:x1+1]).resize((max(1,round((x1-x0+1)*sx)),max(1,round(h*sy))),Image.NEAREST))
    nh,nw=sp.shape[:2]; out=np.zeros((128,128,4),np.uint8); cx=54
    over=cx+nw//2+dx+max(shear,0)-126
    if over>0: dx-=over
    under=1-(cx-nw//2+dx+min(shear,0))
    if under>0: dx+=under
    def put(d,sh,alpha):
        for r in range(nh):
            off=int(round(sh*(nh-1-r)/nh)); yy=y1-(nh-1-r)-lift
            if not 0<=yy<128: continue
            for i in range(nw):
                p=sp[r,i]
                if p[3]==0: continue
                X=cx-nw//2+d+off+i
                if 0<=X<128:
                    if alpha: 
                        if out[yy,X,3]==0 and (X+yy)%2==0: out[yy,X]=[p[0],p[1],p[2],150]
                    else: out[yy,X]=p
    for g in range(ghost,0,-1): put(dx-g*9,shear,True)
    put(dx,shear,False); return out
def frames(a):
    return [pose(a,-12,-12,0.93,0.97),
            pose(a,18,14,1.03,1.08,ghost=0,lift=2),
            pose(a,30,10,0.95,1.10,ghost=3),
            pose(a,8,0,1.0)]
fx=Image.open(FX).convert("RGBA"); FW,FH=109,85
def fxf(i): return fx.crop(((i%4)*FW,(i//4)*FH,(i%4)*FW+FW,(i//4)*FH+FH))
ids=sys.argv[1:]; rows=[]; strips={}
for cid in ids:
    a=np.array(Image.open(R%cid).convert("RGBA"))
    flip=face.get(cid,0)<0
    if flip: a=a[:,::-1].copy()
    fr=frames(a); strips[cid]=fr
    Image.fromarray(np.concatenate(fr,axis=1)).save(D+"strip2_"+cid+".png")
    rows.append(np.concatenate([a]+fr,axis=1))
    print(cid,"flip" if flip else "keep")
sheet=np.concatenate(rows,axis=0)
bg=Image.new("RGBA",(sheet.shape[1],sheet.shape[0]),(44,62,84,255)); bg.alpha_composite(Image.fromarray(sheet))
bg.resize((bg.width*2,bg.height*2),Image.NEAREST).save(D+"code_sheet2.png")
# 타격 합성 GIF: 첫 명, 캔버스 2배 확대, 슬래시 3배
cid=ids[0]; fr=strips[cid]
seq=[(0,None),(1,None),(2,0),(2,2),(2,4),(2,6),(3,8),(3,9),(3,None)]
W,H=420,260; out=[]
for k,fi in seq:
    g=Image.new("RGBA",(W,H),(44,62,84,255))
    ch=Image.fromarray(fr[k]).resize((256,256),Image.NEAREST)
    g.alpha_composite(ch,(20,0))
    if fi is not None:
        f=fxf(fi); f=f.resize((FW*3,FH*3),Image.NEAREST)
        g.alpha_composite(f,(20+256-72*3+60,130-43*3+20))
    out.append(g.convert("P"))
out[0].save(D+"code_hit.gif",save_all=True,append_images=out[1:],duration=[200,110,90,90,90,90,120,120,500],loop=0,disposal=2)
# 이어붙임 GIF
fs=[]
for k in [0,1,2,3,3]:
    row=np.concatenate([strips[c][k] for c in ids],axis=1)
    g=Image.new("RGBA",(row.shape[1],128),(44,62,84,255)); g.alpha_composite(Image.fromarray(row)); fs.append(g.resize((g.width*2,256),Image.NEAREST).convert("P"))
fs[0].save(D+"code_anim2.gif",save_all=True,append_images=fs[1:],duration=[260,110,170,200,420],loop=0,disposal=2)


