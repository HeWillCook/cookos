from blib import *
reset();R=random.Random(12);
sil=mat('sil','#12161d',.28,.85,rvar=.12,rscale=1.2);c1=mat('c1','#1d232d',.36,.7,rvar=.12);c2=mat('c2','#39434f',.3,.9,rvar=.1);c3=mat('c3','#0b0d11',.5,.2);gold=mat('gold','#d49a48',.24,1);cop=mat('cop','#b0563a',.28,1);stl=mat('stl','#9bb4ce',.25,1)
L=[glow('red','#ff3a26',26),glow('cob','#3f7dff',22),glow('cy','#5fc8f0',16),glow('wm','#ffb070',18)]
g=Geo();U=30
g.box(sil,(0,0,-.1),(140,140,.2),.01)
def traces(x0,y0,x1,y1,z,m,p):
    x=x0+p
    while x<x1-p*.5:g.box(m,(x,(y0+y1)/2,z),(p*.42,y1-y0,.03),.004);x+=p
def block(x0,y0,x1,y1,d=0):
    w,h=x1-x0,y1-y0;cx,cy=(x0+x1)/2,(y0+y1)/2
    if (w>1.7 or h>1.7) and not(d>3 and R.random()<.22):
        t=R.uniform(.32,.68);gp=(.30,.2,.12,.08,.06,.05,.05,.05)[min(d,7)]
        if w>h:m=x0+w*t;block(x0,y0,m-gp/2,y1,d+1);block(m+gp/2,y0,x1,y1,d+1)
        else:m=y0+h*t;block(x0,y0,x1,m-gp/2,d+1);block(x0,m+gp/2,x1,y1,d+1)
        return
    k=R.random();f=math.exp(-(cx*cx+cy*cy)/260);H=.12+R.random()**2.2*(.7+2.6*f)
    if k<.22: # sram: dense array
        g.rbox(c1,(x0,y0,0),(x1,y1,.14),.015);nx,ny=max(2,int(w/.13)),max(2,int(h/.13))
        for i in range(nx):
            for j in range(ny):
                q=R.random();g.box(c2 if q<.86 else (gold if q<.985 else L[R.choice((0,1,1,2))]),(x0+(i+.5)*w/nx,y0+(j+.5)*h/ny,.17),(w/nx*.62,h/ny*.62,.07+R.random()*.05),.008)
    elif k<.36: # bond pads / traces
        g.rbox(c3,(x0,y0,0),(x1,y1,.08),.01);traces(x0,y0,x1,y1,.095,gold if R.random()<.55 else cop,.075)
        if R.random()<.5:
            for i in range(int(w/.25)):g.cyl(gold,(x0+.15+i*.25,cy+R.uniform(-.3,.3)*h,.1),.055,.09,14,.02)
    elif k<.50: # finned heatsink
        g.rbox(c1,(x0,y0,0),(x1,y1,.16),.02);n=max(3,int(w/.1))
        for i in range(n):g.box(stl if k<.43 else c2,(x0+(i+.5)*w/n,cy,.16+H*.45),(w/n*.45,h*.94,H*.9),.006)
    else: # tower with setbacks
        z=0;a,b=w,h;m=R.choice((sil,c1,c1,c2,c3))
        for s in range(R.choice((1,2,2,3,4))):
            hh=H*(1,.55,.4,.3)[s];g.box(m,(cx,cy,z+hh/2),(a,b,hh),.02)
            if R.random()<.30 and hh>.1:g.box(L[R.choices((0,1,2,3),(5,4,2,2))[0]],(cx,cy,z+hh*R.uniform(.55,.9)),(a+.006,b+.006,.012),0)
            if hh>.35:
                for q in range(int(hh/.075)):
                    if R.random()<.8:g.box(c3,(cx,cy,z+.05+q*.075),(a+.008,b+.008,.022),0)
            z+=hh;a*=R.uniform(.55,.86);b*=R.uniform(.55,.86)
        t=R.random()
        if t<.35:
            nx,ny=max(1,int(a/.16)),max(1,int(b/.16))
            for i in range(nx):
                for j in range(ny):g.cyl(gold,(cx-a/2+(i+.5)*a/nx,cy-b/2+(j+.5)*b/ny,z-.005),.042,.05,12,.015)
        elif t<.6:g.box(c2,(cx,cy,z+.02),(a*.7,b*.7,.05),.01);g.cyl(stl,(cx+a*.2,cy,z),.012,.25+R.random()*.5,8,.003)
        elif t<.75:g.box(L[R.choice((0,1,3))],(cx,cy,z+.004),(a*.5,.03,.012),0)
nb=[(-U,-U*.12,-5.2,-U*.12)]
g0=3.6
# central die: big heat-spreader core w/ brand cuff stripe
core=2.6
def grid():
    xs=[-46,-33,-22,-12.5,-5.2,5.2,12.5,22,33,46]
    for i in range(9):
        for j in range(9):
            a,b,c,d=xs[i]+.32,xs[j]+.32,xs[i+1]-.32,xs[j+1]-.32
            if i==4 and j==4:continue
            if max(abs(xs[i]+xs[i+1]),abs(xs[j]+xs[j+1]))/2>30 and (xs[i]+xs[i+1]>30 or xs[j]+xs[j+1]<-30):continue
            block(a,b,c,d)
    for x in xs[1:-1]:
        for o,m in((-.14,0),(.14,1),(-.05,2),(.05,2)):
            for A in(0,1):
                sz=(.022,92,.012);c=(x+o,0,.012)
                if A:sz=(92,.022,.012);c=(0,x+o,.013)
                g.box(L[(0,1)[m]] if m<2 else gold,c,sz,0)
