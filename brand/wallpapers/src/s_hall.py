from blib import *
reset();R=random.Random(3)
fr=mat('fr','#15181d',.32,.8,rvar=.1,rscale=2);pn=mat('pn','#20262f',.4,.7,rvar=.1);gr=mat('gr','#07080a',.6,.3);st=mat('st','#9bb4ce',.25,1);fl=mat('fl','#0c0e12',.10,.2,rvar=.08,rscale=.7,bump=.03,bscale=1.5);cb=[mat('cb0','#c4281e',.45),mat('cb1','#234fae',.45),mat('cb2','#1a1c21',.5),mat('cb3','#8d97a6',.5)]
L=[glow('l0','#ff3a26',30),glow('l1','#3f7dff',28),glow('l2','#5fd0f5',22),glow('l3','#ffb870',22),glow('l4','#5fe0a0',18)]
W=1.15;D=1.3;H=2.5
def rack(seed):
    q=random.Random(seed);g=Geo(f'rk{seed}');g.rbox(gr,(-D,0,0),(-.06,W,H),.01)
    for y in(0,W-.06):g.rbox(fr,(-.12,y,0),(.02,y+.06,H),.008)
    for z in(0,H-.07):g.rbox(fr,(-.12,0,z),(.02,W,z+.07),.008)
    z=.1
    while z<H-.2:
        u=q.choice((.05,.05,.1,.1,.2));z1=min(z+u-.006,H-.09);k=q.random();y0,y1=.07,W-.07
        g.rbox(pn if k<.7 else fr,(-.6,y0,z),(-.03,y1,z1),.004);c=L[q.choices(range(5),(5,6,3,1,2))[0]]
        if u<.07:
            for i in range(24):
                y=y0+.12+i*.032;g.box(gr,(-.028,y,(z+z1)/2),(.01,.024,.022),.001)
                if q.random()<.6:g.box(c if q.random()<.8 else L[4],(-.024,y,z1-.005),(.008,.009,.005),0)
            if q.random()<.35:
                for i in range(q.randint(3,9)):
                    y=y0+.12+q.randrange(24)*.032;y2=.05+q.random()*.04;m=q.choice(cb);t=np.linspace(0,1,9);yy=y*(1-t)+(y2)*t;g.tube(m,np.c_[-.02+.10*np.sin(t*np.pi)*(1-.3*t),yy,(z+.02)-.22*np.sin(t*np.pi*.5)**2*q.uniform(.5,1.3)],.006,5)
        elif u<.15:
            n=10
            for i in range(n):
                y=y0+.04+i*(y1-y0-.08)/n;g.box(fr,(-.026,y+.045,(z+z1)/2),(.014,.085,.075),.004);g.box(gr,(-.018,y+.05,(z+z1)/2+.01),(.004,.06,.035),0)
                if q.random()<.75:g.box(c,(-.018,y+.018,z+.022),(.006,.012,.006),0)
        else:
            for i in range(3):
                g.ring(st if q.random()<.3 else fr,(-.026,y0+.18+i*.33,(z+z1)/2),.085,.07,.014,24,.003,'x');g.cyl(fr,(-.03,y0+.18+i*.33,(z+z1)/2),.025,.015,12,.003,'x')
                for a in range(7):t=a*2*np.pi/7;g.tube(pn,[(-.03,y0+.18+i*.33+.024*math.cos(t),(z+z1)/2+.024*math.sin(t)),(-.026,y0+.18+i*.33+.072*math.cos(t+.5),(z+z1)/2+.072*math.sin(t+.5))],.009,4)
            g.box(c,(-.02,(y0+y1)/2,z1-.008),(.006,(y1-y0)*.9,.004),0)
        z+=u
    return g.build(30,False)
V=[rack(i) for i in range(9)]
hw=2.7;NY=46;NZ=7
for i in range(NY):
    if i%8==7:continue
    for k in range(NZ):
        for s in(-1,1):
            x=-hw-(.35 if k>=2 else 0)-(.3 if k>=4 else 0);M=Matrix.Translation((x,i*W,k*(H+.22)))
            if s>0:M=Matrix.Rotation(math.pi,4,'Z')@Matrix.Translation((x,-(i+1)*W,k*(H+.22)))
            inst(V[R.randrange(9)],M)
