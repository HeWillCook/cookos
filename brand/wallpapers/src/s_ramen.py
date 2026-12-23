from blib import *
import glob
reset();R=random.Random(31);pi=math.pi
J8=glob.glob('/System/Library/Fonts/*W8.ttc')[0];J6=glob.glob('/System/Library/Fonts/*W6.ttc')[0]
con=mat('con','#2c3038',.6,0,bump=.5,bscale=7,rvar=.2,rscale=2,cvar=.4);con2=mat('con2','#3a3436',.65,0,bump=.4,bscale=9,cvar=.4,rscale=1.5);con3=mat('con3','#1e2632',.55,0,bump=.4,bscale=9,cvar=.4,rscale=1.5);met=mat('met','#7a8494',.32,1,rvar=.15,rscale=4);dm=mat('dm','#262c35',.4,.8,rvar=.15);blk=mat('blk','#0b0d11',.5,.2);wood=mat('wood','#7a4426',.45,0,cvar=.45,rscale=5);dw=mat('dw','#3a2015',.45,0,cvar=.4,rscale=5);red=mat('red','#c42a1e',.5);white=mat('white','#e6e2d8',.5);ste=mat('ste','#aab6c4',.22,1);glass=mat('gls','#1a2230',.06,.3);cream=mat('cream','#d8c8a8',.6)
def noren(name,c):return mat(name,c,.8,0,bump=.2,bscale=60)
Lr,Lb,Lc,Lw,Lg,Lp=glow('Lr','#ff3424',14),glow('Lb','#3f7dff',14),glow('Lc','#5fd0f5',10),glow('Lw','#ffb060',9),glow('Lg','#5fe0a0',8),glow('Lp','#b070ff',10)
wins=[glow('w1','#ffb870',2.6),glow('w2','#ffd8a0',1.8),glow('w3','#7fb0e0',1.2),glow('w4','#ff8a50',1.6)]
# wet ground
gm=bpy.data.materials.new('wet');gm.use_nodes=True;nt=gm.node_tree;p=nt.nodes['Principled BSDF'];N,L=nt.nodes.new,nt.links.new;geo=N('ShaderNodeNewGeometry')
n1=N('ShaderNodeTexNoise');n1.inputs['Scale'].default_value=.75;n1.inputs['Detail'].default_value=5;n2=N('ShaderNodeTexNoise');n2.inputs['Scale'].default_value=38;n2.inputs['Detail'].default_value=6;[L(geo.outputs['Position'],q.inputs['Vector']) for q in(n1,n2)]
mr=N('ShaderNodeMapRange');mr.inputs[1].default_value=.42;mr.inputs[2].default_value=.60;mr.inputs[3].default_value=.025;mr.inputs[4].default_value=.34;L(n1.outputs[0],mr.inputs[0]);L(mr.outputs[0],p.inputs['Roughness']);b=N('ShaderNodeBump');b.inputs['Distance'].default_value=.012;ms=N('ShaderNodeMapRange');ms.inputs[1].default_value=.44;ms.inputs[2].default_value=.62;ms.inputs[3].default_value=.015;ms.inputs[4].default_value=.8;L(n1.outputs[0],ms.inputs[0]);L(ms.outputs[0],b.inputs['Strength']);L(n2.outputs[0],b.inputs['Height']);L(b.outputs[0],p.inputs['Normal']);p.inputs['Base Color'].default_value=(*hexc('#14171c'),1);p.inputs['Specular IOR Level'].default_value=.9
g=Geo('r');g.box(gm,(0,20,-.05),(40,80,.1),0)
g.rbox(con,(-3.6,-8,0),(-2.75,50,.14),.02);g.rbox(con,(4.9,-8,0),(6,50,.14),.02)
for i in range(30):g.box(blk,(-2.62,-4+i*1.6,.004),(.16,.7,.006),0)
g.cyl(dm,(-1.2,2.2,-.012),.42,.02,40,.004)
for i in range(7):g.box(blk,(-1.2,2.2-.3+i*.1,.009),(.55,.02,.004),0)
def ac(x,y,z,s):
    g.box(cream if R.random()<.5 else met,(x,y,z),(.34,.8,.56),.025);g.ring(blk,(x+s*.172,y-.08,z),.23,.21,.012,28,.002,'x');g.cyl(blk,(x+s*.168,y-.08,z),.20,.004,24,.001,'x')
    for k in range(5):g.ring(dm,(x+s*.176,y-.08,z),.04+k*.04,.034+k*.04,.006,22,.001,'x')
    g.tube(blk,[(x,y+.4,z-.1),(x-s*.1,y+.5,z-.3),(x-s*.12,y+.5,z-1.6)],.02,6)
