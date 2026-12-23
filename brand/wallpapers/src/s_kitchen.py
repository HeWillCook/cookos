from blib import *
import glob
reset();R=random.Random(21);pi=math.pi
JP=[f for f in glob.glob('/System/Library/Fonts/*W6.ttc')][0];HK=os.path.expanduser('~/Library/Fonts/HackNerdFontMono-Bold.ttf')
wallm=mat('wall','#33405a',.7,0,cvar=.12,rscale=2);tile=mat('tile','#8d9db2',.16,0,coat_weight=.6);tile2=mat('tile2','#d8382c',.16,0,coat_weight=.6);grout=mat('grout','#14171c',.9)
f1=mat('f1','#d6dbe2',.2,0,rvar=.08);f2=mat('f2','#1d2128',.2,0,rvar=.08);steel=mat('steel','#a9b6c6',.27,1,rvar=.08,rscale=4);dst=mat('dst','#39424e',.32,1,rvar=.08);blk=mat('blk','#0e1014',.4,.3);carb=mat('carb','#1b1f26',.5,.4)
wood=mat('wood','#8a5a36',.42,0,cvar=.4,rscale=6);dw=mat('dw','#4a2f20',.45,0,cvar=.35,rscale=6);red=mat('red','#d3301f',.3,0,coat_weight=.6);cob=mat('cob','#2f66d8',.3,0,coat_weight=.6);brs=mat('brs','#d0a050',.25,1);cop=mat('cop','#c0663e',.22,1);white=mat('white','#e9edf2',.45);grn=mat('grn','#4d8b3c',.5);dgrn=mat('dgrn','#28502c',.6,0,cvar=.4,rscale=9);glass=mat('glass','#dfeaf5',.02,0,transmission_weight=1.,ior=1.3)
Lr,Lb,Lc,Lw,Lg=glow('Lr','#ff3a26',16),glow('Lb','#3f7dff',16),glow('Lc','#68d0f0',12),glow('Lw','#ffb870',14),glow('Lg','#5fe0a0',10);fire=glow('fire','#ff5a1c',9);Sr,Sb=glow('Sr','#ff3222',5.5),glow('Sb','#3a7cff',6.5);flame=glow('flame','#3a78ff',40);scr=glow('scr','#101620',1.)
g=Geo('k');X,Y,H=9.,8.,4.1
# slab w/ brand cuff
g.rbox(carb,(-.35,-.35,-.75),(X+.3,Y+.35,-.06),.05);g.rbox(blk,(-.3,-.3,-.95),(X+.25,Y+.3,-.75),.02);g.rbox(steel,(-.38,-.38,-.24),(X+.33,Y+.38,-.19),.01)
g.rbox(Sr,(-.36,-.362,-.50),(X*.68,-.34,-.38),.005);g.rbox(Sb,(X*.71,-.362,-.50),(X+.31,-.34,-.38),.005);g.rbox(Sr,(X+.29,-.36,-.50),(X+.312,Y*.68,-.38),.005);g.rbox(Sb,(X+.29,Y*.71,-.50),(X+.312,Y+.35,-.38),.005)
n=.5
for i in range(int(X/n)):
    for j in range(int(Y/n)):g.box(f1 if (i+j)%2 else f2,((i+.5)*n,(j+.5)*n,-.03),(n-.012,n-.012,.06),.008)
# walls
g.rbox(wallm,(-.3,-.3,0),(0,Y+.3,H),.03);g.rbox(wallm,(0,Y,0),(X+.25,Y+.3,H),.03);g.rbox(steel,(-.33,-.33,H),(0.03,Y+.33,H+.06),.01);g.rbox(steel,(0,Y-.03,H),(X+.28,Y+.33,H+.06),.01)
g.rbox(grout,(0,0,0),(.01,Y,2.0),0);g.rbox(grout,(0,Y-.01,0),(X+.2,Y,2.6),0)
def tiles(ax,lim,z0,z1):
    w,h=.30,.145;r=0;z=z0
    while z<z1-.05:
        a=-(r%2)*w/2
        while a<lim:
            q0,q1=max(a,0)+.006,min(a+w,lim)-.006
            if q1-q0>.03:
                m=tile2 if abs(z-(z0+(z1-z0)*.80))<.075 else tile
                c=((.012,(q0+q1)/2,z+h/2),(.03,q1-q0,h-.012)) if ax==0 else (((q0+q1)/2,Y-.012,z+h/2),(q1-q0,.03,h-.012))
                g.box(m,c[0],c[1],.008)
            a+=w
        z+=h;r+=1
tiles(0,Y,.1,2.0);tiles(1,X+.2,.1,2.6)
g.rbox(dw,(0,0,2.0),(.06,Y,2.08),.01);g.rbox(blk,(0,0,0),(.05,Y,.1),.01)
# window with night city on wall A right side
g.rbox(blk,(6.55,Y-.06,1.55),(8.75,Y+.02,3.4),.02);g.rbox(glow('sky','#16264a',1.2),(6.65,Y-.065,1.65),(8.65,Y-.05,3.3),0)
for i in range(16):
    x=6.7+i*.122;h=.25+R.random()*.8;g.rbox(blk,(x,Y-.08,1.65),(x+.115,Y-.066,1.65+h),0)
    for a in range(3):
        for b in range(int(h/.075)):
            if R.random()<.45:g.box(R.choice((Lw,Lw,Lc)),(x+.025+a*.034,Y-.083,1.70+b*.075),(.016,.004,.03),0)
