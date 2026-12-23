import numpy as np,random,math;from PIL import Image,ImageDraw,ImageFilter
from grade import lin
w,h=576,373;R=random.Random(5);rng=np.random.default_rng(5)
hx=lambda s:np.array([int(s[i:i+2],16) for i in(1,3,5)],float)
B=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16.;B=np.tile(B,(h//4+1,w//4+1))[:h,:w]
def grad(stops,t):
    # dithered between discrete colours
    n=len(stops)-1;q=np.clip(t,0,.9999)*n;i=q.astype(int);f=q-i;i=np.where(f>B,i+1,i);return np.array([hx(s) for s in stops])[np.clip(i,0,n)]
yy,xx=np.mgrid[0:h,0:w]
sky=['#080a14','#0c1020','#11172f','#1a2044','#2a2a5c','#45306e','#6b3674','#983e70','#c84c60','#e8674e','#f58c50','#fbb364']
hor=222;im=grad(sky,(yy/hor)**1.25)
for _ in range(210):
    x,y=R.randrange(w),int(R.random()**1.5*120);c=R.choice(('#5a6aa0','#8fa4d8','#f1f3f5'));im[y,x]=hx(c)
    if R.random()<.06 and 1<x<w-2 and y>1:
        for a,b in((0,1),(0,-1),(1,0),(-1,0)):im[y+a,x+b]=hx('#5a6aa0')
# sun
mx,my,mr=398,150,50;d=np.hypot(xx-mx,yy-my);halo=(d<mr+26)&(((mr+26-d)/40)>B);im[halo&(d>=mr)]=im[halo&(d>=mr)]*.55+hx('#ff9a5c')*.45
sun=grad(['#fff0c8','#ffdc9a','#ffb868','#ff8a50','#f7604a','#e84438'],(yy-my+mr)/(2*mr));cut=np.zeros((h,w),bool)
for k in range(7):y0=my+4+k*7;cut|=(yy>=y0)&(yy<y0+1+k*.75)
m=(d<mr)&~cut;im[m]=sun[m]
# clouds
def cloud(cx,cy,s,c1,c2):
    for _ in range(int(16*s)):
        x,y=cx+R.gauss(0,24*s),cy+R.gauss(0,2.2*s);r=R.uniform(3,8)*s**.5;q=((xx-x)/2.6)**2+(yy-y)**2<r*r;q&=yy<cy+4;im[q]=hx(c2);q2=((xx-x)/2.6)**2+(yy-y-1.6)**2<r*r;q2&=q;im[q2]=hx(c1)
for a in((90,118,1.6,'#5a3570','#8a4a78'),(250,96,1.1,'#43306a','#6b3f78'),(505,112,1.7,'#8a4070','#d8686a'),(330,186,1.3,'#b84a62','#f08a5c'),(170,176,1.4,'#a04468','#e0705c'),(480,190,1.2,'#d05a56','#fba868')):cloud(*a)
img=Image.fromarray(im.clip(0,255).astype('u1'));D=ImageDraw.Draw(img)
def birds(x,y):
    for i in range(9):a,b=x+i*7+R.randrange(4),y+abs(i-4)*3+R.randrange(3);D.point([(a,b),(a+1,b-1),(a+2,b),(a+3,b-1),(a+4,b)],fill='#1a1430')
birds(255,132)
def skyline(base,hmin,hmax,wmin,wmax,col,edge,wins,dens,seed,ant=.3):
    r=random.Random(seed);x=-5
    while x<w:
        W=r.randint(wmin,wmax);c=math.exp(-((x-300)/170)**2);H=int(r.uniform(hmin,hmax)*(.62+.6*c));y=base-H
        D.rectangle((x,y,x+W,base),fill=col);D.line((x+W,y,x+W,base),fill=edge);D.line((x,y,x+W,y),fill=edge)
        k=r.random()
        if k<.3:D.rectangle((x+W//4,y-H//9,x+3*W//4,y),fill=col);D.line((x+W//4,y-H//9,x+3*W//4,y-H//9),fill=edge)
        elif k<.42:D.polygon([(x,y),(x+W//2,y-W//2),(x+W,y)],fill=col)
        elif k<.52 and wmin>8:
            D.rectangle((x+3,y-9,x+11,y-3),fill=col);D.line((x+4,y-3,x+4,y),fill=col);D.line((x+10,y-3,x+10,y),fill=col);D.line((x+3,y-10,x+11,y-10),fill=edge)
        if r.random()<ant:t=r.randint(6,20);D.line((x+W//2,y-t,x+W//2,y),fill=col);D.point((x+W//2,y-t),fill='#ff4a3a')
        st=r.choice((3,4));
        for a in range(x+2,x+W-1,st):
            for b in range(y+3,base-2,r.choice((4,5))if 0 else 4):
                if r.random()<dens:D.point((a,b),fill=r.choice(wins));wmin>12 and r.random()<.7 and D.point((a,b+1),fill=r.choice(wins))
        x+=W+r.choice((0,1,1,2,3))
skyline(226,24,62,8,18,'#7a3a6c','#c05868',['#f7a060','#ffd08a','#c85a68'],.16,3);skyline(232,34,104,11,26,'#4a2c62','#84406e',['#ffb868','#ffd890','#e8674e','#7a4a80'],.24,8);skyline(238,30,92,14,34,'#261d48','#4a3068',['#ffc878','#ffe6b0','#68c7e8','#ff8a50','#3a2a5a'],.30,14)
# water + reflection
A=np.asarray(img).astype(float).copy();wl=238;wb=300
for y in range(wl,wb):
    k=(y-wl)/(wb-wl);sy=int(wl-1-(y-wl)*1.7);sh=int(round(math.sin(y*1.9)*(.6+3.*k)+math.sin(y*.7+2)*1.5));row=np.roll(A[max(sy,0)],sh,0);A[y]=row*(.62-.15*k)+hx('#141a3a')*(.38+.15*k)
    for _ in range(int(9+14*k)):
        x=int(R.gauss(mx,20+26*k)) if R.random()<.62 else R.randrange(w);l=R.randint(2,4+int(9*k));c='#ffb868' if abs(x-mx)<40+20*k else '#5a4a80'
        if 0<x<w-l:A[y,x:x+l]=A[y,x:x+l]*.35+hx(c)*.65
img=Image.fromarray(A.clip(0,255).astype('u1'));D=ImageDraw.Draw(img)
# boat
D.polygon([(214,262),(252,262),(247,268),(219,268)],fill='#120e22');D.rectangle((224,256,240,262),fill='#1c1632');D.point([(227,258),(231,258),(235,258)],fill='#ffd890');D.line((232,248,232,256),fill='#120e22');D.point((232,247),fill='#ff4a3a')
for i in range(8):D.line((222+i%3,270+i,238-i%4,270+i),fill='#ffb868' if i%2 else '#2a2450')
# bridge
def bridge():
    y=236;D.line((0,y,196,y),fill='#1a1434',width=2);D.line((0,y-1,196,y-1),fill='#ff8a50')
    for tx in(46,140):
        D.rectangle((tx-2,y-52,tx-1,y+12),fill='#1a1434');D.rectangle((tx+4,y-52,tx+5,y+12),fill='#1a1434')
        for q in(-50,-34,-18):D.line((tx-2,y+q,tx+5,y+q),fill='#1a1434')
        D.point((tx+1,y-54),fill='#ff4a3a')
    for x in range(0,196):
        t=((x-93)/47);c=y-6-44*t*t if 46<=x<=140 else (y-50+44*(1-((max(0,x)/46.))**2) if x<46 else y-50+48*((x-140)/56.)**.8);c=min(c,y-3);D.point((x,int(c)),fill='#1a1434')
        if x%5==0:D.line((x,int(c),x,y),fill='#241a40')
    for x in range(4,196,9):D.point((x,y-3),fill='#ffe6b0')
bridge()
# foreground rooftop
C=lambda *a,f:D.rectangle(a,fill=f)
ry=306;C(0,ry,w,h,f='#141220')
for y in range(ry+4,h,9):
    D.line((0,y,w,y),fill='#1c1a2e')
    for x in range((y//9%2)*9-9,w,18):D.line((x,y,x,y+9),fill='#1c1a2e')
for _ in range(500):x,y=R.randrange(w),R.randrange(ry+5,h);D.point((x,y),fill=R.choice(('#1a1830','#201c34','#100e1a')))
C(0,ry-5,w,ry,f='#262038');D.line((0,ry-5,w,ry-5),fill='#8a4668');D.line((0,ry-1,w,ry-1),fill='#0c0a14')
for x in range(0,w,24):D.line((x,ry-4,x,ry-1),fill='#1a162a')
# noodle cart / kitchen stand
sx=300;C(sx,262,sx+150,340,f='#4a2430');C(sx+3,265,sx+147,300,f='#ffb060')
g=np.asarray(img).copy();yy2,xx2=np.mgrid[265:301,sx+3:sx+148];t=1-(yy2-265)/36*.75-np.abs(xx2-sx-75)/75*.35;pal=['#b0482e','#e0703a','#ff9a48','#ffc870','#ffe6a8'];q=np.clip(t,0,.999)*4;i=q.astype(int);i=np.where(q-i>B[265:301,sx+3:sx+148],i+1,i);g[265:301,sx+3:sx+148]=np.array([hx(p) for p in pal])[np.clip(i,0,4)];img=Image.fromarray(g);D=ImageDraw.Draw(img)
for y,s in((274,3),(284,3)):
    C(sx+8,y+6,sx+62,y+7,f='#5a2c24')
    x=sx+10
    while x<sx+58:
        k=R.randint(3,6);hh=R.randint(3,6);C(x,y+6-hh,x+k-1,y+5,f=R.choice(('#d8382c','#8d3a2a','#f1f3f5','#4f8dff','#5fa04c','#c8913e','#7a2a30')));D.point((x,y+6-hh),fill='#ffe6b0');x+=k+R.choice((1,1,2))
# mini server rack inside
C(sx+112,268,sx+142,300,f='#14161e')
for r in range(9):
    C(sx+114,270+r*3,sx+140,271+r*3,f='#232830')
    for k in range(12):
        if R.random()<.6:D.point((sx+115+k*2,270+r*3),fill=R.choice(('#ff4a3a','#4f8dff','#68c7e8','#5fc295')))
# cook
cx=sx+86;_C=C;_D=D;C=lambda x0,y0,x1,y1,f:_D.rectangle((x0,y0+9,x1,min(y1+9,299)),fill=f) if y0+9<=299 else None;_D=D;
class _S:
    def point(s,p,fill):_D.point([(x,y+9) for x,y in (p if isinstance(p,list) else [p])],fill=fill)
    def line(s,q,fill):_D.line((q[0],q[1]+9,q[2],q[3]+9),fill=fill)
D=_S();C(cx-7,280,cx+7,300,f='#f1f3f5');C(cx-7,280,cx-5,300,f='#b8c2d0');C(cx-4,272,cx+4,280,f='#e0a080');C(cx-4,272,cx-3,280,f='#b87858');D.point([(cx-1,275),(cx+2,275)],fill='#1a1220');D.line((cx,278,cx+2,278),fill='#8a4030')
C(cx-5,269,cx+5,271,f='#e84438');C(cx-6,263,cx+6,268,f='#f1f3f5');C(cx-7,264,cx+7,266,f='#f1f3f5');D.point([(cx-3,262),(cx,262),(cx+3,262)],fill='#f1f3f5');C(cx-6,267,cx-4,268,f='#b8c2d0');C(cx+7,284,cx+15,286,f='#f1f3f5');C(cx+15,284,cx+17,286,f='#e0a080');C(cx-3,283,cx+3,300,f='#d8382c');D.line((cx+17,280,cx+17,284),fill='#c8d0da')
C=_C;D=_D
# pot + pan
C(cx+13,289,cx+24,299,f='#8d97a6');C(cx+13,289,cx+14,299,f='#c8d4e4');C(cx+12,288,cx+25,289,f='#c8d4e4')
C(sx-4,300,sx+154,305,f='#8a4a34');D.line((sx-4,300,sx+154,300),fill='#f0a060');D.line((sx-4,305,sx+154,305),fill='#4a2430')
for x in range(sx+1,sx+150,10):C(x,307,x+8,338,f='#5c2c34');D.line((x,307,x,338),fill='#7a3a3c')
C(sx+50,312,sx+100,332,f='#14161e');C(sx+51,313,sx+99,331,f='#1c2030')
# mark on front
def px(art,x,y,pal):
    for j,row in enumerate(art):
        for i,ch in enumerate(row):
            if ch in pal:D.point((x+i,y+j),fill=pal[ch])
hat=["...www.www...","..wwwwwwwww..",".wwwwwwwwwww.","wwwwwwwwwwwww","wkwkwkwwkkkww","wkwkwkwkwwwww","wkkkkkwkwwwww","wwkwkwwwkkkww",".wwwwwwwwwww.",".wwwwwwwwwww.","sssssssssssss".replace('s','s'),"rrrrrrrrr.bbb","rrrrrrrrr.bbb"];px(hat,sx+69,316,{'w':'#f1f3f5','k':'#1c2030','s':'#9bb4ce','r':'#e84438','b':'#4f8dff'})
for i,c in enumerate(('#e84438','#4f8dff')):C(sx+54+i*0,318+i*5,sx+63,319+i*5,f=c);C(sx+86,318+i*5,sx+95,319+i*5,f=c)
# roof + noren + lanterns
D.polygon([(sx-14,262),(sx+164,262),(sx+152,244),(sx-2,244)],fill='#8c2a2a')
for i in range(0,178,8):D.line((sx-14+i,262,sx-2+i*.866,244),fill='#b83a30' if i%16 else '#5c1c24')
C(sx-15,261,sx+165,263,f='#e86048');C(sx-3,242,sx+153,244,f='#d8543e')
for i in range(10):x=sx+3+i*14.6;C(x,264,x+12,271,f='#d8382c' if i%2 else '#f1e6d8');D.line((x,271,x+12,271),fill='#7a2028' if i%2 else '#b8a898')
C(sx+40,228,sx+112,241,f='#14161e');D.rectangle((sx+40,228,sx+112,241),outline='#e84438')
F={'C':["###","#..","#..","#..","###"],'O':["###","#.#","#.#","#.#","###"],'K':["#.#","#.#","##.","#.#","#.#"],'S':["###","#..","###","..#","###"],'N':["#.#","###","###","#.#","#.#"],'P':["###","#.#","###","#..","#.."],'E':["###","#..","##.","#..","###"]}
def word(s,x,y,c,k=1):
    for ch in s:
        if ch!=' ':
            for j,row in enumerate(F[ch]):
                for i,p in enumerate(row):
                    if p=='#':D.rectangle((x+i*k,y+j*k,x+i*k+k-1,y+j*k+k-1),fill=c)
        x+=4*k if ch!=' ' else 3*k
word('COOK',sx+46,230,'#ff6a58',2);word('OS',sx+88,230,'#7ab0ff',2)
def lantern(x,y,c='#ff5a3c',c2='#ffc070'):
    D.line((x,y-5,x,y),fill='#1a1220');D.ellipse((x-4,y,x+4,y+9),fill=c);D.line((x-1,y+1,x-1,y+8),fill=c2);D.line((x+1,y+2,x+1,y+7),fill=c2);C(x-2,y-1,x+2,y,f='#2a1420');C(x-2,y+9,x+2,y+10,f='#2a1420')
for x in(sx-10,sx+160):lantern(x,268)
# stools + customers
for x in(sx+22,sx+52,sx+118):C(x-5,326,x+5,328,f='#d8382c');C(x-1,328,x+1,344,f='#5a6478');C(x-5,344,x+5,345,f='#5a6478')
def person(x,c,cd,hr):
    C(x-6,306,x+6,325,f=c);C(x-6,306,x-4,325,f=cd);C(x-4,296,x+4,305,f=hr);C(x-9,311,x-6,320,f=c);C(x+6,309,x+9,315,f=c);D.line((x-4,296,x+4,296),fill='#ffb068');D.line((x-6,306,x+6,306),fill='#ffa060');C(x-6,325,x-2,338,f='#1a1a2c');C(x+2,325,x+6,338,f='#1a1a2c')
person(sx+22,'#2f5fc0','#1e3a80','#2a1a20');person(sx+118,'#3c4252','#262b38','#6a3420')
# string lights
def cat(x0,y0,x1,y1,s,c='#0e0c18',lights=True):
    n=abs(x1-x0)
    for i in range(n):
        t=i/n;x=x0+i*(1 if x1>x0 else -1);y=int(y0+(y1-y0)*t+s*4*t*(1-t));D.point((x,y),fill=c)
        if lights and i%13==6:C(x-1,y+1,x+1,y+3,f='#ffd890');D.point((x,y+4),fill='#ffb060')
C(26,196,28,ry,f='#120f1e');C(556,186,558,ry,f='#120f1e');cat(28,198,sx+2,246,20);cat(sx+150,246,556,188,14);cat(0,190,26,198,3);cat(558,188,576,184,2);cat(0,168,575,150,34,lights=False)
# left: water tower + plants + AC, desk w/ computer
def tower(x,y):
    for a in(x,x+12,x+24,x+36):D.line((a,y+38,a-(2 if a<x+18 else -2),ry-5),fill='#120f1e',width=2)
    D.line((x,y+48,x+36,y+62),fill='#120f1e');D.line((x+36,y+48,x,y+62),fill='#120f1e');C(x-3,y,x+39,y+38,f='#3a2438')
    for i in range(0,42,4):D.line((x-3+i,y,x-3+i,y+38),fill='#281a2c')
    C(x+30,y,x+39,y+38,f='#6a3648')
    for i in range(30,42,4):D.line((x-3+i,y,x-3+i,y+38),fill='#4a283a')
    D.line((x+39,y,x+39,y+38),fill='#f08058')
    for yy in(8,20,32):D.line((x-3,y+yy,x+39,y+yy),fill='#1c1424')
    D.polygon([(x-6,y),(x+18,y-15),(x+42,y)],fill='#241828');D.line((x+18,y-15,x+42,y),fill='#d86a54')
tower(66,214)
C(134,276,176,ry-5,f='#3c4456');C(134,276,176,278,f='#6a7488');D.line((176,276,176,ry-5),fill='#e08060');D.ellipse((140,281,158,299),fill='#14161e');D.ellipse((143,284,155,296),outline='#5a6478');D.line((149,284,149,296),fill='#5a6478');D.line((143,290,155,290),fill='#5a6478')
for y in range(282,299,3):D.line((162,y,172,y),fill='#1c2030')
def plant(x,y,s,c=('#24503a','#3a7a4a','#5fa05a')):
    C(x-5,y-7,x+5,y,f='#a04a34');C(x-6,y-9,x+6,y-7,f='#c8603e')
    for _ in range(int(60*s)):
        a=R.gauss(0,5*s);b=abs(R.gauss(0,8*s));D.point((x+a,y-10-b),fill=R.choice(c));D.point((x+a+1,y-10-b),fill=c[0])
plant(196,ry-5,1.2);plant(212,ry-4,.8);plant(246,344,1.3);plant(262,347,.9);plant(492,342,1.5);plant(508,346,1.)
# rack stack right rooftop with satellite + antenna
C(520,258,548,ry-5,f='#14161e');D.line((548,258,548,ry-5),fill='#d86a54');D.line((520,258,548,258),fill='#5a6478')
for r in range(11):
    C(522,261+r*3,546,262+r*3,f='#232830')
    for k in range(11):
        if R.random()<.6:D.point((523+k*2,261+r*3),fill=R.choice(('#ff4a3a','#4f8dff','#68c7e8','#5fc295','#4f8dff')))
D.line((534,226,534,258),fill='#120f1e',width=2);D.line((526,232,542,232),fill='#120f1e');D.line((528,238,540,238),fill='#120f1e');D.point((534,224),fill='#ff4a3a')
# steam
S=np.asarray(img).astype(float)
for _ in range(64):
    t=R.random();x=cx+19+math.sin(t*7)*6*t+R.gauss(0,2+8*t);y=286-t*92;r=1.5+7*t;q=(xx-x)**2+(yy-y)**2<r*r;q&=(B<(.42*(1-t)));q&=(yy<226)|(yy>271);S[q]=S[q]*.5+hx('#ffd8c0')*.5
img=Image.fromarray(S.clip(0,255).astype('u1'));D=ImageDraw.Draw(img)
# cat on ledge
def kitty(x,y,c='#0c0a14'):
    C(x,y-9,x+7,y,f=c);C(x+5,y-15,x+12,y-8,f=c);D.point([(x+5,y-16),(x+6,y-16),(x+11,y-16),(x+12,y-16),(x+5,y-17),(x+12,y-17)],fill=c);D.line((x+12,y-14,x+12,y-9),fill='#e07a5a');D.line((x-1,y-1,x-6,y-1),fill=c);D.line((x-6,y-1,x-8,y-5),fill=c);D.point((x+10,y-12),fill='#ffe070')
kitty(236,ry-6)
# puddles w/ reflections, light pool
P=np.asarray(img).astype(float)
pool=np.exp(-((xx-sx-75)/120.)**2-((yy-348)/20.)**2);q=(yy>ry)&(pool*.8>B)&((xx<sx-4)|(xx>sx+154)|(yy>340));P[q]=P[q]*.6+hx('#c8603e')*.4
for cx_,cy_,a,b in((210,358,44,6),(350,362,62,6),(500,360,40,6),(90,340,42,6)):
    q=((xx-cx_)/a)**2+((yy-cy_)/b)**2+.25*np.sin(xx*.3+yy)*.4<1;src=np.clip(2*(cy_-b-2)-yy-4,0,h-1);src=np.where(cx_>280,np.clip(316-(yy-cy_)*3,266,330),np.clip(236-(yy-cy_)*7,100,280));P[q]=(P[src,(xx+(np.sin(yy*2.)*2).astype(int)).clip(0,w-1)]*.72+hx('#141a3a')*.28)[q]
    e=q&~np.roll(q,1,0);P[e]=P[e]*.5+hx('#ffb070')*.5
A=P.clip(0,255)
big=np.repeat(np.repeat(A,5,0),5,1)[:1864,:2880]/255
from grade import *
L=np.where(big<=.04045,big/12.92,((big+.055)/1.055)**2.4)
# soft bloom only, keep pixels crisp
hi=np.maximum(L-.42,0);bl=sum(np.stack([gaussian_filter(hi[::4,::4,c],s/4) for c in range(3)],-1)*k for s,k in((14,.30),(60,.28)));bl=np.stack([np.asarray(Image.fromarray(bl[...,c].astype('f4')).resize((2880,1864),Image.BICUBIC)) for c in range(3)],-1)
L=np.clip(L+np.maximum(bl,0),0,1);o=np.where(L<=.0031308,12.92*L,1.055*L**(1/2.4)-.055);Image.fromarray((o*255+.5).astype('u1')).save('out/pixel.png')
