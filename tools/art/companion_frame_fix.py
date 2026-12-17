import sys,os
import numpy as np
from PIL import Image
G='C:/Users/USER/Desktop/koreanmap/game/'
D=G+'assets/_drafts/companion_comfy3/'
def key(im):
    a=np.asarray(im.convert('RGB')).astype(int)
    r,g,b=a[...,0],a[...,1],a[...,2]
    bg=(r>170)&(b>170)&(g<g.max()*0+200)&((r+b)/2-g>70)
    return bg
def fix(src,cid,H=58):
    ref=Image.open(G+'assets/characters/%s/idle.png'%cid).convert('RGBA')
    ra=np.asarray(ref); m=ra[...,3]>0
    ys,xs=np.where(m); rb=(xs.min(),ys.min(),xs.max(),ys.max())
    pal=np.unique(ra[m][:,:3],axis=0)
    im=Image.open(src).convert('RGB'); bg=key(im)
    from scipy import ndimage
    fg=~bg; fg=ndimage.binary_opening(fg,iterations=2); lab,n=ndimage.label(fg)
    if n>1:
        sz=ndimage.sum(fg,lab,range(1,n+1)); fg=lab==(1+int(np.argmax(sz)))
    ys,xs=np.where(fg); x0,y0,x1,y1=xs.min(),ys.min(),xs.max()+1,ys.max()+1
    arr=np.asarray(im).copy(); al=(fg*255).astype(np.uint8)
    rgba=Image.fromarray(np.dstack([arr,al])).crop((x0,y0,x1,y1))
    h=y1-y0; w=x1-x0; th=H; tw=max(1,round(w*th/h))
    small=rgba.resize((tw,th),Image.BOX)
    sa=np.asarray(small).copy(); a=sa[...,3]>127
    # snap colours to reference palette
    px=sa[...,:3].reshape(-1,3).astype(int)
    d=((px[:,None,:]-pal[None,:,:].astype(int))**2).sum(-1)
    sa[...,:3]=pal[d.argmin(1)].reshape(sa[...,:3].shape)
    sa[...,3]=np.where(a,255,0)
    sm=Image.fromarray(sa).resize((tw*2,th*2),Image.NEAREST)
    out=Image.new('RGBA',(128,128),(0,0,0,0))
    cx=(rb[0]+rb[2])//2; fy=rb[3]+1
    out.alpha_composite(sm,(max(0,min(128-sm.width,cx-sm.width//2)),max(0,fy-sm.height)))
    return out
if __name__=='__main__':
    sheet=Image.new('RGBA',(128*5*3,128*4*3),(50,70,90,255))
    row=0
    for cid in ('cp_yisunsin','cp_nadaeyong'):
        for kind in ('k','s'):
            ref=Image.open(G+'assets/characters/%s/idle.png'%cid).convert('RGBA').resize((384,384),Image.NEAREST)
            sheet.alpha_composite(ref,(0,384*row))
            for i in range(4):
                f=fix(D+'%s_%s%d.png'%(cid,kind,i),cid); f.save(D+'%s_%s%d_fix.png'%(cid,kind,i))
                sheet.alpha_composite(f.resize((384,384),Image.NEAREST),(384*(i+1),384*row))
            row+=1
    sheet.convert('RGB').save(D+'fix_sheet.png'); print('done')