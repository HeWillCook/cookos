import bpy,math,random,sys,os,time,numpy as np
from mathutils import Vector,Matrix,Euler
class G:
    @staticmethod
    def lin(h):
        h=h.lstrip("#"); c=np.array([int(h[i:i+2],16)/255 for i in (0,2,4)]); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def hexc(h,m=1.):return tuple(float(v)*m for v in G.lin(h))
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True);MATS.clear()
    s=bpy.context.scene;w=bpy.data.worlds.new('w');s.world=w;return s
MATS={}
def world(col='#0a0d14',st=1.,grad=None):
    w=bpy.context.scene.world;w.use_nodes=True;nt=w.node_tree;nt.nodes.clear();o=nt.nodes.new('ShaderNodeOutputWorld');b=nt.nodes.new('ShaderNodeBackground');nt.links.new(b.outputs[0],o.inputs[0]);b.inputs[1].default_value=st;b.inputs[0].default_value=(*hexc(col),1)
    if grad:
        t=nt.nodes.new('ShaderNodeTexCoord');s=nt.nodes.new('ShaderNodeSeparateXYZ');r=nt.nodes.new('ShaderNodeValToRGB');nt.links.new(t.outputs['Generated'],s.inputs[0]);nt.links.new(s.outputs[2],r.inputs[0]);ramp(r,grad);nt.links.new(r.outputs[0],b.inputs[0])
def ramp(r,st):
    e=r.color_ramp.elements
    while len(e)>1:e.remove(e[-1])
    e[0].position=st[0][0];e[0].color=(*(hexc(st[0][1]) if isinstance(st[0][1],str) else st[0][1]),1)
    for p,c in st[1:]:x=e.new(p);x.color=(*(hexc(c) if isinstance(c,str) else c),1)
