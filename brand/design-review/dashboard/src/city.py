import sys,os;sys.path.insert(0,os.getcwd())
from chiplib import *
src=open('s_city.py').read()
a=src.index("def block(");b=src.index("nb=[");head=src[src.index("reset();"):a]
exec(head.replace("g=Geo();U=30","U=30").replace("'#ff3a26',26","'#ff3a26',9").replace("'#3f7dff',22","'#3f7dff',8").replace("'#5fc8f0',16","'#5fc8f0',5").replace("'#ffb070',18","'#ffb070',6"));exec(src[a:b])
# The same city, lower and darker, so the towers that carry numbers stand out.
_box=g.box
dim=[mat('off%d'%i,c,.4,.2) for i,c in enumerate(('#2a1210','#10182c'))]
win=glow('win','#ffd2a0',4);win_h=glow('winh','#ff5a30',6);win_b=glow('winb','#6f9dff',6);cage=mat('cage','#0e1116',.35,.7);slab=mat('slab','#3a4452',.3,.9);dead=mat('dead','#39424f',.32,.8);roof=mat('roof','#232932',.3,.8)
P=[];  # tower places
T={}
def row(name,x0,y0,vals,step=2.55,m=win):
    n=len(vals);w=step*n+.3;g.rbox(c1,(x0-.2,y0-1.25,0),(x0+w,y0+1.25,.34),.05);g.rbox(sil,(x0,y0-1.05,.3),(x0+w-.2,y0+1.05,.46),.04)
    for i in range(int(w/.24)):g.box(gold,(x0+i*.24,y0-1.32,.2),(.1,.3,.05),.01)
    for i,(k,v) in enumerate(vals):tower(name,k,x0+.15+step*(i+.5),y0,v,m if not (name=='counter' and k=='Disk') else win_h)
    mark(name,(x0-.2,y0-1.25,.34));mark(name+'2',(x0+w,y0-1.25,.34))
HT=4.6;N=20
def tower(name,k,x,y,v,m):
    s=1.3;f=HT/N;q=round(v*N)
    g.box(cage,(x,y,.46+HT/2),(s-.16,s-.16,HT),0)
    for i in range(N):
        z=.46+i*f
        g.box(slab if i<q else dead,(x,y,z+f*.86),(s,s,f*.28),.008)
        if i<q:g.box(m,(x,y,z+f*.42),(s-.1,s-.1,f*.5),0)
    for a in(-1,1):
        for b in(-1,1):g.box(slab,(x+a*(s/2-.03),y+b*(s/2-.03),.46+HT/2),(.05,.05,HT),.004)
    g.box(roof,(x,y,.46+HT+.04),(s*.94,s*.94,.08),.02);g.box(slab,(x,y,.46+HT+.12),(s*.4,s*.4,.12),.01)
    mark(name+'.'+k,(x,y,.46+HT+.2))
Q=D
A=[('GPU',Q['grill']['GPU']),('VRAM',Q['grill']['VRAM']),('Heat',Q['grill']['Heat']),('Power',Q['grill']['Power'])]
B=[(k,Q['kitchen'][k]) for k in('Stove','Oven','Pantry','Disk')]
C=[(k,Q['counter'][k]) for k in('Disk','Memory','Load','Battery')]
E_=[(k,v) for k,v in Q['sous'].items()]
zones=[]
def place(name,cx,cy,vals,m):x0=cx-2.55*2;zones.append((x0-.6,cy-4.7,x0+11.1,cy+1.7));row(name,x0,cy,vals,m=m)
place('grill',-11.,2.6,A,win_h);place('kitchen',5.6,13.8,B,win);place('counter',-2.4,-10.4,C,win);place('sous',14.6,.2,E_,win_b)
hub=(-5.2,-5.2,5.2,5.2);zones.append(hub)
def hit(a,b,c,d):return any(a<z[2] and c>z[0] and b<z[3] and d>z[1] for z in zones)
_block=block
R=random.Random(21)
xs=np.arange(-46,60,3.3)
for x in xs:
    for y in xs:
        if x+y>62 or x+y<-40 or abs(x-y)>52:continue
        r=(x+.18,y+.18,x+3.12,y+3.12)
        if hit(*r):continue
        near=min(abs(x+1.6),abs(y+1.6))<0
        _block(*r,d=2)
for k,off in((0,-.14),(1,.14)):
    for lane in(-5.6,5.6,-13.2,15.):
        pass
# hub
g.box(c1,(0,0,.2),(9.6,9.6,.4),.06);g.box(sil,(0,0,.55),(8.4,8.4,.35),.05);g.box(c3,(0,0,.95),(7,7,.5),.05)
for i in range(44):
    for s in(-1,1):p=-4.3+i*.2;g.box(gold,(p,s*4.5,.42),(.09,.5,.05),.01);g.box(gold,(s*4.5,p,.42),(.5,.09,.05),.01)
# the rim is the job: it lights all the way round as frames finish
M=80
for i in range(M):
    # Only the two sides that face you, from the left corner to the right one.
    a=i/M*2;s=int(a);t=((a-s)+.5/M*2)*2-1;r=3.62;x,y=[(-1,-t),(t,-1)][s];o=i<round(D['job']*M);w=2*r/(M/2)*.76
    g.box(glow('rim','#ff3a26',24) if o else dead,(x*r,y*r,.82),((.14,w,.17) if s==0 else (w,.14,.17)),.01)
g.box(c1,(0,0,1.32),(6.2,6.2,.26),.05);g.box(sil,(0,0,1.5),(5.7,5.7,.12),.03)
hat(g,mat('chalk','#f1f3f5',.35,0,emit='#f1f3f5',es=.28),mat('ink','#07080b',.4,.3),0,.1,1.56,.092,0,[(stl,13,42.8,38,2.4),(glow('r2','#e84438',2.2),13,47.2,27,5.4),(glow('b2','#4f8dff',2.2),42.5,47.2,8.5,5.4)],.07)
g.build(30);mark('hub',(-3.6,-3.6,.8));mark('hubtop',(0,0,1.7))
world('#1a2740',.8);area((-20,22,24),(0,0,0),14,30000,'#a8c0ff');area((26,10,12),(0,0,0),8,22000,'#ff9068');area((0,0,16),(0,0,0),6,500,'#ffffff')
area((-24,-26,20),(0,0,2),10,7000,'#9db8ff');cam((-31.2,-32.8,33),(.15,.6,1.3),59)
shoot('city',W=940,H=900,exposure=1.,bloom=.09,vig=.25)
