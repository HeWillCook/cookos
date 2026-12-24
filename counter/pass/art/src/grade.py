import os,numpy as np
from scipy.ndimage import gaussian_filter, zoom
from PIL import Image
W,H=2880,1864
for d in('raw','out'):os.makedirs(d,exist_ok=True)
def lin(h):
    h=h.lstrip('#'); c=np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
    return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def aces(x):
    a=np.array([[.59719,.35458,.04823],[.07600,.90834,.01566],[.02840,.13383,.83777]])
    b=np.array([[1.60475,-.53108,-.07367],[-.10208,1.10813,-.00605],[-.00327,-.07276,1.07602]])
    v=x@a.T; v=(v*(v+.0245786)-.000090537)/(v*(.983729*v+.4329510)+.238081)
    return np.clip(v@b.T,0,1)
def grade(img,out,exposure=1.,bloom=.12,thresh=.8,vig=.25,top=.45,sat=1.,contrast=1.,grain=.006,size=None,radius=1.,calm=None):
    x=np.nan_to_num(np.asarray(img,np.float32),posinf=50)[...,:3].clip(0,80)*exposure
    h,w=x.shape[:2]; s=w/2880
    if bloom:
        hi=np.minimum(np.maximum(x-thresh,0),12)
        acc=0
        for r,k in ((6,.45),(22,.3),(80,.17),(220,.08)):
            r=r*s*radius; f=max(1,int(r/3))
            y=hi[:h//f*f,:w//f*f].reshape(h//f,f,w//f,f,3).mean((1,3)) if f>1 else hi
            y=gaussian_filter(y,(r/f,r/f,0),mode='nearest')
            if f>1:
                im=[np.asarray(Image.fromarray(y[...,c]).resize((w,h),Image.BICUBIC)) for c in range(3)]
                y=np.stack(im,-1)
            acc=acc+k*y
        x=x+bloom*6*np.maximum(acc,0)
    yy,xx=np.mgrid[0:h,0:w].astype(np.float32); u=(xx/w-.5)*2; v=(yy/h-.5)*2
    x=x*(1-vig*np.clip((u*u*.6+v*v*.6),0,1.3))[...,None]
    t=np.clip(yy/h/.13,0,1); t=t*t*(3-2*t); x=x*(1-top*(1-t))[...,None]
    if calm: # soft dark haze behind the menu bar: (solid until, clear by, brightness)
        a,b,dim=calm;soft=gaussian_filter(np.minimum(x,1.5),(45*s,190*s,0),mode='nearest')*dim
        t=np.clip((yy/h-a)/(b-a),0,1);t=(t*t*(3-2*t))[...,None];x=soft*(1-t)+x*t
    x=aces(x.astype(np.float64))
    l=(x@np.array([.2126,.7152,.0722]))[...,None]; x=np.clip(l+(x-l)*sat,0,1)
    x=np.where(x<=.0031308,12.92*x,1.055*x**(1/2.4)-.055)
    if contrast!=1: x=np.clip((x-.35)*contrast+.35,0,1)
    rng=np.random.default_rng(1); x=x+rng.normal(0,grain,(h,w,1))*(.4+x)+(rng.random((h,w,3))-rng.random((h,w,3)))/255
    im=Image.fromarray((np.clip(x,0,1)*255+.5).astype(np.uint8))
    if size: im=im.resize(size,Image.LANCZOS)
    im.save(out); return im