g.cyl(glow('moon','#ffe6cc',7),(8.15,Y-.082,2.95),.17,.01,40,.001,'y')
for x in(7.65,):g.rbox(dst,(x-.025,Y-.12,1.6),(x+.025,Y-.05,3.35),.005)
g.rbox(dst,(6.6,Y-.12,2.5),(8.7,Y-.05,2.55),.005);g.rbox(wood,(6.45,Y-.32,1.47),(8.85,Y,1.55),.01)
def plant(x,y,z,s=1,k=40):
    g.lathe(mat('terra','#b5543a',.7),[(.09*s,0),(.13*s,.2*s),(.145*s,.2*s),(.145*s,.24*s),(.12*s,.24*s),(.11*s,.2*s)],20,(x,y,z))
    for i in range(k):
        a=R.random()*6.28;e=R.uniform(.3,1.4);l=R.uniform(.12,.3)*s;d=np.array([math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)]);b=np.array([x,y,z+.21*s]);u=np.array([-d[1],d[0],0])*.045*s;m=b+d*l*.6;g.add(R.choice((grn,dgrn)),[b,m+u,b+d*l,m-u],[[0,1,2,3],[3,2,1,0]])
for x in(6.8,7.3,8.5):plant(x,Y-.17,1.55,.75)
def cabinet(x0,x1,y0,y1,h=.9,front='y',doors=2,m=carb):
    g.rbox(m,(x0,y0,.1),(x1,y1,h),.015);g.rbox(blk,(x0+.04,y0+.06,0),(x1-.04,y1-.04,.1),.005);g.rbox(steel,(x0-.02,y0-.05,h),(x1+.02,y1,h+.06),.012)
    w=(x1-x0)/doors
    for i in range(doors):g.rbox(m,(x0+i*w+.02,y0-.025,.16),(x0+(i+1)*w-.02,y0,h-.05),.012);g.tube(brs,[(x0+i*w+.1,y0-.05,h-.14),(x0+(i+1)*w-.1,y0-.05,h-.14)],.012,8)
def pot(x,y,z,r,h,m,lid=False,stuff=None,handle=True):
    g.lathe(m,[(r*.9,0),(r,.03),(r,h),(r+.012,h+.008),(r-.015,h),(r-.02,.03),(0.001,.025)],36,(x,y,z))
    if handle:
        for s in(-1,1):g.tube(m,[(x+s*r,y-.06,z+h*.75),(x+s*(r+.07),y-.05,z+h*.78),(x+s*(r+.07),y+.05,z+h*.78),(x+s*r,y+.06,z+h*.75)],.012,8)
    if lid:g.lathe(m,[(r+.01,h+.01),(r*.8,h+.05),(.02,h+.08),(.03,h+.11),(.035,h+.13),(.0,h+.14)],36,(x,y,z))
    elif stuff:g.cyl(stuff,(x,y,z+h*.75),r-.02,.01,36,.001)
def pan(x,y,z,r,m,rz):
    g.lathe(m,[(r*.75,0),(r,.07),(r+.008,.072),(r-.01,.065),(r*.74,.012),(0.001,.012)],36,(x,y,z));c,s=math.cos(rz),math.sin(rz);g.tube(blk,[(x+c*r,y+s*r,z+.06),(x+c*(r+.2),y+s*(r+.2),z+.10),(x+c*(r+.42),y+s*(r+.42),z+.12)],.018,8)
y0=Y-.95
# STOVE range
x0,x1=2.15,4.55;g.rbox(steel,(x0,y0,.1),(x1,Y-.05,.95),.02);g.rbox(blk,(x0+.05,y0+.05,0),(x1-.05,Y-.1,.1),0);g.rbox(blk,(x0+.04,y0+.05,.95),(x1-.04,Y-.12,.97),.005);g.rbox(steel,(x0,Y-.14,.95),(x1,Y-.05,1.3),.015)
for i in range(4):
    for j in range(2):
        cx,cy=x0+.32+i*.587,y0+.25+j*.40;g.ring(blk,(cx,cy,.97),.13,.09,.025,24,.004);g.cyl(dst,(cx,cy,.97),.055,.03,20,.005)
        for k in range(4):a=k*pi/2+pi/4;g.box(blk,(cx+.12*math.cos(a),cy+.12*math.sin(a),1.02),(.16,.018,.018),.003,a)
        if (i,j) in((0,0),(1,1),(3,0),(2,0),(3,1)):
            for k in range(16):a=k*pi/8;g.lathe(flame,[(.0085,0),(.010,.012),(.001,.045)],6,(cx+.078*math.cos(a),cy+.078*math.sin(a),.985),caps=False)