SG=[]
def building(s,y0,y1,x,hh,m,floors):
    # s=+1 left bldg facing +x ; -1 right bldg facing -x
    D=9;xc=x-s*D/2;g.box(m,(xc,(y0+y1)/2,hh/2),(D,y1-y0,hh),.03);W=y1-y0;fh=(hh-3.1)/floors
    g.box(dm,(x+s*.06,(y0+y1)/2,3.0),(.18,W,.12),.01)
    for f in range(floors):
        z=3.3+f*fh;n=max(1,int(W/1.35))
        for i in range(n):
            y=y0+(i+.5)*W/n;ww=W/n*.62;wh=fh*.55;lit=R.random()<.42
            g.box(blk,(x+s*.02,y,z+wh/2+.2),(.12,ww+.1,wh+.1),.01);g.box(R.choice(wins) if lit else glass,(x+s*.075,y,z+wh/2+.2),(.02,ww,wh),0);g.box(dm,(x+s*.09,y,z+wh/2+.2),(.03,.03,wh),0);g.box(dm,(x+s*.09,y,z+wh*.62+.2),(.03,ww,.03),0)
            if lit and R.random()<.6:g.box(blk,(x+s*.088,y+R.uniform(-.2,.2)*ww,z+wh*.35+.2),(.01,ww*R.uniform(.2,.4),wh*R.uniform(.4,.7)),0)
            k=R.random()
            if k<.28:ac(x+s*.24,y,z-.02,s)
            elif k<.48:
                g.box(dm,(x+s*.35,y,z+.08),(.65,ww+.35,.06),.01)
                for q in range(9):g.tube(dm,[(x+s*.66,y-ww/2-.14+q*(ww+.28)/8,z+.1),(x+s*.66,y-ww/2-.14+q*(ww+.28)/8,z+.75)],.011,5)
                g.tube(dm,[(x+s*.66,y-ww/2-.16,z+.75),(x+s*.66,y+ww/2+.16,z+.75)],.018,6)
                if R.random()<.7:
                    for q in range(4):g.box(R.choice((red,white,mat('cl','#35589a',.8))),(x+s*.52,y-ww/2+.1+q*.22,z+.75),(.012,.17,.3+.1*R.random()),0)
        if R.random()<.8:g.box(m,(x+s*.03,(y0+y1)/2,z-.08),(.14,W,.1),.01)
    for q in range(2):yy=y0+.12+R.random()*.3+q*(W-.6);g.tube(R.choice((met,dm)),[(x+s*.1,yy,0),(x+s*.1,yy,hh)],R.choice((.04,.06)),8)
def shutter(s,x,y0,y1,m,lit=None):
    if lit:g.box(lit,(x+s*.02,(y0+y1)/2,1.4),(.02,y1-y0,2.4),0)
    else:
        for i in range(24):g.box(m,(x+s*.05,(y0+y1)/2,.2+i*.105),(.05,y1-y0,.095),.02)
