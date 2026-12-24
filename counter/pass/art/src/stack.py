import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
reset();R=random.Random(5)
blk=mat('blk','#0e1013',.4,.3,rvar=.08);sub=mat('sub','#10181a',.35,.2);lid=brushed('lid','#aab0b8',.3,1,1,60,.08,.03);gold=mat('gold','#dba550',.26,1,rvar=.08);cop=mat('cop','#a7623a',.3,1);stl=mat('stl','#7f8c9c',.24,1);dk=mat('dk','#1b1f26',.3,.8);off=mat('off','#23262c',.4,.2);sil=mat('sil','#262b36',.18,1)
RD=glow('r','#ff3a20',16);CO=glow('c','#4f86ff',15);WM=glow('w','#ffc48a',8);hot=[glow('h%d'%i,c,s) for i,(c,s) in enumerate((('#ff2a10',7),('#ff5a1c',9),('#ff8a34',9)))]
wh=mat('chalk','#f1f3f5',.4,0,emit='#f1f3f5',es=.22);ink=mat('ink','#101216',.4,.3)
S=4.1;H=S/2;Z=[4.65,2.65,.5,-1.55]
FI=[mat('f%d'%i,film(200+i*28,.75,sat=.75),.22,1) for i in range(11)]
def slab(m,z,h,s=S,b=.03):g.box(m,(0,0,z-h/2),(s,s,h),b)
def edges(z,h,a,b,ma,mb,n=40):
    """The two edges that face you are meters: a fills the left one, b the right one. Both fill away from the front corner."""
    for i in range(n):
        q=-H+.09+(i+.5)*(S-.18)/n;w=(S-.18)/n*.66
        g.box(ma if i<round(a*n) else off,(-H-.004,q,z-h/2),(.03,w,.075),.004);g.box(mb if i<round(b*n) else off,(q,-H-.004,z-h/2),(w,.03,.075),.004)
T=.3
for z in Z:slab(blk,z,T)
# 1 lid
slab(lid,Z[0]+.1,.12,S-.28,.05);slab(lid,Z[0]+.2,.14,S-.9,.06);hat(g,ink,lid,0,0,Z[0]+.2,.052,-math.pi/4,[(ink,13,42.8,38,2.4),(glow('r2','#e84438',1.6),13,47.2,27,5.4),(glow('b2','#4f8dff',1.6),42.5,47.2,8.5,5.4)],.02)
C=D['counter'];edges(Z[0],T,C['Disk'],C['Memory'],RD,CO)
# 2 GPU
z=Z[1];slab(sub,z+.02,.03,S-.12,.01);g.box(sil,(0,0,z+.1),(1.9,1.9,.18),.01)
n=0
for i in range(7):
    for j in range(4):
        x0,y0=-.88+i*.252,-.86+j*.435;on=n!=17;n+=1
        for a,b,c,d in split(x0,y0,.235,.41,R,.05,[]):g.box(R.choice(hot) if on and R.random()<.72 else dk,(a+c/2,b+d/2,z+.2),(c-.012,d-.012,.03),0)
v=D['grill']['VRAM']*6;k=0
for sx in(-1,1):
    for j in range(3):
        on=k<round(v);k+=1;c=(sx*1.52,-1.25+j*1.25,z+.1);g.box(blk,c,(.62,.95,.18),.02);g.box(CO if on else off,(c[0]-sx*.36,c[1],z+.05),(.03,.8,.03),0)
for i in range(16):
    for s in(-1,1):g.box(gold,(-.95+i*.127,s*1.12,z+.05),(.06,.1,.05),.005);g.box(cop,(-.95+i*.127,s*1.7,z+.04),(.03,.55,.012),0)
edges(z,T,D['grill']['GPU'],D['grill']['Heat'],RD,RD)
# 3 the VMs
z=Z[2];slab(stl,z+.03,.04,S-.2,.01)
for i in range(58):
    q=-H+.16+i*(S-.32)/57;g.box(cop if i%3 else gold,(q,0,z+.034),(.014,S-.3,.008),0)
