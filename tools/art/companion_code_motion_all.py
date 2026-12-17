import os,glob,csv,numpy as np
from PIL import Image,ImageDraw,ImageFont
src=open(os.environ["SC"]+"/codemotion2.py",encoding="utf-8-sig").read().split("ids=sys.argv")[0]
import sys; exec(src)
B="C:/Users/USER/Desktop/koreanmap/game/assets/characters/"
allids=sorted(os.path.basename(os.path.dirname(p)) for p in glob.glob(B+"cp_*/idle.png"))
left_nums=[7,32,33,49]; leftids={allids[n-1] for n in left_nums}
print("뒤집을 대상:",[(n,allids[n-1]) for n in left_nums])
names={r["id"]:r["이름"] for r in csv.DictReader(open("C:/Users/USER/Desktop/koreanmap/game/assets/_drafts/companion_all2/report.csv",encoding="utf-8-sig"))}
ids=[c for c in allids if c not in ("cp_yisunsin","cp_nadaeyong")]
os.makedirs(D+"strips",exist_ok=True); f=ImageFont.truetype('C:/Windows/Fonts/malgun.ttf',14)
res={}
for cid in ids:
    a=np.array(Image.open(R%cid).convert("RGBA"))
    if cid in leftids: a=a[:,::-1].copy()
    fr=frames(a); s=np.concatenate(fr,axis=1)
    Image.fromarray(s).save(D+"strips/%s.png"%cid); res[cid]=s
for n in range(0,len(ids),10):
    grp=ids[n:n+10]; sh=Image.new("RGBA",(512,len(grp)*128),(44,62,84,255)); d=ImageDraw.Draw(sh)
    for i,cid in enumerate(grp):
        sh.alpha_composite(Image.fromarray(res[cid]),(0,i*128))
        d.text((4,i*128+2),names.get(cid,cid)+(" (반전)" if cid in leftids else ""),fill=(120,255,120),font=f)
    sh.resize((1024,len(grp)*256),Image.NEAREST).save(D+"all_%d.png"%(n//10+1))
print(len(ids))

