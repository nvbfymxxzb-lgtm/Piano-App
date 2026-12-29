#!/usr/bin/env python3
"""Makes hand pictures for keys that have none yet, out of the ones that have.

The first 504 pictures were rendered from one jointed 3D hand (docs/design/hands-study/jointed/README.md). A new song can
ask for a shape that is not among them, mostly one finger half a white key along. This takes the nearest picture of the
same hand, turns the finger that is off its key at its knuckle (and bends it a little more or less, which from above is a
shorter or longer finger) and leaves everything else as it is. The colours are the picture's own.

    python3 -B tools/hand-pictures/bend.py --sheet /tmp/sheet W_x_5_x_x_10R ...   look first: draws them on sheets, saves nothing
    python3 -B tools/hand-pictures/bend.py                                       makes the ones in pictures.txt that are missing
    python3 -B tools/hand-pictures/bend.py --all                                  makes every one in pictures.txt again

Names: W or B for the thumb's key (white, black), then for fingers 1 to 5 the way from the thumb's key in half white keys,
x for a finger that plays nothing, then the hand (a seventh part, _2, takes the place of a first picture that strains). pictures.txt may name the picture to start from after a space.
Look at every new picture before keeping it. Needs numpy and Pillow.
"""
import argparse, collections, functools, json, pathlib
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw

HERE = pathlib.Path(__file__).resolve().parent
D = HERE.parents[1] / 'PianoCore/Sources/PracticeEngine/HandPoses'
idx = json.loads((D / 'index.json').read_text())
FIRST = {n: q for n, q in idx.items() if not q.get('added')}   # new ones are never made out of new ones
U=32;RATIO=96/23.36
@functools.lru_cache(None)
def rgba(n): return np.array(Image.open(D/(n+'.png')).convert('RGBA')).astype(np.float32)
def px(n,t): q=idx[n];s=-1 if n[-1]=='L' else 1;return np.array([(s*t[0]-q['x'])*U,(-t[1]-q['y'])*U])
@functools.lru_cache(None)
def axes(n):
    """For each finger: points down its middle from the tip to the web, then the knuckle."""
    a=rgba(n)[:,:,3]>90;H,Wd=a.shape;out=[]
    tips=[px(n,t) for t in idx[n]['tips']]
    for f in range(5):
        cx,cy=tips[f];y=int(round(cy))+3;pts=[];ws=[];x=cx
        while y<H-1:
            xi=int(np.clip(round(x),0,Wd-1))
            if not a[y,xi]: break
            l=r=xi
            while l>0 and a[y,l-1]: l-=1
            while r<Wd-1 and a[y,r+1]: r+=1
            wd=r-l+1
            if len(ws)>6 and wd>1.45*np.median(ws): break
            if wd>62: break
            x=(l+r)/2;pts.append((x,y));ws.append(wd);y+=1
        if len(pts)<14: out.append(None);continue
        P=np.array(pts,float);web=P[-1];k=min(len(P)-1,40);d=web-P[-1-k];d/=np.linalg.norm(d)
        out.append((P,web+d*(20 if f else 30),len(P)))
    return tuple(out)
def window(key,tips):
    """Baselines (in white keys) with every black pad on its key and every white one on its key, in front or between."""
    lo,up=-9,99;bl=.52*RATIO
    for f,o,b in key:
        d=tips[f-1][1]
        if b: lo=max(lo,d+.66);up=min(up,d+bl-.04)
        else: lo=max(lo,d+.12*RATIO);up=min(up,d+RATIO-.04)
    return lo,up
def curl(t):
    """How far a middle finger is tucked in behind its neighbours."""
    return 1.5*sum(max(0,(t[i-1][1]+t[i+1][1])/2-t[i][1]-(0 if i==2 else .5)) for i in (2,))+1.5*sum(max(0,t[2][1]-t[i][1]-1.3) for i in (1,3))+sum(3 for i in (1,2,3) if t[i+1][0]-t[i][0]<.55)
