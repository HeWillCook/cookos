from blib import *
import gl
reset();R=random.Random(8)
im=gl.render('''
void main(){vec2 uv=(gl_FragCoord.xy-.5+jit+off)/res;vec2 p=vec2(uv.x*10.,uv.y*2.5);
 float w=(fbm(vec3(p*vec2(.75,1.3),2.),5)-.5)*2.4+(fbm(vec3(p*vec2(2.6,3.2),5.),4)-.5)*.55;
 vec2 c=p*vec2(1.15,1.7);vec2 i=floor(c);for(int a=-1;a<2;a++)for(int b=-1;b<2;b++){vec2 k=i+vec2(a,b);vec3 h=h33(vec3(k,3.));vec2 d=c-k-h.xy;w+=(.25+.55*h.z)*exp(-dot(d,d)*(5.+9.*h.y))*(h.x>.5?1.:-1.);}
 float v=p.y*3.4+w*1.9;float s=v*2.1;float a=.5+.5*sin(6.283*s);a=smoothstep(.22,.78,a);float f=.5+.5*sin(6.283*s*3.+w*4.);a=mix(a,a*.65+f*.35,.6);
 float ed=.62+.09*(fbm(vec3(p.x*2.2,1.,1.),4)-.5)*2.+.012*sin(p.x*31.);float core=smoothstep(ed-.012,ed+.012,1.-uv.y);
 float line=exp(-pow((1.-uv.y-ed)/.006,2.));a=mix(a,.86+.1*fbm(vec3(p*vec2(3.,60.),1.),3),core);a=mix(a,.03,line*.9);O=vec4(vec3(a),1);}''',4096,1024,6)[::-1]
bi=bpy.data.images.new('dam',4096,1024,float_buffer=True);bi.colorspace_settings.name='Non-Color';bi.pixels.foreach_set(np.c_[im.reshape(-1,3),np.ones(4096*1024)].astype('f4').ravel())
bl=bpy.data.materials.new('blade');bl.use_nodes=True;nt=bl.node_tree;p=nt.nodes['Principled BSDF'];N,L=nt.nodes.new,nt.links.new
uv=N('ShaderNodeUVMap');t=N('ShaderNodeTexImage');t.image=bi;t.interpolation='Cubic';t.extension='EXTEND';L(uv.outputs[0],t.inputs[0]);r=N('ShaderNodeValToRGB');ramp(r,[(0,(.035,.042,.055)),(.5,(.20,.23,.28)),(1,(.72,.77,.84))]);L(t.outputs[0],r.inputs[0]);L(r.outputs[0],p.inputs['Base Color']);p.inputs['Metallic'].default_value=1
q=N('ShaderNodeMapRange');q.inputs[3].default_value=.42;q.inputs[4].default_value=.17;L(t.outputs[0],q.inputs[0]);L(q.outputs[0],p.inputs['Roughness']);b=N('ShaderNodeBump');b.inputs['Strength'].default_value=.4;b.inputs['Distance'].default_value=.012;L(t.outputs[0],b.inputs['Height']);L(b.outputs[0],p.inputs['Normal'])
# blade
nu,nv=260,40;V=[];U=[];Ln=9.6
def spine(u):return 1.02-.10*u-.0*u-1.05*max(0,(u-.80)/.20)**2.1*.62
def edge(u):return -1.12+.10*u+1.42*max(0,(u-.42)/.58)**2.5
tip=spine(1.);
for side in(1,-1):
    for i in range(nu):
        u=i/(nu-1);u=1-(1-u)**1.35;a,c=spine(u),edge(u);c=min(c,a-.0)
        for j in range(nv):
            v=j/(nv-1);y=a*(1-v)+c*v;th=.105*(1-.55*u)*(1-v**1.6)*min(1,(1-u)*14+.02);V.append((u*Ln,y,side*th+.02*0));U.append((u,.98-.96*(1.05-y)/2.2))
F=[]
for s in(0,1):
    for i in range(nu-1):
        for j in range(nv-1):
            a=s*nu*nv+i*nv+j;f=(a,a+nv,a+nv+1,a+1);F.append(f[::-1] if s==0 else f)
