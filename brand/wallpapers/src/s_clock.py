from blib import *
reset();random.seed(4);R=random.Random(4)
steel=mat('steel','#aab4c2',.24,1,rvar=.09,rscale=3);dark=mat('dark','#2a3038',.34,1,rvar=.1,rscale=2);brass=mat('brass','#c8913e',.25,1,rvar=.08,rscale=3);rose=mat('rose','#b8604a',.24,1,rvar=.07);blue=mat('blue','#1f49b8',.2,1);ruby=mat('ruby','#e0142a',.05,0,transmission_weight=.85,ior=1.76,emit='#e01020',es=.35);black=mat('blk','#0c0e12',.42,.7,rvar=.1,rscale=1.5)
def brushed(name,col,circ=True):
    m=mat(name,col,.28,1);nt=m.node_tree;p=nt.nodes['Principled BSDF'];g=nt.nodes.new('ShaderNodeTexCoord');w=nt.nodes.new('ShaderNodeTexWave');w.wave_type='BANDS';w.bands_direction='X';w.inputs['Scale'].default_value=1.3;w.inputs['Distortion'].default_value=0;w.wave_profile='SAW';mp=nt.nodes.new('ShaderNodeMapping');mp.inputs['Rotation'].default_value=(0,0,.6);nt.links.new(g.outputs['Object'],mp.inputs[0]);nt.links.new(mp.outputs[0],w.inputs[0]);b=nt.nodes.new('ShaderNodeBump');b.inputs['Strength'].default_value=.35;b.inputs['Distance'].default_value=.03;nt.links.new(w.outputs[1],b.inputs['Height']);nt.links.new(b.outputs[0],p.inputs['Normal']);return m
geneva=brushed('geneva','#626d7c')
def gear(N,mod,kind='inv'):
    P=[];r=N*mod/2
    for i in range(N):
        a=2*np.pi*i/N;d=2*np.pi/N
        for f,rr in((-.27,r-1.15*mod),(-.23,r-.35*mod),(-.13,r+.6*mod),(-.07,r+.95*mod),(.07,r+.95*mod),(.13,r+.6*mod),(.23,r-.35*mod),(.27,r-1.15*mod)):P.append((rr*math.cos(a+f*d),rr*math.sin(a+f*d)))
    return P,r
def ratchet(N,r):
    P=[]
    for i in range(N):
        a=2*np.pi*i/N;d=2*np.pi/N
        for f,rr in((0,r),(.12,r*.985),(.6,r*.9),(.85,r*.885)):P.append((rr*math.cos(a+f*d),rr*math.sin(a+f*d)))
    return P
def wheel(g,m,x,y,z,N,mod,th,rot,spk=5,out=None,hub=rose,tilt=0):
    P,r=out or gear(N,mod);n=len(P);g.M=TR(x,y,z,rz=rot)
    rim=r-1.15*mod-max(.10*r,.08);ang=[math.atan2(q[1],q[0]) for q in P];I=[(rim*math.cos(a),rim*math.sin(a)) for a in ang];g.strip(m,P,I,0,th)
    g.ring(m,(0,0,th*.15),rim+.001,rim-.035*r-.02,th*.55,96)
    h=max(.17*r,.12);g.ring(m,(0,0,-.02),h,h*.5,th+.05,40,.012)
    for k in range(spk):
        a=2*np.pi*k/spk;c,s=math.cos(a),math.sin(a);b=[]
        w0,w1=.085*r,.05*r;L0,L1=h*.8,rim+.01
        for q,w in((L0,-w0),((L0+L1)/2,-w1*.75),(L1,-w1*1.6),(L1,w1*1.6),((L0+L1)/2,w1*.75),(L0,w0)):b.append((q*c-w*s,q*s+w*c))
        g.prism(m,b,.02,th-.02,.012)
    g.cyl(steel,(0,0,-.5),h*.5,th+.75,24,.02);g.lathe(hub,[(h*.5,th+.03),(h*.62,th+.05),(h*.62,th+.09),(h*.3,th+.14),(h*.12,th+.14)],32);g.M=None
def screw(g,x,y,z,r=.16,m=None):
    m=m or blue;g.M=TR(x,y,z,rz=R.random()*3);g.ring(steel,(0,0,-.01),r*1.35,r*1.05,.03,32,.008);g.lathe(m,[(r,0),(r,.08),(r*.93,.105),(0.001,.12)],36);g.box(black,(0,0,.115),(r*1.7,r*.24,.03),.002);g.M=None
