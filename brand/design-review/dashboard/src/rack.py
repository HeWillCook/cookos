import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
reset();R=random.Random(7)
al=brushed('al','#c9ccce',.34,1,1,120,.08,.05);al2=brushed('al2','#9fa4a9',.3,1,120,1,.08,.05);dark=mat('dark','#0b0c0e',.5,.2);hole=mat('hole','#030304',.7);glass=mat('glass','#030405',.5,0,Specular_IOR_Level=.1);blk=mat('blk','#131518',.45,.3,bump=.06,bscale=90);tin=mat('tin','#d6dadd',.22,1);off=mat('off','#3a3c40',.35)
W=glow('w','#ffe2b8',14);RD=glow('r','#ff3b22',22);BL=glow('b','#4f86ff',20);hot=glow('hot','#ff4a1a',10)
bx(hole,-50,-50,1380,1000,-1.2,-1.,0)
for x in(0,1244):
    bx(blk,x,-20,36,940,-.4,-.1,.01)
    for i in range(24):bx(hole,x+12,8+i*38,12,14,-.12,-.095,.002)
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
    frame(36,y,1208,h,holes);bx(dark,38,y+2,1204,h-4,-.5,-.45,0)
    for x in(52,1228):
        for q in(y+18,y+h-18):screw(x,q)
def window(x,y,w,h):
    bx(blk,x,y,w,h,-.14,-.06,.0);bx(glass,x+3,y+3,w-6,h-6,-.07,-.05,.01)
def leds(x,y,w,n,v,on=W,h=8):
    p=w/n
    for i in range(n):bx(on if i<round(v*n) else off,x+i*p+1.2,y,p-2.4,h,-.03,.012,.005)
def fan(cx,cy,r,on):
    c=(X(cx),Y(cy));g.lathe(dark,[(r,-.44),(r,-.4)],64,(*c,0));s=[]
    for k in range(9):
        a0=k*2*math.pi/9
        pts=[(c[0]+q*math.cos(a0+t),c[1]+q*math.sin(a0+t)) for q,t in[(r*.3,0),(r*.6,.18),(r*.93,.28)]]+[(c[0]+q*math.cos(a0+t),c[1]+q*math.sin(a0+t)) for q,t in[(r*.93,.78),(r*.6,.66),(r*.3,.52)]]
        g.prism(blk,pts,-.36,-.3+.01*(k%3),.01)
    g.cyl(al2,(*c,-.36),r*.27,.12,40,.01)
    if on:g.ring(hot,(*c,-.3),r*.985,r*.955,.02,96,.002)
    for q in(.42,.62,.82,1.0):g.ring(tin,(*c,-.02),r*q+.011,r*q-.011,.03,96,.006)
    for a in(math.pi/4,3*math.pi/4):g.box(tin,(*c,-.012),(r*2.04,.03,.022),.006,a)
# Grill
fr=.80;bodies=[(912,184),(1104,184)]
unit(48,272,[(300,76,494,216)]);window(300,76,494,216)
for cx,cy in bodies:
    g.ring(blk,(X(cx),Y(cy),0),fr+.09,fr,.02,96,.006);g.lathe(hole,[(fr,.001),(fr,.002)],96,(X(cx),Y(cy),0));
    MZ=g.M;g.M=Matrix.Translation((0,0,.42));fan(cx,cy,fr,D['grill']['GPU']>.5);g.M=MZ
    for a in(45,135,225,315):screw(cx+100*math.cos(math.radians(a)),cy+100*math.sin(math.radians(a)),.045)
# Kitchen
unit(326,186,[(300,342,884,154)])
for n,x,w,c in(('stove',304,480,16),('oven',790,192,4),('pantry',988,192,4)):
    bx(al2,x,346,w,146,-.3,-.04,.02);bx(hole,x+12,398,w-24,56,-.045,-.034,.0)
    q=int((w-24)/9);p=(w-24)/q
    for i in range(q):
        for j in range(6):g.box(blk,(X(x+12+i*p+p/2+(j%2)*p/2-2),Y(402.5+j*9.4),-.03),(.062,.066,.016),.002)
    u,t=D['vm'][n];leds(x+12,468,w-24,c,round(u)/c,W,9);bx(tin,x+w-46,356,34,8,-.04,.06,.02)
# Counter: a port for each project that is only here
unit(518,206,[(300,546,286,150)]);window(300,546,286,150)
for i in range(14):
    x,y=618+(i%7)*82,548+(i//7)*78
    bx(hole,x,y,46,34,-.0,.002,0);frame(x-3,y-3,52,40,[(x+2,y+2,42,24),(x+13,y+26,20,8)],blk,0,.03)
    for k in range(8):bx(mat('gold','#d9a552',.3,1),x+7+k*4.1,y+3,2,9,0,.006,0)
    bx(glow('bp','#2f6dff',5) if i in(0,7,8,9) else glow('wp','#ffb060',3),x+54,y+1,7,7,0,.02,.004)
# Sous
unit(730,150,[])
for i,k in enumerate(D['sous']):
    x,y=300+(i%2)*452,784+(i//2)*52;bx(hole,x-5,y-5,434,20,-.0,.002,0);leds(x,y,424,50,D['sous'][k],BL,10)
g.build(30);top()
world('#20283a',.5);area((-8,8,7),(0,0,0),7,2600,'#dfe8ff',size_y=3);area((9,-7,5),(0,-1,0),4,900,'#ff8a5c');area((0,3,22),(0,0,0),14,2600,'#e8eeff',size_y=5)
shoot('rack',exposure=.40,bloom=.05,vig=.2)
