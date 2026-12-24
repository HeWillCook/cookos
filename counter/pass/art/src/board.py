import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
reset();R=random.Random(4)
mask=mat('mask','#0a0d0e',.42,0,rvar=.08,rscale=3,bump=.05,bscale=60);tr=mat('tr','#33403f',.27,.75);gold=mat('gold','#d9a552',.3,1,rvar=.08);tin=mat('tin','#c3c8cc',.32,1);epoxy=mat('epoxy','#15171a',.5,0,bump=.12,bscale=90)
sub=mat('sub','#0c1412',.36,.1);die=mat('die','#20242c',.16,1);lid=brushed('lid','#565b61',.4,1,60,1,.08);cer=mat('cer','#7d6244',.5);ind=mat('ind','#24272a',.45,.4,bump=.2,bscale=60);off=mat('off','#4a4740',.35);hole=mat('hole','#020203',.6)
W=glow('w','#ffd7a0',9);RD=glow('r','#ff3b22',11);BL=glow('b','#6fa0ff',9)
bx(mask,-100,-100,1480,1100,-.2,0,0)
def offset(P,d):
    P=np.array(P,float);o=[]
    for i in range(len(P)):
        a=P[i]-P[i-1] if i else P[1]-P[0];b=P[i+1]-P[i] if i<len(P)-1 else a;a/=np.linalg.norm(a);b/=np.linalg.norm(b);na,nb=np.array([-a[1],a[0]]),np.array([-b[1],b[0]]);n=na+nb;n/=np.linalg.norm(n);o.append(P[i]+n*d/max(n@na,.3))
    return o
def bundle(P,n,pitch=6,w=2.2,m=None,z=.012,vias=False):
    for k in range(n):
        Q=offset(P,(k-(n-1)/2)*pitch);A,B=offset([tuple(q) for q in Q],w/2),offset([tuple(q) for q in Q],-w/2)
        for i in range(len(Q)-1):g.prism(m or tr,[(X(p[0]),Y(p[1])) for p in(A[i],A[i+1],B[i+1],B[i])],0,z)
        if vias:
            for q in(Q[0],Q[-1]):g.ring(gold,(X(q[0]),Y(q[1]),0),.028,.014,.016,16,.002)
def leds(x,y,w,n,v,on=W,h=6):
    p=w/n
    for i in range(n):
        l=i<round(v*n);bx(tin,x+i*p+1,y-1,p-3,h+2,0,.03,.004);bx(on if l else off,x+i*p+2.2,y,p-5.4,h,.02,.055,.006)
def cap(x,y,v=False,s=1.):
    a,b=(12*s,6*s) if not v else (6*s,12*s);bx(cer if R.random()<.7 else epoxy,x,y,a,b,0,.055*s,.008)
    if v:bx(tin,x-.4,y-1,b*.0+a+.8,3*s,0,.06*s,.008);bx(tin,x-.4,y+b-2*s,a+.8,3*s,0,.06*s,.008)
    else:bx(tin,x-1,y-.4,3*s,b+.8,0,.06*s,.008);bx(tin,x+a-2*s,y-.4,3*s,b+.8,0,.06*s,.008)
def package(x,y,w,h):
    bx(sub,x,y,w,h,0,.12,.02)
    for a in range(int(w/11)):
        for b in(-10,h+4):bx(gold,x+6+a*11,y+b,5,6,0,.014,.002)
    for a in range(int(h/11)):
        for b in(-10,w+4):bx(gold,x+b,y+6+a*11,6,5,0,.014,.002)
# routing under the mask
bundle([(330,300),(330,650),(420,740),(420,960)],26,7);bundle([(300,200),(700,200),(760,260),(1400,260)],18,6);bundle([(600,420),(640,420),(700,480),(900,480)],20,6)
bundle([(-20,560),(180,560),(260,640),(620,640),(700,720),(1320,720)],22,6);bundle([(1000,120),(1000,420),(1080,500),(1080,940)],16,7);bundle([(632,-20),(632,60),(644,72),(644,960)],5,5);bundle([(-20,850),(120,850),(200,930)],14,7)
bundle([(1244,-20),(1244,940)],4,5);bundle([(20,-20),(20,940)],4,5);bundle([(780,560),(780,700),(840,760),(840,960)],12,6,vias=True);bundle([(200,-20),(200,40),(240,80)],12,6)
FI=[mat('film%d'%i,film(190+i*26,.2,sat=.7),.24,1) for i in range(12)]
def silicon(x,y,w,h,z,seed,lim=16):
    r=random.Random(seed);bx(die,x,y,w,h,.12,z,.008)
    for a,b,c,d in split(x+4,y+4,w-8,h-8,r,lim,[]):
        m=r.choice(FI);n=max(1,int(c/3.4)) if r.random()<.5 else 0
        if n:
            for k in range(n):bx(m,a+1+k*(c-2)/n,b+1,(c-2)/n-1,d-2,z,z+.006,0)
        else:
            n=max(1,int(d/3.4))
            for k in range(n):bx(m,a+1,b+1+k*(d-2)/n,c-2,(d-2)/n-1,z,z+.006,0)
