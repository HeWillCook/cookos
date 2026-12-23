import sys,time,os,numpy as np,numba as nb;from gl import *;from grade import *;from scipy.ndimage import gaussian_filter
def noise(n,f,rng):
    g=rng.random((f+3,f+3))*2*np.pi;gx,gy=np.cos(g),np.sin(g);t=np.linspace(0,f,n,endpoint=False);i=t.astype(int);u=t-i;s=u**3*(u*(u*6-15)+10)
    def c(a,b):return gx[np.ix_(i+a,i+b)]*(u[:,None]-a)+gy[np.ix_(i+a,i+b)]*(u[None,:]-b)
    A=c(0,0)*(1-s[:,None])+c(1,0)*s[:,None];B=c(0,1)*(1-s[:,None])+c(1,1)*s[:,None];return A*(1-s[None])+B*s[None]
@nb.njit(fastmath=True,parallel=True)
def erode(h,n,seed,T=10):
    N=h.shape[0]
    for t in nb.prange(T):
        np.random.seed(seed+t)
        for k in range(n//T):
            x=np.random.random()*(N-4)+1;y=np.random.random()*(N-4)+1;dx=dy=0.;sp=1.;w=1.;sed=0.
            for it in range(90):
                i,j=int(y),int(x);u,v=x-j,y-i
                a,b,c,d=h[i,j],h[i,j+1],h[i+1,j],h[i+1,j+1]
                gx=(b-a)*(1-v)+(d-c)*v;gy=(c-a)*(1-u)+(d-b)*u;h0=a*(1-u)*(1-v)+b*u*(1-v)+c*(1-u)*v+d*u*v
                dx=dx*.08-gx*.92;dy=dy*.08-gy*.92;l=np.sqrt(dx*dx+dy*dy)
                if l<1e-9:break
                dx/=l;dy/=l;nx,ny=x+dx,y+dy
                if nx<2 or ny<2 or nx>N-4 or ny>N-4:break
                p,q=int(ny),int(nx);uu,vv=nx-q,ny-p
                h1=h[p,q]*(1-uu)*(1-vv)+h[p,q+1]*uu*(1-vv)+h[p+1,q]*(1-uu)*vv+h[p+1,q+1]*uu*vv
                dh=h1-h0;cap=max(-dh,.0004)*sp*w*7
                if sed>cap or dh>0:
                    m=min(dh,sed) if dh>0 else (sed-cap)*.25
                    sed-=m;h[i,j]+=m*(1-u)*(1-v);h[i,j+1]+=m*u*(1-v);h[i+1,j]+=m*(1-u)*v;h[i+1,j+1]+=m*u*v
                else:
                    m=min((cap-sed)*.3,-dh);sed+=m
                    for ii in range(-1,3):
                        for jj in range(-1,3):
                            ww=max(0,1.9-np.sqrt((ii-v)**2+(jj-u)**2));h[i+ii if i+ii<N else N-1,j+jj if j+jj<N else N-1]-=m*ww/9.5
                sp=np.sqrt(max(sp*sp-dh*8,0.01));w*=.985;x,y=nx,ny
def height(N=2048):
    f='raw/h.npy'
    if os.path.exists(f):return np.load(f)
    rng=np.random.default_rng(23);h=np.zeros((N,N));a=1.;w=1.
    wx=noise(N,3,rng)*90;wy=noise(N,3,rng)*90
    for o in range(9):
        n=1-np.abs(noise(N,4*2**o if o<8 else 1024,rng))*1.9;n=np.clip(n,0,1)**2;h+=a*n*w;w=np.clip(n*1.5,0,1)*.7+.3;a*=.47
    from scipy.ndimage import map_coordinates
    yy,xx=np.mgrid[0:N,0:N];h=map_coordinates(h,[yy+wx,xx+wy],order=1,mode='reflect')
    h=(h-h.min())/np.ptp(h);h=h**1.35*N*.15;h=h.astype('f8');t=time.time();erode(h,1_500_000,1);h=.45*h+.55*gaussian_filter(h,1.1);print('erode',time.time()-t)
    h=(h/N).astype('f4');np.save(f,h);return h
FS='''
uniform sampler2D hm;uniform vec3 ro;uniform vec2 aim;uniform float fov;uniform vec3 sun;uniform float fogh;
float H(vec2 p){vec2 s=vec2(textureSize(hm,0));vec2 q=p*s-.5,i=floor(q),f=q-i;f=f*f*(3.-2.*f);return texture(hm,(i+f+.5)/s).r;}
vec3 N(vec2 p,float e){return normalize(vec3(H(p-vec2(e,0))-H(p+vec2(e,0)),H(p-vec2(0,e))-H(p+vec2(0,e)),2.*e));}
float fogT(vec3 p){float n=fbm(vec3(p.xy*9.,p.z*14.),6);float m=fbm(vec3(p.xy*34.+n*3.,p.z*50.),4);return fogh+(n-.5)*.10+(m-.5)*.024;}
vec3 sky(vec3 d){float s=max(dot(d,sun),0.);float y=d.z;vec3 c=mix(mix(hx(0x2c3a60)*.7,hx(0x9a3428)*.8,pow(s,3.)),hx(0x18233c)*.5,smoothstep(-.02,.24,y));c=mix(c,hx(0x07090d)*.4,smoothstep(.15,.6,y));
 c+=hx(0xff5a34)*pow(s,22.)*.55+hx(0xff8a55)*pow(s,120.)*.5;
 float a=acos(min(s,1.));float R=.088;float disc=smoothstep(R,R-.0012,a);
 float band=smoothstep(-.6,.9,(d.z-sun.z)/R);vec3 sc=mix(hx(0xff3a24)*1.5,hx(0xffb080)*2.6,band);
 float cl=fbm(vec3(d.x*3.,d.z*46.,3.),6);float cm=smoothstep(.50,.66,cl)*smoothstep(.30,.05,y);
 c=mix(c,sc,disc);c=mix(c,mix(hx(0x2b1620)*.5,hx(0xff6a48)*.8,pow(s,20.))*(.6+.6*cl),cm*.75);
 vec3 q=d*170.,i=floor(q);float b=step(.982,h31(i));vec3 e=fract(q)-.5;c+=(1.-disc)*(1.-cm)*b*exp(-dot(e,e)*90.)*smoothstep(.10,.4,y)*h31(i+3.)*1.6;return c;}
void main(){vec2 uv=((gl_FragCoord.xy-.5+jit+off)-.5*res)/res.y;
 vec3 f=normalize(vec3(sin(aim.x),cos(aim.x),aim.y)),r=normalize(cross(f,vec3(0,0,1))),u=cross(r,f);vec3 rd=normalize(f*fov+uv.x*r+uv.y*u);
 float t=.01,tp=0.;bool hit=false;float jj=h21(gl_FragCoord.xy+off+seed*7.);vec3 p;float acc=0.;vec3 fc=vec3(0);
 for(int i=0;i<1500;i++){p=ro+rd*t;if(p.x<0.||p.x>1.||p.y>1.||t>1.6)break;float h=p.z-H(p.xy);if(h<.00015*t){hit=true;break;}tp=t;t+=max(h*.22,.0004*(1.+t));if(p.z>.30&&rd.z>0.)break;}
 if(hit){float a=tp,b=t;for(int i=0;i<8;i++){float m=.5*(a+b);p=ro+rd*m;if(p.z<H(p.xy))b=m;else a=m;}t=b;p=ro+rd*t;}
 vec3 col=sky(rd);float s=max(dot(rd,sun),0.);
 if(hit){float e=max(.00045,t*.0006);vec3 n=N(p.xy,e),nb=N(p.xy,.004);
  float sh=1.;float tt=.002;for(int i=0;i<90;i++){vec3 q=p+sun*tt;float d=q.z-H(q.xy);sh=min(sh,.5+.5*d/(.03*tt));if(sh<0.||q.z>.30)break;tt+=max(d*.5,.0012);}sh=smoothstep(0.,1.,clamp(sh,0.,1.));
  float sn=smoothstep(.50,.72,n.z+.25*(fbm(vec3(p.xy*160.,1.),4)-.5))*smoothstep(.08,.17,p.z);
  float st=fbm(vec3(p.xy*26.,p.z*260.),4);vec3 al=mix(hx(0x1c2027),hx(0x4a4d57),st);al=mix(al,hx(0xc9d6ea),sn*.9);
  float d=max(dot(n,sun),0.);float rim=pow(1.-max(dot(n,-rd),0.),3.);
  col=al*(hx(0xff7044)*4.2*d*sh+hx(0x5a86d8)*4.2*(.4+.6*n.z)*(.6+.4*nb.z)+hx(0x6a2430)*.8*max(dot(n,-sun),0.));col+=rim*hx(0xff6a40)*.3*sh*s;}
 // haze
 float T=hit?t:1.7;vec3 hz=mix(hx(0x232f49)*.62,hx(0xd04a30)*.95,pow(s,9.));float am=1.-exp(-T*T*1.5);if(hit)col=mix(col,hz,am*.92);
 // volumetric cloud sea
 float tr=1.;vec3 vc=vec3(0);int M=110;float tmax=hit?t:2.2;if(rd.z<0.||ro.z<fogh+.08||true){float t0=max(0.,(fogh+.07-ro.z)/min(rd.z,-1e-4));if(rd.z>=0.)t0=tmax;
  if(t0<tmax){float dt=(min(tmax,t0+1.3)-t0)/float(M);float tt=t0+dt*jj;for(int i=0;i<M;i++){vec3 q=ro+rd*tt;float top=fogT(q);float d=clamp((top-q.z)*55.,0.,1.);if(d>0.){float up=fogT(q+vec3(sun.xy*.02,.0))-fogT(q);float lit=clamp(.55-up*28.,0.,1.);float dp=clamp((top-q.z)*22.,0.,1.);
    vec3 c=mix(hx(0x2a3a5e)*.55,hx(0xff7a50)*mix(.55,1.5,pow(s,6.)),lit*(1.-dp*.75));c=mix(c,hz,1.-exp(-tt*tt*1.6));float a=1.-exp(-d*dt*120.);vc+=tr*a*c;tr*=1.-a;if(tr<.01)break;}tt+=dt;}}}
 O=vec4(col*tr+vc,1);}
'''
def make(w,h,spp,ro=(.46,.03,.165),aim=(.05,-.10),fov=1.25,saz=.20,sel=.10,fogh=.06):
    H=height();c=ctx();t=c.texture(H.shape[::-1],1,H.tobytes(),dtype='f4');t.filter=(moderngl.LINEAR,moderngl.LINEAR);t.repeat_x=t.repeat_y=False
    s=np.array([np.sin(saz),np.cos(saz),sel]);s/=np.linalg.norm(s)
    return render(FS,w,h,spp,tile=192,tex=dict(hm=t),uni=dict(ro=ro,aim=aim,fov=fov,sun=tuple(s),fogh=fogh),verbose=True)
if __name__=='__main__':
    for i,kw in enumerate([{},dict(ro=(.25,.02,.17),aim=(.35,-.12),saz=.52),dict(ro=(.7,.02,.15),aim=(-.3,-.08),saz=-.1),dict(ro=(.5,.3,.16),aim=(0.,-.1),saz=.2)]):
        grade(make(960,621,2,**kw),f'out/terr{i}.png',exposure=1.)