def plan(hd,key,base=None):
    best=[]
    for n in FIRST:
        if n[-1]!=hd or base and n!=base: continue
        t=[list(x) for x in idx[n]['tips']];mv=[f for f,o,b in key if abs(t[f-1][0]-o/2)>.02];ax=axes(n)
        if any(abs(t[f-1][0]-o/2)>1.6 for f,o,b in key) or any(ax[f-1] is None or ax[f-1][2]<34 for f in mv): continue
        s=-1 if hd=='L' else 1;cost=0;q=idx[n]
        for f,o,b in key:
            if f not in mv: continue
            K=ax[f-1][1];Kx,Ky=s*(K[0]/U+q['x']),-(K[1]/U+q['y'])   # knuckle in tip coordinates
            L=np.hypot(t[f-1][0]-Kx,t[f-1][1]-Ky);dx=o/2-Kx
            if abs(dx)>=L*.97: cost+=9;continue
            y=Ky+np.sqrt(L*L-dx*dx);cost+=(abs(t[f-1][0]-o/2)*1.0)**2*3+.25;t[f-1]=[o/2,y,L]
        lo,up=window(key,t)
        if lo>up:   # shorten or lengthen moved fingers a little
            for f in mv:
                b=[k[2] for k in key if k[0]==f][0]
                y=t[f-1][1]+((up-lo-.02) if b else (up-lo-.02) if t[f-1][1]+.12*RATIO>=lo-1e-6 else (lo-up+.02))
                cost+=abs(y-t[f-1][1])*1.2;t[f-1][1]=y;lo,up=window(key,t)
                if lo<=up: break
            if lo>up: cost+=5
        busy=[k[0] for k in key]
        for f in (2,3,4,2,3,4):   # a resting finger makes room for one that moved
            if f in busy or ax[f-1] is None or ax[f-1][2]<34: continue
            for o in (f-1,f+1):
                if o not in mv or np.hypot(t[f-1][0]-t[o-1][0],t[f-1][1]-t[o-1][1])>=.8: continue
                K=ax[f-1][1];K=(s*(K[0]/U+q['x']),-(K[1]/U+q['y']));L=np.hypot(t[f-1][0]-K[0],t[f-1][1]-K[1])
                for step in range(1,40):
                    X=t[f-1][0]+(f-o)*step*.03;Y=K[1]+np.sqrt(max(L*L-(X-K[0])**2,0))
                    if np.hypot(X-t[o-1][0],Y-t[o-1][1])>=.8: break
                t[f-1]=[X,Y];mv=sorted(set(mv)|{f});cost+=.3
        gaps=[np.hypot(t[i][0]-t[j][0],t[i][1]-t[j][1]) for i in range(5) for j in range(i)]
        if min(gaps)<.76: cost+=4
        xs=[u[0] for u in t]
        if any(xs[i+1]-xs[i]<.3 for i in range(1,4)): cost+=3
        idlebad=sum(1 for i in range(5) if (i+1) not in [k[0] for k in key] and n[2:-1].split('_')[i] not in('x',));cost+=.15*idlebad
        if (n[0]=='B')!=any(b for f,o,b in key if f in(1,5)): cost+=.2
        cost+=curl(t)
        best.append((float(cost),n,[u[:2] for u in t],mv))
    return min(best) if best else None