yy=-3.5;k=0
for y1,hh,f,m in((.8,9.5,3,con2),(5.2,12,4,con3),(9.4,10,3,con),(14.5,16,6,con2),(20,13,4,con3),(27,20,7,con),(36,17,6,con2)):building(1,yy,y1,-3.6,hh,m,f);yy=y1+.06
yy=4.9
for y1,hh,f,m in((9.8,13,4,con3),(15,11,4,con2),(21,18,6,con),(28,14,5,con3),(37,21,7,con2)):building(-1,yy,y1,5.9-.2*0,hh,m,f);yy=y1+.06
building(-1,-4,4.8,8.2,12,con2,4)
shutter(1,-3.6,1.1,3.0,dm);shutter(1,-3.6,3.4,4.9,None,wins[0]);shutter(1,-3.6,6,8.6,None,wins[1]);shutter(-1,5.9,5.6,9.2,None,wins[0]);shutter(-1,5.9,10.5,14,None,wins[3]);shutter(1,-3.6,10,13.8,None,wins[3])
for i in range(5):g.box(blk,(-3.56,3.55+i*.32,1.4),(.05,.035,2.4),0)
# distant tower glow
for i in range(7):
    x=-2.4+i*1.3;h=18+R.random()*26;g.box(con3,(x,62+i%3*6,h/2),(1.25,3,h),0)
    for a in range(4):
        for b_ in range(int(h/.9)):
            if R.random()<.4:g.box(R.choice(wins),(x-.45+a*.3,60.4+i%3*6,1+b_*.9),(.16,.05,.4),0)
# neon signs
def sign(txt,x,y,z,w,h,c,bgc=blk,s=.6,vert=True,face=0,font=J8,box=True):
    M=TR(x,y,z,rx=pi/2,rz=face);g.M=TR(x,y,z,rz=face)
    if box:g.box(bgc,(0,.08,0),(w,.14,h),.02);[g.box(c,(sx*(w/2+.005),.02,0),(.018,.018,h),0) for sx in(-1,1)];[g.box(c,(0,.02,sz*(h/2)),(w,.018,.018),0) for sz in(-1,1)]
    g.M=None
    if vert:
        n=len(txt)
        for i,ch in enumerate(txt):
            if ch=='ー':SG.append((ch,c,M@Matrix.Translation((0,((n-1)/2-i)*s*1.08,.01))@Matrix.Rotation(pi/2,4,'Z'),s))
            else:SG.append((ch,c,M@Matrix.Translation((0,((n-1)/2-i)*s*1.08,.01)),s))
    else:SG.append((txt,c,M@Matrix.Translation((0,0,.01)),s))
sign('居酒屋',-2.85,3.2,4.7,.95,2.7,Lr,s=.74);sign('カラオケ',-2.95,8.8,6.6,.95,3.6,Lb,s=.74);sign('酒',-2.8,5.6,2.95,.8,.85,Lw,s=.6);sign('寿司',-2.9,13.6,5,1.1,2.2,Lc,s=.9);sign('薬',-2.6,18,8.3,1.4,1.5,Lg,s=1.1);sign('ホテル',5.05,9,7.0,1.0,3.0,Lp,s=.8);sign('本',5.2,13.6,4.6,1.1,1.2,Lw,s=.9);sign('麻雀',4.9,18.5,8.2,1.4,2.8,Lr,s=1.15);sign('二十四時',-2.4,25,11,1.7,5.4,Lr,s=1.25);sign('珈琲',5.1,5.9,4.35,.8,1.7,Lc,s=.66)
for x,y,z,s,c in((-3.52,-1.2,3.6,1,Lb),(-3.52,6.9,3.15,1,Lr),(5.82,7.4,3.2,-1,Lr)):g.tube(c,[(x,y-1,z),(x,y+1,z)],.022,8)
# ===== RAMEN STAND front right, facing camera (-y)
sx0,sx1,sy0,sy1=.75,4.75,.6,3.4
g.rbox(dw,(sx0,sy0,0),(sx1,sy1,.12),.02)
for x in(sx0+.06,sx1-.06):
    for y in(sy0+.06,sy1-.06):g.box(dw,(x,y,1.45),(.12,.12,2.7),.015)