def mat(name,col='#808080',rough=.5,metal=0.,emit=None,es=0.,bump=0,bscale=50.,rvar=0,rscale=8.,bevel=0,cvar=0,**kw):
    if name in MATS:return MATS[name]
    m=bpy.data.materials.new(name);m.use_nodes=True;nt=m.node_tree;p=nt.nodes.get('Principled BSDF') or nt.nodes.new('ShaderNodeBsdfPrincipled')
    I=p.inputs;I['Base Color'].default_value=(*hexc(col),1);I['Roughness'].default_value=rough;I['Metallic'].default_value=metal
    if emit:I['Emission Color'].default_value=(*hexc(emit),1);I['Emission Strength'].default_value=es
    for k,v in kw.items():
        k=k.replace('_',' ').title().replace('Ior','IOR');I[k].default_value=(*hexc(v),1) if isinstance(v,str) else v
    N,L=nt.nodes.new,nt.links.new;nrm=None
    if bump or rvar or cvar:
        tc=N('ShaderNodeNewGeometry')
        if rvar or cvar:
            n=N('ShaderNodeTexNoise');n.inputs['Scale'].default_value=rscale;n.inputs['Detail'].default_value=8;n.inputs['Roughness'].default_value=.65;L(tc.outputs['Position'],n.inputs['Vector'])
            if rvar:
                q=N('ShaderNodeMapRange');q.inputs[1].default_value=.3;q.inputs[2].default_value=.7;q.inputs[3].default_value=max(rough-rvar,.02);q.inputs[4].default_value=min(rough+rvar,1);L(n.outputs[0],q.inputs[0]);L(q.outputs[0],I['Roughness'])
            if cvar:
                r=N('ShaderNodeValToRGB');c=np.array(hexc(col));ramp(r,[(.3,tuple(c*(1-cvar))),(.7,tuple(np.minimum(c*(1+cvar),1)))]);L(n.outputs[0],r.inputs[0]);L(r.outputs[0],I['Base Color'])
        if bump:
            n=N('ShaderNodeTexNoise');n.inputs['Scale'].default_value=bscale;n.inputs['Detail'].default_value=6;L(tc.outputs['Position'],n.inputs['Vector']);b=N('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=1./bscale;L(n.outputs[0],b.inputs['Height']);nrm=b
    if bevel:
        b=N('ShaderNodeBevel');b.samples=4;b.inputs[0].default_value=bevel
        if nrm:L(b.outputs[0],nrm.inputs['Normal'])
        else:nrm=b
    if nrm:L(nrm.outputs[0],I['Normal'])
    MATS[name]=m;return m
def glow(name,col,st):return mat(name,'#000000',emit=col,es=st)
CB=[(a,b,c) for a in(-1,1) for b in(-1,1) for c in(-1,1)]
def _cbox():
    F=[];ix={v:i for i,v in enumerate(CB)}
    def v(c,ax):return ix[c]*3+ax
    for ax in range(3):
        o=[i for i in range(3) if i!=ax]
        for s in(-1,1):
            q=[]
            for a,b in((-1,-1),(1,-1),(1,1),(-1,1)):
                c=[0]*3;c[ax]=s;c[o[0]]=a;c[o[1]]=b;q.append(v(tuple(c),ax))
            F.append(q if (s>0)==(ax!=1) else q[::-1])
        a,b=o
        for sa in(-1,1):
            for sb in(-1,1):
                def cc(s):c=[0]*3;c[ax]=s;c[a]=sa;c[b]=sb;return tuple(c)
                q=[v(cc(-1),a),v(cc(1),a),v(cc(1),b),v(cc(-1),b)];F.append(q)
    for c in CB:F.append([v(c,0),v(c,1),v(c,2)])
    P=np.array([[*(np.array(c)*1.)] for c in CB for _ in range(3)]);D=np.array([[0 if i==ax else -c[i] for i in range(3)] for c in CB for ax in range(3)],float)
    G=[]
    for f in F: # orient outward
        q=P[f]+D[f]*.1;n=np.cross(q[1]-q[0],q[2]-q[1]);G.append(f if n@q.mean(0)>0 else f[::-1])
    return P,D,G
BP,BD,BF=_cbox()
class Geo:
    def __init__(s,name='g'):s.d={};s.n=name;s.M=None
    def add(s,m,V,F):
        V=np.asarray(V,float)
        if s.M is not None:
            A=np.array(s.M);V=V@A[:3,:3].T+A[:3,3]
        e=s.d.setdefault(m.name,[m,[],[],0]);o=e[3];e[1].append(V);e[2].extend([[i+o for i in f] for f in F]);e[3]+=len(V)
    def box(s,m,c,sz,b=.01,rz=0):
        h=np.array(sz,float)/2;b=min(b,h.min()*.9);V=BP*h+BD*b
        if rz:
            k,q=math.cos(rz),math.sin(rz);V=V@np.array([[k,q,0],[-q,k,0],[0,0,1]])
        s.add(m,V+np.array(c,float),BF)
    def rbox(s,m,lo,hi,b=.01):lo,hi=np.array(lo,float),np.array(hi,float);s.box(m,(lo+hi)/2,hi-lo,b)
    def lathe(s,m,prof,n=32,at=(0,0,0),axis='z',caps=True):
        a=np.arange(n)*2*np.pi/n;V=[];F=[]
        for r,z in prof:V+= [(r*math.cos(t),r*math.sin(t),z) for t in a]
        for k in range(len(prof)-1):
            for i in range(n):j=(i+1)%n;F.append([k*n+i,k*n+j,k*n+n+j,k*n+n+i])
        if caps:
            if prof[0][0]>1e-6:F.append(list(range(n))[::-1])
            if prof[-1][0]>1e-6:F.append([(len(prof)-1)*n+i for i in range(n)])
        V=np.array(V)
        if axis=='x':V=V[:,[2,0,1]]
        if axis=='y':V=V[:,[1,2,0]]
        s.add(m,V+np.array(at,float),F)
    def cyl(s,m,at,r,h,n=28,b=.01,axis='z'):b=min(b,r*.5,h*.45);s.lathe(m,[(r-b,0),(r,b),(r,h-b),(r-b,h)],n,at,axis)
    def ring(s,m,at,ro,ri,h,n=48,b=.01,axis='z'):
        s.lathe(m,[(ri,b),(ri+b,0),(ro-b,0),(ro,b),(ro,h-b),(ro-b,h),(ri+b,h),(ri,h-b),(ri,b)],n,at,axis,False)
    def tube(s,m,P,r,n=8):
        P=np.asarray(P,float);T=np.gradient(P,axis=0);T/=np.linalg.norm(T,axis=1)[:,None]+1e-9;u=np.cross(T[0],[0,0,1.]);
        if np.linalg.norm(u)<1e-3:u=np.array([1.,0,0])
        V=[];F=[]
        for i in range(len(P)):
            u=u-T[i]*(u@T[i]);u/=np.linalg.norm(u);w=np.cross(T[i],u)
            for k in range(n):a=2*np.pi*k/n;V.append(P[i]+r*(math.cos(a)*u+math.sin(a)*w))
        for i in range(len(P)-1):
            for k in range(n):j=(k+1)%n;F.append([i*n+k,i*n+j,i*n+n+j,i*n+n+k])
        F+= [list(range(n))[::-1],[(len(P)-1)*n+k for k in range(n)]];s.add(m,V,F)
    def prism(s,m,pts,z0,z1,b=0,holes=()):
        # outline ccw (N,2); optional chamfer by normal inset
        p=np.asarray(pts,float);n=len(p)
        if b:
            t=np.roll(p,-1,0)-np.roll(p,1,0);t/=np.linalg.norm(t,axis=1)[:,None]+1e-9;q=p+np.stack([-t[:,1],t[:,0]],1)*b
        L=[(p,z0),(p,z1-b if b else z1)]+([(q,z1)] if b else []);V=np.concatenate([np.c_[a,np.full(n,z)] for a,z in L]);F=[]
        for k in range(len(L)-1):F+=[[k*n+i,k*n+(i+1)%n,k*n+n+(i+1)%n,k*n+n+i] for i in range(n)]
        F+=[list(range(n))[::-1],[(len(L)-1)*n+i for i in range(n)]];s.add(m,V,F)
    def strip(s,m,O,I,z0,z1,b=0):
        # annular solid between two closed outlines with equal counts
        O,I=np.asarray(O,float),np.asarray(I,float);n=len(O);V=np.concatenate([np.c_[O,np.full(n,z0)],np.c_[O,np.full(n,z1)],np.c_[I,np.full(n,z1)],np.c_[I,np.full(n,z0)]]);F=[]
        for k in range(4):
            for i in range(n):j=(i+1)%n;q=(k+1)%4;F.append([k*n+i,k*n+j,q*n+j,q*n+i])
        s.add(m,V,F)
    def build(s,smooth=35,coll=True):
        R=[]
        for nm,(m,V,F,_) in s.d.items():
            me=bpy.data.meshes.new(s.n+nm);V=np.concatenate(V).astype('f4');lt=np.array([len(f) for f in F],'i4');li=np.fromiter((i for f in F for i in f),'i4')
            me.vertices.add(len(V));me.vertices.foreach_set('co',V.ravel());me.loops.add(len(li));me.loops.foreach_set('vertex_index',li);me.polygons.add(len(lt));me.polygons.foreach_set('loop_start',np.r_[0,np.cumsum(lt)[:-1]].astype('i4'))
            me.update(calc_edges=True);me.validate();me.materials.append(m)
            if smooth:me.shade_smooth();me.set_sharp_from_angle(angle=math.radians(smooth))
            o=bpy.data.objects.new(s.n+nm,me)
            if coll:bpy.context.scene.collection.objects.link(o)
            R.append(o)
        return R
def inst(objs,M):
    for o in objs:
        q=bpy.data.objects.new('i',o.data);q.matrix_world=M;bpy.context.scene.collection.objects.link(q)
def TR(x=0,y=0,z=0,rx=0,ry=0,rz=0,s=1):return Matrix.Translation((x,y,z))@Euler((rx,ry,rz)).to_matrix().to_4x4()@Matrix.Scale(s,4)
def area(loc,tgt,size,power,col='#ffffff',size_y=None,spread=None):
    l=bpy.data.lights.new('a','AREA');l.energy=power;l.color=hexc(col);l.size=size
    if size_y:l.shape='RECTANGLE';l.size_y=size_y
    if spread:l.spread=spread
    o=bpy.data.objects.new('a',l);o.location=loc;o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler();bpy.context.scene.collection.objects.link(o);return o
def point(loc,power,col='#ffffff',r=.05):
    l=bpy.data.lights.new('p','POINT');l.energy=power;l.color=hexc(col);l.shadow_soft_size=r;o=bpy.data.objects.new('p',l);o.location=loc;bpy.context.scene.collection.objects.link(o)
def spot(loc,tgt,power,col,ang=50,blend=.5,r=.05):
    l=bpy.data.lights.new('s','SPOT');l.energy=power;l.color=hexc(col);l.spot_size=math.radians(ang);l.spot_blend=blend;l.shadow_soft_size=r;o=bpy.data.objects.new('s',l);o.location=loc;o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler();bpy.context.scene.collection.objects.link(o)
def cam(loc,tgt,lens=50,ortho=None,f=None,focus=None,roll=0,shift=(0,0)):
    c=bpy.data.cameras.new('c');c.lens=lens;c.clip_end=5000;c.clip_start=.001;c.shift_x,c.shift_y=shift;o=bpy.data.objects.new('c',c);o.location=loc;o.rotation_euler=((Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_matrix()@Matrix.Rotation(roll,3,'Z')).to_euler()
    if ortho:c.type='ORTHO';c.ortho_scale=ortho
    if f:c.dof.use_dof=True;c.dof.aperture_fstop=f;c.dof.focus_distance=(Vector(focus or tgt)-Vector(loc)).length;c.dof.aperture_blades=7
    bpy.context.scene.collection.objects.link(o);bpy.context.scene.camera=o
def text(s,m,M,size=1,ext=.02,font=None,align='CENTER'):
    c=bpy.data.curves.new('t','FONT');c.body=s;c.size=size;c.extrude=ext;c.align_x=align;c.align_y='CENTER'
    if font:c.font=bpy.data.fonts.load(font,check_existing=True)
    c.materials.append(m);o=bpy.data.objects.new('t',c);o.matrix_world=M;bpy.context.scene.collection.objects.link(o);return o
def fogbox(c,sz,den,col='#ffffff',an=.4,noise=0,nscale=.5):
    g=Geo('fog');m=bpy.data.materials.new('fog');m.use_nodes=True;nt=m.node_tree;nt.nodes.clear();o=nt.nodes.new('ShaderNodeOutputMaterial');v=nt.nodes.new('ShaderNodeVolumeScatter');v.inputs['Color'].default_value=(*hexc(col),1);v.inputs['Density'].default_value=den;v.inputs['Anisotropy'].default_value=an;nt.links.new(v.outputs[0],o.inputs['Volume']);g.box(m,c,sz,0);g.build(0)
def render(name,k=.33,spp=64,bounces=8,vol=False,clamp=8,W=2880,H=1864,**gr):
    if os.environ.get('BLEND'): # save an editable scene instead of rendering
        bpy.context.scene.render.engine='CYCLES';bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.environ['BLEND']),compress=True);return
    s=bpy.context.scene;s.render.engine='CYCLES';p=bpy.context.preferences.addons['cycles'].preferences;p.compute_device_type='METAL';p.get_devices()
    for d in p.devices:d.use=d.type=='METAL'
    c=s.cycles;c.device='GPU';c.samples=spp;c.use_adaptive_sampling=True;c.adaptive_threshold=(.02 if vol else .012) if k>.9 else .03;c.use_denoising=True;c.denoiser='OPENIMAGEDENOISE';c.denoising_use_gpu=True;c.denoising_input_passes='RGB_ALBEDO_NORMAL'
    c.max_bounces=bounces;c.glossy_bounces=min(bounces,6);c.diffuse_bounces=4;c.transmission_bounces=bounces;c.volume_bounces=1 if vol else 0;c.sample_clamp_indirect=clamp;c.caustics_reflective=c.caustics_refractive=False;c.blur_glossy=.5
    r=s.render;r.resolution_x=int(W*k);r.resolution_y=int(H*k);r.film_transparent=False;r.image_settings.file_format='OPEN_EXR';r.image_settings.color_depth='16';s.view_settings.view_transform='Raw';f=os.path.abspath(f'raw/{name}.exr');r.filepath=f;r.use_persistent_data=False
    t=time.time();bpy.ops.render.render(write_still=True);im=bpy.data.images.load(f,check_existing=False);im.colorspace_settings.name='Non-Color';w,h=im.size;a=np.empty(w*h*4,'f4');im.pixels.foreach_get(a);a=a.reshape(h,w,4)[::-1,:,:3];np.save(f'raw/{name}.npy',a.astype('f2'));bpy.data.images.remove(im);os.remove(f)
    print(name,'%.0fs'%(time.time()-t));G.grade(a,f'out/{name}.png',**gr)
def args():
    k=float(sys.argv[1]) if len(sys.argv)>1 else .33;return dict(k=k,spp=int(sys.argv[2]) if len(sys.argv)>2 else 48)