def bend(n,t,mv):
    im=rgba(n);H,Wd=im.shape[:2];ax=axes(n);pad=24
    P=[];Q=[]
    kn=[a[1] for a in ax if a is not None]
    new=[px(n,x) for x in t];old=[px(n,x) for x in idx[n]['tips']]
    for f in range(5):
        if ax[f] is None: P.append(old[f]);Q.append(old[f]);continue
        pts=ax[f][0][::5];K=ax[f][1];pts=np.vstack([old[f][None],pts,ax[f][0][-1:],K[None]])
        q=pts.copy()
        if f+1 in mv:
            a,b=old[f]-K,new[f]-K;th=np.arctan2(b[1],b[0])-np.arctan2(a[1],a[0]);k=np.hypot(*b)/np.hypot(*a);c,s=np.cos(th),np.sin(th)
            ax_=a/np.hypot(*a);v=pts-K;al=v@ax_;v=v+np.outer(al*(k-1),ax_);q=K+v@np.array([[c,s],[-s,c]])
        P+=list(pts);Q+=list(q)
    top=max(k[1] for k in kn)
    msk=im[:,:,3]>90
    for y in range(int(min(k[1] for k in kn))+14,H,13):
        for x in range(0,Wd,13):
            if msk[y,x] and all(np.hypot(x-k[0],y-k[1])>13 for k in kn) and y>np.interp(x,sorted(k[0] for k in kn),[k[1] for k in sorted(kn,key=lambda k:k[0])])+8: P.append((x,y));Q.append((x,y))
    P=np.array(P,float);Q=np.array(Q,float)
    yy,xx=np.mgrid[-pad:H,-pad:Wd+pad];V=np.stack([xx.ravel(),yy.ravel()],1).astype(np.float32)
    out=np.empty_like(V)
    for i in range(0,len(V),8000):   # rigid moving least squares, from the new picture back to the old
        v=V[i:i+8000];d=((v[:,None]-Q[None])**2).sum(2)+.5;w=1/d**1.6;W_=w.sum(1,keepdims=True)
        ps=(w@Q)/W_;qs=(w@P)/W_;ph=Q[None]-ps[:,None];qh=P[None]-qs[:,None]
        A=(w*(ph*qh).sum(2)).sum(1);B=(w*(ph[...,0]*qh[...,1]-ph[...,1]*qh[...,0])).sum(1);m=np.hypot(A,B)+1e-9;c,s=A/m,B/m
        r=v-ps;out[i:i+8000]=np.stack([c*r[:,0]-s*r[:,1],s*r[:,0]+c*r[:,1]],1)+qs
    # bilinear, with the colour weighted by its cover, so no dark or light rim
    pre=im.copy();pre[:,:,:3]*=im[:,:,3:]/255;pre=np.pad(pre,((2,2),(2,2),(0,0)))
    X=np.clip(out[:,0]+2,0,Wd+2.99);Y=np.clip(out[:,1]+2,0,H+2.99);x0,y0=X.astype(int),Y.astype(int);fx,fy=(X-x0)[:,None],(Y-y0)[:,None]
    g=lambda a,b:pre[np.minimum(b,H+3),np.minimum(a,Wd+3)]
    r=(g(x0,y0)*(1-fx)*(1-fy)+g(x0+1,y0)*fx*(1-fy)+g(x0,y0+1)*(1-fx)*fy+g(x0+1,y0+1)*fx*fy).reshape(H+pad,Wd+2*pad,4)
    r[:,:,:3]=np.where(r[:,:,3:]>0,r[:,:,:3]*255/np.maximum(r[:,:,3:],1),0)
    r=np.clip(r+.5,0,255).astype(np.uint8);r[r[:,:,3]<6]=0
    ys,xs=np.nonzero(r[:,:,3]);y0,x0,x1=ys.min(),xs.min(),xs.max()+1;q=idx[n]
    r=r[y0:,x0:x1];h,w=r.shape[:2]
    meta=dict(height=h/U,tips=[[round(float(a),4),round(float(b),4)] for a,b in t],width=w/U,x=q['x']+(x0-pad)/U,y=q['y']+(y0-pad)/U)
    return Image.fromarray(r),meta
def parse(name):
    """The hand, and for each playing finger its key's place in half white keys and whether it is black."""
    p=name[:-1].split('_');white=p[0]=='W'
    return name[-1],[(f,int(o),(int(o)%2==1)==white) for f,o in enumerate(p[1:6],1) if o!='x']