for i in range(20):g.rbox(wood,(sx0+.12+i*.188,sy0+.10,.14),(sx0+.12+i*.188+.178,sy0+.14,1.0),.008)
g.rbox(wood,(sx0-.12,sy0-.36,1.0),(sx1+.12,sy0+.28,1.07),.015);g.rbox(wood,(sx0+.1,sy0+.28,1.07),(sx1-.1,sy0+.5,1.27),.012)
g.rbox(cream,(sx0,sy1-.05,.12),(sx1,sy1,2.8),0);g.rbox(wood,(sx0,sy0+.1,.12),(sx0+.05,sy1,1.2),0);g.rbox(wood,(sx1-.05,sy0+.1,.12),(sx1,sy1,2.8),0)
# roof w/ tiles
for i in range(11):
    y=sy0-.95+i*.40;z=2.86+i*.085;g.rbox(dm if i%2 else blk,(sx0-.4,y,z),(sx1+.4,y+.46,z+.05),.012)
    for k in range(26):g.tube(dm,[(sx0-.38+k*.19,y-.02,z+.055),(sx0-.38+k*.19,y+.44,z+.075)],.028,6)
g.rbox(red,(sx0-.42,sy0-.98,2.72),(sx1+.42,sy0-.92,2.9),.01);g.rbox(Lw,(sx0+.2,sy0-.86,2.70),(sx1-.2,sy0-.83,2.72),0)
for y in(1.1,1.9,2.7):g.rbox(Lw,(sx0+.4,y,2.66),(sx1-.4,y+.05,2.69),0)
g.rbox(dw,(sx0,sy0,2.62),(sx1,sy0+.1,2.8),.01)
# sign on roof
g.rbox(blk,(1.15,sy0-.55,3.18),(4.35,sy0-.35,4.0),.03)
for z in(3.22,3.96):g.rbox(Lr,(1.2,sy0-.565,z-.01),(4.3,sy0-.55,z+.01),0)
SG.append(('ラーメン',Lr,TR(2.35,sy0-.57,3.59,rx=pi/2),.56));SG.append(('クック',Lb,TR(3.78,sy0-.57,3.59,rx=pi/2),.29))
for x in(1.4,4.1):g.tube(dm,[(x,sy0-.4,3.2),(x,sy0+.2,2.9)],.03,6)
# noren
nr=noren('nr','#c8241a');nn=17
for i in range(5):
    x0=sx0+.14+i*.745;w=.71;V=[];F=[]
    for a in range(nn):
        for b_ in range(9):
            u=a/(nn-1);v=b_/8;V.append((x0+u*w,sy0-.02+.028*math.sin(u*13+i)*v+.05*v*math.sin(i*2.1),2.64-.62*v))
    for a in range(nn-1):
        for b_ in range(8):q=a*9+b_;F.append([q,q+9,q+10,q+1])
    g.add(nr,V,F);SG.append(('ラーメン屋'[i],white,TR(x0+w/2,sy0-.085,2.31,rx=pi/2),.42))
g.tube(dw,[(sx0,sy0-.01,2.65),(sx1,sy0-.01,2.65)],.022,8)
# lanterns
lm=bpy.data.materials.new('lan');lm.use_nodes=True;nt=lm.node_tree;P=nt.nodes['Principled BSDF'];P.inputs['Base Color'].default_value=(*hexc('#d8281a'),1);P.inputs['Emission Color'].default_value=(*hexc('#ff3818'),1);P.inputs['Emission Strength'].default_value=2.6;P.inputs['Roughness'].default_value=.6
def lantern(x,y,z,s=1,t=None):
    pr=[]
    for i in range(29):u=i/28;r=.24*math.sin(pi*(.17+.66*u))**.6;pr.append((s*(r+(.006 if i%2 else -.004)),s*(u*.62)))
    g.lathe(lm,pr,32,(x,y,z));g.cyl(blk,(x,y,z-.04*s),.12*s,.05*s,24,.005);g.cyl(blk,(x,y,z+.61*s),.12*s,.05*s,24,.005);g.tube(blk,[(x,y,z+.65*s),(x,y,z+.85*s)],.01,5);g.tube(red,[(x,y,z-.04*s),(x,y,z-.2*s)],.012*s,6)
    if t:
        for i,c in enumerate(t):SG.append((c,blk,TR(x,y-.262*s,z+(.45-.25*i)*s,rx=pi/2),.2*s))
