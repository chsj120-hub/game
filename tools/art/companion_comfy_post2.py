import sys,os,json,csv
sys.path.insert(0,r'C:/Users/USER/Desktop/koreanmap/game/tools/art')
import numpy as np
from scipy import ndimage
import companion_frame_fix as F
from PIL import Image,ImageDraw,ImageFont
G=F.G
DIR=sys.argv[1]; D=G+'assets/_drafts/%s/'%DIR
ONLY=sys.argv[2:]
FT=ImageFont.truetype('C:/Windows/Fonts/malgun.ttf',13)
comps=json.load(open(G+'data/13_companions.json',encoding='utf-8'))['companions']
names={c['id']:c['name'] for c in comps}
HEAD=0.54
def luma(a): return a[...,0]*0.3+a[...,1]*0.59+a[...,2]*0.11
def head_info(ref):
    a=np.asarray(ref); m=a[...,3]>0; ys,xs=np.where(m)
    x0,y0,x1,y1=xs.min(),ys.min(),xs.max()+1,ys.max()+1; hh=int((y1-y0)*HEAD)
    return a,(x0,y0,x1,y1),hh
def match(ref_a,box,hh,fr_a):
    x0,y0,x1,y1=box; patch=ref_a[y0:y0+hh,x0:x1]; pm=patch[...,3]>0
    best=(1e9,0,0)
    pr=patch[...,:3].astype(float)
    for dy in range(-14,15):
        for dx in range(-14,15):
            ya,xa=y0+dy,x0+dx
            if ya<0 or xa<0 or ya+hh>128 or xa+(x1-x0)>128: continue
            fp=fr_a[ya:ya+hh,xa:xa+(x1-x0)]
            fm=fp[...,3]>0
            d=np.abs(fp[...,:3].astype(float)-pr).sum(-1)/3
            sc=(np.where(pm&fm,d,0).sum()+60*(pm&~fm).sum()+60*(~pm&fm).sum()*0.3)/max(1,pm.sum())
            if sc<best[0]: best=(sc,dx,dy)
    return best
def transplant(frame,ref_a,box,hh):
    fr=np.asarray(frame).copy(); sc,dx,dy=match(ref_a,box,hh,fr)
    x0,y0,x1,y1=box; patch=ref_a[y0:y0+hh,x0:x1]; pm=patch[...,3]>0
    # beard indicator: dark share in the lower face band
    band=slice(int(hh*0.62),hh)
    ya,xa=y0+dy,x0+dx
    fp=fr[ya:ya+hh,xa:xa+(x1-x0)]
    dark=lambda p:((luma(p[...,:3].astype(float))<95)&(p[...,3]>0))[band].sum()/max(1,(p[...,3]>0)[band].sum())
    beard=dark(fp)-dark(patch)
    big=ndimage.binary_dilation(np.pad(pm,((0,0),(0,0))),iterations=4)
    reg=np.zeros((128,128),bool); reg[ya:ya+hh,xa:xa+(x1-x0)]=big
    fr[reg]=(0,0,0,0)
    layer=np.zeros_like(fr); layer[ya:ya+hh,xa:xa+(x1-x0)]=patch
    out=Image.fromarray(fr); out.alpha_composite(Image.fromarray(layer)); return out,sc,beard
def stats(frames,ref_a,box):
    ra=ref_a[...,3]>0; area=ra.sum(); x0,y0,x1,y1=box
    res=[]
    rm=ref_a[ra][:,:3].mean(0)
    for f in frames:
        a=np.asarray(f); m=a[...,3]>0
        res.append((m.sum()/area, np.linalg.norm(a[m][:,:3].mean(0)-rm)))
    return res
os.makedirs(D+'strips_t',exist_ok=True)
ids=[c['id'] for c in comps if os.path.exists(D+'%s_f3.png'%c['id']) and (not ONLY or c['id'] in ONLY)]
rep=[]; kept={}
for cid in ids:
    ref=Image.open(G+'assets/characters/%s/idle.png'%cid).convert('RGBA'); ref_a,box,hh=head_info(ref)
    frs=[];beards=[];scs=[]
    for i in range(4):
        f=F.fix(D+'%s_f%d.png'%(cid,i),cid); o,sc,b=transplant(f,ref_a,box,hh); frs.append(o); beards.append(b); scs.append(sc)
    st=stats(frs,ref_a,box)
    flags=[]
    if max(beards)>0.12: flags.append('수염 생김(고침)')
    if np.mean(scs)>38: flags.append('얼굴 많이 달라짐(고침)')
    if max(s[0] for s in st)>1.75: flags.append('큰 물체/자세 과함')
    if max(s[1] for s in st)>28: flags.append('옷색 변함')
    if min(s[0] for s in st)<0.6: flags.append('몸 일부 사라짐')
    bad=any(x in ' '.join(flags) for x in ('큰 물체','옷색','사라짐'))
    stp=Image.new('RGBA',(512,128),(0,0,0,0))
    for i,f in enumerate(frs): stp.paste(f,(i*128,0))
    stp.save(D+'strips_t/%s.png'%cid)
    rep.append(dict(id=cid,이름=names[cid],판정='제외권장' if bad else '양호',표시=';'.join(flags),수염지표=round(max(beards),2),얼굴차이=round(float(np.mean(scs)),1),최대면적비=round(max(s[0] for s in st),2),옷색차=round(max(s[1] for s in st),1)))
    kept[cid]=bad
with open(D+'report.csv','w',newline='',encoding='utf-8-sig') as fh:
    w=csv.DictWriter(fh,fieldnames=list(rep[0].keys())); w.writeheader(); [w.writerow(r) for r in rep]
per=10; S=2
for n in range(0,len(ids),per):
    ch=ids[n:n+per]; sh=Image.new('RGBA',(128*5*S,128*S*len(ch)),(50,70,90,255)); d=ImageDraw.Draw(sh)
    for r,cid in enumerate(ch):
        ref=Image.open(G+'assets/characters/%s/idle.png'%cid).convert('RGBA').resize((128*S,128*S),Image.NEAREST); sh.alpha_composite(ref,(0,128*S*r))
        stp=Image.open(D+'strips_t/%s.png'%cid).resize((512*S,128*S),Image.NEAREST); sh.alpha_composite(stp,(128*S,128*S*r))
        rr=rep[ids.index(cid)]; col=(255,90,90,255) if rr['판정']=='제외권장' else (120,255,120,255)
        d.text((4,128*S*r+4),'%s %s [%s] %s'%(cid,rr['이름'],rr['판정'],rr['표시']),fill=col,font=FT)
    sh.convert('RGB').save(D+'tsheet_%02d.png'%(n//per))
print('ids',len(ids),'bad',sum(kept.values()))