def make(job):
    name,base=job;hd,key=parse(name);p=plan(hd,key,base)
    if not p: return name,None
    im,m=bend(p[1],p[2],p[3]);return name,(p[1],p[3],im,m,*small(im,p[1]))
def small(im,base):
    """The picture in the 256 colours of the one it was made from, like the first ones. Errors go to the neighbours."""
    src=Image.open(D/(base+'.png'));pal=np.array(src.getpalette('RGB'),float).reshape(-1,3)
    see=src.info.get('transparency',b'');see=np.array(list(see)+[255]*(len(pal)-len(see)),float)[:len(pal)] if isinstance(see,bytes) else np.where(np.arange(len(pal))==see,0,255.)
    P=np.concatenate([pal*see[:,None]/255,see[:,None]],1);a=np.array(im,float);a[:,:,:3]*=a[:,:,3:]/255;h,w=a.shape[:2]
    out=np.zeros((h,w),np.uint8);clear=int(np.argmin(see));err=np.zeros((h+1,w+2,4))
    for y in range(h):
        for x in range(w):
            if a[y,x,3]==0: out[y,x]=clear;continue
            v=a[y,x]+err[y,x+1]*.75;k=int(((P-v)**2).sum(1).argmin());out[y,x]=k;e=v-P[k]
            err[y,x+2]+=e*7/16;err[y+1,x]+=e*3/16;err[y+1,x+1]+=e*5/16;err[y+1,x+2]+=e/16
    r=Image.fromarray(out,'P');r.putpalette(pal.astype(np.uint8).tobytes());return r,bytes(see.astype(np.uint8))
def sheets(made,out):
    out=pathlib.Path(out);out.mkdir(parents=True,exist_ok=True)
    for pg in range(0,len(made),18):
        sh=Image.new('RGB',(1800,1200),'white');d=ImageDraw.Draw(sh)
        for i,(n,(base,moved,im,m,_,_)) in enumerate(made[pg:pg+18]):
            x,y=i%6*300,i//6*400;sh.paste(im,(x+15,y+40),im);s=-1 if n[-1]=='L' else 1;act=[k[0] for k in parse(n)[1]]
            for f,t in enumerate(m['tips'],1):
                cx=x+15+(s*t[0]-m['x'])*U;cy=y+40+(-t[1]-m['y'])*U
                d.ellipse([cx-4,cy-4,cx+4,cy+4],outline='red' if f in moved else 'blue' if f in act else 'gray',width=2)
            d.text((x+5,y+3),n,fill='black');d.text((x+5,y+17),'from '+base,fill='gray')
        sh.save(out/f'sheet-{pg//18+1}.png')
def main():
    a=argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('names',nargs='*');a.add_argument('--all',action='store_true');a.add_argument('--sheet');o=a.parse_args()
    lines=o.names or [l for l in (HERE/'pictures.txt').read_text().splitlines() if l and l[0]!='#']
    jobs=[(l.split()+[None])[:2] for l in lines]
    if not (o.names or o.all): jobs=[j for j in jobs if j[0] not in idx]
    for n,_ in jobs:
        if n in FIRST: raise SystemExit(n+' is one of the first pictures')
    with Pool(4) as pool: made=pool.map(make,jobs)
    for n,r in made:
        if not r: raise SystemExit('no picture comes near '+n)
    if o.sheet: return sheets(made,o.sheet)
    if o.names: raise SystemExit('put them in pictures.txt, or look at them with --sheet')
    for n,(_,_,_,m,p,see) in made:
        p.save(D/(n+'.png'),optimize=True,transparency=see);idx[n]=dict(m,added=True)
    (D/'index.json').write_text(json.dumps(idx,sort_keys=True,separators=(',',':')))
    print(len(made),'made')
if __name__=='__main__': main()
