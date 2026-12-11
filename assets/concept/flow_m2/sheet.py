from PIL import Image, ImageDraw
import sys
sys.path.insert(0,'tools/art')
from hero_flow_gen import FLOW_NAMES
c=Image.new('RGB',(1536,288*((len(FLOW_NAMES)+2)//3)),(20,20,20)); d=ImageDraw.Draw(c)
for i,n in enumerate(FLOW_NAMES):
    x,y=(i%3)*512,(i//3)*288
    try: c.paste(Image.open(f'assets/concept/flow_m2/{n}.png').resize((512,288),Image.LANCZOS),(x,y))
    except FileNotFoundError: pass
    d.rectangle([x,y,x+110,y+16],fill=(0,0,0)); d.text((x+4,y+3),n,fill='white')
c.save('assets/concept/flow_m2/_모음.jpg',quality=88)