def jewel(g,x,y,z,r=.2):
    g.ring(brass,(x,y,z),r*1.55,r*1.02,.05,48,.015);g.lathe(ruby,[(r,0),(r,.03),(r*.8,.055),(r*.35,.05),(r*.2,.02)],40,(x,y,z));g.cyl(steel,(x,y,z-.02),r*.17,.09,16,.01)
g=Geo()
# plates: bottom w/ perlage
g.box(black,(0,0,-1.6),(60,60,.3),.02)
for i in range(-19,20):
    for j in range(-15,16):g.lathe(dark,[(.44,-1.45),(.43,-1.438),(.05,-1.449)],28,(i*.62+(j%2)*.31,j*.55,0))
W=[(0,0,-.2,84,.085,.2,0,6,brass),]
wheel(g,brass,-1.5,.4,-.25,96,.085,.2,0,6)
wheel(g,steel,3.55,1.25,.25,64,.085,.17,.03,5)
wheel(g,brass,-6.4,2.9,-.7,80,.09,.22,.1,6);wheel(g,rose,-5.9,-3.3,-.1,72,.085,.18,.0,5,hub=brass)
wheel(g,steel,1.3,-4.75,.15,58,.085,.18,.05,5);wheel(g,brass,6.6,-2.3,-.65,90,.085,.2,.02,6);wheel(g,dark,8.5,3.6,.0,76,.09,.22,.02,6);wheel(g,brass,2.9,6.1,-.5,86,.085,.2,.0,6);wheel(g,rose,-2.4,6.6,.05,60,.085,.18,0,5,hub=brass)
wheel(g,steel,-10.4,-.6,.0,88,.09,.2,.01,6);wheel(g,brass,-1.9,-8.2,-.5,78,.09,.2,.01,6);wheel(g,brass,-9.6,-6.2,-.6,84,.09,.2,.01,6);wheel(g,steel,5.7,-7.2,-.2,70,.09,.2,.01,6);wheel(g,dark,-8.4,7.5,-.2,80,.09,.2,.01,6);wheel(g,brass,11.7,-1.4,-.3,80,.09,.2,.01,6)
for x,y,z,n in((-1.5,.4,.15,16),(3.55,1.25,-.3,14),(1.3,-4.75,-.35,14),(-5.9,-3.3,.35,14),(6.6,-2.3,-.2,16),(-6.4,2.9,-.2,16)):
    P,r=gear(n,.085);g.M=TR(x,y,z);g.prism(steel,P,0,.42,.02);g.M=None
# escape wheel
E=ratchet(18,1.25);wheel(g,steel,6.0,.95,.62,18,.085,.1,.2,4,(E,1.25))
# ratchet + mainspring barrel
wheel(g,steel,-6.4,2.9,.35,40,.1,.16,0,5,(ratchet(44,2.35),2.35),hub=blue)
sp=[];
for t in np.linspace(0,2*np.pi*9,700):q=.55+t*.022;sp.append((-5.9+q*math.cos(t),-3.3+q*math.sin(t),.52))
g.tube(blue,sp,.035,6)
# balance wheel
bx,by,bz=1.9,-1.75,.95;g.ring(rose,(bx,by,bz),2.05,1.82,.22,160,.03);g.ring(brass,(bx,by,bz+.22),1.98,1.90,.02,160,.005)
for k in range(3):a=k*2*np.pi/3+.35;g.M=TR(bx,by,bz+.05,rz=a);g.prism(rose,[(.1,-.13),(.9,-.07),(1.86,-.16),(1.86,.16),(.9,.07),(.1,.13)],0,.12,.02);g.M=None
for k in range(18):
    a=2*np.pi*k/18+.1;g.M=TR(bx+2.05*math.cos(a),by+2.05*math.sin(a),bz+.11,rz=a);g.cyl(brass if k%3 else blue,(0,0,0),.075,.17,16,.012,'x');g.box(black,(.165,0,0),(.02,.13,.02),.001);g.M=None
