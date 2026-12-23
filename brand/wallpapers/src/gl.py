import moderngl,numpy as np,time
VS='#version 410\nin vec2 p;void main(){gl_Position=vec4(p,0,1);}'
HEAD='''#version 410
uniform vec2 res;uniform vec2 off;uniform vec2 jit;uniform float seed;out vec4 O;
float h11(float p){p=fract(p*.1031);p*=p+33.33;p*=p+p;return fract(p);}
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float h31(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec3 h33(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.xxy+p.yxx)*p.zyx);}
float ns(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*f*(f*(f*6.-15.)+10.);
return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p,int n){float a=.5,s=0.;for(int i=0;i<n;i++){s+=a*ns(p);p=mat3(0.,.8,.6,-.8,.36,-.48,-.6,-.48,.64)*p*2.03+7.1;a*=.5;}return s;}
vec3 hx(int c){vec3 v=vec3((c>>16)&255,(c>>8)&255,c&255)/255.;return pow(v,vec3(2.2));}
'''
_c=None
def ctx():
    global _c
    if _c is None:_c=moderngl.create_standalone_context(require=410)
    return _c
def render(fs,w,h,spp=4,tile=256,tex={},uni={},verbose=False):
    c=ctx();pr=c.program(vertex_shader=VS,fragment_shader=HEAD+fs)
    vb=c.buffer(np.array([-1,-1,3,-1,-1,3],'f4').tobytes());va=c.vertex_array(pr,[(vb,'2f','p')])
    for i,(k,t) in enumerate(tex.items()):
        t.use(i)
        if k in pr:pr[k]=i
    def st(k,v):
        if k in pr:pr[k]=v
    for k,v in uni.items():st(k,v)
    st('res',(w,h));out=np.zeros((h,w,3),'f4');t0=time.time()
    fb=c.framebuffer([c.texture((tile,tile),4,dtype='f4')]);fb.use();c.viewport=(0,0,tile,tile)
    for s in range(spp):
        a,b=(s*.7548776662+.5)%1,(s*.5698402910+.5)%1
        st('jit',(a,b));st('seed',float(s))
        for y in range(0,h,tile):
            for x in range(0,w,tile):
                st('off',(x,y));va.render(moderngl.TRIANGLES,vertices=3)
                d=np.frombuffer(fb.read(components=3,dtype='f4'),'f4').reshape(tile,tile,3)
                hh,ww=min(tile,h-y),min(tile,w-x);out[y:y+hh,x:x+ww]+=np.minimum(np.nan_to_num(d[:hh,:ww]),60)
    if verbose:print('gl %.1fs'%(time.time()-t0))
    return out[::-1]/spp