for x in(sx0-.22,sx1+.22):lantern(x,sy0-.78,1.98,1.05,'拉麺');point((x,sy0-1.2,2.2),26,'#ff5a34',.2)
for i in range(7):t=(i+.5)/7;lantern(-3.1+t*8.,5.5+R.gauss(0,.05),4.35-.55*4*t*(1-t)-.1,.62)
g.tube(blk,[(-3.5+8.8*t,5.5,4.95-2.2*t*(1-t)) for t in np.linspace(0,1,24)],.012,5)
for i in range(9):t=(i+.5)/9;lantern(-3.3+t*9.,11.5,6.9-.7*4*t*(1-t)-.1,.66)
# interior: shelves, bowls, bottles, menu strips
for z in(1.55,1.95,2.32):
    g.rbox(wood,(sx0+.15,sy1-.4,z),(sx1-.15,sy1-.06,z+.035),.006);x=sx0+.22
    while x<sx1-.25:
        k=R.random()
        if k<.5:c=R.choice((red,white,mat('bw','#2a55a8',.3),mat('gb','#2c5a38',.12,0,transmission_weight=.5)));hh=R.uniform(.16,.27);g.lathe(c,[(.035,0),(.038,.01),(.038,hh*.6),(.014,hh*.78),(.014,hh),(.0,hh)],14,(x+.04,sy1-.22,z+.035));x+=.10
        elif k<.8:
            c=R.choice((white,red,mat('bw','#2a55a8',.3)))
            for b_ in range(R.randint(2,5)):g.lathe(c,[(.045,0),(.11,.055),(.115,.055),(.0,.01)],20,(x+.12,sy1-.22,z+.035+b_*.03))
            x+=.26
        else:g.box(R.choice((wood,red,cream)),(x+.09,sy1-.22,z+.13),(.15,.18,.19),.008);x+=.21
for i in range(9):g.box(cream,(sx0+.4+i*.4,sy1-.42,2.52),(.14,.008,.30),0);SG.append(('麺酒餃子飯茶丼汁'[i%8],blk,TR(sx0+.4+i*.4,sy1-.43,2.56,rx=pi/2),.11))
def ramen(x,y,z,s=1):
    g.lathe(red,[(.07*s,0),(.075*s,.02*s),(.16*s,.10*s),(.175*s,.125*s),(.165*s,.125*s),(.15*s,.1*s),(.0,.095*s)],32,(x,y,z));g.cyl(mat('broth','#c87a30',.08,0,coat_weight=1.),(x,y,z+.095*s),.155*s,.01,32,.001);g.lathe(mat('egg1','#fff0d0',.35),[(.0,0),(.045,.004),(.04,.016),(.0,.018)],18,(x+.05,y-.03,z+.106));g.lathe(mat('yolk','#ff9020',.3),[(.0,0),(.022,.002),(.0,.012)],14,(x+.05,y-.03,z+.122));g.box(blk,(x-.05,y+.08,z+.16),(.09,.008,.12),0)
    for i in range(7):g.lathe(mat('neg','#4fa03c',.5),[(.0,0),(.012,.002),(.0,.006)],8,(x+R.gauss(0,.05),y+R.gauss(0,.05),z+.107))
    for d in(0,.02):g.tube(wood,[(x-.2,y-.13+d,z+.13),(x+.19,y+.05+d,z+.145)],.005,5)