def chiplet(x,y,w,h,u,t,seed):
    r=random.Random(seed);g.box(sil,(x,y,z+.14),(w,h,.2),.01)
    for a,b,c,d in split(x-w/2+.04,y-h/2+.04,w-.08,h-.08,r,.11,[]):
        m=r.choice(FI);n=max(1,int(c/.034))
        for q in range(n):g.box(m,(a+(q+.5)*c/n,b+d/2,z+.245),(c/n*.6,d-.02,.012),0)
chiplet(-.95,.0,1.7,3.3,11,16,1);chiplet(1.0,.88,1.55,1.5,2,4,2);chiplet(1.0,-.88,1.55,1.5,3,4,3)
K_=D['kitchen'];edges(z,T,K_['CPU'],K_['Memory'],CO,CO)
# 4 substrate
z=Z[3];slab(sub,z+.02,.03,S-.12,.01)
for i in range(30):
    for j in range(30):
        x,y=-H+.2+i*(S-.4)/29,-H+.2+j*(S-.4)/29
        if max(abs(x),abs(y))>.95:g.cyl(gold,(x,y,z+.03),.036,.012,12,.003)
for i in range(9):
    for j in range(5):g.box(mat('cer','#8a6a48',.5) if (i+j)%4 else dk,(-.7+i*.175,-.6+j*.3,z+.08),(.1,.18,.09),.01)
for i in range(18):
    for j in range(18):g.lathe(mat('tin','#c8ccd2',.25,1),[(.03,-.13),(.066,-.08),(.066,-.05),(.03,0)],12,(-H+.2+i*(S-.4)/17,-H+.2+j*(S-.4)/17,z-T))
A=D['sous'];edges(z,T,A['Claude, weekly'],A['Codex, weekly'],CO,CO)
# the job: threads going down from this Mac into the GPU, as many lit as it is done
N=50
for i in range(N):
    a=i/N*4;s=int(a);t=(a-s)*2-1;r=.93;x,y=[(t,-1),(1,t),(-t,1),(-1,-t)][s];on=i<round(D['job']*N)
    g.cyl(RD if on else dk,(x*r,y*r,Z[1]+.24),.011 if on else .008,Z[0]-T-Z[1]-.24,8,.001)
for sx in(-1,1):
    for sy in(-1,1):
        for a,b in((0,1),(1,2),(2,3)):
            q=Z[b]
            while q<Z[a]-T-.06:g.cyl(stl,(sx*(H-.12),sy*(H-.12),q+.03),.008,.07,8,.001);q+=.14
g.build(30)
for i,k in enumerate(('counter','grill','kitchen','sous')):mark(k+'L',(-H,H*.35,Z[i]-T/2));mark(k+'R',(H*.35,-H,Z[i]-T/2));mark(k+'F',(-H,-H,Z[i]-T/2));mark(k+'WL',(-H,H,Z[i]-T/2));mark(k+'WR',(H,-H,Z[i]-T/2))
mark('job',(-.93,-.93,3.6));mark('stove',(-1.8,0,Z[2]+.25));mark('oven',(1.0,.88,Z[2]+.25));mark('pantry',(1.0,-.88,Z[2]+.25))
e=math.radians(27);cam((-20*math.cos(e)/2**.5,-20*math.cos(e)/2**.5,20*math.sin(e)+1.55),(0,0,1.55),50,ortho=13.4)
world('#141c2e',.7);area((-14,4,9),(0,0,1.5),6,2600,'#8fb0ff');area((5,-14,6),(0,0,1.5),5,1700,'#ff8a5a');area((3,5,14),(0,0,1.5),7,1500,'#ffffff')
for i in(1,2,3):
    zz_=Z[i-1]-T-.03
    if i>1:area((0,0,zz_),(0,0,-9),3.2,(0,0,330,160)[i],'#cfdcff')
    area((-6,-6,Z[i]+1.6),(0,0,Z[i]),2.2,(0,120,620,460)[i],'#dbe6ff')
shoot('stack',exposure=1.1,bloom=.06,vig=.1)
