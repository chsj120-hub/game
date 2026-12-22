import sys,os,json,glob
sys.path.insert(0,r'C:/Users/USER/Desktop/koreanmap/game/tools/art')
import companion_frame_fix as F
from PIL import Image,ImageDraw
D=F.G+'assets/_drafts/companion_all/'
comps=json.load(open(F.G+'data/13_companions.json',encoding='utf-8'))['companions']
names={c['id']:c['name'] for c in comps}
ids=[c['id'] for c in comps if all(os.path.exists(D+'%s_f%d.png'%(c['id'],i)) for i in range(4))]
os.makedirs(D+'strips',exist_ok=True)
bad=[]
for cid in ids:
    try:
        fs=[F.fix(D+'%s_f%d.png'%(cid,i),cid) for i in range(4)]
    except Exception as e:
        bad.append(cid); print('fixfail',cid,str(e)[:80]); continue
    st=Image.new('RGBA',(512,128),(0,0,0,0))
    for i,f in enumerate(fs): st.paste(f,(i*128,0))
    st.save(D+'strips/%s.png'%cid)
ok=[i for i in ids if i not in bad]
S=2; per=10
for n in range(0,len(ok),per):
    chunk=ok[n:n+per]
    sh=Image.new('RGBA',(128*5*S,128*S*len(chunk)),(50,70,90,255)); d=ImageDraw.Draw(sh)
    for r,cid in enumerate(chunk):
        ref=Image.open(F.G+'assets/characters/%s/idle.png'%cid).convert('RGBA').resize((128*S,128*S),Image.NEAREST)
        sh.alpha_composite(ref,(0,128*S*r))
        st=Image.open(D+'strips/%s.png'%cid).resize((512*S,128*S),Image.NEAREST); sh.alpha_composite(st,(128*S,128*S*r))
        d.text((4,128*S*r+4),cid,fill=(255,255,0,255))
    sh.convert('RGB').save(D+'sheet_%02d.png'%(n//per))
print('ok',len(ok),'bad',bad)