for x in(1.5,2.55,4.05):ramen(x,sy0-.12,1.07)
for x in(1.12,2.05,3.2,3.55):g.lathe(R.choice((blk,red)),[(.03,0),(.03,.1),(.012,.13),(.012,.16),(.0,.16)],12,(x,sy0+.12,1.07));g.cyl(wood,(x+.1,sy0+.12,1.07),.035,.1,14,.004)
# pots
for x,r,h in((1.35,.24,.42),(2.0,.21,.34),(4.05,.27,.46)):g.lathe(ste,[(r,0),(r,h),(r+.015,h+.01),(r-.01,h),(r-.015,.02)],32,(x,1.55,1.05));g.cyl(mat('soup','#c0702c',.1),(x,1.55,1.05+h*.8),r-.015,.01,28,.001)
g.rbox(ste,(sx0+.1,1.2,.2),(sx1-.1,1.95,1.05),.02)
for x in(1.3,1.95,4.0):
    for k in range(10):a=k*pi/5;g.lathe(Lb,[(.012,0),(.0,.05)],6,(x+.12*math.cos(a),1.2+.0*a,1.0),caps=False) if 0 else None
# people
skin=mat('skin','#b87a5a',.55);hair=mat('hair','#120d0c',.6)
def cook(x,y):
    w=mat('wt','#eef0f3',.7);g.lathe(w,[(.2,1.0),(.23,1.25),(.25,1.45),(.2,1.58),(.08,1.64),(.0,1.65)],28,(x,y,0));g.lathe(skin,[(.055,1.6),(.06,1.68),(.105,1.74),(.12,1.84),(.105,1.94),(.0,1.96)],26,(x,y,0));g.lathe(w,[(.125,1.90),(.13,2.02),(.135,2.04),(.2,2.10),(.215,2.18),(.18,2.26),(.07,2.29),(.0,2.29)],28,(x,y,0));g.ring(red,(x,y,1.90),.132,.12,.04,28,.004)
    g.tube(w,[(x-.23,y,1.5),(x-.34,y-.12,1.3),(x-.24,y-.32,1.24)],.06,12);g.tube(w,[(x+.23,y,1.5),(x+.36,y-.12,1.34),(x+.38,y-.32,1.42)],.06,12);g.lathe(skin,[(.0,0),(.045,.03),(.045,.07),(.0,.09)],14,(x-.24,y-.36,1.2));g.lathe(skin,[(.0,0),(.045,.03),(.045,.07),(.0,.09)],14,(x+.38,y-.36,1.4));g.tube(ste,[(x+.38,y-.38,1.44),(x+.44,y-.5,1.72)],.010,6);g.lathe(ste,[(.0,0),(.07,.05),(.075,.08),(.0,.03)],18,(x+.44,y-.5,1.68));g.rbox(red,(x-.15,y-.245,1.0),(x+.15,y-.215,1.42),.01)
    for s in(-1,1):g.lathe(hair,[(.0,0),(.012,.005),(.0,.01)],8,(x+s*.04,y-.118,1.845),'y')
cook(3.0,1.55)
def cust(x,y,c,hc=hair,hood=False):
    g.lathe(red,[(.17,.60),(.19,.62),(.19,.67),(.0,.69)],26,(x,y,0));g.cyl(met,(x,y,.02),.03,.6,12,.004);g.lathe(met,[(.2,0),(.2,.02),(.04,.05)],24,(x,y,0))
    g.lathe(c,[(.17,.66),(.21,.74),(.20,.95),(.235,1.18),(.20,1.30),(.07,1.36),(.0,1.36)],28,(x,y,0));g.lathe(hc,[(.06,1.32),(.10,1.38),(.125,1.48),(.115,1.58),(.06,1.645),(.0,1.65)],26,(x,y+.04,0))
    for s in(-1,1):g.tube(c,[(x+s*.21,y,1.22),(x+s*.30,y+.14,1.04),(x+s*.16,y+.40,1.12)],.058,12);g.tube(mat('jean','#1c2740',.8),[(x+s*.09,y,.72),(x+s*.12,y+.30,.68),(x+s*.12,y+.32,.30)],.075,12);g.box(blk,(x+s*.12,y+.36,.25),(.1,.24,.09),.03)
