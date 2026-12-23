import sys,numpy as np;from gl import *;from grade import *
FS='''
uniform vec2 sh;uniform float zm;
float f1(vec2 p,out vec2 w1,out vec2 w2){vec3 q=vec3(p,1.7);w1=vec2(fbm(q,2),fbm(q+vec3(5.2,1.3,2.),2));vec2 r=p+3.1*(w1-.5);w2=vec2(fbm(vec3(r*1.25+1.7,4.),2),fbm(vec3(r*1.25+8.3,9.),2));vec2 z=p*.8+3.6*(w2-.5);return fbm(vec3(z,2.),2);}
vec3 env(vec3 d){float a=d.x*.9+d.y*.5;vec3 c=hx(0x070a10)*.5;
 c+=hx(0xff5038)*5.*exp(-pow((d.y+.42)*5.,2.))*smoothstep(-.9,.5,d.x);c+=hx(0x3a72ff)*4.2*exp(-pow((d.x+.5)*4.5,2.));c+=vec3(1.,.93,.86)*6.*exp(-pow((d.y-.62+.25*d.x)*9.,2.));
 c+=hx(0x8fb4e0)*1.1*exp(-pow((a-.15)*3.,2.));c+=hx(0xffa050)*3.*exp(-pow((d.x-.72)*8.,2.));return c;}
void main(){vec2 uv=((gl_FragCoord.xy-.5+jit+off)-.5*res)/res.y;vec2 p=uv*zm+sh;vec2 a,b,t;float e=.0022*zm;
 float h=f1(p,a,b),hx1=f1(p+vec2(e,0),t,t),hy=f1(p+vec2(0,e),t,t);
 #define R(v) (v+.0045*sin(v*95.))
 vec2 g=vec2(R(hx1)-R(h),R(hy)-R(h))/e;vec3 n=normalize(vec3(-g*1.5,1.));vec3 rd=normalize(vec3(uv*.55,-1.));vec3 r=reflect(rd,n);
 float fr=pow(1.-max(dot(n,-rd),0.),2.);vec3 c=env(r)*mix(vec3(.62,.68,.78),vec3(1.),fr);
 float th=h*4.+b.x*5.+fr*3.;vec3 film=.5+.5*cos(6.283*(th*vec3(1.,.82,.68)+vec3(0.,.12,.3)));c*=mix(vec3(1.),film*vec3(1.35,.95,1.25),.38);
 float cav=smoothstep(.25,.6,h);c*=.25+1.05*cav;c+=hx(0xff3a22)*.35*pow(1.-cav,3.)*b.y;O=vec4(c,1);}
'''
def make(w,h,spp,sh=(0,0),zm=2.2):return render(FS,w,h,spp,uni=dict(sh=sh,zm=zm),verbose=True)
if __name__=='__main__':
    for i,(s,z) in enumerate([((0,0),1.1),((4,7),.8),((11,3),1.4),((21,15),1.0)]):grade(make(960,621,3,s,z),f'out/liq{i}.png',exposure=.8)