grid()
g.box(c1,(0,0,.2),(9.6,9.6,.4),.06);g.box(sil,(0,0,.55),(8.4,8.4,.35),.05);g.box(c3,(0,0,.95),(7,7,.5),.05)
for i in range(44):
    for s in(-1,1):
        p=-4.3+i*.2;g.box(gold,(p,s*4.5,.42),(.09,.5,.05),.01);g.box(gold,(s*4.5,p,.42),(.5,.09,.05),.01)
g.box(L[0],(0,0,.72),(7.06,7.06,.03),0);g.box(stl,(0,0,1.32),(6.2,6.2,.26),.05);g.box(sil,(0,0,1.5),(5.7,5.7,.12),.03)
# chef hat mark on die
E=Geo('hat')
g.build(30)
wh=mat('chalk','#f1f3f5',.35,.0,emit='#f1f3f5',es=.28);bk=mat('ink','#07080b',.4,.3)
def arc(cx,cy,r,a0,a1,n=40):return [(cx+r*math.cos(a),cy+r*math.sin(a)) for a in np.linspace(a0,a1,n)]
def acirc(x0,y0,r,x1,y1,large,sweep,n=40):
    x0_,y0_=(x0-x1)/2,(y0-y1)/2;d2=x0_**2+y0_**2;r=max(r,math.sqrt(d2));k=math.sqrt(max(r*r/d2-1,0))*(1 if large!=sweep else -1);cxp,cyp=k*y0_,-k*x0_;cx,cy=cxp+(x0+x1)/2,cyp+(y0+y1)/2;a=math.atan2(y0-cy,x0-cx);b=math.atan2(y1-cy,x1-cx)
    if sweep and b<a:b+=2*np.pi
    if not sweep and b>a:b-=2*np.pi
    return arc(cx,cy,r,a,b,n)
hat=[(13,40.2),(13,29.5)]+acirc(13,29.5,8.5,22.5,15.5,1,1)[1:]+acirc(22.5,15.5,10,41.5,15.5,0,1)[1:]+acirc(41.5,15.5,8.5,51,29.5,1,1)[1:]+[(51,40.2)]
S=.092;T=lambda p:((p[0]-32)*S,-(p[1]-30)*S)
E.prism(wh,[T(p) for p in hat][::-1],1.56,1.63,.01)
zz=[1.645]
def sline(P,w,ext=.35):
    for a,b in zip(P[:-1],P[1:]):
        (x0,y0),(x1,y1)=T(a),T(b);l=math.hypot(x1-x0,y1-y0);ux,uy=(x1-x0)/l,(y1-y0)/l;e=w*S*ext/2;h=w*S/2;zz[0]+=.0015
        q=[(x0-ux*e+uy*h,y0-uy*e-ux*h),(x1+ux*e+uy*h,y1+uy*e-ux*h),(x1+ux*e-uy*h,y1+uy*e+ux*h),(x0-ux*e-uy*h,y0-uy*e+ux*h)];E.prism(bk,q,1.60,zz[0])
sline([(17.2,24),(20.6,35.8),(24.7,27.3),(28.8,35.8),(32.2,24)],3.3)
A=acirc(46.5,26.1,5.8,46.5,34.1,1,0,48);cx=np.mean([p[0] for p in A[1:-1]]);c0=(46.5-math.sqrt(-0+5.8**2-4.0**2)*-1 if False else 46.5-math.sqrt(5.8**2-4.0**2),30.1)
o=[T((c0[0]+(p[0]-c0[0])*(5.8+1.65)/5.8,c0[1]+(p[1]-c0[1])*(5.8+1.65)/5.8)) for p in A];n=[T((c0[0]+(p[0]-c0[0])*(5.8-1.65)/5.8,c0[1]+(p[1]-c0[1])*(5.8-1.65)/5.8)) for p in A]
for k in range(len(A)-1):E.prism(bk,[o[k],o[k+1],n[k+1],n[k]],1.60,1.65)
sline([(23.2,15.2),(24.2,20)],2.1);sline([(40.8,15.2),(39.8,20)],2.1)
def rr(m,x,y,w,h):a=T((x+w/2,y+h/2));E.box(m,(*a,1.6),(w*S,h*S,.08),.01)
rr(stl,13,42.8,38,2.4);rr(glow('r2','#e84438',2.2),13,47.2,27,5.4);rr(glow('b2','#4f8dff',2.2),42.5,47.2,8.5,5.4)
E.build(30)
world('#1a2740',1.);area((-20,22,24),(0,0,0),14,24000,'#a8c0ff');area((26,10,12),(0,0,0),8,15000,'#ff9068');area((0,0,16),(0,0,0),6,500,'#ffffff')
fogbox((0,0,2),(130,130,5),.006,'#a8c0ff',.5)
cam((-15.5,-17.5,13.2),(1.2,1.3,.3),46,f=.22,focus=(0,-1.,1.5),roll=0)
render('city',vol=True,exposure=1.05,bloom=.11,vig=.4,calm=(.045,.17,.42),**args())