sp=[(bx+(.16+t*.0128)*math.cos(t),by+(.16+t*.0128)*math.sin(t),bz+.34) for t in np.linspace(0,2*np.pi*13,1300)];g.tube(blue,sp,.0135,6)
g.cyl(steel,(bx,by,-.3),.09,2.05,24,.02);g.cyl(brass,(bx,by,bz+.24),.17,.17,28,.02)
# balance cock bridge
def bridge(m,pts,z,th,rad):
    from math import atan2
    # hull-ish smooth outline via offset polyline
    P=np.array(pts,float);t=np.gradient(P,axis=0);t/=np.linalg.norm(t,axis=1)[:,None];n=np.stack([-t[:,1],t[:,0]],1);r=np.array(rad)[:,None];L=P-n*r;Rr=(P+n*r)[::-1]
    e=[P[-1]+rad[-1]*np.array([math.cos(a),math.sin(a)]) for a in np.linspace(atan2(*(-n[-1])[::-1]),atan2(*(-n[-1])[::-1])+np.pi,14)[1:-1]];s=[P[0]+rad[0]*np.array([math.cos(a),math.sin(a)]) for a in np.linspace(atan2(*(n[0])[::-1]),atan2(*(n[0])[::-1])+np.pi,14)[1:-1]]
    g.prism(m,np.concatenate([L,e,Rr,s]),z,z+th,.05)
def bez(a,b,c,n=24):t=np.linspace(0,1,n)[:,None];a,b,c=map(np.array,(a,b,c));return (1-t)**2*a+2*t*(1-t)*b+t*t*c
bridge(geneva,bez((bx,by),(3.6,-3.2),(5.3,-4.9)),1.62,.24,np.interp(np.linspace(0,1,24),[0,.25,.7,1],[.5,.36,.6,.85]));jewel(g,bx,by,1.87,.24);screw(g,4.9,-4.55,1.87,.24);screw(g,5.45,-5.05,1.87,.13,steel)
g.cyl(dark,(5.1,-4.7,-1.4),.6,3.0,32)
bridge(geneva,bez((-1.5,.4),(-3.4,2.2),(-4.9,5.6)),.62,.26,np.interp(np.linspace(0,1,24),[0,.3,1],[.62,.5,.95]));jewel(g,-1.5,.4,.89,.27);screw(g,-4.4,4.5,.89,.24);screw(g,-4.95,5.5,.89,.2);g.cyl(dark,(-4.7,5.2,-1.4),.6,2,32)
bridge(geneva,bez((3.55,1.25),(5.2,3.4),(6.2,5.9)),.86,.25,np.interp(np.linspace(0,1,24),[0,.3,1],[.5,.42,.9]));jewel(g,3.55,1.25,1.12,.22);screw(g,5.9,4.9,1.12,.22);screw(g,6.2,5.75,1.12,.2)
bridge(geneva,bez((-5.9,-3.3),(-7.6,-4.6),(-8.0,-7.)),.72,.25,np.interp(np.linspace(0,1,24),[0,.3,1],[.5,.42,.8]));jewel(g,-5.9,-3.3,.98,.22);screw(g,-7.9,-6.1,.98,.22)
bridge(dark,bez((6.,.95),(7.9,.6),(9.6,-.9)),.95,.2,np.interp(np.linspace(0,1,24),[0,.3,1],[.34,.28,.6]));jewel(g,6.,.95,1.16,.16);screw(g,9.2,-.55,1.16,.2)
bridge(geneva,bez((1.3,-4.75),(-1.,-5.8),(-3.6,-5.6)),.55,.22,np.interp(np.linspace(0,1,24),[0,.3,1],[.42,.36,.7]));jewel(g,1.3,-4.75,.78,.18);screw(g,-3.3,-5.6,.78,.2)
# pallet fork
bridge(steel,bez((5.05,.0),(4.6,-.1),(3.55,-1.)),.72,.1,np.full(24,.08));g.box(ruby,(5.0,.5,.77),(.12,.4,.12),.01,.5);g.box(ruby,(5.55,-.25,.77),(.12,.4,.12),.01,-1.0);bridge(steel,bez((4.95,.55),(5.0,-.1),(5.6,-.3)),.72,.1,np.full(24,.09));jewel(g,4.95,0.02,.83,.1)
g.build()
world('#1a2233',1.,grad=[(0,'#020305'),(.5,'#0d1420'),(.62,'#33425e'),(.74,'#0a0e16'),(.86,'#8a93a6'),(.93,'#20242c')])
area((-10,9,12),(0,1,0),10,3000,'#ffe2c8',5);area((-13,-6,9),(-3,-2,0),6,700,'#cfe0ff',6);area((12,-2,8),(2,-1,0),6,2600,'#6f9cff',2.5);area((-3,-14,6),(1,-1,.5),7,900,'#ff6a48',2.5);area((4,6,15),(1,1,0),8,2200,'#ffffff')
cam((-5.2,-15.6,14.4),(.35,-.75,.2),52,f=.28,focus=(1.9,-2.2,1.2),roll=-.14)
render('clock',exposure=1.0,bloom=.05,vig=.5,**args())
