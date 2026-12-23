import sys,numpy as np;from gl import *;from grade import *
FS='''
vec3 disc(vec3 p,vec3 rd,float r,out float den){
 float H=.017*r; float phi=atan(p.z,p.x); float lr=log(r);
 float om=2.6*pow(r,-1.5)*9.; float a=phi+om*2.2; 
 vec3 q=vec3(cos(a)*3.2,sin(a)*3.2,lr*34.);
 float n=fbm(q+vec3(0,0,p.y*9.),6); float n2=fbm(vec3(cos(a+.4)*9.,sin(a+.4)*9.,lr*130.),4);
 float n3=fbm(vec3(cos(a)*1.3,sin(a)*1.3,lr*5.)+9.,3);
 float str=smoothstep(.22,.8,n*.62+n2*.38)*1.6; str*=.35+1.5*smoothstep(.3,.68,n3);
 float hh=H*(.5+.9*n3); float v=exp(-p.y*p.y/(hh*hh));
 float ed=smoothstep(2.55,3.2,r)*(1.-smoothstep(6.5,13.5,r+5.*(n3-.5)));
 den=v*ed*(pow(str,1.7)*2.6+.03)/ (H*7.);
 float T=pow(3./r,.82);
 vec3 hot=vec3(1.,.80,.62)*9., mid=vec3(1.,.21,.085)*3., cold=vec3(.42,.035,.03)*1.1;
 vec3 c=mix(cold,mid,smoothstep(.28,.62,T)); c=mix(c,hot,smoothstep(.62,1.05,T));
 // doppler + gravitational shift
 vec3 vel=normalize(vec3(-p.z,0,p.x))*sqrt(.5/max(r-1.,.6)); float g=sqrt(max(1.-1.5/r,.02))/(1.+dot(vel,rd)*.92);
 c*=pow(g,3.1); c=mix(c,c*vec3(.75,.95,1.5),smoothstep(1.1,1.7,g)*.55);
 return c;}
vec3 sky(vec3 d){vec3 c=vec3(0);
 float mw=exp(-pow(dot(d,normalize(vec3(.35,.8,-.32)))*2.6,2.));
 float n=fbm(d*3.+3.,7),m=fbm(d*7.+n*2.,6);
 c+=hx(0x27406f)*pow(mw,1.5)*pow(n,2.2)*.42*smoothstep(.25,.75,m); c+=hx(0x8a2a26)*pow(mw,2.)*pow(m,4.)*.65;
 for(int l=0;l<4;l++){float s=60.*pow(1.9,float(l));vec3 q=d*s,i=floor(q);vec3 h=h33(i+float(l)*17.);vec3 e=(fract(q)-.2-.6*h);
  float k=h31(i+5.5+float(l));float b=step(k,.10+.22*mw)*pow(h31(i+2.2),9.)*7.;float sz=.0025;
  c+=b*exp(-dot(e,e)/sz)*mix(vec3(1.,.72,.55),vec3(.62,.78,1.),h.z);}
 return c;}
void main(){vec2 uv=((gl_FragCoord.xy-.5+jit+off)-.5*res)/res.y;
 float ro_=-.20;uv=mat2(cos(ro_),-sin(ro_),sin(ro_),cos(ro_))*(uv-vec2(.17,-.03));
 vec3 ro=vec3(0,2.7,-25.);vec3 f=normalize(-ro),r=normalize(cross(vec3(0,1,0),f)),u=cross(f,r);
 vec3 rd=normalize(f*1.62+uv.x*r+uv.y*u);vec3 p=ro,v=rd;vec3 hv=cross(p,v);float h2=dot(hv,hv);
 vec3 col=vec3(0);float tr=1.;bool cap=false;float jj=h21(gl_FragCoord.xy+off+seed*13.7);
 for(int i=0;i<900;i++){float R=length(p);if(R<1.){cap=true;break;}if(R>40.&&dot(p,v)>0.)break;
  float dt=clamp(.055*R,.01,1.2);float rr=length(p.xz);
  if(rr<17.&&rr>2.2){float hy=.017*rr;dt=min(dt,max(abs(p.y)-hy*2.2,hy*.22));}
  if(i==0)dt*=jj;
  vec3 a=-1.5*h2*p/pow(R,5.);v+=a*dt;p+=v*dt;rr=length(p.xz);
  if(rr>2.4&&rr<17.&&abs(p.y)<.017*rr*2.6){float d;vec3 c=disc(p,normalize(v),rr,d);float al=1.-exp(-d*dt*1.5);col+=tr*al*c;tr*=1.-al*.9;if(tr<.01)break;}
 }
 if(!cap)col+=tr*sky(normalize(v));
 O=vec4(col,1);}
'''
def make(w,h,spp):return render(FS,w,h,spp,tile=192,verbose=True)
if __name__=='__main__':
    k=float(sys.argv[1]);spp=int(sys.argv[2]);im=make(int(2880*k),int(1864*k),spp);np.save('raw/blackhole.npy',im.astype('f2'))
    grade(im,'out/blackhole.png',exposure=.75,bloom=.09,thresh=.9)