o=nu*nv
for i in range(nu-1):F.append((i*nv,(i+1)*nv,o+(i+1)*nv,o+i*nv))
for j in range(nv-1):F.append((j,o+j,o+j+1,j+1)[::-1])
me=bpy.data.meshes.new('b');me.from_pydata(V,[],F);ul=me.uv_layers.new(name='UVMap');U=np.array(U,'f4');li=np.empty(len(me.loops),'i4');me.loops.foreach_get('vertex_index',li);ul.data.foreach_set('uv',U[li].ravel());me.materials.append(bl);me.shade_smooth();me.set_sharp_from_angle(angle=.6);ob=bpy.data.objects.new('blade',me);bpy.context.scene.collection.objects.link(ob)
TILT=Matrix.Translation((0,0,.17));KR=Matrix.Rotation(math.radians(24),4,'Z')@Matrix.Translation((-2.6,.1,0));ob.matrix_world=KR@TILT
wood=mat('ebony','#1b1512',.32,0,coat_weight=.5,coat_roughness=.15);nn=wood.node_tree;w=nn.nodes.new('ShaderNodeTexWave');w.inputs['Scale'].default_value=1.4;w.inputs['Distortion'].default_value=9;w.inputs['Detail'].default_value=5;w.bands_direction='Y';tc=nn.nodes.new('ShaderNodeTexCoord');mp=nn.nodes.new('ShaderNodeMapping');mp.inputs['Scale'].default_value=(.25,2.4,2.4);nn.links.new(tc.outputs['Object'],mp.inputs[0]);nn.links.new(mp.outputs[0],w.inputs[0]);cr=nn.nodes.new('ShaderNodeValToRGB');ramp(cr,[(0,'#0d0a09'),(.6,'#2e211b'),(1,'#5a3d2c')]);nn.links.new(w.outputs[0],cr.inputs[0]);nn.links.new(cr.outputs[0],nn.nodes['Principled BSDF'].inputs['Base Color'])
g=Geo('h');red=mat('red','#d32a20',.18,0,coat_weight=1.);brass=mat('brass','#c9a05a',.2,1);cob=mat('cob','#2458c8',.18,0,coat_weight=1.);st=mat('st','#aab4c2',.2,1)
def oc(m,x0,x1,r0,r1,b=.03):
    a=np.arange(8)*np.pi/4+np.pi/8;P=[]
    g.lathe(m,[(r0-b,x0),(r0,x0+b),(r1,x1-b),(r1-b,x1)],8,(0,0,0),'x')
SQ=Matrix.Diagonal((1,1.25,.86,1));g.M=KR@Matrix.Translation((0,-.05,.45))@SQ
oc(wood,-5.4,-1.35,.52,.47);oc(brass,-1.35,-1.27,.475,.475,.01);oc(red,-1.27,-.95,.47,.465,.015);oc(brass,-.95,-.89,.47,.47,.01);oc(cob,-.89,-.79,.465,.465,.01);oc(wood,-.79,-.42,.465,.45,.03);oc(brass,-5.47,-5.4,.50,.52,.01)
g.box(st,(-.1,0,-.32),(.9,.95,.17),.04);g.M=None
sl=mat('slate','#2a2e35',.46,0,bump=.75,bscale=2.6,rvar=.2,rscale=1.1,cvar=.5);g.box(sl,(0,0,-.25),(60,60,.5),0)
wtr=mat('water','#ffffff',.0,0,transmission_weight=1.,ior=1.33)
def drop(M,r,sq=.55):
    n=9;g.M=M;pr=[(r*math.sin(a)*(1 if a<1.3 else 1),r*sq*math.cos(a)) for a in np.linspace(.02,1.62,n)][::-1];g.lathe(wtr,pr,22);g.M=None
def bladez(x,y):
    u=x/Ln
    if not 0.02<u<.93:return None
    a,c=spine(u),edge(u)
    if not c+.12<y<a-.05:return None
    v=(a-y)/(a-c);return .105*(1-.55*u)*(1-v**1.6),v
for _ in range(210):
    x,y=R.uniform(0,9.3),R.uniform(-1.1,1.);z=bladez(x,y)
    if z and R.random()<.8:drop(KR@TILT@Matrix.Translation((x,y,z[0]-.004)),min(.028+R.expovariate(20),.14),.5)
for _ in range(420):
    x,y=R.uniform(-9,9),R.uniform(-7,7);drop(Matrix.Translation((x,y,.0)),min(.02+R.expovariate(17),.2),.42)