for i in range(8):g.cyl(blk,(x0+.2+i*.285,y0-.045,.87),.036,.05,18,.006,'y');g.box(Lr if i%3 else Lb,(x0+.2+i*.285,y0-.048,.885),(.006,.004,.02),0)
for a,b in((x0+.08,x0+1.18),(x0+1.24,x1-.08)):
    g.rbox(dst,(a,y0-.03,.2),(b,y0,.78),.015);g.rbox(blk,(a+.12,y0-.036,.3),(b-.12,y0-.028,.64),.01);g.rbox(glow('ov','#ff7426',2.6),(a+.15,y0-.038,.33),(b-.15,y0-.036,.61),0);g.tube(steel,[(a+.06,y0-.09,.72),(b-.06,y0-.09,.72)],.018,10)
    for z in(.42,.52):g.rbox(blk,(a+.15,y0-.041,z),(b-.15,y0-.038,z+.008),0)
    for k in range(3):g.lathe(blk,[(.075,0),(.09,.05),(.04,.085),(.001,.09)],14,(a+.3+k*.25,y0-.04,.43)) if 0 else None
pot(x0+.32,y0+.25,1.03,.17,.26,steel,stuff=mat('soup','#d8662a',.15,0,coat_weight=1.));pot(x0+.907,y0+.65,1.03,.19,.34,cop,True);pan(x0+1.494,y0+.25,1.03,.17,blk,-1.9);pot(x0+2.08,y0+.25,1.03,.14,.17,red,True);pot(x0+2.08,y0+.65,1.03,.16,.30,steel,True)
for k in range(5):g.lathe(mat('egg','#ffb23a',.3),[(.028,0),(.024,.014),(.001,.02)],14,(x0+1.45+R.random()*.1,y0+.2+R.random()*.1,1.045))
# hood
P=[(x0-.05,2.45),(x0-.05,2.6),(x0+.55,3.2),(x0+.55,H+.7),(x1-.55,H+.7),(x1-.55,3.2),(x1+.05,2.6),(x1+.05,2.45)]
def hood():
    yb,yf=Y-.02,y0-.05;ym=Y-.55
    V=[(x0-.05,yf,2.4),(x1+.05,yf,2.4),(x1+.05,yb,2.4),(x0-.05,yb,2.4),(x0-.05,yf,2.55),(x1+.05,yf,2.55),(x1+.05,yb,2.55),(x0-.05,yb,2.55),(x0+.75,ym,3.15),(x1-.75,ym,3.15),(x1-.75,yb,3.15),(x0+.75,yb,3.15)]
    g.add(steel,V,[[3,2,1,0],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7],[4,5,9,8],[5,6,10,9],[6,7,11,10],[7,4,8,11],[8,9,10,11]])
hood();g.rbox(steel,(x0+.75,Y-.55,3.15),(x1-.75,Y-.02,H+.75),.01);g.rbox(Lw,(x0+.2,y0+.1,2.385),(x1-.2,y0+.2,2.398),0)
for z in(3.4,3.8,4.2,4.6):g.rbox(dst,(x0+.73,Y-.57,z),(x1-.73,Y-.02,z+.03),.005)
for i in range(6):
    x=x0+.18+i*.40;g.tube(steel,[(x,y0-.09,2.44),(x,y0-.09,2.2)],.007,6)
    if i%2:g.lathe(steel,[(.0,-.1),(.05,-.07),(.055,0),(.045,-.06),(.0,-.085)],16,(x,y0-.09,2.17))
    else:g.box(steel,(x,y0-.09,2.12),(.07,.01,.16),.004)
g.tube(steel,[(x0,y0-.09,2.45),(x1,y0-.09,2.45)],.014,8)
# PANTRY rack-fridge in the corner on wall A
def rack(ax,a0,a1,dep,h,seed,hot=None,name=None):
    q=random.Random(seed)
    def B(m,u0,u1,d0,d1,z0,z1,b=.004):
        if ax==1:g.rbox(m,(u0,Y-dep-d1,z0),(u1,Y-dep-d0,z1),b)
        else:g.rbox(m,(dep+d0,u0,z0),(dep+d1,u1,z1),b)
    B(blk,a0,a1,-dep,0,.0,h,.02);w=a1-a0
    for u in(a0,a1-.05):B(dst,u,u+.05,0,.05,0,h,.006)
    B(dst,a0,a1,0,.05,h-.05,h,.006);z=.12
    while z<h-.18:
        u=q.choice((.07,.07,.13,.13,.24));z1=min(z+u-.012,h-.07);B(carb if q.random()<.6 else dst,a0+.06,a1-.06,0,.03,z,z1);c=hot if hot and q.random()<.6 else q.choice((Lr,Lb,Lb,Lc,Lg))
        if u<.1:
            for i in range(12):
                p=a0+.12+i*(w-.24)/12
                B(blk,p,p+(w-.24)/12*.7,.03,.034,z+.015,z1-.015,0)
                if q.random()<.65:B(c if q.random()<.75 else Lg,p,p+.018,.03,.037,z1-.012,z1-.004,0)
            if q.random()<.75:
                for i in range(q.randint(3,7)):
                    p=a0+.13+q.randrange(12)*(w-.24)/12;t=np.linspace(0,1,9);uu=p*(1-t)+(a0+.03)*t;dd=.035+.09*np.sin(t*pi);zz=z+.03-.25*t**2*q.uniform(.4,1.2);m=q.choice((red,cob,brs,white));g.tube(m,np.c_[uu,Y-dep-dd,zz] if ax==1 else np.c_[dep+dd,uu,zz],.009,6)
        elif u<.2:
            for i in range(6):
                p=a0+.09+i*(w-.18)/6;B(dst,p,p+(w-.18)/6-.012,.03,.042,z+.012,z1-.012,.003);B(c,p+.015,p+.03,.042,.046,z+.022,z+.037,0)
        else:
            for i in range(2):
                p=a0+w*(.3+.4*i);zc=(z+z1)/2;at=(p,Y-dep-.045,zc) if ax==1 else (dep+.03,p,zc);A='y' if ax==1 else 'x';g.ring(steel,at,.095,.08,.015,28,.003,A);g.cyl(blk,at,.03,.012,14,.003,A);g.ring(c,at,.076,.070,.006,28,.001,A)
        z+=u
