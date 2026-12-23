import sys,numpy as np;from gl import *;from grade import *
FS='''
uniform vec3 ro,ta;uniform float fov;uniform vec3 cs;uniform float sz;uniform vec3 cc;uniform float glow;
vec4 trap;
float de(vec3 p){float k,df=1.;trap=vec4(9);
 for(int i=0;i<9;i++){p=2.*clamp(p,-cs,cs)-p;float r2=dot(p,p);trap=min(trap,vec4(abs(p),r2));k=max(sz/r2,1.);p*=k;df*=k;p+=cc;}
 float rxy=length(p.xy);return .7*max(rxy-.92784,abs(rxy*p.z)/length(p))/df;}
vec3 nrm(vec3 p,float e){vec2 k=vec2(1,-1)*e;return normalize(k.xyy*de(p+k.xyy)+k.yyx*de(p+k.yyx)+k.yxy*de(p+k.yxy)+k.xxx*de(p+k.xxx));}
void main(){vec2 uv=((gl_FragCoord.xy-.5+jit+off)-.5*res)/res.y;
 vec3 f=normalize(ta-ro),r=normalize(cross(f,vec3(0,0,1))),u=cross(r,f);vec3 rd=normalize(f*fov+uv.x*r+uv.y*u);
 float t=.0,px=.6/res.y/fov;vec3 gl=vec3(0);int i;bool hit=false;
 for(i=0;i<420;i++){vec3 p=ro+rd*t;float d=de(p);gl+=exp(-d*70.)*exp(-t*.28)*mix(hx(0x2a6bff),hx(0xff3a22),smoothstep(.0,.5,trap.w))*.004;if(d<px*t+1e-5){hit=true;break;}t+=d;if(t>14.)break;}
 vec3 fogc=mix(hx(0x14213c)*.42,hx(0xff6238)*.55,exp(-pow((uv.y-.10)*4.6,2.)-pow((uv.x-.15)*1.15,2.)));fogc*=.75+.5*fbm(vec3(uv*vec2(2.,7.),1.),5);vec3 col=fogc;
 if(hit){vec3 p=ro+rd*t;float e=max(px*t,2e-5);vec4 tr;de(p);tr=trap;vec3 n=nrm(p,e);
  float ao=0.,s=1.;for(int j=1;j<6;j++){float h=.012*float(j*j)*max(t*.5,.25);ao+=s*max(h-de(p+n*h),0.)/h;s*=.62;}ao=exp(-ao*.9);
  vec3 L=normalize(vec3(.4,.55,.75));float sh=1.,tt=e*6.;for(int j=0;j<60;j++){float d=de(p+n*e*3.+L*tt);sh=min(sh,9.*d/tt);tt+=clamp(d,.003,.2);if(sh<.01||tt>2.5)break;}sh=clamp(sh,0.,1.);
  vec3 steel=mix(hx(0x39424f),hx(0xa8bcd2),smoothstep(.0,.9,tr.x));steel=mix(steel,hx(0xe07a4a),smoothstep(.35,.0,tr.w)*.75);steel=mix(steel,hx(0x22304c),smoothstep(.2,.0,tr.z)*.6);
  vec3 hv=normalize(L-rd);float sp=pow(max(dot(n,hv),0.),60.);float fr=pow(1.-max(dot(n,-rd),0.),4.);
  col=steel*(vec3(1.,.78,.6)*4.2*max(dot(n,L),0.)*sh+hx(0x4f7dff)*3.4*(.5+.5*n.z)*ao+hx(0xff5a3a)*.5*max(dot(n,rd),0.));
  col+=steel*max(dot(n,-rd),0.)*1.6/(1.+t*t*1.5)*vec3(.8,.9,1.);
  col*=ao;col+=sp*sh*2.*vec3(1.,.8,.65)+fr*ao*hx(0x4f8dff)*.25;
  col+=ao*hx(0xff4a20)*.8*smoothstep(.010,.0,tr.y)*glow;
  col=mix(col,fogc,1.-exp(-t*t*.09));}
 O=vec4(col+gl*1.4,1);}
'''
A=dict(cs=(.808,.808,1.167),sz=1.,cc=(0,0,0));B=dict(cs=(.92436,.90756,.92436),sz=1.,cc=(0,0,0))
C=[(A,(.5,-1.2,.35),(.45,1.,.45)),(A,(.5,-1.2,.62),(.45,1.,.5)),(A,(1.0,.1,.62),(0,1.4,.42)),(A,(.2,-2.2,.75),(.5,.6,.45)),(B,(.5,-1.2,.35),(.45,1.,.45)),(B,(.3,.2,1.6),(1.2,1.,1.2))]
def make(i,w,h,spp,fov=.9):
    q,a,b=C[i];return render(FS,w,h,spp,tile=160,uni=dict(ro=a,ta=b,fov=fov,glow=1.,**q),verbose=True)
if __name__=='__main__':
    for i in range(6):grade(make(i,960,621,3),f'out/fr{i}.png',exposure=1.15)
