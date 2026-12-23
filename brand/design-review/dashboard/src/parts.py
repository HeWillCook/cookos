# The loose parts The Pass puts on its plates: five chips in a row, then four screws. The app draws the lit rims.
import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
import chiplib
X=chiplib.X=lambda x:x/100-3.1
Y=chiplib.Y=lambda y:.6-y/100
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
def grill(x,q,mats,idle):
    well(q,x);silicon(x+26,q+26,44,44,.04,3,5,mats,idle)
    for i in range(3):
        for a in(x+7,x+75):bx(blk,a,q+12+i*25,14,21,-.1,.0,.01)
    for i in range(11):
        for k in(20,73):bx(gold,x+27+i*3.9,q+k,2,4,-.1,-.08,0)
def kitchen(x,q,mats,idle):
    well(q,x);silicon(x+9,q+12,42,72,.03,11,8,mats,idle);silicon(x+56,q+12,31,33,.03,12,7,mats,idle);silicon(x+56,q+51,31,33,.03,13,7,mats,idle)
COLD=[mat('c%d'%i,c,.3,.8) for i,c in enumerate(('#3a4150','#2c323e','#4a5263'))]
q=12
grill(4,q,HOT,.22);grill(108,q,COLD,.3);kitchen(212,q,FI,0);kitchen(316,q,COLD,.3)
x=420;well(q,x);bx(lid,x+8,q+8,80,80,-.1,.02,.04);bx(lid,x+15,q+15,66,66,.02,.08,.03);hat(g,ink,lid,X(x+48),Y(q+48),.08,.0125,0,[(ink,13,42.8,38,2.4),(glow('rb','#e84438',1.4),13,47.2,27,5.4),(glow('bb','#4f8dff',1.4),42.5,47.2,8.5,5.4)],.01)
bx(al,524,0,96,120,-.12,0,0)
for i in range(4):screw(548+i%2*48,36+i//2*48,.05)
g.build(30);cam((0,0,20),(0,0,0),50,ortho=6.2);bpy.context.scene.camera.rotation_euler=(0,0,0)
world('#20283a',.5);area((-8,8,6),(0,0,0),6,3600,'#cfdcff',size_y=3);area((9,-7,5),(0,-1,0),4,900,'#ffb08a');area((0,3,22),(0,0,0),16,4400,'#e8eeff',size_y=6)
shoot('parts',W=620,H=120,exposure=.8,bloom=.04,vig=0)
