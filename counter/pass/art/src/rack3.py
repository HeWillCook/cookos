import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
import chiplib
X=chiplib.X=lambda x:x/100-6.4
Y=chiplib.Y=lambda y:4.8-y/100
reset();R=random.Random(7)
al=brushed('al','#1d2129',.4,1,1,120,.08,.05);al2=brushed('al2','#9fa4a9',.3,1,120,1,.08,.05);dark=mat('dark','#0b0c0e',.5,.2);hole=mat('hole','#030304',.7);glass=mat('glass','#030405',.5,0,Specular_IOR_Level=.1);blk=mat('blk','#131518',.45,.3,bump=.06,bscale=90);tin=mat('tin','#d6dadd',.22,1);off=mat('off','#3a3c40',.35)
W=glow('w','#ffe2b8',14);RD=glow('r','#ff3b22',22);BL=glow('b','#4f86ff',20);hot=glow('hot','#ff4a1a',10)
bx(hole,-50,-50,1300,1000,-1.2,-1.,0)
def screw(x,y,r=.062):
    g.lathe(tin,[(r,0),(r,.03),(r*.8,.05)],28,(X(x),Y(y),0));a=R.random()*3
    for k in range(2):g.box(hole,(X(x),Y(y),.05),(r*1.2,.018,.012),.001,a+k*math.pi/2)
def frame(x,y,w,h,holes,m=al,z0=-.12,z1=0.):
    """A plate with square openings, cut into strips."""
    ys=sorted({y,y+h}|{b for hx,hy,hw,hh in holes for b in(hy,hy+hh)})
    for a,b in zip(ys[:-1],ys[1:]):
        o=sorted((hx,hx+hw) for hx,hy,hw,hh in holes if hy<=a and hy+hh>=b);c=x
        for p,q in o+[(x+w,x+w)]:
            if p-c>.1:bx(m,c,a,p-c,b-a,z0,z1,0)
            c=q
edge=mat('edge','#59616f',.3,1);edge2=mat('edge2','#2b303a',.35,1)
def trim(x,y,w,h,m=edge,t=1.6,z=.03):
    """A thin raised lip around a plate, so every part has an edge that catches the light."""
    for a,b,c,d in((x,y,w,t),(x,y+h-t,w,t),(x,y,t,h),(x+w-t,y,t,h)):bx(m,a,b,c,d,-.02,z,.006)
def unit(x,y,w,h,holes,ears=(1,1)):
    frame(x,y,w,h,holes);bx(dark,x+2,y+2,w-4,h-4,-.5,-.45,0);trim(x,y,w,h)
    for e,ex in zip(ears,(x+11,x+w-11)):
        if e:
            for q in(y+14,y+h-14):screw(ex,q,.05)
def window(x,y,w,h):
    bx(glass,x,y,w,h,-.09,-.07,0);trim(x-1.5,y-1.5,w+3,h+3,edge2,2.2,.012)
def slot(x,y,w,h):
    bx(mat('slot','#0e1116',.5,.3),x,y,w,h,-.07,-.05,0);trim(x-1,y-1,w+2,h+2,edge2,1.6,.01)
FI=[mat('film%d'%i,film(200+i*28,.75,sat=.8),.24,1) for i in range(11)];sub=mat('sub','#0e1517',.35,.2);sil=mat('sil','#262b36',.18,1);gold=mat('gold','#d9a552',.28,1);cop=mat('cop','#a7623a',.3,1);lid=brushed('lid','#b9bec6',.3,1,1,60,.08,.03);ink=mat('ink','#101216',.4,.3);cer=mat('cer','#8a6a48',.5)
HOT=[glow('h%d'%i,c,s) for i,(c,s) in enumerate((('#ff2a10',5),('#ff5a1c',7),('#ff8a34',7)))]
def silicon(x,y,w,h,z,seed,lim,mats,idle=0):
    r=random.Random(seed);bx(sil,x,y,w,h,z-.12,z,.008)
    for a,b,c,d in split(x+1.5,y+1.5,w-3,h-3,r,lim,[]):
        m=dark if r.random()<idle else r.choice(mats);n=max(1,int(c/2.2))
        for k in range(n):bx(m,a+.4+k*(c-.8)/n,b+.4,(c-.8)/n*.7,d-.8,z,z+.008,0)
def well(y,rim):
    bx(hole,26,y,96,96,-.3,-.2,0);bx(sub,30,y+4,88,88,-.2,-.1,.02)
    for x_,y_,w_,h_ in((26,y,96,2),(26,y+94,96,2),(26,y,2,96),(120,y,2,96)):bx(rim,x_,y_,w_,h_,-.03,-.01,0)
RIM=lambda n,c,s:glow(n,c,s)

def well(y,x=34):
    bx(hole,x,y,96,96,-.3,-.2,0);bx(sub,x+4,y+4,88,88,-.2,-.1,.02)
U=[(6,240),(250,204),(458,296),(758,196)]
# Jobs
unit(8,6,1264,240,[(30,40,1220,198)]);window(30,40,1220,198)
# Grill
y=250;unit(8,y,1264,204,[(34,264,96,96),(276,260,640,50),(276,318,640,128)]);slot(276,260,640,50);window(276,318,640,128);well(264)
q=264;silicon(60,q+26,44,44,.04,3,5,HOT,.22)
for i in range(3):
    for x in(41,109):bx(blk,x,q+12+i*25,14,21,-.1,.0,.01)
for i in range(11):
    for k in(20,73):bx(gold,61+i*3.9,q+k,2,4,-.1,-.08,0)
# Kitchen: one box, three machines in it
B=[276,603,930]
unit(8,458,1264,296,[(34,472,96,96)]+[(b-2,464,323,284) for b in B])
well(472);q=472;silicon(43,q+12,42,72,.03,11,8,FI);silicon(90,q+12,31,33,.03,12,7,FI);silicon(90,q+51,31,33,.03,13,7,FI)
for b in B:
    frame(b,466,319,280,[(b+8,474,303,48),(b+8,568,303,102)],al,-.1,.0);trim(b,466,319,280);bx(dark,b+2,468,315,276,-.5,-.45,0);slot(b+8,474,303,48);window(b+8,568,303,102)
# Counter and Sous
unit(8,758,756,196,[(34,772,96,96),(276,768,474,48),(276,824,240,122)],(1,0));slot(276,768,474,48);window(276,824,240,122);well(772)
q=772;bx(lid,42,q+8,80,80,-.1,.02,.04);bx(lid,49,q+15,66,66,.02,.08,.03);hat(g,ink,lid,X(82),Y(q+48),.08,.0125,0,[(ink,13,42.8,38,2.4),(glow('rb','#e84438',1.4),13,47.2,27,5.4),(glow('bb','#4f8dff',1.4),42.5,47.2,8.5,5.4)],.01)
unit(768,758,504,196,[(782,768,468,48),(782,850,468,96)],(0,1));slot(782,768,468,48);window(782,850,468,96)
g.build(30);cam((0,0,20),(0,0,0),50,ortho=12.8);bpy.context.scene.camera.rotation_euler=(0,0,0)
world('#20283a',.5);area((-8,8,6),(0,0,0),6,3600,'#cfdcff',size_y=3);area((9,-7,5),(0,-1,0),4,900,'#ffb08a');area((0,3,22),(0,0,0),16,4400,'#e8eeff',size_y=6)
shoot('rack3',W=1280,H=960,exposure=.8,bloom=.04,vig=.08)
