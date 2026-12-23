import sys,numpy as np;from grade import *
w=sys.argv[1]
if w=='bh':
    import blackhole as m;im=m.make(W,H,8);np.save('raw/blackhole.npy',im.astype('f2'));grade(im,'out/blackhole.png',exposure=.72,bloom=.08,thresh=.9)
if w=='att':
    import attractor as m;b=m.make('dadras',W,H,2_400_000_000,T=8,ap=.012);grade(m.tone(b),'out/attractor.png',exposure=.68,bloom=.04,vig=.1,sat=1.35)
if w=='terr':
    import terrain as m;im=m.make(W,H,6,ro=(.25,.02,.17),aim=(.35,-.12),saz=.52);np.save('raw/terrain.npy',im.astype('f2'));grade(im,'out/terrain.png',exposure=1.)
if w=='fr':
    import fractal as m;im=m.make(0,W,H,8);np.save('raw/fractal.npy',im.astype('f2'));grade(im,'out/fractal.png',exposure=1.25)
if w=='liq':
    import liquid as m;im=m.make(W,H,8,(4,7),.95);np.save('raw/liquid.npy',im.astype('f2'));grade(im,'out/liquid.png',exposure=.5,bloom=.04,contrast=1.08,top=.6)
