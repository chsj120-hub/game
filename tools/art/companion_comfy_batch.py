import sys,io,json,time,urllib.request,os
sys.path.insert(0,r'C:/Users/USER/Desktop/koreanmap/game/tools/art')
from codex_heritage_gen import build_klein_ref_graph
from comfy_batch import Comfy
from PIL import Image
import numpy as np
for i in range(60):
    try: urllib.request.urlopen('http://127.0.0.1:8188/system_stats',timeout=2); break
    except Exception: time.sleep(3)
c=Comfy('auto')
OUT='C:/Users/USER/Desktop/koreanmap/game/assets/_drafts/companion_all/'; os.makedirs(OUT,exist_ok=True)
def upload(path,name):
    b='----x'; data=open(path,'rb').read()
    body=(('--%s\r\nContent-Disposition: form-data; name="image"; filename="%s"\r\nContent-Type: image/png\r\n\r\n'%(b,name)).encode()+data+('\r\n--%s\r\nContent-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n--%s--\r\n'%(b,b)).encode())
    r=urllib.request.Request(c.base+'/upload/image',data=body,headers={'Content-Type':'multipart/form-data; boundary='+b}); return json.loads(urllib.request.urlopen(r).read())['name']
def run(g,out):
    pid=json.loads(urllib.request.urlopen(urllib.request.Request(c.base+'/prompt',data=json.dumps({'prompt':g,'client_id':c.client}).encode(),headers={'Content-Type':'application/json'})).read())['prompt_id']
    while True:
        h=c.get_json('/history/'+pid)
        if pid in h:
            o=h[pid]['outputs']; assert o,json.dumps(h[pid].get('status'))[:500]
            im=o['16']['images'][0]; Image.open(io.BytesIO(c.get('/view?filename=%s&subfolder=%s&type=%s'%(im['filename'],im['subfolder'],im['type'])))).convert('RGB').save(out); return
        time.sleep(2)
def ref(cid):
    im=Image.open('assets/characters/%s/idle.png'%cid).convert('RGBA'); bg=Image.new('RGBA',im.size,(255,0,255,255)); bg.alpha_composite(im)
    bg=bg.convert('RGB').resize((1024,1024),Image.NEAREST); p=OUT+cid+'_ref.png'; bg.save(p); return upload(p,cid+'_ref.png')
comps=json.load(open(r'C:/Users/USER/Desktop/koreanmap/game/data/13_companions.json',encoding='utf-8'))['companions']
BASE="Keep exactly the same chibi pixel art character: same age, face, hair or beard, hat, outfit and its length, colors, proportions, size and facing direction, crisp chunky pixel art, flat pure magenta #FF00FF background, no ground, no shadow, no detached effects, no text. New pose: "
KIND={
 'martial':["he leans back and raises his weapon behind him, winding up","he lunges forward and swings or thrusts his weapon hard","he holds the follow-through with the weapon fully extended forward","he pulls the weapon back and returns to a guard stance"],
 'mystic':["he raises one hand and his ritual object beside his chest, gathering focus","he thrusts his palm and ritual object forward, casting","he holds the cast with the arm fully extended forward","he lowers the arm and settles into a calm stance"],
 'scholar':["he draws his fan or brush back beside his shoulder","he steps forward and sweeps the fan or brush forward decisively","he holds the sweep with the arm extended forward","he lowers the fan or brush and composes himself"],
 'nimble':["he crouches slightly and pulls his tool or weapon back","he springs forward and strikes with the tool or weapon","he holds the strike extended forward","he steps back to a ready guard"]}
def kind(c):
    fam=c.get('family',''); k=c.get('companion_kind','mortal')
    if fam=='mu' or (k=='spirit_hero' and '장군' in c.get('name','')): return 'martial'
    if fam in('seon','bul') or k=='spirit_myth': return 'mystic'
    if fam=='yu': return 'scholar'
    return 'nimble'
SKIP={'cp_yisunsin','cp_nadaeyong'}
only=set(sys.argv[1:])
for cc in comps:
    cid=cc['id']
    if cid in SKIP or (only and cid not in only): continue
    if not os.path.exists('C:/Users/USER/Desktop/koreanmap/game/assets/characters/%s/idle.png'%cid): continue
    name=None
    for i,p in enumerate(KIND[kind(cc)]):
        o=OUT+'%s_f%d.png'%(cid,i)
        if os.path.exists(o): continue
        if name is None: name=ref(cid)
        try: run(build_klein_ref_graph(name,BASE+p,7202,steps=8),o)
        except Exception as e: print('FAIL',cid,i,str(e)[:120]); break
    print('done',cid,kind(cc),flush=True)