cust(1.5,-.05,mat('coat1','#26406e',.75,0,bump=.3,bscale=40));cust(2.55,-.08,mat('coat2','#6e2420',.75,0,bump=.3,bscale=40),mat('hair2','#4a2616',.6))
x=4.05;g.lathe(red,[(.17,.60),(.19,.62),(.19,.67),(.0,.69)],26,(x,-.1,0));g.cyl(met,(x,-.1,.02),.03,.6,12,.004);g.lathe(met,[(.2,0),(.2,.02),(.04,.05)],24,(x,-.1,0))
# vending machine left
def vend(y,c,l):
    x=-3.05;g.rbox(c,(x-.42,y,.14),(x+.36,y+1.0,2.05),.03);g.rbox(l,(x+.362,y+.08,.95),(x+.37,y+.92,1.93),0)
    for r in range(4):
        for k in range(7):g.lathe(R.choice((red,mat('cb','#2c5cc0',.3),mat('cg','#3a9a58',.3),white,mat('co','#e08a2c',.3))),[(.03,0),(.033,.01),(.033,.13),(.025,.15),(.0,.15)],12,(x+.40,y+.15+k*.116,.99+r*.235))
        g.box(blk,(x+.385,y+.5,.975+r*.235),(.05,.84,.018),0)
    g.rbox(blk,(x+.36,y+.15,.3),(x+.375,y+.85,.52),.01);g.box(Lg,(x+.372,y+.84,.8),(.01,.06,.05),0)
