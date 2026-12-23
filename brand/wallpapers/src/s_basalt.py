from blib import *
reset();R=random.Random(9);rng=np.random.default_rng(3)
import terrain
nz=terrain.noise(512,5,rng)+.5*terrain.noise(512,12,rng)
rock=mat('rock','#2a2d33',.45,0,bump=.55,bscale=9,rvar=.18,rscale=3,cvar=.45,coat_weight=.35,coat_roughness=.25)
lava=bpy.data.materials.new('lava');lava.use_nodes=True;nt=lava.node_tree;nt.nodes.clear();N,L=nt.nodes.new,nt.links.new
o=N('ShaderNodeOutputMaterial');e=N('ShaderNodeEmission');t=N('ShaderNodeNewGeometry');n=N('ShaderNodeTexNoise');n.inputs['Scale'].default_value=.55;n.inputs['Detail'].default_value=9;n.inputs['Distortion'].default_value=1.4;r=N('ShaderNodeValToRGB');ramp(r,[(.32,(.25,.012,.004)),(.45,(1.6,.10,.018)),(.56,(5,.65,.09)),(.68,(13,4.2,1.1))]);L(t.outputs['Position'],n.inputs['Vector']);L(n.outputs[0],r.inputs[0]);L(r.outputs[0],e.inputs[0]);e.inputs[1].default_value=2.2;L(e.outputs[0],o.inputs[0])
g=Geo();s=.5;dx=s*math.sqrt(3)
def river(x,y):return abs(x-1.2-1.9*math.sin(y*.23+.5)-.8*math.sin(y*.61))
for i in range(-34,35):
    for j in range(-10,64):
        x=(i+(j%2)*.5)*dx;y=j*s*1.5
        if abs(x)>5+y*.55+4:continue
        v=nz[int((x*9+256)%512),int((y*9)%512)];d=river(x,y);
        h=.5+1.0*v+max(0,d-2.0)**1.2*.30*(1-.55*min(1,max(0,y-14)/25))+R.gauss(0,.17)
        if d<1.35:h=-.75+R.gauss(0,.12)+(-.4 if R.random()<.72 else .1)
        elif d<2.2:h=min(h,.0+R.gauss(0,.22))
        h=round(h/.16)*.16;a=[math.pi/6+k*math.pi/3+R.gauss(0,.035) for k in range(6)];q=s*.965
        P=[(x+q*math.cos(k)*(1+R.gauss(0,.012)),y+q*math.sin(k)*(1+R.gauss(0,.012))) for k in a]
        # stacked slightly offset drums
        z=h;g.prism(rock,P,z-.5-R.random()*.8,z,.045);zz=z-.55
        while zz>-2.2 and zz>z-7:
            hh=.5+R.random()*1.1;ox,oy=R.gauss(0,.013),R.gauss(0,.013);g.prism(rock,[(p+ox,w+oy) for p,w in P],zz-hh,zz-.012,.03);zz-=hh
g.box(lava,(0,40,-.82),(120,140,.1),0)
g.build(30)
world('#1b2740',1.,grad=[(0,'#05070b'),(.5,'#3a1512'),(.56,'#141a2a'),(.8,'#07090f')])
area((-14,-3,16),(0,8,0),9,9000,'#6f96ff');area((16,30,14),(0,14,0),8,9000,'#7fa4ff')
fogbox((0,300,4.),(700,640,14),.007,'#c8d4ff',.55)
R2=random.Random(5);sp=Geo('spark');em=glow('spk','#ff7a30',60)
for k in range(260):
    y=R2.uniform(-1,26);x=1.2+1.9*math.sin(y*.23+.5)+R2.gauss(0,1.5);z=R2.expovariate(.55);r=R2.uniform(.005,.016);sp.lathe(em,[(.0005,-r),(r,0),(.0005,r)],5,(x,y,z),caps=False)
sp.build(0)
bd=bpy.data.materials.new('bd');bd.use_nodes=True;q=bd.node_tree;q.nodes.clear();a1=q.nodes.new('ShaderNodeOutputMaterial');a2=q.nodes.new('ShaderNodeEmission');a3=q.nodes.new('ShaderNodeNewGeometry');a4=q.nodes.new('ShaderNodeSeparateXYZ');a5=q.nodes.new('ShaderNodeMapRange');a6=q.nodes.new('ShaderNodeValToRGB');a5.inputs[1].default_value=-10;a5.inputs[2].default_value=230
ramp(a6,[(0,'#ff8a4a'),(.10,'#e2452a'),(.24,'#6a2030'),(.5,'#161a30'),(1,'#05070c')]);q.links.new(a3.outputs['Position'],a4.inputs[0]);q.links.new(a4.outputs[2],a5.inputs[0]);q.links.new(a5.outputs[0],a6.inputs[0]);q.links.new(a6.outputs[0],a2.inputs[0]);q.links.new(a2.outputs[0],a1.inputs[0]);a2.inputs[1].default_value=1.5
gg=Geo('bd');gg.box(bd,(0,600,120),(2400,.1,700),0);gg.build(0)
cam((-.4,-7.4,6.2),(1.5,9.5,.9),27,f=1.2,focus=(1.2,3,0))
render('basalt',vol=True,exposure=1.0,bloom=.08,vig=.4,top=.65,**args())