rack(1,.95,2.0,.85,2.35,4,Lb)
# WALL B: Kitchen racks x3
for i,(a,h,s,c) in enumerate(((5.55,2.75,11,Lr),(4.45,2.75,12,Lb),(3.35,2.75,13,None))):rack(0,a,a+1.05,.75,h,s,c)
g.rbox(steel,(0,3.3,2.78),(.8,6.65,2.84),.01)
for i in range(12): # cables up from racks over tray
    y=3.6+i*.25;t=np.linspace(0,1,14);g.tube(R.choice((red,cob,blk,brs)),np.c_[.35+.1*np.sin(t*3+i),y+.2*np.sin(t*4+i),2.84+t*(1.05)],.016,6)
for i in range(6):t=np.linspace(0,1,30);g.tube((red,cob,blk,blk,brs,cob)[i],np.c_[.14+i*.035+0*t,6.9-3.7*t,3.62+.05*np.sin(t*14+i)-.0*t],.014,6)
for y in np.linspace(3.35,6.8,6):g.rbox(dst,(0,y-.015,3.55),(.42,y+.015,3.575),.003);
for x in(.08,.40):g.tube(dst,[(x,3.2,3.57),(x,7,3.57)],.012,6)
# pantry shelving with jars (front-left on wall B)
for z in(.12,.72,1.32,1.92,2.52):g.rbox(wood,(0.02,.35,z),(.62,3.05,z+.05),.01)
for y in(.37,1.7,3.0):
    for x in(.05,.58):g.rbox(blk,(x,y,0),(x+.035,y+.035,2.75),.004)
fill=[mat('fa','#d9a04a',.7,0,bump=1,bscale=30),mat('fb','#8c2f1e',.7,0,bump=1,bscale=30),mat('fc','#e8dcc0',.7,0,bump=1,bscale=30),mat('fd','#4f6b32',.7,0,bump=1,bscale=30),mat('fe','#3a2418',.7,0,bump=1,bscale=30)]
for z in(.17,.77,1.37,1.97,2.57):
    y=.5
    while y<2.85:
        k=R.random();r=R.uniform(.075,.11)
        if z<.2:
            if k<.6:g.box(R.choice((wood,dw)),(.32,y+.2,z+.18),(.48,.38,.36),.015);g.box(blk,(.565,y+.2,z+.24),(.01,.12,.04),.002);y+=.44
            else:
                for b in range(6):g.lathe(R.choice((red,grn,fill[0])),[(.0,0),(.06,.03),(.07,.07),(.05,.12),(.0,.135)],14,(.2+R.random()*.25,y+.05+R.random()*.25,z+R.random()*.1))
                y+=.42
        elif k<.62:
            h=R.uniform(.2,.36);q=R.random()*.75+.15
            for x in(.44,.2):g.lathe(glass,[(r*.95,0),(r,.02),(r,h-.04),(r*.8,h)],20,(x,y+r,z));g.cyl(R.choice(fill),(x,y+r,z+.01),r*.93,(h-.05)*q,20,.01);g.cyl(R.choice((brs,blk,red)),(x,y+r,z+h),r*.85,.035,20,.005)
            y+=2*r+.035
        elif k<.85: # drives
            for b in range(4):g.box(dst,(.4,y+.03+b*.055,z+.14),(.36,.042,.26),.006);g.box(R.choice((Lg,Lb,Lg)),(.582,y+.03+b*.055,z+.05),(.004,.012,.012),0)
            y+=.27
        else:
            for b in range(3):g.lathe(R.choice((white,cob,white)),[(.05,0),(.12,.045),(.125,.05),(.0,.015)],22,(.35,y+.13,z+b*.028))
            y+=.3
plant(.3,.9,2.57,1.1,60)
# oven/pizza tower right of stove + sink run
cabinet(4.65,6.3,y0,Y-.05,.9,doors=2);cabinet(6.35,8.95,y0,Y-.05,.9,doors=3)
g.rbox(blk,(4.8,Y-.72,.96),(5.75,Y-.1,1.55),.03);g.rbox(glow('mw','#ff9040',2.6),(4.88,Y-.725,1.05),(5.45,Y-.72,1.46),0);g.rbox(Lg,(5.53,Y-.725,1.38),(5.69,Y-.72,1.44),0)
for a in range(3):
    for b in range(4):g.box(steel,(5.55+a*.05,Y-.725,1.1+b*.05),(.03,.01,.03),.002)