vend(-.35,mat('vr','#b8221a',.3,0,coat_weight=.6),glow('vl','#e8f2ff',3.2));vend(.75,mat('vb','#1f4aa8',.3,0,coat_weight=.6),glow('vl2','#cfe6ff',3.2))
# crates, trash, bike-ish, cones, umbrella
for a,b_,z,q in((-2.35,3.6,0,.1),(-2.4,3.65,.32,-.1),(-2.3,4.2,0,.4),(5.15,.3,0,.2),(5.2,.25,.32,.05),(5.15,.3,.64,.3)):
    g.M=TR(a,b_,z,rz=q);c=R.choice((mat('cr1','#b86a1c',.5),mat('cr2','#2a5a9a',.5),red))
    for s in(-1,1):
        for zz in(.05,.15,.25):g.box(c,(0,s*.2,zz),(.52,.02,.07),.004);g.box(c,(s*.25,0,zz),(.02,.4,.07),.004)
    for i in range(6):g.lathe(mat('gb','#2c5a38',.12,0,transmission_weight=.5),[(.035,0),(.035,.2),(.013,.28),(.0,.34)],10,(-.17+.17*(i%3),-.09+.18*(i//3),.03))
    g.M=None
for i in range(6):a,b_=-2.95+R.gauss(0,.18),5.7+R.gauss(0,.3);g.lathe(blk,[(.0,0),(.24,.06),(.26,.24),(.12,.42),(.04,.46),(.06,.52)],16,(a,b_,.12))
g.M=TR(.42,.15,0,rz=.25);g.box(dw,(0,0,.55),(.5,.05,.85),.01);g.box(blk,(0,-.03,.58),(.42,.01,.74),0);g.M=None
for i,(s,z) in enumerate((('本日',.82),('豚骨',.62),('八百',.42))):SG.append((s,(Lr,Lw,Lw)[i],TR(.42+.01,.15-.045,z,rx=pi/2,rz=.25),.15))
# overhead wires, poles
for x,y in((-2.55,7.6),(4.75,16.),(-2.5,17.)):
    g.cyl(con,(x,y,0),.13,11,16,.01)
    for z in(8.2,9.,9.8):g.box(dm,(x,y,z),(1.8,.1,.1),.01);[g.lathe(white,[(.04,0),(.05,.05),(.03,.1),(.0,.11)],10,(x+q,y,z+.05)) for q in(-.8,-.45,.45,.8)]
    g.cyl(met,(x+.35,y,7.0),.26,.9,20,.03)
for i in range(46):
    a=np.array([R.choice((-3.6,-2.5)),R.uniform(0,30),R.uniform(4.6,11)]);b_=np.array([R.uniform(4.6,6),a[1]+R.gauss(0,3.5),R.uniform(4.8,11)]);t=np.linspace(0,1,18)[:,None];Q=a*(1-t)+b_*t;Q[:,2]-=R.uniform(.2,1.)*4*(t*(1-t))[:,0];g.tube(blk,Q,R.choice((.010,.014,.02)),4)
for i in range(16):a=R.uniform(-1.5,2);t=np.linspace(0,1,24)[:,None];Q=np.array([-2.5,7.6,8.2+(i%3)*.8])*(1-t)+np.array([4.75 if i%2 else -2.5,16. if i%2 else 17.,8.2+(i%3)*.8])*t;Q[:,0]+=(i%4-1.5)*.4;Q[:,2]-=.5*4*(t*(1-t))[:,0];g.tube(blk,Q,.012,4)
# person w/ umbrella far
def umb(x,y,c,l=.0):
    g.lathe(c,[(.0,2.12),(.2,2.09),(.42,1.98),(.58,1.80),(.57,1.80),(.41,1.965),(.0,2.10)],12,(x,y,0));g.tube(met,[(x,y,1.1),(x,y,2.16)],.011,6);cc=mat('ct','#14171f',.8);g.lathe(cc,[(.13,.45),(.19,.7),(.18,1.1),(.21,1.38),(.08,1.5),(.0,1.5)],22,(x+.1,y,0));g.lathe(hair,[(.05,1.48),(.1,1.56),(.115,1.66),(.0,1.78)],18,(x+.1,y,0));[g.lathe(cc,[(.06,0),(.07,.5)],12,(x+.1+s*.08,y+s*.1,0)) for s in(-1,1)]
umb(-.7,6.8,mat('um1','#c42a1e',.35));umb(.35,9.8,mat('um2','#1c2230',.35));umb(-1.6,13,mat('um3','#2a55a8',.35))
g.build(35)
for ch,m,M,s in SG:text(ch,m,M,s,.008,J8 if m is not blk else J6)
# rain + splash
rn=Geo('rain');rm=glow('rm','#9fc0ff',.55)
for _ in range(1500):
    y=R.uniform(-5.5,20);x=R.uniform(-3.5,5.5);z=R.uniform(0,9);l=R.uniform(.12,.34)
    if .3<x<5.2 and -.4<y<3.6 and z<4:continue
    rn.add(rm,[(x,y,z),(x+.0028,y,z),(x+.0028+.03*l,y,z+l),(x+.03*l,y,z+l)],[[0,1,2,3]])
for _ in range(260):
    x,y=R.uniform(-2.5,4.6),R.uniform(-4,5);r=R.uniform(.02,.09);rn.ring(mat('rip','#7a8494',.05,.6),(x,y,.0),r+.003,r,.0035,18,.0005)
rn.build(0)
world('#1c2a4c',.5)
area((2.75,1.4,2.6),(2.75,1.2,0),3.2,240,'#ffb066',1.4);area((2.75,-.35,2.68),(2.75,-.7,0),3.6,70,'#ffac60',.3);area((-1,-7,8),(1,2,1),6,380,'#5a86ff');area((0,45,16),(0,0,3),10,5200,'#ff5a48');area((.5,16,11),(0,12,0),4,700,'#5f86ff')
point((-2.2,3.2,4.6),90,'#ff3a28',.4);point((-2.2,8.8,6.4),160,'#3f7dff',.5);point((4.3,9,6.8),120,'#b070ff',.5);point((-1.9,.6,1.4),45,'#cfe2ff',.4)
fogbox((0,24,9),(30,70,22),.016,'#c8d4ff',.45)
cam((-.75,-6.3,1.35),(1.05,2.4,2.35),25.5,f=2.8,focus=(2.4,.3,1.6))
render('ramen',vol=True,exposure=1.15,bloom=.09,vig=.35,top=.3,**args())
