import sys,os,json;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from blib import *
from bpy_extras.object_utils import world_to_camera_view as w2c
HERE=os.path.dirname(os.path.abspath(__file__))
D=json.load(open(HERE+'/data.json'))
K=float(sys.argv[sys.argv.index('--')+1]);SPP=int(sys.argv[sys.argv.index('--')+2])
g=Geo('g')
X=lambda x:x/100-6.4
Y=lambda y:4.5-y/100
def bx(m,x,y,w,h,z0,z1,b=.01,G=None):(G or g).rbox(m,(X(x),Y(y+h),z0),(X(x+w),Y(y),z1),b)
def top():cam((0,0,20),(0,0,0),50,ortho=12.8);bpy.context.scene.camera.rotation_euler=(0,0,0)
def brushed(name,col,rough=.36,metal=1.,sx=1.,sy=90.,amt=.12,bump=.04):
    m=mat(name,col,rough,metal);nt=m.node_tree;N,L=nt.nodes.new,nt.links.new;p=nt.nodes['Principled BSDF']
    t=N('ShaderNodeNewGeometry');v=N('ShaderNodeVectorMath');v.operation='MULTIPLY';v.inputs[1].default_value=(sx,sy,1);L(t.outputs['Position'],v.inputs[0])
    n=N('ShaderNodeTexNoise');n.inputs['Scale'].default_value=2.2;n.inputs['Detail'].default_value=6;L(v.outputs[0],n.inputs['Vector'])
    q=N('ShaderNodeMapRange');q.inputs[1].default_value=.3;q.inputs[2].default_value=.7;q.inputs[3].default_value=rough-amt;q.inputs[4].default_value=rough+amt;L(n.outputs[0],q.inputs[0]);L(q.outputs[0],p.inputs['Roughness'])
    b=N('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=.02;L(n.outputs[0],b.inputs['Height']);L(b.outputs[0],p.inputs['Normal']);return m
def hat(E,wh,cut,cx,cy,z,S,rot=0,bars=None,h=.03):
    """The CookOS mark, as in s_city.py."""
    def arc(cx,cy,r,a0,a1,n=40):return [(cx+r*math.cos(a),cy+r*math.sin(a)) for a in np.linspace(a0,a1,n)]
    def acirc(x0,y0,r,x1,y1,large,sweep,n=40):
        x0_,y0_=(x0-x1)/2,(y0-y1)/2;d2=x0_**2+y0_**2;r=max(r,math.sqrt(d2));k=math.sqrt(max(r*r/d2-1,0))*(1 if large!=sweep else -1);cxp,cyp=k*y0_,-k*x0_;cx,cy=cxp+(x0+x1)/2,cyp+(y0+y1)/2;a=math.atan2(y0-cy,x0-cx);b=math.atan2(y1-cy,x1-cx)
        if sweep and b<a:b+=2*np.pi
        if not sweep and b>a:b-=2*np.pi
        return arc(cx,cy,r,a,b,n)
    c,s=math.cos(rot),math.sin(rot)
    def T(p):
        u,v=(p[0]-32)*S,-(p[1]-33)*S;return cx+u*c-v*s,cy+u*s+v*c
    P=[(13,40.2),(13,29.5)]+acirc(13,29.5,8.5,22.5,15.5,1,1)[1:]+acirc(22.5,15.5,10,41.5,15.5,0,1)[1:]+acirc(41.5,15.5,8.5,51,29.5,1,1)[1:]+[(51,40.2)]
    E.prism(wh,[T(p) for p in P][::-1],z,z+h,h*.15);zz=[z+h+.001]
    def line(P,w,ext=.35):
        for a,b in zip(P[:-1],P[1:]):
            l=math.hypot(b[0]-a[0],b[1]-a[1]);ux,uy=(b[0]-a[0])/l,(b[1]-a[1])/l;e=w*ext/2;q=w/2;zz[0]+=.0006
            E.prism(cut,[T(p) for p in((a[0]-ux*e+uy*q,a[1]-uy*e-ux*q),(b[0]+ux*e+uy*q,b[1]+uy*e-ux*q),(b[0]+ux*e-uy*q,b[1]+uy*e+ux*q),(a[0]-ux*e-uy*q,a[1]-uy*e+ux*q))][::-1],z+h*.5,zz[0])
    line([(17.2,24),(20.6,35.8),(24.7,27.3),(28.8,35.8),(32.2,24)],3.3)
    A=acirc(46.5,26.1,5.8,46.5,34.1,1,0,48);line(A,3.3,.3);line([(23.2,15.2),(24.2,20)],2.1);line([(40.8,15.2),(39.8,20)],2.1)
    for m,x,y,w,hh in bars or ():E.prism(m,[T(p) for p in((x,y+hh),(x+w,y+hh),(x+w,y),(x,y))],z,z+h)
MARKS={}
def mark(name,p):MARKS[name]=tuple(p)
def shoot(name,W=1280,H=900,**gr):
    s=bpy.context.scene;r=s.render;r.engine='CYCLES';p=bpy.context.preferences.addons['cycles'].preferences;p.compute_device_type='OPTIX';p.get_devices()
    for d in p.devices:d.use=d.type=='OPTIX'
    c=s.cycles;c.device='GPU';c.samples=SPP;c.use_adaptive_sampling=True;c.adaptive_threshold=.012;c.use_denoising=True;c.denoiser='OPENIMAGEDENOISE';c.denoising_use_gpu=True
    c.max_bounces=8;c.glossy_bounces=5;c.diffuse_bounces=3;c.sample_clamp_indirect=6;c.caustics_reflective=c.caustics_refractive=False;c.blur_glossy=.4
    r.resolution_x,r.resolution_y=int(W*K),int(H*K);r.resolution_percentage=100;r.film_transparent=False;r.image_settings.file_format='OPEN_EXR';r.image_settings.color_depth='16';s.view_settings.view_transform='Raw'
    bpy.context.view_layer.update();os.makedirs(HERE+'/out',exist_ok=True);r.filepath=f'{HERE}/out/{name}.exr'
    json.dump({k:[round(w2c(s,s.camera,Vector(v))[0]*W,1),round((1-w2c(s,s.camera,Vector(v))[1])*H,1)] for k,v in MARKS.items()},open(f'{HERE}/out/{name}.json','w'))
    json.dump(gr,open(f'{HERE}/out/{name}.grade','w'));t=time.time();bpy.ops.render.render(write_still=True);print('SHOT',name,'%.0fs'%(time.time()-t),flush=True)
def film(nm,gain=1.,n=1.46,sat=.95):
    """Color of an oxide layer this thick on silicon, as a hex. This is where a real die shot gets its colors."""
    v=[]
    for lam in(612,549,464):
        p=4*math.pi*n*nm/lam;r=(.187**2+.45**2+2*.187*.45*math.cos(p))/(1+(.187*.45)**2+2*.187*.45*math.cos(p));v.append(r)
    v=np.array(v)/.42;m=v.mean();v=np.clip(m+(v-m)*sat,0.01,1)*gain
    return '#'+''.join('%02x'%int(255*min(1,max(0,c))**(1/2.2)) for c in v)
def split(x,y,w,h,R,lim,out,d=0):
    if (w<lim*2 and h<lim*2) or (d>3 and R.random()<.12):out.append((x,y,w,h));return out
    t=R.uniform(.3,.7)
    if w>h:split(x,y,w*t,h,R,lim,out,d+1);split(x+w*t,y,w*(1-t),h,R,lim,out,d+1)
    else:split(x,y,w,h*t,R,lim,out,d+1);split(x,y+h*t,w,h*(1-t),R,lim,out,d+1)
    return out