g.rbox(blk,(6.9,y0+.12,.93),(8.1,Y-.28,.965),.03);g.rbox(dst,(6.98,y0+.2,.955),(8.02,Y-.36,.968),.02);g.tube(steel,[(7.5,Y-.2,.96),(7.5,Y-.2,1.42),(7.5,Y-.26,1.5),(7.5,Y-.40,1.5),(7.5,Y-.46,1.42),(7.5,Y-.46,1.34)],.022,10)
for i in range(6):g.lathe(white,[(.0,-.01),(.13,-.008),(.13,.0),(.0,.01)],26,(8.25+i*.055,y0+.45,1.11),'x')
g.rbox(steel,(8.2,y0+.25,.96),(8.65,y0+.7,.985),.005)
for i,(c,h) in enumerate(((grn,.34),(red,.3),(brs,.38),(dgrn,.33))):g.lathe(c,[(.045,0),(.05,.02),(.05,h*.6),(.018,h*.78),(.018,h),(.0,h+.005)],18,(5.95+(i%2)*.13,Y-.25-(i//2)*.14,.96))
# shelf w/ mugs & hanging pans on wall A between hood and window
g.rbox(wood,(4.85,Y-.32,2.75),(6.3,Y,2.8),.01)
for i in range(6):g.lathe((red,white,cob,steel,white,red)[i],[(.055,0),(.06,.01),(.062,.13),(.055,.13),(.05,.015),(0.001,.012)],20,(4.98+i*.23,Y-.17,2.8));g.ring((red,white,cob,steel,white,red)[i],(5.05+i*.23,Y-.175,2.865),.04,.028,.012,16,.003,'y')
g.tube(steel,[(4.8,Y-.12,2.45),(6.35,Y-.12,2.45)],.014,8)
for i in range(4):
    x=4.98+i*.38;r=.13+.02*(i%2);g.tube(blk,[(x,Y-.11,2.45),(x,Y-.10,2.12)],.013,6);g.lathe((cop,steel,cop,blk)[i],[(r,0),(r,.05),(r-.012,.05),(r-.015,.008),(0.001,.008)],30,(x,Y-.10,2.12-r),'y')
# knife strip
g.rbox(blk,(4.75,Y-.05,1.85),(6.2,Y-.02,1.92),.005)
for i in range(6):x=4.9+i*.22;l=.3-.03*(i%3);V=[(x-.025,Y-.06,1.95),(x+.03,Y-.06,1.95),(x+.03,Y-.06,1.95-l*.6),(x-.025,Y-.06,1.95-l)];g.add(steel,V,[[3,2,1,0],[0,1,2,3]]);g.box(blk,(x,Y-.065,2.03),(.03,.022,.16),.006)
# ISLAND = The Counter
ix0,ix1,iy0,iy1=3.1,6.7,3.25,4.55;g.rbox(carb,(ix0+.1,iy0+.12,.08),(ix1-.1,iy1-.1,.94),.02);g.rbox(wood,(ix0,iy0,.94),(ix1,iy1,1.03),.02);g.rbox(Lr,(ix0+.12,iy0+.11,.88),(ix0+2.3,iy0+.118,.9),0);g.rbox(Lb,(ix0+2.4,iy0+.11,.88),(ix1-.12,iy0+.118,.9),0)
for i in range(12):g.rbox(dw,(ix0+.18+i*.275,iy0+.1,.14),(ix0+.18+i*.275+.25,iy0+.122,.84),.008)
z=1.03;g.M=TR(4.15,3.85,z,rz=.5);al=mat('al','#8d97a6',.3,1);g.rbox(al,(-.36,-.25,0),(.36,.25,.022),.01)
for a in range(13):
    for b in range(5):g.box(blk,(-.30+a*.05,.18-b*.05,.024),(.04,.04,.008),.003)
g.rbox(dst,(-.12,-.21,.022),(.12,-.08,.025),.002);sm=TR(0,.25,.02,rx=-.28);g.M=g.M@sm;g.rbox(al,(-.36,0,0),(.36,.018,.48),.008);g.rbox(scr,(-.34,-.003,.02),(.34,0,.46),0);
r5=random.Random(6)
g.rbox(glow('side','#1c2536',1.),(-.34,-.004,.02),(-.24,-.003,.46),0)
for l in range(17):
    u=-.21+.03*r5.choice((0,0,1,1,2))
    for w in range(r5.randint(1,4)):
        q=r5.uniform(.03,.13);g.rbox((Lr,Lb,Lc,glow('ch','#c8d0da',3),glow('vi','#9b8aff',6))[r5.randrange(5)],(u,-.005,.435-l*.024),(min(u+q,.32),-.004,.445-l*.024),0);u+=q+.015
        if u>.28:break
g.M=None
g.M=TR(5.35,3.85,z,rz=.12);g.rbox(dw,(-.42,-.28,0),(.42,.28,.045),.012)
for i in range(9):g.lathe(mat('carrot','#f0701e',.4),[(.0,0),(.04,.002),(.04,.016),(.0,.018)],16,(-.3+i*.035,-.08+.012*math.sin(i*2),.05+.006*i*0),'x')
g.lathe(mat('carrot','#f0701e',.4),[(.042,0),(.035,.15),(.012,.3),(.0,.31)],16,(.05,-.08,.085),'x')
for i in range(3):g.lathe(red,[(.0,0),(.055,.012),(.075,.055),(.055,.1),(.0,.095)],20,(.25,.1-.0*i,.045)) if i==0 else g.lathe(red,[(.0,0),(.055,.012),(.075,.055),(.055,.1),(.0,.095)],20,(.08+.0*i,.12+.03*i,.045)) if i==1 else None
for i in range(24):g.lathe(grn,[(.0,0),(.02,.004),(.0,.008)],8,(-.25+R.random()*.25,.08+R.random()*.14,.046+R.random()*.02))
V=[(-.12,-.2,.05),(.26,-.215,.05),(.26,-.15,.05),(-.05,-.145,.05)];g.add(steel,[(a,b,c+.006) for a,b,c in V],[[0,1,2,3],[3,2,1,0]]);g.box(blk,(.34,-.18,.062),(.17,.035,.026),.008);g.M=None
g.lathe(white,[(.07,0),(.17,.09),(.175,.095),(.16,.09),(.06,.015),(.0,.014)],30,(6.2,4.15,z))
for i in range(7):g.lathe(R.choice((red,grn,fill[0])),[(.0,0),(.045,.015),(.055,.05),(.03,.09),(.0,.095)],16,(6.2+R.gauss(0,.05),4.15+R.gauss(0,.05),z+.04+.02*(i//3)))
g.lathe(red,[(.045,0),(.05,.1),(.044,.1),(.04,.012),(0.001,.012)],20,(4.72,3.52,z));g.cyl(mat('cof','#2a150c',.1),(4.72,3.52,z+.08),.043,.004,20,.001);pot(3.45,4.25,z,.13,.16,cop,False,mat('sauce','#c4301c',.15,0,coat_weight=1.))
g.box(blk,(5.95,3.55,z+.06),(.16,.16,.12),.01);
for i in range(4):g.box(dw,(5.9+.035*i,3.55,z+.2),(.025,.03,.16),.006)
for x in(3.6,4.7,5.8): # stools
    y=2.75;g.lathe(red,[(.19,.66),(.21,.68),(.21,.73),(.18,.75),(0.001,.75)],28,(x,y,0));g.cyl(steel,(x,y,.04),.028,.62,12,.004);g.lathe(steel,[(.2,0),(.2,.02),(.04,.05)],28,(x,y,0));g.ring(steel,(x,y,.25),.15,.135,.02,28,.005)
for x in(3.7,4.9,6.1): # pendants
    y=3.9;g.lathe(red,[(.26,0),(.24,.09),(.1,.2),(.05,.24),(.045,.24),(.09,.19),(.23,.085),(.25,0)],36,(x,y,2.55),caps=False);g.lathe(Lw,[(.0,.02),(.06,.05),(.06,.1),(.0,.14)],16,(x,y,2.55),caps=False);g.tube(blk,[(x,y,2.78),(x,y,4.7)],.010,6);point((x,y,2.5),130,'#ffc490',.08)
g.tube(steel,[(3.2,3.9,4.7),(6.6,3.9,4.7)],.025,8);
# THE PASS front-left
px0,px1,py0,py1=1.45,2.35,.55,2.75;g.rbox(steel,(px0,py0,.86),(px1,py1,.92),.012);g.rbox(steel,(px0,py0,.3),(px1,py1,.33),.008);g.rbox(steel,(px0+.05,py0,1.62),(px1-.3,py1,1.66),.008)
for y in(py0+.04,py1-.04):
    for x in(px0+.04,px1-.04):g.tube(steel,[(x,y,0),(x,y,.9)],.022,8)
    g.tube(steel,[(px0+.1,y,.9),(px0+.1,y,2.05)],.02,8)
g.tube(steel,[(px0+.1,py0+.02,2.05),(px0+.1,py1-.02,2.05)],.02,8)
for i in range(3):
    y=.95+i*.7;g.tube(blk,[(px0+.1,y,2.05),(px0+.42,y,2.05),(px0+.42,y,1.95)],.012,6);g.lathe(brs,[(.12,0),(.1,.09),(.03,.15)],24,(px0+.42,y,1.78),caps=False);g.lathe(Lr,[(.0,.0),(.055,.03),(.05,.08),(.0,.1)],14,(px0+.42,y,1.79),caps=False);spot((px0+.42,y,1.76),(px0+.42,y,0),60,'#ff8a50',95)
    g.lathe(white,[(.1,0),(.19,.022),(.195,.028),(.1,.01),(.0,.01)],34,(px0+.45,y,.92));k=i
    for b in range(9):
        a=b*.7;m=(red,grn,fill[0]) if k==0 else (cop,fill[2],grn) if k==1 else (fill[1],red,dgrn);g.lathe(m[b%3],[(.0,0),(.03,.01),(.03,.035),(.0,.045)],10,(px0+.45+.06*math.cos(a),y+.06*math.sin(a),.935+.015*(b%3)))
for i in range(7):y=.75+i*.27;g.box(white,(px1-.29,y,1.55-.02*(i%2)),(.005,.13,.2+.04*(i%3)),.001);[g.box(blk,(px1-.286,y,1.60-j*.03),(.003,.08+.0*j,.008),0) for j in range(4)]
for i in range(8):g.lathe(white,[(.1,0),(.15,.02),(.15,.026),(.0,.012)],26,(px0+.4,1.0+(i//4)*.9,.33+(i%4)*.03))
# GRILL front right
gx,gy=7.75,1.75;g.rbox(blk,(gx-.62,gy-.42,.55),(gx+.62,gy+.42,.95),.04);g.rbox(steel,(gx-.66,gy-.46,.95),(gx+.66,gy+.46,.99),.012);g.rbox(fire,(gx-.56,gy-.36,.93),(gx+.56,gy+.36,.992),0)
for i in range(130):s=R.uniform(.04,.08);g.box(blk if R.random()<.75 else fire,(gx+R.uniform(-.54,.54),gy+R.uniform(-.34,.34),.985+R.random()*.02),(s,s*R.uniform(.7,1.2),s*.7),.01,R.random()*3)
for i in range(24):x=gx-.58+i*.0505;g.tube(blk,[(x,gy-.42,1.055),(x,gy+.42,1.055)],.0085,6)
for i in range(3):g.tube(blk,[(gx-.62,gy-.38+i*.38,1.045),(gx+.62,gy-.38+i*.38,1.045)],.012,6)
for sx in(-1,1):
    for sy in(-1,1):g.tube(dst,[(gx+sx*.55,gy+sy*.35,.55),(gx+sx*.62,gy+sy*.4,0)],.028,8)
g.rbox(wood,(gx+.68,gy-.4,.9),(gx+1.0,gy+.4,.94),.01)
g.M=TR(gx-.02,gy+.02,1.07,rz=.18) # GPU steak
g.rbox(carb,(-.46,-.17,0),(.46,.17,.11),.02);g.rbox(steel,(-.47,-.175,.045),(.47,.175,.06),.006);g.rbox(Lg,(-.40,-.178,.075),(-.05,-.17,.092),0)
for i in range(3):
    c=-.3+i*.3;g.ring(dst,(c,0,.11),.135,.12,.014,36,.004);g.cyl(steel,(c,0,.112),.04,.012,20,.004)
    for b in range(9):a=b*2*pi/9;g.add(blk,[(c+.038*math.cos(a),.038*math.sin(a),.118),(c+.115*math.cos(a+.25),.115*math.sin(a+.25),.113),(c+.115*math.cos(a+.62),.115*math.sin(a+.62),.122),(c+.038*math.cos(a+.5),.038*math.sin(a+.5),.122)],[[0,1,2,3],[3,2,1,0]])
g.box(steel,(-.485,0,.055),(.02,.3,.13),.003);g.M=None
g.lathe(steel,[(.0,0),(.02,.01)],6,(gx,gy,1.1));point((gx,gy,1.35),30,'#ff6a28',.2)
for i in range(4):x=gx+.75+.06*i;g.lathe((red,white,brs,blk)[i],[(.03,0),(.03,.12),(.012,.15),(.012,.18)],12,(x,gy-.25+.03*i,.94))
# SOUS robot with chef hat
rx,ry=4.55,1.55;g.M=TR(rx,ry,0,rz=.62,s=1.12)
wh=mat('rb','#e6eaf0',.22,0,coat_weight=.8)
g.lathe(blk,[(.17,0),(.2,.03),(.2,.10),(.16,.13)],28);g.lathe(wh,[(.14,.13),(.23,.2),(.26,.42),(.24,.66),(.13,.76)],36);g.ring(Lb,(0,0,.32),.262,.25,.018,40,.002);g.cyl(steel,(0,0,.76),.06,.07,16,.005);g.box(wh,(0,0,1.02),(.46,.36,.36),.09);g.box(blk,(0,-.176,1.02),(.38,.02,.24),.012)
for s in(-1,1):g.lathe(Lc,[(.0,0),(.032,.002),(.032,.008),(.0,.01)],18,(s*.09,-.196,1.04),'y');g.cyl(steel,(s*.23 if s>0 else -.27,0,1.02),.06,.04,18,.01,'x')
t=np.linspace(-.7,.7,9);g.tube(Lc,np.c_[.07*np.sin(t),0*t-.19,.965-.03*np.cos(t)],.006,6)
g.lathe(wh,[(.17,1.19),(.175,1.34),(.18,1.36),(.27,1.44),(.29,1.54),(.24,1.63),(.1,1.67),(.0,1.67)],32);g.ring(red,(0,0,1.2),.182,.17,.05,32,.004)
g.tube(steel,[(-.24,0,.58),(-.36,-.12,.5),(-.34,-.34,.62)],.028,10);g.tube(steel,[(.24,0,.58),(.40,-.05,.62),(.42,-.22,.82)],.028,10);g.lathe(steel,[(.0,0),(.2,.004),(.21,.018),(.0,.012)],32,(-.32,-.42,.65));g.lathe(white,[(.05,0),(.1,.06),(.09,.06),(.0,.02)],24,(-.32,-.42,.665));g.cyl(cop,(-.32,-.42,.70),.085,.012,20,.003)
g.tube(steel,[(.42,-.22,.8),(.42,-.24,1.18)],.01,6);g.lathe(steel,[(.0,0),(.045,.02),(.05,.06),(.0,.025)],16,(.42,-.24,1.17));g.box(red,(0,-.262,.55),(.12,.012,.05),.004);g.M=None
# cat, crates, bin
g.M=TR(1.35,3.35,0,rz=.7);fur=mat('fur','#15161a',.8);g.lathe(fur,[(.0,0),(.13,.02),(.15,.12),(.11,.26),(.07,.33),(.0,.34)],20);g.lathe(fur,[(.0,-.09),(.07,-.06),(.09,0),(.07,.06),(.0,.085)],18,(0,-.05,.39))
for s in(-1,1):g.lathe(fur,[(.035,0),(.0,.07)],6,(s*.05,-.04,.45));g.box(Lg,(s*.033,-.135,.40),(.018,.01,.018),.002)
g.tube(fur,[(.05,.1,.03),(.2,.15,.03),(.28,.05,.05),(.27,-.08,.09)],.022,8);g.M=None
for a,b,c,q in((8.45,4.3,0,0),(8.5,4.95,0,.15),(8.45,4.55,.38,-.2)):
    g.M=TR(a,b,c,rz=q)
    for zz in(.03,.15,.27):
        for s in(-1,1):g.box(wood,(0,s*.27,zz+.04),(.6,.02,.09),.004);g.box(wood,(s*.29,0,zz+.04),(.02,.54,.09),.004)
    g.box(dw,(0,0,.02),(.58,.54,.02),.003)
    for i in range(16):g.lathe(R.choice((red,grn,fill[0],mat('carrot','#f0701e',.4))),[(.0,0),(.06,.02),(.08,.07),(.05,.13),(.0,.135)],14,(R.uniform(-.2,.2),R.uniform(-.18,.18),.2+R.random()*.06))
    g.M=None
g.rbox(mat('mat','#3a1512',.9,0,bump=.6,bscale=60),(3.2,5.6,0),(6.4,6.6,.02),.005)
g.build(35)
# signs
W0=lambda x,y,z:TR(x,y,z,rx=pi/2,rz=pi/2);W1=lambda x,y,z:TR(x,y,z,rx=pi/2)
nr,nb=glow('nr','#ff4030',22),glow('nb','#4f8dff',22);text('COOK',nr,W0(.08,1.22,3.52),.66,.012,HK);text('OS',nb,W0(.08,2.62,3.52),.66,.012,HK)
q=Geo('q');q.rbox(dw,(1.0,Y-.06,2.7),(1.95,Y-.02,3.85),.01) if 0 else None
q.rbox(dw,(.35,Y-.06,2.62),(2.0,Y-.01,3.92),.015);q.rbox(mat('cbd','#16201e',.9,0,cvar=.3,rscale=3),(.42,Y-.07,2.69),(1.93,Y-.055,3.85),.004);q.build()
ck=mat('ck','#e8ece8',.9,emit='#e8ece8',es=.5);CK='/System/Library/Fonts/Supplemental/Chalkduster.ttf'
for i,(s,z,sz) in enumerate((('TODAY',3.68,.2),('packet soup',3.42,.145),('fresh kernels',3.22,.145),('grilled GPU',3.02,.145),('no leftovers',2.82,.145))):text(s,ck if i else mat('ckr','#ff6a58',.9,emit='#ff5a48',es=1.2),W1(1.175,Y-.075,z),sz,.0005,CK)
for s,x in(('stove',3.35),):text(s,mat('lab','#e8433a',.5,emit='#e84438',es=1.5),W1(x,Y-.96-.01+.0,1.08),.001,.001,HK)
text('営業中',glow('nr2','#ff4030',5),W1(5.55,Y-.05,3.42),.46,.012,JP)
b=Geo('gnd');b.box(mat('gnd','#0b0e14',.22,0,rvar=.12,rscale=.5),(0,0,-1.05),(200,200,.2),0);b.build(0)
world('#22314f',1.1);area((2.6,3.2,6.6),(0,4.5,2.6),2.5,160,'#ffd2ac');area((5,4,6.6),(5,8,2.8),2.5,160,'#ffd2ac')
area((14,-6,13),(4,4,0),5,3000,'#ffdcc0');area((-3,-12,10),(4,3,0),7,1500,'#6a94ff');area((3.3,Y-.7,2.36),(3.3,Y-.7,0),1.6,45,'#ffc890',.3);area((7.6,Y-.3,2.6),(7,3,0),1.6,70,'#6f9cff',1.4);area((1.2,1.9,3.2),(3,1.9,1),1.8,60,'#ff5040',.5);area((1.4,5,2.),(3,5,.6),2.4,45,'#5f8cff',1.6)
cam((4.1+22,3.9-22,1.15+17.6),(4.1,3.9,1.15),50,ortho=16.5,shift=(0,.004))
render('kitchen',exposure=1.15,bloom=.06,vig=.4,top=.2,bounces=10,**args())
