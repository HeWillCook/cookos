import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
import chiplib
X=chiplib.X=lambda x:x/100-5.2
Y=chiplib.Y=lambda y:3.8-y/100
reset();R=random.Random(7)
al=brushed('al','#1b1e25',.4,1,1,120,.08,.05);al2=brushed('al2','#9fa4a9',.3,1,120,1,.08,.05);dark=mat('dark','#0b0c0e',.5,.2);hole=mat('hole','#030304',.7);glass=mat('glass','#030405',.5,0,Specular_IOR_Level=.1);blk=mat('blk','#131518',.45,.3,bump=.06,bscale=90);tin=mat('tin','#d6dadd',.22,1);off=mat('off','#3a3c40',.35)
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
def unit(y,h,holes):
    frame(10,y,1020,h,holes);bx(dark,12,y+2,1016,h-4,-.5,-.45,0)
    for x in(1019,):
        for q in(y+11,y+h-11):screw(x,q,.045)
def window(x,y,w,h):
    bx(blk,x,y,w,h,-.14,-.06,.0);bx(glass,x+3,y+3,w-6,h-6,-.07,-.05,.01)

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
U1,U2,U3,U4=(240,136),(380,128),(512,128),(644,112)
unit(4,232,[(16,40,994,192)]);window(16,40,994,192)
for (y,h),wx in((U1,428),(U2,428),(U3,428),(U4,754)):
    t=y+(h-96)//2;unit(y,h,[(26,t,96,96),(262,y+13,wx,h-26)]);window(262,y+13,wx,h-26)
y=U1[0]+20;well(y,RIM('r1','#ff4a20',9));silicon(52,y+26,44,44,.04,3,5,HOT,.22)
for i in range(3):
    for x in(33,101):bx(blk,x,y+12+i*25,14,21,-.1,.0,.01)
for i in range(11):
    for q in(20,73):bx(gold,53+i*3.9,y+q,2,4,-.1,-.08,0)
y=U2[0]+16;well(y,RIM('r2','#ffb52e',7));bx(lid,34,y+8,80,80,-.1,.02,.04);bx(lid,41,y+15,66,66,.02,.08,.03);hat(g,ink,lid,X(74),Y(y+48),.08,.0125,0,[(ink,13,42.8,38,2.4),(glow('rb','#e84438',1.4),13,47.2,27,5.4),(glow('bb','#4f8dff',1.4),42.5,47.2,8.5,5.4)],.01)
y=U3[0]+16;well(y,RIM('r3','#ffb52e',7));silicon(35,y+12,42,72,.03,11,8,FI);silicon(82,y+12,31,33,.03,12,7,FI);silicon(82,y+51,31,33,.03,13,7,FI)
y=U4[0]+8;well(y,RIM('r4','#4f86ff',8))
for i in range(14):
    for j in range(14):
        if max(abs(i-6.5),abs(j-6.5))>3.6:g.cyl(gold,(X(36+i*5.9),Y(y+10+j*5.9),-.1),.018,.012,12,.003)
for i in range(5):
    for j in range(3):bx(cer if (i+j)%4 else blk,59+i*6.2,y+36+j*8.5,4,6,-.1,-.02,.006)
g.build(30);cam((0,0,20),(0,0,0),50,ortho=10.4);bpy.context.scene.camera.rotation_euler=(0,0,0)
world('#20283a',.5);area((-7,7,6),(0,0,0),6,2600,'#cfdcff',size_y=3);area((8,-6,5),(0,-1,0),4,900,'#ff9a6c');area((0,3,22),(0,0,0),14,3000,'#e8eeff',size_y=5)
shoot('rack2',W=1040,H=760,exposure=.8,bloom=.05,vig=.12)
