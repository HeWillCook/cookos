import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
reset();R=random.Random(9)
base=mat('base','#08080b',.4,.6);ch=mat('ch','#0c0c10',.35,.7);gold=mat('gold','#d9a552',.28,1,rvar=.1);al=mat('al','#6d6a72',.3,1);dk=mat('dk','#17171c',.3,1)
bx(base,-50,-50,1380,1000,-.1,0,0)
# pad ring
def pad(x,y,w,h):bx(dk,x-2,y-2,w+4,h+4,0,.01,0);bx(gold,x,y,w,h,.005,.03,.006)
for i in range(61):
    for y in(40,880):
        if not(y==40 and i<4):pad(22+i*20.35,y,14,12)
for i in range(40):
    for x in(12,1256):pad(x,62+i*20.3,12,14)
for q in range(3):
    a=30+q*4
    for x,y,w,h in((a,56+q*4,1280-2*a,1.4),(a,872-q*4,1280-2*a,1.4),(a,56+q*4,1.4,817-q*8),(1280-a,56+q*4,1.4,817-q*8)):bx(al,x,y,w,h,0,.012,0)
def tone(nm,on):
    return mat(f't{int(nm)}{on}',film(nm,.62 if on else .05,sat=.95),.3 if on else .38,1)
def cell(x,y,w,h,nm,on,kind=0,gap=1.6,seed=None):
    """One unit of something real. Lit cells are bright metal, idle ones are the same metal gone dark."""
    r=random.Random(seed if seed is not None else R.random());x+=gap/2;y+=gap/2;w-=gap;h-=gap
    q=lambda s:tone(nm+s*9,on)
    bx(q(0),x,y,w,h,0,.02,.004)
    if kind==0: # memory: word lines and a sense-amp strip
        n=max(2,int(h/3));
        for k in range(n):bx(q((1,-1)[k%2]),x+1,y+1+k*(h-2)/n,w*.86-1,(h-2)/n*.6,.02,.034,0)
        bx(q(4),x+w*.88,y+1,w*.1,h-2,.02,.04,0)
    elif kind==1: # logic: many small blocks
        for a,b,c,d in split(x+2,y+2,w-4,h-4,r,6,[]):
            s=r.choice((-3,-2,-1,1,2,3,5));m=q(s)
            if r.random()<.55:
                n=max(1,int(c/2.2))
                for k in range(n):bx(m,a+.4+k*(c-.8)/n,b+.4,(c-.8)/n*.62,d-.8,.02,.034,0)
            else:bx(m,a+.4,b+.4,c-.8,d-.8,.02,.03+.012*r.random(),0)
    else:bx(q(2),x+w*.18,y+h*.18,w*.64,h*.64,.02,.034,0)
def bar(x,y,w,n,v,nm,h=13):
    for i in range(n):cell(x+i*w/n,y,w/n,h,nm,i<round(v*n),2)
def bus(x0,y0,x1,y1,n=6,p=2.6):
    for k in range(n):
        if y0==y1:bx(al,min(x0,x1),y0+k*p,abs(x1-x0),.9,0,.012,0)
        else:bx(al,x0+k*p,min(y0,y1),.9,abs(y1-y0),0,.012,0)
G=D['grill'];n=round(G['GPU']*28)
# Grill: 28 shader clusters, then 12 GB of memory
order=list(range(28));idle={26}
for i in order:
    cx,cy=i%7,i//7;cell(52+cx*84,122+cy*68,84,68,300+((cx*5+cy*3)%4)*7,i not in idle,1,4,seed=i)
v=G['VRAM']*12
for i in range(12):
    f=min(max(v-i,0),1)
    for k in range(5):cell(52+i*49,430+k*12.4,49,12.4,212,k<round(f*5),0,1.6)
for c,k in enumerate(('Heat','Power','CPU','Memory','Disk')):bar(52+c*119,548,110,14,G[k],196)
# the job: one cell is one frame
for i in range(D['frames']):cell(52+(i%40)*14.7,652+(i//40)*21,14.7,21,238 if i!=D['frame']-1 else 330,i<D['frame'],2)
# Kitchen: one cell is one gigabyte
def vm(x,y,w,h,nx,ny,key,nm):
    u,t=D['vm'][key]
    for i in range(nx*ny):cell(x+(i%nx)*w/nx,y+(i//nx)*h/ny,w/nx,h/ny,nm,i<round(u),1,3,seed=i+nm)
vm(680,150,288,148,4,4,'stove',505);vm(984,150,114,148,2,2,'oven',512);vm(1114,150,114,148,2,2,'pantry',520)
for c,k in enumerate(('CPU','Memory','Disk')):bar(680+c*139,342,130,16,D['kitchen'][k],196)
# Counter: one cell is one gigabyte of disk
for i in range(245):cell(680+(i%35)*15.657,470+(i//35)*15,15.657,15,214,i<214,0,1.6)
for c,k in enumerate(('Memory','Load','Battery')):bar(680+c*186,606,176,22,D['counter'][k],196)
for i,k in enumerate(D['sous']):bar(680+(i%2)*279,768+(i//2)*42,269,50,D['sous'][k],300,12)
bus(656,70,656,870,5);bus(52,573,640,573,2);
g.build(0);top()
world('#8f9bb5',.5);area((0,0,26),(0,0,0),30,9000,'#ffffff');area((-9,7,6),(0,0,0),5,900,'#bcd0ff');area((10,-6,5),(0,0,0),4,700,'#ff9a6a')
shoot('die',exposure=1.0,bloom=.02,vig=.2)