g=Geo();LY=NY*W
g.box(fl,(0,LY/2,-.05),(16,LY+30,.1),0)
for i in range(int(LY/1.0)+4):g.box(gr,(0,i*1.0-1,.001),(2*hw,.012,.004),0)
for x in(-1.8,-.9,.9,1.8):g.box(gr,(x,LY/2,.001),(.012,LY+4,.004),0)
for s in(-1,1):
    g.box(L[0] if s<0 else L[1],(s*(hw-.12),LY/2,.012),(.03,LY,.014),0)
    for k in range(1,NZ+1):
        z=k*(H+.22)-.11;x=s*(hw+(.35 if k>2 else 0)+(.3 if k>4 else 0));g.box(fr,(x-s*.12,LY/2,z),(.75,LY,.09),.01)
        for h in(.35,.7,1.05):
            if k<NZ:g.tube(st,[(x-s*.46,0,z+h),(x-s*.46,LY,z+h)],.013,6)
        if k<NZ:
            for i in range(0,NY,2):g.box(fr,(x-s*.46,i*W,z+.53),(.025,.025,1.06),.003)
    for i in range(7,NY,8): # pillars
        g.box(fr,(s*(hw+.25),(i+.5)*W,10),(1.1,1.0,22),.05);g.box(L[3],(s*(hw-.31),(i+.5)*W,4),(.02,.05,7.2),0);g.box(L[3],(s*(hw-.31),(i+.5)*W,13),(.02,.05,7),0)
        a=np.linspace(0,np.pi/2,16);g.tube(fr,np.c_[s*(hw+.1)*np.cos(a),np.full(16,(i+.5)*W),19.0+2.6*np.sin(a)],.2,8)
for i in range(3,NY,5): # catenary cable bundles + bridges
    z=R.uniform(5.6,16);n=R.randint(5,11)
    for c in range(n):
        t=np.linspace(-1,1,30);sg=R.uniform(.5,2.2);g.tube(R.choice(cb),np.c_[t*(hw+.4),i*W+R.gauss(0,.35)+.25*t*R.gauss(0,1),z+R.gauss(0,.12)+sg*(t*t-1)],R.choice((.018,.025,.04)),6)
for i,z in((16,2*(H+.22)-.11),(31,3*(H+.22)-.11)):
    g.box(fr,(0,i*W,z),(2*hw+.8,1.1,.09),.01)
    for s in(-1,1):
        for h in(.5,1.):g.tube(st,[(-hw,i*W+s*.52,z+h),(hw,i*W+s*.52,z+h)],.015,6)
    g.box(L[0],(0,i*W-.56,z),(2*hw,.012,.02),0)
yE=LY+4;po=glow('po','#ffb488',5);g.ring(fr,(0,yE,4.6),4.6,3.5,.6,96,.05,'y');g.ring(L[0],(0,yE-.03,4.6),3.62,3.5,.04,96,.005,'y');g.cyl(po,(0,yE+.5,4.6),3.4,.05,96,.01,'y')
for r in(2.7,1.9,1.1):g.ring(gr,(0,yE+.3,4.6),r+.05,r-.05,.05,96,.01,'y')
for a in range(12):t=a*np.pi/6;g.tube(gr,[(1.1*math.cos(t),yE+.3,4.6+1.1*math.sin(t)),(3.5*math.cos(t),yE+.3,4.6+3.5*math.sin(t))],.04,6)
# the cook
bl=mat('bl','#0a0b0e',.8);wt=mat('wt','#e8ebf0',.7);cx,cy=.35,11.;
g.M=TR(cx,cy,0)
for s in(-1,1):g.lathe(bl,[(.06,0),(.065,.1),(.075,.5),(.095,.86)],16,(s*.09,0,0));g.tube(wt,[(s*.2,0,1.42),(s*.27,0,1.18),(s*.25,-.03,.92)],.05,10);g.box(bl,(s*.09,.04,.03),(.1,.26,.06),.02)
g.lathe(wt,[(.17,.78),(.19,.95),(.17,1.15),(.21,1.4),(.12,1.5),(.06,1.54)],24);g.lathe(mat('sk','#8a5a44',.6),[(.05,1.5),(.06,1.56),(.1,1.63),(.105,1.72),(.08,1.8)],20);g.lathe(wt,[(.105,1.74),(.11,1.9),(.12,1.92),(.17,1.98),(.19,2.06),(.16,2.13),(.05,2.16)],24);g.M=None
g.build(30)
world('#0a1020',.25)
for y in range(4,int(LY),9):area((0,y,19),(0,y,0),3.5,420,'#7fa0ff',.6)
fogbox((0,LY/2,10),(14,LY+30,24),.016,'#c0d0ff',.55)
cam((-.15,-2.6,1.25),(.12,20,5.6),24)
render('hall',vol=True,exposure=1.1,bloom=.10,vig=.35,top=.35,**args())
