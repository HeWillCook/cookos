import sys,json,os,glob,numpy as np,OpenEXR
from grade import grade
for n in sys.argv[1:]:
    f=OpenEXR.File(f'out/{n}.exr').channels();p=np.array((f.get('RGB') or f['RGBA']).pixels,np.float32)[...,:3]
    a=dict(exposure=1.,bloom=.07,vig=.15,top=0,grain=.003,radius=1.3);a.update(json.load(open(f'out/{n}.grade')));grade(p,f'out/{n}.png',**a).save(f'out/{n}.jpg',quality=92);os.remove(f'out/{n}.png');os.remove(f'out/{n}.exr')