def fan(x,y,w,h,X0,Y0,W0,H0,n):
    for k in range(n):
        t=(k+.5)/n
        for A,B in(((x+w*t,y),(X0+W0*t,Y0)),((x+w*t,y+h),(X0+W0*t,Y0+H0)),((x,y+h*t),(X0,Y0+H0*t)),((x+w,y+h*t),(X0+W0,Y0+H0*t))):
            dx,dy=B[0]-A[0],B[1]-A[1];l=math.hypot(dx,dy) or 1;nx,ny=-dy/l*.55,dx/l*.55
            g.prism(cop,[(X(A[0]+nx),Y(A[1]+ny)),(X(B[0]+nx),Y(B[1]+ny)),(X(B[0]-nx),Y(B[1]-ny)),(X(A[0]-nx),Y(A[1]-ny))],.118,.124)
cop=mat('cop','#8a5a34',.35,1)
# Grill
package(48,92,560,404);bx(lid,58,102,540,14,.12,.2,.02);bx(lid,58,472,540,14,.12,.2,.02);bx(lid,58,102,14,384,.12,.2,.02);bx(lid,584,102,14,384,.12,.2,.02)
bx(epoxy,212,178,232,232,.12,.15,.02);fan(224,190,208,208,76,120,504,350,54);silicon(224,190,208,208,.24,3)
v=D['grill']['VRAM']*6
for i,(cx,cy) in enumerate([(92,132),(92,242),(92,352),(492,132),(492,242),(492,352)]):
    bx(epoxy,cx,cy,76,104,.12,.22,.012);f=min(max(v-i,0),1);sx=cx+84 if i<3 else cx-13
    for q in range(10):bx(W if 9-q<round(f*10) else off,sx,cy+4+q*10,5,7,.12,.16,.004)
for i in range(16):cap(216+i*14.2,166,True,.62);cap(216+i*14.2,416,True,.62)
for i in range(3):
    for j in range(2):pass
for c,(k,a) in enumerate([('Heat',W),('Power',W),('CPU',W)]):leds(48+c*195,549,170,17,D['grill'][k],a)
for c,(k,a) in enumerate([('Memory',W),('Disk',W)]):leds(48+c*195,607,170,17,D['grill'][k],a)
leds(48,744,560,60,D['job'],RD,9)
# Kitchen
package(656,92,576,176)
for n,x,w,c in(('stove',676,268,16),('oven',964,114,4),('pantry',1098,114,4)):
    bx(epoxy,x-5,107,w+10,122,.12,.14,.01);silicon(x,112,w,112,.22,x,13);u,t=D['vm'][n];p=w/c
    for i in range(c):bx(W if i<round(u) else off,x+i*p+2,240,p-5,8,.12,.16,.004)
for c,k in enumerate(('CPU','Memory','Disk')):leds(656+c*148,315,126,13,D['kitchen'][k])
# Counter
package(656,410,250,164);bx(lid,672,426,218,132,.12,.24,.025)
for r,(k,a) in enumerate([('Disk',RD),('Memory',W),('Load',W),('Battery',W)]):leds(940,426+r*42,292,30,D['counter'][k],a)
# Sous
for i,k in enumerate(D['sous']):leds(656+(i%2)*300,758+(i//2)*48,276,28,D['sous'][k],BL)
# parts, kept away from words
keep=[(40,40,580,470),(40,505,580,390),(645,40,600,240),(645,285,600,55),(645,345,600,240),(645,590,600,60),(645,655,600,240),(0,0,110,40)]
def free(x,y,w,h):return all(x+w<a or x>a+c or y+h<b or y>b+d for a,b,c,d in keep)
for _ in range(900):
    x,y=R.uniform(0,1270),R.uniform(0,890)
    if free(x-3,y-3,18,18):
        keep.append((x-2,y-2,16,16));(cap(x,y,R.random()<.5) if R.random()<.6 else g.ring(gold,(X(x),Y(y),0),.035,.017,.016,18,.002))
for i in range(4):
    x=430+i*46
    if False:bx(ind,x,600,34,34,0,.3,.04)
for i in range(4):
    x=452+i*40;bx(tin,x-2,604,32,24,0,.05,.01);bx(ind,x,600,28,32,.0,.26,.05)
g.build(30);top()
world('#1a2233',.35);area((-9,7,5),(0,0,0),5,1500,'#bcd0ff');area((10,-6,4),(0,0,0),4,900,'#ff9a6a');area((-3,2,24),(0,0,0),9,1500,'#cfd8ff');area((4,8,9),(1,0,0),7,900,'#9fb4ff')
shoot('board',exposure=1.45,bloom=.04,vig=.12)
