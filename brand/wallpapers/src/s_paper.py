from blib import *
import terrain
from skimage import measure
reset();rng=np.random.default_rng(17);n=640;wx,wy=30.,20.
nz=terrain.noise(n,4,rng)+.55*terrain.noise(n,9,rng)+.24*terrain.noise(n,21,rng)+.09*terrain.noise(n,47,rng)
yy,xx=np.mgrid[0:n,0:n]/n;X=(xx-.5)*wx;Y=(yy-.5)*wy
path=2.2+3.6*np.sin(Y*.27+.4)+1.2*np.sin(Y*.8+1);d=np.abs(X-path)/6.2
d2=np.hypot(X+8.5,(Y-3.2)*1.15)/5.2;d3=np.hypot(X-10.5,Y+5.5)/4.4
f=np.minimum(np.minimum(d,d2+.22),d3+.3)+nz*.62
Lr=17;hs=np.linspace(.98,-.02,Lr);dz=.36
cols=['#2b313c','#2c3646','#2d3c54','#2c4266','#2c4a7c','#2f5494','#3860ae','#4569c4','#5f6bcb','#8264c4','#a259ac','#c14f88','#dc4a62','#ec4a3c','#f4663e','#fa9152','#ffbe80']
for i,h in enumerate(hs):
    a=np.pad(f,1,constant_values=9.);cs=measure.find_contours(a,h);z=-i*dz
    cu=bpy.data.curves.new('p','CURVE');cu.dimensions='2D';cu.fill_mode='BOTH';cu.extrude=.055;cu.bevel_depth=.012;cu.bevel_resolution=1
    for c in cs:
        if len(c)<26:continue
        P=c[:-1];P=(P+np.roll(P,1,0)+np.roll(P,-1,0))/3;P=P[::2];s=cu.splines.new('POLY');s.points.add(len(P)-1);co=np.zeros((len(P),4),'f4');co[:,0]=((P[:,1]-1)/n-.5)*wx;co[:,1]=((P[:,0]-1)/n-.5)*wy;co[:,3]=1;s.points.foreach_set('co',co.ravel());s.use_cyclic_u=True
    s=cu.splines.new('POLY');s.points.add(3)
    for q,(x,y) in enumerate(((-40,-30),(40,-30),(40,30),(-40,30))):s.points[q].co=(x,y,0,1)
    s.use_cyclic_u=True
    m=mat(f'pp{i}',cols[i],.82,0,bump=.22,bscale=26,cvar=.07,rscale=2,**({'emit':cols[i],'es':.10+.055*max(0,i-9)} if i>8 else {}))
    cu.materials.append(m);o=bpy.data.objects.new('p',cu);o.location=(0,0,z);bpy.context.scene.collection.objects.link(o)
g=Geo();g.box(glow('base','#ff9a55',1.3),(0,0,-Lr*dz-.25),(90,70,.1),0);g.build(0)
for y in np.linspace(-9,9,8):point((2.2+3.6*math.sin(y*.27+.4)+1.2*math.sin(y*.8+1),y,-Lr*dz+1.1),110,'#ff8a4a',.5)
world('#3a4a6a',1.1);area((-17,13,17),(0,0,-2),9,11000,'#e4ecff');area((16,-8,14),(0,0,-3),9,4200,'#ff9a80')
cam((.0,-6.2,21.5),(.0,-.35,-1.6),38)
render('paper',exposure=1.0,bloom=.05,vig=.4,**args())