pep=[mat('pp0','#14100e',.55,0,bump=1.,bscale=14),mat('pp1','#3a2418',.55,0,bump=1.,bscale=14),mat('pp2','#7c1f18',.5,0,bump=.9,bscale=14)]
for _ in range(120):
    a=R.gauss(0,1);x,y=3.2+R.gauss(0,1.5),-3.1+R.gauss(0,.75)
    if y>-1.6+.45*(x-0)*.9-.6 and x<9:pass
    r=R.uniform(.085,.125);g.lathe(R.choice(pep),[(r*math.sin(a),r-r*math.cos(a)) for a in np.linspace(.05,3.09,9)],14,(x,y,0))
salt=mat('salt','#eef2f8',.12,0,transmission_weight=.7,ior=1.5)
for _ in range(420):
    x,y=-3.6+R.gauss(0,1.1),2.7+R.gauss(0,.6);s=R.uniform(.03,.10);g.M=TR(x,y,s*.35,rx=R.gauss(0,.4),ry=R.gauss(0,.4),rz=R.random()*6);g.box(salt,(0,0,0),(s,s*R.uniform(.6,1),s*.4),.004);g.M=None
ch=mat('chili','#c4150f',.12,0,coat_weight=1.,coat_roughness=.05);gn=mat('stem','#4b7a2c',.4)
def chili(x,y,rz,l,c):
    t=np.linspace(0,1,46);P=np.c_[l*t,c*np.sin(t*2.6),.26-.12*t+.05*np.sin(t*7)];rr=.26*np.sqrt(np.clip(t*9,0,1))*(1-t**2.2)**.8*(1+.05*np.sin(t*23))+.004;V=[];T=np.gradient(P,axis=0);T/=np.linalg.norm(T,axis=1)[:,None]
    n=22
    for i in range(46):
        u=np.cross([0,0,1.],T[i]);u/=np.linalg.norm(u);w=np.cross(T[i],u)
        for k in range(n):a=2*np.pi*k/n;q=rr[i]*(1+.05*math.sin(3*a+t[i]*5));V.append(P[i]+q*(math.cos(a)*u+math.sin(a)*w))
    F=[[i*n+k,i*n+(k+1)%n,i*n+n+(k+1)%n,i*n+n+k] for i in range(45) for k in range(n)];g.M=TR(x,y,0,rz=rz);g.add(ch,V,F);g.lathe(gn,[(.21,-.05),(.18,.05),(.08,.12)],14,(-.06,0,.26),'x');g.tube(gn,[(0,0,.27),(-.3,.02,.3),(-.65,.12,.42),(-.85,.25,.5)],.045,10);g.M=None
chili(-.9,-3.7,-.35,3.1,.5);chili(5.6,-1.9,.85,2.9,-.45);chili(-5.9,2.9,-.2,2.6,.4)
hb=mat('herb','#4d6b3c',.55);
def sprig(x,y,rz,l):
    g.M=TR(x,y,.08,rz=rz);P=[(l*t,.35*math.sin(t*2.4),.05+.12*math.sin(t*3)) for t in np.linspace(0,1,20)];g.tube(mat('twig','#5a4630',.7),P,.03,6)
    for i in range(130):
        t=i/130;b=np.array([l*t,.35*math.sin(t*2.4),.06+.12*math.sin(t*3)]);a=R.random()*6.28;q=R.uniform(.28,.42)*(1-.5*t);d=np.array([.75,math.cos(a)*.7,abs(math.sin(a))*.6]);d/=np.linalg.norm(d);g.tube(hb,[b,b+d*q*.5+[0,0,.02],b+d*q],.02*(1.1-.4*t),5)
    g.M=None
sprig(1.4,3.7,-.12,4.4);sprig(-6.6,-2.6,.35,3.2)
g.build(50)
text('クック',mat('eng','#0a0c10',.6,.3),KR@Matrix.Translation((1.35,.42,.262)),.52,.004,'/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc')
world('#1a2233',1.,grad=[(0,'#030406'),(.55,'#10161f'),(.8,'#1c2636'),(1,'#0c1016')])
area((-5,9,7),(1,0,0),9,2600,'#fff0e0',2.2);area((10,3,6),(1,-.5,0),6,1600,'#6a98ff',2);area((-9,-7,5),(-1,-1,0),6,1700,'#ff5c3c',2.);area((3,-3,14),(1,0,0),5,900,'#ffffff')
cam((-.6,-9.0,12.2),(.1,-.05,0),48,f=.55,focus=(.6,.0,.3))
render('knife',exposure=1.05,bloom=.04,vig=.5,bounces=12,**args())
